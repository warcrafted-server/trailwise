#!/usr/bin/env python3
"""Lo que se apunta mientras se juega y el enlace para compartirlo."""
import base64
import random
import re
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from nav import runtime  # noqa: E402

lua = runtime(before="""
    NOW,CLOCK,MSG,LOG,GUID,AT,SECRET=1e9,100,{},{},{},{9,0.5,0.5},{}
    time=function() return NOW end GetTime=function() return CLOCK end issecretvalue=function(v) return SECRET[v] or false end
    C_Map.GetBestMapForUnit=function() return AT[1] end
    C_Map.GetPlayerMapPosition=function() return AT[2] and {GetXY=function() return AT[2],AT[3] end} end
    C_Timer={After=function(_,f) f() end} UnitGUID=function(u) return GUID[u] end UnitIsDead=function() return DEAD end
    GetQuestID=function() return QUEST end GetNumLootItems=function() return 1 end GetLootSourceInfo=function() return GUID.loot end
    C_QuestLog={GetNumQuestLogEntries=function() return #LOG end,GetInfo=function(i) return LOG[i] end,GetQuestObjectives=function(id) return OBJ[id] end}
    GetBuildInfo=function() return "1.60.1","70009" end C_AddOns.GetAddOnMetadata=function() return "0.2.0" end
    IsResting=function() return REST end InCombatLockdown=function() return FIGHT end IsInInstance=function() return false end
    IsControlKeyDown=function() return true end IsMetaKeyDown=function() return false end TrailwiseDB={}
    function set(n) OBJ={[99900]={{type="monster",numFulfilled=n[1]},{type="item",numFulfilled=n[2]}}} end LOG={{questID=99900}} set({0,0})
""")


def comprimir(texto, _):
    z = zlib.compressobj(9, zlib.DEFLATED, -15)
    return (z.compress(texto.encode("latin-1")) + z.flush()).decode("latin-1")


def abrir(codigo):
    """Lo que hará la web: el texto original de un enlace."""
    assert re.fullmatch(r"trailwise\.1z\.[\w-]+", codigo), codigo[:80]
    datos = codigo[len("trailwise.1z."):]
    return zlib.decompress(base64.urlsafe_b64decode(datos + "=" * (-len(datos) % 4)), -15).decode("latin-1")


lua.globals().C_EncodingUtil.CompressString = comprimir
lua.globals().C_EncodingUtil.EncodeBase64 = lambda s: base64.b64encode(s.encode("latin-1")).decode()
azar = random.Random(1)
lua.globals().AZAR = lambda n: azar.randrange(n)
lua.execute("""
    -- Solo las plantillas que se han visto funcionar en este cliente.
    local REAL={ButtonFrameTemplate=1,InputBoxTemplate=1,UICheckButtonTemplate=1,UIPanelButtonTemplate=1}
    local plain=CreateFrame CreateFrame=function(...) local t=select(4,...) assert(not t or REAL[t],t) local f=plain(...) f.Inset=plain() return f end
    local L,S,W=NS.Learn,NS.Share,NS.World
    W[99901]="a!9,500,500,n1;1:9,500,500,n1"
    -- Quien da la misión: su sitio y quién es. Lo que ya está completo no se apunta; lo incompleto, sí.
    GUID.npc="Creature-0-1-2-3-77-000ABC" QUEST=99900 L:OnEvent("QUEST_DETAIL") assert(L:Count()==1)
    L:OnEvent("QUEST_DETAIL") assert(L:Count()==1,"repetido")
    QUEST=99901 L:OnEvent("QUEST_DETAIL") assert(L:Count()==1,"ya lo teníamos")
    assert(L:Add(99901,"1",{9,100,100,""}) and L:Count()==2)
    -- Una misión que comparte otro jugador no dice dónde está quien la da, y del jugador no queda nada.
    GUID.npc="Player-4465-01234567" QUEST=99902 L:OnEvent("QUEST_DETAIL") assert(L:Count()==2 and L.Source(GUID.npc)==nil)
    GUID.npc="GameObject-0-1-2-3-55-000ABC" L:OnEvent("QUEST_COMPLETE") assert(TrailwiseDB.world.found["99902.t"][1][4]=="o55")

    -- Objetivos: al entrar no cuentan, luego sí, con quién lo dio.
    L:OnEvent("PLAYER_ENTERING_WORLD") L:OnEvent("QUEST_LOG_UPDATE") set({3,0}) L:OnEvent("QUEST_LOG_UPDATE") assert(L:Count()==3,"recién entrado")
    CLOCK=200 DEAD=true GUID.target="Creature-0-1-2-3-88-000ABC" AT={9,0.2,0.3} set({4,0}) L:OnEvent("QUEST_LOG_UPDATE")
    local p=TrailwiseDB.world.found["99900.1"][1] assert(p[1]==9 and p[2]==200 and p[3]==300 and p[4]=="n88")
    AT={9,0.205,0.3} set({5,0}) L:OnEvent("QUEST_LOG_UPDATE") assert(#TrailwiseDB.world.found["99900.1"]==1,"mismo sitio")
    GUID.loot="GameObject-0-1-2-3-66-000ABC" L:OnEvent("LOOT_OPENED") set({5,1}) L:OnEvent("QUEST_LOG_UPDATE")
    assert(TrailwiseDB.world.found["99900.2"][1][4]=="o66")
    -- Un contador oculto no es un cero: al volver a verse no cuenta como avance.
    SECRET[4242]=true set({4242,1}) L:OnEvent("QUEST_LOG_UPDATE") AT={9,0.6,0.6} set({5,1}) L:OnEvent("QUEST_LOG_UPDATE") assert(#TrailwiseDB.world.found["99900.1"]==1,"oculto")
    -- Del banco no se aprende nada; dentro de una mazmorra no hay sitio; una posición oculta no se guarda.
    BankFrame=CreateFrame() set({5,2}) AT={9,0.9,0.9} L:OnEvent("QUEST_LOG_UPDATE") BankFrame=nil assert(#TrailwiseDB.world.found["99900.2"]==1)
    AT={9} set({5,3}) L:OnEvent("QUEST_LOG_UPDATE") SECRET[0.77]=true AT={9,0.77,0.1} set({5,4}) L:OnEvent("QUEST_LOG_UPDATE")
    assert(#TrailwiseDB.world.found["99900.2"]==1)
    AT={9,0.1,0.9} for i=1,20 do L:Add(99903,"1",{9,i*40,10,""}) end assert(#TrailwiseDB.world.found["99903.1"]==5,"tope por dato")

    -- El aviso: descansando, sin combate, con bastante que compartir y nunca antes de tiempo.
    TrailwiseDB.world.found={} for q=990000,990019 do L:Add(q,"a",{9,500,500,"n1"}) end
    REST=true assert(not S:Due(),"recién instalado") NOW=NOW+86400 assert(S:Due())
    FIGHT=true assert(not S:Due()) FIGHT=false REST=false assert(not S:Due()) REST=true
    TrailwiseDB.shareNotice=false assert(not S:Due()) TrailwiseDB.shareNotice=nil
    S:Try() assert(S.frame:IsShown() and S.frame.text.text:find("20",1,true) and S.frame.yes:IsShown() and S.frame.never:IsShown())
    assert(not S:Due(),"ya se ha avisado") NOW=NOW+4*86400 assert(not S:Due()) NOW=NOW+86400 assert(not S:Due(),"uno por sesión") CampfireAsked=nil assert(S:Due())

    -- El enlace: al copiarlo se dan por enviados y no se vuelven a apuntar; el último se puede recuperar.
    S:Link() CODE=S.code assert(S.frame.box.text==S.URL.."#"..CODE and not S.frame.never:IsShown() and L:Count()==20)
    S:Copied() assert(L:Count()==0 and not S:Due() and not L:Add(990000,"a",{9,505,500,"n1"}))
    S:Copied() S:Link() assert(S.frame.box.text==S.URL.."#"..CODE,"el último")
    -- Una versión nueva que ya lo trae completo: se olvida.
    W[990000]="a!9,500,500,n1" L:Prune() assert(not TrailwiseDB.world.sent["990000.a"] and TrailwiseDB.world.sent["990001.a"])
    -- Muchos: van por tandas.
    for q=992000,993199 do L:Add(q,"a",{1429,AZAR(1000),AZAR(1000),"n"..AZAR(270000)}) end S:Link() LONG=S.code
    S:Copied() assert(L:Count()==200 and S.frame.yes:IsShown() and S.frame.yes.text=="Siguiente" and S.frame.text.text:find("200",1,true))
    S:Link() S:Copied() assert(L:Count()==0 and not S.frame.yes:IsShown())
    -- Un cliente que no sepa comprimir manda el texto tal cual.
    L:Add(994000,"a",{9,1,1,""}) local keep=C_EncodingUtil.CompressString C_EncodingUtil.CompressString=nil assert(L:Code():find("^trailwise%.1%.0%.2%.0~")) C_EncodingUtil.CompressString=keep
    -- Apagarlo borra lo apuntado y deja de apuntar. Con otro addon que lo configure, sigue apuntando.
    TrailwiseDB.share=false Trailwise:Changed("share") assert(TrailwiseDB.world==nil) QUEST=99950 GUID.npc="Creature-0-1-2-3-77-000ABC"
    L:OnEvent("QUEST_DETAIL") assert(L:Count()==0) TrailwiseDB.share=nil
    Trailwise:Configure({}) L:OnEvent("QUEST_DETAIL") assert(L:Count()==1) Trailwise:Release()
""")
code, long = str(lua.globals().CODE), str(lua.globals().LONG)
texto = abrir(code)
assert re.fullmatch(r"0\.2\.0~70009~[0-9a-f]{8}(~\d+\.\w+\.\d+\.\d+\.\d+\.(?:[no]\d+)?)+", texto), texto
assert abrir(long).count("~") == 1002 and len(long) < 18000, len(long)
print(f"ok  apuntar y compartir ({len(code)} caracteres con 20 sitios, {len(long)} con 1000)")

# Quien instala el addon suelto puede compartir, y se puede apagar.
suelto = runtime(ready=False)
suelto.execute("assert(Trailwise:Get('share') and Trailwise:Get('shareNotice'))")
suelto.execute("TrailwiseDB={share=false} assert(not Trailwise:Get('share') and not NS.Share:Due())")
assert suelto.eval("NS.Share.URL").startswith("https://"), "falta la dirección pública de la web"

# Sin comandos: el botón del minimapa ofrece compartir, y los puntos solo cuando los hay.
suelto.execute("""
    local shown={} GameTooltip=CreateFrame() TrailwiseDB={} POS={0,0,0}
    MenuUtil={CreateContextMenu=function(_,fill) shown={} fill(nil,{CreateTitle=function() end,CreateButton=function(_,text,run) shown[#shown+1]={text,run} end}) end}
    local function menu() NS.Button:Menu() local names={} for i,one in ipairs(shown) do names[i]=one[1] end return table.concat(names,"|") end
    NS.Button:Apply() local first=menu() assert(first=="Activar la ruta de misiones|Compartir lo descubierto|Guía con imágenes|Opciones",first)
    TomTom:AddWaypoint(9,0.1,0.1,{title="a",crazy=true}) TomTom:AddWaypoint(9,0.2,0.2,{title="b",crazy=true})
    local some=menu() assert(some=="Activar la ruta de misiones|Compartir lo descubierto|Quitar el punto al que voy|Quitar todos los puntos|Guía con imágenes|Opciones",some)
    shown[4][2]() assert(#NS.Points:List()==0 and menu()==first)
    TrailwiseDB.share=false assert(menu()=="Activar la ruta de misiones|Guía con imágenes|Opciones")
""".encode("utf-8").decode("latin-1"))
print("ok  botón del minimapa")

# Los datos incluidos salen solo de lo observado y tienen la forma que lee el addon.
mundo = (Path(__file__).resolve().parents[1] / "Data" / "World.lua").read_text(encoding="utf-8")
sitio = r"\d+,\d{1,4},\d{1,4},(?:[no]\d+)?"
filas = re.findall(r'^\[\d+\]="(.*)",$', mundo, re.M)
assert len(filas) > 400 and all(re.fullmatch(rf"(?:\w+[!:]{sitio}(?:/{sitio})*;?)+", fila) for fila in filas)
print(f"ok  datos del mundo ({len(filas)} misiones)")
