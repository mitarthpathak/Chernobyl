"""Single and double beds, a hand-me-down wardrobe and an ash side table."""
from math import cos, pi, sin

from craft import (BONE, BRASS, CHECK, GLASS, INK, LINEN, NUT, OAK, PATINA, PINE, QUILT, SOFT, STEEL,
                  TEAL, WALNUT, WHITE, Piece, mul)
from sundries import frame, lamp


def duvet(w, check):
    """Quilt follows the mattress, with hand-shaped drop, folds, welt and turned edge."""
    m = Piece()
    rows = []
    texture = CHECK if check else QUILT
    nx = 36
    ny = 30
    for j in range(ny + 1):
        v = j / ny
        row = []
        for i in range(nx + 1):
            u = i / nx
            a = max(0., (0.116 - u) / 0.116, (u - 0.884) / 0.116)
            b = max(0., (v - 0.876) / 0.124)
            tu = min(0.884, max(0.116, u))
            tv = min(0.876, v)
            slope = -1 if u < 0.5 else 1
            x = (tu - 0.5) * w / 0.768 + slope * a ** 0.45 * (0.041 + 0.016 * sin(24 * v))
            y = -0.475 - 1.61 * tv / 0.876 - 0.048 * b ** 0.6 - 0.046 * cos(u * 8 + v * 2)
            fold = 0.014 * sin(15 * u + 5 * v) + 0.009 * sin(30 * u - 9 * v) + 0.004 * sin(8 * u + v * 35)
            seam = 0.009 * (abs(cos(6 * pi * u)) ** 9 + abs(cos(8 * pi * v)) ** 7)
            z = 0.577 - 0.233 * max(a, b) ** 1.22 + fold - seam + 0.021 * cos(v * 14 - u * 3)
            row.append((x, y, z))
        rows.append(row)
    for j in range(ny):
        for i in range(nx):
            pts = [rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1], rows[j][i]]
            shade = 0.93 if i in (2, nx - 3) or j == ny - 3 else 1.
            uv = [(x / nx * w / 1.38, y / ny * 1.65)
                  for x, y in [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)]]
            m.face(pts, LINEN if j <= 2 else texture, uv, mul(BONE if j <= 2 else WHITE, shade))
    edge = [r[0] for r in rows] + rows[-1][1:] + [r[-1] for r in reversed(rows[:-1])]
    m.curve(edge, 0.007, texture, WALNUT, 5)
    m.curve(rows[0], 0.013, LINEN, BONE, 7)
    return m


def bed(double=True):
    m = Piece()
    w = 1.39 if double else 0.959
    wood = OAK if double else PINE
    for sx in (-1, 1):
        for y in (-0.05, -2.023):
            m.plank(sx * w * 0.47, y, 0.005, 0.091, 0.071, 0.35, wood, WALNUT)
        m.plank(sx * (w / 2 - 0.01), -1.055, 0.2, 0.056, 2.016, 0.178, wood, grain=True)
    m.plank(0, -1.042, 0.277, w - 0.03, 2.029, 0.067, NUT, INK)
    if double:
        m.plank(0, -0.053, 0.228, w + 0.058, 0.069, 0.771, NUT)
        m.plank(0, -0.074, 0.483, w - 0.029, 0.057, 0.477, OAK, BONE)
        m.plank(0, -0.045, 0.984, w + 0.096, 0.093, 0.031, OAK)
    else:
        m.curve([(-0.46, -0.046, 0.13), (-0.46, -0.046, 0.827), (-0.417, -0.046, 0.938),
                 (-0.295, -0.046, 0.961), (0.295, -0.046, 0.961), (0.417, -0.046, 0.938),
                 (0.46, -0.046, 0.827), (0.46, -0.046, 0.13)], 0.023, STEEL, TEAL)
        for i in range(-4, 5):
            m.rod((i * 0.093, -0.046, 0.34), (i * 0.093, -0.046, 0.943), 0.008, BRASS, PATINA)
    m.pad((0, -1.068, 0.426), (w, 1.996, 0.18), LINEN, BONE, 0.198, sag=0.012, seam=True)
    for i in (-1, 1) if double else (0,):
        m.pad((0.321 * i, -0.36, 0.586), (0.63, 0.442, 0.182), SOFT, WHITE, 0.56,
              angles=(0.156, 0.05 * i, 0.164 * i), sag=0.026, seam=True)
    m.put(duvet(w, not double), (0, 0, 0))
    return m


def wardrobe(mirror):
    m = Piece()
    w = 1.084 if mirror else 0.897
    m.plank(0, -0.27, 0.004, w - 0.097, 0.483, 0.098, NUT, WALNUT)
    m.plank(0, -0.258, 0.088, w, 0.516, 1.925, NUT, WHITE, grain=True)
    for i in (-1, 1):
        x = w * i / 4
        if mirror and i == 1:
            m.door(x, -0.537, 0.107, w / 2 - 0.02, 1.585, NUT, WHITE, -1)
            m.plank(x + 0.018, -0.557, 0.244, w / 2 - 0.168, 0.015, 1.302, BRASS, PATINA)
            m.plank(x + 0.018, -0.566, 0.253, w / 2 - 0.186, 0.009, 1.284, GLASS,
                    (0.49, 0.542, 0.576))
        else:
            m.door(x, -0.537, 0.107, w / 2 - 0.02, 1.585, OAK, WHITE, -i)
        m.door(x, -0.54, 1.699, w / 2 - 0.02, 0.3, NUT, WHITE, -i, False)
    m.plank(0, -0.287, 2.01, w + 0.045, 0.585, 0.043, OAK)
    m.plank(-0.099, -0.255, 2.053, 0.621, 0.378, 0.156, LINEN, (0.301, 0.151, 0.078))
    for i in (-1, 1):
        m.plank(-0.099 + i * 0.177, -0.259, 2.053, 0.027, 0.394, 0.16, NUT, WALNUT)
    m.pull(-0.099, -0.448, 2.122, span=0.14)
    return m


def nightstand():
    m = Piece()
    m.legs(0.365, 0.381, 0.149)
    m.plank(0, -0.186, 0.146, 0.473, 0.368, 0.369, NUT, WHITE)
    m.door(0, -0.393, 0.159, 0.465, 0.181, OAK)
    m.door(0, -0.393, 0.343, 0.465, 0.163, OAK, BONE, frame=False)
    m.plank(0, -0.211, 0.51, 0.511, 0.416, 0.032, PINE, BONE)
    m.put(lamp(), (-0.074, -0.189, 0.542))
    m.put(frame(0.131, 0.15, 3), (0.134, -0.22, 0.547), (-0.15, 0., 0.14))
    return m
