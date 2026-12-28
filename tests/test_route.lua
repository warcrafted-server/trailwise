-- Pruebas de la ruta de misiones. FILES y READ los da tests/test_route.py: los archivos en el orden del TOC.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1 print("FALLA " .. name .. ": " .. tostring(err)) end
end

local function assertTrue(value, msg)
    if not value then error((msg or "se esperaba un valor verdadero") .. " (recibido: " .. tostring(value) .. ")", 2) end
end

local function assertFalse(value, msg)
    if value then error((msg or "se esperaba un valor falso") .. " (recibido: " .. tostring(value) .. ")", 2) end
end

local function assertEqual(actual, expected, msg)
    if actual ~= expected then
        error((msg or "valores distintos") .. ": esperado " .. tostring(expected) .. ", recibido " .. tostring(actual), 2)
    end
end

local function assertContains(text, needle, msg)
    if type(text) ~= "string" or not text:find(needle, 1, true) then
        error((msg or "texto no encontrado") .. ": se buscaba «" .. tostring(needle) .. "» en «" .. tostring(text) .. "»", 2)
    end
end

local function assertNear(actual, expected, msg)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-6 then
        error((msg or "valores distintos") .. ": esperado " .. tostring(expected) .. ", recibido " .. tostring(actual), 2)
    end
end

-- Marco de mentira: guarda lo que las pruebas miran y admite cualquier otra función del juego sin hacer nada.
local function widget(state, name, parent)
    local w = { name = name, parent = parent, shown = true, scripts = {}, level = 1 }
    function w:SetScript(event, fn) self.scripts[event] = fn end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(value) self.shown = value and true or false end
    function w:IsShown() return self.shown end
    function w:IsVisible() return self.shown end
    function w:SetText(value) self.text = value end
    function w:SetEnabled(value) self.enabled = value end
    function w:SetFrameLevel(value) self.level = value end
    function w:GetFrameLevel() return self.level end
    function w:SetThickness(value) self.wide = value end
    function w:GetSize() return 1000, 600 end
    function w:GetWidth() return 140 end
    function w:GetEffectiveScale() return 1 end
    function w:GetPoint() return "CENTER", nil, "CENTER", 12, 34 end
    function w:IsMouseOver() return false end
    local function child() return widget(state, nil, w) end
    w.CreateTexture, w.CreateFontString = child, child
    function w:CreateLine()
        local line = child()
        state.strokes[#state.strokes + 1] = line
        return line
    end
    return setmetatable(w, { __index = function(_, key)
        if type(key) == "string" and key:match("^[SGIECUR]%l+%u?%l*") and key ~= "Inset" and key ~= "CloseButton" then return function() end end
    end })
end

-- El juego justo después de cargar el addon, sin otros addons salvo que before los ponga.
local function boot(before)
    local state = { frames = {}, strokes = {}, later = {}, errors = {} }
    local env = {}
    env._G = env
    setmetatable(env, { __index = function(_, key) if key ~= "TomTom" and key ~= "Trailwise" then return _G[key] end end })
    env.CreateFrame = function(_, name, parent)
        local frame = widget(state, name, parent)
        if name then env[name] = frame end
        state.frames[#state.frames + 1] = frame
        return frame
    end
    env.UIParent, env.Minimap, env.GameTooltip = widget(state), widget(state), widget(state)
    env.SlashCmdList, env.UISpecialFrames, env.StaticPopupDialogs = {}, {}, {}
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.C_Timer = { After = function(_, fn) state.later[#state.later + 1] = fn end }
    env.C_AddOns = { LoadAddOn = function() end, GetAddOnMetadata = function() return "0" end }
    env.C_Minimap = { GetViewRadius = function() return 100 end }
    env.CreateVector2D = function(x, y) return { x = x, y = y } end
    env.C_Map = { GetWorldPosFromMapPos = function(_, at) return 1, { GetXY = function() return at.y * 1000, at.x * 1000 end } end }
    env.C_QuestLog = {}
    env.GetLocale = function() return "esES" end
    env.GetTime = function() return 100 end
    env.UnitLevel = function() return 38 end
    env.UnitPosition = function() return 0, 0, 0, 1 end
    env.UnitClass = function() return "x", "WARRIOR" end
    env.UnitFactionGroup = function() return "Alliance" end
    env.UnitOnTaxi, env.IsPlayerSpell, env.IsControlKeyDown, env.IsMouseButtonDown = function() end, function() end, function() end, function() end
    env.GetUnitSpeed = function() return 7, 7 end
    env.GetPlayerFacing = function() return 0 end
    env.GetCVar = function() return "0" end
    env.GetCursorPosition = function() return 0, 0 end
    env.InCombatLockdown = function() return false end
    env.hooksecurefunc = function(target, method, hook)
        local plain = target[method]
        target[method] = function(...) plain(...) hook(...) end
    end
    env.geterrorhandler = function() return function(err) state.errors[#state.errors + 1] = err end end
    if before then before(env, state) end
    local ns = {}
    for _, file in ipairs(FILES) do
        local chunk = assert(loadstring(READ(file), "@" .. file))
        setfenv(chunk, env)
        chunk("Trailwise", ns)
    end
    return env, ns, state
end

test("Plan.Accept respeta margen, completas, grupo e ignoradas", function()
    local _, ns = boot()
    local route = ns.Plan
    assertTrue(route.Accept({ id = 1, level = 40 }, 38))
    assertFalse(route.Accept({ id = 2, level = 43 }, 38))
    assertTrue(route.Accept({ id = 2, level = 43, complete = true }, 38))
    assertFalse(route.Accept({ id = 3, level = 38, elite = true }, 38, { allowElite = false }))
    assertTrue(route.Accept({ id = 3, level = 38, elite = true }, 38))
    assertFalse(route.Accept({ id = 4, level = 20 }, 38, { ignored = { [4] = true } }))
end)

test("Plan.Reduce conserva puntos originales y limita a doce", function()
    local _, ns = boot()
    local points = {}
    for i = 1, 60 do points[i] = { wx = i * 120, wy = 0, instance = 1 } end
    local reduced = ns.Plan.Reduce(points)
    assertTrue(#reduced <= 12)
    local originals = {}
    for i = 1, #points do originals[points[i]] = true end
    for i = 1, #reduced do assertTrue(originals[reduced[i]], "cada salida es un punto original") end
end)

test("Plan.Short ordena por lo que cuesta llegar cuando el navegador lo sabe", function()
    local _, ns = boot()
    local behind = { wx = 0, wy = 100, instance = 1, map = 1 }
    local beside = { wx = 0, wy = -200, instance = 1, map = 1 }
    local stops = { { id = "a", points = { behind } }, { id = "b", points = { beside } } }
    local player = { wx = 0, wy = 0, instance = 1 }
    assertEqual(ns.Plan.Short(stops, player).route[1].id, "a", "en línea recta, lo más cercano")
    -- «a» está al otro lado de una montaña; de «b» a «a» no se sabe y vale la recta.
    ns.Plan.cost = function(from, to) if from == player then return to == behind and 1500 or 210 end end
    assertEqual(ns.Plan.Short(stops, player).route[1].id, "b")
    assertEqual(ns.Plan.Distance(player, behind), 100, "la distancia que se enseña sigue siendo la recta")
end)

test("Plan.Short optimiza cruces, respeta skipped y es puro y determinista", function()
    local _, ns = boot()
    local points = {
        { wx = 0, wy = 10, instance = 1 }, { wx = 10, wy = 0, instance = 1 },
        { wx = 10, wy = 10, instance = 1 }, { wx = 0, wy = 0, instance = 1 },
    }
    local stops = {
        { id = "a", points = { points[1] } }, { id = "b", points = { points[2] } },
        { id = "c", points = { points[3] } }, { id = "d", points = { points[4] } },
        { id = "away", points = { { wx = 1, wy = 1, instance = 2 } } }, { id = "skip", points = { points[1] } },
    }
    local originalPoint = stops[1].point
    local result = ns.Plan.Short(stops, { wx = 0, wy = 0, instance = 1 }, { skipped = { skip = true } })
    assertEqual(#result.away, 1)
    assertEqual(result.away[1].id, "away")
    assertEqual(#result.route, 4)
    assertEqual(stops[1].point, originalPoint, "no modifica la entrada")
    local nearestLength, prev = 0, { wx = 0, wy = 0 }
    for i = 1, #result.route do nearestLength = nearestLength + math.sqrt((result.route[i].point.wx - prev.wx)^2 + (result.route[i].point.wy - prev.wy)^2); prev = result.route[i].point end
    assertTrue(result.length <= nearestLength)
    local again = ns.Plan.Short(stops, { wx = 0, wy = 0, instance = 1 }, { skipped = { skip = true } })
    assertNear(result.length, again.length)
    for i = 1, #result.route do assertEqual(result.route[i].id, again.route[i].id) end
end)

test("Plan.Collect obtiene objetivos y entregas, sin lo de dentro de mazmorra", function()
    local env, ns = boot()
    local api = {}
    env.Questie = { API = { isReady = true } }
    env.QuestieLoader = { ImportModule = function(_, name) return api[name] end }
    env.UnitLevel = function() return 38 end
    env.C_QuestLog = {
        -- Con una zona plegada el recuento se queda corto: no hay que fiarse de él.
        GetNumQuestLogEntries = function() return 2 end,
        GetInfo = function(i)
            if i > 4 then return end
            return { questID = i, title = "Q" .. i, level = i == 4 and 44 or 38 }
        end,
    }
    api.TrackerMapEligibility = { RefreshAndGetCapabilities = function(id)
        if id == 2 then return { Finisher = { NPC = { 7 } } }, { canShowFinisher = true } end
        local spawns = id == 3 and { [10] = { { -1, -1 } } } or { [10] = { { 1, 1 }, { 30, 1 }, { 60, 1 } } }
        return {}, { objectives = {
            [{ Index = 1, Description = "Lobo: 1/2", Needed = 2, Collected = 1, spawnList = { { Spawns = spawns } } }] = true,
            [{ Index = 2, Needed = 2, Collected = 2, spawnList = { { Spawns = spawns } } }] = true,
        } }
    end }
    api.QuestieDB = { GetNPC = function() return { name = "Robbie", friendly = true, spawns = { [10] = { { 40, 50 } } } } end,
        GetObject = function() end, questTagIds = {} }
    api.ZoneDB = { GetUiMapIdByAreaId = function(_, id) return id + 100 end,
        GetDungeonLocation = function() return { { 11, 25, 35 } } end }
    api.HBD = { GetPlayerWorldPosition = function() return 0, 0, 1 end,
        GetWorldCoordinatesFromZone = function(_, x, y, map) return x * 1000, y * 1000, map == 111 and 2 or 1 end }
    local stops, out = ns.Plan.Collect()
    assertEqual(out[1].reason .. " " .. out[2].reason, "inside level", "lo que queda fuera dice por qué")
    assertEqual(#stops, 2, "una parada por objetivo pendiente o entrega; ni la de nivel 44 ni la de dentro de una mazmorra")
    assertEqual(#stops[1].points, 3, "todos los sitios del objetivo en la misma parada")
    assertEqual(stops[1].kind, "objective")
    assertEqual(stops[2].name, "Robbie")
    assertEqual(stops[2].kind, "turnin")
end)

-- Registro del juego sin Questie: un mapa de 1000 x 1000 yardas con su norte y su oeste arriba a la izquierda.
local function gameLog(env, quests)
    env.UnitLevel = function() return 20 end
    env.CreateVector2D = function(x, y) return { x = x, y = y } end
    env.UnitPosition = function() return 900, 400, 0, 1 end
    env.C_Map = { GetMapChildrenInfo = function() return { { mapID = 5 } } end,
        GetWorldPosFromMapPos = function(_, at) return 1, { GetXY = function() return 1000 - at.y * 1000, 500 - at.x * 1000 end } end }
    env.GetQuestLogCompletionText = function(index) return "Vuelve con Verner." end
    env.GetQuestLogQuestText = function() return "Historia", "Lleva la carta a Hilary." end
    env.C_QuestLog = {
        GetInfo = function(i) return quests[i] end,
        GetLogIndexForQuestID = function(id) for i, quest in ipairs(quests) do if quest.questID == id then return i end end end,
        GetQuestObjectives = function(id) for _, quest in ipairs(quests) do if quest.questID == id then return quest.steps end end end,
        ReadyForTurnIn = function(id) for _, quest in ipairs(quests) do if quest.questID == id then return quest.ready end end end,
        GetQuestTagInfo = function(id) for _, quest in ipairs(quests) do if quest.questID == id then return quest.tag end end end,
        GetNextWaypoint = function(id) if id == 7 then return 5, 0.9, 0.9 end end,
        GetQuestsOnMap = function()
            env.asked = (env.asked or 0) + 1
            local list = {}
            for _, quest in ipairs(quests) do
                if quest.x then list[#list + 1] = { questID = quest.questID, mapID = 5, x = quest.x, y = quest.y } end
            end
            return list
        end,
    }
end

test("Plan.Collect sin Questie usa los puntos del juego", function()
    local env, ns = boot()
    env.Questie, env.QuestieLoader, env.LibStub = nil, nil, nil
    local left = { text = "Escama: 2/8", numFulfilled = 2, numRequired = 8, finished = false }
    local done = { text = "8/8 Lobos", numFulfilled = 8, numRequired = 8, finished = true }
    local quests = {
        { questID = 1, title = "Escamas", level = 20, x = 0.1, y = 0.2, steps = { done, left } },
        { questID = 2, title = "Verner", level = 30, x = 0.5, y = 0.5, steps = { done }, ready = true },
        { questID = 3, title = "Carta", level = 20, x = 0.3, y = 0.3, steps = {} },
        { questID = 4, title = "Mina", level = 20, x = 0.3, y = 0.3, steps = { left }, tag = { tagID = 81 } },
        { questID = 5, title = "Dragón", level = 40, x = 0.3, y = 0.3, steps = { left } },
        { questID = 6, title = "Perdida", level = 20, steps = { left } },
        { questID = 7, title = "Lejos", level = 20, steps = { left, left } },
    }
    gameLog(env, quests)
    local stops, out = ns.Plan.Collect({})
    assertTrue(stops.game)
    assertEqual(#stops, 4)
    assertEqual(stops[1].id .. " " .. stops[1].kind .. " " .. stops[1].name, "1:juego objective Escama", "el recuento va aparte")
    assertEqual(stops[1].have .. "/" .. stops[1].need, "2/8")
    assertNear(stops[1].points[1].wx, 400)
    assertNear(stops[1].points[1].wy, 800)
    assertEqual(stops[2].kind .. " " .. ns.Route.Name(stops[2]), "turnin Vuelve con Verner.", "completa: entra aunque sea de más nivel")
    assertEqual(ns.Route.Name(stops[3]), "Lleva la carta a Hilary.")
    assertEqual(stops[4].id .. " " .. stops[4].name, "7:juego Escama (y 1 más)", "sin punto en el mapa vale la indicación del juego")
    local reasons = {}
    for _, stop in ipairs(out) do reasons[#reasons + 1] = stop.questId .. stop.reason end
    assertEqual(table.concat(reasons, " "), "4inside 5level 6nowhere")
    local player = ns.Plan.Player()
    assertEqual(player.wx .. " " .. player.wy .. " " .. player.instance, "400 900 1")
    local x, y = ns.Plan.OnMap(stops[1].points[1], 5)
    assertNear(x, 0.1)
    assertNear(y, 0.2)
    ns.Plan.Collect({})
    assertEqual(env.asked, 1, "al moverse no se vuelve a preguntar al juego")
    ns.Plan.Forget()
    ns.Plan.Collect({})
    assertEqual(env.asked, 2)
end)

test("Plan.Collect puede usar los puntos del juego aunque esté Questie", function()
    local env, ns = boot()
    env.Questie, env.QuestieLoader = { API = {} }, { ImportModule = function() return {} end }
    gameLog(env, { { questID = 3, title = "Carta", level = 20, x = 0.3, y = 0.3, steps = {} } })
    local _, reason = ns.Plan.Collect({})
    assertEqual(reason, "notready")
    assertEqual(#ns.Plan.Collect({ source = "game" }), 1)
end)

test("Plan.Collect sigue los pasos con objetos previos y no repite los conseguidos", function()
    local env, ns = boot()
    local bags, api, log = {}, {}, { { questID = 4763, title = "Bosque Negro", level = 18 } }
    env.Questie = { API = { isReady = true } }
    env.QuestieLoader = { ImportModule = function(_, name) return api[name] end }
    env.UnitLevel = function() return 18 end
    env.C_Item = { GetItemCount = function(id) return bags[id] or 0 end }
    env.C_QuestLog = { GetInfo = function(i) return log[i] end }
    local function step(index, name, x, extra)
        local objective = { Index = index, Description = name, spawnList = { { Spawns = { [10] = { { x, 1 } } } } } }
        for key, value in pairs(extra or {}) do objective[key] = value end
        return objective
    end
    local objectives = {
        [step(64 + 12347, "Cuenco", 1, { isSpecial = true, Type = "item", Id = 12347 })] = true,
        [step(64 + 12341, "Fruta", 2, { isSpecial = true, Type = "item", Id = 12341 })] = true,
        [step(65, "Invoca", 3, { isSpecial = true, Type = "object", Id = 176705 })] = true,
        [step(1, "Talismán", 4, { Type = "item", Id = 12355, Needed = 1, Collected = 0 })] = true,
    }
    api.TrackerMapEligibility = { RefreshAndGetCapabilities = function() return {}, { objectives = objectives } end }
    api.QuestieDB = { questTagIds = {} }
    api.ZoneDB = { GetUiMapIdByAreaId = function(_, id) return id end }
    api.HBD = { GetWorldCoordinatesFromZone = function(_, x, y) return x * 1000, y * 1000, 1 end }
    local got = {}
    local function names()
        local list = {}
        for _, stop in ipairs(ns.Plan.Collect({ got = got })) do list[#list + 1] = stop.name end
        table.sort(list)
        return table.concat(list, " ")
    end
    assertEqual(names(), "Cuenco Fruta", "primero se reúnen los objetos")
    bags[12347] = 1
    assertEqual(names(), "Fruta", "con el cuenco lleno no se vuelve a la poza")
    assertTrue(ns.Plan.needs[12341])
    assertEqual(ns.Plan.needs[12347], nil)
    bags[12341] = 1
    assertEqual(names(), "Invoca Talismán")
    bags = {}
    assertEqual(names(), "Invoca Talismán", "al gastarlos tampoco se vuelve atrás")
    log = {}
    names()
    assertTrue(got["4763:12347"], "un registro vacío no borra nada")
    log = { { questID = 1, title = "Otra", level = 18 } }
    names()
    assertEqual(got["4763:12347"], nil, "sin la misión, se olvida")
end)

test("Plan.Keeping conserva la parada actual salvo ahorro grande", function()
    local _, ns = boot()
    local function stop(id, x)
        return { id = id, points = { { wx = x, wy = 0, instance = 1, map = 1, x = x, y = 0 } } }
    end
    local stops = { stop("a", 100), stop("b", 110) }
    local start = { wx = 0, wy = 0, instance = 1 }
    local current = { id = "b", point = stops[2].points[1] }
    assertEqual(ns.Plan.Keeping(stops, start, {}, current).route[1].id, "b", "rodeo pequeño: no cambia")
    local far = { stop("a", 10), stop("b", 300), stop("c", -20) }
    current = { id = "b", point = far[2].points[1] }
    assertTrue(ns.Plan.Keeping(far, start, {}, current).route[1].id ~= "b", "rodeo grande: cambia")
    assertEqual(ns.Plan.Keeping(far, start, {}, current, true).route[1].id, "b", "fijada: se respeta")
    local mixed = { id = "m", points = { { wx = 1, wy = 0, instance = 2 }, { wx = 50, wy = 0, instance = 1 } } }
    assertEqual(ns.Plan.Short({ mixed }, start).route[1].point.wx, 50, "solo puntos de su continente")
end)

local function routeStop(id, x, kind, rank)
    return { id = id, kind = kind or "objective", rank = rank, points = { { wx = x, wy = 0, instance = 1, map = 5, x = x / 1000, y = 0 } } }
end

local function routeIds(plan)
    local ids = {}
    for _, stop in ipairs(plan.route) do ids[#ids + 1] = stop.id end
    return table.concat(ids, " ")
end

-- Playa de los piratas de Tuercespina, en yardas: dos objetivos que se hacen con los mismos enemigos.
local function pirates(list)
    local points = {}
    for _, p in ipairs(list) do points[#points + 1] = { wx = -p[1] * 63.8, wy = -p[2] * 42.5, instance = 0, map = 1434, x = p[1] / 100, y = p[2] / 100 } end
    return points
end

test("Plan.Zones junta lo que se hace en el mismo sitio y deja lo demás", function()
    local _, ns = boot()
    local route = ns.Plan
    local raiders = pirates({ { 26.53, 83.51 }, { 26.67, 82.84 }, { 26.86, 83.85 }, { 26.91, 82.98 }, { 27.2, 83.37 }, { 28.23, 82.4 }, { 24.08, 55.96 } })
    local barrels = pirates({ { 26.84, 82.6 }, { 27.18, 82.74 }, { 27.32, 82.48 }, { 27.65, 82.52 }, { 29.39, 81.33 }, { 29.62, 80.93 }, { 29.88, 81.21 }, { 22.77, 53.91 } })
    local function objective(id, points, at) return { id = id, kind = "objective", points = points, spawns = points, point = at or points[1] } end
    local function build()
        local far = objective("lejos", pirates({ { 40, 40 }, { 40.3, 40 }, { 40, 40.4 } }))
        local boss = objective("jefe", pirates({ { 27, 83 } }))
        return { objective("bucaneros", raiders, raiders[2]), far, boss, { id = "fin", kind = "turnin", points = barrels, point = barrels[1] },
            objective("tabaco", barrels, barrels[6]) }
    end
    local got = route.Zones(build())
    assertEqual(routeIds({ route = got }), "bucaneros tabaco lejos jefe fin", "lo de la misma zona, seguido")
    assertEqual(got[2].point, got[1].point, "sin tramo entre las dos")
    assertTrue(got[2].lead == got[1] and #got[1].group == 2 and got[1].zone == got[2].zone)
    assertTrue(got[3].zone ~= nil and got[3].group == nil, "zona propia, sin nadie más")
    assertTrue(got[4].zone == nil and got[5].zone == nil, "un solo sitio o una entrega no son zona")
    local zone = got[1].zone
    for _, point in ipairs({ raiders[1], raiders[6], barrels[4], barrels[7] }) do
        assertTrue(route.Depth(zone, point.wy, point.wx) > 20, "los sitios de los dos quedan dentro, con margen")
    end
    assertTrue(route.Depth(zone, raiders[7].wy, raiders[7].wx) < -500, "el campamento del norte no entra")
    assertEqual(routeIds({ route = route.Zones(build(), true) }), "bucaneros lejos jefe fin tabaco", "el orden a mano se respeta")
end)

test("Plan.Keeping suelta la parada lejana cuando hay otras al lado", function()
    local _, ns = boot()
    local stops = {}
    for i = 1, 12 do stops[i] = routeStop("l" .. i, i * 1000) end
    local current = { id = "l1", point = stops[1].points[1] }
    local player = { wx = 5100, wy = 0, instance = 1 }
    assertEqual(ns.Plan.Keeping(stops, player, {}, current).route[1].id, "l5", "manda la de al lado, no la de 4 km")
    player.wx = 1450
    assertEqual(ns.Plan.Keeping(stops, player, {}, current).route[1].id, "l1", "por poca diferencia no cambia")
end)

test("en combate no toca valores ocultos", function()
    local env, ns = boot()
    local hidden = {}
    env.issecretvalue = function(value) return value == hidden end
    env.QuestieLoader = { ImportModule = function()
        return { GetPlayerWorldPosition = function() return hidden, hidden, 1 end }
    end }
    assertEqual(ns.Plan.Player(), nil, "sin posición legible no hay jugador")
end)

test("Plan.Accept separa el margen de élite del normal", function()
    local _, ns = boot()
    local accept = ns.Plan.Accept
    local opts = { levelMargin = 3, eliteMargin = 2, allowElite = true }
    assertTrue(accept({ id = 1, level = 41 }, 38, opts))
    assertFalse(accept({ id = 1, level = 42 }, 38, opts))
    assertTrue(accept({ id = 1, level = 40, elite = true }, 38, opts))
    assertFalse(accept({ id = 1, level = 41, elite = true }, 38, opts))
end)

test("Plan.Build pone primero los puntos propios y ordena el resto desde el último", function()
    local _, ns = boot()
    local start = { wx = 0, wy = 0, instance = 1 }
    local stops = { routeStop("a", 10), routeStop("b", 90), routeStop("viejo", 50, "point", 0), routeStop("nuevo", 100, "point", -1) }
    assertEqual(routeIds(ns.Plan.Build(stops, start, {}, {})), "nuevo viejo a b")
    assertEqual(routeIds(ns.Plan.Build(stops, start, {}, { pinned = "b" })), "b nuevo viejo a", "volver a una parada la fija delante")
    assertEqual(routeIds(ns.Plan.Build(stops, start, { skipped = { nuevo = true } }, {})), "viejo a b")
end)

test("Plan.Build respeta el orden a mano e intercala lo nuevo por cercanía", function()
    local _, ns = boot()
    local start = { wx = 0, wy = 0, instance = 1 }
    local stops = { routeStop("a", 10), routeStop("b", 100), routeStop("c", 200), routeStop("n", 150) }
    local plan = ns.Plan.Build(stops, start, {}, { order = { "a", "c", "b", "terminada" } })
    assertEqual(table.concat(plan.order, " "), routeIds(plan), "la terminada sale del orden")
    assertEqual(plan.route[1].id, "a")
    local at = {}
    for index, stop in ipairs(plan.route) do at[stop.id] = index end
    assertTrue(at.c < at.b, "no se toca lo que puso el jugador")
    assertTrue(at.n < 4, "la nueva no va al final: " .. routeIds(plan))
    stops[#stops + 1] = routeStop("p", 500, "point", -1)
    assertEqual(ns.Plan.Build(stops, start, {}, { order = plan.order }).route[1].id, "p", "un punto nuevo va delante")
    local kept = ns.Plan.Build(stops, start, { skipped = { a = true } }, { order = { "a", "c", "b" } })
    assertEqual(kept.order[1], "p")
    assertContains(table.concat(kept.order, " "), "a", "lo saltado no pierde su sitio")
end)

test("separa la zona en la que estás", function()
    local _, ns = boot()
    local inside = { id = "a", points = { { map = 1 }, { map = 2 } } }
    local here, rest = ns.Route.SplitByZone({ inside, { id = "b", points = { { map = 2 } } }, { id = "p", kind = "point", points = { { map = 3 } } } }, 1)
    assertEqual(#here, 2, "la de la zona y el punto propio")
    assertEqual(#here[1].points, 1, "solo con sus puntos de aquí")
    assertEqual(#inside.points, 2, "sin tocar el original")
    assertEqual(rest[1].id, "b")
end)

test("sin nada aquí, sigue en el continente con más paradas", function()
    local _, ns = boot()
    local function at(id, instance, x) return { id = id, points = { { map = 1, instance = instance, wx = x, wy = 0, x = 0, y = 0 } } } end
    local away = { at("a", 1, 500), at("b", 1, 100), at("c", 2991, 0) }
    local there = ns.Route.Abroad({ route = {}, away = away }, {}, {})
    assertEqual(#there.route, 2)
    assertEqual(there.route[1].point.instance, 1)
    assertEqual(#there.away, 1, "lo del tercero sigue fuera")
    local second = there.route[2]
    assertEqual(ns.Route.Abroad({ route = {}, away = away }, {}, { current = second }).route[1].id, second.id, "no cambia de parada en cada cálculo")
    local here = { route = { at("d", 0, 0) }, away = away }
    assertEqual(ns.Route.Abroad(here, {}, {}), here, "con algo pendiente aquí no se toca")
end)

-- La ruta encendida con unas paradas dadas; el jugador está donde diga me.
local function running(stops, before)
    local env, ns, state = boot(before)
    for index, stop in ipairs(stops) do
        stop.questId, stop.name, stop.title, stop.level = index, stop.id, "Q" .. index, 30
    end
    ns.Plan.Collect = function(opts)
        local list = {}
        for _, stop in ipairs(stops) do if not opts.ignored[stop.questId] then list[#list + 1] = stop end end
        return list
    end
    local me = { wx = 0, wy = 0, instance = 1 }
    ns.Plan.Player = function() return me end
    ns.Plan.World = function(map, x, y) return { wx = x * 1000, wy = y * 1000, instance = 1, map = map, x = x, y = y } end
    ns.Plan.OnMap = function(point) return point.wx / 1000, 0.5 end
    ns.Route:Apply()
    ns.Route:Refresh()
    return env, ns, state, me
end

test("Puntos marcados, llegada y orden a mano", function()
    local env, ns, state, me = running({ routeStop("a", 100), routeStop("b", 200) })
    local route, nav, tomtom = ns.Route, env.Trailwise, env.TomTom
    assertEqual(route:GetCurrent().id, "a")
    assertEqual(nav.owner .. " " .. nav.title, "route Q1", "la guía lleva a la primera parada")
    local mark = tomtom:AddWaypoint(5, 0.5, 0, { from = "Nav/map", title = "Punto" })
    assertEqual(route:GetCurrent().kind, "point", "el punto marcado pasa a ser la primera parada")
    assertTrue(route:Owns(mark), "lo pinta la ruta con su número")
    tomtom:AddWaypoint(5, 0.9, 0, { from = "Otro" })
    local _, plan = route:GetCurrent()
    assertEqual(#plan.route, 3, "los automáticos no se suman")
    me.wx = 499
    route:CheckArrival()
    assertEqual(#env.TrailwiseCharDB.route.points, 0, "al llegar se quita")
    assertFalse(tomtom:IsValidWaypoint(mark), "también de la lista de puntos")
    assertEqual(route:GetCurrent().id, "b", "y sigue desde allí")
    local other = tomtom:AddWaypoint(5, 0.3, 0, { from = "OpenMap" })
    tomtom:RemoveWaypoint(other)
    for _, fn in ipairs(state.later) do fn() end
    assertEqual(#env.TrailwiseCharDB.route.points, 0, "si el jugador lo quita, sale de la ruta")
    me.wx = 0
    route:Reorder()
    route:Move(2, 1)
    assertTrue(route:IsManual())
    _, plan = route:GetCurrent()
    local first = plan.route[1].id
    route:Refresh()
    _, plan = route:GetCurrent()
    assertEqual(plan.route[1].id, first, "el orden a mano se mantiene")
    route:Reorder()
    assertFalse(route:IsManual())
    tomtom:AddWaypoint(5, 0.95, 0, { from = "Nav/map" })
    assertEqual(route:GetCurrent().kind, "point")
    route:Reorder()
    _, plan = route:GetCurrent()
    assertEqual(plan.route[3].kind, "point", "reordenar mete el punto donde menos rodeo supone")
    tomtom:AddWaypoint(5, 0.95, 0, { from = "Nav/map", title = "otra vez" })
    assertEqual(route:GetCurrent().kind, "point", "marcado otra vez, vuelve a ir el primero")
    route:RemovePoint(route:GetCurrent().id)
    route:Skip()
    route:Skip()
    _, plan = route:GetCurrent()
    assertEqual(#plan.route, 0)
    assertEqual(plan.out[1].reason, "skipped")
    tomtom:AddWaypoint(5, 0.7, 0, { from = "Nav/map" })
    route:Reset()
    _, plan = route:GetCurrent()
    assertEqual(#plan.route, 2, "restablecer devuelve las misiones y quita los puntos")
    assertEqual(#plan.out, 0)
    assertEqual(#state.errors, 0, state.errors[1])
end)

test("Saltar, ignorar y volver atrás", function()
    local env, ns = running({ routeStop("a", 10), routeStop("b", 20), routeStop("c", 30) })
    local route = ns.Route
    assertEqual(route:GetCurrent().id, "a")
    route:Skip()
    assertEqual(route:GetCurrent().id, "b")
    route:Drop()
    assertEqual(route:GetCurrent().id, "c")
    assertTrue(env.TrailwiseCharDB.route.ignored[2])
    route:Back()
    assertEqual(route:GetCurrent().id, "b", "vuelve a la ignorada")
    route:Back()
    assertEqual(route:GetCurrent().id, "a", "y a la saltada")
    assertEqual(#env.TrailwiseCharDB.route.last.route, 3, "deja la ruta en los datos guardados")
    env.InCombatLockdown = function() return true end
    route:Skip()
    assertEqual(route:GetCurrent().id, "b", "los botones responden también en combate")
end)

test("Ignorar un sitio donde no está lo que se busca", function()
    local env, ns = boot()
    local plan = ns.Plan
    local bears = pirates({ { 26.53, 83.51 }, { 26.67, 82.84 }, { 26.86, 83.85 }, { 24.08, 55.96 } })
    local stop = { id = "52:2", kind = "objective", points = bears, spawns = bears, point = bears[1] }
    local kept = plan.Without(bears, { plan.Place(stop, bears[2]) })
    assertEqual(#kept, 1, "se va el sitio entero, no un punto")
    assertEqual(kept[1], bears[4], "y queda el otro")
    assertEqual(plan.Without(bears, nil), bears)

    local quests = {
        { questID = 1, title = "Osos", level = 20, x = 0.1, y = 0.2, steps = { { text = "Oso: 1/5", numFulfilled = 1, numRequired = 5 } } },
        { questID = 2, title = "Carta", level = 20, x = 0.3, y = 0.3, steps = {} },
    }
    gameLog(env, quests)
    local route = ns.Route
    route:Apply()
    route:Refresh()
    local function current() local now = route:GetCurrent() return now and now.id end
    assertEqual(current(), "1:juego")

    -- El norte arriba: la parada queda 100 yardas al sur del jugador, justo en el borde del minimapa.
    ns.Mini:Update(1)
    env.C_Minimap.GetViewRadius = function() return 200 end
    env.Trailwise.Here = function() return { x = 900, y = 400, map = 1 } end
    local spots = ns.Mini:Under(0, -35)
    assertEqual(#spots, 1, "la parada bajo el cursor")
    assertEqual(spots[1].stop.id, "1:juego")
    assertEqual(#ns.Mini:Under(40, 0), 0, "donde no hay nada, nada")
    env.GetCVar = function() return "1" end
    env.GetPlayerFacing = function() return math.pi / 2 end
    assertEqual(#ns.Mini:Under(-35, 0), 1, "girando con el jugador, mirando al oeste el sur queda a la izquierda")

    local items = ns.Button:StopItems(spots)
    assertEqual(items[1][1], "Ignorar este sitio")
    assertEqual(items[2][1], "Ignorar la misión")
    items[1][2]()
    assertEqual(current(), "2:fin", "sin más sitios, sale de la ruta")
    local _, now = route:GetCurrent()
    assertEqual(now.out[1].id .. " " .. now.out[1].reason, "1:juego place", "y la lista dice por qué")
    assertEqual(route:HiddenCount(), 1)
    quests[1].x = 0.4
    env.Trailwise:Set("routeSource", "game")
    route:Refresh(true)
    _, now = route:GetCurrent()
    assertEqual(#now.route, 2, "si el juego la pone en otra parte, vuelve")
    quests[1].x = 0.1
    route:Refresh(true)
    route:Back()
    assertEqual(current(), "1:juego", "atrás la recupera")
    route:IgnorePlace()
    route:Bring({ id = "1:juego", questId = 1, reason = "place" })
    _, now = route:GetCurrent()
    assertEqual(#now.route, 2, "y la lista también")
    route:IgnorePlace()
    local onEvent = route.login.scripts.OnEvent
    onEvent(route.login, "PLAYER_ENTERING_WORLD", false, true)
    assertEqual(route:HiddenCount(), 1, "recargar la interfaz no lo olvida")
    onEvent(route.login, "PLAYER_ENTERING_WORLD", true, false)
    assertEqual(route:HiddenCount(), 0, "volver a conectarse, sí")
    route:Refresh(true)
    _, now = route:GetCurrent()
    route:IgnorePlace(now.route[1].id == "1:juego" and now.route[1] or now.route[2])
    table.remove(quests, 1)
    route:Refresh(true)
    assertEqual(next(env.TrailwiseCharDB.route.places), nil, "al acabar la misión se olvida")
end)

test("La ruta se apaga, se enciende y se abre desde el menú del botón", function()
    local env, ns = running({ routeStop("a", 10) })
    local shown
    env.MenuUtil = { CreateContextMenu = function(_, fill)
        shown = {}
        fill(nil, { CreateTitle = function() end, CreateButton = function(_, text, run) shown[#shown + 1] = text shown[text] = run end })
    end }
    ns.Button:Menu()
    assertEqual(shown[1], "Ruta de misiones")
    shown["Ruta de misiones"]()
    assertTrue(env.TrailwiseRouteList:IsShown())
    shown["Apagar la ruta de misiones"]()
    assertEqual(ns.Route:GetCurrent(), nil)
    assertFalse(env.TrailwiseRouteList:IsShown())
    assertEqual(env.Trailwise.owner, nil, "la guía se retira")
    ns.Button:Menu()
    shown["Activar la ruta de misiones"]()
    ns.Route:Refresh()
    assertEqual(ns.Route:GetCurrent().id, "a")
end)

test("La barra copia la cabecera del medidor del juego y, sin él, lleva la misma medida", function()
    local meter
    local env, ns, state = running({ routeStop("a", 10) }, function(env) env.UIParent.GetEffectiveAlpha = function() return 1 end meter = env end)
    local bar
    for _, frame in ipairs(state.frames) do if rawget(frame, "back") and frame.last then bar = frame end end
    assertTrue(bar.back.parts:IsShown(), "sin medidor, la medida en pantalla")
    assertEqual(rawget(bar.back, "native"), nil)
    -- El juego carga el medidor después: en el siguiente cambio se copia y la medida se quita.
    local window = env.CreateFrame()
    window.GetEffectiveAlpha = function() return 0.8 end
    window.Header = env.CreateFrame()
    window.Header.GetAtlas = function() return "damagemeters-header" end
    window.Header.GetAlpha, window.Header.GetHeight = function() return 1 end, function() return 22 end
    window.Header.GetVertexColor = function() return 1, 1, 1, 1 end
    window.GetRegions = function() end
    meter.DamageMeterSessionWindow1 = window
    env.Trailwise:Changed("routeBar")
    assertTrue(bar.back.native ~= nil and not bar.back.parts:IsShown())
    bar.scripts.OnDragStop(bar)
    assertEqual(env.TrailwiseCharDB.route.position[3], 12, "guarda dónde se deja")
    env.TrailwiseDB.routeBar = false
    env.Trailwise:Changed("routeBar")
    assertFalse(bar:IsShown())
end)

test("La lista y el mapa pintan las paradas con los mismos números", function()
    local stops = { routeStop("a", 100), routeStop("b", 200), routeStop("c", 201, "turnin") }
    -- Questie enciende lo suyo en el mapa cuando se señala una misión en su lista.
    local hover = { HighlightQuest = function() end, ClearQuest = function() end }
    local env, ns, state = running(stops, function(env, state)
        env.QuestieLoader = { ImportModule = function(_, name) return name == "QuestMapHover" and hover or {} end }
        local world = env.CreateFrame()
        world.ScrollContainer = env.CreateFrame()
        local canvas = env.CreateFrame()
        world.GetCanvas = function() return canvas end
        world.GetMapID = function() return 5 end
        world.GetCanvasScale = function() return 1 end
        world.GetPinFrameLevelsManager = function() return nil end
        env.WorldMapFrame = world
    end)
    local route = ns.Route
    ns.RouteList:Toggle()
    assertTrue(env.TrailwiseRouteList:IsShown())
    local function numbers()
        local list = {}
        for _, frame in ipairs(state.frames) do
            if rawget(frame, "disc") and frame.shown then list[#list + 1], list[frame.index] = frame, frame end
        end
        return list
    end
    local function tick()
        for _, frame in ipairs(state.frames) do
            if frame.parent == env.UIParent and frame.scripts.OnUpdate and frame.name ~= "TrailwiseRouteOpener" then frame.scripts.OnUpdate(frame, 1) end
        end
    end
    tick()
    local numbered = numbers()
    assertEqual(#numbered, 2, "un número por sitio: lo que se hace en el mismo lo comparte")
    local _, plan = route:GetCurrent()
    assertEqual(plan.route[1].number .. plan.route[2].number .. plan.route[3].number, "122", "los de la lista son los del mapa")
    local strokes = {}
    for _, line in ipairs(state.strokes) do if line.parent == numbered[1].parent then strokes[#strokes + 1] = line end end
    assertTrue(#strokes >= 6, "al menos un tramo por parada, con su borde")
    assertTrue(strokes[#strokes].wide < strokes[2].wide, "el tramo hasta la próxima parada destaca sobre los siguientes")
    assertFalse(numbered[1].turnin:IsShown())
    assertTrue(numbered[2].turnin:IsShown(), "«?» al lado del número donde se entrega algo")
    hover.HighlightQuest(3, "Tracker")
    assertTrue(numbered[2].glow:IsShown() and not numbered[1].glow:IsShown(), "se enciende el número de la misión señalada")
    hover.ClearQuest("MapQuestLog")
    assertTrue(numbered[2].glow:IsShown(), "lo apaga quien lo encendió")
    hover.ClearQuest("Tracker")
    assertFalse(numbered[2].glow:IsShown())
    -- El icono de misión del juego está en el mismo sitio: los números van por encima, aunque salga más tarde.
    env.WorldMapFrame.EnumeratePinsByTemplate = function(_, template)
        local done = template ~= "QuestPinTemplate"
        return function() if not done then done = true return { GetFrameLevel = function() return 5000 end } end end
    end
    tick()
    for _, frame in ipairs(numbers()) do assertTrue(frame:GetFrameLevel() > 5000, "números por encima de los iconos de misión") end
    local opened, selected
    env.C_Map.OpenWorldMap = function(map) opened = map end
    env.C_QuestLog.SetSelectedQuest = function(id) selected = id end
    route:ShowOnMap(plan.route[2])
    assertEqual(opened, 5, "abre el mapa del punto")
    assertEqual(selected, plan.route[2].questId, "con su misión elegida")
    env.Trailwise:Set("map", false)
    tick()
    for _, frame in ipairs(numbers()) do assertFalse(frame.parent:IsShown(), "sin dibujar en el mapa") end
    assertEqual(#state.errors, 0, state.errors[1])
end)

return passed, failed
