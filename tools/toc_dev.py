#!/usr/bin/env python3
"""Genera los TOC de desarrollo (NombreDev.toc y el de cada mapa) a partir de los publicados.

La copia de desarrollo se activa en el juego con un enlace simbólico del repo en AddOns\\NombreDev.
No lleva identificador de CurseForge, para que su aplicación no actualice encima del repositorio.
"""
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NOMBRE = next(p.stem for p in sorted(ROOT.glob("*.toc")) if not p.stem.endswith("Dev"))


def generar(origen):
    lineas = origen.read_text(encoding="utf-8").splitlines()
    salida = []
    for linea in lineas:
        if linea.startswith("## X-Curse-Project-ID:"):
            continue
        if linea.startswith("## Title:"):
            linea = linea.rstrip() + " (dev)"
        elif linea.startswith("## Version:"):
            linea = linea.rstrip() + "-dev"
        elif linea == f"## Group: {NOMBRE}":
            # El grupo es la carpeta del addon principal: así cada copia lleva sus mapas debajo.
            linea += "Dev"
        elif linea.startswith("## IconTexture:"):
            linea = linea.replace(f"AddOns/{NOMBRE}/", f"AddOns/{NOMBRE}Dev/")
        salida.append(linea)
    return "\n".join(salida) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    mal = False
    for origen in [ROOT / f"{NOMBRE}.toc", *(m / f"{m.name}.toc" for m in sorted((ROOT / "Maps").iterdir()))]:
        destino = origen.with_name(origen.name.replace(NOMBRE, f"{NOMBRE}Dev", 1))
        esperado = generar(origen)
        if not args.check:
            destino.write_text(esperado, encoding="utf-8", newline="\n")
            print(f"Generado {destino.name}")
        elif not destino.exists() or destino.read_text(encoding="utf-8") != esperado:
            print(f"{destino.name} no está actualizado")
            mal = True
    return int(mal)


if __name__ == "__main__":
    raise SystemExit(main())
