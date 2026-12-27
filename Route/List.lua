local _, NS = ...

-- Ventana con todas las paradas de la ruta: se reordenan arrastrando, se quitan y se abren en el mapa.
local List = {}
NS.RouteList = List

local Route, Plan, T = NS.Route, NS.Plan, NS.T
local WIDTH, HEIGHT, ROW = 440, 540, 38
local NAME, OPENER, RESET = "TrailwiseRouteList", "TrailwiseRouteOpener", "TRAILWISE_ROUTE_RESET"
local ICONS = {
    turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
    objective = "Interface\\GossipFrame\\AvailableQuestIcon",
    point = "Interface\\Minimap\\Tracking\\None",
}

local window, scroll, body, summary, reorder, recover, ghost, empty
local rows, shown = {}, {}      -- filas creadas y paradas que enseñan
local drag, opener, openerRow

local function cursorY()
    local _, y = GetCursorPosition()
    return y / scroll:GetEffectiveScale()
end

-- El texto de la misión solo se abre bien si el clic en su título lo da el juego: un botón seguro encima de la
-- fila señalada pulsa el título del registro. En combate no se puede mover, así que se aparta.
local function parkOpener()
    openerRow = nil
    if not opener or InCombatLockdown() then return end
    opener:ClearAllPoints()
    opener:SetSize(1, 1)
    opener:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", -200, -200)
end

local function questTitle(questId)
    if type(QuestLogQuests_GetQuestButton) == "function" and (not QuestMapFrame or QuestMapFrame:IsShown()) then
        local ok, title = pcall(QuestLogQuests_GetQuestButton, questId)
        if ok and title then return title end
    end
    -- Con el panel cerrado o la zona plegada no hay título; el seguimiento del juego también abre la misión.
    if type(IsModifiedClick) == "function" and IsModifiedClick("QUESTWATCHTOGGLE") then return end
    local ok, header = pcall(function()
        local block = QuestObjectiveTracker and QuestObjectiveTracker:GetExistingBlock(questId)
        return block and block.HeaderButton
    end)
    return ok and header or nil
end

local function placeOpener(row)
    if not opener or InCombatLockdown() or drag then return end
    openerRow = row
    opener:ClearAllPoints()
    opener:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    opener:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -30, 0)
    -- Por encima de la ventana aunque esta suba de nivel al pulsarla.
    opener:SetFrameStrata("DIALOG")
    opener:SetFrameLevel(50)
end

local function paint(row, stop, index)
    local out = stop.out
    row.data, row.index = stop, index
    row.stripe:SetShown(index % 2 == 0)
    row.number:SetText(out and "" or stop.number or index)
    row.icon:SetTexture(ICONS[stop.kind] or ICONS.objective)
    row.icon:SetDesaturated(out == true)
    row.remove:SetShown(not out or stop.reason == "ignored" or stop.reason == "skipped")
    row.remove:SetNormalTexture(out and "Interface\\PaperDollInfoFrame\\UI-GearManager-Undo" or "Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    row.name:SetText(out and Route.Describe(stop) or Route.Name(stop))
    if out then row.name:SetTextColor(0.55, 0.55, 0.55) elseif (stop.number or index) == 1 then row.name:SetTextColor(1, 0.82, 0) else row.name:SetTextColor(1, 1, 1) end
    row.quest:SetText(out and stop.text or Route.Describe(stop))
    row.distance:SetText(not out and stop.away or "")
    row:SetAlpha(drag and drag.stop == stop and row ~= ghost and 0.2 or 1)
end

local createRow

local function fill(stops)
    shown = stops
    for index, stop in ipairs(stops) do
        local row = rows[index]
        if not row then
            row = createRow(body)
            row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(index - 1) * ROW)
            row:SetPoint("RIGHT", body, "RIGHT", 0, 0)
            rows[index] = row
        end
        paint(row, stop, index)
        row:Show()
    end
    for index = #stops + 1, #rows do
        rows[index].data = nil
        rows[index]:Hide()
    end
    body:SetHeight(math.max(1, #stops * ROW))
end

-- La fila cogida va pegada al cursor y las demás le abren hueco: la lista enseña el orden que quedaría.
local function preview(target)
    local order = {}
    for index, stop in ipairs(drag.route) do
        if index ~= drag.from then order[#order + 1] = stop end
    end
    table.insert(order, target, drag.stop)
    for _, stop in ipairs(drag.out) do order[#order + 1] = stop end
    drag.target = target
    fill(order)
end

local function followCursor(elapsed)
    local y = cursorY()
    local top, bottom = scroll:GetTop(), scroll:GetBottom()
    if not top or not bottom then return end
    local middle = math.max(bottom + ROW / 2, math.min(top - ROW / 2, y + drag.offset))
    ghost:ClearAllPoints()
    ghost:SetPoint("LEFT", scroll, "BOTTOMLEFT", 4, middle - bottom)
    ghost:SetPoint("RIGHT", scroll, "BOTTOMRIGHT", -4, middle - bottom)
    -- En los bordes la lista avanza sola.
    local pull = y > top - 12 and -1 or y < bottom + 12 and 1 or 0
    if pull ~= 0 then
        local limit = math.max(0, #shown * ROW - (top - bottom))
        scroll:SetVerticalScroll(math.max(0, math.min(limit, scroll:GetVerticalScroll() + pull * elapsed * 320)))
    end
    local target = math.floor((top + scroll:GetVerticalScroll() - middle) / ROW) + 1
    target = math.max(1, math.min(#drag.route, target))
    if target ~= drag.target then preview(target) end
end

local function startDrag(row)
    if not row.data or not row.index or row.data.out then return end
    local _, plan = Route:GetCurrent()
    drag = { stop = row.data, from = row.index, target = row.index, route = {}, out = plan and plan.out or {}, offset = 0 }
    for index, stop in ipairs(plan and plan.route or {}) do drag.route[index] = stop end
    if drag.route[drag.from] ~= drag.stop then drag = nil return end
    if row:GetTop() then drag.offset = (row:GetTop() + row:GetBottom()) / 2 - cursorY() end
    paint(ghost, drag.stop, drag.from)
    ghost:Show()
    GameTooltip:Hide()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_ICON_PICKUP or 837)
    fill(shown)
end

local function stopDrag()
    if not drag then return end
    local moved = drag
    drag = nil
    ghost:Hide()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_ICON_DROP or 838)
    if moved.target ~= moved.from then
        -- La ruta puede haberse recalculado mientras se arrastraba.
        local _, plan = Route:GetCurrent()
        for index, stop in ipairs(plan and plan.route or {}) do
            if stop.id == moved.stop.id then Route:Move(index, moved.target) break end
        end
    end
    List:Refresh()
end

-- El juego puede dar por soltada la fila al avanzar la lista: manda el botón del ratón.
local function dropped() if not IsMouseButtonDown("LeftButton") then stopDrag() end end

local function rowClick(row, mouse)
    local stop = row and row.data
    if not stop then return end
    if mouse == "RightButton" then
        if row.index > 1 and not stop.out then Route:Move(row.index, 1) end
    elseif InCombatLockdown() then
        UIErrorsFrame:AddMessage(T("En combate no se puede abrir el registro de misiones", "The quest log cannot be opened in combat"), 1, 0.1, 0.1)
    else
        Route:ShowOnMap(stop)
        if stop.questId then C_Timer.After(0.1, function() Route.EnsureDetails(stop.questId) end) end
    end
end

-- La lista se rehace sola con el ratón quieto encima, y entonces la fila no vuelve a avisar de que está señalada.
local function seekRow()
    if not opener or InCombatLockdown() or not scroll:IsMouseOver() then return end
    if openerRow and openerRow:IsVisible() and openerRow:IsMouseOver() then return end
    for _, row in ipairs(rows) do
        if row.data and row:IsVisible() and row:IsMouseOver() and not row.remove:IsMouseOver() then return placeOpener(row) end
    end
end

local function buildOpener()
    if opener or InCombatLockdown() then return end
    local ok, button = pcall(CreateFrame, "Button", OPENER, UIParent, "SecureActionButtonTemplate")
    if not ok or not button then return end
    opener = button
    opener:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    opener:RegisterForDrag("LeftButton")
    opener:SetAttribute("useOnKeyDown", false)
    -- La fila de debajo sigue recibiendo el ratón: conserva su brillo y su tooltip.
    if opener.SetPropagateMouseMotion then opener:SetPropagateMouseMotion(true) end
    opener:SetScript("PreClick", function(self, mouse)
        if InCombatLockdown() then return end
        self:SetAttribute("type", nil)
        self:SetAttribute("clickbutton", nil)
        local stop = openerRow and openerRow.data
        rowClick(openerRow, mouse)
        if mouse ~= "LeftButton" or not stop or not stop.questId then return end
        local title = questTitle(stop.questId)
        -- Zona plegada en el registro: se despliega y el siguiente clic ya encuentra la misión.
        if not title then return Route.ExpandQuest(stop.questId) end
        self:SetAttribute("clickbutton", title)
        self:SetAttribute("type", "click")
    end)
    opener:SetScript("OnDragStart", function()
        local row = openerRow
        parkOpener()
        if row then startDrag(row) end
    end)
    opener:SetScript("OnDragStop", dropped)
    opener:SetScript("OnUpdate", function()
        if openerRow and not (openerRow:IsVisible() and openerRow:IsMouseOver() and scroll:IsMouseOver()) then parkOpener() end
    end)
    opener:RegisterEvent("PLAYER_REGEN_DISABLED")
    opener:RegisterEvent("PLAYER_REGEN_ENABLED")
    opener:SetScript("OnEvent", parkOpener)
    if type(RegisterStateDriver) == "function" then RegisterStateDriver(opener, "visibility", "[combat] hide; show") end
    parkOpener()
end

function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:RegisterForDrag("LeftButton")
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(1, 0.9, 0.7, 0.05)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.number = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.number:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.number:SetWidth(24)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", row.number, "RIGHT", 4, 0)
    row.remove = CreateFrame("Button", nil, row)
    row.remove:SetSize(18, 18)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.remove:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.remove:SetScript("OnClick", function()
        if not row.data then return end
        if row.data.out then Route:Bring(row.data) else Route:Drop(row.data) end
    end)
    row.remove:SetScript("OnEnter", function(self)
        local stop = row.data
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(stop and stop.out and T("Volver a ponerla en la ruta", "Put it back on the route")
            or stop and stop.kind == "point" and T("Quitar el punto", "Remove the waypoint") or T("Ignorar la misión", "Ignore the quest"))
        GameTooltip:Show()
    end)
    row.remove:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.distance = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.distance:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.distance:SetWidth(62)
    row.distance:SetJustifyH("RIGHT")
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 60, -5)
    row.name:SetPoint("RIGHT", row.distance, "LEFT", -6, 0)
    row.quest = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.quest:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.quest:SetPoint("RIGHT", row.distance, "LEFT", -6, 0)
    for _, label in ipairs({ row.name, row.quest }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
    end
    row:SetScript("OnDragStart", startDrag)
    row:SetScript("OnDragStop", dropped)
    row:SetScript("OnClick", rowClick)
    row:SetScript("OnEnter", function(self)
        local stop = self.data
        if drag or not stop then return end
        placeOpener(self)
        if not stop.out then NS.RouteMap:Light(stop.questId) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Route.Name(stop))
        GameTooltip:AddLine(Route.Describe(stop), 1, 1, 1)
        if stop.out then GameTooltip:AddLine(stop.text, 1, 0.5, 0.25) end
        GameTooltip:AddLine(stop.questId and T("Clic: abrir la misión y verla en el mapa", "Click: open the quest and see it on the map")
            or T("Clic: verlo en el mapa", "Click: see it on the map"), 0.6, 0.6, 0.6)
        if not stop.out then
            if self.index > 1 then GameTooltip:AddLine(T("Clic derecho: ir aquí primero", "Right-click: go here first"), 0.6, 0.6, 0.6) end
            GameTooltip:AddLine(T("Arrastrar: cambiar el orden", "Drag: change the order"), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        NS.RouteMap:Light()
        GameTooltip:Hide()
    end)
    return row
end

local function confirmReset()
    StaticPopupDialogs[RESET] = StaticPopupDialogs[RESET] or {
        text = T("¿Empezar la ruta de cero? Vuelven todas las misiones saltadas e ignoradas, y se quitan los puntos que hayas marcado y el orden a mano.",
            "Start the route from scratch? Every skipped and ignored quest comes back, and your waypoints and your own order are removed."),
        button1 = YES, button2 = NO, OnAccept = function() Route:Reset() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopup_Show(RESET)
end

local function build()
    window = CreateFrame("Frame", NAME, UIParent, "ButtonFrameTemplate")
    window:Hide()
    window:SetSize(WIDTH, HEIGHT)
    local place = Route.Store().window
    if place then window:SetPoint(place[1], UIParent, place[2], place[3], place[4]) else window:SetPoint("CENTER") end
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        Route.Store().window = { point, relative, x, y }
    end)
    if window.SetTitle then window:SetTitle("Trailwise - " .. T("Ruta de misiones", "Quest route")) end
    if _G.ButtonFrameTemplate_HidePortrait then _G.ButtonFrameTemplate_HidePortrait(window) end
    if _G.ButtonFrameTemplate_HideButtonBar then _G.ButtonFrameTemplate_HideButtonBar(window) end
    if _G.ButtonFrameTemplate_HideAttic then _G.ButtonFrameTemplate_HideAttic(window) end
    table.insert(UISpecialFrames, NAME)

    local inset = window.Inset or window
    summary = inset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summary:SetPoint("TOPLEFT", inset, "TOPLEFT", 10, -10)
    scroll = CreateFrame("ScrollFrame", nil, inset, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, -28)
    scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -26, 36)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(WIDTH - 44, 1)
    scroll:SetScrollChild(body)
    empty = scroll:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER")

    ghost = createRow(window)
    ghost:EnableMouse(false)
    ghost:SetFrameStrata("DIALOG")
    local back = ghost:CreateTexture(nil, "BACKGROUND", nil, -1)
    back:SetAllPoints()
    back:SetColorTexture(0.16, 0.11, 0.05, 0.96)
    for _, edge in ipairs({ "TOP", "BOTTOM" }) do
        local line = ghost:CreateTexture(nil, "OVERLAY")
        line:SetPoint(edge .. "LEFT")
        line:SetPoint(edge .. "RIGHT")
        line:SetHeight(1)
        line:SetColorTexture(1, 0.82, 0, 0.8)
    end
    ghost:Hide()

    local last
    local function button(text, tip, click)
        local one = CreateFrame("Button", nil, inset, "UIPanelButtonTemplate")
        one:SetSize(102, 22)
        if last then one:SetPoint("LEFT", last, "RIGHT", 3, 0) else one:SetPoint("BOTTOMLEFT", inset, "BOTTOMLEFT", 6, 7) end
        one:SetText(text)
        one:SetScript("OnClick", click)
        one:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        one:SetScript("OnLeave", function() GameTooltip:Hide() end)
        last = one
        return one
    end
    reorder = button(T("Reordenar", "Sort again"), T("Vuelve al recorrido más corto desde donde estás.", "Goes back to the shortest way from where you are."),
        function() Route:Reorder() end)
    recover = button(T("Recuperar", "Bring back"), T("Vuelven a la ruta las misiones que saltaste o ignoraste.", "The quests you skipped or ignored go back on the route."),
        function() Route:Restore() end)
    button(T("Restablecer", "Reset"), T("Empieza la ruta de cero.", "Starts the route from scratch."), confirmReset)
    button(T("Opciones", "Options"), T("Qué misiones entran, la barra, la flecha y los mapas.", "Which quests go in, the bar, the arrow and the maps."),
        function() NS.Panel:Open() end)

    window:SetScript("OnHide", function()
        drag = nil
        ghost:Hide()
        parkOpener()
    end)
    window:SetScript("OnUpdate", function(_, elapsed)
        if drag and not IsMouseButtonDown("LeftButton") then stopDrag() end
        if drag then followCursor(elapsed) else seekRow() end
    end)
end

function List:Refresh()
    if not window or not window:IsShown() or drag then return end
    local _, plan = Route:GetCurrent()
    local route, out = plan and plan.route or {}, plan and plan.out or {}
    local previous = Plan.Player()
    for _, stop in ipairs(route) do
        stop.away = Route.Far(previous, stop.point)
        previous = stop.point
    end
    local parts = { #route == 1 and T("1 parada", "1 stop") or string.format(T("%d paradas", "%d stops"), #route) }
    if #route > 0 then parts[#parts + 1] = NS.Arrow.Distance(Route:Length()) end
    if #out > 0 then parts[#parts + 1] = string.format(T("%d fuera de la ruta", "%d off the route"), #out) end
    if Route:IsManual() then parts[#parts + 1] = T("orden a mano", "your own order") end
    summary:SetText(table.concat(parts, " · "))
    empty:SetText(#route + #out == 0 and (Route.problem or T("Nada pendiente cerca", "Nothing to do nearby")) or "")
    reorder:SetEnabled(#route > 1)
    local hidden = Route:HiddenCount()
    recover:SetText(T("Recuperar", "Bring back") .. (hidden > 0 and " (" .. hidden .. ")" or ""))
    recover:SetEnabled(hidden > 0)
    local list = {}
    for _, stop in ipairs(route) do list[#list + 1] = stop end
    for _, stop in ipairs(out) do list[#list + 1] = stop end
    fill(list)
end

function List:Toggle()
    if not window then build() end
    buildOpener()
    if window:IsShown() then return window:Hide() end
    window:Show()
    self:Refresh()
end

function List:Hide() if window then window:Hide() end end
