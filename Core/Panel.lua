local ADDON, NS = ...

-- Página propia en las opciones del juego. Integrado en otro addon no se crea: mandan las suyas.
local Panel = {}
NS.Panel = Panel

local Nav = _G.Trailwise
local T = NS.T
local category

local function help() NS.OpenWeb("Trailwise", "trailwise") end

local BLUE = T("Los tramos volando van siempre en azul.", "Flights are always blue.")
local FAINT = T("Cuanto más baja, más transparente.", "The lower, the more transparent.")
local COLORS = { { "gold", T("Dorado", "Gold") }, { "white", T("Blanco", "White") }, { "green", T("Verde", "Green") }, { "orange", T("Naranja", "Orange") },
    { "red", T("Rojo", "Red") }, { "pink", T("Rosa", "Pink") }, { "purple", T("Morado", "Purple") } }

local ROWS = {
    { T("Ayuda", "Help") },
    { "help", T("Guía con imágenes y más addons", "Illustrated guide and more addons"), T("Te da la dirección de nuestra web para abrirla en tu navegador.", "Gives you the address of our website to open in your browser."),
        button = T("Ver la guía…", "See the guide…"), click = help },
    { "button", T("Botón en el minimapa", "Minimap button"), T("Abre un menú para compartir, ver la guía y cambiar las opciones.", "Opens a menu to share, see the guide and change the options.") },
    { T("Recorrido", "Route") },
    { "roads", T("Por dónde ir", "Which way to go"), T("Fuera de los caminos hay bichos. «Según el peligro» compara tu nivel con el de cada zona: ataja donde no hay riesgo y no se sale del camino donde sí.",
        "Creatures roam off the roads. \"By danger\" compares your level with each area: it cuts across where it is safe and keeps to the road where it is not."),
        choices = { { "danger", T("Según el peligro", "By danger") }, { "always", T("Siempre por caminos", "Always on roads") }, { "short", T("Atajar siempre", "Always cut across") } } },
    { "roadsMargin", T("Peligroso desde (niveles sobre el tuyo)", "Dangerous from (levels above yours)"), nil, min = -5, max = 10, step = 1 },
    { "camps", T("Esquivar enemigos", "Avoid enemies"), T("Rodea los sitios donde hay enemigos que te atacarían. Necesita Questie.", "Goes around places with enemies that would attack you. Needs Questie.") },
    { "falls", T("Bajar desniveles si ahorra camino", "Drop down ledges if it saves time"), T("Solo caídas que no hacen daño.", "Only falls that do no damage.") },
    { "flights", T("Usar los vuelos que conozcas", "Use the flights you know"), T("Se aprenden al hablar con cada maestro de vuelo.", "Learned when you talk to each flight master.") },
    { "spells", T("Contar con tus hechizos de teletransporte", "Use your teleport spells"), T("Por ahora, el del druida a Claro de la Luna.", "For now, the druid one to Moonglade.") },
    { "deadly", T("No cruzar zonas mortales para tu nivel", "Keep out of areas deadly for your level"), T("Desde 10 niveles por encima del tuyo, aunque haya que dar un gran rodeo. Si no hay otro paso, la flecha avisa.", "From 10 levels above yours, even if the way around is long. If there is no other way, the arrow warns you.") },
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
    { "minimap", T("Dibujar el camino en el minimapa", "Draw the path on the minimap") },
    { "minimapWidth", T("Grosor de la línea", "Line width"), nil, min = 1, max = 8, step = 1 },
    { "minimapColor", T("Color del camino", "Path color"), BLUE, choices = COLORS },
    { "minimapAlpha", T("Opacidad del camino (%)", "Path opacity (%)"), FAINT, min = 20, max = 100, step = 10 },
    { T("Mapa del mundo", "World map") },
    { "map", T("Dibujar el camino en el mapa del mundo", "Draw the path on the world map"), T("Y tus puntos marcados.", "And your waypoints.") },
    { "mapSize", T("Tamaño de la línea y los puntos (%)", "Size of the path and waypoints (%)"), T("En el mapa grande, no en el minimapa. 100 es lo normal.", "On the large map, not on the minimap. 100 is the usual size."), min = 60, max = 180, step = 10 },
    { "mapColor", T("Color del camino", "Path color"), BLUE, choices = COLORS },
    { "mapAlpha", T("Opacidad del camino (%)", "Path opacity (%)"), FAINT, min = 20, max = 100, step = 10 },
    { "points", T("Alt+clic en el mapa marca un punto", "Alt+click on the map sets a waypoint") },
    { T("Ayudar a completar el mapa", "Help complete the map") },
    { "share", T("Apuntar los sitios de misiones que falten", "Note down missing quest spots"), T("Solo misiones y coordenadas, y se queda en tu ordenador hasta que tú lo compartas. Al desactivarlo se borra lo apuntado.",
        "Only quests and coordinates, and it stays on your computer until you share it. Turning it off deletes what was noted.") },
    { "shareNotice", T("Avisarme cuando haya bastante que compartir", "Remind me when there is enough to share"), T("Como mucho cada 5 días.", "Every 5 days at most.") },
    { "share", T("Compartir lo apuntado", "Share what was noted"), T("Abre un enlace para copiar. Verás los datos antes de enviarlos.", "Opens a link to copy. You will see the data before sending it."),
        button = T("Compartir…", "Share…"), click = function() NS.Share:Link() end },
}

function Panel:Option(key, label, tip, row)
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
        elseif NS.LATER[key] == nil then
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
        -- Quien lo integra lo configura nada más cargarlo.
        C_Timer.After(0, function()
            if Nav.integrated then return end
            NS.Points:Restore()
            Panel:Build()
            if NS.Button then NS.Button:Apply() end
        end)
    end)
end
