local _, NS = ...

-- Apunta los sitios de misiones que faltan en Data/World.lua: quién las da, quién las recoge y dónde sube cada objetivo.
-- No sale nada del ordenador: lo apuntado solo se envía si el jugador lo comparte (Share.lua). Nunca se guarda nada del
-- personaje, el reino, la hermandad ni otros jugadores.
local Learn = {}
NS.Learn = Learn

local Nav = _G.Trailwise
local NEAR = 15         -- milésimas de mapa: más cerca es el mismo sitio (igual que en tools/mundo.py)
local PLACES = 5        -- sitios por dato
local MAX = 5000        -- datos guardados sin enviar
local BATCH = 1000      -- datos por enlace: unos 16.000 caracteres comprimidos; si hay más, van en el siguiente
local SETTLE = 10       -- al entrar, los contadores llegan de cero a su valor: eso no es avanzar
local LOOT = 5          -- segundos en que un avance se atribuye al último botín

local function clean(value) if value ~= nil and not NS.Secret(value) then return value end end

local function store()
    local db = NS.DB()
    db.world = db.world or { found = {}, sent = {} }
    return db.world
end
Learn.Store = store

local function on() return not Nav.integrated and Nav:Get("share") end

-- Cierto si de ese dato ya no hace falta nada.
function Learn.Complete(quest, kind)
    local entry = NS.World[quest]
    return entry ~= nil and (";" .. entry):find(";" .. kind .. "!", 1, true) ~= nil
end

local function has(places, place)
    for _, one in ipairs(places or {}) do
        if one[1] == place[1] and (one[2] - place[2]) ^ 2 + (one[3] - place[3]) ^ 2 < NEAR ^ 2 then return true end
    end
end

function Learn:Count()
    local count = 0
    for _, places in pairs(store().found) do count = count + #places end
    return count
end

function Learn:Add(quest, kind, place)
    if not place or Learn.Complete(quest, kind) then return end
    local world, key = store(), quest .. "." .. kind
    local found, sent = world.found[key], world.sent[key]
    if has(found, place) or has(sent, place) then return end
    if #(found or {}) + #(sent or {}) >= PLACES or self:Count() >= MAX then return end
    found = found or {}
    world.found[key] = found
    found[#found + 1] = place
    return true
end

-- Tras actualizar el addon: lo que ya viene completo no se vuelve a pedir ni hace falta recordarlo.
function Learn:Prune()
    local world = store()
    for _, list in ipairs({ world.found, world.sent }) do
        for key in pairs(list) do
            local quest, kind = key:match("^(%d+)%.(%w+)$")
            if not quest or Learn.Complete(tonumber(quest), kind) then list[key] = nil end
        end
    end
end

function Learn:Wipe() NS.DB().world = nil end

-- «n123» si es un PNJ, «o123» si es un objeto. De un jugador no se guarda nada.
local function source(guid)
    guid = clean(guid)
    if type(guid) ~= "string" then return end
    local kind, id = guid:match("^(%a+)%-.-%-(%d+)%-%x+$")
    if kind == "Creature" or kind == "Vehicle" then return "n" .. id end
    if kind == "GameObject" then return "o" .. id end
end
Learn.Source = source

local function here(who)
    local map = clean(C_Map.GetBestMapForUnit("player"))
    local position = map and C_Map.GetPlayerMapPosition(map, "player")
    if not position then return end
    local x, y = position:GetXY()
    x, y = clean(x), clean(y)
    if not x or not y or (x == 0 and y == 0) then return end
    return { map, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5), who or "" }
end

-- Comprimido y apto para una dirección, o tal cual si el cliente no sabe comprimir.
local function pack(text)
    local util, method = _G.C_EncodingUtil, Enum.CompressionMethod
    if util and util.CompressString and util.EncodeBase64 and method then
        local ok, packed = pcall(function() return util.EncodeBase64(util.CompressString(text, method.Deflate)) end)
        if ok and type(packed) == "string" then
            return "trailwise.1z." .. packed:gsub("[+/=]", { ["+"] = "-", ["/"] = "_", ["="] = "" })
        end
    end
    return "trailwise.1." .. text
end

-- Texto para enviar: «trailwise.1.versión~compilación~instalación~misión.clase.mapa.x.y.quién~…» (1z: comprimido). Todo son
-- números de misiones y de sitios. «instalación» es un número al azar para no contar dos veces al mismo; no dice quién es.
function Learn:Code()
    local world, lines, batch = store(), {}, {}
    if not world.id then
        local digits = {}
        for index = 1, 8 do digits[index] = string.format("%x", math.random(0, 15)) end
        world.id = table.concat(digits)
    end
    local keys = {}
    for key in pairs(world.found) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        for _, place in ipairs(world.found[key]) do
            if #lines < BATCH then
                lines[#lines + 1] = key .. "." .. table.concat(place, ".")
                batch[#batch + 1] = { key, place }
            end
        end
    end
    if #lines == 0 then return nil, 0 end
    local version = C_AddOns.GetAddOnMetadata("Trailwise", "Version") or C_AddOns.GetAddOnMetadata("TrailwiseDev", "Version") or "0"
    return pack(table.concat({ version, (select(2, GetBuildInfo())), world.id, table.concat(lines, "~") }, "~")), #lines, batch
end

-- El jugador ha copiado ese envío: no se le vuelve a pedir. Se conserva el texto por si no llegó a pegarlo.
function Learn:Taken(code, batch)
    local world = store()
    for _, item in ipairs(batch) do
        local key, place = item[1], item[2]
        local found = world.found[key] or {}
        for index = #found, 1, -1 do if found[index] == place then table.remove(found, index) end end
        if #found == 0 then world.found[key] = nil end
        world.sent[key] = world.sent[key] or {}
        table.insert(world.sent[key], place)
    end
    world.last = code
end

local counts, quiet, pending = {}, 0, false
local loot, looted

local function shown(name) return _G[name] and _G[name]:IsShown() end

local function advanced(quest, index, kind)
    -- Sacar objetos del banco o del correo también sube el contador, y ahí no se consiguen.
    if shown("BankFrame") or shown("MailFrame") then return end
    local who
    if kind ~= "monster" and loot and GetTime() - looted <= LOOT then
        who = loot
    elseif kind ~= "object" and clean(UnitIsDead("target")) then
        who = source(UnitGUID("target"))
    end
    Learn:Add(quest, tostring(index), here(who))
end

function Learn:Check()
    local fresh = {}
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        local id = info and not info.isHeader and clean(info.questID)
        if id and id > 0 then
            fresh[id] = {}
            for n, objective in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                local before = counts[id] and counts[id][n]
                local count = objective.numFulfilled or 0
                -- Oculto por el juego: se sigue con el último conocido, que tomarlo por cero daría un avance falso.
                if NS.Secret(count) then count = before end
                if count == 0 and clean(objective.finished) then count = 1 end
                fresh[id][n] = count
                if before and count and count > before and GetTime() >= quiet then advanced(id, n, clean(objective.type)) end
            end
        end
    end
    counts = fresh
end

local function talk(kind)
    local quest, who = clean(GetQuestID()), source(UnitGUID("npc"))
    -- Sin PNJ ni objeto delante, la ofrece otro jugador o sale sola: ese sitio no vale.
    if quest and quest > 0 and who then Learn:Add(quest, kind, here(who)) end
end

local handlers = {
    PLAYER_ENTERING_WORLD = function() counts, quiet = {}, GetTime() + SETTLE end,
    QUEST_DETAIL = function() talk("a") end,
    QUEST_COMPLETE = function() talk("t") end,
    LOOT_OPENED = function()
        loot, looted = nil, GetTime()
        if GetNumLootItems() > 0 then loot = source((GetLootSourceInfo(1))) end
    end,
    -- El registro avisa muchas veces seguidas: se mira una sola vez.
    QUEST_LOG_UPDATE = function()
        if pending then return end
        pending = true
        C_Timer.After(0.3, function()
            pending = false
            if on() then Learn:Check() end
        end)
    end,
}

-- La entrada al mundo se atiende siempre: `share` puede encenderse justo después, cuando otro addon lo configura.
function Learn:OnEvent(event)
    if on() or event == "PLAYER_ENTERING_WORLD" then handlers[event]() end
end

local events = CreateFrame("Frame")
if events.RegisterEvent then
    for event in pairs(handlers) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event) Learn:OnEvent(event) end)
end
