#!/usr/bin/env python3
"""Crea el ZIP instalable en dist/Trailwise-X.Y.Z.zip: el addon y, al lado, un addon por mapa (Maps/)."""
from pathlib import Path
import re
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
NOMBRE = next(p.stem for p in sorted(ROOT.glob("*.toc")) if not p.stem.endswith("Dev"))
MAPAS = sorted(p for p in (ROOT / "Maps").iterdir() if p.is_dir())
ADDON_DIRS = ("Core", "Data", "Route", "Media")
ADDON_FILES = (f"{NOMBRE}.toc", "LICENSE", "README.md", "README.en.md", "CHANGELOG.md")


def archivos():
    """Pares (origen, ruta dentro de AddOns)."""
    for nombre in ADDON_FILES:
        if (ROOT / nombre).is_file():
            yield ROOT / nombre, f"{NOMBRE}/{nombre}"
    for base, destino in [(ROOT / d, f"{NOMBRE}/{d}") for d in ADDON_DIRS] + [(m, m.name) for m in MAPAS]:
        for ruta in sorted(p for p in base.rglob("*") if p.is_file() and not p.name.startswith(f"{NOMBRE}Dev")):
            yield ruta, f"{destino}/{ruta.relative_to(base).as_posix()}"


def main():
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    for toc in [ROOT / f"{NOMBRE}.toc"] + [m / f"{m.name}.toc" for m in MAPAS]:
        if re.search(r"^## Version:\s*(.+)$", toc.read_text(encoding="utf-8"), re.M).group(1).strip() != version:
            print(f"VERSION no coincide con {toc.name}", file=sys.stderr)
            return 1
    zip_path = ROOT / "dist" / f"{NOMBRE}-{version}.zip"
    zip_path.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as archivo:
        for origen, destino in archivos():
            archivo.write(origen, destino)
    print(f"Creado {zip_path.relative_to(ROOT).as_posix()} ({zip_path.stat().st_size / 1e6:.1f} MB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
