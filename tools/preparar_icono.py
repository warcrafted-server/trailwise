#!/usr/bin/env python3
"""Genera docs/img/logo.png (400×400) desde docs/img/icono-original.jpeg.

Los iconos del juego (Media/Icon.tga y Media/MinimapIcon.tga) salen de tools/arte_iconos.py de Uniframe.

Uso: python tools/preparar_icono.py   (necesita Pillow)
"""
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[1]
original = Image.open(root / "docs/img/icono-original.jpeg").convert("RGB")
original.resize((400, 400), Image.LANCZOS).save(root / "docs/img/logo.png", optimize=True)
