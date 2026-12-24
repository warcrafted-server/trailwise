local _, NS = ...

-- Repaso del trazo: la búsqueda elige por qué polígonos ir, y aquí se busca por dónde pasar dentro de ellos. Mueve cada giro
-- mientras el camino salga más barato (menos rodeo, menos nado, más lejos de enemigos), siempre comprobando el terreno.
local Polish = {}
NS.Polish = Polish

local Data = NS.Data
local floor, sqrt, huge, min, max, pi = math.floor, math.sqrt, math.huge, math.min, math.max, math.pi
local POLYS, CELL = Data.POLYS, Data.CELL
local STEP = 18 / CELL      -- separación entre puntos donde hay algo que esquivar
local ROOM = 1.6 / CELL     -- lo que se separa un giro de la esquina que rodea
local MOVES = { 3 / CELL, 8 / CELL }
local BULGE = { 9 / CELL, 18 / CELL, 27 / CELL }    -- lo que se aparta el centro de un rodeo

local function holds(S, p, x, z)
    local X, Z, idx, first = S.X, S.Z, S.idx, S.first
    local a, b = first[p], first[p + 1] - 1
    local i = idx[b]
    for k = a, b do
        local j = idx[k]
        if (X[j] - X[i]) * (z - Z[i]) - (Z[j] - Z[i]) * (x - X[i]) > 0.5 then return false end
        i = j
    end
    return true
end

-- Vecino al otro lado de la arista «slot» en el punto (x, z), viniendo de «back».
local function across(M, S, p, slot, x, z, dx, dz, allowed)
    local o = S.near[slot]
    if o then return o end
    local first = S.first
    local i, j = S.idx[slot], S.idx[slot + 1 < first[p + 1] and slot + 1 or first[p]]
    local ax, az, bx, bz = S.X[i], S.Z[i], S.X[j], S.Z[j]
    local side = ax == bx and (ax == S.sx * 256 and 1 or ax == S.sx * 256 + 256 and 2)
        or az == bz and (az == S.sz * 256 and 3 or az == S.sz * 256 + 256 and 4)
    if side then
        local key = S.key + (side == 1 and -65536 or side == 2 and 65536 or side == 3 and -1 or 1)
        if allowed[key] and not S.links[side] then
            local T = Data.Sub(M, key)
            if T then Data.Link(S, T, side) else S.links[side] = true end
        end
        local at = side <= 2 and z or x
        for _, c in ipairs(S.cross and S.cross[slot] or {}) do
            if at >= c[2] - 0.01 and at <= c[3] + 0.01 then return c[1] end
        end
    end
    for _, id in ipairs(S.jumps and S.jumps[slot] or {}) do
        local key = floor(id / POLYS)
        if key == S.key or allowed[key] then
            local T = Data.Sub(M, key)
            if T and holds(T, id % POLYS, x + dx * 1.8, z + dz * 1.8) then return id end
        end
    end
end

-- Va en línea recta por la malla desde un punto del polígono id. Devuelve el coste (en yardas) y el polígono de llegada; nada
-- si hay un obstáculo por medio.
function Polish.Ray(M, id, ax, az, bx, bz, allowed)
    local P = M.P
    local dx, dz = bx - ax, bz - az
    local d = sqrt(dx * dx + dz * dz)
    if d < 0.01 then return 0, id end
    local ux, uz = dx / d, dz / d
    local at, sum, back = 0, 0, nil
    for _ = 1, 120 do
        local S = Data.Sub(M, floor(id / POLYS))
        if not S then return end
        local p = id % POLYS
        local X, Z, idx, first = S.X, S.Z, S.idx, S.first
        local a, b = first[p], first[p + 1] - 1
        local out, slot = huge, nil
        for k = a, b do
            local i, j = idx[k], idx[k < b and k + 1 or a]
            local ex, ez = X[j] - X[i], Z[j] - Z[i]
            local f0 = ex * (az - Z[i]) - ez * (ax - X[i])
            local f1 = ex * (bz - Z[i]) - ez * (bx - X[i])
            if f1 > f0 and f1 > 0.01 and S.near[k] ~= back then
                local t = -f0 / (f1 - f0)
                if t < out then out, slot = t, k end
            elseif f1 > f0 and f1 > 0.01 and not back then
                local t = -f0 / (f1 - f0)
                if t < out then out, slot = t, k end
            end
        end
        local stop = min(1, max(at, out))
        sum = sum + (stop - at) * d * CELL * NS.Search.Weight(M, S, p)
        if not slot or out >= 1 then return sum + NS.Search.Toll(P, ax, az, bx, bz, d) * CELL, id end
        at = stop
        local o = across(M, S, p, slot, ax + dx * at, az + dz * at, ux, uz, allowed)
        if not o then return end
        back, id = id, o
    end
end

local Ray = Polish.Ray

-- Un enemigo suelto en mitad del camino no se esquiva moviendo los puntos de uno en uno: apartarse un poco no compensa y
-- apartarse del todo exige mover los de al lado. Se prueba a curvar el tramo entero hacia cada lado.
local function swerve(M, list, legs, allowed)
    local P, n = M.P, #list
    local heat = {}
    for i = 2, n - 1 do
        local a, q = list[i], list[i + 1]
        local d = sqrt((a[1] - q[1]) ^ 2 + (a[2] - q[2]) ^ 2)
        heat[i] = d > 0.01 and NS.Search.Toll(P, a[1], a[2], q[1], q[2], d) / d or 0
    end
    for i = 2, n - 1 do
        if heat[i] > 0.3 and heat[i] >= (heat[i - 1] or 0) and heat[i] >= (heat[i + 1] or 0) then
            local best, cost, from, to
            for wide = 1, 3 do
                local lo, hi = max(1, i - wide), min(n, i + wide + 1)
                local a, b = list[lo], list[hi]
                local dx, dz = b[1] - a[1], b[2] - a[2]
                local d = sqrt(dx * dx + dz * dz)
                local now = 0
                for k = lo, hi - 1 do now = now + legs[k] end
                if best then
                    for k = lo, from - 1 do cost = cost + legs[k] end
                    for k = to, hi - 1 do cost = cost + legs[k] end
                else
                    cost = now - 0.5
                end
                for _, size in ipairs(d > 1 and BULGE or {}) do
                    for side = -1, 1, 2 do
                        NS.Pause()
                        local last, sum, new = a, 0, {}
                        for k = lo + 1, hi do
                            local q = list[k]
                            if k < hi then
                                local push = side * size * math.sin(pi * (k - lo) / (hi - lo)) / d
                                local x, z = q[1] - dz * push, q[2] + dx * push
                                local free, id = Ray(M, q[3], q[1], q[2], x, z, allowed)
                                q = free and { x, z, id, extra = q.extra }
                            end
                            local one = q and Ray(M, last[3], last[1], last[2], q[1], q[2], allowed)
                            sum = one and sum + one or huge
                            if sum >= cost then break end
                            new[k], new[-k], last = q, one, q
                        end
                        if sum < cost then best, cost, from, to = new, sum, lo, hi end
                    end
                end
                if best and from ~= lo then
                    -- El coste vuelve a contar solo la parte que cambia.
                    cost = 0
                    for k = from + 1, to do cost = cost + best[-k] end
                end
            end
            if best then
                for k = from + 1, to do
                    if k < to then list[k] = best[k] end
                    legs[k - 1] = best[-k]
                end
            end
        end
    end
end

-- points: { x, z, id }, con extremos fijos. Devuelve la lista repasada.
local function relax(M, points, allowed)
    local P = M.P
    local list = { points[1] }
    -- Junto a enemigos hacen falta más puntos que los giros; en lo demás bastan estos.
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        local d = sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
        if d > STEP and NS.Search.Toll(P, a[1], a[2], b[1], b[2], d) > d * 0.05 then
            local n, id = floor(d / STEP + 0.5), a[3]
            for k = 1, n - 1 do
                local last = list[#list]
                local x, z = a[1] + (b[1] - a[1]) * k / n, a[2] + (b[2] - a[2]) * k / n
                local cost, to = Ray(M, id, last[1], last[2], x, z, allowed)
                if not cost then break end
                id = to
                list[#list + 1] = { x, z, id, extra = true }
            end
        end
        list[#list + 1] = b
    end
    local n = #list
    if n < 3 then return points end
    local legs = {}
    local function leg(a, b) return Ray(M, a[3], a[1], a[2], b[1], b[2], allowed) end
    for i = 1, n - 1 do legs[i] = leg(list[i], list[i + 1]) or huge end
    swerve(M, list, legs, allowed)
    for pass = 1, 5 do
        local moved = false
        for i = 2, n - 1 do
            NS.Pause()
            local a, q, b = list[i - 1], list[i], list[i + 1]
            local now = legs[i - 1] + legs[i]
            local dx, dz = b[1] - a[1], b[2] - a[2]
            local d = sqrt(dx * dx + dz * dz)
            if d > 0.5 then
                dx, dz = dx / d, dz / d
                local best, cost, l1, l2 = nil, now - 0.3, nil, nil
                local function try(x, z)
                    local free, id = Ray(M, q[3], q[1], q[2], x, z, allowed)
                    if not free then return end
                    local c = { x, z, id, extra = q.extra }
                    local first = leg(a, c)
                    if not first or first >= cost then return end
                    local second = leg(c, b)
                    if second and first + second < cost then best, cost, l1, l2 = c, first + second, first, second end
                end
                try((a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
                for _, step in ipairs(MOVES) do
                    if pass == 1 or step == MOVES[1] or q.extra then
                        try(q[1] - dz * step, q[2] + dx * step)
                        try(q[1] + dz * step, q[2] - dx * step)
                    end
                end
                if best then list[i], legs[i - 1], legs[i], moved = best, l1, l2, true end
            end
        end
        if not moved then break end
    end
    -- Quita los puntos que sobran: los que se pueden saltar sin que cueste más.
    local out, i = { list[1] }, 1
    while i < n do
        local best, sum = i + 1, legs[i]
        for j = i + 2, min(n, i + 14) do
            sum = sum + legs[j - 1]
            local direct = leg(list[i], list[j])
            NS.Pause()
            if direct and direct <= sum + 0.3 then best = j elseif not list[j].extra and j > i + 5 then break end
        end
        out[#out + 1] = list[best]
        i = best
    end
    return out
end

-- Separa los giros de la esquina que rodean, para no engancharse en ella.
local function clear(M, points, allowed)
    for i = 2, #points - 1 do
        local a, q, b = points[i - 1], points[i], points[i + 1]
        local ux, uz, vx, vz = q[1] - a[1], q[2] - a[2], b[1] - q[1], b[2] - q[2]
        local u, v = sqrt(ux * ux + uz * uz), sqrt(vx * vx + vz * vz)
        if u > 0.5 and v > 0.5 then
            -- Hacia fuera de la curva: lo contrario de donde está la esquina.
            local nx, nz = ux / u - vx / v, uz / u - vz / v
            local l = sqrt(nx * nx + nz * nz)
            if l > 0.05 then
                nx, nz = nx / l, nz / l
                for part = 1, 0.5, -0.5 do
                    local x, z = q[1] + nx * ROOM * part, q[2] + nz * ROOM * part
                    local free, id = Ray(M, q[3], q[1], q[2], x, z, allowed)
                    if free and Ray(M, a[3], a[1], a[2], x, z, allowed) and Ray(M, id, x, z, b[1], b[2], allowed) then
                        points[i] = { x, z, id }
                        break
                    end
                end
            end
        end
    end
end

-- points: salida de Search.Pull, { x, z, id, drop }. Las bajadas no se mueven: se repasa cada parte por separado.
function Polish.Run(M, points, allowed)
    local out, part = {}, {}
    local function close()
        if #part > 2 or #part == 2 then part = relax(M, part, allowed) end
        clear(M, part, allowed)
        for _, p in ipairs(part) do out[#out + 1] = p end
        part = {}
    end
    for _, p in ipairs(points) do
        if p.drop then close() end
        part[#part + 1] = p
    end
    close()
    return out
end
