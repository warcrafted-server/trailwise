local _, NS = ...

-- El camino pendiente sobre el minimapa.
local Mini = {}
NS.Mini = Mini

local Nav = _G.Trailwise
local Line = NS.Line
local sqrt, abs, max, min, sin, cos = math.sqrt, math.abs, math.max, math.min, math.sin, math.cos
local EDGE = 3
local RADIUS = 7        -- de las curvas
local GAP = 9           -- el camino se queda a esta distancia de una parada, para que se vea lo que hay en ella

local layer
local lines, used, wait = {}, 0, 0
local dots, shownDots = {}, 0
local X, Y, CX, CY = {}, {}, {}, {}      -- el tramo que se está dibujando, y ya redondeado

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

local function line(x1, y1, x2, y2, width, alpha, later)
    used = used + 1
    lines[used] = lines[used] or Line.New(layer)
    Line.Draw(lines[used], layer, "CENTER", x1, y1, x2, y2, width, 2.5, Line.GOLD, alpha, later)
end

-- Parada: la actual en dorado y las siguientes más apagadas.
local function mark(index, x, y)
    local dot = dots[index]
    if not dot then
        dot = CreateFrame("Frame", nil, layer)
        dot:SetSize(index == 1 and 18 or 14, index == 1 and 18 or 14)
        local art = dot:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints()
        Line.Pin(art, index == 1)
        dots[index] = dot
    end
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", layer, "CENTER", x, y)
    dot:Show()
end

-- Lo que marca la ruta bajo el cursor: { stop, at }, con el punto de la parada al que se señala.
local REACH = 14        -- píxeles
function Mini:Under(x, y)
    local me = Nav:Here()
    local _, plan = NS.Route:GetCurrent()
    local half = Minimap:GetWidth() / 2
    if not me or not plan or x * x + y * y > half * half * 2 then return {} end
    local scale = half / C_Minimap.GetViewRadius()
    local turn = GetCVar("rotateMinimap") == "1" and GetPlayerFacing() or 0
    if NS.Secret(turn) then return {} end
    local c, s = cos(turn), sin(turn)
    local north, west = me.x + (x * s + y * c) / scale, me.y - (x * c - y * s) / scale
    local found = {}
    for _, stop in ipairs(plan.route) do
        local best, near
        for _, points in ipairs({ { stop.point }, stop.spawns or {} }) do
            for _, point in ipairs(points) do
                local far = point.instance == me.map and sqrt((point.wy - north) ^ 2 + (point.wx - west) ^ 2)
                if far and (not near or far < near) then best, near = point, far end
            end
        end
        if best and (near <= REACH / scale or stop.zone and stop.point.instance == me.map and NS.Plan.Depth(stop.zone, north, west) >= 0) then
            found[#found + 1] = { stop = stop, at = best }
        end
    end
    return found
end

-- Con el evento general del ratón vale también si el icono de otro addon está encima.
local clicks = CreateFrame("Frame")
pcall(clicks.RegisterEvent, clicks, "GLOBAL_MOUSE_UP")
clicks:SetScript("OnEvent", function(_, _, mouse)
    if mouse ~= "RightButton" or not Nav:Get("minimap") or not NS.Route:Active() or not Minimap:IsVisible() or not Minimap:IsMouseOver() then return end
    local scale = Minimap:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local centerX, centerY = Minimap:GetCenter()
    local spots = Mini:Under(x / scale - centerX, y / scale - centerY)
    -- Un momento después, para quedar por encima del menú que abra el propio minimapa.
    if spots[1] then C_Timer.After(0, function() NS.Button:StopMenu(Minimap, spots) end) end
end)

local function finish(from)
    for index = from + 1, #lines do
        Line.Hide(lines[index])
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
    Line.Look("minimap")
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
    local function outline(poly, later)
        local ax, ay = spot(poly[#poly])
        for _, p in ipairs(poly) do
            local bx, by = spot(p)
            local x1, y1, x2, y2 = Mini.Clip(ax, ay, bx, by, r, square)
            if x1 then line(x1, y1, x2, y2, 1.5, 0.6, later) end
            ax, ay = bx, by
        end
    end
    -- Dibuja un tramo a continuación del anterior. «gap»: lo que se separa del principio; «known»: el juego ya marca esa parada;
    -- «later»: no es el que toca seguir.
    local function follow(list, from, zoned, gap, known, later)
        local count = 1
        X[1], Y[1] = px, py
        for i = from, #list do
            if list[i].fly then left = true break end
            count = count + 1
            X[count], Y[count] = spot(list[i])
            -- Muy fuera ya no vuelve a verse nada que ayude.
            if X[count] * X[count] + Y[count] * Y[count] > r * r * 9 then left = true break end
        end
        px, py = X[count], Y[count]
        local first, last = Line.Trim(CX, CY, Line.Curve(X, Y, count, RADIUS, CX, CY), gap, (left or zoned) and 0 or GAP)
        for i = first + 1, last do
            local x1, y1, x2, y2 = Mini.Clip(CX[i - 1], CY[i - 1], CX[i], CY[i], r, square)
            if x1 then line(x1, y1, x2, y2, Nav:Get("minimapWidth"), nil, later) end
        end
        if left or zoned or known then return end
        if square and max(abs(px), abs(py)) < r or not square and px * px + py * py < r * r then
            shownDots = shownDots + 1
            mark(shownDots, px, py)
        end
    end
    if zone then outline(zone) end
    if points then follow(points, at, zone, 0, Nav:Known()) end
    local tail, goal = Nav:Tail()
    local from = goal
    for _, stop in ipairs(tail) do
        if left then break end
        local leg = Nav:Between(from.map or me.map, from.x or from[1], from.y or from[2], stop[1], stop[2], true)
        if not leg then break end
        local list = Nav:Cut(leg.points, from == goal and zone or from.zone, stop.zone)
        if stop.zone then outline(stop.zone, true) end
        if list[1] then
            px, py = spot(list[1])
            follow(list, 2, stop.zone, (from == goal and zone or from.zone) and 0 or GAP, stop.known, true)
        end
        from = stop
    end
    finish(used)
    for index = shownDots + 1, #dots do dots[index]:Hide() end
    if not layer:IsShown() then layer:Show() end
end
