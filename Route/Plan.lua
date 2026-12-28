local _, NS = ...

-- Ruta de misiones, el cálculo: qué paradas hay (de Questie o del propio juego), en qué orden y qué se hace en la misma zona.
-- Los puntos del mundo llevan wx (oeste) y wy (norte), en yardas.
local Plan = {}
NS.Plan = Plan

local T = NS.T

local MAX_POINTS = 12
local CELL_SIZE = 60

local function distance(a, b)
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end

-- Cierto si la misión entra en la ruta; si no, el segundo valor dice por qué.
function Plan.Accept(quest, playerLevel, opts)
    opts = opts or {}
    if opts.ignored and opts.ignored[quest.id] then return false, "ignored" end
    if quest.complete then return true end
    if quest.elite and opts.allowElite == false then return false, "elite" end
    local margin = quest.elite and (opts.eliteMargin or 2) or (opts.levelMargin or 3)
    if quest.level and playerLevel and quest.level > playerLevel + margin then return false, "level" end
    return true
end

-- Misiones del registro. El recuento del juego no incluye las de zonas plegadas: se lee hasta que no haya más.
function Plan.Log()
    local list = {}
    for index = 1, 200 do
        local info = C_QuestLog.GetInfo(index)
        if not info then break end
        if info.questID and info.questID > 0 and not info.isHeader and not info.isHidden then list[#list + 1] = info end
    end
    return list
end

function Plan.Reduce(points)
    if #points <= MAX_POINTS then return points end
    local cells, maxCount = {}, 0
    for i = 1, #points do
        local point = points[i]
        local key = tostring(point.instance or 0) .. ":" .. math.floor(point.wx / CELL_SIZE) .. ":" .. math.floor(point.wy / CELL_SIZE)
        local cell = cells[key]
        if not cell then
            cell = { points = {}, instance = point.instance }
            cells[key] = cell
        end
        cell.points[#cell.points + 1] = point
        if #cell.points > maxCount then maxCount = #cell.points end
    end
    local kept = {}
    for _, cell in pairs(cells) do
        if #cell.points * 4 >= maxCount then
            local sx, sy = 0, 0
            for i = 1, #cell.points do sx, sy = sx + cell.points[i].wx, sy + cell.points[i].wy end
            local cx, cy = sx / #cell.points, sy / #cell.points
            local best, bestDistance
            for i = 1, #cell.points do
                local p = cell.points[i]
                local dx, dy = p.wx - cx, p.wy - cy
                local d = dx * dx + dy * dy
                if not bestDistance or d < bestDistance then best, bestDistance = p, d end
            end
            kept[#kept + 1] = { point = best, count = #cell.points, key = tostring(cell.instance or 0) .. ":" .. math.floor(best.wx / CELL_SIZE) .. ":" .. math.floor(best.wy / CELL_SIZE) }
        end
    end
    table.sort(kept, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.key < b.key
    end)
    local result = {}
    for i = 1, math.min(MAX_POINTS, #kept) do result[i] = kept[i].point end
    return result
end

-- Lo que cuesta ir de un sitio a otro: lo medido por el navegador (Plan.cost) o, mientras no lo haya, la línea
-- recta con el rodeo habitual, para que las dos medidas se puedan comparar.
local DETOUR = 1.25
local function travel(a, b)
    local cost = Plan.cost
    return cost and (cost(a, b) or distance(a, b) * DETOUR) or distance(a, b)
end

local function nearestPoint(stop, from, nextPoint)
    local best, bestCost
    for i = 1, #(stop.points or {}) do
        local point = stop.points[i]
        local cost = travel(from, point) + (nextPoint and travel(point, nextPoint) or 0)
        if not bestCost or cost < bestCost then best, bestCost = point, cost end
    end
    return best
end

local function pathLength(route, player)
    local length, previous = 0, player
    for i = 1, #route do
        length = length + travel(previous, route[i].point)
        previous = route[i].point
    end
    return length
end

-- Una parada está «al lado» si queda a menos de un tercio de la distancia de la que iría primero.
local BESIDE = 3

local function planShortest(stops, player, opts)
    opts = opts or {}
    local pending, away = {}, {}
    for i = 1, #stops do
        local stop = stops[i]
        if not (opts.skipped and opts.skipped[stop.id]) then
            local copy = {}
            for key, value in pairs(stop) do copy[key] = value end
            -- Entre continentes las distancias no son comparables.
            local near = {}
            for _, point in ipairs(stop.points or {}) do
                if point.instance == player.instance then near[#near + 1] = point end
            end
            if #near > 0 then
                copy.points = near
                pending[#pending + 1] = copy
            elseif stop.points and #stop.points > 0 then
                away[#away + 1] = copy
            end
        end
    end
    table.sort(pending, function(a, b) return a.id < b.id end)
    table.sort(away, function(a, b) return a.id < b.id end)
    local route, previous = {}, player
    while #pending > 0 do
        local bestIndex, bestPoint, bestDistance
        for i = 1, #pending do
            local point = nearestPoint(pending[i], previous)
            local d = travel(previous, point)
            if not bestDistance or d < bestDistance or (d == bestDistance and pending[i].id < pending[bestIndex].id) then
                bestIndex, bestPoint, bestDistance = i, point, d
            end
        end
        local stop = table.remove(pending, bestIndex)
        stop.point = bestPoint
        route[#route + 1] = stop
        previous = bestPoint
    end
    for _ = 1, 4 do
        local before = pathLength(route, player)
        for i = 1, #route - 1 do
            for j = i + 1, #route do
                -- Invertir el tramo i..j solo cambia sus dos extremos.
                local from = i > 1 and route[i - 1].point or player
                local first, last, after = route[i].point, route[j].point, route[j + 1] and route[j + 1].point
                local gain = travel(from, first) - travel(from, last)
                    + (after and travel(last, after) - travel(first, after) or 0)
                if gain > 0.001 then
                    local a, b = i, j
                    while a < b do
                        route[a], route[b] = route[b], route[a]
                        a, b = a + 1, b - 1
                    end
                end
            end
        end
        previous = player
        for i = 1, #route do
            route[i].point = nearestPoint(route[i], previous, route[i + 1] and route[i + 1].point)
            previous = route[i].point
        end
        if pathLength(route, player) >= before - 0.001 then break end
    end
    return { route = route, away = away, length = pathLength(route, player) }
end

-- El recorrido más corto puede empezar lejos y dejar para la vuelta lo que hay al lado: eso va primero.
function Plan.Short(stops, player, opts)
    local best = planShortest(stops, player, opts)
    local first = best.route[1]
    if not first then return best end
    local nearest, point, nearestDistance
    for _, stop in ipairs(best.route) do
        local candidate = nearestPoint(stop, player)
        local d = travel(player, candidate)
        if not nearestDistance or d < nearestDistance then nearest, point, nearestDistance = stop, candidate, d end
    end
    if nearest == first or nearestDistance * BESIDE >= travel(player, first.point) then return best end
    local others = {}
    for _, stop in ipairs(stops) do
        if stop.id ~= nearest.id then others[#others + 1] = stop end
    end
    local rest = planShortest(others, point, opts)
    nearest.point = point
    table.insert(rest.route, 1, nearest)
    return { route = rest.route, away = best.away, length = nearestDistance + rest.length }
end

-- Mantiene la parada actual mientras siga pendiente, para que la flecha no baile al moverse. La suelta si
-- seguir con ella alarga el camino de forma apreciable o si hay otra al lado; con pinned, nunca.
function Plan.Keeping(stops, player, opts, current, pinned)
    local best = Plan.Short(stops, player, opts)
    if not current or (best.route[1] and best.route[1].id == current.id and best.route[1].point == current.point) then
        return best
    end
    local kept
    for _, stop in ipairs(best.route) do
        if stop.id == current.id then kept = stop end
    end
    if not kept then return best end
    for _, point in ipairs(kept.points) do
        if point.map == current.point.map and point.x == current.point.x and point.y == current.point.y then
            kept.point = point
        end
    end
    local others = {}
    for _, stop in ipairs(stops) do
        if stop.id ~= current.id then others[#others + 1] = stop end
    end
    local rest = Plan.Short(others, kept.point, opts)
    local leg = travel(player, kept.point)
    local length = leg + rest.length
    if not pinned then
        if length - best.length > math.max(50, leg * 0.15) then return best end
        if travel(player, best.route[1].point) * BESIDE < leg then return best end
    end
    table.insert(rest.route, 1, kept)
    rest.length = length
    return rest
end

-- Copias de las paradas que se pueden visitar ahora: ni saltadas ni de otro continente.
local function reachable(stops, player, opts)
    local near, away = {}, {}
    for _, stop in ipairs(stops) do
        if not (opts.skipped and opts.skipped[stop.id]) then
            local copy, points = {}, {}
            for key, value in pairs(stop) do copy[key] = value end
            for _, point in ipairs(stop.points or {}) do
                if point.instance == player.instance then points[#points + 1] = point end
            end
            copy.points = points
            if #points > 0 then near[#near + 1] = copy elseif #(stop.points or {}) > 0 then away[#away + 1] = copy end
        end
    end
    return near, away
end

local function moveFirst(list, id, idOf)
    for index = 1, #list do
        if idOf(list[index]) == id then
            table.insert(list, 1, table.remove(list, index))
            return
        end
    end
end

local function stopId(stop) return stop.id end
local function same(id) return id end

local function insertionCost(stop, from, to)
    local point = nearestPoint(stop, from, to)
    return travel(from, point) + (to and travel(point, to) - travel(from, to) or 0)
end

local function choosePoints(route, player, current)
    local previous = player
    for index, stop in ipairs(route) do
        stop.point = nearestPoint(stop, previous)
        if index == 1 and current and current.id == stop.id and current.point then
            for _, point in ipairs(stop.points) do
                if point.map == current.point.map and point.x == current.point.x and point.y == current.point.y then
                    stop.point = point
                end
            end
        end
        previous = stop.point
    end
    for index = 2, #route do
        route[index].point = nearestPoint(route[index], route[index - 1].point, route[index + 1] and route[index + 1].point)
    end
end

-- Respeta el orden puesto a mano; lo nuevo entra donde menos rodeo añade.
local function planOrdered(stops, player, opts, state)
    local near, away = reachable(stops, player, opts)
    local byId, exists, order, placed, route = {}, {}, {}, {}, {}
    for _, stop in ipairs(near) do byId[stop.id] = stop end
    for _, stop in ipairs(stops) do exists[stop.id] = true end
    for _, id in ipairs(state.order) do
        if exists[id] and not placed[id] then
            placed[id] = true
            order[#order + 1] = id
            route[#route + 1] = byId[id]
        end
    end
    local fresh = {}
    for _, stop in ipairs(stops) do
        if not placed[stop.id] and byId[stop.id] then fresh[#fresh + 1] = byId[stop.id] end
    end
    table.sort(fresh, function(a, b)
        if (a.kind == "point") ~= (b.kind == "point") then return a.kind == "point" end
        if a.kind == "point" then return (a.rank or 0) < (b.rank or 0) end
        return a.id < b.id
    end)
    choosePoints(route, player, state.current)
    for _, stop in ipairs(fresh) do
        local position = 1
        if stop.kind == "point" then
            while route[position] and route[position].fresh do position = position + 1 end
            stop.fresh = true
        else
            local best
            local first = 1
            while route[first] and route[first].kind == "point" do first = first + 1 end
            for index = first, #route + 1 do
                local from = index > 1 and route[index - 1].point or player
                local cost = insertionCost(stop, from, route[index] and route[index].point)
                if not best or cost < best then best, position = cost, index end
            end
        end
        local after = route[position]
        stop.point = nearestPoint(stop, position > 1 and route[position - 1].point or player, after and after.point)
        table.insert(route, position, stop)
        local slot = #order + 1
        for index, id in ipairs(order) do
            if after and id == after.id then slot = index break end
        end
        if position == 1 and stop.kind == "point" then slot = 1 end
        table.insert(order, slot, stop.id)
    end
    if state.pinned then
        moveFirst(route, state.pinned, stopId)
        moveFirst(order, state.pinned, same)
    end
    choosePoints(route, player, state.current)
    return { route = route, away = away, length = pathLength(route, player), order = order }
end

-- Ruta completa. state: current (parada actual), pinned (id que va primero), order (ids puestos a mano).
-- Sin orden a mano, los puntos marcados por el jugador (kind "point") van delante y el resto se optimiza.
function Plan.Build(stops, player, opts, state)
    opts, state = opts or {}, state or {}
    if state.order then return planOrdered(stops, player, opts, state) end
    local marks, missions = {}, {}
    for _, stop in ipairs(stops) do
        -- Un punto suelto (tras «Reordenar») se visita donde menos rodeo suponga, como una misión.
        local list = stop.kind == "point" and not stop.loose and marks or missions
        list[#list + 1] = stop
    end
    local lead, away = reachable(marks, player, opts)
    for index = #missions, 1, -1 do
        if missions[index].id == state.pinned then
            local pinned = reachable({ missions[index] }, player, opts)[1]
            if pinned then
                table.insert(lead, 1, pinned)
                table.remove(missions, index)
            end
        end
    end
    if #lead == 0 then
        local plan = Plan.Keeping(missions, player, opts, state.current)
        for _, stop in ipairs(away) do plan.away[#plan.away + 1] = stop end
        return plan
    end
    table.sort(lead, function(a, b) return (a.rank or 0) < (b.rank or 0) end)
    if state.pinned then moveFirst(lead, state.pinned, stopId) end
    choosePoints(lead, player, state.current)
    local rest = Plan.Short(missions, lead[#lead].point, opts)
    for index = #lead, 1, -1 do table.insert(rest.route, 1, lead[index]) end
    for _, stop in ipairs(away) do rest.away[#rest.away + 1] = stop end
    rest.length = pathLength(rest.route, player)
    return rest
end

-- Zonas de trabajo: donde un objetivo tiene varios sitios seguidos se va a la zona, no a un punto suelto.
local ZONE_LINK, ZONE_REACH, ZONE_PAD = 100, 250, 25
local ZONE_MIN, ZONE_GRAIN = 3, 20

-- Los sitios que se alcanzan desde el punto de la parada saltando de uno a otro cercano.
local function cluster(from, stops)
    local pending, seen = {}, {}
    for _, stop in ipairs(stops) do
        for _, point in ipairs(stop.spawns or {}) do
            local key = math.floor(point.wx / ZONE_GRAIN) .. ":" .. math.floor(point.wy / ZONE_GRAIN)
            if point.instance == from.instance and not seen[key] and distance(point, from) <= ZONE_REACH then
                seen[key] = true
                pending[#pending + 1] = point
            end
        end
    end
    local found, index = { from }, 1
    while found[index] do
        for other = #pending, 1, -1 do
            if distance(found[index], pending[other]) <= ZONE_LINK then found[#found + 1] = table.remove(pending, other) end
        end
        index = index + 1
    end
    return found
end

-- El sitio de una parada alrededor de un punto, para poder ignorarlo: todos los suyos que van seguidos o, con el punto único
-- que da el juego, sus alrededores.
local PLACE_SPAWN, PLACE_GAME = 30, 100
function Plan.Place(stop, at)
    local place = { instance = at.instance, r = stop.spawns and PLACE_SPAWN or PLACE_GAME }
    for index, point in ipairs(cluster(at, { stop })) do place[index] = { math.floor(point.wx + 0.5), math.floor(point.wy + 0.5) } end
    return place
end

-- Los puntos que no están en un sitio ignorado.
function Plan.Without(points, places)
    if not places then return points end
    local kept = { inside = points.inside }
    for _, point in ipairs(points) do
        local ignored = false
        for _, place in ipairs(places) do
            for _, p in ipairs(place) do
                if place.instance == point.instance and (p[1] - point.wx) ^ 2 + (p[2] - point.wy) ^ 2 <= place.r ^ 2 then ignored = true break end
            end
            if ignored then break end
        end
        if not ignored then kept[#kept + 1] = point end
    end
    return kept
end

-- Contorno convexo con margen, como lista { norte, oeste } en sentido antihorario.
function Plan.Outline(points)
    local cloud = {}
    for _, point in ipairs(points) do
        for step = 0, 7 do
            local angle = step * math.pi / 4
            cloud[#cloud + 1] = { point.wy + ZONE_PAD * math.cos(angle), point.wx + ZONE_PAD * math.sin(angle) }
        end
    end
    table.sort(cloud, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    local hull = {}
    local function sweep(first, last, step)
        local base = #hull
        for index = first, last, step do
            local p = cloud[index]
            while #hull >= base + 2 do
                local a, b = hull[#hull - 1], hull[#hull]
                if (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1]) > 0.01 then break end
                hull[#hull] = nil
            end
            hull[#hull + 1] = p
        end
        hull[#hull] = nil
    end
    sweep(1, #cloud, 1)
    sweep(#cloud, 1, -1)
    return hull
end

-- Yardas hasta el borde: positivas dentro, negativas fuera.
function Plan.Depth(outline, north, west)
    local least
    for index, a in ipairs(outline) do
        local b = outline[index % #outline + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local side = (dx * (west - a[2]) - dy * (north - a[1])) / math.sqrt(dx * dx + dy * dy)
        if not least or side < least then least = side end
    end
    return least
end

local function sharing(stop, zone, instance)
    local count = 0
    for _, point in ipairs(stop.spawns or {}) do
        if point.instance == instance and Plan.Depth(zone, point.wy, point.wx) >= 0 then
            count = count + 1
            if count >= ZONE_MIN then return true end
        end
    end
    return false
end

-- Pone zone (contorno) a cada parada con varios sitios y junta detrás de ella las que se hacen en la misma zona, que
-- pasan a compartir su punto: group en la primera, lead en las demás. fixed: el orden es del jugador y solo se juntan
-- las que ya iban seguidas.
function Plan.Zones(route, fixed)
    local index = 1
    while route[index] do
        local stop, members = route[index], nil
        local found = stop.kind == "objective" and stop.point and cluster(stop.point, { stop }) or {}
        if #found >= ZONE_MIN then
            members = { stop }
            stop.zone = Plan.Outline(found)
            for other = index + 1, #route do
                local candidate = route[other]
                if candidate.kind == "objective" and sharing(candidate, stop.zone, stop.point.instance) then
                    members[#members + 1] = candidate
                    stop.zone = Plan.Outline(cluster(stop.point, members))
                    table.remove(route, other)
                    table.insert(route, index + #members - 1, candidate)
                elseif fixed then
                    break
                end
            end
            for position = 2, #members do
                members[position].point, members[position].zone, members[position].lead = stop.point, stop.zone, stop
            end
            if #members > 1 then stop.group = members end
        end
        index = index + (members and #members or 1)
    end
    return route
end

local function questieModule(name)
    return _G.QuestieLoader:ImportModule(name)
end

local function addPoint(points, zoneDB, hbd, areaId, x, y)
    local map = zoneDB:GetUiMapIdByAreaId(areaId)
    if not map then return end
    local wx, wy, instance = hbd:GetWorldCoordinatesFromZone(x / 100, y / 100, map)
    if wx and wy then
        points[#points + 1] = { wx = wx, wy = wy, instance = instance, map = map, x = x / 100, y = y / 100 }
    end
end

local function addSpawns(points, spawns, zoneDB, hbd)
    for areaId, locations in pairs(spawns or {}) do
        for _, location in pairs(locations) do
            -- {-1, -1} es el interior de una mazmorra: no entra en la ruta.
            if location[1] ~= -1 and location[2] ~= -1 then
                addPoint(points, zoneDB, hbd, areaId, location[1], location[2])
            else
                points.inside = true
            end
        end
    end
end

local function isElite(db, questId, suggested)
    if (tonumber(suggested) or 0) > 1 then return true end
    local tag = type(db.GetQuestTagInfo) == "function" and db.GetQuestTagInfo(questId) or nil
    local tags = db.questTagIds or {}
    return tag ~= nil and (tag == tags.ELITE or tag == tags.RAID or tag == tags.HEROIC)
end

local function finisherStop(quest, db, zoneDB, hbd)
    local points, name = {}, nil
    for _, id in pairs(quest.Finisher.NPC or {}) do
        local npc = db:GetNPC(id)
        if npc and npc.friendly then
            name = name or npc.name
            addSpawns(points, npc.spawns, zoneDB, hbd)
        end
    end
    for _, id in pairs(quest.Finisher.GameObject or {}) do
        local object = db:GetObject(id)
        if object then
            name = name or object.name
            addSpawns(points, object.spawns, zoneDB, hbd)
        end
    end
    return points, name
end

-- Con la zona plegada el juego puede no encontrar la misión por su número, y al refrescarla Questie la olvidaría:
-- vale lo último que tenga de ella.
local function capabilities(eligibility, id)
    local ok, index = pcall(function() return C_QuestLog.GetLogIndexForQuestID(id) end)
    if ok and not (index and index > 0) then
        local quest = questieModule("TrackerData").GetQuest(id)
        return quest, quest and eligibility.GetCapabilities(quest)
    end
    return eligibility.RefreshAndGetCapabilities(id)
end

-- Objetos que hay que conseguir antes de un paso (llenar un cuenco, una llave…). El registro no los cuenta y Questie
-- no dice si ya se tienen. Al usarlos salen de las bolsas: got recuerda los conseguidos mientras dure la misión.
Plan.needs = {}

function Plan.Has(item)
    local count = _G.C_Item and _G.C_Item.GetItemCount or _G.GetItemCount
    local ok, has = pcall(function() return count(item) > 0 end)
    return ok and has
end

local function sourceItem(objective)
    return objective.isSpecial and objective.Type == "item" and objective.Id and objective.Index == 64 + objective.Id and objective.Id or nil
end

local function gathered(got, questId, item)
    local key = questId .. ":" .. item
    if not got[key] and Plan.Has(item) then got[key] = true end
    if not got[key] then Plan.needs[item] = true end
    return got[key]
end

-- Olvida lo guardado (objetos conseguidos y sitios ignorados) para misiones que ya no están en el registro. Al entrar, el registro puede venir vacío.
local function forget(got, log)
    if not got or #log == 0 then return end
    local present = {}
    for _, info in ipairs(log) do present[info.questID] = true end
    for key in pairs(got) do
        if not present[tonumber(key:match("^%d+"))] then got[key] = nil end
    end
end

-- Lo que toca hacer ahora de una misión: { objetivo, puntos }. Si tiene pasos que siguen a reunir objetos (invocar,
-- usar algo), esos pasos y su objetivo esperan a que no falte ninguno que se sepa dónde está.
local function pendingSteps(cap, questId, got, zoneDB, hbd)
    local items, steps, staged = {}, {}, false
    for objective in pairs(cap.objectives or {}) do
        local item = sourceItem(objective)
        staged = staged or objective.isSpecial and not item
        if not (objective.Needed and objective.Needed == objective.Collected) and not (item and gathered(got, questId, item)) then
            local points = {}
            for _, spawn in pairs(objective.spawnList or {}) do addSpawns(points, spawn.Spawns, zoneDB, hbd) end
            local list = item and #points > 0 and items or steps
            list[#list + 1] = { objective, points }
        end
    end
    if staged and #items > 0 then return items end
    for _, step in ipairs(items) do steps[#steps + 1] = step end
    return steps
end

-- Una parada por objetivo pendiente o por entrega; lo de dentro de una mazmorra queda fuera. opts filtra como Accept.
-- El segundo valor son las misiones que quedan fuera, con su motivo. Sin Questie valen los puntos del propio juego.
function Plan.Collect(opts)
    if opts and opts.source == "game" or not (_G.Questie and _G.QuestieLoader) then return Plan.CollectGame(opts) end
    if not (_G.Questie.API and _G.Questie.API.isReady) then return nil, "notready" end
    local ok, result = pcall(function()
        local eligibility, db = questieModule("TrackerMapEligibility"), questieModule("QuestieDB")
        local zoneDB, hbd = questieModule("ZoneDB"), questieModule("HBD")
        local level = UnitLevel("player")
        local stops, out = {}, {}
        local function leave(info, reason)
            out[#out + 1] = { id = "fuera:" .. info.questID, questId = info.questID, title = info.title, level = info.level, reason = reason }
        end
        local found, inside
        local function add(info, id, kind, name, points, have, need)
            inside = inside or points.inside
            if #points == 0 then return end
            found = true
            points = Plan.Without(points, opts and opts.places and opts.places[info.questID .. ":" .. id])
            if #points == 0 then
                out[#out + 1] = { id = info.questID .. ":" .. id, questId = info.questID, kind = kind, title = info.title, name = name, level = info.level, reason = "place" }
                return
            end
            stops[#stops + 1] = { id = info.questID .. ":" .. id, questId = info.questID, kind = kind,
                title = info.title, name = name or info.title, level = info.level, points = Plan.Reduce(points),
                spawns = kind == "objective" and points or nil, have = have, need = need }
        end
        local log, got = Plan.Log(), opts and opts.got or {}
        Plan.needs = {}
        forget(got, log)
        forget(opts and opts.places, log)
        for _, info in ipairs(log) do
            found, inside = false, false
            local quest, cap = capabilities(eligibility, info.questID)
            local complete = quest and cap and cap.canShowFinisher == true
            local fits, reason = Plan.Accept({ id = info.questID, level = info.level, complete = complete,
                elite = isElite(db, info.questID, info.suggestedGroup) }, level, opts)
            if not fits then
                leave(info, reason)
            elseif quest and cap then
                if complete then
                    local points, name = finisherStop(quest, db, zoneDB, hbd)
                    add(info, "fin", "turnin", name, points)
                else
                    for _, step in ipairs(pendingSteps(cap, info.questID, got, zoneDB, hbd)) do
                        local objective = step[1]
                        add(info, tostring(objective.Index or objective.Description or "?"), "objective",
                            objective.Description, step[2], tonumber(objective.Collected), tonumber(objective.Needed))
                    end
                end
            end
            if fits and not found then leave(info, inside and "inside" or "nowhere") end
        end
        table.sort(stops, function(a, b) return a.id < b.id end)
        stops.out = out
        return stops
    end)
    if not ok then return nil, "error", result end
    return result, result.out
end

-- Dónde sitúa el propio juego cada misión del registro: [id] = punto, sin Questie. Se recuerda hasta Plan.Forget,
-- porque hay que preguntar mapa por mapa y la ruta se recalcula al moverse.
local zoneMaps, gamePoints
function Plan.Forget() gamePoints = nil end

function Plan.Blizzard()
    if gamePoints then return gamePoints end
    if not zoneMaps then
        zoneMaps = {}
        for _, info in ipairs(C_Map.GetMapChildrenInfo(947, 3, true) or {}) do zoneMaps[#zoneMaps + 1] = info.mapID end
    end
    local found = {}
    for _, map in ipairs(zoneMaps) do
        for _, poi in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
            -- Una misión sale también en los mapas vecinos: manda el suyo.
            if not found[poi.questID] or poi.mapID == map then found[poi.questID] = Plan.World(map, poi.x, poi.y) end
        end
    end
    gamePoints = found
    return found
end

-- Pregunta al registro algo que este cliente puede no tener.
local function ask(name, ...)
    local ok, a, b, c = pcall(C_QuestLog[name] or error, ...)
    if ok then return a, b, c end
end

-- Grupo, banda, mazmorra y heroica, con los números de etiqueta del juego.
local GROUP_TAGS, DUNGEON = { [1] = true, [62] = true, [81] = true, [85] = true }, 81

-- El texto del juego lleva el recuento delante o detrás; la ruta lo escribe aparte.
local function withoutCount(text)
    return (tostring(text or ""):gsub("^%d+/%d+%s+", ""):gsub("%s*:%s*%d+/%d+%s*$", ""))
end

-- Qué falta por hacer: texto del primer objetivo pendiente, y su recuento si es el único.
local function pendingText(objectives)
    local first, count = nil, 0
    for _, objective in ipairs(objectives) do
        if not objective.finished then
            first, count = first or objective, count + 1
        end
    end
    if not first then return end
    local name = withoutCount(first.text)
    if count > 1 then return string.format(T("%s (y %d más)", "%s (and %d more)"), name, count - 1) end
    return name, first.numFulfilled, first.numRequired
end

-- Lo que el registro dice de una misión sin objetivos que contar: a quién volver o qué llevar.
local function logText(questId, ready)
    local ok, text = pcall(function()
        local index = C_QuestLog.GetLogIndexForQuestID(questId)
        if ready then return _G.GetQuestLogCompletionText(index) end
        return (select(2, _G.GetQuestLogQuestText(index)))
    end)
    return ok and type(text) == "string" and text ~= "" and text or nil
end

-- Como Collect, con lo que da el juego: un solo punto por misión, el de lo que toca ahora o el de la entrega.
function Plan.CollectGame(opts)
    local ok, result = pcall(function()
        local stops, out, level = { game = true }, {}, UnitLevel("player")
        local places = Plan.Blizzard()
        Plan.needs = {}
        local log = Plan.Log()
        forget(opts and opts.places, log)
        for _, info in ipairs(log) do
            local id = info.questID
            local objectives, tag = ask("GetQuestObjectives", id) or {}, ask("GetQuestTagInfo", id)
            tag = type(tag) == "table" and tag.tagID or tag
            local ready = ask("ReadyForTurnIn", id) or ask("IsComplete", id) or false
            local complete = ready or #objectives == 0
            local fits, reason = Plan.Accept({ id = id, level = info.level, complete = complete,
                elite = (tonumber(info.suggestedGroup) or 0) > 1 or GROUP_TAGS[tag] }, level, opts)
            local point = places[id]
            if fits and not complete and tag == DUNGEON then
                reason = "inside"
            elseif fits and not point then
                -- Lo que el mapa no enseña puede tener indicación de por dónde seguir.
                local map, x, y = ask("GetNextWaypoint", id)
                point = map and x and y and Plan.World(map, x, y)
                reason = not point and "nowhere" or nil
            end
            local key = id .. (complete and ":fin" or ":juego")
            if not reason and #Plan.Without({ point }, opts and opts.places and opts.places[key]) == 0 then
                out[#out + 1] = { id = key, questId = id, kind = "objective", title = info.title, name = pendingText(objectives), level = info.level, reason = "place" }
            elseif reason then
                out[#out + 1] = { id = "fuera:" .. id, questId = id, title = info.title, level = info.level, reason = reason }
            else
                local name, have, need = pendingText(objectives)
                if complete then name, have, need = logText(id, ready), nil, nil end
                -- said: el texto ya dice qué hacer, sin «Entregar:» delante.
                stops[#stops + 1] = { id = key, questId = id,
                    kind = complete and "turnin" or "objective", title = info.title, name = name or info.title,
                    level = info.level, points = { point }, have = have, need = need, said = complete and name ~= nil or nil }
            end
        end
        table.sort(stops, function(a, b) return a.id < b.id end)
        stops.out = out
        return stops
    end)
    if not ok then return nil, "error", result end
    return result, result.out
end

-- Mapas como { continente, norte, oeste, norte de abajo, oeste de la derecha }, o false. Con dos esquinas y no con la
-- función inversa del juego, que no da los puntos que caen fuera del mapa.
local corners = {}
local function corner(map)
    local found = corners[map]
    if found == nil then
        local instance, from = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0, 0))
        local _, to = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(1, 1))
        found = false
        if instance and from and to then
            local north, west = from:GetXY()
            local bottom, right = to:GetXY()
            if north ~= bottom and west ~= right then found = { instance, north, west, bottom, right } end
        end
        corners[map] = found
    end
    return found
end

-- Conversor propio, con las mismas funciones que HereBeDragons usa la ruta: (oeste, norte).
local game = {}
function game:GetPlayerWorldPosition()
    local north, west, _, instance = UnitPosition("player")
    return west, north, instance
end
function game:GetWorldCoordinatesFromZone(x, y, map)
    local c = corner(map)
    if c then return c[3] + (c[5] - c[3]) * x, c[2] + (c[4] - c[2]) * y, c[1] end
end
function game:GetZoneCoordinatesFromWorld(wx, wy, map)
    local c = corner(map)
    if c then return (wx - c[3]) / (c[5] - c[3]), (wy - c[2]) / (c[4] - c[2]) end
end

-- Conversor de coordenadas: el de Questie, el que cargue otro addon o, sin ninguno, el propio.
local function converter()
    local ok, hbd = pcall(function() return questieModule("HBD") end)
    if ok and type(hbd) == "table" and hbd.GetPlayerWorldPosition then return hbd end
    return type(_G.LibStub) == "table" and _G.LibStub("HereBeDragons-2.0", true) or game
end

function Plan.World(map, x, y)
    local ok, wx, wy, instance = pcall(function() return converter():GetWorldCoordinatesFromZone(x, y, map) end)
    if ok and wx and wy then return { wx = wx, wy = wy, instance = instance, map = map, x = x, y = y } end
end

-- Punto del mundo sobre un mapa cualquiera (de 0 a 1; fuera de ese margen si cae fuera del mapa).
function Plan.OnMap(point, map)
    local ok, x, y = pcall(function()
        local hbd = converter()
        local _, _, instance = hbd:GetWorldCoordinatesFromZone(0.5, 0.5, map)
        if instance ~= point.instance then return end
        return hbd:GetZoneCoordinatesFromWorld(point.wx, point.wy, map, true)
    end)
    if ok and x and y then return x, y end
end

local lastSeen

function Plan.Player()
    local ok, wx, wy, instance = pcall(function()
        return converter():GetPlayerWorldPosition()
    end)
    if not ok then return end
    -- En combate el juego puede devolver valores ocultos, con los que no se puede ni comparar:
    -- vale la última posición leída.
    if NS.Secret(wx) or NS.Secret(wy) or NS.Secret(instance) then return lastSeen end
    if wx and wy then
        lastSeen = { wx = wx, wy = wy, instance = instance }
        return lastSeen
    end
end

Plan.Distance = distance
