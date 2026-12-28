#!/usr/bin/env python3
"""Pruebas del navegador con los datos reales. Uso: python tests/nav.py [mapa] [parte: 1 rutas y costes, 2 vuelos y trazo]"""
import base64
import random
import re
import sys
import time
import zlib
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
# Número y nombre de cada mapa, los mismos con los que los carga el addon.
MAPS = {int(n): name for n, name in re.findall(r'\[(\d+)\] = "(\w+)"', re.search(r"local MAPS = (.+)", (ROOT / "Core" / "Guide.lua").read_text(encoding="utf-8")).group(1))}
PLACES = {
    0: [("Ventormenta", -8913, 554), ("Villadorada", -9462, 62), ("Bahía del Botín", -14406, 419), ("Forjaz", -4840, -1040),
        ("Menethil", -3793, -782), ("Villa del Lago", -9226, -2203), ("Luz de la Esperanza", 2280, -5275), ("Kargath", -6670, -2188)],
    1: [("Orgrimmar", 1601, -4378), ("El Cruce", -452, -2651), ("Trinquete", -956, -3754), ("Gadgetzan", -7122, -3790),
        ("Claro de la Luna", 7993, -2679), ("Vista Eterna", 6724, -4609), ("Theramore", -3825, -4516), ("Astranaar", 2690, -430)],
}

LINKS = {
    0: [("Ventormenta a Forjaz", (-8640, 600), (0, -4900, -1000), "Tranvía a Forjaz"), ("Menethil a Auberdine", (-3793, -782), (1, 6341, 558), "Barco a Auberdine"),
        ("Bahía a Trinquete", (-14406, 419), (1, -956, -3754), "Barco a Trinquete")],
    1: [("subir a Cima del Trueno", (-1290, 230), (1, -1197, 30), "ascensor"), ("Auberdine a Darnassus", (6341, 558), (1, 9950, 2280), "Barco a Aldea Rut'theran"),
        ("Theramore a Menethil", (-3825, -4516), (0, -3793, -782), "Barco a Puerto de Menethil")],
}


def runtime(ready=True, before="", folder="Trailwise"):
    """ready: con todo lo que aún no se ha estrenado (Core/Options.lua, LATER). before: Lua previo a cargar el addon.
    folder: carpeta desde la que se carga; la publicada es «Trailwise»."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
    g = lua.globals()
    g.debugprofilestop = lambda: time.perf_counter() * 1000
    lua.execute("Enum={CompressionMethod={Deflate=0}} C_EncodingUtil={} NS={} Trailwise={}")
    g.C_EncodingUtil.DecodeBase64 = lambda s: base64.b64decode(s).decode("latin-1")
    g.C_EncodingUtil.DecompressString = lambda s, m: zlib.decompress(s.encode("latin-1"), -15).decode("latin-1")
    lua.execute("""POS={} driver={} WARN={} C_Timer={After=function() end} C_AddOns={LoadAddOn=function() end} C_Minimap={GetViewRadius=function() return 100 end}
        UnitPosition=function() return POS[1],POS[2],0,POS[3] end
        GetUnitSpeed=function() return 7,7 end UnitLevel=function() return LEVEL or 30 end GetLocale=function() return "esES" end UnitFactionGroup=function() return "Alliance" end
        UnitOnTaxi=function() return FLYING end UnitClass=function() return "x",CLASS or "WARRIOR" end IsPlayerSpell=function(id) return id==SPELL end
        GetPlayerFacing=function() return FACING or 0 end GetCVar=function() return "0" end geterrorhandler=function() return error end
        SlashCmdList={} DEFAULT_CHAT_FRAME={AddMessage=function() end} CreateVector2D=function(x,y) return {x=x,y=y} end
        C_Map={GetBestMapForUnit=function() return 9 end,GetWorldPosFromMapPos=function(_,v) return POS[3],{GetXY=function() return v.x*1000,v.y*1000 end} end}
        local mt mt={__index=function(_,k)
            if k:match("^Create") then return function() return setmetatable({},mt) end end
            if k:match("^GetWidth") then return function() return 140 end end
            if k=="GetFrameLevel" then return function() return 1 end end
            if k=="IsShown" or k=="IsVisible" then return function(s) return s.on~=false end end
            if k=="Show" or k=="Hide" then return function(s) s.on=k=="Show" end end
            if k=="SetShown" then return function(s,v) s.on=v and true or false end end
            if k=="SetText" then return function(s,v) s.text=v end end
            if k=="SetScript" then return function(s,e,f) if e=="OnUpdate" then s.f=f driver=driver.f and driver or s end end end
            if k:match("^%u") then return function() end end end}
        CreateFrame=function(_,name) local f=setmetatable({},mt) if name then _G[name]=f end return f end
        UIParent=CreateFrame() Minimap=CreateFrame() WorldMapFrame=CreateFrame()""")
    lua.execute(before)
    g.FOLDER = folder
    for f in ("Locale", "Data", "Heap", "Search", "Camps", "Snags", "Polish", "Risk", "Guide", "Options", "Survey", "Line", "Arrow", "Minimap", "Points", "../Data/Taxi", "../Data/Links", "Links", "Taxi", "Map", "Corpse", "Campfire", "CampfireDiary", "CampfireNews", "Web", "Updates", "../Route/Plan", "../Route/Route", "../Route/Bar", "../Route/List", "../Route/Map", "Button", "Panel"):
        src = (ROOT / "Core" / f"{f}.lua").read_text(encoding="utf-8")
        lua.eval("function(s,n) return assert(loadstring(s,n))(FOLDER,NS) end")(src.encode("utf-8").decode("latin-1"), "@" + f)
    if ready:
        lua.execute("for key in pairs(NS.LATER) do NS.LATER[key]=nil end")
    return lua


def interface():
    """Puntos con la interfaz de TomTom, flecha y recorte del minimapa, sin datos de terreno."""
    lua = runtime()
    lua.execute("""POS[1],POS[2],POS[3]=0,0,7
        local N,seen=Trailwise,{}
        assert(TomTom.Trailwise,"ofrece la interfaz de TomTom")
        TomTom.RegisterCallback(seen,"WaypointRemoved",function(_,u) seen[u]=true end)
        local a=TomTom:AddWaypoint(9,0.1,0,{title="a",crazy=true})
        driver.f(driver,0.3)
        assert(N:Next()[1]==100 and N.title=="a","sin datos va en línea recta")
        assert(TrailwiseArrow.on and TrailwiseArrow.lines[3].text:match("^91 m .+ 15 s$") and TrailwiseArrow.lines[1].text=="a",tostring(TrailwiseArrow.lines[3].text))
        local b=TomTom:AddWaypoint(9,0.2,0,{title="b",crazy=true})
        assert(N.title=="b") TomTom:RemoveWaypoint(b) assert(seen[b] and N.title=="a")
        N:Follow(7,0,50,{owner="route",title="ruta"}) assert(N.title=="ruta")
        TomTom:AddWaypoint(9,0.3,0,{title="c",crazy=true}) assert(N.title=="ruta","la ruta manda")
        N:Stop("route") assert(N.title=="c","al soltarla vuelve el punto")
        SlashCmdList.TRAILWISE("clear") assert(not N:Next())
        -- De fantasma manda el cuerpo; lo que pida la ruta mientras tanto espera su turno.
        N:Follow(7,0,50,{owner="route",title="ruta"})
        C_DeathInfo={GetCorpseMapPosition=function() return {x=0.05,y=0} end} UnitIsGhost=function() return GHOST end
        GHOST=true NS.Corpse:Check() assert(N.owner=="corpse" and N.title=="Tu cuerpo")
        N:Follow(7,0,80,{owner="route",title="otra"}) N:SetText("otra","x") assert(N.title=="Tu cuerpo")
        GHOST=false NS.Corpse:Check() assert(N.owner=="route" and N.title=="otra" and N:Next()[2]==80)
        GHOST=true NS.Corpse:Check() N:Stop("route") GHOST=false NS.Corpse:Check() assert(not N.owner,"la ruta se apagó mientras tanto")
        -- Los puntos a mano vuelven al entrar de nuevo, con su orden.
        TomTom:AddWaypoint(9,0.1,0,{title="a",from="Nav/way",crazy=true}) TomTom:AddWaypoint(9,0.2,0,{title="b",from="Nav/map",crazy=false})
        TomTom:AddWaypoint(9,0.3,0,{title="c",from="Questie",crazy=false})
        local keep=TrailwiseCharDB.points assert(#keep==2 and keep[1].lead)
        SlashCmdList.TRAILWISE("clear") TrailwiseCharDB.points=keep NS.Points:Restore() assert(#NS.Points:List()==2 and N.title=="a")
        -- Mapa del mundo: posición, línea y marcas; las de la ruta de misiones las pinta ella con su número.
        local px,py=NS.Map.Place(9,7,250,500) assert(px==0.5 and py==0.25,tostring(px).." "..tostring(py)) assert(not NS.Map.Place(9,8,0,0))
        driver.f(driver,0.3)
        WorldMapFrame.GetCanvas=function() return WorldMapFrame end WorldMapFrame.GetMapID=function() return 9 end WorldMapFrame.GetSize=function() return 1000,700 end
        WorldMapFrame.GetCanvasScale=function() return 1 end
        MADE={} local make=CreateFrame CreateFrame=function(...) local f=make(...) MADE[#MADE+1]=f return f end
        NS.Map:Update() assert(#MADE==3 and MADE[2].uid.title=="a" and MADE[3].uid.title=="b",#MADE)
        local owns=NS.Route.Owns NS.Route.Owns=function(_,uid) return uid.title=="a" end local count=NS.Route.Version NS.Route.Version=function() return 99 end NS.Map:Update() assert(MADE[2].uid.title=="b" and MADE[3].on==false) NS.Route.Owns,NS.Route.Version=owns,count CreateFrame=make
        SlashCmdList.TRAILWISE("clear")
        -- Los giros se redondean sin mover los extremos ni salirse de la esquina.
        do
            local ox,oy={},{} local n=NS.Line.Curve({0,100,100},{0,0,100},3,10,ox,oy)
            assert(n>5 and ox[1]==0 and oy[1]==0 and ox[n]==100 and oy[n]==100)
            for i=2,n do
                assert(ox[i]>=ox[i-1] and oy[i]>=oy[i-1] and ox[i]<=100 and oy[i]>=0)
                assert(i==2 or i==n or math.abs(ox[i]-100)<=10 and oy[i]<=10,"la curva no pasa del radio")
            end
            assert(NS.Line.Curve({0,50,100},{0,0,0},3,10,ox,oy)==3 and NS.Line.Curve({0,0,5},{0,0,0},3,10,ox,oy)==3 and NS.Line.Curve({4},{4},1,10,ox,oy)==1)
            do  -- color y opacidad elegidos
                local look,old=NS.Line.Look("map"),TrailwiseDB TrailwiseDB={mapColor="green",mapAlpha=50}
                assert(NS.Line.Look("minimap")==look and NS.Line.GOLD[1]==1,"cada mapa, lo suyo") assert(NS.Line.Look("map")~=look and NS.Line.GOLD[1]==0.35)
                local alphas={} local function one(i) return setmetatable({SetAlpha=function(_,a) alphas[i]=a end},{__index=function() return function() end end}) end
                NS.Line.Draw({one(1),one(2)},nil,"CENTER",0,0,50,0,3,2.5,NS.Line.GOLD) assert(alphas[1]==0.25 and alphas[2]==0.5)
                -- Los tramos de después, más finos, apagados y por debajo del que toca seguir.
                local got={} local function spy(i) got[i]={} return setmetatable({SetThickness=function(_,v) got[i].wide=v end,SetVertexColor=function(_,r) got[i].red=r end,
                    SetDrawLayer=function(_,l,s) got[i].at=(l=="ARTWORK" and 100 or 0)+s end},{__index=function() return function() end end}) end
                NS.Line.Draw({spy(1),spy(2)},nil,"CENTER",0,0,50,0,3,2.5,NS.Line.SKY) NS.Line.Draw({spy(3),spy(4)},nil,"CENTER",0,0,50,0,3,2.5,NS.Line.SKY,nil,true)
                assert(got[4].at<got[1].at and got[3].at<got[4].at and got[1].at<got[2].at,"por debajo") assert(got[4].wide<got[2].wide and got[4].red<got[2].red,"más fino y apagado")
                TrailwiseDB=old assert(NS.Line.Look("map")==look and NS.Line.GOLD[1]==1)
            end
            do  -- ningún trozo queda más corto que gruesa es la línea
                local seen={} local one={SetVertexColor=function() end,SetAlpha=function() end,SetThickness=function() end,Show=function() end,SetDrawLayer=function() end,
                    SetStartPoint=function(_,_,_,x,y) seen[1],seen[2]=x,y end,SetEndPoint=function(_,_,_,x,y) seen[3],seen[4]=x,y end}
                NS.Line.Draw({one,one},nil,"CENTER",0,0,1,0,3,2.5,NS.Line.GOLD) assert(math.abs(seen[3]-seen[1]-6.5)<0.001 and math.abs(seen[1]+seen[3]-1)<0.001,"trozo corto")
                NS.Line.Draw({one,one},nil,"CENTER",0,0,50,0,3,2.5,NS.Line.GOLD) assert(seen[1]==0 and seen[3]==50)
            end
            n=NS.Line.Curve({0,10,0},{0,0,0},3,10,ox,oy) for i=1,n do assert(ox[i]==ox[i] and ox[i]>=0 and ox[i]<=10,"media vuelta") end
        end
        -- Al llegar se dice, y se apaga solo; si queda otro punto se sigue sin despedida.
        POS[1],POS[2],POS[3]=0,0,7
        TomTom:AddWaypoint(9,0.1,0,{title="lejos",crazy=true}) TomTom:AddWaypoint(9,0.005,0,{title="cerca",crazy=true})
        driver.f(driver,0.6) assert(N.title=="lejos") driver.f(driver,0.3) assert(TrailwiseArrow.lines[1].text=="lejos")
        SlashCmdList.TRAILWISE("clear") driver.f(driver,0.3) assert(not TrailwiseArrow.on,"quitarlo no es llegar")
        TomTom:AddWaypoint(9,0.005,0,{title="cerca",crazy=true}) driver.f(driver,0.6) driver.f(driver,0.3)
        assert(not N:Next() and TrailwiseArrow.on and TrailwiseArrow.lines[1].text=="cerca" and TrailwiseArrow.lines[2].text=="Has llegado" and TrailwiseArrow.art.on==false)
        assert(driver.on,"el reloj sigue hasta despedirse") for _=1,12 do driver.f(driver,0.3) end assert(not TrailwiseArrow.on and driver.on==false)
        TomTom:AddWaypoint(9,0.1,0,{title="otro",crazy=true}) driver.f(driver,0.3) assert(TrailwiseArrow.on and TrailwiseArrow.art.on and not TrailwiseArrow.done.on)
        SlashCmdList.TRAILWISE("clear")
        local x,y,n=NS.Points.Parse("45,2 61.8 Mi sitio") assert(x==0.452 and y==0.618 and n=="Mi sitio")
        x,y=NS.Points.Parse("45, 61") assert(x==0.45 and y==0.61)
        -- Zona de trabajo: el camino acaba en el borde y dentro no hay ni camino ni flecha.
        do
            local G,poly=Trailwise,{{80,-20},{120,-20},{120,20},{80,20}}
            G:Stop() POS[1],POS[2],POS[3]=0,0,7
            G:Follow(7,100,0,{owner="route",title="zona",detail="Barril 2/15"}) G:SetZone(poly) driver.f(driver,0.3)
            local p,at=G:Path() assert(#p==2 and at==2 and math.abs(p[2][1]-80)<0.1,"se corta en el borde")
            assert(not G:Inside() and G:Aim()[1]==100 and #G:Tail()==0)
            G:SetTail({{200,0}}) assert(#G:Tail()==1)
            POS[1]=85 driver.f(driver,0.3) driver.f(driver,0.05)
            assert(G:Inside() and G:Path()==nil and #G:Tail()==0,"dentro no se dibuja nada")
            assert(TrailwiseArrow.on and TrailwiseArrow.lines[3].text=="En la zona" and TrailwiseArrow.art.on==false)
            POS[1]=70 driver.f(driver,0.3) assert(G:Inside(),"en el borde no parpadea")
            POS[1]=50 driver.f(driver,1.2) assert(not G:Inside() and G:Path(),"al alejarse vuelve a guiar")
            driver.f(driver,0.3) assert(TrailwiseArrow.art.on and TrailwiseArrow.lines[3].text~="En la zona")
            local cut=G:Cut({{100,0},{110,0},{200,0},{300,0}},poly,{{250,-9},{350,-9},{350,9},{250,9}})
            assert(#cut==3 and math.abs(cut[1][1]-120)<0.1 and math.abs(cut[3][1]-250)<0.1)
            assert(#G:Cut({{100,0},{110,0}},poly,poly)==0)
            G:Stop() assert(not G:Inside() and not G:Zone())
        end
        local tx,ty={0,10,20},{0,0,0} local a,b=NS.Line.Trim(tx,ty,3,4,12) assert(a==1 and b==2 and tx[1]==4 and tx[2]==8)
        a,b=NS.Line.Trim({0,10},{0,0},2,6,6) assert(a>b,"un tramo más corto que el hueco no se dibuja")
        local c={NS.Mini.Clip(0,0,100,0,50)} assert(c[3]==50) assert(not NS.Mini.Clip(60,-9,60,9,50))
        c={NS.Mini.Clip(0,0,100,100,50,true)} assert(c[3]==50 and c[4]==50)""")
    runtime().execute("""
        do  -- el camino para antes de la parada, y no la marca si ya lo hace el juego
            local G,ends,made=Trailwise,{},0
            local pin,draw=NS.Line.Pin,NS.Line.Draw
            NS.Line.Pin=function() made=made+1 end NS.Line.Draw=function(_,_,_,_,_,x) ends[#ends+1]=x end
            local function update() for k in pairs(ends) do ends[k]=nil end NS.Mini:Update(1) return ends[#ends] end
            G:Stop() POS[1],POS[2],POS[3]=0,0,7
            G:Follow(7,0,-50,{owner="route",title="x",known=true}) driver.f(driver,0.3)
            assert(G:Known(),"parada conocida") made=0
            local x=update() assert(x and math.abs(x-(35-9))<0.1,tostring(x)) assert(made==0,"ahí la marca es la del juego")
            G:Stop() G:Follow(7,0,-60,{owner="route",title="y"}) driver.f(driver,0.3) assert(not G:Known() and update() and made==1)
            -- El tramo hasta la primera parada destaca; los siguientes, no.
            local later={} NS.Line.Draw=function(...) later[#later+1]=select(12,...) or false end
            local between=G.Between G.Between=function() return {points={{0,-60},{0,-20}}} end G:SetTail({{0,-20}}) NS.Mini:Update(1) G.Between=between
            assert(#later>1 and later[1]==false and later[#later]==true,"tramos de después")
            -- Solo se enseña el siguiente, y si ya se está en la parada es él el que destaca.
            local asked={} G.Between=function(_,_,x,y,z,w) asked[#asked+1]=w return {points={{x,y},{z,w}}} end
            G:SetTail({{0,-20},{0,60},{0,-90}}) for k in pairs(later) do later[k]=nil end NS.Mini:Update(1) assert(#asked==1 and asked[1]==-20,"solo el siguiente")
            G:Follow(7,0,-4,{owner="route",title="z",known=true}) driver.f(driver,0.3) G:SetTail({{0,-6},{0,60}})
            for k in pairs(later) do later[k]=nil end for k in pairs(asked) do asked[k]=nil end NS.Mini:Update(1) G.Between=between
            assert(#asked==1 and asked[1]==60 and #later>0 and later[1]==false,"en la parada, destaca el que sale de ella")
            -- El contorno de la zona va a trazos.
            local dashes={} NS.Line.Draw=function(_,_,_,x1,y1,x2,y2,wide) if wide==1.5 then dashes[#dashes+1]=math.abs(x2-x1)+math.abs(y2-y1) end end
            G:SetZone({{20,20},{20,-20},{-20,-20},{-20,20}}) NS.Mini:Update(1) assert(#dashes>=8) for _,d in ipairs(dashes) do assert(d<=5.001,d) end
            NS.Line.Pin,NS.Line.Draw=pin,draw G:Stop()
        end""")
    print("ok  puntos, flecha y minimapa")


def ajena():
    """Si la global de puntos ya es de otro addon, no se toca y Trailwise lleva sus propios puntos."""
    lua = runtime(before="""TrailwiseCharDB={points={{9,0.5,0,title="viejo",from="Nav/way",lead=true}}} TomTom={}""")
    lua.execute("""POS[1],POS[2],POS[3]=0,0,7
        assert(next(TomTom)==nil and not SlashCmdList.TRAILWISE)
        NS.Points:Restore() assert(Trailwise.title=="viejo" and #NS.Points:List()==1)""")
    print("ok  con los puntos de otro addon")


def stages():
    """Lo que se estrena en otra versión está apagado y sin anunciar en la publicada, y encendido en la de desarrollo."""
    lua = runtime(ready=False)
    lua.execute("""local N=Trailwise
        assert(N:Get("flights")==false and N:Get("links")==false and N:Get("camps")==false and N:Get("roads")=="always" and N:Get("spells")==false and N:Get("deadly")==false)
        TrailwiseDB={flights=true,arrowSize=120} assert(N:Get("flights")==false and N:Get("arrowSize")==120)
        -- Página de opciones: solo lo estrenado, sin secciones vacías.
        local rows,heads={},{} TrailwiseDB={}
        MinimalSliderWithSteppersMixin={Label={Right=1}} CreateSettingsListSectionHeaderInitializer=function(t) return t end
        BUTTONS={} CreateSettingsButtonInitializer=function(_,text,click) assert(type(click)=="function") BUTTONS[#BUTTONS+1]=text end
        C_AddOns.GetAddOnMetadata=function() return "Trailwise" end
        Settings={RegisterVerticalLayoutCategory=function(t) assert(t=="Trailwise") return {GetID=function() return 7 end},{AddInitializer=function(_,t) heads[#heads+1]=t end} end,
            RegisterProxySetting=function(_,id,kind,label,default,get,set) assert(kind=="boolean" and default==true and get()==true and set and #label>8) rows[id:match("_(%w+)$")]=label return {} end,
            RegisterAddOnSetting=function(_,id,key) rows[key]=id return {SetValueChangedCallback=function() end} end,CreateDropdown=function() end,CreateSlider=function() end,CreateCheckbox=function() end,
            CreateSliderOptions=function() return {SetLabelFormatter=function() end} end,RegisterAddOnCategory=function() end,OpenToCategory=function(id) OPENED=id end}
        NS.Panel:Build() assert(rows.updates and rows.arrow and rows.map and rows.route and rows.routeStops and not rows.routeAbroad and not rows.flights and not rows.roads and not rows.camps)
        assert(rows.updates=="Avisar de versiones nuevas" and rows.campfire and rows.campfireNotices and BUTTONS[1]=="Lo que viene" and BUTTONS[2]=="Abrir el diario" and #heads==5 and heads[1]=="Ruta de misiones",#heads..heads[1])
        SlashCmdList.TRAILWISEOPTIONS() assert(OPENED==7)
        local plain=CreateFrame CreateFrame=function(...) local f=plain(...) f.Inset=plain() return f end SlashCmdList.TRAILWISEOPTIONS("ayuda") local web=NS.OpenWeb("Trailwise","trailwise") assert(web.link=="https://campfire.techmarc.es/trailwise" and web.ideas.link=="https://campfire.techmarc.es/ideas/trailwise")""")
    lua = runtime(ready=False, folder="TrailwiseDev")
    lua.execute("""local N=Trailwise assert(N:Offered("camps") and N:Get("flights")==true and N:Get("roads")=="danger")
        TrailwiseDB={flights=false} assert(N:Get("flights")==false)""")
    print("ok  estrenos y página de opciones")


def cellars(lua):
    """Bajo Ventormenta hay suelo sin salida: el camino va por las calles, no en línea recta por debajo de las casas."""
    lua.execute("""local S,D=NS.Search,NS.Data local M=D.Map(0)
        for _,p in ipairs({{-8745,583},{-8814,362},{-8835,490},{-8816,660}}) do
            for _,s in ipairs(S.Floors(M,D.ToGrid(p[1],p[2]))) do assert(s[5]>80,p[1].." "..s[5]) end end
        local r=S.Route(0,-8745,583,-8814,362,1e9) assert(r and not r.partial and #r.points>12)
        for i=2,#r.points do local a,b=r.points[i-1],r.points[i] assert((a[1]-b[1])^2+(a[2]-b[2])^2<80^2,"tramo recto por debajo de las casas") end
        -- Entrañas solo se une al resto por ascensor y cuenta como sitio de verdad.
        local deep=false for _,s in ipairs(S.Floors(M,D.ToGrid(1595,188))) do deep=deep or s[5]<-30 end assert(deep,"Entrañas")""")
    lua.execute("""-- Una invasión de élites en Elwynn no está siempre; los bichos de la zona y los raros sueltos en su sitio, sí.
        local spots={} for i=0,9 do spots[#spots+1]={NS.Data.ToGrid(-9145-i*20,310-i*20)} end local M=NS.Data.Map(0)
        assert(NS.Camps.Event(M,spots,30) and NS.Camps.Event(M,spots,15) and not NS.Camps.Event(M,spots,7))""")
    print("ok  suelos ocultos bajo Ventormenta")


def spells(lua):
    """A un nivel bajo no se le manda por una zona mortal; el druida va a Claro de la Luna con su hechizo y vuelve volando."""
    lua.execute("""local N,shore,glade=Trailwise,{6341,558},{7848,-2216}
        local function ask(map,from,to)
            TrailwiseCharDB={taxi={}} NS.Taxi.air=nil N:Stop() N:Forget() POS[1],POS[2],POS[3]=from[1],from[2],map
            N:Follow(1,to[1],to[2],{title="fin",detail="Entregar"})
            for k=1,4000 do driver.f(driver,0.05) if N:Path() then break end end
            local _,text=N:Label() return text
        end
        local function cost(from,to)
            N:Stop() N:Forget() local done N:Survey(1,{from,to},{x=from[1],y=from[2]},function() done=true end)
            for k=1,20000 do driver.f(driver,0.05) if done then break end end
            return N:Cost(N.CostKey(from[1],from[2]),N.CostKey(to[1],to[2])),N:Cost(N.CostKey(to[1],to[2]),N.CostKey(from[1],from[2]))
        end
        LEVEL=60 local text=ask(1,shore,glade) assert(text=="Entregar",text)
        LEVEL=15 text=ask(1,shore,glade) assert(text:find("nivel 5%d"),text)
        local walk=cost(shore,glade)
        CLASS,SPELL="DRUID",18960
        text=ask(1,shore,glade) assert(text=="Usa Teletransporte a: Claro de la Luna",text)
        assert(N:Casting() and not N:Aim() and N:Landing()==nil and N:Remaining()<1500,N:Remaining())
        assert(TrailwiseArrow.on and TrailwiseArrow.art.on==false)
        local version=N:Version() for k=1,40 do POS[1]=POS[1]+1 driver.f(driver,0.05) end assert(N:Casting() and N:Version()==version,"moverse un poco no cambia nada")
        POS[1],POS[2]=7992,-2680 for k=1,200 do driver.f(driver,0.05) end
        assert(not N:Casting() and N:Aim() and TrailwiseArrow.art.on,"al llegar se sigue andando") local _,after=N:Label() assert(after=="Entregar",after)
        local go,back=cost(shore,glade) assert(go<2000 and go<walk/10 and back>go,go.." "..back)
        print("coste a Claro de la Luna: a pie",math.floor(walk),"con el hechizo",math.floor(go),"vuelta",math.floor(back))
        text=ask(1,glade,shore) assert(text=="Vuelo a Aldea Rut'theran",text)
        text=ask(1,{7992,-2680},glade) assert(text=="Entregar",text)
        text=ask(0,{-9462,62},glade) assert(text=="Usa Teletransporte a: Claro de la Luna",text)
        text=ask(0,{-9462,62},{2690,-430}) assert(text~="Usa Teletransporte a: Claro de la Luna",text)
        LEVEL,CLASS,SPELL=nil,nil,nil N:Stop() N:Forget()""")
    print("ok  hechizos y zonas mortales")


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    interface()
    ajena()
    stages()
    only = int(sys.argv[1]) if len(sys.argv) > 1 else None
    part = int(sys.argv[2]) if len(sys.argv) > 2 else None
    bad = 0
    for m, places in PLACES.items():
        if only is not None and m != only:
            continue
        lua = runtime()
        lua.eval("function(s) return assert(loadstring(s))() end")((ROOT / "Maps" / f"Trailwise_Map_{MAPS[m]}" / "Data.lua").read_text(encoding="latin-1"))
        run = lua.eval("""function(m,ax,ay,bx,by)
            local t,frames,worst,r,why=os.clock(),0,0
            local co=coroutine.create(function() return NS.Search.Route(m,ax,ay,bx,by) end)
            repeat local s=os.clock(); local ok,a,b=NS.Step(co); assert(ok,a); r,why=a,b; frames=frames+1; worst=math.max(worst,os.clock()-s) until coroutine.status(co)=="dead"
            local len,pts=0,r and r.points
            if pts then for i=2,#pts do len=len+math.sqrt((pts[i][1]-pts[i-1][1])^2+(pts[i][2]-pts[i-1][2])^2) end end
            return r and r.yards or -1,len,r and #pts or 0,r and r.detail or 0,(os.clock()-t)*1000,frames,worst*1000,why or "",collectgarbage("count")/1024 end""")
        t = time.time(); lua.eval(f"NS.Data.Map({m})"); print(f"mapa {m}: red en {(time.time()-t)*1000:.0f} ms")
        if part in (None, 1):
            a = places[0]
            for b in places[1:] + [places[0]]:
                o = a if b is not a else places[1]
                yd, ln, n, det, ms, fr, worst, why, mb = run(m, o[1], o[2], b[1], b[2])
                straight = ((o[1] - b[1]) ** 2 + (o[2] - b[2]) ** 2) ** 0.5
                ok = yd >= straight * 0.98 and det > 0
                bad += not ok
                print(f"{'ok ' if ok else 'MAL'} {o[0]} -> {b[0]}: {yd:.0f} yd, trazo {ln:.0f}, recta {straight:.0f}, {n} puntos ({det} finos), {ms:.0f} ms en {fr} fotogramas, máx {worst:.1f} ms, {mb:.0f} MB {why}")
            l = lua.eval("function(m,x,y,t) local l={} for _,p in ipairs(t) do l[#l+1]={p[1],p[2]} end local s=os.clock() local r=NS.Search.Distances(m,x,y,l) return (os.clock()-s)*1000,unpack(r) end")
            res = l(m, a[1], a[2], lua.table_from([lua.table_from(p[1:]) for p in places[1:]]))
            print("distancias", [round(v) for v in res[1:]], f"{res[0]:.0f} ms")
            # Un jugador que siempre camina hacia el siguiente giro tiene que llegar, y volver al camino si se le aparta.
            walk = lua.eval("""function(m,ax,ay,bx,by)
                POS[1],POS[2],POS[3]=ax,ay,m
                local N,t,worst,far=Trailwise,0,0,0
                N:Follow(m,bx,by,{})
                while t<6000 do
                    local s=os.clock() driver.f(driver,0.05) worst=math.max(worst,os.clock()-s) t=t+0.05
                    local p=N:Next()
                    if p then local dx,dy=p[1]-POS[1],p[2]-POS[2] local d=math.sqrt(dx*dx+dy*dy)
                        local step=math.min(d,0.7) if d>0 then POS[1],POS[2]=POS[1]+dx/d*step,POS[2]+dy/d*step far=far+step end end
                    if math.abs(t-60)<0.02 then POS[1],POS[2]=POS[1]+30,POS[2] end
                    if math.sqrt((POS[1]-bx)^2+(POS[2]-by)^2)<8 then return true,t,far,worst*1000 end
                end
                return false,t,far,0 end""")
            done, secs, far, worst = walk(m, places[0][1], places[0][2], places[1][1], places[1][2])
            print(f"caminar {places[0][0]} -> {places[1][0]}: {'llega' if done else 'NO LLEGA'}, {far:.0f} yd, {secs:.0f} s, fotograma peor {worst:.1f} ms")
            bad += not done
            legs = lua.eval("""function(m,t) local N=Trailwise N:Stop() POS[1],POS[2],POS[3]=t[1][1],t[1][2],m
                local n,frames=0,0
                for i=2,#t do N:Between(m,t[i-1][1],t[i-1][2],t[i][1],t[i][2]) end
                N:Follow(m,t[2][1],t[2][2],{})
                -- El trabajo se reparte por tiempo real: en un equipo lento hacen falta más fotogramas.
                for k=1,20 do
                    for j=1,1000 do driver.f(driver,0.02) end
                    n=0 for i=2,#t do local l=N:Between(m,t[i-1][1],t[i-1][2],t[i][1],t[i][2]) if l and l.yards>0 and #l.points>2 then n=n+1 end end
                    if n==#t-1 then break end
                end
                return n end""")(m, lua.table_from([lua.table_from(p[1:]) for p in places]))
            print(f"tramos entre paradas: {legs} de {len(places) - 1}")
            bad += legs != len(places) - 1
            # Andando y con encargos largos en la cola, el minimapa tiene que recibir pronto el tramo que le falta.
            ready = lua.eval("""function(m,t) local N=Trailwise N:Stop() N:Forget() POS[1],POS[2],POS[3]=t[1][1],t[1][2],m
                for i=2,#t do N:Between(m,t[1][1]+3,t[1][2],t[i][1],t[i][2]) end
                N:Follow(m,t[2][1],t[2][2],{}) N:SetTail({{t[3][1],t[3][2]}})
                for k=1,60*60 do driver.f(driver,1/60)
                    local p=N:Aim() if p then local dx,dy=p[1]-POS[1],p[2]-POS[2] local d=math.sqrt(dx*dx+dy*dy) if d>0 then POS[1],POS[2]=POS[1]+dx/d*0.12,POS[2]+dy/d*0.12 end end
                    local tail,goal=N:Tail()
                    if tail[1] and N:Between(m,goal.x,goal.y,tail[1][1],tail[1][2],true) then return k/60 end end
                return -1 end""")(m, lua.table_from([lua.table_from(p[1:]) for p in places]))
            print(f"minimapa: el tramo siguiente tarda {ready:.1f} s andando")
            bad += not 0 <= ready < 15
            # Una búsqueda abandonada a medio preparar los vuelos no puede dejarlos inservibles.
            cut = lua.eval("""function(m) NS.Data.Map(m) local air={nodes={},paths={},hops={},k=0.2} for id,n in pairs(NS.TaxiNodes) do if n[1]==m then air.nodes[#air.nodes+1]={id=id,x=n[2],y=n[3],board=100} end end
                local M=NS.Data.Map(m) M.walks=nil local a,b=air.nodes[1],air.nodes[2]
                local co=coroutine.create(function() return NS.Search.Route(m,a.x,a.y,b.x,b.y,1e9,air) end)
                for i=1,3 do NS.Step(co) end
                local r=NS.Search.Route(m,a.x,a.y,b.x,b.y,1e9,air) local n=0 for _ in pairs(air.spots) do n=n+1 end return n==#air.nodes end""")(m)
            print("vuelos tras una búsqueda cortada:", "completos" if cut else "INCOMPLETOS")
            bad += not cut
            # Enemigos, sitios donde se atasca y bajadas: el camino los tiene en cuenta y sigue sobre la malla.
            seen = lua.eval("""function(m,ax,ay,bx,by) local S,D,N=NS.Search,NS.Data,NS
                local M=D.Map(m) NS.Survey:Forget()
                local function route() local r=assert(S.Route(m,ax,ay,bx,by,1e9)) assert(not r.partial) return r end
                local function near(r,x,y) local best=1e9 local p=r.points for i=2,#p do local a,b=p[i-1],p[i] local dx,dy=b[1]-a[1],b[2]-a[2]
                    local l=dx*dx+dy*dy local t=l>0 and math.max(0,math.min(1,((x-a[1])*dx+(y-a[2])*dy)/l)) or 0
                    best=math.min(best,math.sqrt((a[1]+dx*t-x)^2+(a[2]+dy*t-y)^2)) end return best end
                local free=route() local p=free.points local half,x,y=0
                for i=2,#p do half=half+math.sqrt((p[i][1]-p[i-1][1])^2+(p[i][2]-p[i-1][2])^2) end
                half=half/2 for i=2,#p do local l=math.sqrt((p[i][1]-p[i-1][1])^2+(p[i][2]-p[i-1][2])^2)
                    if half<=l then local t=half/l x,y=p[i-1][1]+(p[i][1]-p[i-1][1])*t,p[i-1][2]+(p[i][2]-p[i-1][2])*t break end half=half-l end
                local gx,gz=D.ToGrid(x,y) local get=N.Camps.Get
                local field=N.Camps.Field({{gx,gz,30,false}},30) N.Camps.version=N.Camps.version+1
                N.Camps.Get=function() return field end local camp=near(route(),x,y)
                local weak=N.Camps.Field({{gx,gz,10,false}},30) assert(weak.At(gx,gz)==0,"los que no atacan no cuentan")
                N.Camps.Get=get N.Camps.version=N.Camps.version+1
                TrailwiseDB=TrailwiseDB or {} TrailwiseDB.snags={[m]={{x,y}}} local snag=near(route(),x,y) TrailwiseDB.snags=nil
                assert(near(route(),x,y)<1,"sin nada que esquivar vuelve al camino de antes")
                -- Bajada inventada del primer polígono al último.
                local a,b=free.ids[1],free.ids[#free.ids] local s=D.Sub(M,math.floor(a/D.POLYS))
                local sx,sz=D.ToGrid(ax,ay) local ex,ez=D.ToGrid(bx,by) local old=s.falls
                s.falls={[a%D.POLYS]={{b,sx,sz,ex,ez,5}}}
                local r=route() local drop=false for _,q in ipairs(r.points) do drop=drop or q.drop==5 end
                local back=S.Route(m,bx,by,ax,ay,1e9) local up=false for _,q in ipairs(back.points) do up=up or q.drop~=nil end
                TrailwiseDB.falls=false local off=route().yards TrailwiseDB.falls=nil s.falls=old
                return camp,snag,drop and not up and r.yards<free.yards and math.abs(off-free.yards)<1 end""")(m, *{0: (-9462, 62, -9462, 400), 1: (-452, -2651, -452, -2950)}[m])
            print(f"esquiva: enemigo a {seen[0]:.0f} yd, atasco a {seen[1]:.1f} yd, bajadas {'bien' if seen[2] else 'MAL'}")
            bad += seen[0] < 8 or seen[1] < 2.5 or not seen[2]
            # Quedarse corriendo sin avanzar hacia donde manda el camino se recuerda; pasar por allí lo borra.
            lua.execute("""TrailwiseDB.snags=nil local me={x=10,y=20,map=99} local hit=false
                for i=1,70 do hit=NS.Snags:Watch(me,{50,20},0.05) or hit end
                assert(hit and #TrailwiseDB.snags[99]==1 and NS.Snags:On(99),"se aprende el atasco")
                NS.Snags:Watch({x=12.5,y=20,map=99},{50,20},0.05) assert(#TrailwiseDB.snags[99]==0 and not NS.Snags:On(99),"se olvida al pasar")
                hit=false for i=1,70 do hit=NS.Snags:Watch(me,{-50,20},0.05) or hit end assert(not hit,"mirando a otro lado no cuenta")
                TrailwiseDB.snags=nil""")
            # Costes entre 40 sitios de una zona, para ordenar la ruta.
            rnd = random.Random(3)
            spots = [[places[1][1] + rnd.uniform(-1200, 1200), places[1][2] + rnd.uniform(-1200, 1200)] for _ in range(40)]
            got = lua.eval("""function(m,t) local N=Trailwise N:Stop() N:Forget() local l={} for i=1,#t do l[i]={t[i][1],t[i][2]} end
                local s,ready,n,worst=os.clock(),false,0,0 N:Survey(m,l,{x=l[1][1]+50,y=l[1][2]},function() ready=true end)
                while not ready and n<20000 do local c=os.clock() driver.f(driver,0.016) worst=math.max(worst,os.clock()-c) n=n+1 end
                local known,short=0,0 for i=1,#l do for j=1,#l do if i~=j then local c=N:Cost(N.CostKey(l[i][1],l[i][2]),N.CostKey(l[j][1],l[j][2]))
                    if c then known=known+1 if c<math.sqrt((l[i][1]-l[j][1])^2+(l[i][2]-l[j][2])^2)*0.5-60 then short=short+1 end end end end end
                return ready,n,(os.clock()-s)*1000,worst*1000,known,short,N:Cost(nil,N.CostKey(l[2][1],l[2][2])) and true or false,NS.Survey.problem or "" end""")(m, lua.table_from([lua.table_from(p) for p in spots]))
            print(f"costes entre 40 sitios: {got[1]} fotogramas, {got[2]:.0f} ms de trabajo, peor {got[3]:.0f} ms, {got[4]} pares, {got[5]} imposibles {got[7]}")
            bad += not got[0] or got[4] < 1560 or got[5] > 0 or not got[6]
            if m == 0:
                cellars(lua)
            if m == 1:
                spells(lua)
                lua.execute("""local top=false for _,s in ipairs(NS.Search.Floors(NS.Data.Map(1),NS.Data.ToGrid(-1285,185))) do top=top or s[5]>120 end assert(top,"Cima del Trueno")""")
            # Los enlaces fijos se usan aunque el viaje sea corto, y desde otro continente se va al embarque.
            for name, o, d, want in LINKS[m]:
                got = lua.eval("""function(m,ax,ay,dm,bx,by) TrailwiseCharDB={taxi={}} NS.Taxi.air=nil local N=Trailwise N:Stop() N:Forget() POS[1],POS[2],POS[3]=ax,ay,m
                    N:Follow(dm,bx,by,{title="fin"}) for k=1,4000 do driver.f(driver,0.05) if N:Path() then break end end
                    local _,t=N:Label() return t or "" end""")(m, o[0], o[1], d[0], d[1], d[2])
                got = got.encode("latin-1").decode("utf-8")
                print(f"{'ok ' if want in got else 'MAL'} enlace {name}: «{got}»")
                bad += want not in got
        if part in (None, 2):
            # Con todos los vuelos conocidos: anda al maestro, vuela y sigue andando desde allí.
            air = lua.eval("""function(m,ax,ay,bx,by)
                TrailwiseCharDB={taxi={}} for id in pairs(NS.TaxiNodes) do TrailwiseCharDB.taxi[id]=true end
                NS.Taxi.air=nil
                local N=Trailwise N:Stop() N:Forget() POS[1],POS[2],POS[3]=ax,ay,m N:Follow(m,bx,by,{title="fin"})
                local t,flights,label,worst=0,0,"",0
                while t<4000 do
                    local s=os.clock() driver.f(driver,0.05) worst=math.max(worst,os.clock()-s) t=t+0.05
                    local P,at=N:Path() local p=N:Aim()
                    if p then
                        local _,name,final=N:Label()
                        if final then label=name end
                        local dx,dy=p[1]-POS[1],p[2]-POS[2] local d=math.sqrt(dx*dx+dy*dy)
                        if d>0 then POS[1],POS[2]=POS[1]+dx/d*math.min(d,0.7),POS[2]+dy/d*math.min(d,0.7) end
                        if final and P[at+1] and P[at+1].fly and d<3 then
                            local k=at+1 while P[k+1] and P[k+1].fly do k=k+1 end
                            FLYING=true for i=1,40 do driver.f(driver,0.05) end
                            POS[1],POS[2]=P[k][1],P[k][2] FLYING=nil if P[k].fly>0 then flights=flights+1 end end
                    end
                    if math.sqrt((POS[1]-bx)^2+(POS[2]-by)^2)<8 then TrailwiseCharDB={taxi={}} NS.Taxi.air=nil N:Forget() return true,flights,label,t,worst*1000 end
                end
                return false,flights,label,t,worst*1000 end""")
            done, flights, label, secs, worst = air(m, places[0][1], places[0][2], places[2][1] , places[2][2]) if m == 0 else air(m, places[7][1], places[7][2], places[5][1], places[5][2])
            print(f"con vuelos: {'llega' if done else 'NO LLEGA'}, {flights} vuelo(s), «{label.encode('latin-1').decode('utf-8')}», {secs:.0f} s andando, fotograma peor {worst:.0f} ms")
            bad += not done or flights != 1
            # Andando torcido (hasta ~20 yd a los lados) la flecha no puede mandar hacia atrás.
            crooked = lua.eval("""function(m,ax,ay,bx,by)
                POS[1],POS[2],POS[3]=ax,ay,m
                local N,t,back,turns,n,old=Trailwise,0,0,0,0,nil
                N:Stop() N:Follow(m,bx,by,{})
                while t<6000 do
                    driver.f(driver,0.05) t=t+0.05
                    local p=N:Aim()
                    local P,at=N:Path() local q=P and P[at+1]
                    if q and q.fly and math.sqrt((P[at][1]-POS[1])^2+(P[at][2]-POS[2])^2)<6 then POS[1],POS[2],p,old=q[1],q[2],nil,nil end
                    if p then
                        local want=math.atan2(p[2]-POS[2],p[1]-POS[1])
                        if old then local d=math.abs((want-old+math.pi)%(2*math.pi)-math.pi) n=n+1
                            if d>math.pi*0.55 then back=back+1 if TRACE then TRACE(POS[1],POS[2],t) end end turns=turns+d end
                        old=want
                        local go=want+0.7*math.sin(t*0.45)
                        POS[1],POS[2]=POS[1]+math.cos(go)*0.7,POS[2]+math.sin(go)*0.7
                    end
                    if math.sqrt((POS[1]-bx)^2+(POS[2]-by)^2)<10 then return true,back,turns*180/math.pi/t end
                end
                return false,back,0 end""")
            for b in places[1:4]:
                done, back, turning = crooked(m, places[0][1], places[0][2], b[1], b[2])
                print(f"torcido {places[0][0]} -> {b[0]}: {'llega' if done else 'NO LLEGA'}, {back} saltos hacia atrás, giro medio {turning:.1f} grados/s")
                bad += not done or back > 10  # por un desfiladero salen de 1 a 9, según cómo caiga el reparto por fotogramas
            # Tramos al azar a todo detalle: ningún punto del trazo puede quedar fuera de la malla.
            check = lua.eval("""function(m,ax,ay,bx,by)
                local S,D=NS.Search,NS.Data
                local r=S.Route(m,ax,ay,bx,by,1e9) if not r or r.partial then return -1,0,0,0,0 end
                local M,out,n,p,wx,wy=D.Map(m),0,0,r.points
                for i=2,#p-(p[#p].off and 1 or 0) do local a,b=p[i-1],p[i] local l=math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2)
                    for k=0,b.drop and -1 or math.floor(l/2) do local t=k*2/math.max(l,2) n=n+1
                        local h=S.Locate(M,D.ToGrid(a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t))[1]
                        if not h or h[2]>1.2 then out=out+1 wx,wy=a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t end end end
                return n,out,wx or 0,wy or 0,r.detail-#p end""")
            rnd, seen, off, none = random.Random(7), 0, 0, 0
            for _ in range(60):
                p = rnd.choice(places)
                q = [p[1] + rnd.uniform(-900, 900), p[2] + rnd.uniform(-900, 900)]
                n, out, wx, wy, rest = check(m, p[1], p[2], *q)
                if n < 0:
                    none += 1
                    continue
                seen, off = seen + n, off + out
                if out:
                    print(f"  fuera {out}/{n}: {p[0]} -> {q[0]:.0f},{q[1]:.0f} en {wx:.0f},{wy:.0f}")
            print(f"trazo: {off} de {seen} puntos fuera de la malla; {none} destinos sin camino")
            bad += off > seen * 0.002
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
