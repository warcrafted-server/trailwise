local _, NS = ...

-- La barra de la ruta de misiones: la parada de ahora; al pasar el ratón, las siguientes; al hacer clic, la lista entera.
local Bar = {}
NS.RouteBar = Bar

local Nav = _G.Trailwise
local Route, Plan, T = NS.Route, NS.Plan, NS.T
local WIDTH, HEIGHT, FADE = 320, 44, 24
local frame

-- El fondo es el de la cabecera del medidor de daño del juego: devuelve su textura y la ventana de la que cuelga.
local function meterHeader()
    local function find(window, depth)
        local header = window.Header
        if type(header) == "table" and header.GetAtlas and header:GetAtlas() then return header, window end
        for _, region in ipairs({ window:GetRegions() }) do
            local atlas = region.GetAtlas and region:GetAtlas()
            if type(atlas) == "string" and atlas:lower():find("header", 1, true) then return region, window end
        end
        if depth == 0 or not window.GetChildren then return end
        for _, child in ipairs({ window:GetChildren() }) do
            local texture, owner = find(child, depth - 1)
            if texture then return texture, owner end
        end
    end
    for _, name in ipairs({ "DamageMeterSessionWindow1", "DamageMeterSessionWindow2", "DamageMeter" }) do
        local window = _G[name]
        if type(window) == "table" and window.GetRegions then
            local ok, texture, owner = pcall(find, window, 3)
            if ok and texture then return texture, owner end
        end
    end
end

local function gradient(texture, axis, color, from, to)
    texture:SetColorTexture(1, 1, 1, 1)
    if texture.SetGradient and _G.CreateColor then
        texture:SetGradient(axis, CreateColor(color[1], color[2], color[3], from), CreateColor(color[1], color[2], color[3], to))
    else
        texture:SetColorTexture(color[1], color[2], color[3], from == to and from or math.max(from, to) / 2)
    end
end

-- La misma cabecera, medida en pantalla, por si el medidor no está cargado.
local function measured(back)
    local parts = CreateFrame("Frame", nil, back)
    parts:SetAllPoints()
    parts:SetFrameLevel(back:GetFrameLevel())
    local function strip(layer, color, alpha, height, edge)
        for _, side in ipairs({ "LEFT", "MIDDLE", "RIGHT" }) do
            local part = parts:CreateTexture(nil, "BACKGROUND", nil, layer)
            part:SetPoint(edge .. "LEFT", parts, edge .. (side == "RIGHT" and "RIGHT" or "LEFT"), side == "LEFT" and 0 or side == "RIGHT" and -FADE or FADE, 0)
            if side == "MIDDLE" then part:SetPoint(edge .. "RIGHT", parts, edge .. "RIGHT", -FADE, 0) else part:SetWidth(FADE) end
            part:SetHeight(height)
            gradient(part, "HORIZONTAL", color, side == "LEFT" and 0 or alpha, side == "RIGHT" and 0 or alpha)
        end
    end
    strip(0, { 0, 0, 0 }, 0.48, HEIGHT, "TOP")
    strip(2, { 0.72, 0.58, 0 }, 0.45, 1, "TOP")
    strip(2, { 0.72, 0.58, 0 }, 0.92, 1, "BOTTOM")
    local glow = parts:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("BOTTOMLEFT", parts, "BOTTOMLEFT", FADE / 2, 1)
    glow:SetPoint("TOPRIGHT", parts, "RIGHT", -FADE / 2, 0)
    gradient(glow, "VERTICAL", { 0.42, 0.28, 0.06 }, 0.5, 0)
    return parts
end

-- Se repite en cada cambio hasta encontrar la cabecera: el juego puede cargar el medidor después, o tenerlo desvanecido.
function Bar:Paint()
    local back = frame and frame.back
    if not frame then return end
    if not back then
        back = CreateFrame("Frame", nil, frame)
        frame.back = back
        back:SetAllPoints()
        back:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    end
    if back.native then return end
    local source, window = meterHeader()
    local parent = UIParent:GetEffectiveAlpha()
    local alpha = source and source:GetAlpha() * window:GetEffectiveAlpha() / (parent > 0 and parent or 1) or 0
    if alpha < 0.05 then
        back.parts = back.parts or measured(back)
        return
    end
    -- Se dibuja a su altura y se escala entera: estirada, el juego repite el centro de la textura.
    local natural = tonumber(source:GetHeight()) or 0
    natural = natural >= 16 and natural <= 64 and natural or 32
    back.native = CreateFrame("Frame", nil, back)
    back.native:SetPoint("CENTER")
    back.native:SetFrameLevel(back:GetFrameLevel())
    back.native:SetScale(HEIGHT / natural)
    back.native:SetSize(WIDTH * natural / HEIGHT, natural)
    local texture = back.native:CreateTexture(nil, "BACKGROUND")
    texture:SetAtlas(source:GetAtlas())
    -- El atlas trae repetición propia: sin quitarla, el degradado sale dos veces.
    if texture.ClearTextureSlice then texture:ClearTextureSlice() end
    if texture.SetVertTile then texture:SetVertTile(false) end
    if texture.SetHorizTile then texture:SetHorizTile(false) end
    texture:SetVertexColor(source:GetVertexColor())
    texture:SetAlpha(math.min(1, alpha))
    texture:SetAllPoints(back.native)
    if back.parts then back.parts:Hide() end
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Trailwise - " .. T("Ruta de misiones", "Quest route"))
    local _, plan = Route:GetCurrent()
    local previous, preview = Plan.Player(), Nav:Get("routePreview")
    for index, stop in ipairs(plan and plan.route or {}) do
        if index > preview then
            GameTooltip:AddLine(string.format(T("… y %d más", "… and %d more"), #plan.route - preview), 0.6, 0.6, 0.6)
            break
        end
        GameTooltip:AddDoubleLine(stop.number .. ". " .. Route.Name(stop), Route.Far(previous, stop.point), 1, 1, 1, 0.8, 0.8, 0.8)
        previous = stop.point
    end
    if Nav:Get("flights") then
        local flights = Nav:Flights()
        GameTooltip:AddLine(flights > 0 and T("Vuelos conocidos: ", "Known flights: ") .. flights
            or T("Habla con un maestro de vuelo para contar con sus vuelos", "Talk to a flight master to use the flights"), 0.45, 0.8, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(T("Clic: ver y ordenar todas las paradas", "Click: see and sort every stop"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(T("Clic derecho: menú y opciones", "Right-click: menu and options"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(T("Ctrl+arrastrar: mover", "Ctrl+drag: move"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function button(art, tip, onClick)
    local control = CreateFrame("Button", nil, frame)
    control:SetSize(22, 22)
    control:SetNormalTexture(art .. "-Up")
    control:SetPushedTexture(art .. "-Down")
    control:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    control:SetScript("OnClick", onClick)
    control:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(tip)
        GameTooltip:Show()
    end)
    control:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return control
end

local function build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(5)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local position = Route.Store().position
    if position then
        frame:SetPoint(position[1], UIParent, position[2], position[3], position[4])
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
    frame:SetScript("OnDragStart", function(self) if IsControlKeyDown() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint(1)
        Route.Store().position = { point, relative, x, y }
    end)
    frame:SetScript("OnMouseUp", function(self, mouse)
        if IsControlKeyDown() then return end
        if mouse == "RightButton" then NS.Button:Menu(self) else NS.RouteList:Toggle() end
    end)
    frame:SetScript("OnEnter", tooltip)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 26, -8)
    frame.title:SetPoint("RIGHT", frame, "RIGHT", -100, 0)
    frame.detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.detail:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -3)
    frame.detail:SetPoint("RIGHT", frame, "RIGHT", -100, 0)
    for _, label in ipairs({ frame.title, frame.detail }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
    end

    -- El juego ya sabe pintarlos: páginas del libro de hechizos y el «pasar» del reparto de botín.
    frame.ignore = button("Interface\\Buttons\\UI-GroupLoot-Pass", T("Ignorar misión: la quita de la ruta", "Ignore quest: takes it off the route"),
        function() Route:Drop() end)
    frame.ignore:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
    frame.skip = button("Interface\\Buttons\\UI-SpellbookIcon-NextPage", T("Saltar: pasa a la siguiente parada", "Skip: go to the next stop"),
        function() Route:Skip() end)
    frame.skip:SetPoint("RIGHT", frame.ignore, "LEFT", -3, 0)
    frame.skip:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled")
    frame.last = button("Interface\\Buttons\\UI-SpellbookIcon-PrevPage", T("Atrás: recupera la última saltada o ignorada", "Back: brings back the last one skipped or ignored"),
        function() Route:Back() end)
    frame.last:SetPoint("RIGHT", frame.skip, "LEFT", -3, 0)
    frame.last:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Disabled")
end

function Bar:Text(message)
    if not frame then return end
    local current, plan = Route:GetCurrent()
    if message or not current then
        local away, outside = plan and #plan.away or 0, plan and plan.outside or 0
        frame.title:SetText(message or T("Nada pendiente cerca", "Nothing to do nearby"))
        frame.detail:SetText(message and "" or outside > 0 and string.format(T("%d paradas fuera de esta zona", "%d stops outside this zone"), outside)
            or away > 0 and string.format(T("%d paradas en otro continente", "%d stops on another continent"), away) or "")
    else
        frame.title:SetText(Route.Name(current))
        local walk = not Nav:Inside() and Nav.owner == "route" and Nav:Remaining()
        local far = walk and NS.Arrow.Distance(walk) or Route.Far(Plan.Player(), current.point)
        frame.detail:SetText(string.format(T("%s%s · quedan %d", "%s%s · %d left"), far ~= "" and far .. " · " or "", Route.Describe(current), #plan.route))
    end
    frame.skip:SetEnabled(current ~= nil)
    frame.ignore:SetEnabled(current ~= nil)
    frame.last:SetEnabled(Route:CanGoBack())
end

function Bar:Apply()
    local shown = Route:Active() and Nav:Get("routeBar")
    if shown and not frame then build() end
    if not frame then return end
    if shown then self:Paint() end
    frame:SetScale(Nav:Get("routeScale") / 100)
    frame:SetShown(shown)
end
