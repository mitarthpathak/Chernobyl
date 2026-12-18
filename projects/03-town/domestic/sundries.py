"""Small objects with real silhouettes. No animation, media or sound."""
import random
from math import cos, sin, tau

from craft import (BONE, BRASS, GLASS, INK, IRON, LINEN, MILK, NUT, PAPER, PATINA, PORCELAIN, PRINT, RUST,
                  STEEL, TEAL, WALNUT, WHITE, Piece)


def books(width, seed):
    m = Piece()
    rng = random.Random(seed)
    x = -width / 2
    while x < width / 2 - 0.032:
        spine = rng.uniform(0.018, 0.044)
        h, d = rng.uniform(0.165, 0.249), rng.uniform(0.142, 0.178)
        col = rng.choice([TEAL, (0.122, 0.18, 0.277), RUST, (0.23, 0.043, 0.029), INK, BONE, PATINA])
        m.plank(x + spine / 2, -d / 2, 0, spine, d, h, PAPER, col)
        m.plank(x + spine / 2, -d / 2 + 0.004, h, spine - 0.005, d - 0.011, 0.001, PAPER, BONE)
        for z in (h * 0.75, h * 0.68, h * 0.21):
            m.plank(x + spine / 2, -d - 0.001, z, spine - 0.003, 0.002, 0.003, PAPER, PATINA)
        x += spine + 0.003
    return m


def frame(w, h, slot, border=0.025):
    m = Piece()
    m.plank(0, -0.012, 0, w, 0.024, h, NUT, WALNUT if slot == 0 else WHITE)
    m.plank(0, -0.024, border * 0.65, w - border * 1.3, 0.006, h - border * 1.3, BRASS, PATINA)
    u, v = slot % 2 * 0.5, 0.5 - slot // 2 * 0.5
    x, y = w * 0.5 - border, -0.028
    m.quad((-x, y, border), (x, y, border), (x, y, h - border), (-x, y, h - border), PRINT,
           uvs=[(u + 0.003, v + 0.003), (u + 0.497, v + 0.003),
                (u + 0.497, v + 0.497), (u + 0.003, v + 0.497)])
    return m


def cup(c=BONE):
    m = Piece()
    m.spun(0, 0, 0, [(0, 0), (0, 0.032), (0.006, 0.036), (0.086, 0.042), (0.089, 0.042),
                      (0.089, 0.037), (0.009, 0.031), (0.009, 0)], PORCELAIN, c)
    m.spun(0, 0, 0, [(0.072, 0.0414), (0.076, 0.0418), (0.084, 0.0423), (0.09, 0.042),
                      (0.09, 0.037)], PORCELAIN, TEAL)
    m.curve([(0.032, 0, 0.073), (0.058, 0, 0.073), (0.068, 0, 0.061), (0.064, 0, 0.033),
             (0.036, 0, 0.022)], 0.006, PORCELAIN, c)
    m.spun(0, 0, 0, [(0.044, 0.036), (0.045, 0.)], GLASS, (0.083, 0.04, 0.02))
    return m


def flowerpot():
    m = Piece()
    m.spun(0, 0, 0, [(0, 0.055), (0.138, 0.079), (0.14, 0.086), (0.166, 0.086),
                      (0.166, 0.078), (0.137, 0.072), (0.136, 0.)], PORCELAIN, RUST)
    m.spun(0, 0, 0, [(0.14, 0.076), (0.14, 0.)], NUT, INK)
    rng = random.Random(86)
    for i in range(14):
        a = i * 2.4
        r, top = rng.uniform(0.067, 0.17), 0.15 + 0.1 * i / 14
        p = lambda d, z, side: (r * d * cos(a) - side * sin(a), r * d * sin(a) + side * cos(a), z)
        m.rod((0, 0, 0.135), p(0.46, top + 0.08, 0), 0.0035, LINEN, (0.21, 0.24, 0.067), 5)
        col = rng.choice([(0.116, 0.153, 0.044), (0.144, 0.201, 0.089), (0.32, 0.249, 0.054)])
        for side in (-0.029, 0.029):
            m.face([p(0.37, top + 0.067, 0), p(0.77, top + 0.119, side), p(1.1, top + 0.03, 0),
                    p(0.74, top + 0.098, 0)], LINEN, color=col)
    return m


def lamp():
    m = Piece()
    m.spun(0, 0, 0, [(0, 0.084), (0.008, 0.104), (0.016, 0.077), (0.037, 0.036),
                      (0.081, 0.019), (0.19, 0.016), (0.21, 0.044), (0.24, 0.021)], BRASS, PATINA)
    m.spun(0, 0, 0, [(0.226, 0.171), (0.398, 0.093)], LINEN, BONE, 28)
    for z, r in ((0.221, 0.175), (0.393, 0.099)):
        m.spun(0, 0, 0, [(z, r), (z + 0.009, r - 0.003)], NUT, RUST, 28)
    for i in range(28):
        a = tau * i / 28
        m.rod((0.172 * cos(a), 0.172 * sin(a), 0.23), (0.097 * cos(a), 0.097 * sin(a), 0.393),
              0.002, LINEN, PATINA, 4)
    return m


def lamp_shade(kind):
    m = Piece()
    m.rod((0, 0, 0), (0, 0, -0.039), 0.081, STEEL, IRON, 12, 0.047)
    m.rod((0, 0, -0.025), (0, 0, -0.216), 0.005, STEEL, INK)
    m.spun(0, 0, -0.319, [(0.06, 0.042), (0.12, 0.034), (0.13, 0.008)], BRASS, PATINA)
    if kind:
        m.spun(0, 0, -0.372, [(0., 0.225), (0.01, 0.23), (0.12, 0.098), (0.134, 0.042)],
               LINEN, (0.64, 0.34, 0.21), 24)
        m.pad((0, 0, -0.318), (0.099, 0.099, 0.118), MILK, WHITE, 0.9, n=12)
    else:
        m.spun(0, 0, -0.395, [(0.004, 0.), (0.019, 0.09), (0.074, 0.155), (0.105, 0.163),
                                (0.122, 0.156), (0.146, 0.084), (0.153, 0.031)], MILK, BONE, 24)
        m.spun(0, 0, -0.395, [(0.096, 0.163), (0.112, 0.165)], BRASS, PATINA, 24)
    return m
