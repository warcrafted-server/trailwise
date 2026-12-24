local _, NS = ...

-- De fantasma, la flecha lleva hasta el cuerpo por el terreno; al resucitar se sigue con lo que se estaba haciendo.
local Corpse = {}
NS.Corpse = Corpse

local Nav = _G.Trailwise
local T = NS.T
local TRIES = 5         -- el juego tarda un momento en saber dónde ha quedado el cuerpo

local function place()
    local map = C_Map.GetBestMapForUnit("player")
    local at = map and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_DeathInfo.GetCorpseMapPosition(map)
    if not at then return end
    local instance, world = C_Map.GetWorldPosFromMapPos(map, at)
    if instance and world then return instance, world:GetXY() end
end

function Corpse:Check(tries)
    if not Nav:Get("corpse") or not UnitIsGhost or not UnitIsGhost("player") then return Nav:Stop("corpse") end
    local ok, instance, x, y = pcall(place)
    if ok and instance then
        Nav:Follow(instance, x, y, { owner = "corpse", title = T("Tu cuerpo", "Your corpse") })
    elseif (tries or 1) < TRIES then
        C_Timer.After(1, function() Corpse:Check((tries or 1) + 1) end)
    end
end

local events = CreateFrame("Frame")
if events.RegisterEvent then
    for _, event in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function() C_Timer.After(0.5, function() Corpse:Check() end) end)
end
