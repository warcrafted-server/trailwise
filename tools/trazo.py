"""Dibuja las texturas del camino y de la sombra del texto. Uso: python tools/trazo.py   (necesita Pillow)

El camino y la sombra van en blanco y gris: el color lo pone el addon (dorado a pie, azul volando, oscuro el borde).
  Media/Path.tga   corte transversal de la línea: canto suave y algo más claro por el centro; se estira a lo largo
  Media/Shade.tga  mancha oscura y difuminada para que el texto se lea sobre cualquier fondo
"""
from math import cos, pi
from pathlib import Path

from PIL import Image

MEDIA = Path(__file__).resolve().parents[1] / "Media"


def suave(v):
    v = max(0.0, min(1.0, v))
    return v * v * (3 - 2 * v)


def linea(ancho=8, alto=16):
    m = Image.new("RGBA", (ancho, alto))
    for y in range(alto):
        borde = min(y, alto - 1 - y) + .5
        centro = abs(y + .5 - alto * .42) / (alto * .5)          # la luz viene de arriba
        gris = round(255 * (1 - .34 * suave(centro)))
        for x in range(ancho):
            m.putpixel((x, y), (gris, gris, gris, round(255 * suave(borde / 2.2))))
    return m


def sombra(ancho=128, alto=64):
    m = Image.new("RGBA", (ancho, alto))
    for y in range(alto):
        for x in range(ancho):
            u, v = abs((x + .5) / ancho * 2 - 1), abs((y + .5) / alto * 2 - 1)
            a = (.5 + .5 * cos(pi * u)) ** .8 * (.5 + .5 * cos(pi * v)) ** .6
            m.putpixel((x, y), (255, 255, 255, round(255 * a)))
    return m


if __name__ == "__main__":
    linea().save(MEDIA / "Path.tga")
    sombra().save(MEDIA / "Shade.tga")
