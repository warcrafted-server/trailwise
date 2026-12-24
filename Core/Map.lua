local _, NS = ...

-- Camino y puntos marcados sobre el mapa del mundo, también en el mapa continuo de OpenMap.
-- Dentro de Uniframe lo dibuja la ruta de misiones, con sus paradas, y esto no se usa.
local Map = {}
NS.Map = Map

local T = NS.T
local Nav = _G.Trailwise
local abs = math.abs
local EVERY = 0.1
local PIN, SHADOW, LINE = 16, 6, 3
local BEND = 12         -- los giros a menos yardas del anterior no se aprecian en el mapa

local layer
local lines, pins, signature, wait = {}, {}, nil, 0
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

local function segment(index)
    local pair = lines[index]
    if not pair then
        pair = { layer:CreateLine(nil, "BACKGROUND"), layer:CreateLine(nil, "ARTWORK") }
        pair[1]:SetColorTexture(0.05, 0.03, 0.01, 0.75)
        lines[index] = pair
    end
    return pair
end

local function pin(index)
    local frame = pins[index]
    if frame then return frame end
    frame = CreateFrame("Button", nil, layer)
    frame:SetSize(PIN, PIN)
    frame:SetFrameLevel(layer:GetFrameLevel() + 10)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    for part = 1, 2 do
        local t = frame:CreateTexture(nil, part == 1 and "BACKGROUND" or "ARTWORK")
        t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        t:SetPoint("CENTER", frame, "CENTER", 0, 0)
        t:SetSize(PIN - (part - 1) * 4, PIN - (part - 1) * 4)
        if part == 1 then t:SetVertexColor(0.08, 0.05, 0.02) else frame.fill = t end
    end
    frame:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then NS.Points.API:RemoveWaypoint(self.uid) else NS.Points.API:SetCrazyArrow(self.uid) end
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
    local px, py
    local function go(x, y, fly)
        if px then
            used = used + 1
            local pair = segment(used)
            if fly then pair[2]:SetColorTexture(0.45, 0.8, 1, 0.85) else pair[2]:SetColorTexture(1, 0.82, 0, 0.9) end
            for part, one in ipairs(pair) do
                one:SetThickness((part == 1 and SHADOW or LINE) * size)
                one:SetStartPoint("TOPLEFT", layer, px * width, -py * height)
                one:SetEndPoint("TOPLEFT", layer, x * width, -y * height)
                one:Show()
            end
        end
        px, py = x, y
    end
    local me, points, at = Nav:Here(), Nav:Path()
    if me and points then
        local seen = { me.x, me.y }
        local x, y = where(me.map, me.x, me.y)
        if x then px, py = x, y end
        for i = at, #points do
            local p = points[i]
            if i == #points or p.fly or points[i + 1].fly or abs(p[1] - seen[1]) + abs(p[2] - seen[2]) > BEND then
                seen = p
                x, y = where(me.map, p[1], p[2])
                if x then go(x, y, p.fly) end
            end
        end
    end
    for _, uid in ipairs(NS.Points:List()) do
        local x, y = where(uid.instance, uid.north, uid.west)
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            shown = shown + 1
            local frame = pin(shown)
            frame.uid = uid
            if NS.Points:Leads(uid) then frame.fill:SetVertexColor(1, 0.82, 0) else frame.fill:SetVertexColor(0.85, 0.72, 0.5) end
            frame:SetScale(size)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", layer, "TOPLEFT", x * width / size, -y * height / size)
            frame:Show()
        end
    end
    for i = used + 1, #lines do for _, one in ipairs(lines[i]) do one:Hide() end end
    for i = shown + 1, #pins do pins[i]:Hide() end
end

function Map:Update()
    local world = _G.WorldMapFrame
    local canvas, map = world:GetCanvas(), world:GetMapID()
    if not canvas or not map then return end
    if Nav.integrated or not Nav:Get("map") then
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
    local now = table.concat({ map, scale or 1, width, height, api and 1 or 0, Nav:Version(), NS.Points:Version(), Nav:Get("mapSize"),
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
