local _, NS = ...

-- Lo que cuesta ir de cada sitio a los demás (andando, volando o en barco, con el peligro incluido), para ordenar un
-- recorrido. Se calcula sitio a sitio y sin prisa: mientras falte algo, quien pregunta usa la línea recta.
local Survey = {}
NS.Survey = Survey

local Nav = _G.Trailwise
local rows, count = {}, 0       -- rows[clave][otra clave] = coste
local list, pending, map = {}, {}, nil
local job, done
local mark                      -- fila de la posición del jugador { x, y, row }
local NEAR = 100                -- hasta esta distancia de donde se midió, la fila del jugador sigue valiendo

local function key(x, y) return string.format("%.0f:%.0f", x, y) end
Survey.Key = key

function Survey:Forget() rows, count, mark, job, pending = {}, 0, nil, nil, {} end

local function run(x, y, points, store)
    return coroutine.create(function()
        local air = NS.Taxi and NS.Taxi:Air(map, Nav:Get("flights"))
        local costs = NS.Search.Distances(map, x, y, points, air)
        local row = {}
        for i, p in ipairs(points) do
            local cost = costs and costs[i]
            -- Sin camino: muy lejos, pero comparable.
            if cost == math.huge then cost = math.sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2) * 3 end
            row[p[3]] = cost
        end
        store(row)
    end)
end

-- points: { { x, y } … } entre los que se va a preguntar; me: posición del jugador. fn se llama cuando ya está todo.
function Nav:Survey(where, points, me, fn)
    if not self:Has(where) then return end
    if map ~= where or count > 400 then Survey:Forget() end
    map, list, pending = where, {}, {}
    for _, p in ipairs(points) do
        local k = key(p[1], p[2])
        local one = { p[1], p[2], k }
        list[#list + 1] = one
        if not rows[k] then pending[#pending + 1] = one end
    end
    if pending[1] then done = fn end
    if list[1] and me and (not mark or mark.map ~= where or math.abs(mark.x - me.x) + math.abs(mark.y - me.y) > NEAR * 0.6) then
        table.insert(pending, 1, { me.x, me.y, "me" })
    end
    if pending[1] then self:Wake() end
end

-- Coste entre dos sitios ya medidos (claves de Survey.Key); a nil, desde el jugador.
function Nav:Cost(a, b)
    if not a then
        local row = mark and mark.row
        return row and row[b]
    end
    local row = rows[a]
    local cost = row and row[b]
    if cost then return cost end
    row = rows[b]
    return row and row[a]
end

Nav.CostKey = key

-- Un paso de trabajo; cierto si queda más.
function Survey:Step()
    if not job then
        local one = table.remove(pending, 1)
        if not one then return false end
        if one[3] == "me" then
            job = run(one[1], one[2], list, function(row) mark = { x = one[1], y = one[2], map = map, row = row } end)
        elseif rows[one[3]] then
            return true
        else
            job = run(one[1], one[2], list, function(row)
                rows[one[3]] = row
                count = count + 1
            end)
        end
    end
    local ok, why = NS.Step(job)
    if coroutine.status(job) ~= "dead" then return true end
    job = nil
    if not ok then Survey.problem = why end
    if not pending[1] and done then
        local fn = done
        done = nil
        fn()
    end
    return pending[1] ~= nil
end

function Survey:Busy() return job ~= nil or pending[1] ~= nil end
