#!/usr/bin/env python3
"""Genera Data/World.lua: los sitios de misiones que ya tenemos y cuáles están completos (Core/Learn.lua no los pide).

Uso: python tools/mundo.py <wowdata/datos/obs.sqlite>

Solo lee lo observado jugando (tablas obs_wdc_*): nunca datos de Questie ni de otros addons, cuya licencia no lo permite.
"""
import collections
import sqlite3
import sys
from pathlib import Path

SALIDA = Path(__file__).resolve().parents[1] / "Data" / "World.lua"
CERCA = 15          # milésimas de mapa: dos sitios a menos distancia son el mismo (igual que en Core/Learn.lua)
BASTAN = 3          # sitios distintos con los que un objetivo se da por completo


def juntar(sitios):
    """Agrupa los sitios próximos: [mapa, x, y, quién, veces], los más vistos primero."""
    grupos = []
    for mapa, x, y, quien, veces in sorted(sitios, key=lambda s: (-s[4], s[:4])):
        for g in grupos:
            if g[0] == mapa and (g[1] - x) ** 2 + (g[2] - y) ** 2 < CERCA ** 2:
                g[4] += veces
                break
        else:
            grupos.append([mapa, x, y, quien, veces])
    return grupos


def leer(ruta):
    db = sqlite3.connect(f"file:{Path(ruta).as_posix()}?mode=ro", uri=True)
    mil = lambda v: round(v * 1000)
    misiones = collections.defaultdict(dict)
    # Quien da y quien recoge: el sitio se apuntó al hablar con él, así que con uno basta.
    for quest, npc, rol, mapa, x, y in db.execute(
            "SELECT quest_id, npc_id, rol, map_id, x, y FROM obs_wdc_quest_npc JOIN obs_wdc_npc_cerca USING (npc_id)"):
        clase = "t" if rol == "entrega" else "a"
        misiones[quest].setdefault(clase, []).append((mapa, mil(x), mil(y), f"n{npc}", 1))
    quien = {}
    for quest, n, tipo, entidad, _ in db.execute(
            "SELECT quest_id, n, tipo, entidad_id, veces FROM obs_wdc_objetivo_fuente ORDER BY veces"):
        quien[quest, n] = ("n" if tipo == "npc" else "o") + str(entidad)
    for quest, n, mapa, x, y, veces in db.execute("SELECT quest_id, n, map_id, x, y, veces FROM obs_wdc_objetivo_pos"):
        misiones[quest].setdefault(str(n), []).append((mapa, mil(x), mil(y), quien.get((quest, n), ""), veces))
    return misiones


def main():
    misiones = leer(sys.argv[1])
    lineas = ["local _, NS = ...", "", "-- Generado por tools/mundo.py. No editar.",
              "-- [misión] = \"clase sitios;…\": a la da, t la recoge, 1, 2… objetivo. «!» completo, «:» aún faltan sitios.",
              "-- Cada sitio: mapa,x,y (milésimas),quién (n PNJ, o objeto).", "NS.World = {"]
    completos = total = 0
    for quest, clases in sorted(misiones.items()):
        partes = []
        for clase, sitios in sorted(clases.items()):
            grupos = juntar(sitios)
            completo = clase in "at" or len(grupos) >= BASTAN
            total, completos = total + 1, completos + completo
            partes.append(clase + ("!" if completo else ":") + "/".join(f"{m},{x},{y},{q}" for m, x, y, q, _ in grupos))
        lineas.append(f'[{quest}]="{";".join(partes)}",')
    SALIDA.write_text("\n".join(lineas + ["}", ""]), encoding="utf-8", newline="\n")
    print(f"{len(misiones)} misiones, {total} datos ({completos} completos), {SALIDA.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
