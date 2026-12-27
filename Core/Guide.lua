local ADDON, NS = ...

-- Seguimiento de un destino: calcula el camino en segundo plano, avanza por él y lo rehace al desviarse.
-- Coordenadas del mundo como las de UnitPosition: x al norte, y al oeste, en yardas.
local Guide = {}
_G.Trailwise = Guide

local Data, Search = NS.Data, NS.Search
local sqrt, huge = math.sqrt, math.huge
-- La carpeta de cada mapa: Trailwise_Map_Kalimdor o, en la versión de desarrollo, TrailwiseDev_Map_Kalimdor, para que puedan estar
-- instaladas las dos. Llevan nombre y no número para que nadie las borre creyendo que son versiones viejas.
local MAPS = { [0] = "EasternKingdoms", [1] = "Kalimdor", [2991] = "ZephrasIsle", [2995] = "HyjalCrater" }
local TICK, RETRY = 0.2, 1
-- El camino es elástico: mientras el jugador se mueve se vuelve a trazar desde donde está hasta un punto
-- lejano (AHEAD yardas), que avanza con él. De vez en cuando se busca además si hay otro camino mejor.
local STEP = 4
local AHEAD = 600
local WHOLE = 15    -- segundos entre búsquedas completas
local CASTAWAY = 200 -- yardas que hay que alejarse para volver a mirar si conviene un hechizo
local LOST = 40     -- fuera del camino por más de esto, la búsqueda completa no espera
local PASS, WIDE = 5, 45
local LOOK = 30     -- la flecha mira a esta distancia, para girar poco a poco en las esquinas

Guide.Register = Data.Register

local goal, path, at, job, listener, version = nil, nil, 1, nil, nil, 0
local legs, queue, legJob, legCount = {}, {}, nil, 0
local here, wait, retry, whole = nil, 0, 0, 0
local missing = {}
local tracedAt
local driver
local stage         -- adónde se va dentro de este mapa: el destino o el embarque hacia él
local floor         -- piso del último trazado { id, x, y, map }
local held          -- lo que se seguía antes de ir al cuerpo { mapa, x, y, opts }
local SHAFT = 14    -- junto a un ascensor no se sabe en qué piso se está
local ride          -- ascensor al que se ha llegado { x, y }; al alejarse de él se da por hecho el viaje

local zone, inside  -- contorno donde se hace lo que se sigue, { { norte, oeste } … } antihorario, y si ya se está en él
local LEAVE = 20    -- hay que alejarse esto del borde para volver a guiar

-- Solo se sueltan sectores cuando no queda ninguna búsqueda a medias.
local function release(map) if not job and not legJob and not (NS.Survey and NS.Survey:Busy()) then Data.Idle(map) end end

local function length(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

local function secret(value) return _G.issecretvalue and _G.issecretvalue(value) or false end

-- En combate la posición puede venir oculta: vale la última leída.
local function player()
    local x, y, _, map = UnitPosition("player")
    if secret(x) or secret(y) or secret(map) or not x then return here end
    here = { x = x, y = y, map = map }
    return here
end

-- Los datos de cada continente van en un addon aparte que se carga al hacer falta.
function Guide:Has(map)
    if Data.Has(map) then return true end
    if map == nil or missing[map] or not MAPS[map] then return false end
    local ok, loaded = pcall(C_AddOns.LoadAddOn, ADDON .. "_Map_" .. MAPS[map])
    if ok and loaded and Data.Has(map) then return true end
    missing[map] = true
    return false
end

-- Enlaces fijos y, si el viaje es lo bastante largo para que compensen, vuelos.
local function air(map, ax, ay, bx, by)
    local taxi = NS.Taxi
    return taxi and taxi:Air(map, Guide:Get("flights") and length(ax, ay, bx, by) > taxi.FAR)
end

-- El destino o, si está en otro continente, dónde embarcar.
local function pick(me)
    if me.map == goal.map then return goal end
    if stage and stage.map == me.map and stage.via then return stage end
    return NS.Links and Guide:Get("links") and NS.Links:Toward(me, goal, NS.Taxi.Speed()) or nil
end

-- Lo que se sabe del piso: el del último trazado o, sin nada y a cielo abierto, el de arriba.
local function level(me)
    if floor and floor.map == me.map and length(me.x, me.y, floor.x, floor.y) < 80 then return { floor = floor } end
    if IsIndoors and not IsIndoors() then return { top = true } end
end

-- Punto donde se coge el vuelo, si lo hay: hasta ahí se anda y lo de después no cuenta todavía.
local function markBoard(route, from)
    route.board, route.landing = nil, nil
    for i, p in ipairs(route.points) do
        if p.fly and i >= (from or 1) then
            if not route.board then route.board = math.max(1, i - 1) elseif not route.points[i - 1].fly then break end
            if not route.landing or p.fly > 0 and not NS.Taxi.IsSpell(route.landing) then route.landing = p.fly end
        end
    end
    return route
end

-- Hechizo que toca lanzar ahora, si lo siguiente no es andar.
local function casting()
    if stage and stage.via and NS.Taxi.IsSpell(stage.via) then return stage.via end
    if path and path.board == 1 and path.landing and NS.Taxi.IsSpell(path.landing) then return path.landing end
end

local function last() return path.board or #path.points end

local function tell()
    version = version + 1
    if listener then listener() end
end

-- Sin datos o sin camino, línea recta: siempre hay flecha.
local function straight(me)
    path, at = { points = { { me.x, me.y }, { stage.x, stage.y } }, detail = 2, direct = true, from = me }, 2
end

-- Punto del camino hasta el que se vuelve a trazar.
local function anchor()
    local points = path.points
    local run = length(here.x, here.y, points[at][1], points[at][2])
    for i = at, last() - 1 do
        if run > AHEAD then return i end
        run = run + length(points[i][1], points[i][2], points[i + 1][1], points[i + 1][2])
    end
    return last()
end

local function start(near)
    local me = player()
    if not me or not goal then return end
    local before = stage
    stage = pick(me)
    if not stage then return end
    if stage ~= before then near = false end
    if casting() == stage.via and stage.via then
        path, at = { points = { { me.x, me.y }, { me.x, me.y } }, detail = 2 }, 2
        return tell()
    end
    if goal.straight or not Guide:Has(stage.map) then
        straight(me)
        return tell()
    end
    local target = stage
    retry = 0
    near = near and path and not path.direct
    local old, index = path, near and anchor() or nil
    if not near then whole = 0 end
    local x, y = target.x, target.y
    if near then x, y = old.points[index][1], old.points[index][2] end
    local flights = not near and air(target.map, me.x, me.y, x, y) or nil
    local from = level(me)
    job = coroutine.create(function() return Search.Route(target.map, me.x, me.y, x, y, huge, flights, from) end)
    Guide.job = { from = me, target = target, old = near and old or nil, index = index }
end

local function finish(ok, route, why)
    local target, old, index = Guide.job.target, Guide.job.old, Guide.job.index
    Guide.from = Guide.job.from
    job, Guide.job = nil, nil
    release(target.map)
    if target ~= stage or not goal then return end
    local from = Guide.from
    if ok and route and route.ids and not route.partial then floor = { id = route.ids[1], x = from.x, y = from.y, map = target.map } end
    if old then
        -- Trozo cercano: sustituye a lo que había hasta el punto lejano. Si no sale, sigue valiendo lo anterior.
        if not ok or not route or route.partial or old ~= path then
            whole = WHOLE
            return
        end
        local points = route.points
        route.detail = #points
        for i = index + 1, #old.points do points[#points + 1] = old.points[i] end
        path, at = markBoard(route), math.min(2, #points)
        path.excess, path.deadly = old.excess, old.deadly
        return tell()
    end
    Guide.problem = not ok and route or why
    if ok and route and path and not path.direct and not path.lost then
        -- Entre dos caminos parecidos se queda el que ya se sigue, para no cambiar de idea a cada paso.
        if route.yards > (Guide:Remaining() + path.excess) * 0.93 then return end
    end
    if ok and route then
        path, at = markBoard(route), math.min(2, #route.points)
        path.deadly = NS.Risk:Deadly(target.map, path.points, last())
        -- Lo que el coste añade a la distancia (nadar, volar), para comparar luego con otros caminos.
        path.excess = route.yards - (Guide:Remaining() or 0)
    elseif here then
        straight(here)
    end
    tell()
end

local function toSegment(px, py, a, b)
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = dx * dx + dy * dy
    local t = l > 0 and ((px - a[1]) * dx + (py - a[2]) * dy) / l or 0
    t = t < 0 and 0 or t > 1 and 1 or t
    return length(px, py, a[1] + dx * t, a[2] + dy * t)
end

-- Cierto si ya se ha dejado atrás el giro i: basta con rebasarlo, no hay que pisarlo.
local function beyond(me, points, i)
    local v, after = points[i], points[i + 1]
    local d = length(me.x, me.y, v[1], v[2])
    if d < PASS then return true end
    return d < WIDE and (me.x - v[1]) * (after[1] - v[1]) + (me.y - v[2]) * (after[2] - v[2]) > 0
end

-- Avanza por el camino y dice cuánto se aparta de él el jugador.
local function advance(me)
    local points = path.points
    if path.direct then return 0 end
    local best, index = huge, at
    -- Solo los tramos próximos: el camino puede volver a pasar cerca más adelante.
    local run = 0
    for i = at, last() do
        local d = toSegment(me.x, me.y, points[i - 1] or points[i], points[i])
        if d < best - 0.5 then best, index = d, i end
        if i < #points then run = run + length(points[i][1], points[i][2], points[i + 1][1], points[i + 1][2]) end
        if run > 150 then break end
    end
    while index < last() and beyond(me, points, index) do index = index + 1 end
    if index ~= at then
        at = index
        tell()
    end
    return best
end

-- Lo que se anda siguiendo unos puntos, sin contar lo que se vuela.
local function walked(points)
    local sum = 0
    for i = 2, #points do
        if not points[i].fly then sum = sum + length(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2]) end
    end
    return sum
end

-- Tramos entre paradas, para dibujarlos: se calculan de uno en uno cuando no hay nada más urgente.
local function stepLegs()
    local leg = queue[1]
    if not legJob then
        local flights = air(leg.map, leg[1], leg[2], leg[3], leg[4])
        legJob = coroutine.create(function() return Search.Route(leg.map, leg[1], leg[2], leg[3], leg[4], huge, flights) end)
    end
    local ok, route = NS.Step(legJob)
    if coroutine.status(legJob) ~= "dead" then return end
    legJob = nil
    release(leg.map)
    table.remove(queue, 1)
    if ok and route then
        leg.points, leg.yards = route.points, walked(route.points)
    else
        -- Sin camino conocido: la recta, para no cortar la línea ni volver a pedirlo.
        leg.points, leg.yards = { { leg[1], leg[2] }, { leg[3], leg[4] } }, length(leg[1], leg[2], leg[3], leg[4])
    end
    version = version + 1
end

-- En la puerta del ascensor el camino ya sigue desde la otra planta. Devuelve si se está todavía en él.
local function lift(me)
    local board = path and path.board
    local exit = board and path.landing < 0 and NS.Links.Kind(path.landing) == "lift" and path.points[board + 1]
    local door = exit and path.points[board]
    if door and math.min(length(me.x, me.y, door[1], door[2]), length(me.x, me.y, exit[1], exit[2])) < PASS then
        ride = { x = me.x, y = me.y, id = path.landing }
        floor = exit.floor and { id = exit.floor, x = exit[1], y = exit[2], map = me.map }
        at = math.min(board + 2, #path.points)
        markBoard(path, board + 2)
        job, Guide.job = nil, nil
        tell()
    end
    if ride and length(me.x, me.y, ride.x, ride.y) < SHAFT then return true end
    ride = nil
end

-- Yardas hasta el borde de un contorno: positivas dentro, negativas fuera.
local function depth(outline, x, y)
    local least = huge
    for i = 1, #outline do
        local a, b = outline[i], outline[i % #outline + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        least = math.min(least, (dx * (y - a[2]) - dy * (x - a[1])) / sqrt(dx * dx + dy * dy))
    end
    return least
end

local function crossing(outline, a, b)
    local from, to = 0, 1
    local first = depth(outline, a[1], a[2]) >= 0
    for _ = 1, 10 do
        local t = (from + to) / 2
        if (depth(outline, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t) >= 0) == first then from = t else to = t end
    end
    return { a[1] + (b[1] - a[1]) * to, a[2] + (b[2] - a[2]) * to }
end

-- El camino sin lo que cae dentro de la zona de la que sale y de la zona a la que llega. Puede quedar vacío.
local cuts = setmetatable({}, { __mode = "k" })
function Guide:Cut(points, leaving, entering)
    if not leaving and not entering then return points end
    local saved = cuts[points]
    if saved and saved.leaving == leaving and saved.entering == entering then return saved.points end
    local list, first = {}, 1
    if leaving then
        for i = 1, #points do
            if depth(leaving, points[i][1], points[i][2]) >= 0 then first = i + 1 else break end
        end
        if first > 1 and points[first] and not points[first].fly then list[1] = crossing(leaving, points[first - 1], points[first]) end
    end
    for i = first, #points do
        if entering and depth(entering, points[i][1], points[i][2]) >= 0 then
            local before = list[#list]
            if before and not points[i].fly then list[#list + 1] = crossing(entering, before, points[i]) end
            break
        end
        list[#list + 1] = points[i]
    end
    if #list < 2 then list = {} end
    cuts[points] = { leaving = leaving, entering = entering, points = list }
    return list
end

local function checkZone(me)
    local now = zone ~= nil and Guide.owner == "route" and goal.map == me.map
        and depth(zone, me.x, me.y) >= (inside and -LEAVE or 0)
    if now == (inside or false) then return end
    inside = now
    -- Al salir, el camino que había ya no sale de aquí.
    if not now then whole, tracedAt = WHOLE, nil end
    tell()
end

-- Zona de trabajo del destino actual; dentro de ella no hay camino que seguir.
function Guide:SetZone(outline)
    zone = outline
    if goal and here then checkZone(here) end
end
function Guide:Zone() if goal and self.owner == "route" then return zone end end
function Guide:Inside() return goal ~= nil and self.owner == "route" and inside == true end

local function update(_, elapsed)
    if job then
        local ok, route, why = NS.Step(job)
        if coroutine.status(job) == "dead" then finish(ok, route, why) end
    elseif NS.Camps:Busy() then
        -- Antes que los demás encargos: con el peligro sabido, todos cambian.
        if NS.Camps:Step() then Guide:Forget() end
    elseif queue[1] then
        stepLegs()
    elseif NS.Survey and NS.Survey:Busy() then
        NS.Survey:Step()
    end
    if goal then
        if NS.Arrow then NS.Arrow:Update(elapsed) end
        if NS.Mini then NS.Mini:Update(elapsed) end
        if NS.Points then NS.Points:Update(elapsed) end
    elseif NS.Arrow and NS.Arrow:Leaving() then
        NS.Arrow:Update(elapsed)
    end
    if not goal and not queue[1] and not (NS.Arrow and NS.Arrow:Leaving()) and not (NS.Survey and NS.Survey:Busy()) then driver:Hide() end
    wait, retry = wait + elapsed, retry + elapsed
    if wait < TICK then return end
    wait = 0
    local me = goal and player()
    if not me then return end
    if not stage or stage.map ~= me.map or stage.via and me.map == goal.map then
        if job then return end
        path, floor = nil, nil
        if retry < RETRY then return end
        retry = 0
        return start()
    end
    whole = whole + TICK
    checkZone(me)
    -- Con un hechizo por lanzar no hay camino que seguir: basta con mirar de vez en cuando si sigue conviniendo.
    if casting() and not path.stale and whole < WHOLE and tracedAt and length(me.x, me.y, tracedAt.x, tracedAt.y) < CASTAWAY then return end
    if inside or lift(me) then return end
    local off = path and advance(me) or huge
    if path and not path.direct and Guide:Get("snags") and NS.Snags:Watch(me, Guide:Aim(), TICK) then
        whole, tracedAt = WHOLE, nil
        path.stale = true
    end
    -- Volando no hay camino que seguir: se recalcula al aterrizar.
    if job or retry < RETRY or UnitOnTaxi and UnitOnTaxi("player") then return end
    if not path then return start() end
    local moved = length(me.x, me.y, tracedAt and tracedAt.x or huge, tracedAt and tracedAt.y or huge)
    if path.direct then
        if not goal.straight and Guide:Has(me.map) and moved > 60 then tracedAt = me start() end
    elseif moved > STEP then
        path.lost = path.stale or off > LOST
        tracedAt = me
        start(not path.lost and whole < WHOLE)
    end
end

driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", update)

-- opts: title, detail (qué hay que hacer allí), owner (quién guía), straight (sin camino, en línea recta), known (el juego ya marca el sitio en el minimapa) y fn, que se llama cada vez que cambia
-- el camino o el siguiente giro.
function Guide:Follow(map, x, y, opts)
    if self.owner == "corpse" and opts.owner ~= "corpse" then
        held = { map, x, y, opts }
        return
    elseif opts.owner == "corpse" and self.owner ~= "corpse" then
        held = goal and { goal.map, goal.x, goal.y,
            { fn = listener, title = self.title, detail = self.detail, owner = self.owner, known = self.known, straight = goal.straight } }
    end
    listener, self.title, self.detail, self.owner, self.known = opts.fn, opts.title, opts.detail, opts.owner, opts.known
    local direct = opts.straight and true or false
    if goal and goal.map == map and goal.x == x and goal.y == y and goal.straight == direct then return end
    zone = nil
    goal, path, self.problem = { map = map, x = x, y = y, straight = direct }, nil, nil
    stage, ride = nil, nil
    tracedAt = player()
    job, self.job = nil, nil
    driver:Show()
    start()
end

function Guide:Stop(owner)
    if owner and self.owner ~= owner then
        if held and held[4].owner == owner then held = nil end
        return
    end
    local after = held
    held = nil
    stage, floor, ride, zone, inside = nil, nil, nil, nil, nil
    goal, path, job, self.job, listener, self.owner, self.title, self.detail, self.known = nil, nil, nil, nil, nil, nil, nil, nil, nil
    if after then return self:Follow(after[1], after[2], after[3], after[4]) end
    if NS.Arrow then NS.Arrow:Update(0) end
    if NS.Mini then NS.Mini:Update(1) end
    if not queue[1] and not (NS.Arrow and NS.Arrow:Leaving()) then driver:Hide() end
    if owner ~= "points" and NS.Points then NS.Points:Resume() end
end

function Guide:Here() return here end

-- Camino entre dos puntos fijos: { points, yards } si ya está calculado; si no, lo encarga (sube Version al acabar).
-- urgent: se calcula antes que los demás encargos.
function Guide:Between(map, ax, ay, bx, by, urgent)
    if not self:Has(map) then return end
    local key = string.format("%d:%.0f:%.0f:%.0f:%.0f", map, ax, ay, bx, by)
    local leg = legs[key]
    if leg then
        if leg.points then return leg end
        local first = legJob and 2 or 1
        if urgent and queue[first] ~= leg and queue[1] ~= leg then
            for index = first, #queue do
                if queue[index] == leg then table.insert(queue, first, table.remove(queue, index)) break end
            end
        end
        return
    end
    if legCount > 400 then legs, queue, legJob, legCount = {}, {}, nil, 0 end
    leg = { ax, ay, bx, by, map = map }
    legs[key], legCount = leg, legCount + 1
    queue[#queue + 1] = leg
    driver:Show()
end

-- Siguiente giro { x, y } y si es ya el destino.
function Guide:Next()
    if not path then return end
    return path.points[at], at == #path.points
end

-- Hacia dónde apunta la flecha: el siguiente giro o, si está cerca, un punto más allá siguiendo el camino.
function Guide:Aim()
    if not path or not here or casting() or UnitOnTaxi and UnitOnTaxi("player") then return end
    local points = path.points
    local x, y, left = here.x, here.y, LOOK
    for i = at, last() do
        local p = points[i]
        local d = length(x, y, p[1], p[2])
        if d >= left then
            if i == at then return p end
            return { x + (p[1] - x) * left / d, y + (p[2] - y) * left / d }
        end
        x, y, left = p[1], p[2], left - d
    end
    return points[last()]
end

-- Bajada próxima: yardas hasta el borde y de desnivel. En el camino figura en el punto donde se cae.
local WARN = 40
function Guide:Drop()
    if not path or not here then return end
    local points = path.points
    local run = length(here.x, here.y, points[at][1], points[at][2])
    if points[at].drop then return 0, points[at].drop end
    for i = at + 1, last() do
        if points[i].drop then return run, points[i].drop end
        run = run + length(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2])
        if run > WARN then return end
    end
end

-- Qué decir bajo la flecha: el destino, qué se hace allí (o a dónde volar primero) y si toca volar.
function Guide:Label()
    if ride then return self.title, NS.Links.Text(ride.id), true end
    if casting() then return self.title, NS.Taxi.Name(casting()), true end
    if path and path.deadly then
        return self.title, NS.T("Peligro: hay que cruzar una zona de nivel %d", "Danger: the way crosses a level %d area"):format(path.deadly), true
    end
    if path and path.board then
        local name = NS.Taxi.Name(path.landing) or "?"
        return self.title, path.landing < 0 and name or NS.T("Vuelo a %s", "Fly to %s"):format(name), true
    end
    if stage and stage.via then return self.title, NS.Links.Text(stage.via), true end
    return self.title, self.detail, false
end

-- El avance de la misión cambia sin que cambie el destino.
function Guide:SetText(title, detail)
    local to = held and held[4] or self
    to.title, to.detail = title, detail
end

function Guide:Casting() return goal ~= nil and casting() ~= nil end

-- Maestro de vuelo de llegada, si lo siguiente es volar.
function Guide:Landing()
    if path and path.board and path.landing > 0 and not casting() then return path.landing end
end

-- Camino pendiente: lista de puntos y desde cuál seguir.
function Guide:Path()
    if not path or self:Inside() then return end
    return self:Cut(path.points, nil, self:Zone()), at
end

function Guide:Remaining()
    if not path or not here then return end
    local points = path.points
    local sum = points[at].fly and 0 or length(here.x, here.y, points[at][1], points[at][2])
    for i = at, #points - 1 do
        if not points[i + 1].fly then sum = sum + length(points[i][1], points[i][2], points[i + 1][1], points[i + 1][2]) end
    end
    return sum
end

-- Lo que se anda hasta el destino o hasta el maestro de vuelo.
function Guide:Walk()
    if not path or not here or casting() then return end
    local points, stop = path.points, last()
    local sum = length(here.x, here.y, points[at][1], points[at][2])
    for i = at, stop - 1 do sum = sum + length(points[i][1], points[i][2], points[i + 1][1], points[i + 1][2]) end
    return sum
end

-- Paradas que siguen a la actual, { { x, y } … } en el mismo mapa: el minimapa continúa el camino hacia ellas.
local tail = {}
function Guide:SetTail(list) tail = list or {} end
function Guide:Tail()
    if goal and path and not path.board and stage == goal and self.owner ~= "corpse" and not inside then return tail, goal end
    return {}, goal
end

-- Cierto si el camino que se dibuja acaba donde el juego ya pone su propia marca.
function Guide:Known() return self.known and stage == goal end

function Guide:Flights() return NS.Taxi and NS.Taxi:Count() or 0 end

function Guide:Version() return version end

-- Un vuelo recién aprendido puede cambiarlo todo.
function Guide:Wake() driver:Show() end

function Guide:Forget()
    if NS.Survey then NS.Survey:Forget() end
    legs, queue, legJob, legCount = {}, {}, nil, 0
    whole = WHOLE
    if path then path.stale, tracedAt = true, nil end
end
