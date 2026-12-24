local _, NS = ...

-- Sitios donde el personaje se ha quedado atascado siguiendo el camino: se recuerdan y los próximos caminos los evitan.
local Snags = {}
NS.Snags = Snags

local floor, sqrt, abs, pi = math.floor, math.sqrt, math.abs, math.pi
local WAIT = 2.5        -- segundos corriendo sin avanzar
local RADIUS, PRICE = 4, 60     -- yardas alrededor y lo que cuesta pasar
local AHEAD, KEEP = 2.5, 200
local BUCKET = 64

local still, from = 0, nil
local versions, index = {}, {}

local function store(map)
    local db = NS.DB()
    db.snags = db.snags or {}
    db.snags[map] = db.snags[map] or {}
    return db.snags[map]
end

local function touch(map) versions[map], index[map] = (versions[map] or 0) + 1, nil end

-- Los de un mapa, listos para buscar por cercanía; nada si no hay.
function Snags:On(map)
    local list = _G.TrailwiseDB and _G.TrailwiseDB.snags and _G.TrailwiseDB.snags[map]
    if not list or not list[1] then return end
    local one = index[map]
    if not one then
        one = { version = versions[map] or 0 }
        local r = RADIUS / NS.Data.CELL
        for _, p in ipairs(list) do
            local x, z = NS.Data.ToGrid(p[1], p[2])
            for i = floor((x - r) / BUCKET), floor((x + r) / BUCKET) do
                for j = floor((z - r) / BUCKET), floor((z + r) / BUCKET) do
                    local key = i * 65536 + j
                    one[key] = one[key] or {}
                    table.insert(one[key], { x, z })
                end
            end
        end
        index[map] = one
    end
    return one
end

-- Coste añadido, en celdas, de los sitios que pisa un tramo.
function Snags.Toll(on, ax, az, bx, bz)
    local dx, dz = bx - ax, bz - az
    local l = dx * dx + dz * dz
    local r, sum, seen = RADIUS / NS.Data.CELL, 0, nil
    local steps = math.max(1, math.ceil(sqrt(l) / BUCKET * 2))
    for i = 0, steps do
        local list = on[floor((ax + dx * i / steps) / BUCKET) * 65536 + floor((az + dz * i / steps) / BUCKET)]
        if list and not (seen and seen[list]) then
            seen = seen or {}
            seen[list] = true
            for _, p in ipairs(list) do
                local t = l > 0 and ((p[1] - ax) * dx + (p[2] - az) * dz) / l or 0
                t = t < 0 and 0 or t > 1 and 1 or t
                local d = (ax + dx * t - p[1]) ^ 2 + (az + dz * t - p[2]) ^ 2
                if d < r * r and not seen[p] then
                    seen[p] = true
                    -- Con la distancia, el repaso del trazo sabe hacia dónde apartarse.
                    sum = sum + PRICE / NS.Data.CELL * (1 - 0.5 * sqrt(d) / r)
                end
            end
        end
    end
    return sum
end

local function running()
    local ok, speed = pcall(GetUnitSpeed, "player")
    if not ok or type(speed) ~= "number" or NS.Secret(speed) or speed < 4 then return false end
    return not (IsFalling and IsFalling() or IsSwimming and IsSwimming() or UnitOnTaxi and UnitOnTaxi("player"))
end

-- me: posición; aim: hacia dónde lleva el camino { norte, oeste }. Cierto si acaba de atascarse y hay que buscar otro paso.
function Snags:Watch(me, aim, elapsed)
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not aim or not facing or NS.Secret(facing) or not running() then
        still, from = 0, nil
        return false
    end
    if not from or from.map ~= me.map or abs(from.x - me.x) + abs(from.y - me.y) > 1.2 then
        still, from = 0, { x = me.x, y = me.y, map = me.map }
        -- Quien pasa por donde alguien se atascó demuestra que se puede.
        local list = _G.TrailwiseDB and _G.TrailwiseDB.snags and _G.TrailwiseDB.snags[me.map]
        for i = #(list or {}), 1, -1 do
            if abs(list[i][1] - me.x) + abs(list[i][2] - me.y) < 1 then
                table.remove(list, i)
                touch(me.map)
            end
        end
        return false
    end
    local want = math.atan2(aim[2] - me.y, aim[1] - me.x)
    if abs((want - facing + pi) % (2 * pi) - pi) > pi / 3 then
        still = 0
        return false
    end
    still = still + elapsed
    if still < WAIT then return false end
    still = 0
    local list = store(me.map)
    list[#list + 1] = { floor((me.x + math.cos(facing) * AHEAD) * 10) / 10, floor((me.y + math.sin(facing) * AHEAD) * 10) / 10 }
    if #list > KEEP then table.remove(list, 1) end
    touch(me.map)
    return true
end
