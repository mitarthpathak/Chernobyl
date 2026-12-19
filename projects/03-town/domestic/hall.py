"""A coat, shoes and small objects for the entrance hall."""
from math import cos, sin, pi, tau

from craft import (BONE, BRASS, DENIM, GLASS, INK, IRON, NUT, OAK, PAPER, PATINA, PINE, PORCELAIN, STEEL,
                  TEAL, WALNUT, WASH, WHITE, Piece, signed)


def coat_rack():
    m = Piece()
    for i in range(5):
        m.plank((i - 2) * 0.161, -0.026, 0.469, 0.143, 0.044, 1.367, OAK, WALNUT, grain=True)
    m.plank(0, -0.047, 1.617, 0.889, 0.042, 0.136, NUT)
    m.plank(0, -0.135, 1.82, 0.942, 0.27, 0.046, OAK)
    for i in (-1, 0, 1):
        x = 0.311 * i
        m.curve([(x, -0.064, 1.683), (x, -0.116, 1.622), (x, -0.144, 1.643),
                 (x, -0.14, 1.708)], 0.009, BRASS, PATINA)
    # Wool coat hanging by its neck loop. Pleats widen towards the hem.
    for j in range(8):
        def point(i, k):
            a, t = tau * i / 28, k / 8
            width = (0.238 + 0.025 * t) * (0.39 if k == 0 else 1.)
            x = width * signed(cos(a), 0.65) - 0.021 * sin(t * 3)
            y = -0.163 + sin(a) * (0.072 + 0.022 * t * sin(8 * a + t * 3))
            return x, y, 1.695 - t * 0.966 + 0.027 * t * cos(3 * a)
        for i in range(28):
            m.quad(point(i, j + 1), point(i + 1, j + 1), point(i + 1, j), point(i, j),
                   DENIM, color=(0.36, 0.309, 0.254))
    for sign in (-1, 1):
        m.pad((0.257 * sign, -0.201, 1.266), (0.138, 0.127, 0.683), DENIM, (0.294, 0.26, 0.218),
              0.65, n=10, rows=7, angles=(-0.108, -sign * 0.172, 0.025))
        m.plank(0.098 * sign, -0.261, 1.036, 0.127, 0.011, 0.025, DENIM, IRON)
        m.face([(sign * 0.11, -0.249, 1.689), (sign * 0.187, -0.257, 1.539),
                (sign * 0.01, -0.251, 1.393)], DENIM, color=(0.31, 0.29, 0.244))
    for i in range(5):
        m.rod((0.018, -0.234, 1.363 - 0.117 * i), (0.018, -0.268, 1.363 - 0.117 * i),
              0.011, BRASS, IRON, 8)
    m.spun(0.167, -0.117, 1.868, [(0., 0.138), (0.011, 0.137), (0.02, 0.104), (0.104, 0.09),
                                    (0.119, 0.)], DENIM, INK)
    m.plank(0, -0.147, 0.106, 0.813, 0.271, 0.313, NUT, WHITE)
    for x in (-0.205, 0.205):
        m.door(x, -0.302, 0.118, 0.403, 0.288, OAK, WHITE, frame=False)
    for x in (-0.341, 0.341):
        m.plank(x, -0.141, 0, 0.048, 0.247, 0.147, NUT)
    for x in (-0.127, 0.018):
        m.pad((x, -0.167, 0.462), (0.115, 0.258, 0.085), DENIM, INK, 0.602, n=12, rows=6)
        m.pad((x, -0.112, 0.503), (0.1, 0.13, 0.079), DENIM, IRON, n=12, rows=6)
    return m


def radio():
    m = Piece()
    m.plank(0., -0.067, 0.005, 0.319, 0.12, 0.186, OAK, WALNUT)
    for x in (-0.119, 0.119):
        for y in (-0.032, -0.105):
            m.rod((x, y, 0), (x, y, 0.006), 0.012, STEEL, INK, 16)
    # Removable fibreboard cover, cooling vents and a battery compartment.
    m.plank(0., -0.006, 0.015, 0.297, 0.005, 0.165, PAPER, (0.264, 0.174, 0.099))
    for i in range(22):
        m.plank((i-10.5)*0.0117, -0.003, 0.109, 0.005, 0.002, 0.052, PAPER, INK)
    m.plank(0., -0.0035, 0.028, 0.217, 0.004, 0.061, STEEL, IRON)
    m.plank(0., -0.002, 0.029, 0.214, 0.003, 0.058, STEEL, INK)
    for z in (0.069, 0.075, 0.081):
        m.plank(0., -0.001, z, 0.042, 0.003, 0.002, STEEL, IRON)
    for x in (-0.137, 0.137):
        for z in (0.025, 0.17):
            m.rod((x, -0.005, z), (x, -0.002, z), 0.004, BRASS, PATINA, 12)
            m.plank(x, -0.0019, z, 0.006, 0.0004, 0.001, STEEL, INK)
    m.plank(0., -0.129, 0.011, 0.302, 0.012, 0.171, WASH, (0.17, 0.184, 0.152))
    for i in range(15):
        m.plank(-0.066, -0.136, 0.027 + 0.0094 * i, 0.142, 0.006, 0.0044, PINE, BONE)
    m.plank(0.076, -0.139, 0.115, 0.12, 0.006, 0.043, GLASS, TEAL)
    for i in range(21):
        m.plank(0.026 + 0.005 * i, -0.1425, 0.129, 0.0012, 0.0018, 0.016 if i % 5 == 0 else 0.008,
                PORCELAIN, BONE)
    m.plank(0.076, -0.1426, 0.125, 0.102, 0.001, 0.001, PORCELAIN, BONE)
    m.plank(0.058, -0.1439, 0.118, 0.002, 0.0015, 0.035, PORCELAIN, (0.786, 0.146, 0.061))
    for x in (0.047, 0.109):
        m.rod((x, -0.129, 0.068), (x, -0.148, 0.068), 0.022, STEEL, INK, 28)
        m.rod((x, -0.148, 0.068), (x, -0.157, 0.068), 0.021, BRASS, PATINA, 28, 0.019)
        m.plank(x, -0.1575, 0.078, 0.002, 0.002, 0.008, STEEL, INK)
    for i in range(5):
        m.plank((i-2)*0.021, -0.094, 0.19, 0.019, 0.021,
                0.005 if i == 3 else 0.011, PORCELAIN, BONE if i else INK)
    m.curve([(-0.124, -0.044, 0.186), (-0.115, -0.044, 0.234), (0.115, -0.044, 0.234),
             (0.124, -0.044, 0.186)], 0.007, STEEL, INK)
    m.rod((0.143, -0.027, 0.179), (0.143, -0.027, 0.196), 0.009, STEEL, IRON, 16)
    m.rod((0.143, -0.027, 0.193), (0.206, -0.027, 0.279), 0.004, STEEL, BONE)
    m.rod((0.206, -0.027, 0.279), (0.334, -0.027, 0.441), 0.0025, STEEL, BONE)
    m.rod((0.331, -0.027, 0.437), (0.336, -0.027, 0.444), 0.0046, STEEL, IRON)
    return m


def wall_clock():
    m = Piece()
    m.rod((0, 0, 0), (0, -0.045, 0), 0.164, NUT, WALNUT, 28)
    m.rod((0, -0.045, 0), (0, -0.051, 0), 0.141, PAPER, BONE, 28)
    for i in range(12):
        x, z = sin(i * pi / 6), cos(i * pi / 6)
        m.rod((x * 0.111, -0.056, z * 0.111), (x * 0.134, -0.056, z * 0.134), 0.004, NUT, INK, 5)
    for x, z in ((-0.071, -0.033), (0.055, 0.092)):
        m.rod((0., -0.058, 0.), (x, -0.058, z), 0.005, STEEL, INK, 5)
    return m
