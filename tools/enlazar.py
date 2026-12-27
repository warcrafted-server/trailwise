#!/usr/bin/env python3
"""Pone el addon en el juego para probarlo antes de publicar.

  python tools/enlazar.py dev        AddOns/TrailwiseDev y sus mapas (TrailwiseDev_Map_Kalimdor…) -> este repo (enlaces): los cambios se ven con /reload
  python tools/enlazar.py publico    AddOns/Trailwise y los mapas = copia real de lo que se publica
  python tools/enlazar.py estado     qué hay ahora en AddOns
  python tools/enlazar.py quitar     quita lo que haya puesto esta herramienta

Carpeta AddOns: --addons RUTA, la variable WOW_ADDONS o, si no, la única C:/Wow/*/_forever_/Interface/AddOns.
Los dos pueden estar a la vez, cada uno con sus mapas; en el juego se activa solo uno.
En Windows el enlace es una unión de directorios (no pide permisos de administrador).
"""
import argparse
import glob
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import empaquetar  # noqa: E402

ROOT, NOMBRE, MAPAS = empaquetar.ROOT, empaquetar.NOMBRE, empaquetar.MAPAS
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")


def es_enlace(ruta):
    return ruta.is_symlink() or getattr(os.path, "isjunction", lambda _: False)(ruta)


def carpeta_addons(indicada):
    if indicada or os.environ.get("WOW_ADDONS"):
        ruta = Path(indicada or os.environ["WOW_ADDONS"])
        if not ruta.is_dir():
            raise SystemExit(f"No existe la carpeta AddOns: {ruta}")
        return ruta
    candidatas = [Path(p) for p in glob.glob("C:/Wow/*/_forever_/Interface/AddOns") if Path(p).is_dir()]
    if len(candidatas) != 1:
        raise SystemExit("No encuentro una única carpeta AddOns de WoW Forever: indícala con --addons o WOW_ADDONS.")
    return candidatas[0]


def crear_enlace(enlace, destino):
    if es_enlace(enlace) and Path(os.path.realpath(enlace)) == destino:
        return
    if enlace.exists() or es_enlace(enlace):
        raise SystemExit(f"{enlace} ya existe y es otra cosa; no lo toco.")
    if os.name == "nt":
        resultado = subprocess.run(["cmd", "/c", "mklink", "/J", str(enlace), str(destino)], capture_output=True, text=True)
        if resultado.returncode != 0:
            raise SystemExit(resultado.stdout + resultado.stderr)
    else:
        os.symlink(destino, enlace, target_is_directory=True)


def describir(ruta):
    if es_enlace(ruta):
        return f"enlace a {os.path.realpath(ruta)}"
    return "copia real" if ruta.exists() else "no existe"


def mapas_dev(addons):
    return [(addons / m.name.replace(NOMBRE, f"{NOMBRE}Dev", 1), m) for m in MAPAS]


def carpetas(addons):
    return [addons / f"{NOMBRE}Dev", *(e for e, _ in mapas_dev(addons)), addons / NOMBRE, *(addons / m.name for m in MAPAS)]


def dev(addons):
    for enlace, destino in [(addons / f"{NOMBRE}Dev", ROOT)] + mapas_dev(addons):
        crear_enlace(enlace, destino)


def publico(addons):
    propias = [addons / NOMBRE] + [addons / m.name for m in MAPAS]
    for carpeta in propias:
        if es_enlace(carpeta):
            raise SystemExit(f"{carpeta} es un enlace (copiar ahí tocaría el repositorio); antes: python tools/enlazar.py quitar")
    for carpeta in propias:
        if carpeta.exists():
            shutil.rmtree(carpeta)
    for origen, relativa in empaquetar.archivos():
        destino = addons / relativa
        destino.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(origen, destino)


def quitar(addons):
    for ruta in carpetas(addons):
        if es_enlace(ruta):
            # Solo quita el enlace; nunca rmtree, que borraría el repositorio.
            os.rmdir(ruta) if os.name == "nt" else os.unlink(ruta)
        elif ruta.exists():
            shutil.rmtree(ruta)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("accion", choices=["dev", "publico", "estado", "quitar"])
    parser.add_argument("--addons", help="carpeta Interface/AddOns del juego")
    args = parser.parse_args()
    addons = carpeta_addons(args.addons)
    if args.accion != "estado":
        {"dev": dev, "publico": publico, "quitar": quitar}[args.accion](addons)
    print(f"AddOns: {addons}")
    for ruta in carpetas(addons):
        print(f"  {ruta.name}: {describir(ruta)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
