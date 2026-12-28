local ADDON, NS = ...

-- Página propia en las opciones del juego.
local Panel = {}
NS.Panel = Panel

local Nav = _G.Trailwise
local T = NS.T
local category

NS.Coming = {
    es = { "Vuelos, barcos y tranvía", "Guía hasta tu cuerpo", "Evitar zonas peligrosas", "Más idiomas" },
    en = { "Flights, boats and tram", "Path to your corpse", "Avoiding dangerous zones", "More languages" },
}

local function help() NS.OpenWeb("Trailwise", "trailwise") end

local BLUE = T("Los tramos volando van siempre en azul.", "Flights are always blue.")
local FAINT = T("Cuanto más baja, más transparente.", "The lower, the more transparent.")
local COLORS = { { "gold", T("Dorado", "Gold") }, { "white", T("Blanco", "White") }, { "green", T("Verde", "Green") }, { "orange", T("Naranja", "Orange") },
    { "red", T("Rojo", "Red") }, { "pink", T("Rosa", "Pink") }, { "purple", T("Morado", "Purple") } }

local ROWS = {
    { "help", T("Acerca de Trailwise", "About Trailwise"), T("La versión que tienes, la guía con imágenes y lo que estamos preparando.", "The version you have, the illustrated guide and what we are working on."),
        button = T("Lo que viene", "What's coming"), click = help },
    { "button", T("Botón en el minimapa", "Minimap button"), T("Abre un menú para compartir, ver la guía y cambiar las opciones.", "Opens a menu to share, see the guide and change the options.") },
    { T("Ruta de misiones", "Quest route") },
    { "route", T("Activar la ruta de misiones", "Turn on the quest route"), T("Ordena tus misiones en un recorrido corto y te lleva de una a otra. Con Questie conoce todos los sitios de cada objetivo; sin él, el que señala el juego.",
        "Sorts your quests into a short round and takes you from one to the next. With Questie it knows every spot of each objective; without it, the one the game points to.") },
    { "routeArea", T("Qué misiones encadenar", "Which quests to link up"), nil,
        choices = { { "zone", T("Primero mi zona", "My zone first") }, { "only", T("Solo mi zona", "Only my zone") }, { "all", T("Todas encadenadas", "All in a row") } } },
    { "routeSource", T("Quién dice dónde se hacen", "Who says where they are done"), T("Questie conoce todos los sitios de cada objetivo; el juego solo señala uno.", "Questie knows every spot of each objective; the game only points to one."),
        choices = { { "auto", T("Questie, si está", "Questie, if present") }, { "game", T("Solo el juego", "Only the game") } } },
    { "routeMargin", T("Nivel máximo: normales", "Highest level: normal"), T("Cuántos niveles por encima del tuyo puede tener una misión para entrar en la ruta.", "How many levels above yours a quest can be to go on the route."), min = 0, max = 10, step = 1 },
    { "routeElite", T("Incluir élite y de grupo", "Include elite and group quests") },
    { "routeEliteMargin", T("Nivel máximo: élite y grupo", "Highest level: elite and group"), T("Cuántos niveles por encima del tuyo puede tener una misión de élite o de grupo.", "How many levels above yours an elite or group quest can be."), min = 0, max = 10, step = 1 },
    { "routeAbroad", T("Seguir en otro continente", "Carry on in another continent"), T("Cuando en este no quede ninguna misión por hacer.", "When there are no quests left to do on this one.") },
    { "routeArrival", T("Punto visitado a (metros)", "Waypoint reached at (meters)"), T("Al acercarte a un punto tuyo, se quita y se sigue con la siguiente parada.", "When you get close to one of your waypoints, it is removed and the next stop follows."), min = 5, max = 60, step = 5 },
    { "routeBar", T("Mostrar la barra", "Show the bar"), T("La parada de ahora; haz clic en ella para ver la lista entera. Ctrl+arrastrar para moverla.", "The current stop; click it to see the whole list. Ctrl+drag to move it.") },
    { "routeScale", T("Tamaño de la barra (%)", "Size of the bar (%)"), nil, min = 70, max = 150, step = 5 },
    { "routePreview", T("Paradas al pasar el ratón", "Stops on mouse over"), nil, min = 0, max = 15, step = 1 },
    { "routeNumbers", T("Números de orden en el mapa", "Order numbers on the map") },
    { "routeStops", T("Paradas dibujadas en el mapa", "Stops drawn on the map"), nil, min = 1, max = 40, step = 1 },
    { "routeMapButton", T("Botón en el mapa del mundo", "Button on the world map"), T("Muestra u oculta la ruta en el mapa.", "Shows or hides the route on the map.") },
    { T("Camino", "Path") },
    { "roads", T("Por dónde ir", "Which way to go"), T("Fuera de los caminos hay bichos. «Según el peligro» compara tu nivel con el de cada zona: ataja donde no hay riesgo y no se sale del camino donde sí.",
        "Creatures roam off the roads. \"By danger\" compares your level with each area: it cuts across where it is safe and keeps to the road where it is not."),
        choices = { { "danger", T("Según el peligro", "By danger") }, { "always", T("Siempre por caminos", "Always on roads") }, { "short", T("Atajar siempre", "Always cut across") } } },
    { "roadsMargin", T("Peligroso desde (niveles)", "Dangerous from (levels)"), T("Cuántos niveles por encima del tuyo.", "How many levels above yours."), min = -5, max = 10, step = 1 },
    { "camps", T("Esquivar enemigos", "Avoid enemies"), T("Rodea los sitios donde hay enemigos que te atacarían. Necesita Questie.", "Goes around places with enemies that would attack you. Needs Questie.") },
    { "falls", T("Bajar desniveles sin daño", "Drop down safe ledges"), T("Cuando ahorra camino.", "When it saves time.") },
    { "flights", T("Usar los vuelos que conozcas", "Use the flights you know"), T("Se aprenden al hablar con cada maestro de vuelo.", "Learned when you talk to each flight master.") },
    { "spells", T("Usar tus teletransportes", "Use your teleport spells"), T("Por ahora, el del druida a Claro de la Luna.", "For now, the druid one to Moonglade.") },
    { "deadly", T("Evitar zonas mortales", "Keep out of deadly areas"), T("Desde 10 niveles por encima del tuyo, aunque haya que dar un gran rodeo. Si no hay otro paso, la flecha avisa.", "From 10 levels above yours, even if the way around is long. If there is no other way, the arrow warns you.") },
    { "corpse", T("Guiar hasta tu cuerpo al morir", "Guide you to your corpse") },
    { T("Flecha", "Arrow") },
    { "arrow", T("Mostrar la flecha", "Show the arrow"), T("Ctrl+arrastrar para moverla.", "Ctrl+drag to move it.") },
    { "arrowSize", T("Tamaño (%)", "Size (%)"), nil, min = 50, max = 200, step = 10 },
    { "arrowAlpha", T("Opacidad (%)", "Opacity (%)"), nil, min = 20, max = 100, step = 10 },
    { "arrowText", T("Bajo la flecha: destino", "Below the arrow: destination") },
    { "arrowGoal", T("Bajo la flecha: qué hacer", "Below the arrow: what to do") },
    { "arrowDistance", T("Bajo la flecha: distancia", "Below the arrow: distance") },
    { "arrowTime", T("Bajo la flecha: lo que tardarás", "Below the arrow: time to get there"), T("A pie o montado, según a qué velocidad vayas.", "On foot or mounted, at the speed you are going.") },
    { "arrowMetric", T("Distancia en metros", "Distance in meters") },
    { T("Minimapa", "Minimap") },
    { "minimap", T("Dibujar el camino", "Draw the path") },
    { "minimapWidth", T("Grosor de la línea", "Line width"), nil, min = 1, max = 8, step = 1 },
    { "minimapColor", T("Color del camino", "Path color"), BLUE, choices = COLORS },
    { "minimapAlpha", T("Opacidad del camino (%)", "Path opacity (%)"), FAINT, min = 20, max = 100, step = 10 },
    { T("Mapa del mundo", "World map") },
    { "map", T("Dibujar el camino", "Draw the path"), T("Con los números de la ruta y tus puntos marcados.", "With the numbers of the route and your waypoints.") },
    { "mapSize", T("Tamaño de lo dibujado (%)", "Size of what is drawn (%)"), T("El camino, los números y los puntos. En el mapa grande, no en el minimapa. 100 es lo normal.", "The path, the numbers and the waypoints. On the large map, not on the minimap. 100 is the usual size."), min = 60, max = 180, step = 10 },
    { "mapColor", T("Color del camino", "Path color"), BLUE, choices = COLORS },
    { "mapAlpha", T("Opacidad del camino (%)", "Path opacity (%)"), FAINT, min = 20, max = 100, step = 10 },
    { "points", T("Marcar puntos con Alt+clic", "Set waypoints with Alt+click"), T("En el mapa del mundo.", "On the world map.") },
    { T("Ayudar a completar el mapa", "Help complete the map") },
    { "share", T("Apuntar los sitios que falten", "Note down missing spots"), T("Solo misiones y coordenadas, y se queda en tu ordenador hasta que tú lo compartas. Al desactivarlo se borra lo apuntado.",
        "Only quests and coordinates, and it stays on your computer until you share it. Turning it off deletes what was noted.") },
    { "shareNotice", T("Avisarme de vez en cuando", "Remind me now and then"), T("Cuando haya bastante que compartir, y como mucho cada 5 días.", "When there is enough to share, and every 5 days at most.") },
    { "share", T("Compartir lo apuntado", "Share what was noted"), T("Abre un enlace para copiar. Verás los datos antes de enviarlos.", "Opens a link to copy. You will see the data before sending it."),
        button = T("Compartir…", "Share…"), click = function() NS.Share:Link() end },
}

if NS.Updates then
    local label, tip = NS.Updates.Option()
    table.insert(ROWS, 3, { "updates", label, tip, get = NS.Updates.IsEnabled, set = NS.Updates.SetEnabled })
end

function Panel:Option(key, label, tip, row)
    if row.get then
        Settings.CreateCheckbox(category, Settings.RegisterProxySetting(category, "Trailwise_" .. key, "boolean", label, true, row.get, row.set), tip)
        return
    end
    local default = Nav:Default(key)
    local setting = Settings.RegisterAddOnSetting(category, "Trailwise_" .. key, key, NS.DB(), type(default), label, default)
    setting:SetValueChangedCallback(function() Nav:Changed(key) end)
    if row.choices then
        Settings.CreateDropdown(category, setting, function()
            local box = Settings.CreateControlTextContainer()
            for _, choice in ipairs(row.choices) do box:Add(choice[1], choice[2]) end
            return box:GetData()
        end, tip)
    elseif row.min then
        local options = Settings.CreateSliderOptions(row.min, row.max, row.step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        Settings.CreateSlider(category, setting, options, tip)
    else
        Settings.CreateCheckbox(category, setting, tip)
    end
end

function Panel:Build()
    local layout, head
    category, layout = Settings.RegisterVerticalLayoutCategory(C_AddOns.GetAddOnMetadata(ADDON, "Title") or ADDON)
    for _, row in ipairs(ROWS) do
        local key, label, tip = row[1], row[2], row[3]
        if not label then
            head = key
        elseif Nav:Offered(key) then
            -- Una sección sin nada que elegir no se anuncia.
            if head then
                layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(head))
                head = nil
            end
            if row.button then
                layout:AddInitializer(CreateSettingsButtonInitializer(label, row.button, row.click, tip, true))
            else
                self:Option(key, label, tip, row)
            end
        end
    end
    Settings.RegisterAddOnCategory(category)
    _G.SLASH_TRAILWISEOPTIONS1 = "/trailwise"
    SlashCmdList.TRAILWISEOPTIONS = function(text)
        text = text or ""
        if (text:match("^%s*comp") or text:match("^%s*share")) and Nav:Get("share") then return NS.Share:Link() end
        if text:match("^%s*ayuda") or text:match("^%s*help") or text:match("^%s*web") then return help() end
        Panel:Open()
    end
end

function Panel:Open()
    if category then Settings.OpenToCategory(category:GetID()) end
end

function _G.Trailwise_OnCompartmentClick() Panel:Open() end

local events = CreateFrame("Frame")
if events.RegisterEvent then
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent", function(self, _, name)
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        -- Un momento después: otro addon puede tener algo que configurar antes.
        C_Timer.After(0, function()
            NS.Points:Restore()
            Panel:Build()
            NS.Button:Apply()
            NS.Route:Apply()
        end)
    end)
end
