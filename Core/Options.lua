local ADDON, NS = ...

local Nav = _G.Trailwise
local defaults = {
    arrow = true, arrowSize = 100, arrowAlpha = 100, arrowText = true, arrowGoal = true, arrowDistance = true, arrowTime = true, arrowMetric = true,
    minimap = true, minimapWidth = 3, points = true, flights = true, roads = "danger", roadsMargin = 0, camps = true, falls = true, links = true, snags = true,
    spells = true, deadly = true, places = true,
    corpse = true, map = true, mapSize = 100, mapColor = "gold", mapAlpha = 100, minimapColor = "gold", minimapAlpha = 100, share = true, shareNotice = true, button = true,
    route = true, routeArea = "zone", routeSource = "auto", routeMargin = 3, routeElite = true, routeEliteMargin = 2, routeAbroad = true, routeArrival = 15,
    routeBar = true, routeScale = 100, routePreview = 6, routeNumbers = true, routeStops = 20, routeMapButton = true,
}

-- Lo que ya está hecho pero se estrena en otra versión, con el valor que tiene mientras tanto. La versión publicada (carpeta
-- «Trailwise») no lo enseña; la de desarrollo sí. No depende de qué otros addons haya.
local PUBLISHED = ADDON == "Trailwise"
local LATER = {
    flights = false, links = false, routeAbroad = false, spells = false,        -- 0.4.0
    places = false,                                             -- 0.5.0: ignorar un sitio
    corpse = false,                                             -- 0.6.0
    roads = "always", roadsMargin = 0, deadly = false,          -- 0.7.0
    camps = false,                                              -- 0.8.0
    falls = false, snags = false,                               -- 0.9.0
}
NS.LATER, Nav.LATER = LATER, LATER

local function db()
    _G.TrailwiseDB = _G.TrailwiseDB or {}
    return _G.TrailwiseDB
end
NS.DB = db

function Nav:Get(key)
    if not self:Offered(key) then return LATER[key] end
    local value = db()[key]
    if value == nil then return defaults[key] end
    return value
end

function Nav:Default(key) return defaults[key] end

-- Cambia una opción desde un botón o un menú.
function Nav:Set(key, value)
    db()[key] = value
    self:Changed(key)
end

-- Cierto si la opción está a la vista: lo que aún no se ha estrenado no se anuncia.
function Nav:Offered(key) return LATER[key] == nil or not PUBLISHED end

-- Tras cambiar una opción: lo que ya estaba trazado o pintado puede no valer.
local TRACED = { roads = true, roadsMargin = true, flights = true, camps = true, falls = true, links = true, snags = true,
    spells = true, deadly = true }
function Nav:Changed(key)
    if TRACED[key] then self:Forget() end
    if NS.Arrow then NS.Arrow:Apply() end
    if NS.Corpse then NS.Corpse:Check() end
    if key == "button" and NS.Button then NS.Button:Apply() end
    if key == "share" and not self:Get(key) then NS.Learn:Wipe() end
    if NS.Route and (key == "map" or key == "arrowMetric" or key:find("^route") or TRACED[key]) then NS.Route:Apply() end
end

function NS.Secret(value) return _G.issecretvalue and _G.issecretvalue(value) or false end
