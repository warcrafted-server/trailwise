"""Genera Data/Taxi.lua con los datos del cliente extraídos por wowdata. Uso: python vuelos.py <wowdata/datos/db2> <salida>"""
import json
import math
import sys
from pathlib import Path


def rows(folder, name):
    return [json.loads(line) for line in (Path(folder) / f"{name}.jsonl").open(encoding="utf-8")]


def main():
    folder, out = sys.argv[1:3]
    skip = ("Generic", "Transport", "Quest ", "zz", "Programmer")
    # Flags: 1 Alianza, 2 Horda.
    nodes = {r["ID"]: r for r in rows(folder, "TaxiNodes") if r["Flags"] & 3 and not r["Name_lang"].startswith(skip)}
    points = {}
    for r in rows(folder, "TaxiPathNode"):
        points.setdefault(r["PathID"], []).append((r["NodeIndex"], r["ContinentID"], r["Loc"]))
    edges = []
    for r in rows(folder, "TaxiPath"):
        a, b, path = r["FromTaxiNode"], r["ToTaxiNode"], sorted(points.get(r["ID"], []))
        if a not in nodes or b not in nodes or len(path) < 2 or len({p[1] for p in path}) > 1:
            continue
        edges.append((a, b, round(sum(math.dist(p[2], q[2]) for p, q in zip(path, path[1:])))))
    lines = ["local _, NS = ...", "", "-- Generado por tools/navegador/vuelos.py. No editar.",
             "-- Puntos de vuelo: { mapa, norte, oeste, bando (1 Alianza, 2 Horda, 3 ambos), inglés, español }.", "NS.TaxiNodes = {"]
    q = lambda s: json.dumps(s, ensure_ascii=False)
    for i, r in sorted(nodes.items()):
        lines.append(f"[{i}]={{{r['ContinentID']},{r['Pos'][0]:.0f},{r['Pos'][1]:.0f},{r['Flags'] & 3},{q(r['Name_lang'])},{q(r.get('Name_lang_esES') or r['Name_lang'])}}},")
    lines += ["}", "-- Vuelos directos: origen, destino, yardas.", "NS.TaxiPaths = {"]
    lines += [f"{a},{b},{d}," for a, b, d in sorted(edges)]
    lines += ["}", ""]
    Path(out).parent.mkdir(exist_ok=True)
    Path(out).write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(len(nodes), "puntos,", len(edges), "vuelos")


if __name__ == "__main__":
    main()
