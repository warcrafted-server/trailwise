local _, NS = ...

-- Búsqueda en dos niveles: primero los pasos entre sectores (todo el continente) y después los polígonos
-- de los sectores que va a cruzar el tramo cercano.
local Search = {}
NS.Search = Search

local Data = NS.Data
local floor, sqrt, huge, max = math.floor, math.sqrt, math.huge, math.max
local POLYS, CELL = Data.POLYS, Data.CELL
-- Área de cada polígono: 0 campo, 1 agua, 2 lava, 4 camino.
local COST = { [2] = 50, [4] = 1 }
local FALL = 2      -- yardas de más por bajar un desnivel: solo si compensa
local REACH = 40
local OFF = 4      -- quedarse al lado del destino (al otro lado de una pared, por ejemplo) cuesta más que salir de al lado

local function dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

-- Lo que cuesta cada yarda en un polígono, sin contar enemigos.
local function weight(M, S, p)
    local P = M.P
    local l = M.level[S.key] or 0
    local off, area = P.off[l], S.area[p]
    return (area == 0 and off or area == 1 and max(P.swim, off) or COST[area] or 1) * P.mult[l] * (P.shun[S.key] or 1)
end
Search.Weight = weight

-- Lo que se suma a un tramo recto por los enemigos y por los sitios donde uno se atasca, en celdas.
local function toll(P, ax, az, bx, bz, d)
    local sum = P.camps and NS.Camps.Toll(P.camps, ax, az, bx, bz, d) or 0
    if P.snags then sum = sum + NS.Snags.Toll(P.snags, ax, az, bx, bz) end
    return sum
end
Search.Toll = toll

-- Punto del segmento más cercano a (x, z), sin pegarse a los extremos.
local function clamp(ax, az, bx, bz, x, z, edge)
    local dx, dz = bx - ax, bz - az
    local l = dx * dx + dz * dz
    local t = l > 0 and ((x - ax) * dx + (z - az) * dz) / l or 0
    t = t < edge and edge or t > 1 - edge and 1 - edge or t
    return ax + dx * t, az + dz * t
end

-- Polígonos bajo un punto; el juego no da la altura, así que se devuelven todos los pisos. Si no hay
-- ninguno, los más próximos hasta REACH yardas.
function Search.Locate(M, gx, gz)
    local hit, near = {}, {}
    local r = REACH / CELL
    for sx = floor((gx - r) / 256), floor((gx + r) / 256) do
        for sz = floor((gz - r) / 256), floor((gz + r) / 256) do
            local S = sx >= 0 and sz >= 0 and Data.Sub(M, sx * 65536 + sz)
            if S then
                local X, Z, idx, first = S.X, S.Z, S.idx, S.first
                for p = 0, S.n - 1 do
                    local a, b = first[p], first[p + 1] - 1
                    local inside, best, bx, bz = true, huge, nil, nil
                    local i = idx[b]
                    for k = a, b do
                        local j = idx[k]
                        if (X[j] - X[i]) * (gz - Z[i]) - (Z[j] - Z[i]) * (gx - X[i]) > 0 then inside = false end
                        local qx, qz = clamp(X[i], Z[i], X[j], Z[j], gx, gz, 0)
                        local d = dist(gx, gz, qx, qz)
                        if d < best then best, bx, bz = d, qx, qz end
                        i = j
                    end
                    local id = S.key * POLYS + p
                    if inside then
                        hit[#hit + 1] = { id, 0, gx, gz, S.Y[idx[a]] }
                    elseif best <= r then
                        near[#near + 1] = { id, best * CELL, bx, bz, S.Y[idx[a]] }
                    end
                end
                NS.Pause()
            end
        end
    end
    table.sort(near, function(a, b) return a[2] < b[2] end)
    -- Junto a un borde de la malla se admiten también los de al lado: el punto puede caer en un suelo aislado.
    for i = 1, math.min(#near, 12) do hit[#hit + 1] = near[i] end
    return hit
end

-- Recorre los vecinos de un polígono: f(id, ax, az, bx, bz) con el tramo por el que se cruza.
local function neighbours(M, S, p, allowed, f)
    local X, Z, idx, first, near, jumps = S.X, S.Z, S.idx, S.first, S.near, S.jumps
    local a, b = first[p], first[p + 1] - 1
    for slot = a, b do
        local i, j = idx[slot], idx[slot < b and slot + 1 or a]
        local ax, az, bx, bz = X[i], Z[i], X[j], Z[j]
        local o = near[slot]
        if o then f(o, ax, az, bx, bz) end
        local side = ax == bx and (ax == S.sx * 256 and 1 or ax == S.sx * 256 + 256 and 2)
            or az == bz and (az == S.sz * 256 and 3 or az == S.sz * 256 + 256 and 4)
        if side and allowed and not o then
            local key = S.key + (side == 1 and -65536 or side == 2 and 65536 or side == 3 and -1 or 1)
            if allowed[key] then
                if not S.links[side] then
                    local T = Data.Sub(M, key)
                    if T then Data.Link(S, T, side) else S.links[side] = true end
                end
                local l = S.cross and S.cross[slot]
                if l then
                    for _, c in ipairs(l) do
                        local lo, hi = c[2], c[3]
                        if side <= 2 then
                            if az > bz then lo, hi = hi, lo end
                            f(c[1], ax, lo, ax, hi)
                        else
                            if ax > bx then lo, hi = hi, lo end
                            f(c[1], lo, az, hi, az)
                        end
                    end
                end
            end
        end
        local l = jumps and jumps[slot]
        if l then
            for _, id in ipairs(l) do
                local key = floor(id / POLYS)
                if key == S.key or allowed and allowed[key] then
                    local T = Data.Sub(M, key)
                    if T then
                        -- Se cruza por el punto de la arista más próximo al otro polígono.
                        local q = id % POLYS
                        local best, mx, mz = huge, nil, nil
                        for k = T.first[q], T.first[q + 1] - 1 do
                            local v = T.idx[k]
                            local w = T.idx[k + 1 < T.first[q + 1] and k + 1 or T.first[q]]
                            local cx, cz = clamp(ax, az, bx, bz, T.X[v], T.Z[v], 0)
                            local d = dist(cx, cz, T.X[v], T.Z[v])
                            if d < best then best, mx, mz = d, cx, cz end
                            for e = 1, 2 do
                                local ex, ez = e == 1 and ax or bx, e == 1 and az or bz
                                cx, cz = clamp(T.X[v], T.Z[v], T.X[w], T.Z[w], ex, ez, 0)
                                d = dist(cx, cz, ex, ez)
                                if d < best then best, mx, mz = d, ex, ez end
                            end
                        end
                        f(id, mx, mz, mx, mz)
                    end
                end
            end
        end
    end
end

-- A* (con destino) o Dijkstra (sin él) sobre polígonos. starts/goals: listas de Locate.
-- Sin destino devuelve costes; con él, coste y corredor de cruces { ax, az, bx, bz }.
-- forward: se buscan costes de ida, así que valen las bajadas (con destino siempre es de ida).
function Search.Fine(M, starts, goals, allowed, limit, forward)
    local G, PX, PZ, done, from, gate = {}, {}, {}, {}, {}, {}
    local heap = NS.Heap()
    local tx, tz, want
    if goals then
        tx, tz, want = goals[1][3], goals[1][4], {}
        for _, g in ipairs(goals) do want[g[1]] = want[g[1]] or g end
    end
    for _, s in ipairs(starts) do
        local g = s[2] * 2
        if not G[s[1]] or g < G[s[1]] then
            G[s[1]], PX[s[1]], PZ[s[1]] = g, s[3], s[4]
            heap.push(g, s[1])
        end
    end
    local best, last = huge, nil
    local count = 0
    local P = M.P
    local down = (goals or forward) and P.falls
    while true do
        local f, id = heap.pop()
        if not id or f >= best or limit and f > limit then break end
        if not done[id] then
            done[id] = true
            count = count + 1
            if count % 32 == 0 then NS.Pause() end
            local g, x, z = G[id], PX[id], PZ[id]
            local S = Data.Sub(M, floor(id / POLYS))
            local p = id % POLYS
            local c = weight(M, S, p) * CELL
            if want and want[id] then
                local w = want[id]
                local t = g + dist(x, z, w[3], w[4]) * c + w[2] * 2
                if t < best then best, last = t, id end
            end
            neighbours(M, S, p, allowed, function(o, ax, az, bx, bz)
                if done[o] then return end
                local qx, qz = clamp(ax, az, bx, bz, x, z, 0.05)
                local d = dist(x, z, qx, qz)
                local n = g + d * c
                if G[o] and n >= G[o] then return end
                n = n + toll(P, x, z, qx, qz, d) * CELL
                if not G[o] or n < G[o] then
                    G[o], PX[o], PZ[o], from[o], gate[o] = n, qx, qz, id, { ax, az, bx, bz }
                    heap.push(tx and n + dist(qx, qz, tx, tz) * CELL or n, o)
                end
            end)
            for _, fall in ipairs(down and S.falls and S.falls[p] or {}) do
                local o, key = fall[1], floor(fall[1] / POLYS)
                if not done[o] and (key == S.key or allowed and allowed[key]) and Data.Sub(M, key) then
                    local d = dist(x, z, fall[2], fall[3])
                    local n = g + d * c + (toll(P, x, z, fall[2], fall[3], d) + dist(fall[2], fall[3], fall[4], fall[5])) * CELL + FALL
                    if not G[o] or n < G[o] then
                        G[o], PX[o], PZ[o], from[o], gate[o] = n, fall[4], fall[5], id, fall
                        heap.push(tx and n + dist(fall[4], fall[5], tx, tz) * CELL or n, o)
                    end
                end
            end
        end
    end
    if not goals then return G, PX, PZ end
    if not last then return end
    local cross, ids, id = {}, { last }, last
    while from[id] do
        table.insert(cross, gate[id])
        id = from[id]
        ids[#ids + 1] = id
    end
    local n = #cross
    for i = 1, floor(n / 2) do cross[i], cross[n + 1 - i] = cross[n + 1 - i], cross[i] end
    n = #ids
    for i = 1, floor(n / 2) do ids[i], ids[n + 1 - i] = ids[n + 1 - i], ids[i] end
    -- De qué polígono sale cada cruce; las bajadas son tablas de los datos y no se tocan.
    for i, c in ipairs(cross) do if #c == 4 then c.id = ids[i] end end
    return best, cross, ids, { PX[id], PZ[id] }, { want[last][3], want[last][4] }
end

-- Bajo algunas ciudades y dentro de las montañas hay suelo que nadie pisa, sin salida al resto del mundo. Un paso es bueno
-- si su grupo es grande o si a él lleva un enlace fijo (Cima del Trueno solo se une al resto por sus ascensores).
local GROUP, NEXT = 400, 60 / CELL
local function connected(M)
    if M.good then return M.good end
    local first, to, group, sizes, good = M.first, M.to, {}, {}, {}
    for g = 1, M.gates do
        if not group[g] then
            local id, queue, n, i = #sizes + 1, { g }, 1, 1
            group[g] = id
            while i <= n do
                local a = queue[i]
                for k = first[a], first[a + 1] - 1 do
                    local b = to[k]
                    if not group[b] then
                        n = n + 1
                        group[b], queue[n] = id, b
                    end
                end
                i = i + 1
                if i % 2000 == 0 then NS.Pause() end
            end
            sizes[id] = n
            good[id] = n >= GROUP
        end
    end
    for _, link in ipairs(NS.LinkData or {}) do
        for _, place in ipairs({ link.a, link.b }) do
            if place[1] == M.id then
                local x, z = Data.ToGrid(place[2], place[3])
                local best, id = NEXT * NEXT, nil
                for g = 1, M.gates do
                    local d = (M.x[g] - x) ^ 2 + (M.z[g] - z) ^ 2
                    if d < best and math.abs(M.y[g] - place[4]) < 12 then best, id = d, group[g] end
                end
                if id then good[id] = true end
                NS.Pause()
            end
        end
    end
    for g = 1, M.gates do group[g] = good[group[g]] end
    M.good = group
    return group
end

-- Polígonos de un sector desde los que se sale al mundo.
local function open(M, key)
    local S = Data.Sub(M, key)
    if S and not S.open then
        local good, starts = connected(M), {}
        for _, g in ipairs(M.bySub[key] or {}) do
            for _, id in ipairs({ M.a[g], M.b[g] }) do
                if good[g] and floor(id / POLYS) == key then starts[#starts + 1] = { id, 0, M.x[g], M.z[g] } end
            end
        end
        S.open = Search.Fine(M, starts)
    end
    return S and S.open or {}
end

-- Locate sin los suelos aislados, si hay otro igual de cerca o están muy por debajo de él (el sótano de una ciudad). Los demás
-- se dejan: pueden ser una cima, un canal o una isla de verdad.
local CLOSE, UNDER = 3, 20
function Search.Floors(M, gx, gz)
    local all, least, top = Search.Locate(M, gx, gz), huge, -huge
    local out, live = {}, {}
    for i, s in ipairs(all) do
        live[i] = open(M, floor(s[1] / POLYS))[s[1]] ~= nil
        if live[i] then least, top = math.min(least, s[2]), max(top, s[5]) end
    end
    for i, s in ipairs(all) do if live[i] or s[2] < least - CLOSE and s[5] > top - UNDER then out[#out + 1] = s end end
    return out
end

-- Tira de la cuerda por el corredor: deja solo los giros necesarios (algoritmo del embudo).
function Search.Pull(cross, sx, sz, ex, ez, last)
    -- Al girar en una esquina se pasa por varios cruces que la tocan: vale el polígono del que ya se sale en línea recta.
    local function turn(x, z, i)
        local c = cross[i]
        while c and (c[1] == x and c[2] == z or c[3] == x and c[4] == z) do
            i = i + 1
            c = cross[i]
        end
        return { x, z, c and c.id or last }
    end
    local out = { turn(sx, sz, 1) }
    local ax, az, lx, lz, rx, rz = sx, sz, sx, sz, sx, sz
    local li, ri = 0, 0
    local function area(px, pz, qx, qz, wx, wz) return (qx - px) * (wz - pz) - (qz - pz) * (wx - px) end
    local n = #cross + 1
    local i, guard = 1, 0
    while i <= n do
        guard = guard + 1
        if guard > n * 20 then break end
        local c = cross[i]
        local nlx, nlz, nrx, nrz = ex, ez, ex, ez
        if c then nlx, nlz, nrx, nrz = c[1], c[2], c[3], c[4] end
        local again
        if area(ax, az, rx, rz, nrx, nrz) >= 0 then
            if (ax == rx and az == rz) or area(ax, az, lx, lz, nrx, nrz) < 0 then
                rx, rz, ri = nrx, nrz, i
            else
                out[#out + 1] = turn(lx, lz, li)
                ax, az, i = lx, lz, li
                again = true
            end
        end
        if not again and area(ax, az, lx, lz, nlx, nlz) <= 0 then
            if (ax == lx and az == lz) or area(ax, az, rx, rz, nlx, nlz) > 0 then
                lx, lz, li = nlx, nlz, i
            else
                out[#out + 1] = turn(rx, rz, ri)
                ax, az, i = rx, rz, ri
                again = true
            end
        end
        if again then
            lx, lz, rx, rz, li, ri = ax, az, ax, az, i, i
        end
        i = i + 1
    end
    local b = out[#out]
    if b[1] ~= ex or b[2] ~= ez then out[#out + 1] = { ex, ez, last } end
    return out
end

-- El trazo entero: entre bajada y bajada se tira de la cuerda por separado. Puntos { x, z, polígono, drop }.
function Search.Line(cross, ids, from, to)
    local out, part, x, z = {}, {}, from[1], from[2]
    local drop
    local function close(ex, ez, last)
        local line = Search.Pull(part, x, z, ex, ez, last)
        line[1].drop = drop
        for _, p in ipairs(line) do out[#out + 1] = p end
    end
    for i, c in ipairs(cross) do
        if #c == 4 then
            part[#part + 1] = c
        else
            close(c[2], c[3], ids[i])
            part, x, z, drop = {}, c[4], c[5], c[6]
        end
    end
    close(to[1], to[2], ids[#ids])
    return out
end

-- Coste desde un punto hasta los pasos de sus sectores.
local function toGates(M, spots, forward)
    local G, PX, PZ = Search.Fine(M, spots, nil, nil, nil, forward)
    local out, seen = {}, {}
    for _, s in ipairs(spots) do
        local key = floor(s[1] / POLYS)
        if not seen[key] then
            seen[key] = true
            for _, g in ipairs(M.bySub[key] or {}) do
                for _, id in ipairs({ M.a[g], M.b[g] }) do
                    if G[id] and floor(id / POLYS) == key then
                        local d = G[id] + dist(PX[id], PZ[id], M.x[g], M.z[g]) * CELL
                        if not out[g] or d < out[g] then out[g] = d end
                    end
                end
            end
        end
    end
    -- Coste hasta un sitio de Locate: el de entrar en su polígono más lo que quede dentro.
    local function inside(s)
        local id = s[1]
        return G[id] and G[id] + dist(PX[id], PZ[id], s[3], s[4]) * CELL
    end
    return out, inside
end

-- Suelos de un extremo de enlace: con la altura se descartan los demás pisos.
local function landing(M, x, z, height)
    local all = Search.Locate(M, x, z)
    if not height then return Search.Floors(M, x, z) end
    local out = {}
    for _, s in ipairs(all) do if math.abs(s[5] - height) < 12 then out[#out + 1] = s end end
    return out[1] and out or all
end

-- Cada punto de vuelo o extremo de enlace ocupa siempre el mismo número, detrás de los pasos.
local function slot(M, id) return M.gates + (id > 0 and id or 5000 - id) end

-- Une los puntos de vuelo y los enlaces a los pasos a los que se llega andando y entre sí.
local function attach(M, air)
    if air.P == M.P then return end
    -- Puede quedarse a medias: solo se da por bueno al terminar.
    local extra, spots, nodes = {}, {}, {}
    M.walks = M.walks or {}
    local walks, P = M.walks, M.P
    local function join(a, b, d)
        extra[a] = extra[a] or {}
        table.insert(extra[a], { b, d })
    end
    for _, node in ipairs(air.nodes) do
        local v = slot(M, node.id)
        M.x[v], M.z[v] = Data.ToGrid(node.x, node.y)
        local walk = walks[node.id]
        if not walk then
            walk = { spots = landing(M, M.x[v], M.z[v], node.z) }
            walk.gates = toGates(M, walk.spots)
            walks[node.id] = walk
        end
        spots[v], nodes[v] = walk.spots, node
        for g, d in pairs(walk.gates) do
            -- A un hechizo no se va: se lanza desde donde se esté.
            if not node.spell then join(g, v, d + node.board) end
            join(v, g, d)
        end
    end
    for _, p in ipairs(air.paths) do join(slot(M, air.nodes[p[1]].id), slot(M, air.nodes[p[2]].id), p[3]) end
    air.extra, air.spots, air.slots, air.P = extra, spots, nodes, P
end

-- Camino por la red gruesa. Sin goals, distancias a todos los pasos.
local function coarse(M, starts, goals, tx, tz, air, need, back)
    -- back: los costes son hacia el origen, así que las bajadas (de un solo sentido) no valen.
    -- need: pasos cuya distancia se busca; al tenerlos todos se deja de buscar.
    local missing = 0
    for _ in pairs(need or {}) do missing = missing + 1 end
    local extra, n0 = air and air.extra, M.gates
    -- Volando se avanza más deprisa que andando: la estimación hasta el destino tiene que ser más prudente. Con un
    -- enlace fijo (un portal, un barco) cuenta además lo que falta desde el embarque.
    local SCALE = air and CELL * air.k or CELL
    local hops = {}
    if tx and air then
        for i, h in ipairs(air.hops) do
            local ax, az = Data.ToGrid(h[1], h[2])
            local bx, bz = Data.ToGrid(h[3], h[4])
            hops[i] = { ax, az, bx, bz, h[5], h[5] + dist(bx, bz, tx, tz) * SCALE }
        end
        for _ = 1, 3 do
            for _, h in ipairs(hops) do
                for _, o in ipairs(hops) do h[6] = math.min(h[6], h[5] + dist(h[3], h[4], o[1], o[2]) * SCALE + o[6]) end
            end
        end
        for i = #hops, 1, -1 do
            if hops[i][6] >= dist(hops[i][1], hops[i][2], tx, tz) * SCALE then table.remove(hops, i) end
        end
    end
    local function left(x, z)
        local best = dist(x, z, tx, tz) * SCALE
        for i = 1, #hops do
            local h = hops[i]
            local d = dist(x, z, h[1], h[2]) * SCALE + h[6]
            if d < best then best = d end
        end
        return best
    end
    local G, from, done, heap = {}, {}, {}, NS.Heap()
    local X, Z, first, to, len = M.x, M.z, M.first, M.to, M.len
    local falls = not back and M.P.falls and M.falls
    for g, d in pairs(starts) do
        G[g] = d
        heap.push(tx and d + left(X[g], Z[g]) or d, g)
    end
    local best, last, count = huge, nil, 0
    while true do
        local f, g = heap.pop()
        if not g or f >= best then break end
        if not done[g] then
            done[g] = true
            count = count + 1
            if count % 64 == 0 then NS.Pause() end
            local d = G[g]
            if need and need[g] then
                missing = missing - 1
                if missing == 0 then break end
            end
            if goals and goals[g] and d + goals[g] < best then best, last = d + goals[g], g end
            for _, e in ipairs(extra and extra[g] or {}) do
                local o, n = e[1], d + e[2]
                if not done[o] and (not G[o] or n < G[o]) then
                    G[o], from[o] = n, g
                    heap.push(tx and n + left(X[o], Z[o]) or n, o)
                end
            end
            for _, e in ipairs(falls and falls[g] or {}) do
                local o, n = e[1], d + e.len
                if not done[o] and (not G[o] or n < G[o]) then
                    G[o], from[o] = n, g
                    heap.push(tx and n + left(X[o], Z[o]) or n, o)
                end
            end
            for k = g <= n0 and first[g] or 1, g <= n0 and first[g + 1] - 1 or 0 do
                local o = to[k]
                local n = d + len[k]
                if not done[o] and (not G[o] or n < G[o]) then
                    G[o], from[o] = n, g
                    heap.push(tx and n + left(X[o], Z[o]) or n, o)
                end
            end
        end
    end
    if not goals then return G end
    if not last then return end
    local path = { last }
    while from[path[1]] do table.insert(path, 1, from[path[1]]) end
    return best, path, G
end

local function corridor(M, spots, path, to, air)
    local allowed = {}
    for _, s in ipairs(spots) do allowed[floor(s[1] / POLYS)] = true end
    for i = 1, to do
        if path[i] <= M.gates then
            allowed[floor(M.a[path[i]] / POLYS)] = true
            allowed[floor(M.b[path[i]] / POLYS)] = true
        else
            for _, s in ipairs(air.spots[path[i]]) do allowed[floor(s[1] / POLYS)] = true end
        end
    end
    return allowed
end

-- El paso entre dos sectores se elige por su punto medio, que puede no ser el mejor: se mira también en los de al lado.
local function widen(M, allowed)
    local wide = {}
    for key in pairs(allowed) do
        for dx = -65536, 65536, 65536 do
            for dz = -1, 1 do if M.bySub[key + dx + dz] then wide[key + dx + dz] = true end end
        end
    end
    return wide
end

local DETAIL = 700
local BESIDE = 1000     -- yardas: tan cerca de donde deja un hechizo no se propone lanzarlo

-- Lo que cuesta salir hacia un punto de vuelo o de llegada de un hechizo; go: lo que se anda hasta él.
local function depart(node, x, y, go)
    if node.spell then return sqrt((node.x - x) ^ 2 + (node.y - y) ^ 2) > BESIDE and node.board or nil end
    return go and go + node.board
end

-- Piso en el que está el jugador cuando hay varios (el juego no da la altura): el que sigue al último conocido, floor =
-- { id, x, y }. Al empezar a cielo abierto (top), el más alto. Devuelve la lista de Locate, recortada si se puede decidir.
local function settle(M, S, start, gx, gz)
    if not start then return S end
    local inside = 0
    for _, s in ipairs(S) do if s[2] == 0 then inside = inside + 1 end end
    local last = start.floor
    if last then
        local x, z = Data.ToGrid(last.x, last.y)
        local allowed = { [floor(last.id / POLYS)] = true }
        for _, s in ipairs(S) do allowed[floor(s[1] / POLYS)] = true end
        local G = Search.Fine(M, { { last.id, 0, x, z } }, nil, allowed, (dist(x, z, gx, gz) * CELL * 3 + 15) * 6, true)
        local out, good = {}, false
        for _, s in ipairs(S) do
            if G[s[1]] then
                out[#out + 1] = s
                good = good or s[2] < 1
            end
        end
        if good then return out, #out < #S end
    elseif start.top and inside > 1 then
        local best
        for _, s in ipairs(S) do if s[2] == 0 and (not best or s[5] > best[5]) then best = s end end
        return { best }, true
    end
    return S
end

-- Ruta entre dos puntos del mundo. Devuelve { points = { {x, y} … }, yards, detail }: los puntos hasta
-- «detail» siguen el terreno; los siguientes son los pasos gruesos, que se afinan al acercarse.
-- air (Taxi:Air) permite volar y usar enlaces: el punto de llegada lleva fly = su id. start: { floor, top } para acertar el
-- piso, o { spots } con los suelos de salida ya sabidos.
function Search.Route(map, ax, ay, bx, by, detail, air, start)
    local M = Data.Map(map)
    if not M then return nil, "map" end
    Data.Weigh(M, NS.Risk:Profile(M))
    local gx, gz = Data.ToGrid(ax, ay)
    local hx, hz = Data.ToGrid(bx, by)
    local S, E = Search.Floors(M, gx, gz), Search.Floors(M, hx, hz)
    if not S[1] then return nil, "start" end
    local narrowed
    if start and start.spots then S = start.spots else S, narrowed = settle(M, S, start, gx, gz) end
    if not E[1] then return nil, "goal" end
    for _, e in ipairs(E) do e[2] = e[2] * OFF end
    local out, inside = toGates(M, S, true)
    local back, around = toGates(M, E)
    local direct = huge
    for _, e in ipairs(E) do
        local d = inside(e)
        if d then direct = math.min(direct, d + e[2] * 2) end
    end
    if air then
        attach(M, air)
        for v, node in pairs(air.slots) do
            for _, s in ipairs(air.spots[v]) do
                local go, come = depart(node, ax, ay, inside(s)), around(s)
                if go then out[v] = math.min(out[v] or huge, go) end
                if come then back[v] = math.min(back[v] or huge, come) end
            end
        end
    end
    local yards, path, reached = coarse(M, out, back, hx, hz, air)
    local cast = yards and yards < direct and path[1] > M.gates and air.slots[path[1]]
    if cast and cast.spell then
        -- Desde donde deja el hechizo es otro viaje.
        local rest, why = Search.Route(map, cast.x, cast.y, bx, by, detail, air, { spots = air.spots[path[1]] })
        if not rest then return nil, why end
        rest.points[1].fly = cast.id
        table.insert(rest.points, 1, { ax, ay })
        rest.detail, rest.yards, rest.ids = rest.detail + 1, rest.yards + cast.board, nil
        return rest
    end
    -- El piso deducido no lleva a ninguna parte: se prueba con todos.
    if narrowed and not yards and direct == huge then return Search.Route(map, ax, ay, bx, by, detail, air) end
    if not yards and direct == huge then
        -- Sitio aislado (una cima, una isla): se lleva al jugador al paso alcanzable más próximo.
        local best, gate = huge, nil
        local mine, theirs = coarse(M, out, nil, nil, nil, air), coarse(M, back, nil, nil, nil, air, nil, true)
        local a, b = 0, 0
        for _ in pairs(mine) do a = a + 1 end
        for _ in pairs(theirs) do b = b + 1 end
        -- Ya se le sacó una vez y desde allí tampoco se llega.
        if a < b and start and start.out then return nil, "path" end
        if a < b then
            -- El aislado es el jugador (un canal, un tejado): sale en línea recta hacia el paso que mejor le venga.
            for g, d in pairs(theirs) do
                d = d + dist(M.x[g], M.z[g], gx, gz) * CELL * 3
                if g <= M.gates and d < best then best, gate = d, g end
            end
            local x, y = Data.ToWorld(M.x[gate], M.z[gate])
            local route, why = Search.Route(map, x, y, bx, by, detail, air, { out = true, spots = { { M.a[gate], 0, M.x[gate], M.z[gate] } } })
            if route then
                table.insert(route.points, 1, { ax, ay })
                route.detail, route.partial = route.detail + 1, true
                route.yards = route.yards + dist(M.x[gate], M.z[gate], gx, gz) * CELL
            end
            return route, why
        end
        for g in pairs(mine) do
            local d = dist(M.x[g], M.z[g], hx, hz)
            if d < best then best, gate = d, g end
        end
        if not gate or best >= dist(gx, gz, hx, hz) then return nil, "path" end
        local x, y = Data.ToWorld(M.x[gate], M.z[gate])
        local route, why = Search.Route(map, ax, ay, x, y, detail, air, start)
        if route then
            route.partial = true
            route.points[#route.points + 1] = { bx, by }
            route.yards = route.yards + best * CELL
            if route.detail == #route.points - 1 then route.detail = #route.points end
        end
        return route, why
    end
    local cut, last, goals = 0, nil, E
    local board
    if yards and yards < direct then
        last = #path
        for i = 1, #path do
            if path[i] > M.gates and path[i + 1] and path[i + 1] > M.gates then board = i last = i break end
            if reached[path[i]] > (detail or DETAIL) then last = i break end
        end
        cut = last
        if board then
            goals = air.spots[path[board]]
        elseif last < #path then
            local g = path[last]
            goals = { { M.a[g], 0, M.x[g], M.z[g] }, { M.b[g], 0, M.x[g], M.z[g] } }
        end
    end
    local allowed = corridor(M, S, path or {}, cut, air)
    if goals == E then for _, e in ipairs(E) do allowed[floor(e[1] / POLYS)] = true end end
    allowed = widen(M, allowed)
    local cost, cross, ids, from, to = Search.Fine(M, S, goals, allowed)
    local points = {}
    if cost then
        local line = Search.Line(cross, ids, from, to)
        if NS.Polish and not Search.rough then line = NS.Polish.Run(M, line, allowed) end
        for _, p in ipairs(line) do
            local x, y = Data.ToWorld(p[1], p[2])
            points[#points + 1] = { x, y, drop = p.drop }
        end
    elseif goals == E then
        return nil, "path"
    end
    local n = #points
    local total = cost or 0
    if goals ~= E then
        total = total + yards - (cost and reached[path[last]] or 0)
        local i = last + 1
        local spots
        while board and path[i] and path[i] > M.gates do
            local node = air.slots[path[i]]
            spots = air.spots[path[i]]
            points[#points + 1] = { node.x, node.y, fly = node.id, floor = spots[1] and spots[1][1] }
            i = i + 1
        end
        local rest = board and Search.Route(map, points[#points][1], points[#points][2], bx, by, detail, air, { spots = spots })
        if rest then
            for k = 2, #rest.points do points[#points + 1] = rest.points[k] end
            total = total - (yards - reached[path[i - 1]]) + rest.yards
        else
            for k = i, #path do
                if path[k] <= M.gates then points[#points + 1] = { Data.ToWorld(M.x[path[k]], M.z[path[k]]) } end
            end
            points[#points + 1] = { Data.ToWorld(E[1][3], E[1][4]) }
        end
    end
    -- El destino puede estar fuera del suelo (sobre un tejado, en un risco): el último paso va directo a él.
    local e = points[#points]
    if e and dist(e[1], e[2], bx, by) > 2 then
        points[#points + 1] = { bx, by, off = true }
        if n == #points - 1 then n = #points end
    end
    return { points = points, detail = n, yards = total, ids = ids }
end

-- Coste desde un punto a cada destino de una lista { {x, y} … }; math.huge si no se llega. air: como en Route.
function Search.Distances(map, ax, ay, list, air)
    local M = Data.Map(map)
    if not M then return end
    Data.Weigh(M, NS.Risk:Profile(M))
    local S = Search.Floors(M, Data.ToGrid(ax, ay))
    local out, inside = toGates(M, S, true)
    if air then
        attach(M, air)
        for v, node in pairs(air.slots) do
            for _, s in ipairs(air.spots[v]) do
                local go = depart(node, ax, ay, inside(s))
                if go then out[v] = math.min(out[v] or huge, go) end
            end
        end
    end
    local res, need, ends = {}, {}, {}
    local back = M.back or {}
    M.back = back
    for i, p in ipairs(list) do
        local key = p[1] .. ":" .. p[2]
        local b = back[key]
        if not b then
            local E = Search.Floors(M, Data.ToGrid(p[1], p[2]))
            b = { (toGates(M, E)), E }
            back[key] = b
        end
        ends[i] = b
        for g in pairs(b[1]) do need[g] = true end
    end
    local G = coarse(M, out, nil, nil, nil, air, need)
    for i in ipairs(list) do
        local b = ends[i]
        local best = huge
        for _, e in ipairs(b[2]) do
            local d = inside(e)
            if d then best = math.min(best, d + e[2] * 2) end
        end
        for g, d in pairs(b[1]) do if G[g] and G[g] + d < best then best = G[g] + d end end
        res[i] = best
    end
    return res
end
