local _, NS = ...

-- Vuelos: qué puntos conoce el personaje y qué cuesta volar frente a ir andando.
local Taxi = {}
NS.Taxi = Taxi

local FLIGHT = 32       -- yardas por segundo volando
local BOARD = 15        -- segundos de hablar con el maestro y despegar
-- Hechizos que llevan a un sitio fijo desde cualquier parte: { mapa, norte, oeste, inglés, español }.
local SPELLS = { [18960] = { 1, 7992, -2680, "Teleport: Moonglade", "Teletransporte a: Claro de la Luna" } }
local CAST = 15         -- segundos de lanzarlo, con algo de margen para no usarlo por ahorrar unos pasos
-- Los druidas tienen vuelo directo de Claro de la Luna a su capital sin haberlo aprendido.
local DRUID = { [62] = true, [27] = true, [63] = true, [22] = true }
Taxi.FAR = 900          -- por debajo de esta distancia no se mira si hay vuelo

local function store()
    _G.TrailwiseCharDB = _G.TrailwiseCharDB or {}
    _G.TrailwiseCharDB.taxi = _G.TrailwiseCharDB.taxi or {}
    return _G.TrailwiseCharDB
end

local function learned()
    Taxi.air = nil
    _G.Trailwise:Forget()
end

-- Nombre como lo escribe el juego en este idioma.
local function fullName(node) return node[GetLocale():match("^es") and 6 or 5] end

-- Cierto si el personaje tiene el vuelo. El mapa del mundo no sirve: este cliente da por descubiertos todos los puntos.
-- Lo que no se ha visto aún en un maestro se mira en la lista que guarda OpenMap de este personaje, si está instalado.
local function has(id, node)
    if DRUID[id] and select(2, UnitClass("player")) == "DRUID" then return true end
    local own = store().taxi[id]
    if own ~= nil then return own end
    local ok, other = pcall(function() return _G.OpenMapCharDB.worldmap.flightsKnown[fullName(node)] end)
    return ok and other == true
end

local function usable(node)
    return node[4] == 3 or node[4] == (UnitFactionGroup("player") == "Horde" and 2 or 1)
end

local function spellKnown(id)
    if type(IsPlayerSpell) == "function" then
        local ok, known = pcall(IsPlayerSpell, id)
        if ok and not NS.Secret(known) and known then return true end
    end
    if type(C_SpellBook) == "table" and type(C_SpellBook.IsSpellKnown) == "function" then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, id)
        if ok and not NS.Secret(known) and known then return true end
    end
    return false
end

function Taxi.IsSpell(id) return SPELLS[id] ~= nil end

-- Hechizo del personaje que deja en ese mapa: id, norte, oeste y coste en yardas andando.
function Taxi:Spell(map)
    if not _G.Trailwise:Get("spells") then return end
    for id, spell in pairs(SPELLS) do
        if spell[1] == map and spellKnown(id) then return id, spell[2], spell[3], CAST * Taxi.Speed() end
    end
end

function Taxi:Count()
    local count = 0
    for id, node in pairs(NS.TaxiNodes) do if usable(node) and has(id, node) then count = count + 1 end end
    return count
end

-- Con el mapa de vuelo delante, el juego dice cuáles hay abiertos: DISTANT es uno de paso que aún no se tiene.
function Taxi:Learn()
    local seen = {}
    for index = 1, NumTaxiNodes and NumTaxiNodes() or 0 do
        local name, kind = TaxiNodeName(index), TaxiNodeGetType(index)
        if name and kind ~= "NONE" then seen[name] = seen[name] or kind ~= "DISTANT" end
    end
    local known, new = store().taxi, false
    for id, node in pairs(NS.TaxiNodes) do
        local open = seen[fullName(node)]
        if usable(node) and open ~= nil and known[id] ~= open then known[id], new = open, true end
    end
    if new then learned() end
end

-- Velocidad de viaje: la mejor vista (montado cuenta aunque ahora se vaya a pie).
function Taxi.Speed()
    local db = store()
    local ok, _, run = pcall(GetUnitSpeed, "player")
    if ok and run and not NS.Secret(run) and run > 6 and run < 20 and not (IsFlying and IsFlying()) and run > (db.speed or 0) then db.speed = run end
    return db.speed or 7
end

function Taxi.Name(id)
    if id < 0 then return NS.Links.Text(id) end
    if SPELLS[id] then return NS.T("Usa %s", "Use %s"):format(fullName({ nil, nil, nil, nil, SPELLS[id][4], SPELLS[id][5] })) end
    local node = NS.TaxiNodes[id]
    return node and fullName(node):match("^[^,]+")
end

-- Lo que no se anda en un mapa, con el coste en «yardas andando» equivalentes: ascensores, barcos y portales, y los vuelos
-- que se conozcan si se pide.
function Taxi:Air(map, flights)
    flights = flights and true or false
    local v = math.floor(Taxi.Speed() * 2 + 0.5) / 2
    self.air = self.air or {}
    local spell, north, west, cost = self:Spell(map)
    local key = map .. ":" .. v .. (flights and "f" or "") .. (spell or "")
    local old = self.air[key]
    if old then return old.nodes[1] and old or nil end
    -- k: cuánto se puede avanzar como poco por cada yarda de coste; hops: los enlaces fijos, que se saltan esa cuenta.
    local air = { map = map, speed = v, nodes = {}, paths = {}, hops = {}, k = flights and math.min(1, v / FLIGHT) or 1 }
    local index = {}
    for id, node in pairs(flights and NS.TaxiNodes or {}) do
        if node[1] == map and usable(node) and has(id, node) then
            air.nodes[#air.nodes + 1] = { id = id, x = node[2], y = node[3], board = BOARD * v }
            index[id] = #air.nodes
        end
    end
    local list = NS.TaxiPaths
    for i = 1, #list, 3 do
        local a, b = index[list[i]], index[list[i + 1]]
        if a and b then air.paths[#air.paths + 1] = { a, b, list[i + 2] / FLIGHT * v } end
    end
    if _G.Trailwise:Get("links") then NS.Links:Join(map, air) end
    if spell then air.nodes[#air.nodes + 1] = { id = spell, x = north, y = west, board = cost, spell = true } end
    self.air[key] = air
    return air.nodes[1] and air or nil
end

-- Resplandor sobre el destino en el mapa de vuelo. Según el cliente, los puntos son botones o marcas de un mapa.
local glow
local function target(id)
    local node = NS.TaxiNodes[id]
    local flight, old = _G.FlightMapFrame, _G.TaxiFrame
    if flight and flight:IsShown() then
        for spot in flight:EnumeratePinsByTemplate("FlightMap_FlightPointPinTemplate") do
            if spot.taxiNodeData and spot.taxiNodeData.nodeID == id then return spot end
        end
    elseif old and old:IsShown() then
        for index = 1, NumTaxiNodes() do
            if TaxiNodeName(index) == fullName(node) then return _G["TaxiButton" .. index] end
        end
    end
end

function Taxi:Show()
    if glow then glow:Hide() end
    local id = _G.Trailwise:Landing()
    local spot = id and target(id)
    if not spot then return end
    if not glow then
        glow = CreateFrame("Frame")
        local art = glow:CreateTexture(nil, "OVERLAY")
        art:SetAllPoints()
        art:SetTexture("Interface\\Minimap\\Ping\\ping4")
        art:SetBlendMode("ADD")
        art:SetVertexColor(1, 0.82, 0)
        local pulse = glow:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local fade = pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.35)
        fade:SetDuration(0.6)
        pulse:Play()
    end
    glow:SetParent(spot)
    glow:ClearAllPoints()
    glow:SetPoint("CENTER", spot, "CENTER", 0, 0)
    glow:SetSize(spot:GetWidth() * 2.4, spot:GetWidth() * 2.4)
    glow:Show()
end

local events = CreateFrame("Frame")
if events.RegisterEvent then
    events:RegisterEvent("TAXIMAP_OPENED")
    events:SetScript("OnEvent", function()
        Taxi:Learn()
        -- Las marcas se colocan después del aviso.
        C_Timer.After(0.1, function() Taxi:Show() end)
    end)
end
