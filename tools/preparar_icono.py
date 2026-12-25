#!/usr/bin/env python3
"""Genera docs/img/logo.png (400×400, imagen entera) y Media/Icon.tga (64×64, solo la aguja) desde docs/img/icono-original.jpeg.

Uso: python tools/preparar_icono.py   (necesita Pillow)
"""
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[1]
original = Image.open(root / "docs/img/icono-original.jpeg").convert("RGB")
original.resize((400, 400), Image.LANCZOS).save(root / "docs/img/logo.png", optimize=True)
# A 32 píxeles el paisaje entero no se distingue: se encuadra la aguja con el arranque del sendero.
aguja = original.crop((540, 110, 1510, 1080)).resize((64, 64), Image.LANCZOS)
aguja.convert("RGBA").save(root / "Media/Icon.tga")
