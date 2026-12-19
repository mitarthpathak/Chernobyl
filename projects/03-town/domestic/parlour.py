"""Drop-front sideboards, a CRT on a low unit and upholstered furniture."""
from math import pi

from craft import (BONE, CHECK, GLASS, INK, IRON, NUT, OAK, PAPER, PORCELAIN, QUILT, RUST, SOFT, STEEL,
                  TEAL, TWEED, WALNUT, WHITE, Piece)
from sundries import books, cup, flowerpot, frame


def sofa(seats=2, exposed=False):
    m = Piece()
    w = seats * 0.59 + 0.34
    d = 0.79
    m.legs(w - 0.21, d - 0.06, 0.195, 0.048, spread=0.018)
    m.plank(0, -0.39, 0.145, w - 0.1, 0.73, 0.112, NUT, WALNUT)
    m.plank(0, -0.4, 0.209, w - 0.05, 0.76, 0.055, OAK)
    m.pad((0, -0.385, 0.265), (w - 0.025, 0.739, 0.097), TWEED, (0.5, 0.42, 0.32))
    m.pad((0, -0.107, 0.58), (w - 0.12, 0.145, 0.68), TWEED, (0.7, 0.63, 0.52),
          angles=(-0.096, 0, 0))
    for sx in (-1, 1):
        x = sx * (w / 2 - 0.075)
        if exposed:
            for y in (-0.69, -0.18):
                m.plank(x, y, 0.18, 0.09, 0.051, 0.403, OAK, WALNUT, grain=True)
            m.plank(x, -0.406, 0.563, 0.132, 0.727, 0.048, OAK, WHITE)
            m.pad((x, -0.39, 0.635), (0.118, 0.66, 0.062), TWEED, BONE)
        else:
            m.pad((x, -0.41, 0.45), (0.153, 0.747, 0.443), TWEED, (0.84, 0.75, 0.67), seam=True)
            m.pad((x, -0.4, 0.634), (0.189, 0.745, 0.118), TWEED, BONE)
            m.plank(x, -0.795, 0.25, 0.11, 0.019, 0.29, NUT, WHITE, grain=True)
    for i in range(seats):
        x = (i - (seats - 1) / 2) * 0.59
        m.pad((x, -0.496, 0.379), (0.586, 0.617, 0.148), TWEED, WHITE, seam=True,
              sag=0.018 if i == 1 else 0.006)
        m.pad((x, -0.22, 0.685), (0.59, 0.214, 0.515), TWEED, WHITE, seam=True,
              angles=(-0.163, i * 0.021, 0), sag=0.014)
        for a in (-0.128, 0.128):
            m.rod((x + a, -0.31, 0.711), (x + a, -0.325, 0.711), 0.016, TWEED, WALNUT)
    if seats > 1:
        m.pad((-w / 2 + 0.33, -0.469, 0.646), (0.422, 0.124, 0.407),
              CHECK if exposed else QUILT, BONE, 0.49, angles=(-0.29, 0.37, 0.4), seam=True)
        m.pad((w / 2 - 0.355, -0.515, 0.565), (0.419, 0.132, 0.358), SOFT, (0.69, 0.71, 0.58),
              0.62, angles=(-0.99, 0.18, -0.32), seam=True)
    return m


def television():
    m = Piece()
    m.plank(0, -0.222, 0.008, 0.39, 0.27, 0.05, STEEL, INK)
    m.plank(0, -0.162, 0.052, 0.425, 0.292, 0.326, STEEL, (0.115, 0.101, 0.083))
    m.plank(0, -0.314, 0.037, 0.629, 0.203, 0.439, NUT, WHITE)
    m.plank(0, -0.412, 0.049, 0.606, 0.025, 0.41, STEEL, (0.2, 0.176, 0.147))
    # Recess and bowed faceplate. Slightly green smoked glass remains dark.
    m.pad((-0.057, -0.43, 0.254), (0.484, 0.051, 0.389), STEEL, INK, 0.26)
    m.pad((-0.057, -0.452, 0.255), (0.444, 0.057, 0.35), GLASS, (0.095, 0.122, 0.122),
          0.43, n=28, rows=12)
    m.plank(0.233, -0.432, 0.077, 0.104, 0.021, 0.354, STEEL, INK)
    for z in (0.378, 0.309):
        m.rod((0.233, -0.438, z), (0.233, -0.467, z), 0.026, STEEL, IRON, 16)
        m.plank(0.237, -0.47, z + 0.001, 0.003, 0.005, 0.019, PORCELAIN, WHITE)
    for i in range(12):
        m.plank(0.233, -0.445, 0.105 + i * 0.009, 0.079, 0.009, 0.003, STEEL, IRON)
    for i in range(5):
        m.plank(0.199 + i * 0.017, -0.448, 0.235, 0.012, 0.014, 0.023, PORCELAIN, BONE)
    m.plank(0.195, -0.449, 0.078, 0.023, 0.014, 0.013, STEEL, RUST)
    for i in range(18):
        m.plank(-0.14 + i * 0.017, -0.277, 0.476, 0.008, 0.071, 0.002, STEEL, INK)
    # Telescoping rabbit ears.
    m.pad((-0.13, -0.325, 0.494), (0.11, 0.091, 0.047), STEEL, INK, n=10, rows=5)
    for s in (-1, 1):
        a = (-0.13, -0.321, 0.491)
        b = (-0.13 + s * 0.19, -0.285, 0.785)
        m.rod(a, b, 0.004, STEEL, IRON)
        m.rod(b, (-0.13 + s * 0.258, -0.268, 0.893), 0.0024, STEEL, BONE)
    return m


def wall_unit(wings=True):
    """Two generations of the common lacquered veneer modular wall system."""
    m = Piece()
    w = 1.96 if wings else 1.23
    m.plank(0, -0.23, 0.009, w - 0.1, 0.405, 0.095, NUT, INK)
    m.plank(0, -0.247, 0.088, w, 0.48, 0.456, NUT, (0.37, 0.31, 0.26))
    n = 4 if wings else 3
    for i in range(n):
        m.door((i - (n - 1) / 2) * w / n, -0.507, 0.113, w / n - 0.004,
               0.414, OAK, WHITE, 1 if not i % 2 else -1, frame=wings)
    m.plank(0, -0.262, 0.541, w + 0.054, 0.523, 0.038, OAK)
    m.put(television(), (0, -0.012, 0.579))
    if wings:
        m.plank(0, -0.026, 0.579, w - 0.02, 0.036, 1.337, NUT, WALNUT)
        for sx in (-1, 1):
            x = sx * 0.702
            for edge in (0.411, 0.958):
                m.plank(sx * edge, -0.197, 0.57, 0.036, 0.389, 1.37, OAK, grain=True)
            for z in (0.876, 1.187, 1.492):
                m.plank(sx * 0.687, -0.191, z, 0.515, 0.365, 0.021, OAK)
            m.door(sx * 0.687, -0.413, 1.518, 0.544, 0.392, OAK, BONE, -sx, False)
            for j in range(3):
                if j == 1 and sx > 0:
                    m.put(frame(0.27, 0.204, 0), (x, -0.234, 0.90), (-0.19, 0, 0.14))
                elif j == 2 and sx < 0:
                    m.put(flowerpot(), (x, -0.193, 1.214))
                else:
                    m.put(books(0.409, j + sx * 7), (x, -0.079, 0.583 + j * 0.306))
        m.plank(0, -0.203, 1.92, w + 0.05, 0.414, 0.04, OAK)
        m.plank(0, -0.195, 1.507, 0.827, 0.38, 0.023, OAK)
        m.put(books(0.393, 67), (-0.197, -0.091, 1.534))
        for i in range(5):
            m.plank(0.197, -0.181, 1.536 + 0.029 * i, 0.227, 0.18, 0.025, PAPER,
                    [TEAL, RUST, BONE][i % 3])
    else:
        m.put(frame(0.211, 0.166, 2), (0.475, -0.139, 0.588), (-0.22, 0, 0.32))
        m.put(flowerpot(), (-0.448, -0.143, 0.586))
    return m


def coffee_table():
    m = Piece()
    m.legs(0.759, 0.44, 0.392, mat=OAK)
    m.plank(0, -0.22, 0.119, 0.773, 0.373, 0.027, NUT, WALNUT)
    m.plank(0, -0.22, 0.388, 0.906, 0.481, 0.043, NUT)
    m.plank(0, -0.22, 0.425, 0.882, 0.465, 0.01, OAK)
    m.put(cup(), (-0.222, -0.255, 0.437), (0, 0, 1.3))
    for i in range(3):
        m.plank(0.077 - 0.023 * i, -0.181, 0.146 + 0.042 * i, 0.276, 0.215, 0.039,
                PAPER, [RUST, BONE, TEAL][i])
    m.put(frame(0.2, 0.274, 2, border=0.004), (0.154, -0.362, 0.459), (-pi / 2, 0, 0.15))
    return m
