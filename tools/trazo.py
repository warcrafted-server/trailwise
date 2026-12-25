"""Dibuja las texturas del camino, de la sombra del texto y del botón del minimapa. Uso: python tools/trazo.py   (necesita Pillow)

El camino y la sombra van en blanco y gris: el color lo pone el addon (dorado a pie, azul volando, oscuro el borde).
  Media/Path.tga   corte transversal de la línea: canto suave y algo más claro por el centro; se estira a lo largo
  Media/Shade.tga  mancha oscura y difuminada para que el texto se lea sobre cualquier fondo
  Media/MinimapIcon.tga  flecha dorada sobre fondo oscuro: a 20 píxeles el dibujo de Icon.tga no se distingue
"""
from math import cos, pi
from pathlib import Path

from PIL import Image, ImageDraw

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


def boton(lado=32, detalle=16):
    n = lado * detalle
    m = Image.new("RGBA", (n, n), (0, 0, 0, 255))
    d = ImageDraw.Draw(m)
    for paso in range(60):                                        # fondo verde azulado, más claro por el centro
        r, t = n * .72 * (1 - paso / 60), paso / 60
        d.ellipse((n / 2 - r, n / 2 - r, n / 2 + r, n / 2 + r), fill=(round(8 + 14 * t), round(26 + 44 * t), round(34 + 50 * t), 255))

    def poner(puntos, escala=1.0):                                # girada hacia arriba a la derecha
        c = cos(pi / 4)
        return [(n * (.47 + (x - y) * c * escala), n * (.53 + (x + y) * c * escala)) for x, y in puntos]

    punta, izquierda, muesca, derecha = (0, -.46), (-.31, .33), (0, .17), (.31, .33)
    contorno = poner((punta, izquierda, muesca, derecha))
    d.line(contorno + contorno[:2], fill=(20, 10, 0, 255), width=round(n * .11), joint="curve")
    d.polygon(poner((punta, izquierda, muesca)), fill=(255, 226, 96, 255))
    d.polygon(poner((punta, derecha, muesca)), fill=(226, 140, 22, 255))
    return m.resize((lado, lado), Image.LANCZOS)


if __name__ == "__main__":
    linea().save(MEDIA / "Path.tga")
    sombra().save(MEDIA / "Shade.tga")
    boton().save(MEDIA / "MinimapIcon.tga")
