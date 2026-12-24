-- Análisis estático del Lua del addon. Lo ejecuta el CI (tests.yml); en local: luacheck .
std = "lua51"
max_line_length = false
-- La API del juego la pone el cliente; las pruebas y las herramientas no son código del addon.
exclude_files = { "tests/", "tools/", "dist/", "Maps/", ".git/" }
ignore = {
    "11.", -- las globales las vigila tests/run.py; las del cliente son demasiadas para listarlas
    "212", -- argumento sin usar (los manejadores de eventos reciben los que da el cliente)
    "213", -- variable de bucle sin usar
    "211/ADDON", -- el nombre del addon que el cliente pasa a cada archivo no siempre se usa
}
