local _, NS = ...

-- Camino y puntos marcados sobre el mapa del mundo, también en el mapa continuo de OpenMap.
-- Mientras guía la ruta de misiones, el camino y los puntos que son paradas suyas los dibuja Route/Map.lua.
local Map = {}
NS.Map = Map

local T = NS.T
local Nav = _G.Trailwise
local Line = NS.Line
local abs = math.abs
local EVERY = 0.1
local PIN, LINE, EDGE, RADIUS = 28, 4, 3, 9
local BEND = 4         -- los giros a menos yardas del anterior no se aprecian en el mapa

local layer
local lines, pins, signature, wait = {}, {}, nil, 0
local X, Y, CX, CY = {}, {}, {}, {}      -- el tramo que se está dibujando, y ya redondeado
local corners = {}      -- mapa = { continente, norte, oeste, norte de abajo, oeste de la derecha }, o false

local function openMap()
    local api = _G.OpenMapAPI
    if type(api) == "table" and type(api.IsStitched) == "function" and api.IsStitched() and api.CanvasFromWorldPos then return api end
end

-- Del mundo al mapa (0 a 1). Se calcula con dos esquinas y no con la función del juego porque esta no da
-- los puntos de fuera, que hacen falta para que la línea llegue hasta el borde.
function Map.Place(map, instance, north, west)
    local c = corners[map]
    if c == nil then
        local ok, a, from = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
        local good, _, to = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
        c = false
        if ok and good and a and from and to then
            local n, w = from:GetXY()
            local n2, w2 = to:GetXY()
            if n ~= n2 and w ~= w2 then c = { a, n, w, n2, w2 } end
        end
        corners[map] = c
    end
    if not c or c[1] ~= instance then return end
    return (west - c[3]) / (c[5] - c[3]), (north - c[2]) / (c[4] - c[2])
end

local function pin(index)
    local frame = pins[index]
    if frame then return frame end
    frame = CreateFrame("Button", nil, layer)
    frame:SetSize(PIN, PIN)
    frame:SetFrameLevel(layer:GetFrameLevel() + 10)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame.art = frame:CreateTexture(nil, "ARTWORK")
    frame.art:SetAllPoints()
    local glow = frame:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    if glow.SetAtlas then glow:SetAtlas("Waypoint-MapPin-Highlight") end
    frame:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            NS.Points.API:RemoveWaypoint(self.uid)
        elseif not NS.Route:Take(self.uid) then
            NS.Points.API:SetCrazyArrow(self.uid)
        end
    end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.uid.title or T("Destino", "Destination"))
        GameTooltip:AddLine(T("Clic: ir aquí", "Click: go here"), 0.6, 0.6, 0.6)
        GameTooltip:AddLine(T("Clic derecho: quitar", "Right-click: remove"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pins[index] = frame
    return frame
end

local function draw(where, width, height, scale)
    local size = Nav:Get("mapSize") / 100 / scale
    local used, shown = 0, 0
    -- Se junta cada tramo a pie o volando y se dibuja de una vez, con los giros redondeados.
    local count, flying = 0, nil
    local function flush()
        local n = Line.Curve(X, Y, count, RADIUS * size, CX, CY)
        for i = 2, n do
            used = used + 1
            lines[used] = lines[used] or Line.New(layer)
            Line.Draw(lines[used], layer, "TOPLEFT", CX[i - 1], CY[i - 1], CX[i], CY[i], LINE * size, EDGE * size, flying and Line.SKY or Line.GOLD)
        end
    end
    local function go(x, y, fly)
        fly = fly and true or false
        if count > 1 and fly ~= flying then
            flush()
            X[1], Y[1], count = X[count], Y[count], 1
        end
        flying, count = fly, count + 1
        X[count], Y[count] = x * width, -y * height
    end
    local me, points, at = Nav:Here(), Nav:Path()
    if me and points and Nav.owner ~= "route" then
        local seen = { me.x, me.y }
        local x, y = where(me.map, me.x, me.y)
        if x then go(x, y) end
        for i = at, #points do
            local p = points[i]
            if i == #points or p.fly or points[i + 1].fly or abs(p[1] - seen[1]) + abs(p[2] - seen[2]) > BEND then
                seen = p
                x, y = where(me.map, p[1], p[2])
                if x then go(x, y, p.fly) end
            end
        end
        flush()
    end
    for _, uid in ipairs(NS.Points:List()) do
        local x, y
        if not NS.Route:Owns(uid) then x, y = where(uid.instance, uid.north, uid.west) end
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            shown = shown + 1
            local frame = pin(shown)
            frame.uid = uid
            Line.Pin(frame.art, NS.Points:Leads(uid))
            frame:SetScale(size)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", layer, "TOPLEFT", x * width / size, -y * height / size)
            frame:Show()
        end
    end
    for i = used + 1, #lines do Line.Hide(lines[i]) end
    for i = shown + 1, #pins do pins[i]:Hide() end
end

function Map:Update()
    local world = _G.WorldMapFrame
    local canvas, map = world:GetCanvas(), world:GetMapID()
    if not canvas or not map then return end
    if not Nav:Get("map") then
        if layer then layer:Hide() end
        signature = nil
        return
    end
    if not layer then
        layer = CreateFrame("Frame", nil, canvas)
        layer:SetAllPoints(canvas)
    end
    local api, scale = openMap(), world:GetCanvasScale()
    local width, height = canvas:GetSize()
    local me = Nav:Here()
    local now = table.concat({ map, scale or 1, width, height, api and 1 or 0, Nav.owner or "", Nav:Version(), NS.Points:Version(), NS.Route:Version(), Nav:Get("mapSize"), Line.Look("map"),
        me and math.floor(me.x / 10) or 0, me and math.floor(me.y / 10) or 0 }, ":")
    if now == signature then return end
    signature = now
    local top = api and api.ArtTopLevel and api.ArtTopLevel()
    local manager = world.GetPinFrameLevelsManager and world:GetPinFrameLevelsManager()
    layer:SetFrameLevel((top or manager and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION") or 2000) + 30)
    for _, frame in ipairs(pins) do frame:SetFrameLevel(layer:GetFrameLevel() + 10) end
    layer:Show()
    draw(api and api.CanvasFromWorldPos or function(...) return Map.Place(map, ...) end, width, height, scale and scale > 0 and scale or 1)
end

-- Hija del mapa: solo trabaja con él abierto.
if _G.WorldMapFrame then
    local driver = CreateFrame("Frame", nil, _G.WorldMapFrame)
    driver:SetScript("OnShow", function() signature = nil end)
    driver:SetScript("OnUpdate", function(_, elapsed)
        wait = wait + elapsed
        if wait < EVERY then return end
        wait = 0
        Map:Update()
    end)
end
