"""Compact cast-iron tubs, brass pipes and glazed ceramics."""
from math import cos, sin, pi, tau

from craft import (BONE, BRASS, CHECK, GLASS, INK, IRON, LINEN, NUT, PATINA, PORCELAIN, RUST, STEEL, TEAL,
                  WASH, WHITE, Piece, signed)
from kitchen import tap


def bath(curtain):
    # Hollow seat bath. The dark foot and rounded top lip are part of the profile.
    m = Piece()
    shape = [(0.067, 1.06, 0.447), (0.159, 1.206, 0.54), (0.467, 1.396, 0.657),
             (0.482, 1.448, 0.681), (0.526, 1.448, 0.681), (0.539, 1.416, 0.653),
             (0.535, 1.278, 0.523), (0.453, 1.234, 0.471), (0.203, 1.04, 0.394),
             (0.161, 0.947, 0.325)]
    rings = [[(w * signed(cos(tau * j / 32), 0.31) / 2, -0.36 + d * signed(sin(tau * j / 32), 0.38) / 2, z)
              for j in range(32)] for z, w, d in shape]
    for i, (lo, hi) in enumerate(zip(rings, rings[1:])):
        for j in range(32):
            m.quad(lo[j - 1], lo[j], hi[j], hi[j - 1], WASH if i < 3 else PORCELAIN, color=BONE)
    m.face(rings[-1], PORCELAIN, color=(0.61, 0.644, 0.605))
    m.rod((0.365, -0.36, 0.16), (0.365, -0.36, 0.165), 0.027, STEEL, INK)
    for x in (-0.449, 0.449):
        for y in (-0.171, -0.549):
            m.rod((x, y, 0), (x, y, 0.16), 0.037, STEEL, IRON, 8, 0.061)
    tap(m, 0.447, -0.076, 0.541)
    m.curve([(0.443, -0.064, 0.722), (0.443, -0.064, 1.897),
             (0.443, -0.091, 1.963), (0.443, -0.253, 1.963)], 0.014, STEEL, BONE)
    m.rod((0.443, -0.235, 1.963), (0.443, -0.277, 1.903), 0.022, STEEL, IRON, 14, 0.067)
    if curtain:
        for x in (-0.69, 0.69):
            m.rod((x, -0.041, 2.117), (x, -0.719, 2.117), 0.012, STEEL, BONE)
        m.rod((-0.702, -0.706, 2.117), (0.702, -0.706, 2.117), 0.013, STEEL, BONE)
        for x in range(7):
            m.curve([(-0.648 + x * 0.112, -0.705 + 0.037 * cos(tau * i / 12),
                      2.092 + 0.051 * sin(tau * i / 12)) for i in range(12)],
                    0.004, PORCELAIN, BONE, 5, True)
        def point(i, j):
            return (-0.661 + i / 48 * (0.707 - 0.083 * j), -0.692 + 0.033 * sin(i * pi / 4 + j),
                    2.061 - 1.431 * j + 0.013 * sin(i * pi / 4.))
        for j in range(6):
            for i in range(48):
                m.quad(point(i, (j + 1) / 6), point(i + 1, (j + 1) / 6),
                       point(i + 1, j / 6), point(i, j / 6), CHECK,
                       color=(0.53, 0.721, 0.652) if j != 4 else TEAL)
    return m



def lavatory():
    m = Piece()
    m.pad((0, -0.145, 0.626), (0.432, 0.24, 0.404), PORCELAIN, BONE, 0.233)
    m.pad((0, -0.147, 0.837), (0.447, 0.26, 0.052), PORCELAIN, WHITE, 0.32)
    m.plank(0.159, -0.287, 0.73, 0.066, 0.032, 0.023, STEEL, IRON)
    m.rod((0, -0.133, 0.219), (0, -0.133, 0.514), 0.067, STEEL, BONE, 12)
    m.spun(0., -0.414, 0., [(0.004, 0.139), (0.046, 0.126), (0.179, 0.084), (0.231, 0.096),
                             (0.312, 0.172), (0.387, 0.202), (0.413, 0.195), (0.399, 0.131),
                             (0.265, 0.072), (0.248, 0.)], PORCELAIN, BONE, 24, 1.21)
    m.spun(0., -0.414, 0., [(0.415, 0.184), (0.441, 0.188), (0.446, 0.132), (0.417, 0.124)],
           NUT, (0.74, 0.53, 0.39), 24, 1.214)
    m.spun(0., -0.414, 0., [(0.309, 0.098), (0.309, 0.)], GLASS, TEAL)
    m.rod((-0.121, -0.079, 0.01), (-0.121, -0.079, 0.514), 0.014, BRASS, IRON)
    return m


def vanity():
    m = Piece()
    m.spun(0., -0.242, 0., [(0.004, 0.153), (0.039, 0.152), (0.096, 0.112), (0.62, 0.097),
                             (0.7, 0.143), (0.763, 0.248), (0.81, 0.291), (0.85, 0.283),
                             (0.85, 0.232), (0.759, 0.172), (0.708, 0.053), (0.71, 0.)],
           PORCELAIN, WHITE, 20, 0.71)
    m.plank(0, -0.069, 0.748, 0.496, 0.124, 0.105, PORCELAIN)
    m.rod((0, -0.241, 0.708), (0, -0.241, 0.718), 0.032, STEEL, INK)
    tap(m, 0, -0.065, 0.852)
    m.plank(0, -0.034, 1.249, 0.493, 0.061, 0.664, WASH, BONE)
    m.plank(0, -0.067, 1.282, 0.432, 0.011, 0.595, GLASS, (0.485, 0.516, 0.533))
    m.plank(0, -0.077, 1.222, 0.51, 0.153, 0.031, PORCELAIN)
    for x, h, c in ((-0.206, 0.132, RUST), (0.144, 0.084, TEAL), (0.208, 0.123, PATINA)):
        m.spun(x, -0.106, 1.255, [(0, 0.024), (h, 0.024), (h + 0.018, 0.014),
                                    (h + 0.029, 0.014), (h + 0.029, 0)], PORCELAIN, c, 9)
    return m


def towel():
    m = Piece()
    for x in (-0.269, 0.269):
        m.rod((x, 0, 0.488), (x, -0.071, 0.488), 0.023, STEEL, BONE)
    m.rod((-0.286, -0.079, 0.488), (0.286, -0.079, 0.488), 0.011, STEEL, BONE)

    def point(i, j):
        t = i / 18.
        return (-0.206 + t * 0.41 + cos(j * 2) * 0.015,
                -0.096 + 0.012 * cos(t * 17.5) - sin(j * 3) * 0.016, 0.498 - 0.513 * j + i * 0.0008)

    for i in range(18):
        for j in range(10):
            m.quad(point(i, (j + 1) / 10), point(i + 1, (j + 1) / 10),
                   point(i + 1, j / 10), point(i, j / 10), LINEN, color=BONE if j != 8 else RUST)
    return m


def radiator():
    m = Piece()
    for z in (0.144, 0.607):
        m.rod((-0.474, -0.103, z), (0.474, -0.103, z), 0.027, STEEL, BONE)
    for x in (-0.466, 0.466):
        m.rod((x, -0.102, 0.604), (x, -0.102, 0.), 0.018, STEEL, BONE)
    for i in range(11):
        x = (i - 5) * 0.076
        m.pad((x, -0.093, 0.371), (0.064, 0.147, 0.547), PORCELAIN,
              (0.679, 0.667, 0.573), 0.346, n=8, rows=6)
    m.rod((0.466, -0.103, 0.615), (0.466, -0.103, 0.662), 0.035, BRASS, RUST, 12)
    return m
