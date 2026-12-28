local _, NS = ...

-- Ruta de misiones: qué parada toca, los puntos que marca el jugador y la guía hasta ella. El cálculo está en Plan.lua; lo que
-- se ve, en Bar.lua, List.lua y Map.lua.
local Route = {}
NS.Route = Route

local Nav = _G.Trailwise
local Plan, T = NS.Plan, NS.T
local EVENT_DELAY, EVERY = 1, 10
local METERS = 0.9144
-- Puntos que pone el jugador, a mano o con las órdenes de Questie; los automáticos de otros no se suman a la ruta.
local MARK_SOURCES = { ["Nav/map"] = true, ["Nav/way"] = true, OpenMap = true, Questie = true }
local SAME_PLACE = 5

local active, scheduled, pendingCombat = false, false, false
local current, pinned, plan, events, ticker
local marksAdded, version = 0, 0
local links = setmetatable({}, { __mode = "k" })
local skipped, history = {}, {}
local replan = false      -- el siguiente cálculo no se ata a la parada actual
local zone, crossing, crossedAt

local MESSAGES = {
    notready = T("Esperando a Questie…", "Waiting for Questie…"),
    error = T("No se han podido leer las misiones", "Your quests could not be read"),
}
local REASONS = {
    ignored = T("La ignoraste", "You ignored it"),
    place = T("Ignoraste el sitio donde se hace", "You ignored the place where it is done"),
    skipped = T("La saltaste", "You skipped it"),
    level = T("Nivel demasiado alto para tus opciones", "Level too high for your options"),
    elite = T("De élite: apagadas en tus opciones", "Elite: turned off in your options"),
    inside = T("Dentro de una mazmorra", "Inside a dungeon"),
    nowhere = T("No se sabe dónde se hace", "Its place is not known"),
    away = T("En otro continente", "On another continent"),
    zone = T("Fuera de esta zona", "Outside this zone"),
}

local function store()
    _G.TrailwiseCharDB = _G.TrailwiseCharDB or {}
    local db = _G.TrailwiseCharDB
    db.route = db.route or {}
    local route = db.route
    route.ignored, route.points, route.got = route.ignored or {}, route.points or {}, route.got or {}
    route.places = route.places or {}       -- [parada] = sitios ignorados, hasta volver a conectarse
    return route
end
Route.Store = store

local function options()
    return { levelMargin = Nav:Get("routeMargin"), eliteMargin = Nav:Get("routeEliteMargin"), allowElite = Nav:Get("routeElite"),
        source = Nav:Get("routeSource"), ignored = store().ignored, got = store().got, places = store().places, skipped = skipped }
end

function Route.Describe(stop)
    if stop.kind == "point" then return T("Punto tuyo", "Your waypoint") end
    return string.format("[%d] %s", stop.level or 0, stop.title or "")
end

function Route.Name(stop)
    return (stop.kind == "turnin" and not stop.said and T("Entregar: ", "Turn in: ") or "") .. (stop.name or "")
end

-- Tramo entre dos paradas: { points = { { norte, oeste } … }, yards }, o nada mientras se calcula.
function Route.Leg(from, to)
    if from.instance == to.instance then return Nav:Between(from.instance, from.wy, from.wx, to.wy, to.wx) end
end

-- Lo que hay entre dos sitios; from sin mapa es el jugador. Entre dos paradas, andando en cuanto se sabe.
function Route.Far(from, to)
    if not from or from.instance ~= to.instance then return "" end
    if from == to then return T("misma zona", "same area") end
    if not from.map and current and to == current.point and Nav:Inside() then return T("en la zona", "in the area") end
    local leg = from.map and Route.Leg(from, to)
    return NS.Arrow.Distance(leg and leg.yards or Plan.Distance(from, to))
end

-- Lo que se lee bajo la flecha: la misión y qué hay que hacer en la parada, con lo que se lleva.
function Route.ArrowText(stop)
    if stop.kind == "point" then return stop.name end
    local parts = {}
    -- Con varias misiones en la misma zona se dicen las dos primeras.
    for index, one in ipairs(stop.group or { stop }) do
        if index > 2 then break end
        parts[index] = Route.Name(one) .. (one.need and one.need > 1 and string.format(" %d/%d", one.have or 0, one.need) or "")
    end
    return stop.title or stop.name or "", table.concat(parts, " · ")
end

local function setCurrent(stop)
    current = stop
    if not stop then return Nav:Stop("route") end
    local title, detail = Route.ArrowText(stop)
    local point = stop.point
    -- Seguir otra vez el mismo sitio solo cambia el texto.
    Nav:Follow(point.instance, point.wy, point.wx, { owner = "route", title = title, detail = detail, known = stop.kind == "turnin" })
end

-- Paradas siguientes, para que el minimapa continúe el camino, y la zona de trabajo de la actual.
local function setTail(route)
    local list, first = {}, route[1]
    if not first then return Nav:SetTail() end
    for index = 2, math.min(#route, 8) do
        local stop = route[index]
        if stop.point.instance ~= first.point.instance then break end
        if not stop.lead then list[#list + 1] = { stop.point.wy, stop.point.wx, zone = stop.zone, known = stop.kind == "turnin" } end
    end
    Nav:SetTail(list)
    if Nav.owner == "route" then Nav:SetZone(first.zone) end
end

-- El número de cada parada es el de su sitio, y es el mismo en la lista y en el mapa: lo que se hace o se entrega
-- seguido en el mismo punto comparte número. En la primera del sitio, here son todas.
function Route.SameSpot(a, b)
    return a == b or a.instance == b.instance and Plan.Distance(a, b) <= SAME_PLACE
end

function Route.Number(route)
    local number, first = 0, nil
    for _, stop in ipairs(route) do
        if first and Route.SameSpot(first.point, stop.point) then
            first.here[#first.here + 1] = stop
        else
            number, first = number + 1, stop
            stop.here = { stop }
        end
        stop.number = number
    end
    return route
end

local function markStops(stops)
    for _, saved in ipairs(store().points) do
        stops[#stops + 1] = { id = saved.id, kind = "point", name = saved.name, title = saved.name, rank = saved.rank,
            loose = saved.loose, points = { saved } }
    end
    return stops
end

local function changed(message)
    version = version + 1
    NS.RouteBar:Paint()
    NS.RouteBar:Text(message)
    NS.RouteList:Refresh()
end

-- Mapa de zona del jugador.
local function playerZone()
    local ok, map = pcall(function()
        local id = C_Map.GetBestMapForUnit("player")
        local info = id and C_Map.GetMapInfo(id)
        while info and info.mapType and info.mapType > 3 and info.parentMapID and info.parentMapID > 0 do
            id = info.parentMapID
            info = C_Map.GetMapInfo(id)
        end
        return id
    end)
    return ok and map or nil
end

local function hasStops(stops, map)
    for _, stop in ipairs(stops) do
        if stop.kind ~= "point" and not skipped[stop.id] then
            for _, point in ipairs(stop.points or {}) do if point.map == map then return true end end
        end
    end
    return false
end

-- Zona que se está haciendo. No cambia por cruzar otra de paso, solo al quedarse en ella o al acabar la que había.
local function workZone(stops)
    local now = playerZone()
    if not zone or not hasStops(stops, zone) then zone = now end
    if now == zone then
        crossing = nil
    elseif crossing ~= now then
        crossing, crossedAt = now, GetTime()
    elseif GetTime() - crossedAt > 60 and hasStops(stops, now) then
        zone, crossing = now, nil
    end
    return zone
end

-- Parte las paradas entre las de la zona (solo con sus puntos de aquí) y las demás.
function Route.SplitByZone(stops, map)
    local here, rest = {}, {}
    for _, stop in ipairs(stops) do
        local points = {}
        for _, point in ipairs(stop.points or {}) do if point.map == map then points[#points + 1] = point end end
        if stop.kind == "point" then
            here[#here + 1] = stop
        elseif #points > 0 then
            local copy = {}
            for key, value in pairs(stop) do copy[key] = value end
            copy.points = points
            here[#here + 1] = copy
        else
            rest[#rest + 1] = stop
        end
    end
    return here, rest
end

-- La zona primero y, si se quiere, el resto a continuación desde donde acabe.
local function buildPlan(stops, player, opts, state)
    local area = Nav:Get("routeArea")
    local map = area ~= "all" and not state.order and workZone(stops) or nil
    if not map then return Plan.Build(stops, player, opts, state) end
    local here, rest = Route.SplitByZone(stops, map)
    for index = #rest, 1, -1 do
        if rest[index].id == state.pinned then table.insert(here, table.remove(rest, index)) end
    end
    local first = Plan.Build(here, player, opts, state)
    if area == "only" then
        first.outside, first.others = #rest, rest
        return first
    end
    local last = first.route[#first.route]
    local second = Plan.Build(rest, last and last.point or player, opts, last and {} or state)
    for _, stop in ipairs(second.route) do first.route[#first.route + 1] = stop end
    for _, stop in ipairs(second.away) do first.away[#first.away + 1] = stop end
    first.length = (first.length or 0) + (second.length or 0)
    -- Zona acabada: la siguiente pasa a ser la del próximo destino, sin que la ruta cambie de idea por el camino.
    if not last and second.route[1] then zone = second.route[1].point.map end
    return first
end

-- Sin nada que hacer en este continente se sigue en el que más paradas tenga; la guía lleva hasta el embarque.
function Route.Abroad(result, opts, state)
    if #result.route > 0 or #result.away == 0 then return result end
    local counts, from = {}, {}
    for _, stop in ipairs(result.away) do
        for _, point in ipairs(stop.points or {}) do
            if point.instance and not (counts[point.instance] and counts[point.instance].last == stop) then
                local one = counts[point.instance] or { n = 0 }
                one.n, one.last, counts[point.instance] = one.n + 1, stop, one
                from[point.instance] = from[point.instance] or point
            end
        end
    end
    local best
    for instance, one in pairs(counts) do
        if not best or one.n > counts[best].n or one.n == counts[best].n and instance < best then best = instance end
    end
    if not best then return result end
    -- Con la parada que se sigue como origen, el recorrido no cambia de idea en cada cálculo.
    local start = state.current and state.current.point
    if not start or start.instance ~= best then start = from[best] end
    local there = Plan.Build(result.away, start, opts, {})
    there.order, there.outside, there.others = result.order, result.outside, result.others
    return there
end

-- Todo lo que no entra en la ruta, con su motivo: nada desaparece sin explicación.
function Route.LeftOut(stops, result, out)
    local list = {}
    local function add(stop, reason)
        list[#list + 1] = { id = stop.id, questId = stop.questId, title = stop.title, name = stop.name, kind = stop.kind, level = stop.level,
            out = true, reason = reason, text = REASONS[reason] or reason }
    end
    for _, stop in ipairs(stops) do if skipped[stop.id] then add(stop, "skipped") end end
    for _, stop in ipairs(out or {}) do add(stop, stop.reason) end
    for _, stop in ipairs(result.others or {}) do if not skipped[stop.id] then add(stop, "zone") end end
    for _, stop in ipairs(result.away or {}) do add(stop, "away") end
    return list
end

-- Coste entre dos puntos si ya se sabe. El jugador no lleva mapa de zona.
local keys = setmetatable({}, { __mode = "k" })
local function keyOf(point)
    keys[point] = keys[point] or Nav.CostKey(point.wy, point.wx)
    return keys[point]
end
local function cost(a, b)
    if a.instance == b.instance and b.map then return Nav:Cost(a.map and keyOf(a) or nil, keyOf(b)) end
end

-- Pide lo que cuesta ir entre las paradas que se ordenan primero: las de la zona, si la hay. A cada una le bastan sus sitios
-- más próximos al jugador.
local MANY = 4
local function measure(stops, player)
    if not Nav:Has(player.instance) then
        Plan.cost = nil
        return
    end
    Plan.cost = cost
    local map = Nav:Get("routeArea") ~= "all" and playerZone() or nil
    local wanted = map and Route.SplitByZone(stops, map) or stops
    if #wanted < 2 then wanted = stops end
    local list, seen = {}, {}
    for _, stop in ipairs(wanted) do
        local near = {}
        for _, point in ipairs(stop.points or {}) do
            if point.instance == player.instance then
                near[#near + 1] = { point.wy, point.wx, (point.wx - player.wx) ^ 2 + (point.wy - player.wy) ^ 2 }
            end
        end
        table.sort(near, function(a, b) return a[3] < b[3] end)
        for index = 1, math.min(MANY, #near) do
            local key = Nav.CostKey(near[index][1], near[index][2])
            if not seen[key] then
                seen[key] = true
                list[#list + 1] = near[index]
            end
        end
    end
    Nav:Survey(player.instance, list, { x = player.wy, y = player.wx }, function() Route:Schedule() end)
end

-- Lo que se anda en toda la ruta, con lo que se sabe de cada tramo.
function Route:Length()
    local sum, previous = 0, Plan.Player()
    for _, stop in ipairs(plan and plan.route or {}) do
        if previous and previous.instance == stop.point.instance then
            local leg = previous.map and Route.Leg(previous, stop.point)
            sum = sum + (leg and leg.yards or Plan.Distance(previous, stop.point))
        end
        previous = stop.point
    end
    return sum
end

-- Última ruta calculada, para poder revisarla desde los archivos de datos.
local function remember(player)
    local list, previous = {}, player
    for index, stop in ipairs(plan.route) do
        list[index] = string.format("%s|[%d] %s|%s|%d:%.1f,%.1f|%s", stop.id, stop.level or 0, stop.title or "",
            stop.name or "", stop.point.map, stop.point.x * 100, stop.point.y * 100, Route.Far(previous, stop.point))
        previous = stop.point
    end
    store().last = { route = list, away = #plan.away, level = UnitLevel("player") }
end

-- force: lo ha pedido el jugador con un botón, así que no espera a salir de combate.
function Route:Refresh(force)
    if not active then return end
    if not force and InCombatLockdown() then pendingCombat = true return end
    pendingCombat = false
    if force then Plan.Forget() end
    local opts = options()
    local stops, reason, err = Plan.Collect(opts)
    local out = stops and reason or {}
    local player = Plan.Player()
    self.problem = not stops and MESSAGES[reason] or nil
    if not stops and #store().points > 0 and reason ~= "error" then stops = {} end
    if not stops then
        if reason == "error" and not self.reported then
            self.reported = true
            geterrorhandler()(err)
        end
        plan = nil
        setCurrent(nil)
        return changed(MESSAGES[reason])
    end
    markStops(stops)
    if not player then return NS.RouteBar:Text(T("Sin posición aquí", "No position here")) end
    -- Quien se aleja de la parada fijada ya va a otra cosa.
    if pinned and self.pinnedAt and current and current.id == pinned
        and Plan.Distance(player, current.point) > self.pinnedAt + 200 then pinned = nil end
    -- Al llegar los datos de Questie más tarde, un orden a mano guardado no debe vaciarse.
    local ordered = not self.problem and store().order or nil
    measure(stops, player)
    local state = { current = not replan and current or nil, pinned = pinned, order = ordered }
    plan = buildPlan(stops, player, opts, state)
    if Nav:Get("routeAbroad") and Nav:Get("links") and Nav:Get("routeArea") ~= "only" then plan = Route.Abroad(plan, opts, state) end
    replan = false
    Plan.Zones(plan.route, plan.order ~= nil)
    Route.Number(plan.route)
    if plan.order and #plan.order > 0 then store().order = plan.order end
    plan.out = Route.LeftOut(stops, plan, out)
    setCurrent(plan.route[1])
    setTail(plan.route)
    remember(player)
    changed()
end

function Route:Schedule()
    if scheduled or not active then return end
    scheduled = true
    C_Timer.After(EVENT_DELAY, function()
        scheduled = false
        Route:Refresh()
    end)
end

function Route:Skip()
    if not current then return end
    skipped[current.id] = true
    history[#history + 1] = { kind = "skip", stop = current }
    pinned = nil
    self:Refresh(true)
end

-- Quita de la ruta la misión entera, o el punto si es uno propio.
function Route:Drop(stop)
    stop = stop or current
    if not stop then return end
    if stop.kind == "point" then
        history[#history + 1] = { kind = "point", stop = stop, saved = self:RemovePoint(stop.id, true) }
    else
        store().ignored[stop.questId] = true
        history[#history + 1] = { kind = "ignore", stop = stop }
    end
    if pinned == stop.id then pinned = nil end
    self:Refresh(true)
end

-- Ahí no está: quita ese sitio de la parada y se va a otro de los suyos; si no le queda ninguno, sale de la ruta.
function Route:IgnorePlace(stop, at)
    stop = stop or current
    if not stop or stop.kind ~= "objective" then return end
    local places = store().places
    local place = Plan.Place(stop, at or stop.point)
    places[stop.id] = places[stop.id] or {}
    table.insert(places[stop.id], place)
    history[#history + 1] = { kind = "place", stop = stop, place = place }
    self:Refresh(true)
end

-- Vuelve a contar con todos los sitios de una parada.
function Route:RestorePlaces(id)
    store().places[id] = nil
    self:Refresh(true)
end

function Route:IgnoredPlaces(id) return #(store().places[id] or {}) end

function Route:CanGoBack() return #history > 0 end

function Route:Back()
    local last = table.remove(history)
    if not last then return end
    if last.kind == "skip" then
        skipped[last.stop.id] = nil
    elseif last.kind == "point" then
        if last.saved then table.insert(store().points, 1, last.saved) end
    elseif last.kind == "place" then
        local places = store().places[last.stop.id] or {}
        for index = #places, 1, -1 do if places[index] == last.place then table.remove(places, index) end end
        if #places == 0 then store().places[last.stop.id] = nil end
    else
        store().ignored[last.stop.questId] = nil
    end
    -- Fijada: quien vuelve a una parada quiere ir a ella aunque haya otra más cerca.
    pinned = last.stop.id
    local player = Plan.Player()
    self.pinnedAt = player and last.stop.point and Plan.Distance(player, last.stop.point) or nil
    self:Refresh(true)
end

-- Guarda el orden tal como lo deja el jugador en la lista; lo saltado o lejano conserva su sitio al final.
function Route:Move(from, to)
    local route = plan and plan.route
    if not route or not route[from] or from == to then return end
    local order, seen = {}, {}
    for _, stop in ipairs(route) do order[#order + 1] = stop.id end
    table.insert(order, math.max(1, math.min(#order, to)), table.remove(order, from))
    for _, id in ipairs(order) do seen[id] = true end
    for _, id in ipairs(store().order or {}) do
        if not seen[id] then order[#order + 1] = id end
    end
    store().order, pinned = order, nil
    self:Refresh(true)
end

function Route:IsManual() return store().order ~= nil end

-- Vuelve al recorrido más corto desde donde está el jugador: suelta el orden a mano y lo que se puso el primero.
function Route:Reorder()
    store().order, pinned, replan = nil, nil, true
    for _, saved in ipairs(store().points) do saved.loose = true end
    self:Refresh(true)
end

-- Vuelve a meter en la ruta una parada saltada o una misión ignorada.
function Route:Bring(stop)
    if stop.reason == "skipped" then skipped[stop.id] = nil elseif stop.reason == "place" then store().places[stop.id] = nil elseif stop.reason == "ignored" then store().ignored[stop.questId] = nil end
    self:Refresh(true)
end

-- Todas las saltadas e ignoradas a la vez.
function Route:Restore()
    for id in pairs(skipped) do skipped[id] = nil end
    history, pinned = {}, nil
    store().ignored, store().places = {}, {}
    self:Refresh(true)
end

-- Como recién instalada: sin orden a mano, puntos propios, saltadas ni ignoradas. Las opciones no se tocan.
function Route:Reset()
    local db = store()
    while db.points[1] do self:RemovePoint(db.points[1].id, true) end
    if self.gamePin then
        self.gamePin = nil
        pcall(function() C_Map.ClearUserWaypoint() end)
    end
    for id in pairs(skipped) do skipped[id] = nil end
    db.ignored, db.places, db.got, db.order, pinned, history = {}, {}, {}, nil, nil, {}
    zone, crossing, replan = nil, nil, true
    self:Refresh(true)
end

function Route:HiddenCount()
    local count = 0
    for _ in pairs(skipped) do count = count + 1 end
    for _ in pairs(store().ignored) do count = count + 1 end
    for _, places in pairs(store().places) do count = count + #places end
    return count
end

function Route:Active() return active end
function Route:Version() return version end
function Route:GetCurrent() return current, plan end

-- Añade un punto propio y lo pone el primero. Varios seguidos (una lista pegada) quedan en su orden.
function Route:AddPoint(map, x, y, name, from)
    if not active then return end
    local world = Plan.World(map, x, y)
    if not world then return end
    local points = store().points
    local again
    for _, saved in ipairs(points) do
        if saved.instance == world.instance and Plan.Distance(saved, world) < SAME_PLACE then
            if not saved.loose or self.gamePin == saved.id then return saved.id, false end
            again = saved
        end
    end
    local now = GetTime()
    local rank
    local first = points[1]
    for _, saved in ipairs(points) do
        if saved.rank < first.rank then first = saved end
    end
    if self.lastMark and now - self.lastMark.time < 1 and self.lastMark.rank then
        self.lastMark.step = self.lastMark.step / 2
        rank = self.lastMark.rank + self.lastMark.step
    else
        rank = first and first.rank - 1 or 0
        self.lastMark = { step = 0.5 }
    end
    self.lastMark.time, self.lastMark.rank = now, rank
    -- Marcado otra vez después de reordenar: vuelve a ir el primero.
    if again then
        again.loose, again.rank, pinned = nil, rank, nil
        self:Refresh(true)
        return again.id, true
    end
    local db = store()
    db.nextPoint = (db.nextPoint or 0) + 1
    world.id, world.rank, world.from = "punto:" .. db.nextPoint, rank, from
    world.name = name and name ~= "" and name or string.format(T("Punto marcado (%.0f, %.0f)", "Waypoint (%.0f, %.0f)"), x * 100, y * 100)
    points[#points + 1] = world
    marksAdded, pinned = marksAdded + 1, nil
    self:Refresh(true)
    return world.id, true
end

function Route:RemovePoint(id, silent)
    local points = store().points
    for index, saved in ipairs(points) do
        if saved.id == id then
            table.remove(points, index)
            for uid, linked in pairs(links) do
                if linked == id then
                    links[uid] = nil
                    NS.Points.API:RemoveWaypoint(uid)
                end
            end
            if not silent then self:Refresh(true) end
            return saved
        end
    end
end

local function hasPoint(id)
    for _, saved in ipairs(store().points) do
        if saved.id == id then return saved end
    end
end

-- Enlaza un punto marcado con el que ya hubiera en la ruta; cierto si lo había.
local function linkSaved(uid)
    local world = Plan.World(uid[1], uid[2], uid[3])
    for _, saved in ipairs(world and store().points or {}) do
        if saved.instance == world.instance and Plan.Distance(saved, world) < SAME_PLACE then
            links[uid] = saved.id
            return true
        end
    end
end

-- Cierto si la ruta ya enseña ese punto con su número.
function Route:Owns(uid) return active and links[uid] ~= nil end

-- Lleva a un punto marcado, lo haya puesto quien lo haya puesto. Falso si la ruta está apagada.
function Route:Take(uid)
    if not active then return false end
    links[uid] = self:AddPoint(uid[1], uid[2], uid[3], uid.title, uid.from)
    return links[uid] ~= nil
end

function Route:OnMarkAdded(uid)
    if not active or type(uid) ~= "table" or not MARK_SOURCES[uid.from or ""] then return end
    self:Take(uid)
end

function Route:OnMarkRemoved(uid)
    local id = links[uid]
    links[uid] = nil
    if not id or not active then return end
    local before = marksAdded
    -- OpenMap quita el pin anterior al poner otro: se mira después.
    C_Timer.After(0, function()
        if not active or not hasPoint(id) then return end
        if uid.from == "OpenMap" and marksAdded ~= before then return end
        for _, linked in pairs(links) do
            if linked == id then return end
        end
        Route:RemovePoint(id)
    end)
end

-- El pin del propio juego (también lo ponen OpenMap y otros mapas).
function Route:OnGamePin()
    if not active then return end
    local ok, pin = pcall(function() return C_Map.GetUserWaypoint() end)
    pin = ok and pin or nil
    if pin and pin.position then
        local id = self:AddPoint(pin.uiMapID, pin.position.x, pin.position.y, nil, "pin")
        if id then self.gamePin = id end
    elseif self.gamePin then
        local id = self.gamePin
        self.gamePin = nil
        if hasPoint(id) then self:RemovePoint(id) end
    end
end

-- Punto propio visitado: fuera, y a por la siguiente parada.
function Route:CheckArrival()
    local stop = current
    if not stop or stop.kind ~= "point" then return end
    local player = Plan.Player()
    if not player or player.instance ~= stop.point.instance then return end
    if Plan.Distance(player, stop.point) * METERS > Nav:Get("routeArrival") then return end
    if self.gamePin == stop.id then
        self.gamePin = nil
        pcall(function() C_Map.ClearUserWaypoint() end)
    end
    NS.Arrow:Arrive(stop.name)
    self:RemovePoint(stop.id)
end

local listening = false
local function listen()
    local marks = NS.Points.API
    if not listening then
        listening = true
        marks.RegisterCallback(Route, "WaypointAdded", function(_, uid) Route:OnMarkAdded(uid) end)
        marks.RegisterCallback(Route, "WaypointRemoved", function(_, uid) Route:OnMarkRemoved(uid) end)
    end
    -- Los marcados con la ruta apagada se suman a ella.
    pcall(function()
        for _, entries in pairs(marks.waypoints) do
            for _, uid in pairs(entries) do
                if MARK_SOURCES[uid.from or ""] and not linkSaved(uid) then Route:Take(uid) end
            end
        end
    end)
end

-- Abre el mapa por el punto de la parada y lo resalta. Elegir la misión y abrir el mapa con el cliente deja que
-- lo mueva el código del juego y no el nuestro.
function Route:ShowOnMap(stop)
    local map = stop.point and stop.point.map
    if stop.questId then
        if C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, stop.questId) end
        -- El registro solo despliega la zona del mapa abierto: tiene que ser la que el juego da a la misión.
        local ok, own = pcall(function() return GetQuestUiMapID(stop.questId) end)
        if ok and own and own ~= 0 then map = own end
    end
    if map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, map) end
    if stop.point then NS.RouteMap:Highlight(stop) end
end

-- Si el clic del botón seguro no ha abierto la descripción, se pide directamente.
function Route.EnsureDetails(questId)
    if InCombatLockdown() then return end
    local panel = _G.QuestMapFrame
    if panel and panel.DetailsFrame and panel.DetailsFrame:IsVisible() then return end
    if panel and panel:IsVisible() and type(QuestMapFrame_ShowQuestDetails) == "function" then
        pcall(QuestMapFrame_ShowQuestDetails, questId)
    elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
        pcall(QuestMapFrame_OpenToQuestDetails, questId)
    end
end

function Route.ExpandQuest(questId)
    pcall(function()
        for index = C_QuestLog.GetLogIndexForQuestID(questId), 1, -1 do
            local info = C_QuestLog.GetInfo(index)
            if info and info.isHeader then
                if info.isCollapsed then ExpandQuestHeader(index) end
                return
            end
        end
    end)
end

local function reread()
    Plan.Forget()
    Route:Schedule()
end
local HANDLERS = {
    QUEST_LOG_UPDATE = reread, QUEST_TURNED_IN = reread, PLAYER_LEVEL_UP = reread, ZONE_CHANGED_NEW_AREA = reread, QUEST_POI_UPDATE = reread,
    -- Conseguir un objeto previo no siempre cambia el registro de misiones.
    BAG_UPDATE_DELAYED = function()
        for item in pairs(Plan.needs) do
            if Plan.Has(item) then return Route:Schedule() end
        end
    end,
    USER_WAYPOINT_UPDATED = function() Route:OnGamePin() end,
    PLAYER_REGEN_ENABLED = function() if pendingCombat then Route:Refresh() end end,
}

-- Los sitios ignorados aguantan recargar la interfaz, pero al volver a conectarse se cuenta otra vez con todos.
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(_, _, initial)
    if not initial then return end
    store().places = {}
    Route:Schedule()
end)
Route.login = login

local textElapsed, routeElapsed, moved, lastPlace = 0, 0, false, nil
local function tick(_, elapsed)
    textElapsed, routeElapsed = textElapsed + elapsed, routeElapsed + elapsed
    if textElapsed < 1 then return end
    textElapsed = 0
    Route:CheckArrival()
    -- La posición y no GetUnitSpeed: en combate la velocidad es un valor oculto.
    local here = Plan.Player()
    if here and (not lastPlace or here.instance ~= lastPlace.instance or Plan.Distance(here, lastPlace) > 10) then
        moved, lastPlace = lastPlace ~= nil, here
    end
    if moved and routeElapsed >= EVERY then
        moved, routeElapsed = false, 0
        Route:Refresh()
    elseif current and plan then
        NS.RouteBar:Text()
    end
end

local function enable()
    active = true
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(_, event) HANDLERS[event]() end)
        ticker = CreateFrame("Frame", nil, UIParent)
        ticker:SetScript("OnUpdate", tick)
        if _G.Questie and _G.Questie.API and _G.Questie.API.RegisterOnReady then
            _G.Questie.API.RegisterOnReady(function() Route:Schedule() end)
        end
    end
    -- Un cliente que no tenga alguno da error al pedirlo.
    for event in pairs(HANDLERS) do pcall(events.RegisterEvent, events, event) end
    ticker:Show()
    NS.RouteBar:Apply()
    NS.RouteBar:Text(T("Buscando tus misiones…", "Looking for your quests…"))
    NS.RouteMap:Enable()
    listen()
    Route:Schedule()
end

local function disable()
    active, plan = false, nil
    events:UnregisterAllEvents()
    ticker:Hide()
    setCurrent(nil)
    Nav:SetTail()
    NS.RouteBar:Apply()
    NS.RouteList:Hide()
    NS.RouteMap:Disable()
end

-- Al entrar y tras cambiar una opción.
function Route:Apply()
    local wanted = Nav:Get("route")
    if wanted ~= active then
        if wanted then enable() else disable() end
    elseif active then
        NS.RouteBar:Apply()
        self:Schedule()
    end
end
