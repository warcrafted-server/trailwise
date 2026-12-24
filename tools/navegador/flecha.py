"""Dibuja la flecha del navegador: 100 giros en láminas de 10x10. Uso: python flecha.py <carpeta de salida> [muestra.png]
Dos láminas: Arrow.tga (marco dorado y sombra) y ArrowGlow.tga (interior en gris, que el juego tiñe según la dirección)."""
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SIZE, GRID, SS = 1024, 10, 3
CELL = SIZE // GRID
PITCH = math.radians(50)
OUTLINE = np.array([(0, 1.02), (.76, -.74), (0, -.36), (-.76, -.74)])
ROUND, THICK, RIM = .07, .13, .15


def flat(x, y):
    """Distancia con signo al contorno de la flecha."""
    best, sign = np.full(x.shape, 1e9), np.ones(x.shape)
    for i in range(4):
        a, b = OUTLINE[i], OUTLINE[i - 1]
        ex, ey, wx, wy = b[0] - a[0], b[1] - a[1], x - a[0], y - a[1]
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        best = np.minimum(best, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c = np.stack([y >= a[1], y < b[1], ex * wy > ey * wx])
        sign = np.where(c.all(0) | (~c).all(0), -sign, sign)
    return sign * np.sqrt(best)


def solid(p):
    """Placa redondeada con el borde en relieve y un lomo suave en el interior."""
    x, y, z = p
    d = flat(x, y)
    inside = np.clip(-d, 0, None)
    top = THICK + .05 * np.exp(-((inside - RIM * .45) / .06) ** 2) + .16 * np.clip((inside - RIM) / .22, 0, 1) ** 1.2
    top = np.where(z > 0, top, THICK)
    qx, qz = d + ROUND, np.abs(z) - top + ROUND
    return np.minimum(np.maximum(qx, qz), 0) + np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) - ROUND


def norm(v):
    return v / np.maximum(1e-9, np.sqrt((v ** 2).sum(0)))


def sky(d):
    """Entorno de estudio para los reflejos: cielo claro, horizonte oscuro y dos focos."""
    base = .25 + .55 * np.clip(d[2], 0, 1)
    for light, power, k in ((norm(np.array([-.55, .35, .75])), 24, 1.3), (norm(np.array([.7, -.3, .6])), 10, .45)):
        base = base + k * np.clip(np.tensordot(light, d, 1), 0, 1) ** power
    return base


def frame(k):
    a, n = k * 2 * math.pi / (GRID * GRID), CELL * SS
    v, u = np.mgrid[0:n, 0:n]
    u, v = (u + .5) / n * 2 - 1, 1 - (v + .5) / n * 2
    cp, sp = math.cos(PITCH), math.sin(PITCH)
    eye = np.array([0, -cp * 6, sp * 6])
    forward, up, right = np.array([0, cp, -sp]), np.array([0, sp, cp]), np.array([1, 0, 0])
    ray = norm(forward[:, None, None] * 6 + right[:, None, None] * u * 1.24 + up[:, None, None] * (v * 1.24 - .06))
    spin = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    eye2, ray2 = spin @ eye, np.tensordot(spin, ray, 1)
    t = np.full(u.shape, 4.6)
    for _ in range(70):
        t += np.clip(solid(eye2[:, None, None] + ray2 * t), -.1, .25) * .6
    p = eye2[:, None, None] + ray2 * t
    hit = np.abs(solid(p)) < .012
    e = .004
    g = np.stack([solid(p + np.eye(3)[i][:, None, None] * e) - solid(p - np.eye(3)[i][:, None, None] * e) for i in range(3)])
    normal = np.tensordot(spin.T, norm(g), 1)
    d = flat(p[0], p[1])
    inlay = np.clip((-d - RIM) / .03, 0, 1) * (p[2] > 0)
    reflect = ray - 2 * (ray * normal).sum(0) * normal
    diffuse = np.clip(np.tensordot(norm(np.array([-.45, .1, .9])), normal, 1), 0, 1)
    fresnel = (1 - np.clip(-(ray * normal).sum(0), 0, 1)) ** 3
    shine = sky(reflect)
    gold = np.stack([1.0 * np.ones_like(d), .74 * np.ones_like(d), .30 * np.ones_like(d)]) * (.16 + .30 * diffuse + .75 * shine ** 1.4) + fresnel * .25
    gold *= np.clip(.55 + (p[2] + THICK) * 2.2, .35, 1)
    # Surco oscuro entre el marco y el interior.
    gold *= 1 - .75 * np.exp(-((-d - RIM) / .022) ** 2) * (p[2] > 0)
    deep = np.clip((-d - RIM) / .3, 0, 1)
    glass = .30 + .42 * diffuse + .30 * (1 - deep) + .55 * np.clip(shine - .75, 0, 1) + .2 * fresnel

    def small(rgb, alpha):
        im = Image.fromarray(np.dstack([np.clip(c, 0, 1) * 255 for c in rgb] + [np.clip(alpha, 0, 1) * 255]).astype("uint8"), "RGBA")
        return im.resize((CELL, CELL), Image.BOX)
    solidrgb = np.where(hit, gold, np.array([.05, .03, .01])[:, None, None])
    frame_im = small(solidrgb, hit * 1.0)
    glow_im = small(np.stack([np.where(hit, glass, .5)] * 3), hit * inlay)
    shade = frame_im.split()[3]
    soft = shade.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda q: int(q * .8))
    back = Image.new("RGBA", (CELL, CELL), (10, 6, 2, 255))
    back.putalpha(soft)
    return k, Image.alpha_composite(back, frame_im), glow_im


def main():
    out = Path(sys.argv[1])
    sheets = [Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0)) for _ in range(2)]
    with ProcessPoolExecutor(6) as pool:
        for k, *parts in pool.map(frame, range(GRID * GRID)):
            for sheet, part in zip(sheets, parts):
                sheet.paste(part, (k % GRID * CELL, k // GRID * CELL))
    sheets[0].save(out / "Arrow.tga")
    sheets[1].save(out / "ArrowGlow.tga")
    if len(sys.argv) > 2:
        show = Image.new("RGB", (CELL * 8, CELL), (70, 90, 60))
        for i in range(8):
            k = i * 100 // 8
            box = (k % 10 * CELL, k // 10 * CELL, k % 10 * CELL + CELL, k // 10 * CELL + CELL)
            off = min(k, 100 - k) / 50
            tint = (min(1, .25 + off * 2), min(1, 1.35 - off * 1.2), .2)
            show.paste(sheets[0].crop(box), (i * CELL, 0), sheets[0].crop(box))
            r, g, b, al = sheets[1].crop(box).split()
            show.paste(Image.merge("RGB", [c.point(lambda v, t=t: int(v * t)) for c, t in zip((r, g, b), tint)]), (i * CELL, 0), al)
        show.resize((CELL * 12, CELL * 3 // 2), Image.LANCZOS).save(sys.argv[2])


if __name__ == "__main__":
    main()
