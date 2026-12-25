local ADDON, NS = ...

-- Flecha en pantalla hacia el siguiente giro del camino.
local Arrow = {}
NS.Arrow = Arrow

local Nav = _G.Trailwise
local T = NS.T
local pi, atan2, floor, abs = math.pi, math.atan2, math.floor, math.abs
local CELLS, SHEET, CELL = 100, 1024, 102
local SMOOTH = 10

local frame, heading, shown, facing = nil, nil, nil, 0

local function savePlace(self)
    self:StopMovingOrSizing()
    local point, _, relative, x, y = self:GetPoint(1)
    NS.DB().arrowPlace = { point, relative, x, y }
end

local function build()
    frame = CreateFrame("Button", "TrailwiseArrow", UIParent)
    frame:SetSize(96, 96)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:RegisterForClicks("RightButtonUp")
    local place = NS.DB().arrowPlace
    if place then
        frame:SetPoint(place[1], UIParent, place[2], place[3], place[4])
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -190)
    end
    frame:SetScript("OnDragStart", function(self) if IsControlKeyDown() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", savePlace)
    frame:SetScript("OnClick", function() if NS.Points then NS.Points:Skip() end end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Nav.title or T("Destino", "Destination"))
        GameTooltip:AddLine(T("Ctrl+arrastrar: mover", "Ctrl+drag: move"), 0.6, 0.6, 0.6)
        if NS.Points and NS.Points:Leading() then GameTooltip:AddLine(T("Clic derecho: quitar este punto", "Right-click: remove this waypoint"), 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.art = frame:CreateTexture(nil, "ARTWORK")
    frame.art:SetAllPoints()
    frame.art:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Arrow")
    -- El interior va en su propia capa para teñirlo según la dirección sin tocar el marco dorado.
    frame.glow = frame:CreateTexture(nil, "OVERLAY")
    frame.glow:SetAllPoints()
    frame.glow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\ArrowGlow")
    -- Nombre, objetivo y distancia.
    frame.lines = {}
    for index, font in ipairs({ "GameFontNormal", "GameFontHighlight", "GameFontHighlightSmall" }) do
        local text = frame:CreateFontString(nil, "OVERLAY", font)
        text:SetWidth(300)
        if text.SetWordWrap then text:SetWordWrap(false) end
        frame.lines[index] = text
    end
    frame:Hide()
end

-- Las líneas vacías o apagadas no dejan hueco.
local function write(texts)
    local above
    for index, line in ipairs(frame.lines) do
        local text = texts[index] or ""
        line:SetText(text)
        line:ClearAllPoints()
        line:SetShown(text ~= "")
        if text ~= "" then
            if above then line:SetPoint("TOP", above, "BOTTOM", 0, -2) else line:SetPoint("TOP", frame, "BOTTOM", 0, 2) end
            above = line
        end
    end
end

local function distanceText(yards)
    if not Nav:Get("arrowMetric") then return string.format("%d yd", yards) end
    local meters = yards * 0.9144
    return meters >= 1000 and string.format("%.1f km", meters / 1000) or string.format("%d m", meters)
end

local function paint(angle)
    local index = floor(angle / (2 * pi) * CELLS + 0.5) % CELLS
    local off = abs((angle + pi) % (2 * pi) - pi) / pi
    if index ~= shown then
        shown = index
        local left, top = index % 10 * CELL, floor(index / 10) * CELL
        for _, part in ipairs({ frame.art, frame.glow }) do
            part:SetTexCoord(left / SHEET, (left + CELL) / SHEET, top / SHEET, (top + CELL) / SHEET)
        end
        frame.glow:SetVertexColor(math.min(1, 0.25 + off * 2), math.max(0.15, math.min(1, 1.35 - off * 1.2)), 0.2)
    end
end

function Arrow:Update(elapsed)
    local inside, casting = Nav:Inside(), Nav:Casting()
    local still = inside or casting
    local me = Nav:Here()
    local point = Nav:Get("arrow") and (still and { me.x, me.y } or Nav:Aim())
    if not point or not me then
        if frame and frame:IsShown() then frame:Hide() end
        heading = nil
        return
    end
    if not frame then
        build()
        self:Apply()
    end
    -- En la zona de trabajo, o con un hechizo por lanzar, no hay hacia dónde apuntar: solo se dice qué hay que hacer.
    if still ~= self.still then
        self.still, self.wait, heading = still, 1, nil
        frame.art:SetShown(not still)
        frame.glow:SetShown(not still)
    end
    -- Facing crece hacia la izquierda y puede venir oculto en combate: se conserva el último.
    local now = GetPlayerFacing()
    if not NS.Secret(now) and now then facing = now end
    local angle = (facing - atan2(point[2] - me.y, point[1] - me.x)) % (2 * pi)
    if heading then
        local step = (angle - heading + pi) % (2 * pi) - pi
        heading = (heading + step * math.min(1, elapsed * SMOOTH)) % (2 * pi)
    else
        heading = angle
    end
    paint(heading)
    self.wait = (self.wait or 1) + elapsed
    if self.wait > 0.2 then
        self.wait = 0
        local title, detail, flying = Nav:Label()
        local ahead, fall = nil, nil
        if not inside and not flying then ahead, fall = Nav:Drop() end
        if fall then
            detail, flying = ahead < 4 and T("Baja aquí: %s", "Drop down here: %s"):format(distanceText(fall))
                or T("Baja %s dentro de %s", "Drop %s in %s"):format(distanceText(fall), distanceText(ahead)), true
        end
        write({ Nav:Get("arrowText") and title or "", (Nav:Get("arrowGoal") or flying) and detail or "",
            Nav:Get("arrowDistance") and (inside and T("En la zona", "In the area") or casting and "" or distanceText(Nav:Walk() or 0)) or "" })
    end
    if not frame:IsShown() then frame:Show() end
end

function Arrow:Apply()
    if not frame then return end
    frame:SetScale(Nav:Get("arrowSize") / 100)
    frame:SetAlpha(Nav:Get("arrowAlpha") / 100)
    self.wait = 1
end
