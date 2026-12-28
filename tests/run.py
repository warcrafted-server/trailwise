#!/usr/bin/env python3
"""Pruebas del addon fuera del juego: sintaxis, TOC, idiomas, notas y los tests de Lua (con lupa)."""
from pathlib import Path
import os
import re
import subprocess
import sys

try:
    from lupa.lua51 import LuaRuntime
except ImportError as exc:
    raise SystemExit("Falta lupa.lua51; instala el paquete lupa (pip install lupa) para ejecutar las pruebas.") from exc

root = Path(__file__).resolve().parents[1]
nombre = next(p.stem for p in sorted(root.glob("*.toc")) if not p.stem.endswith("Dev"))
# Con «resto», sin las pruebas de los demás archivos: quien lo llama las lanza aparte, a la vez.
for test_file in [] if "resto" in sys.argv else sorted((root / "tests").glob("test_*.py")):
    subprocess.run([sys.executable, str(test_file)], cwd=root, check=True)

# TOC y versión
toc = (root / f"{nombre}.toc").read_text(encoding="utf-8")
version = (root / "VERSION").read_text(encoding="utf-8").strip()
toc_version = re.search(r"^## Version: (.+)$", toc, re.M).group(1)
assert version == toc_version, (version, toc_version)
dev_toc = subprocess.run([sys.executable, str(root / "tools" / "toc_dev.py"), "--check"],
                         cwd=root, capture_output=True, text=True)
assert dev_toc.returncode == 0, dev_toc.stderr or dev_toc.stdout

# Notas, cola de publicación y CHANGELOG de esta versión
assert (root / "docs" / "notas" / f"{version}.md").is_file(), f"Falta docs/notas/{version}.md"
cola = (root / "docs" / "PUBLICACIONES.md").read_text(encoding="utf-8")
assert re.search(rf"^\| {re.escape(version)} \|", cola, re.M), f"{version} no está en docs/PUBLICACIONES.md"
changelog = subprocess.run([sys.executable, str(root / "tools" / "notas_release.py"), "--comprobar"],
                           cwd=root, capture_output=True, text=True)
assert changelog.returncode == 0, changelog.stderr or changelog.stdout

# Todo el Lua está en el TOC y compila
listed = set(line.strip() for line in toc.splitlines() if line.strip().endswith(".lua"))
dirs = ["Core", "Locales", "Data", "State", "Engine", "UI", "Modules", "Route"]
sources = {str(path.relative_to(root)).replace("\\", "/") for folder in dirs
           if (root / folder).exists() for path in (root / folder).rglob("*.lua")}
assert sources <= listed, f"Lua no listado en TOC: {sorted(sources - listed)}"
assert all((root / path).is_file() for path in listed), f"El TOC lista archivos que no existen: {sorted(p for p in listed if not (root / p).is_file())}"
for source in sources:
    code = (root / source).read_text(encoding="utf-8")
    lua = LuaRuntime(unpack_returned_tuples=True)
    compiled, error = lua.eval("function(s) local fn, err = loadstring(s); return fn ~= nil, err end")(code)
    assert compiled, f"Error de sintaxis en {source}: {error}"

# Codificación
for path in list(root.rglob("*.lua")) + list(root.rglob("*.md")):
    partes = path.relative_to(root).parts
    if partes[0] == "dist" or any(parte.startswith(".") for parte in partes):
        continue
    texto = path.read_text(encoding="utf-8")
    assert "Ã" not in texto and "�" not in texto, f"Acentos mal codificados en {path.relative_to(root).as_posix()}"

# Globales: solo las del addon
permitidas = {nombre, f"{nombre}DB", f"{nombre}CharDB", f"{nombre}_OnCompartmentClick", "SLASH_TRAILWISE1", "SLASH_TRAILWISEOPTIONS1", "TomTom", "CampfireAsked", "CampfireData", "TrailwiseDB"}
for source in sources:
    code = (root / source).read_text(encoding="utf-8")
    creadas = set(re.findall(r"^\s*(?:function )?_G\.(\w+)\s*(?:=[^=]|\()", code, re.M))
    assert creadas <= permitidas, f"Globales no permitidas en {source}: {sorted(creadas - permitidas)}"

# Los mapas llevan la misma versión que el addon
cargados = re.findall(r'\[(\d+)\] = "(\w+)"', re.search(r"local MAPS = (.+)", (root / "Core" / "Guide.lua").read_text(encoding="utf-8")).group(1))
assert sorted(f"{nombre}_Map_{lugar}" for _, lugar in cargados) == sorted(m.name for m in (root / "Maps").iterdir()), "carpetas de mapas"
for numero, lugar in cargados:
    with (root / "Maps" / f"{nombre}_Map_{lugar}" / "Data.lua").open(encoding="latin-1") as datos:
        assert f"{nombre}.Register({numero}," in datos.read(400), f"{lugar} no es el mapa {numero}"
for mapa in sorted((root / "Maps").iterdir()):
    cabecera = (mapa / f"{mapa.name}.toc").read_text(encoding="utf-8")
    assert f"## Version: {version}\n" in cabecera, mapa.name
    assert f"## Category: Campfire Addons\n## Group: {nombre}\n" in cabecera, f"{mapa.name}: fuera del grupo en la lista de addons"
    assert f"move-folders" in (root / ".pkgmeta").read_text(encoding="utf-8") and f"/{mapa.name}: {mapa.name}" in (root / ".pkgmeta").read_text(encoding="utf-8"), mapa.name

# El navegador con los datos reales: dos partes a la vez como mucho, que cada una carga un continente entero
for pareja in [] if "resto" in sys.argv else ([("0", "1"), ("1", "1")], [("0", "2"), ("1", "2")]):
    procesos = [(partes, subprocess.Popen([sys.executable, str(root / "tests" / "nav.py"), *partes], cwd=root,
                                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)) for partes in pareja]
    for partes, proceso in procesos:
        salida = proceso.communicate()[0].decode("utf-8", "replace")
        if proceso.returncode and os.environ.get("GITHUB_ACTIONS"):
            print("::error::" + salida[-3000:].replace("%", "%25").replace("\n", "%0A"))
        assert proceso.returncode == 0, f"nav.py {' '.join(partes)}\n{salida[-3000:]}"
print(f"{nombre}: todas las comprobaciones pasaron.")
