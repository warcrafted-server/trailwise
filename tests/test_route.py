#!/usr/bin/env python3
"""Ruta de misiones: qué misiones entran, en qué orden, los puntos marcados, la barra, la lista y el mapa (test_route.lua)."""
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parents[1]
sys.stdout.reconfigure(encoding="utf-8")
lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding="utf-8")
toc = (ROOT / "Trailwise.toc").read_text(encoding="utf-8").splitlines()
lua.globals().FILES = lua.table_from([line.strip() for line in toc if line.strip() and not line.startswith("#")])
textos = {}
lua.globals().READ = lambda name: textos.setdefault(name, (ROOT / name).read_text(encoding="utf-8"))
bien, mal = lua.execute((ROOT / "tests" / "test_route.lua").read_text(encoding="utf-8"))
print(f"ok  ruta de misiones ({bien} pruebas)" if not mal else f"FALLAN {mal} de {bien + mal}")
sys.exit(1 if mal else 0)
