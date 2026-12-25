local ADDON, NS = ...

-- El trazo del camino: el mismo en el mapa, en el minimapa y en la ruta de misiones de Uniframe.
local Line = {}
NS.Line = Line
_G.Trailwise.Line = Line

local acos, ceil, max, min, sqrt, pi = math.acos, math.ceil, math.max, math.min, math.sqrt, math.pi
local TEXTURE = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Path"
local TURN = 0.2        -- giros menores (en radianes) se dejan como están
local STEP = 0.35       -- lo que gira como mucho cada trozo de una curva
local THIN, DULL = 0.72, 0.84    -- los tramos de después: grosor y color respecto al que toca seguir

Line.GOLD = { 1, 0.84, 0.16 }    -- a pie: aquí se deja el color elegido en las opciones
local COLORS = { gold = { 1, 0.84, 0.16 }, white = { 1, 1, 1 }, green = { 0.35, 1, 0.3 }, orange = { 1, 0.5, 0.1 },
    red = { 1, 0.25, 0.2 }, pink = { 1, 0.45, 0.8 }, purple = { 0.72, 0.45, 1 } }
local opacity = 1
Line.SKY = { 0.45, 0.8, 1 }      -- volando: esa línea no se anda

-- Pone el color y la opacidad elegidos para ese sitio («map» o «minimap»); hay que llamarla justo antes de dibujar en él.
-- Devuelve algo que cambia cuando cambian, para saber si toca volver a dibujar.
function Line.Look(where)
    local name, alpha = _G.Trailwise:Get(where .. "Color"), _G.Trailwise:Get(where .. "Alpha")
    local color = COLORS[name] or COLORS.gold
    Line.GOLD[1], Line.GOLD[2], Line.GOLD[3], opacity = color[1], color[2], color[3], alpha / 100
    return name .. alpha
end

-- Dos líneas: el borde oscuro y, encima, el color.
function Line.New(layer)
    local pair = { layer:CreateLine(nil, "BACKGROUND"), layer:CreateLine(nil, "ARTWORK") }
    for _, one in ipairs(pair) do one:SetTexture(TEXTURE) end
    pair[1]:SetVertexColor(0.08, 0.045, 0.015)
    return pair
end

-- El juego no siempre pinta una línea más corta que gruesa y el camino quedaba con cortes en las curvas:
-- los trozos cortos se alargan por los dos extremos, sobre los de al lado.
-- «later»: el tramo no es el que toca seguir; va más fino, apagado y por debajo, para que se vea cuál es donde se juntan.
function Line.Draw(pair, layer, corner, x1, y1, x2, y2, width, edge, color, alpha, later)
    if later then width, edge = width * THIN, edge * THIN end
    local dx, dy = x2 - x1, y2 - y1
    local long, least = sqrt(dx * dx + dy * dy), width + edge + 1
    if long > 0 and long < least then
        local more = (least / long - 1) / 2
        x1, y1, x2, y2 = x1 - dx * more, y1 - dy * more, x2 + dx * more, y2 + dy * more
    end
    local tone = later and DULL or 1
    pair[2]:SetVertexColor(color[1] * tone, color[2] * tone, color[3] * tone)
    for index, one in ipairs(pair) do
        one:SetDrawLayer((later or index == 1) and "BACKGROUND" or "ARTWORK", later and index - 3 or 0)
        -- El borde, aún más tenue: queda debajo y ensuciaría el color.
        one:SetAlpha((alpha or 1) * (index == 1 and opacity * opacity or opacity))
        one:SetThickness(index == 1 and width + edge or width)
        one:SetStartPoint(corner, layer, x1, y1)
        one:SetEndPoint(corner, layer, x2, y2)
        one:Show()
    end
end

function Line.Hide(pair)
    pair[1]:Hide()
    pair[2]:Hide()
end

-- Redondea los giros: deja en (ox, oy) los n puntos de (x, y) con una curva de ese radio en cada esquina, y dice cuántos son.
function Line.Curve(x, y, n, radius, ox, oy)
    if n < 1 then return 0 end
    local count = 1
    ox[1], oy[1] = x[1], y[1]
    for i = 2, n - 1 do
        local bx, by = x[i], y[i]
        local ux, uy, vx, vy = x[i - 1] - bx, y[i - 1] - by, x[i + 1] - bx, y[i + 1] - by
        local u, v = sqrt(ux * ux + uy * uy), sqrt(vx * vx + vy * vy)
        local turn = u > 0 and v > 0 and pi - acos(max(-1, min(1, (ux * vx + uy * vy) / (u * v)))) or 0
        if turn < TURN then
            count = count + 1
            ox[count], oy[count] = bx, by
        else
            local r = min(radius, u / 2, v / 2)
            local ax, ay, cx, cy = bx + ux / u * r, by + uy / u * r, bx + vx / v * r, by + vy / v * r
            local pieces = ceil(turn / STEP)
            for k = 0, pieces do
                local t = k / pieces
                local a, b, c = (1 - t) * (1 - t), 2 * t * (1 - t), t * t
                count = count + 1
                ox[count], oy[count] = a * ax + b * bx + c * cx, a * ay + b * by + c * cy
            end
        end
    end
    if n > 1 then
        count = count + 1
        ox[count], oy[count] = x[n], y[n]
    end
    return count
end

-- Recorta esa distancia por cada extremo de un trazo, para no tapar lo que haya en ellos. Devuelve el primer y el último punto
-- que quedan; si el trazo es más corto que lo que se recorta, el primero es mayor.
function Line.Trim(ox, oy, n, head, tail)
    local first, last = 1, n
    while head > 0 and first < last do
        local dx, dy = ox[first + 1] - ox[first], oy[first + 1] - oy[first]
        local long = sqrt(dx * dx + dy * dy)
        if long > head then
            ox[first], oy[first] = ox[first] + dx * head / long, oy[first] + dy * head / long
            head = 0
        else
            first, head = first + 1, head - long
        end
    end
    while tail > 0 and first < last do
        local dx, dy = ox[last - 1] - ox[last], oy[last - 1] - oy[last]
        local long = sqrt(dx * dx + dy * dy)
        if long > tail then
            ox[last], oy[last] = ox[last] + dx * tail / long, oy[last] + dy * tail / long
            tail = 0
        else
            last, tail = last - 1, tail - long
        end
    end
    if head > 0 or tail > 0 then return 2, 1 end
    return first, last
end

-- La marca de destino del propio juego; si el cliente no la tiene, un punto.
function Line.Pin(texture, lead)
    local name = lead and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked"
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        texture:SetAtlas(name)
    else
        texture:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        if lead then texture:SetVertexColor(1, 0.82, 0) else texture:SetVertexColor(0.85, 0.72, 0.5) end
    end
end
