#!/usr/bin/env python3
"""El diario del explorador dentro de Trailwise: el menú, lo que se apuntaba antes y lo que se había apagado.

El módulo (Core/Campfire*.lua) es igual en todos los addons y sus pruebas están en addon-kit.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from nav import runtime  # noqa: E402

lua = runtime(ready=False, before="""
    time=function() return 1e9 end GetTime=function() return 100 end date=function() return "261228" end
    C_AddOns={GetAddOnMetadata=function() return "0.4.0" end} C_Timer={After=function() end,NewTicker=function() end}
    IsResting=function() return false end InCombatLockdown=function() return false end IsInInstance=function() return false end
    GetNumGroupMembers=function() return 0 end
    TrailwiseDB={shareNotice=false,arrowSize=120,world={id="0123abcd",found={["7.a"]={{1429,100,200,"n5"}}},sent={}}}
""")
lua.execute("""
    local shown={} GameTooltip=CreateFrame() POS={0,0,0}
    MenuUtil={CreateContextMenu=function(_,fill) shown={} fill(nil,{CreateTitle=function() end,CreateButton=function(_,text,run) shown[#shown+1]={text,run} end}) end}
    local function menu() NS.Button:Menu() local names={} for i,one in ipairs(shown) do names[i]=one[1] end return table.concat(names,"|") end
    NS.Button:Apply() assert(menu()=="Activar la ruta de misiones|Guía y lo que viene|Opciones","antes de entrar al mundo")
    CampfireData.leader=NS.Campfire NS.Campfire.Start()
    local first=menu() assert(first=="Activar la ruta de misiones|Diario del explorador|Compartir lo descubierto (1)|Guía y lo que viene|Opciones",first)
    TomTom:AddWaypoint(9,0.1,0.1,{title="a",crazy=true}) TomTom:AddWaypoint(9,0.2,0.2,{title="b",crazy=true})
    local some=menu() assert(some:find("(1)|Quitar el punto al que voy|Quitar todos los puntos|",1,true),some)
    shown[5][2]() assert(#NS.Points:List()==0 and menu()==first)
    local db=TrailwiseDB assert(db.campfire.id=="0123abcd" and db.campfire.quiet and not db.campfire.off and db.world==nil and db.shareNotice==nil and db.arrowSize==120)
    local options=NS.Campfire.Options() assert(options[1][4]()==true and options[2][4]()==false)
    options[1][5](false) assert(not NS.CampfireDo.IsOn() and NS.CampfireDo.Count()==0)
""".encode("utf-8").decode("latin-1"))
print("ok  diario del explorador en el menú y en las opciones")
