local _, NS = ...

-- Datos de un mapa: la red gruesa de pasos y el detalle por sectores, que se descomprime solo al usarlo.
-- Formato: tools/navegador/empaquetar.mjs. Coordenadas internas en celdas: gx crece al norte, gz al este.
local Data = {}
NS.Data = Data

local byte, floor, min, max, abs = string.byte, math.floor, math.min, math.max, math.abs
local TILE = 1600 / 3
local CELL = TILE / 768
local CLIMB = 1.6
Data.CELL = CELL
Data.POLYS = 8192

function Data.ToGrid(x, y) return (x / TILE + 32) * 768, (32 - y / TILE) * 768 end
function Data.ToWorld(gx, gz) return (gx / 768 - 32) * TILE, (32 - gz / 768) * TILE end

function Data.Unpack(text)
    return C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(text), Enum.CompressionMethod.Deflate)
end

local function reader(s)
    local at = 1
    local R = { text = s }
    function R.skip(n) at = at + n return at - n end
    function R.u8(n)
        local out = {}
        for i = 1, n do out[i] = byte(s, at + i - 1) end
        at = at + n
        return out
    end
    function R.u16(n, add)
        local out, sum = {}, 0
        for i = 1, n do
            local v = byte(s, at + i - 1) + byte(s, at + n + i - 1) * 256
            if add then
                sum = (sum + v) % 65536
                v = sum
            end
            out[i] = v
        end
        at = at + n * 2
        return out
    end
    return R
end

local maps = {}

-- Lo llama cada archivo de datos.
-- version: 2 añade las bajadas y lo que se nada en cada enlace; los archivos anteriores siguen valiendo.
function Data.Register(map, net, tiles, version)
    maps[map] = { id = map, packed = net, tiles = tiles, version = version or 1, subs = {}, count = 0 }
end

function Data.Has(map) return maps[map] ~= nil end

function Data.Map(map)
    local M = maps[map]
    if not M or M.gates then return M end
    local R = reader(Data.Unpack(M.packed))
    local h = R.u16(4)
    local n, m = h[1], h[2] + h[3] * 65536
    local x, z, y = R.u16(n, true), R.u16(n, true), R.u16(n, true)
    NS.Pause()
    local ends = {}
    local bySub = {}
    for side = 1, 2 do
        local sx, sz, p = R.u16(n, true), R.u16(n, true), R.u16(n, true)
        local id = {}
        for i = 1, n do
            local s = sx[i] * 65536 + sz[i]
            id[i] = s * Data.POLYS + p[i]
            local l = bySub[s]
            if not l then l = {} bySub[s] = l end
            l[#l + 1] = i
        end
        ends[side] = id
        NS.Pause()
    end
    for i = 1, n do if y[i] >= 32768 then y[i] = y[i] - 65536 end end
    local from, step = R.u16(m, true), R.u16(m)
    -- Los costes se quedan como texto: se leen al fijar el perfil de peligro (Data.Weigh).
    local near, far = R.skip(m * 2), R.skip(m * 2)
    local lx, lz, level = R.u16(h[4], true), R.u16(h[4], true), {}
    for i, v in ipairs(R.u8(h[4])) do level[lx[i] * 65536 + lz[i]] = v end
    NS.Pause()
    local swum, falls
    if M.version > 1 then
        swum = R.skip(m * 2)
        local k = R.u16(1)[1]
        local fa, fb, fn, ff = R.u16(k, true), R.u16(k, true), R.u16(k), R.u16(k)
        falls = {}
        for i = 1, k do
            local a = fa[i] + 1
            falls[a] = falls[a] or {}
            table.insert(falls[a], { fb[i] + 1, near = fn[i] / 2, far = ff[i] / 2 })
        end
    end
    local first, to, edge, sector = {}, {}, {}, {}
    for i = 1, n + 1 do first[i] = 0 end
    for i = 1, m do
        local a = from[i] + 1
        local b = a + step[i]
        first[a], first[b] = first[a] + 1, first[b] + 1
    end
    local sum = 1
    for i = 1, n + 1 do first[i], sum = sum, sum + first[i] end
    NS.Pause()
    local at = {}
    for i = 1, n do at[i] = first[i] end
    for i = 1, m do
        local a = from[i] + 1
        local b = a + step[i]
        to[at[a]], edge[at[a]], at[a] = b, i, at[a] + 1
        to[at[b]], edge[at[b]], at[b] = a, i, at[b] + 1
        -- El enlace va por dentro del sector que comparten sus dos pasos.
        local s, t, u = floor(ends[1][a] / Data.POLYS), floor(ends[1][b] / Data.POLYS), floor(ends[2][b] / Data.POLYS)
        sector[i] = (s == t or s == u) and s or floor(ends[2][a] / Data.POLYS)
    end
    M.gates, M.x, M.z, M.y, M.a, M.b, M.bySub, M.first, M.to = n, x, z, y, ends[1], ends[2], bySub, first, to
    M.edge, M.sector, M.level, M.costs, M.near, M.far, M.edges = edge, sector, level, R.text, near, far, m
    M.swum, M.falls = swum, falls
    -- Hasta aquí la lectura puede quedarse a medias si se abandona la búsqueda.
    M.packed = nil
    return M
end

-- Fija lo que cuesta cada enlace según el perfil: P.off[nivel] encarece salirse del camino y P.mult[nivel], el sitio entero;
-- P.shun[sector] encarece además unos sectores concretos.
function Data.Weigh(M, P)
    if M.P == P then return end
    local s, m, near, far = M.costs, M.edges, M.near, M.far
    local off, mult, shun, level, sector = P.off, P.mult, P.shun, M.level, M.sector
    local cost, len = {}, {}
    -- La red está calculada con el nado a 2,5; aquí se corrige con lo que le cuesta a este personaje.
    local swum, crowd, extra = M.swum, P.crowd, P.swim - 2.5
    for i = 1, m do
        local a, b = near + i - 1, far + i - 1
        local k = sector[i]
        local l = level[k] or 0
        cost[i] = (byte(s, a) + byte(s, a + m) * 256 + (byte(s, b) + byte(s, b + m) * 256) * (off[l] - 1) / 1.5) / 2
        if swum and extra ~= 0 then
            local w = byte(s, swum + i - 1) + byte(s, swum + m + i - 1) * 256
            if w > 0 then cost[i] = cost[i] + w * max(extra, off[l] - 2.5) end
        end
        cost[i] = cost[i] * mult[l] * (shun[k] or 1)
        -- El peligro se suma, no multiplica: cuesta lo mismo por el camino que campo a través.
        if crowd and crowd[k] then cost[i] = cost[i] + (byte(s, a) + byte(s, a + m) * 256) / 2 * crowd[k] end
        if i % 4000 == 0 then NS.Pause() end
    end
    for i, e in ipairs(M.edge) do
        len[i] = cost[e]
        if i % 8000 == 0 then NS.Pause() end
    end
    for a, list in pairs(M.falls or {}) do
        local k = floor(M.a[a] / Data.POLYS)
        local l = level[k] or 0
        for _, e in ipairs(list) do
            e.len = (e.near + (e.far - e.near) * (off[l] - 1) / 1.5) * mult[l] * (shun[k] or 1) + e.near * (crowd and crowd[k] or 0)
        end
    end
    -- Lo calculado con otro perfil ya no vale.
    M.P, M.len, M.walks, M.back = P, len, nil, nil
end

local function readSub(R, tx, tz, version)
    local k = R.u8(1)[1]
    local h = R.u16(version > 1 and 6 or 5)
    local nv, np, ni, nj, low = h[1], h[2], h[3], h[4], h[5]
    if low >= 32768 then low = low - 65536 end
    local sx, sz = tx * 3 + floor(k / 3), tz * 3 + k % 3
    local S = { key = sx * 65536 + sz, sx = sx, sz = sz, n = np, links = {} }
    local X, Z, Y = R.u16(nv, true), R.u16(nv, true), R.u16(nv, true)
    for i = 1, nv do X[i], Z[i], Y[i] = X[i] + sx * 256, Z[i] + sz * 256, Y[i] / 4 + low end
    local head, idx = R.u8(np), R.u16(ni, true)
    local jp, je, jo = R.u16(nj, true), R.u8(nj), R.u16(nj, true)
    -- Bajadas de un solo sentido, por polígono: { id de abajo, x, z del borde, x, z de llegada, yardas de desnivel }.
    local falls
    if (h[6] or 0) > 0 then
        local n = h[6]
        local fp, fs, fo = R.u16(n, true), R.u8(n), R.u16(n)
        local ax, az, bx, bz, fall = R.u16(n), R.u16(n), R.u16(n), R.u16(n), R.u8(n)
        falls = {}
        for i = 1, n do
            local s = (sx + floor(fs[i] / 3) - 1) * 65536 + sz + fs[i] % 3 - 1
            falls[fp[i]] = falls[fp[i]] or {}
            table.insert(falls[fp[i]], { s * Data.POLYS + fo[i], ax[i] / 8 + sx * 256, az[i] / 8 + sz * 256,
                bx[i] / 8 + (sx - 1) * 256, bz[i] / 8 + (sz - 1) * 256, fall[i] / 10 })
        end
    end
    -- «ranura»: índice de cada arista; first[p] es la primera del polígono p (que se cuenta desde 0).
    local first, area, near, open = { [0] = 1 }, {}, {}, {}
    local base = S.key * Data.POLYS
    local at = 1
    for p = 0, np - 1 do
        local b = head[p + 1]
        area[p] = b % 16
        local n = floor(b / 16)
        for e = 0, n - 1 do
            local i, j = idx[at + e] + 1, idx[at + (e + 1) % n] + 1
            local key = i < j and i * 65536 + j or j * 65536 + i
            local o = open[key]
            if o then
                near[at + e], near[o[1]] = base + o[2], base + p
                open[key] = nil
            else
                open[key] = { at + e, p }
            end
        end
        at = at + n
        first[p + 1] = at
    end
    for i = 1, ni do idx[i] = idx[i] + 1 end
    local jumps
    for i = 1, nj do
        local side = je[i] % 16
        local slot = first[jp[i]] + floor(je[i] / 16)
        local s = (sx + floor(side / 3) - 1) * 65536 + sz + side % 3 - 1
        jumps = jumps or {}
        jumps[slot] = jumps[slot] or {}
        table.insert(jumps[slot], s * Data.POLYS + jo[i])
    end
    -- Aristas sueltas sobre el borde del sector, por lado: 1 sur, 2 norte, 3 oeste, 4 este.
    local rim = { {}, {}, {}, {} }
    for _, o in pairs(open) do
        local slot, p = o[1], o[2]
        local j = slot + 1 < first[p + 1] and slot + 1 or first[p]
        local a, b = idx[slot], idx[j]
        local side = X[a] == X[b] and (X[a] == sx * 256 and 1 or X[a] == sx * 256 + 256 and 2)
            or Z[a] == Z[b] and (Z[a] == sz * 256 and 3 or Z[a] == sz * 256 + 256 and 4)
        if side then
            local L = side <= 2 and Z or X
            if L[a] > L[b] then a, b = b, a end
            table.insert(rim[side], { slot, p, L[a], L[b], Y[a], Y[b] })
        end
    end
    S.X, S.Z, S.Y, S.idx, S.first, S.area, S.near, S.jumps, S.rim = X, Z, Y, idx, first, area, near, jumps, rim
    S.falls = falls
    return S
end

local KEEP = 150

local function forget(M)
    local list = {}
    for _, S in pairs(M.subs) do if S then list[#list + 1] = S.used end end
    table.sort(list)
    local limit = list[floor(#list / 2)] or 0
    for k, S in pairs(M.subs) do
        if not S or S.used <= limit then M.subs[k] = nil end
    end
    M.count = 0
    for _, S in pairs(M.subs) do
        M.count = M.count + 1
        S.cross, S.links = nil, {}
    end
end

-- No hay ninguna búsqueda a medias: se pueden soltar los sectores menos usados.
function Data.Idle(map)
    local M = maps[map]
    if M and M.count > KEEP then forget(M) end
end

local clock = 0

function Data.Sub(M, s)
    local S = M.subs[s]
    if S == nil then
        local sx, sz = floor(s / 65536), s % 65536
        local tx, tz = floor(sx / 3), floor(sz / 3)
        local text = M.tiles[tx * 64 + tz]
        if text then
            local R = reader(Data.Unpack(text))
            for _ = 1, R.u8(1)[1] do
                local one = readSub(R, tx, tz, M.version)
                if not M.subs[one.key] then
                    one.used = clock
                    M.subs[one.key] = one
                    M.count = M.count + 1
                end
                NS.Pause()
            end
        end
        S = M.subs[s] or false
        M.subs[s] = S
    end
    if S then
        clock = clock + 1
        S.used = clock
    end
    return S or nil
end

-- Une las aristas del borde común de dos sectores vecinos ya cargados. side: lado de A que toca a B.
function Data.Link(A, B, side)
    if A.links[side] then return end
    local back = side % 2 == 1 and side + 1 or side - 1
    A.links[side], B.links[back] = true, true
    A.cross, B.cross = A.cross or {}, B.cross or {}
    for _, a in ipairs(A.rim[side]) do
        for _, b in ipairs(B.rim[back]) do
            local lo, hi = max(a[3], b[3]), min(a[4], b[4])
            if hi - lo >= 1 then
                local function off(t)
                    return abs(a[5] + (a[6] - a[5]) * (t - a[3]) / (a[4] - a[3]) - b[5] - (b[6] - b[5]) * (t - b[3]) / (b[4] - b[3]))
                end
                if min(off(lo), off(hi)) <= CLIMB or off((lo + hi) / 2) <= min(5, CLIMB + (hi - lo) * CELL * 0.1) then
                    local ca, cb = A.cross[a[1]] or {}, B.cross[b[1]] or {}
                    A.cross[a[1]], B.cross[b[1]] = ca, cb
                    ca[#ca + 1] = { B.key * Data.POLYS + b[2], lo, hi }
                    cb[#cb + 1] = { A.key * Data.POLYS + a[2], lo, hi }
                end
            end
        end
    end
end
