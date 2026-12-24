local _, NS = ...

-- Texto en el idioma del juego: español o, para todos los demás, inglés.
local spanish = GetLocale():match("^es") ~= nil
function NS.T(es, en) return spanish and es or en end
