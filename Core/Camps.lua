local _, NS = ...

-- Dónde hay enemigos que atacarían al personaje, para que el camino los esquive. Las posiciones se leen de Questie, si está
-- instalado, en segundo plano y sin guardarlas; sin él, el camino se elige solo por el nivel de cada zona.
local Camps = { version = 0 }
NS.Camps = Camps

local floor, max, min, pi = math.floor, math.max, math.min, math.pi
-- Un enemigo de tu nivel ataca a unas 20 yardas, una menos por cada nivel que le saques.
local AGGRO, MIN, MAX, MARGIN = 20, 10, 32, 2
local PRICE, ELITE, TOP = 1.5, 2, 5     -- lo que encarece cada yarda pasar junto a uno, si es de élite, y lo más que suma
local CELL, BUCKET = 12, 64             -- en celdas de la malla: cuadro con un mismo peligro y cuadro para buscar enemigos

local fields, mobs = {}, {}
local job, wanted
local failed

local function import(name) return _G.QuestieLoader and _G.QuestieLoader:ImportModule(name) end

-- Cierto si unos sitios { x, z } son de un acontecimiento (una invasión) y no de cada día: buena parte está en zonas de un nivel
-- muy inferior al suyo.
local ODD, SHARE = 4, 0.25
function Camps.Event(M, spots, level)
    local odd = 0
    for _, spot in ipairs(spots) do
        local area = M.level[floor(spot[1] / 256) * 65536 + floor(spot[2] / 256)] or 0
        if area > 0 and level >= area + ODD then odd = odd + 1 end
    end
    return odd > #spots * SHARE
end

-- Enemigos del mapa: { x, z, nivel, élite }. Una sola lectura por sesión.
local function read(map)
    local db, zones, hbd = import("QuestieDB"), import("ZoneDB"), import("HBD")
    local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local M = NS.Data.Map(map)
    local list, count = {}, 0
    for id in pairs(db.NPCPointers) do
        count = count + 1
        if count % 16 == 0 then NS.Pause() end
        local friend, level = db.QueryNPCSingle(id, "friendlyToFaction"), db.QueryNPCSingle(id, "maxLevel")
        if level and level > 1 and level <= 63 and not (friend and friend:find(side)) and db.QueryNPCSingle(id, "name") then
            local elite = (db.QueryNPCSingle(id, "rank") or 0)
            elite = elite == 1 or elite == 2 or elite == 3
            local own = {}
            for area, spots in pairs(db.QueryNPCSingle(id, "spawns") or {}) do
                local ui = zones:GetUiMapIdByAreaId(area)
                for _, spot in pairs(ui and spots or {}) do
                    if spot[1] ~= -1 then
                        local west, north, instance = hbd:GetWorldCoordinatesFromZone(spot[1] / 100, spot[2] / 100, ui)
                        if west and instance == map then
                            local x, z = NS.Data.ToGrid(north, west)
                            own[#own + 1] = { x, z, level, elite }
                        end
                    end
                end
            end
            -- Los de los acontecimientos de Forever vienen sin facción.
            if db.QueryNPCSingle(id, "factionID") or not Camps.Event(M, own, level) then
                for _, mob in ipairs(own) do list[#list + 1] = mob end
            end
        end
    end
    return list
end

-- Peligro para un nivel dado. crowd: por sector, lo que añade de media cada yarda al cruzarlo.
function Camps.Field(list, level)
    local field, buckets, crowd = {}, {}, {}
    for index, mob in ipairs(list) do
        if index % 500 == 0 then NS.Pause() end
        local reach = AGGRO + mob[3] - level
        if reach >= MIN then
            reach = min(MAX, reach) + MARGIN
            local price = mob[4] and PRICE * ELITE or PRICE
            local key = floor(mob[1] / BUCKET) * 65536 + floor(mob[2] / BUCKET)
            local l = buckets[key]
            if not l then l = {} buckets[key] = l end
            l[#l + 1] = { mob[1], mob[2], reach / NS.Data.CELL, price }
            local sector = floor(mob[1] / 256) * 65536 + floor(mob[2] / 256)
            crowd[sector] = (crowd[sector] or 0) + pi * reach * reach * price * 0.5
        end
    end
    -- Se puede pasar entre ellos: cruzar el sector cuesta algo menos que su peligro medio.
    local area = (256 * NS.Data.CELL) ^ 2
    for key, sum in pairs(crowd) do crowd[key] = min(1.5, sum / area * 0.3) end
    local function at(x, z)
        local cx, cz = floor(x / CELL), floor(z / CELL)
        local key = cx * 65536 + cz
        local value = field[key]
        if value then return value end
        value = 0
        local px, pz = (cx + 0.5) * CELL, (cz + 0.5) * CELL
        local bx, bz = floor(px / BUCKET), floor(pz / BUCKET)
        for i = bx - 1, bx + 1 do
            for j = bz - 1, bz + 1 do
                for _, mob in ipairs(buckets[i * 65536 + j] or {}) do
                    local d = ((mob[1] - px) ^ 2 + (mob[2] - pz) ^ 2) / (mob[3] * mob[3])
                    if d < 1 then value = value + mob[4] * (1 - d) end
                end
            end
        end
        value = min(TOP, value)
        field[key] = value
        return value
    end
    return { At = at, crowd = crowd, level = level }
end

-- Peligro de un mapa para el nivel dado, si ya está calculado; si no, lo encarga.
function Camps:Get(map, level)
    local field = fields[map]
    if (not field or field.level ~= level) and not failed and (not wanted or wanted[1] ~= map or wanted[2] ~= level) then
        wanted, job = { map, level }, nil
    end
    return field
end

function Camps:Busy() return wanted ~= nil and _G.QuestieLoader ~= nil and _G.Questie ~= nil and _G.Questie.API ~= nil and _G.Questie.API.isReady == true end

-- Un paso de trabajo; cierto cuando acaba y hay que rehacer los caminos.
function Camps:Step()
    local map, level = wanted[1], wanted[2]
    job = job or coroutine.create(function()
        mobs[map] = mobs[map] or read(map)
        return Camps.Field(mobs[map], level)
    end)
    local ok, field = NS.Step(job)
    if coroutine.status(job) ~= "dead" then return false end
    job, wanted = nil, nil
    if not ok then
        failed, self.problem = true, field
        return false
    end
    fields[map], self.version = field, self.version + 1
    return true
end

-- Lo que añade el peligro a un tramo recto, en celdas.
function Camps.Toll(field, ax, az, bx, bz, d)
    local n = max(1, floor(d / CELL + 0.5))
    if n == 1 then return field.At((ax + bx) / 2, (az + bz) / 2) * d end
    local sum = 0
    for i = 0, n - 1 do
        local t = (i + 0.5) / n
        sum = sum + field.At(ax + (bx - ax) * t, az + (bz - az) * t)
    end
    return sum * d / n
end
