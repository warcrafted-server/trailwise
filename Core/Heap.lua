local _, NS = ...

-- Montículo binario con dos listas paralelas: no crea una tabla por elemento.
function NS.Heap()
    local K, V, n = {}, {}, 0
    local H = {}
    function H.push(k, v)
        n = n + 1
        local i = n
        while i > 1 do
            local p = (i - i % 2) / 2
            if K[p] <= k then break end
            K[i], V[i] = K[p], V[p]
            i = p
        end
        K[i], V[i] = k, v
    end
    function H.pop()
        if n == 0 then return end
        local k, v = K[1], V[1]
        local lk, lv = K[n], V[n]
        K[n], V[n] = nil, nil
        n = n - 1
        if n > 0 then
            local i = 1
            while true do
                local c = i * 2
                if c > n then break end
                if c < n and K[c + 1] < K[c] then c = c + 1 end
                if K[c] >= lk then break end
                K[i], V[i] = K[c], V[c]
                i = c
            end
            K[i], V[i] = lk, lv
        end
        return k, v
    end
    return H
end

-- Reparto del trabajo: dentro de una tarea, cede el fotograma al agotar su parte de tiempo.
local BUDGET = 4
local started, running = 0, nil
function NS.Pause()
    if running and debugprofilestop() - started > BUDGET then coroutine.yield() end
end

function NS.Step(co)
    started, running = debugprofilestop(), co
    local ok, a, b = coroutine.resume(co)
    running = nil
    return ok, a, b
end
