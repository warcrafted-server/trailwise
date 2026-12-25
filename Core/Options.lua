local _, NS = ...

local Nav = _G.Trailwise
local defaults = {
    arrow = true, arrowSize = 100, arrowAlpha = 100, arrowText = true, arrowGoal = true, arrowDistance = true, arrowTime = true, arrowMetric = true,
    minimap = true, minimapWidth = 3, points = true, flights = true, roads = "danger", roadsMargin = 0, camps = true, falls = true, links = true, snags = true,
    spells = true, deadly = true,
    corpse = true, map = true, mapSize = 100, mapColor = "gold", mapAlpha = 100, minimapColor = "gold", minimapAlpha = 100, share = true, shareNotice = true, button = true,
}
local overrides = {}

-- Lo que ya está hecho pero se estrena en otra versión, con el valor que tiene mientras tanto. Si otro addon (Uniframe)
-- lleva el navegador, está todo disponible.
local LATER = {
    flights = false, links = false,                             -- 0.3.0
    spells = false,                                             -- 0.4.0
    corpse = false,                                             -- 0.5.0
    roads = "always", roadsMargin = 0, deadly = false,          -- 0.6.0
    camps = false,                                              -- 0.7.0
    falls = false, snags = false,                               -- 0.8.0
}
NS.LATER, Nav.LATER = LATER, LATER

local function db()
    _G.TrailwiseDB = _G.TrailwiseDB or {}
    return _G.TrailwiseDB
end
NS.DB = db

function Nav:Get(key)
    if LATER[key] ~= nil and not self.whole then return LATER[key] end
    if overrides[key] ~= nil then return overrides[key] end
    return self:Saved(key)
end

-- Lo elegido en las opciones de aquí, mande quien mande: Uniframe lo respeta al dibujar su mapa.
function Nav:Saved(key)
    local value = db()[key]
    if value == nil then return defaults[key] end
    return value
end

function Nav:Default(key) return defaults[key] end

-- Tras cambiar una opción: lo que ya estaba trazado o pintado puede no valer.
local TRACED = { roads = true, roadsMargin = true, flights = true, camps = true, falls = true, links = true, snags = true,
    spells = true, deadly = true }
function Nav:Changed(key)
    if TRACED[key] then self:Forget() end
    if NS.Arrow then NS.Arrow:Apply() end
    if NS.Corpse then NS.Corpse:Check() end
    if key == "button" and NS.Button then NS.Button:Apply() end
    if key == "share" and not self:Get(key) then NS.Learn:Wipe() end
end

-- El addon que lo integra manda sobre lo guardado (Uniframe tiene sus propias opciones). shared: solo lo usa, y las opciones
-- de aquí siguen valiendo salvo las que pase.
function Nav:Configure(values, shared)
    local before = {}
    for key in pairs(TRACED) do before[key] = self:Get(key) end
    self.integrated, self.whole = not shared and values ~= nil or nil, values ~= nil or nil
    overrides = {}
    for key, value in pairs(values or {}) do overrides[key] = value end
    -- Otra forma de elegir por dónde ir: lo ya trazado no vale.
    for key in pairs(TRACED) do if before[key] ~= self:Get(key) then self:Forget() break end end
    if NS.Arrow then NS.Arrow:Apply() end
end

-- El otro addon ya no lo usa: vuelve a mandar lo guardado aquí.
function Nav:Release() self:Configure(nil) end

function NS.Secret(value) return _G.issecretvalue and _G.issecretvalue(value) or false end
