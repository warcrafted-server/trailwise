local ADDON, NS = ...

-- Botón del minimapa: al hacer clic abre un menú con todo lo que se puede hacer sin saberse ningún comando.
local Button = {}
NS.Button = Button

local Nav = _G.Trailwise
local T = NS.T
local START = 205           -- ángulo de partida, en grados
local button

local function place()
    local angle = math.rad(NS.DB().buttonAngle or START)
    local radius = Minimap:GetWidth() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function drag()
    local scale = Minimap:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local centerX, centerY = Minimap:GetCenter()
    NS.DB().buttonAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX)) % 360
    place()
end

-- Lo que se puede hacer ahora mismo: { texto, qué hace }.
function Button:Items()
    local items = {}
    local route = NS.Route:Active()
    if route then
        items[1] = { T("Ruta de misiones", "Quest route"), function() NS.RouteList:Toggle() end }
        local stop = NS.Route:GetCurrent()
        if stop and stop.kind == "point" then
            items[2] = { T("Quitar el punto al que voy", "Remove the waypoint I am heading to"), function() NS.Route:Drop() end }
        elseif stop and stop.kind == "objective" and Nav:Get("places") then
            items[2] = { T("Aquí no está: ignorar este sitio", "It is not here: ignore this place"), function() NS.Route:IgnorePlace() end }
        end
    else
        items[1] = { T("Activar la ruta de misiones", "Turn on the quest route"), function() Nav:Set("route", true) end }
    end
    if Nav:Get("share") then
        local count = NS.Learn:Count()
        items[#items + 1] = { T("Compartir lo descubierto", "Share what you found") .. (count > 0 and " (" .. count .. ")" or ""), function() NS.Share:Link() end }
    end
    if NS.Points:Leading() and Nav.owner ~= "route" then
        items[#items + 1] = { T("Quitar el punto al que voy", "Remove the waypoint I am heading to"), function() NS.Points:Skip() end }
    end
    if #NS.Points:List() > 1 then
        items[#items + 1] = { T("Quitar todos los puntos", "Remove every waypoint"), function() NS.Points:Clear() end }
    end
    if route then
        items[#items + 1] = { T("Apagar la ruta de misiones", "Turn off the quest route"), function() Nav:Set("route", false) end }
    end
    items[#items + 1] = { T("Guía y lo que viene", "Guide and what's coming"), function() NS.OpenWeb("Trailwise", "trailwise") end }
    items[#items + 1] = { T("Opciones", "Options"), function() NS.Panel:Open() end }
    return items
end

-- Para quien ponga su propio icono: el menú y el botón que haya.
function Nav:OpenMenu(owner) Button:Menu(owner) end
function Nav:MinimapButton() return button end

function Button:Menu(owner)
    local menu = _G.MenuUtil
    if type(menu) ~= "table" or not menu.CreateContextMenu then return NS.Panel:Open() end
    GameTooltip:Hide()
    menu.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Trailwise")
        for _, item in ipairs(self:Items()) do root:CreateButton(item[1], item[2]) end
    end)
end

-- Lo que se puede hacer con lo que hay marcado en un sitio. spots: { parada, dónde } o paradas sueltas.
function Button:StopItems(spots)
    local items, quests, seen = {}, {}, {}
    local places, one = 0, nil
    for _, spot in ipairs(spots) do
        local stop = spot.stop or spot
        if stop.kind == "objective" then places, one = places + 1, stop end
    end
    for _, spot in ipairs(spots) do
        local stop = spot.stop or spot
        if stop.kind == "point" then
            items[#items + 1] = { T("Quitar este punto", "Remove this waypoint"), function() NS.Route:Drop(stop) end }
        elseif stop.kind == "objective" then
            items[#items + 1] = { T("Ignorar este sitio", "Ignore this place") .. (places > 1 and ": " .. stop.name or ""), function() NS.Route:IgnorePlace(stop, spot.at) end }
            local count = NS.Route:IgnoredPlaces(stop.id)
            if count > 0 then
                items[#items + 1] = { string.format(T("Recuperar sus sitios ignorados (%d)", "Bring back its ignored places (%d)"), count), function() NS.Route:RestorePlaces(stop.id) end }
            end
        end
        if stop.questId and not seen[stop.questId] then
            seen[stop.questId] = true
            quests[#quests + 1] = stop
        end
    end
    for _, stop in ipairs(quests) do
        items[#items + 1] = { T("Ignorar la misión", "Ignore the quest") .. (#quests > 1 and ": " .. stop.title or ""), function() NS.Route:Drop(stop) end }
    end
    return items, places == 1 and one or spots[1].stop or spots[1]
end

function Button:StopMenu(owner, spots)
    local menu = _G.MenuUtil
    if not spots[1] or not Nav:Get("places") or type(menu) ~= "table" or not menu.CreateContextMenu then return end
    GameTooltip:Hide()
    menu.CreateContextMenu(owner, function(_, root)
        local items, stop = self:StopItems(spots)
        root:CreateTitle(NS.Route.Name(stop))
        for _, item in ipairs(items) do root:CreateButton(item[1], item[2]) end
    end)
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Trailwise")
    GameTooltip:AddLine(T("Clic: ruta de misiones, compartir, guía y opciones.", "Click: quest route, sharing, guide and options."), 1, 1, 1, true)
    GameTooltip:AddLine(T("Alt+clic en el mapa del mundo: marcar adónde vas.", "Alt+click on the world map: set where you are going."), 1, 1, 1, true)
    GameTooltip:AddLine(T("Arrastrar: moverlo alrededor del minimapa.", "Drag: move it around the minimap."), 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function build()
    button = CreateFrame("Button", "TrailwiseMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetSize(20, 20)
    back:SetPoint("CENTER")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\MinimapIcon", nil, nil, "TRILINEAR")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(self) Button:Menu(self) end)
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnDragStart", function(self) GameTooltip:Hide() self:SetScript("OnUpdate", drag) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    place()
end

function Button:Apply()
    local shown = Nav:Get("button")
    if shown and not button then build() end
    if button then button:SetShown(shown) end
end
