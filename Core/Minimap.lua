local _, NS = ...

-- El camino pendiente sobre el minimapa.
local Mini = {}
NS.Mini = Mini

local Nav = _G.Trailwise
local sqrt, abs, max, min, sin, cos = math.sqrt, math.abs, math.max, math.min, math.sin, math.cos
local EDGE = 3

local layer
local lines, used, wait = {}, 0, 0
local dots, shownDots = {}, 0

-- Parte del segmento que cae dentro del círculo o del cuadrado de lado 2r centrado en el origen.
function Mini.Clip(x1, y1, x2, y2, r, square)
    local dx, dy = x2 - x1, y2 - y1
    local from, to = 0, 1
    if square then
        for axis = 1, 2 do
            local p, d = axis == 1 and x1 or y1, axis == 1 and dx or dy
            if d == 0 then
                if abs(p) > r then return end
            else
                local a, b = (-r - p) / d, (r - p) / d
                from, to = max(from, min(a, b)), min(to, max(a, b))
            end
        end
    else
        local a, b, c = dx * dx + dy * dy, x1 * dx + y1 * dy, x1 * x1 + y1 * y1 - r * r
        local root = b * b - a * c
        if a == 0 or root <= 0 then return end
        root = sqrt(root)
        from, to = max(0, (-b - root) / a), min(1, (-b + root) / a)
    end
    if from >= to then return end
    return x1 + dx * from, y1 + dy * from, x1 + dx * to, y1 + dy * to
end

local function line(x1, y1, x2, y2, width, alpha)
    used = used + 1
    local pair = lines[used]
    if not pair then
        pair = { layer:CreateLine(nil, "BACKGROUND"), layer:CreateLine(nil, "ARTWORK") }
        pair[1]:SetColorTexture(0.05, 0.03, 0.01, 0.7)
        pair[2]:SetColorTexture(1, 0.82, 0, 0.95)
        lines[used] = pair
    end
    pair[1]:SetAlpha(alpha or 1)
    pair[2]:SetAlpha(alpha or 1)
    for index, one in ipairs(pair) do
        one:SetThickness(index == 1 and width + 2 or width)
        one:SetStartPoint("CENTER", layer, x1, y1)
        one:SetEndPoint("CENTER", layer, x2, y2)
        one:Show()
    end
end

-- Parada: la actual en dorado y las siguientes más apagadas.
local function mark(index, x, y)
    local pair = dots[index]
    if not pair then
        pair = CreateFrame("Frame", nil, layer)
        pair:SetSize(11, 11)
        for part = 1, 2 do
            local t = pair:CreateTexture(nil, part == 1 and "BACKGROUND" or "ARTWORK")
            t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            t:SetPoint("CENTER", pair, "CENTER", 0, 0)
            t:SetSize(part == 1 and 11 or 8, part == 1 and 11 or 8)
            if part == 1 then t:SetVertexColor(0.08, 0.05, 0.02) elseif index == 1 then t:SetVertexColor(1, 0.82, 0) else t:SetVertexColor(0.85, 0.72, 0.5) end
        end
        dots[index] = pair
    end
    pair:ClearAllPoints()
    pair:SetPoint("CENTER", layer, "CENTER", x, y)
    pair:Show()
end

local function finish(from)
    for index = from + 1, #lines do
        lines[index][1]:Hide()
        lines[index][2]:Hide()
    end
end

local function hide()
    if layer and layer:IsShown() then layer:Hide() end
end

function Mini:Update(elapsed)
    wait = wait + elapsed
    if wait < 0.05 then return end
    wait = 0
    local points, at = Nav:Path()
    local me = Nav:Here()
    local zone = Nav:Zone()
    if not points and not zone or not me or not Nav:Get("minimap") or not Minimap:IsVisible() then return hide() end
    if not layer then
        layer = CreateFrame("Frame", nil, Minimap)
        layer:SetAllPoints(Minimap)
        layer:SetFrameLevel(Minimap:GetFrameLevel() + 4)
    end
    local half = Minimap:GetWidth() / 2
    local scale = half / C_Minimap.GetViewRadius()
    local turn = GetCVar("rotateMinimap") == "1" and GetPlayerFacing() or 0
    if NS.Secret(turn) then return end
    local c, s = cos(turn), sin(turn)
    local square = _G.GetMinimapShape and _G.GetMinimapShape() == "SQUARE"
    local r = half - EDGE
    local px, py = 0, 0
    local left = false
    used = 0
    shownDots = 0
    local function spot(p)
        local east, north = -(p[2] - me.y) * scale, (p[1] - me.x) * scale
        return east * c + north * s, north * c - east * s
    end
    -- Dónde se trabaja: el contorno, en vez de un camino hasta un punto cualquiera de dentro.
    local function outline(poly)
        local ax, ay = spot(poly[#poly])
        for _, p in ipairs(poly) do
            local bx, by = spot(p)
            local x1, y1, x2, y2 = Mini.Clip(ax, ay, bx, by, r, square)
            if x1 then line(x1, y1, x2, y2, 1.5, 0.6) end
            ax, ay = bx, by
        end
    end
    -- Dibuja un tramo a continuación del anterior y dice si sigue teniendo sentido continuar.
    local function follow(list, from, zoned)
        for i = from, #list do
            if list[i].fly then left = true return end
            local x, y = spot(list[i])
            local x1, y1, x2, y2 = Mini.Clip(px, py, x, y, r, square)
            if x1 then line(x1, y1, x2, y2, Nav:Get("minimapWidth")) end
            px, py = x, y
            -- Muy fuera ya no vuelve a verse nada que ayude.
            if x * x + y * y > r * r * 9 then left = true return end
        end
        if zoned then return end
        if square and max(abs(px), abs(py)) < r or not square and px * px + py * py < r * r then
            shownDots = shownDots + 1
            mark(shownDots, px, py)
        end
    end
    if zone then outline(zone) end
    if points then follow(points, at, zone) end
    local tail, goal = Nav:Tail()
    local from = goal
    for _, stop in ipairs(tail) do
        if left then break end
        local leg = Nav:Between(from.map or me.map, from.x or from[1], from.y or from[2], stop[1], stop[2], true)
        if not leg then break end
        local list = Nav:Cut(leg.points, from == goal and zone or from.zone, stop.zone)
        if stop.zone then outline(stop.zone) end
        if list[1] then
            px, py = spot(list[1])
            follow(list, 2, stop.zone)
        end
        from = stop
    end
    finish(used)
    for index = shownDots + 1, #dots do dots[index]:Hide() end
    if not layer:IsShown() then layer:Show() end
end
