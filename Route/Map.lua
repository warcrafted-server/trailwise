local _, NS = ...

-- La ruta de misiones sobre el mapa del mundo, también en el mapa continuo de OpenMap: el camino, un número por sitio y un
-- botón para mostrarla u ocultarla.
local RouteMap = {}
NS.RouteMap = RouteMap

local Nav = _G.Trailwise
local Route, Plan, Line = NS.Route, NS.Plan, NS.Line
local T = NS.T
local CHECK_SECONDS = 0.1
local PIN, LINE, EDGE, RADIUS = 20, 4, 3, 9

local layer, button, driver
local pins, lines, active, signature = {}, {}, false, nil
local X, Y, CX, CY = {}, {}, {}, {}      -- el tramo que se está dibujando, y ya redondeado
local top = 0           -- por encima de lo que haya en el mapa, para los números
local lit, litFor       -- misión señalada en una lista: su número se enciende
local clock = 0

local function openMap()
    local api = _G.OpenMapAPI
    if type(api) == "table" and type(api.IsStitched) == "function" and api.IsStitched() then return api end
end

-- Posición en el lienzo (0 a 1 del mapa que hay debajo; en OpenMap puede salirse y seguir viéndose).
local function place(point, map, api)
    if api then
        local u, v = api.WorldFromMap(point.map, point.x, point.y)
        if not u then return end
        return api.MapFromWorld(map, u, v)
    end
    local x, y = Plan.OnMap(point, map)
    if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
    return x, y, true
end

local function delivers(stop)
    for _, one in ipairs(stop.here or { stop }) do
        if one.kind == "turnin" then return true end
    end
    return false
end

-- El número señalado crece y brilla, por encima de los demás.
local function seat(frame, order)
    local on = false
    for _, one in ipairs(lit and (frame.stop.here or { frame.stop }) or {}) do on = on or one.questId == lit end
    frame.lit = on
    local size = frame.size * (on and 1.5 or 1)
    frame:SetFrameLevel(top + (on and 65 or 60 - order))
    frame:SetScale(size)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", layer, "TOPLEFT", frame.x / size, frame.y / size)
    frame.glow:SetShown(on)
end

local function seatAll()
    for index, frame in ipairs(pins) do
        if frame:IsShown() and frame.stop then seat(frame, index) end
    end
end

-- El disco de las misiones del propio juego: oscuro con borde dorado y, la parada actual, dorado entero.
-- A su tamaño tapa justo el icono de misión que pueda haber debajo.
local function dress(frame, index)
    local name = index == 1 and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber"
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if info then
        frame.disc:SetAtlas(name)
        frame.disc:SetSize(info.width, info.height)
    else
        frame.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        frame.disc:SetSize(PIN, PIN)
        if index == 1 then frame.disc:SetVertexColor(1, 0.82, 0) else frame.disc:SetVertexColor(0.2, 0.08, 0.05) end
    end
    frame.text:SetText(index)
    frame.turnin:SetShown(delivers(frame.stop))
    if index == 1 then
        frame.text:SetTextColor(0.2, 0.06, 0.02)
        frame.text:SetShadowOffset(0, 0)
    else
        frame.text:SetTextColor(1, 0.82, 0)
        frame.text:SetShadowOffset(1, -1)
    end
end

local function pin(index)
    local frame = pins[index]
    if frame then return frame end
    frame = CreateFrame("Frame", nil, layer)
    frame:SetFrameLevel(top + 60 - index)
    frame:EnableMouse(true)
    -- El clic normal es para el icono de misión del juego que pueda haber debajo; en combate no se puede repartir.
    if frame.SetPassThroughButtons and Nav:Get("places") and not InCombatLockdown() then
        frame:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
        frame:SetScript("OnMouseUp", function(self, mouse)
            if mouse == "RightButton" then NS.Button:StopMenu(self, self.stop.here or { self.stop }) end
        end)
    elseif frame.SetMouseClickEnabled then
        frame:SetMouseClickEnabled(false)
    end
    frame:SetSize(PIN, PIN)
    frame.disc = frame:CreateTexture(nil, "ARTWORK")
    frame.disc:SetPoint("CENTER")
    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    -- El número tapa el «?» del juego: el suyo va al lado.
    frame.turnin = frame:CreateTexture(nil, "OVERLAY")
    frame.turnin:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
    frame.turnin:SetSize(18, 18)
    frame.turnin:SetPoint("LEFT", frame, "RIGHT", -3, 0)
    frame.glow = frame:CreateTexture(nil, "BACKGROUND")
    frame.glow:SetTexture("Interface\\Minimap\\Ping\\ping4")
    frame.glow:SetBlendMode("ADD")
    frame.glow:SetVertexColor(1, 0.82, 0)
    frame.glow:SetSize(PIN * 2.2, PIN * 2.2)
    frame.glow:SetPoint("CENTER")
    frame.glow:Hide()
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for order, one in ipairs(self.stop.here or { self.stop }) do
            if order == 1 then
                GameTooltip:SetText(self.index .. ". " .. Route.Name(one))
            else
                GameTooltip:AddLine(Route.Name(one))
            end
            GameTooltip:AddLine(Route.Describe(one), 1, 1, 1)
        end
        if self:GetScript("OnMouseUp") then
            GameTooltip:AddLine(T("Clic derecho: ignorar este sitio", "Right-click: ignore this place"), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pins[index] = frame
    return frame
end

local function hideFrom(pinCount, lineCount)
    for index = pinCount + 1, #pins do pins[index]:Hide() end
    for index = lineCount + 1, #lines do
        Line.Hide(lines[index])
    end
end

-- Con los sitios que da el juego, el número cae justo en el icono de la misión («...»), que lo taparía.
local function above(worldMap, level)
    pcall(function()
        for quest in worldMap:EnumeratePinsByTemplate("QuestPinTemplate") do level = math.max(level, quest:GetFrameLevel() + 10) end
    end)
    return level
end

local function draw(map, canvas, scale, api)
    Line.Look("map")
    local _, plan = Route:GetCurrent()
    local width, height = canvas:GetSize()
    local size = Nav:Get("mapSize") / 100 / scale
    local numbers, guides = Nav:Get("routeNumbers"), Nav.owner == "route"
    local pinCount, lineCount = 0, 0
    local taken = {}
    local previous
    -- Yendo hacia el cuerpo, el camino que se sigue no es el de la ruta: lo dibuja Core/Map.lua.
    local player = guides and Plan.Player() or nil
    if player then
        local x, y
        if api then
            -- OpenMap pide las yardas en el orden de UnitPosition (norte, oeste).
            if api.CanvasFromWorldPos then x, y = api.CanvasFromWorldPos(player.instance, player.wy, player.wx) end
        else
            x, y = Plan.OnMap(player, map)
        end
        if x then previous = { x, y } end
    end
    -- Los tramos seguidos se juntan y se dibujan de una vez, con los giros redondeados. Volando, en azul: esa línea no se anda.
    -- Hasta la primera parada, el trazo entero; los tramos de después («later»), más finos y apagados.
    local count, flying, later = 0, false, false
    local function flush()
        for index = 2, Line.Curve(X, Y, count, RADIUS * size, CX, CY) do
            lineCount = lineCount + 1
            lines[lineCount] = lines[lineCount] or Line.New(layer)
            Line.Draw(lines[lineCount], layer, "TOPLEFT", CX[index - 1], CY[index - 1], CX[index], CY[index], LINE * size, EDGE * size,
                flying and Line.SKY or Line.GOLD, nil, later)
        end
        count = 0
    end
    local function line(x, y, fly)
        if not previous then return end
        fly = fly and true or false
        local fromX, fromY = previous[1] * width, -previous[2] * height
        if count == 0 or fly ~= flying or X[count] ~= fromX or Y[count] ~= fromY then
            flush()
            X[1], Y[1], count, flying = fromX, fromY, 1, fly
        end
        count = count + 1
        X[count], Y[count] = x * width, -y * height
    end
    -- El camino real por el terreno; los giros a menos de 4 yardas del anterior no se aprecian ni en una ciudad.
    local function follow(points, first, instance)
        local seen
        for index = first, #points do
            local p = points[index]
            if not seen or index == #points or p.fly or points[index + 1].fly or math.abs(p[1] - seen[1]) + math.abs(p[2] - seen[2]) > 4 then
                seen = p
                local x, y
                if api then
                    if api.CanvasFromWorldPos then x, y = api.CanvasFromWorldPos(instance, p[1], p[2]) end
                else
                    x, y = Plan.OnMap({ wx = p[2], wy = p[1], instance = instance }, map)
                end
                if x then
                    line(x, y, p.fly)
                    previous = { x, y }
                end
            end
        end
    end
    -- El contorno de la zona donde se hace la parada.
    local function outline(zone, instance)
        local saved = previous
        previous = nil
        for index = 1, #zone + 1 do
            local p = zone[index] or zone[1]
            local x, y
            if api then
                if api.CanvasFromWorldPos then x, y = api.CanvasFromWorldPos(instance, p[1], p[2]) end
            else
                x, y = Plan.OnMap({ wx = p[2], wy = p[1], instance = instance }, map)
            end
            if not x then break end
            line(x, y)
            previous = { x, y }
        end
        previous = saved
    end
    if Nav:Inside() then previous = nil end
    local path, from
    if player then path, from = Nav:Path() end
    if path then follow(path, from, player.instance) end
    local before
    for index, stop in ipairs(plan and plan.route or {}) do
        local number = stop.number or index
        if number > Nav:Get("routeStops") then break end
        local x, y, outside = place(stop.point, map, api)
        local leg = before and not stop.lead and Route.Leg(before.point, stop.point)
        if leg then
            if before.zone then previous = nil end
            follow(Nav:Cut(leg.points, before.zone, stop.zone), 1, stop.point.instance)
        end
        if stop.zone and not stop.lead then outline(stop.zone, stop.point.instance) end
        before = stop
        -- El salto a otro continente no se anda. A una zona se llega por el borde.
        if x and not stop.lead and not (stop.zone and (leg or index == 1 and path)) then line(x, y, index == 1 and player and player.instance ~= stop.point.instance) end
        -- here: solo la primera de las que comparten número.
        if x and not outside and numbers and stop.here then
            pinCount = pinCount + 1
            local frame = pin(pinCount)
            -- Si más tarde se vuelve al mismo sitio, el número nuevo se pone a la derecha del que ya hay.
            local aside = 0
            for _, other in ipairs(taken) do
                if Route.SameSpot(other.point, stop.point) then aside = aside + (delivers(other) and 34 or PIN) end
            end
            taken[#taken + 1] = stop
            frame.index, frame.stop, frame.size = number, stop, size
            frame.x, frame.y = x * width + aside * size, -y * height
            dress(frame, number)
            seat(frame, pinCount)
            frame:Show()
        end
        previous = x and { x, y } or nil
        if not later then
            flush()
            later = true
        end
    end
    flush()
    hideFrom(pinCount, lineCount)
end

-- Se mira qué enseña el mapa en vez de engancharse a él: así vale igual para el del juego y el de OpenMap.
local function check()
    local worldMap = _G.WorldMapFrame
    if not worldMap or not worldMap:IsShown() then signature = nil return end
    local canvas, map = worldMap:GetCanvas(), worldMap:GetMapID()
    if not canvas or not map then return end
    if not layer then
        layer = CreateFrame("Frame", nil, canvas)
        layer:SetAllPoints(canvas)
    end
    RouteMap:Button(worldMap)
    if not Nav:Get("map") then
        layer:Hide()
        signature = nil
        return
    end
    local api, scale = openMap(), worldMap:GetCanvasScale()
    local width, height = canvas:GetSize()
    local player = Plan.Player()
    local now = table.concat({ map, Nav:Get("mapSize"), Line.Look("map"), scale or 1, width, height, api and 1 or 0, Route:Version(), Nav:Version(),
        Nav.owner or "", Nav:Get("routeNumbers") and 1 or 0, Nav:Get("routeStops"),
        player and math.floor(player.wx / 10) or 0, player and math.floor(player.wy / 10) or 0 }, ":")
    -- El juego pone sus iconos un poco después de abrir el mapa.
    local high = above(worldMap, layer:GetFrameLevel())
    if now == signature and high == top then return end
    signature = now
    local art = api and api.ArtTopLevel and api.ArtTopLevel()
    local manager = worldMap.GetPinFrameLevelsManager and worldMap:GetPinFrameLevelsManager()
    layer:SetFrameLevel((art or manager and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION") or 2000) + 30)
    top = above(worldMap, layer:GetFrameLevel())
    layer:Show()
    draw(map, canvas, scale and scale > 0 and scale or 1, api)
end

-- Enciende en el mapa el número de una misión; sin misión, lo apaga.
function RouteMap:Light(questId)
    lit = questId
    if layer and layer:IsShown() then seatAll() end
end

-- Questie avisa a los iconos de su mapa de la misión que se señala en su lista; sin él, lo hace el registro del juego.
local listening = false
local function listen()
    if listening then return end
    listening = true
    local loader = _G.QuestieLoader
    local ok, hover = pcall(function() return loader and loader:ImportModule("QuestMapHover") end)
    if ok and hover and type(hover.HighlightQuest) == "function" and type(hover.ClearQuest) == "function" then
        hooksecurefunc(hover, "HighlightQuest", function(questId, source)
            litFor = source
            RouteMap:Light(questId)
        end)
        hooksecurefunc(hover, "ClearQuest", function(source)
            if litFor == source then RouteMap:Light() end
        end)
    elseif _G.EventRegistry and _G.EventRegistry.RegisterCallback then
        _G.EventRegistry:RegisterCallback("SetHighlightedQuestPOI", function(_, questId) RouteMap:Light(questId) end, RouteMap)
        _G.EventRegistry:RegisterCallback("ClearHighlightedQuestPOI", function() RouteMap:Light() end, RouteMap)
    end
end

local function shimmer(elapsed)
    if not lit then return end
    clock = clock + elapsed
    for _, frame in ipairs(pins) do
        if frame.lit then frame.glow:SetAlpha(0.7 + 0.3 * math.sin(clock * 6)) end
    end
end

local ring, ringStop, ringLeft

-- Anillo que late unos segundos sobre la parada elegida en la lista.
local function pulse(elapsed)
    if not ring or not ringStop then return end
    ringLeft = ringLeft - elapsed
    local worldMap = _G.WorldMapFrame
    if ringLeft <= 0 or not worldMap or not worldMap:IsShown() or not layer then
        ringStop = nil
        ring:Hide()
        return
    end
    local canvas, map, api = worldMap:GetCanvas(), worldMap:GetMapID(), openMap()
    local x, y, outside = place(ringStop.point, map, api)
    if not x or outside then ring:Hide() return end
    local width, height = canvas:GetSize()
    local scale = worldMap:GetCanvasScale()
    local size = (1.6 + 0.5 * math.sin(ringLeft * 7)) / (scale and scale > 0 and scale or 1)
    ring:SetFrameLevel(top + 70)
    ring:SetScale(size)
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", canvas, "TOPLEFT", x * width / size, -y * height / size)
    ring:Show()
end

function RouteMap:Highlight(stop)
    check()
    local worldMap = _G.WorldMapFrame
    if not layer or not worldMap or not worldMap:IsShown() then return end
    if not ring then
        ring = CreateFrame("Frame", nil, worldMap:GetCanvas())
        ring:SetSize(30, 30)
        local glow = ring:CreateTexture(nil, "OVERLAY")
        glow:SetAllPoints()
        glow:SetTexture("Interface\\Minimap\\Ping\\ping4")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(1, 0.82, 0)
    end
    ringStop, ringLeft = stop, 6
    -- OpenMap coloca su vista después de abrir: se le pide ir al punto un momento más tarde.
    C_Timer.After(0.2, function()
        local api = openMap()
        if not api or ringStop ~= stop or not api.ShowWorld then return end
        -- El juego cierra la descripción de la misión si cambia el mapa: con ella abierta la vista no se mueve.
        local details = _G.QuestMapFrame and _G.QuestMapFrame.DetailsFrame
        if stop.questId and details and details:IsShown() then return end
        local u, v = api.WorldFromMap(stop.point.map, stop.point.x, stop.point.y)
        if u then api.ShowWorld(u, v) end
    end)
end

local function toggle()
    Nav:Set("map", not Nav:Get("map"))
    signature = nil
    RouteMap:PaintButton()
    if _G.OpenMapAPI and _G.OpenMapAPI.RefreshMenuToggles then pcall(_G.OpenMapAPI.RefreshMenuToggles) end
end

function RouteMap:PaintButton()
    if not button then return end
    local on = Nav:Get("map")
    button.icon:SetDesaturated(not on)
    button.icon:SetAlpha(on and 1 or 0.6)
end

function RouteMap:Button(worldMap)
    local wanted = Nav:Get("routeMapButton")
    if button then
        button:SetShown(wanted)
        self:PaintButton()
        return
    end
    if not wanted then return end
    local parent = worldMap.ScrollContainer or worldMap
    button = CreateFrame("Button", nil, parent)
    button:SetSize(32, 32)
    button:SetFrameStrata("HIGH")
    button:SetFrameLevel(parent:GetFrameLevel() + 500)
    button:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 10, 10)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetSize(26, 26)
    back:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.icon:SetSize(19, 19)
    button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then NS.RouteList:Toggle() else toggle() end
    end)
    button:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText("Trailwise - " .. T("Ruta de misiones", "Quest route"))
        GameTooltip:AddLine(T("Clic: mostrar u ocultar la ruta en el mapa", "Click: show or hide the route on the map"), 0.6, 0.6, 0.6)
        GameTooltip:AddLine(T("Clic derecho: lista de paradas", "Right-click: list of stops"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self:PaintButton()
end

function RouteMap:Enable()
    active = true
    listen()
    if not driver then
        driver = CreateFrame("Frame", nil, UIParent)
        local waited = 0
        driver:SetScript("OnUpdate", function(_, elapsed)
            pulse(elapsed)
            shimmer(elapsed)
            waited = waited + elapsed
            if waited < CHECK_SECONDS then return end
            waited = 0
            check()
        end)
        local api = _G.OpenMapAPI
        if type(api) == "table" and type(api.RegisterMenuToggle) == "function" then
            pcall(api.RegisterMenuToggle, "Trailwise", {
                id = "route", label = T("Ruta de misiones", "Quest route"), icon = "Interface\\Icons\\INV_Misc_Map_01", section = "Trailwise",
                get = function() return active and Nav:Get("map") == true end,
                set = function(value) if active and value ~= Nav:Get("map") then toggle() end end,
                onRightClick = function() if active then NS.RouteList:Toggle() end end,
                rightClickTip = T("Lista de paradas", "List of stops"),
            })
        end
    end
    driver:Show()
end

function RouteMap:Disable()
    active, signature = false, nil
    if driver then driver:Hide() end
    ringStop = nil
    if ring then ring:Hide() end
    if layer then layer:Hide() end
    if button then button:Hide() end
end
