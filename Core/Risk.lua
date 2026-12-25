local _, NS = ...

-- Cuánto cuesta cada sitio según su nivel y el del jugador: dónde conviene ir por el camino y qué zonas rodear.
local Risk = {}
NS.Risk = Risk

local ROUGH = 2.5       -- lo más que cuesta el campo a través frente al camino (el de tools/navegador/red.mjs)
-- Diferencia con el límite: por debajo de SAFE los bichos ni atacan; desde RISKY se prefiere el camino del todo, y desde
-- AVOID se huye además del sitio, sobre todo fuera del camino.
local SAFE, RISKY, AVOID = -8, -3, 3
-- Desde DEADLY no se sobrevive: solo se cruza si no hay otra manera de llegar, y se avisa.
local DEADLY, DREAD, WORST = 10, 0.5, 12
local TOWN, SHUN = 160, 4

local SWIM = 4.72       -- yardas por segundo nadando
local profiles = {}

local function number(f, unit)
    local ok, value = pcall(f, unit)
    if ok and type(value) == "number" and not NS.Secret(value) then return value end
end

-- Los pueblos del otro bando se reconocen por sus maestros de vuelo.
local function towns(map)
    local other = UnitFactionGroup("player") == "Horde" and 1 or 2
    local shun = {}
    -- En los pueblos neutrales cada bando tiene su maestro.
    local function shared(node)
        for _, near in pairs(NS.TaxiNodes) do
            if near[1] == map and near[4] ~= other and math.abs(near[2] - node[2]) < 300 and math.abs(near[3] - node[3]) < 300 then return true end
        end
    end
    for _, node in pairs(NS.TaxiNodes or {}) do
        if node[1] == map and node[4] == other and not shared(node) then
            local x, z = NS.Data.ToGrid(node[2], node[3])
            local r = TOWN / NS.Data.CELL
            for sx = math.floor((x - r) / 256), math.floor((x + r) / 256) do
                for sz = math.floor((z - r) / 256), math.floor((z + r) / 256) do shun[sx * 65536 + sz] = SHUN end
            end
        end
    end
    return shun
end

-- Perfil vigente; es el mismo objeto mientras no cambie nada, y así se sabe si hay que volver a pesar la red.
function Risk:Profile(M)
    local mode = _G.Trailwise:Get("roads")
    local limit = (number(UnitLevel, "player") or self.last or 60)
    self.last = limit
    local own = limit
    limit = limit + _G.Trailwise:Get("roadsMargin")
    -- Un fantasma no tiene de qué cuidarse.
    if UnitIsGhost and UnitIsGhost("player") then mode = "short" end
    -- Nadar cuesta según lo que se corra: montado, un rodeo por el puente sale mejor.
    local swim = math.max(1.5, math.min(3, NS.Taxi.Speed() / SWIM * 1.1))
    local camps = mode ~= "short" and _G.Trailwise:Get("camps") and NS.Camps:Get(M.id, own) or nil
    local snags = _G.Trailwise:Get("snags") and NS.Snags:On(M.id) or nil
    local key = string.format("%s:%s:%.1f:%s:%s", mode, mode == "danger" and limit or "", swim, camps and NS.Camps.version or "", snags and snags.version or "") .. tostring(_G.Trailwise:Get("falls"))
    local deadly = mode ~= "short" and _G.Trailwise:Get("deadly") and limit + DEADLY or nil
    key = key .. (deadly or "")
    local old = profiles[M.id]
    if old and old.key == key then return old end
    local P = { key = key, deadly = deadly, swim = swim, camps = camps, crowd = camps and camps.crowd, snags = snags, falls = _G.Trailwise:Get("falls"), off = {}, mult = {}, shun = mode == "short" and {} or towns(M.id) }
    for level = 0, 255 do
        local off, mult = 1, 1
        if mode == "always" then
            off = ROUGH
        elseif mode == "danger" then
            -- Sin nivel conocido (0), camino por si acaso.
            local over = level == 0 and 0 or level - limit
            local extra = math.max(0, over - AVOID)
            off = 1 + (ROUGH - 1) * math.max(0, math.min(1, (over - SAFE) / (RISKY - SAFE))) + math.min(1.5, extra * 0.15)
            mult = 1 + math.min(1, extra * 0.08)
        end
        if deadly and level > deadly then mult = math.min(WORST, mult + (level - deadly) * DREAD) end
        P.off[level], P.mult[level] = off, mult
    end
    profiles[M.id] = P
    return P
end

-- Nivel más alto de lo que se anda por zona mortal siguiendo unos puntos, hasta el índice stop; nada si no se pisa.
local SAMPLE, HOME = 50, 250
-- Los pueblos propios o neutrales son seguros aunque la zona no lo sea.
local function home(map, x, y)
    local other = UnitFactionGroup("player") == "Horde" and 1 or 2
    for _, node in pairs(NS.TaxiNodes) do
        if node[1] == map and node[4] ~= other and math.abs(node[2] - x) < HOME and math.abs(node[3] - y) < HOME then return true end
    end
end
function Risk:Deadly(map, points, stop)
    local M = NS.Data.Map(map)
    local limit = M and M.P and M.P.deadly
    if not limit then return end
    local worst, times = 0, 0
    for i = 2, stop or #points do
        local a, b = points[i - 1], points[i]
        local n = b.fly and 0 or math.ceil(math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) / SAMPLE)
        for k = 1, n do
            local px, py = a[1] + (b[1] - a[1]) * k / n, a[2] + (b[2] - a[2]) * k / n
            local x, z = NS.Data.ToGrid(px, py)
            local level = M.level[math.floor(x / 256) * 65536 + math.floor(z / 256)] or 0
            if level > limit and not home(map, px, py) then worst, times = math.max(worst, level), times + 1 end
        end
    end
    -- Rozar el borde de una zona no cuenta.
    if times > 2 then return worst end
end
