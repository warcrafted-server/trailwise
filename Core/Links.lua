local _, NS = ...

-- Barcos, zepelines, tranvía, portales y ascensores: enlaces fijos que se suman a la red de caminos.
-- Cada enlace de Data/Links.lua es { tipo, bando, segundos, a = { mapa, norte, oeste, altura, inglés, español }, b = { … } }.
-- Un extremo se identifica con un número negativo: -(2i-1) el primero del enlace i y -2i el segundo.
local Links = {}
NS.Links = Links

local WALK = 1.3        -- lo que se anda de más frente a la línea recta, para comparar enlaces entre continentes
local CLOSE = 1200      -- yardas de donde deja un hechizo hasta las que se cuenta con él para cambiar de continente
local T = NS.T
local TEXT = { boat = T("Barco a %s", "Boat to %s"), zeppelin = T("Zepelín a %s", "Zeppelin to %s"), tram = T("Tranvía a %s", "Tram to %s"),
    portal = T("Portal a %s", "Portal to %s"), lift = T("Coge el ascensor", "Take the elevator") }

local function usable(link)
    return link[2] == 3 or link[2] == (UnitFactionGroup("player") == "Horde" and 2 or 1)
end

local function ends(index) return NS.LinkData[index].a, NS.LinkData[index].b end

local function ofId(id)
    local link = NS.LinkData[math.floor((1 - id) / 2)]
    return link, id % 2 == 1 and link.a or link.b
end

local function placeName(place) return place[GetLocale():match("^es") and 6 or 5] end

-- Texto para el enlace que termina en ese extremo.
function Links.Text(id)
    local link, place = ofId(id)
    return (TEXT[link[1]] or "%s"):format(placeName(place) or "")
end

function Links.Kind(id) return ofId(id)[1] end

-- Añade a la red de un mapa los enlaces que empiezan y acaban en él.
function Links:Join(map, air)
    for index, link in ipairs(NS.LinkData) do
        local a, b = ends(index)
        if a[1] == map and b[1] == map and usable(link) then
            local n = #air.nodes
            air.nodes[n + 1] = { id = 1 - 2 * index, x = a[2], y = a[3], z = a[4], board = 0 }
            air.nodes[n + 2] = { id = -2 * index, x = b[2], y = b[3], z = b[4], board = 0 }
            local cost = link[3] * air.speed
            table.insert(air.paths, { n + 1, n + 2, cost })
            table.insert(air.paths, { n + 2, n + 1, cost })
            table.insert(air.hops, { a[2], a[3], b[2], b[3], cost })
            table.insert(air.hops, { b[2], b[3], a[2], a[3], cost })
        end
    end
end

local function far(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- De un continente a otro: extremo por el que salir de este mapa { map, x, y, id de llegada }, o nada si no hay manera. Con
-- un hechizo que deje junto al destino, se sale desde donde se está.
function Links:Toward(me, goal, speed)
    local list = {}
    for index, link in ipairs(NS.LinkData) do
        if usable(link) then
            local a, b = ends(index)
            list[#list + 1] = { from = a, to = b, cost = link[3] * speed, id = -2 * index }
            list[#list + 1] = { from = b, to = a, cost = link[3] * speed, id = 1 - 2 * index }
        end
    end
    -- Pocos enlaces: basta con repetir hasta que nada mejore. best: desde que se llega al embarque hasta el destino.
    for _, hop in ipairs(list) do
        hop.best = hop.to[1] == goal.map and hop.cost + far(hop.to[2], hop.to[3], goal.x, goal.y) * WALK or math.huge
    end
    for _ = 1, 4 do
        for _, hop in ipairs(list) do
            for _, other in ipairs(list) do
                if other.from[1] == hop.to[1] and other.best < math.huge then
                    hop.best = math.min(hop.best, hop.cost + far(hop.to[2], hop.to[3], other.from[2], other.from[3]) * WALK + other.best)
                end
            end
        end
    end
    local first, least = nil, math.huge
    for _, hop in ipairs(list) do
        if hop.from[1] == me.map and hop.to[1] ~= me.map then
            local total = far(me.x, me.y, hop.from[2], hop.from[3]) * WALK + hop.best
            if total < least then first, least = hop, total end
        end
    end
    local spell, north, west, cost = NS.Taxi:Spell(goal.map)
    if spell and far(north, west, goal.x, goal.y) < CLOSE and cost + far(north, west, goal.x, goal.y) * WALK < least then
        return { map = me.map, x = me.x, y = me.y, via = spell }
    end
    if first then return { map = me.map, x = first.from[2], y = first.from[3], z = first.from[4], via = first.id } end
end
