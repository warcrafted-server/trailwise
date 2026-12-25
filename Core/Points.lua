local _, NS = ...

-- Puntos marcados a mano o por otros addons. Si TomTom no está, ofrece su misma interfaz pública para que
-- Questie y los demás sigan pudiendo poner puntos.
local Points = {}
NS.Points = Points

local Nav = _G.Trailwise
local T = NS.T
local ARRIVE = 10

local list, handlers = {}, {}
local lead
local target            -- punto de TomTom al que lleva `lead`, si TomTom está instalado
local version = 0

-- Los marcados a mano se conservan al salir del juego; los de otros addons los vuelve a poner cada uno.
local function save()
    version = version + 1
    if Nav.integrated or Points.mirror then return end
    _G.TrailwiseCharDB = _G.TrailwiseCharDB or {}
    local saved = {}
    for _, one in ipairs(list) do
        if one.from == "Nav/map" or one.from == "Nav/way" then
            saved[#saved + 1] = { one[1], one[2], one[3], title = one.title, from = one.from, lead = one == lead or nil }
        end
    end
    _G.TrailwiseCharDB.points = saved
end

local function fire(event, uid)
    for _, fn in pairs(handlers[event] or {}) do
        local ok, err = pcall(fn, event, uid)
        if not ok then geterrorhandler()(err) end
    end
end

local function world(uid)
    if uid.north then return uid end
    local ok, map, at = pcall(function() return C_Map.GetWorldPosFromMapPos(uid[1], CreateVector2D(uid[2], uid[3])) end)
    if ok and map and at then uid.instance, uid.north, uid.west = map, at:GetXY() end
    return uid.north and uid or nil
end

local function valid(uid)
    for index, one in ipairs(list) do
        if one == uid then return index end
    end
end

local function follow()
    save()
    if Nav.owner and Nav.owner ~= "points" then return end
    if lead and world(lead) then
        Nav:Follow(lead.instance, lead.north, lead.west, { owner = "points", title = lead.title })
    elseif Nav.owner == "points" then
        Nav:Stop("points")
    end
end

-- La ruta de misiones manda sobre los puntos; al soltar la guía, vuelve el punto que hubiera.
function Points:Resume() follow() end
function Points:Leads(uid) return lead == uid end
function Points:Version() return version end
function Points:List()
    local ready = {}
    if self.mirror then return ready end    -- TomTom ya dibuja los suyos
    for _, uid in ipairs(list) do if world(uid) then ready[#ready + 1] = uid end end
    return ready
end
function Points:Restore()
    if self.mirror then return end
    local first
    for _, one in ipairs(_G.TrailwiseCharDB and _G.TrailwiseCharDB.points or {}) do
        local uid = self.API:AddWaypoint(one[1], one[2], one[3], { title = one.title, from = one.from, crazy = false })
        if one.lead then first = uid end
    end
    if first then self.API:SetCrazyArrow(first) end
end
function Points:Leading() return Nav.owner == "points" and lead ~= nil end
function Points:Skip()
    if not self:Leading() then return end
    if target then _G.TomTom:RemoveWaypoint(target) else self.API:RemoveWaypoint(lead) end
end

function Points:Clear() while list[1] do self.API:RemoveWaypoint(list[#list]) end end

local API = { waypoints = {}, Trailwise = true, version = "Trailwise" }
Points.API = API

function API:AddWaypoint(map, x, y, opts)
    if not map or not x or not y then return end
    opts = opts or {}
    for _, one in ipairs(list) do
        if one[1] == map and one[2] == x and one[3] == y and one.title == opts.title then
            if opts.crazy then self:SetCrazyArrow(one) end
            return one
        end
    end
    local uid = { map, x, y }
    for key, value in pairs(opts) do if type(key) == "string" then uid[key] = value end end
    list[#list + 1] = uid
    self.waypoints[map] = self.waypoints[map] or {}
    self.waypoints[map][uid] = uid
    if opts.crazy ~= false or not lead then lead = uid end
    fire("WaypointAdded", uid)
    follow()
    return uid
end

function API:RemoveWaypoint(uid)
    local index = valid(uid)
    if not index then return end
    table.remove(list, index)
    if self.waypoints[uid[1]] then self.waypoints[uid[1]][uid] = nil end
    if lead == uid then lead = list[#list] end
    fire("WaypointRemoved", uid)
    follow()
end

function API:SetCrazyArrow(uid)
    if not valid(uid) then return end
    lead = uid
    follow()
end

function API:SetCustomWaypoint(...) return self:AddWaypoint(...) end
function API:ClearWaypoint(uid) self:RemoveWaypoint(uid) end
function API:IsValidWaypoint(uid) return valid(uid) ~= nil end
function API:IsCrazyArrowEmpty() return lead == nil end
function API:WaypointExists(map, x, y, title)
    for _, one in ipairs(list) do
        if one[1] == map and one[2] == x and one[3] == y and one.title == title then return true end
    end
    return false
end
function API:GetDistanceToWaypoint(uid)
    local me = Nav:Here()
    if me and valid(uid) and world(uid) and uid.instance == me.map then
        return math.sqrt((uid.north - me.x) ^ 2 + (uid.west - me.y) ^ 2)
    end
end
function API.RegisterCallback(owner, event, fn)
    handlers[event] = handlers[event] or {}
    handlers[event][owner] = fn
end
function API.UnregisterCallback(owner, event)
    if handlers[event] then handlers[event][owner] = nil end
end

local function tell(text) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. T("Navegador", "Navigator") .. ":|r " .. text) end

-- «/way 45.2 61,8 Nombre», con decimales de punto o de coma.
function Points.Parse(text)
    local clean = text:gsub("(%d),(%d)", "%1.%2"):gsub(",", " ")
    local x, y, name = clean:match("^%s*(%d+%.?%d*)%s+(%d+%.?%d*)%s*(.-)%s*$")
    x, y = tonumber(x), tonumber(y)
    if not x or x > 100 or y > 100 then return end
    return x / 100, y / 100, name ~= "" and name or nil
end

local MARKED = T("Punto marcado (%.0f, %.0f)", "Waypoint (%.0f, %.0f)")

local function way(text)
    text = text or ""
    if text:match("^%s*clear") then
        return Points:Clear()
    end
    if text:match("^%s*op") and not Nav.integrated then return NS.Panel:Open() end
    local x, y, name = Points.Parse(text)
    local map = C_Map.GetBestMapForUnit("player")
    if not x or not map then
        tell(T("uso: /way 45.2 61.8 nombre · /way clear · /way opciones", "usage: /way 45.2 61.8 name · /way clear · /way options"))
        return
    end
    API:AddWaypoint(map, x, y, { title = name or string.format(MARKED, x * 100, y * 100), from = "Nav/way", crazy = true })
end

local function onMapClick()
    if not IsAltKeyDown() or not Nav:Get("points") then return end
    local map = WorldMapFrame:GetMapID()
    local x, y = WorldMapFrame:GetNormalizedCursorPosition()
    -- En el mapa continuo de OpenMap el cursor puede estar sobre otra zona que la de debajo.
    local open = _G.OpenMapAPI
    if type(open) == "table" and open.IsStitched and open.IsStitched() and open.CursorPosition then
        local u, v = open.CursorPosition()
        if not u then return end
        map = open.MapAt and open.MapAt(u, v) or map
        x, y = open.MapFromWorld(map, u, v)
    end
    if not map or not x then return end
    API:AddWaypoint(map, x, y, { title = string.format(MARKED, x * 100, y * 100), from = "Nav/map", crazy = true })
    return true
end

local arrived = 0
function Points:Update(elapsed)
    arrived = arrived + elapsed
    if arrived < 0.5 then return end
    arrived = 0
    local me = Nav:Here()
    if self:Leading() and me and lead.instance == me.map
        and math.sqrt((lead.north - me.x) ^ 2 + (lead.west - me.y) ^ 2) < ARRIVE then
        NS.Arrow:Arrive(lead.title)
        API:RemoveWaypoint(lead)
    end
end

-- Con TomTom instalado, los puntos son suyos: Trailwise lleva por el terreno al que señale su flecha. Se sigue una copia
-- porque TomTom guarda los suyos entre sesiones.
local function mirror(_, uid)
    if Nav.integrated then return end
    target = uid
    lead = uid and { uid[1], uid[2], uid[3], title = uid.title } or nil
    list = { lead }
    follow()
end

function Points:Enable()
    if _G.TomTom then
        self.mirror = true
        if type(_G.TomTom.RegisterCallback) == "function" then _G.TomTom.RegisterCallback(self, "ArrowTargetChanged", mirror) end
        return
    end
    _G.TomTom = API
    _G.SLASH_TRAILWISE1 = "/way"
    SlashCmdList.TRAILWISE = way
    if WorldMapFrame and WorldMapFrame.AddCanvasClickHandler then WorldMapFrame:AddCanvasClickHandler(onMapClick) end
end
Points:Enable()
