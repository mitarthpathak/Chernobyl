"""Back-room furniture and housewares. Origins are at the rear on the floor."""
from math import cos, sin, tau

from craft import (BONE, BRASS, GLASS, INK, IRON, LINEN, NUT, OAK, PAPER, PATINA, PINE,
                   PORCELAIN, RUST, STEEL, TEAL, WALNUT, WASH, WHITE, Piece)
from sundries import books, cup, flowerpot, frame


def drawers():
    """A veneered low chest with squat tapered feet, albums and a jewellery tin."""
    m = Piece()
    m.legs(0.92, 0.426, 0.114, 0.041, spread=0.012)
    m.plank(0, -0.217, 0.1, 1.074, 0.421, 0.677, NUT)
    for i in range(3):
        low = 0.13 + i * 0.211
        m.plank(0, -0.437, low, 1.026, 0.027, 0.202, OAK, WALNUT if i == 1 else WHITE)
        for side in (-0.263, 0.263):
            m.pull(side, -0.451, low + 0.101, 0.114)
        m.rod((0, -0.457, low + 0.13), (0, -0.449, low + 0.13), 0.012, BRASS, PATINA)
    m.plank(0, -0.234, 0.772, 1.105, 0.468, 0.036, PINE)
    m.put(books(0.24, 211), (-0.286, -0.1, 0.808), (0., 0., -0.02))
    m.put(frame(0.212, 0.176, 1, 0.013), (0.355, -0.277, 0.812), (-0.207, 0., -0.18))
    m.put(frame(0.163, 0.209, 0, 0.012), (0.144, -0.199, 0.812), (-0.191, 0., 0.105))
    m.spun(-0.019, -0.318, 0.808, [(0, 0.068), (0.064, 0.072), (0.065, 0.075),
                                   (0.079, 0.075), (0.082, 0)], STEEL, RUST)
    for h in (0.01, 0.052, 0.069):
        m.spun(-0.019, -0.318, 0.808, [(h, 0.076), (h + 0.004, 0.076)], BRASS, PATINA)
    return m


def machine():
    """Semi-automatic washer. Removable lid, wringer, drain hose and enamel tub."""
    m = Piece()
    blue = (0.25, 0.442, 0.49)
    y = -0.333
    for i in range(4):
        a = tau * (i + 0.5) / 4
        x, d = cos(a) * 0.223, y + sin(a) * 0.223
        m.rod((x, d, 0), (x, d, 0.102), 0.033, STEEL, IRON, 8)
    m.spun(0, y, 0, [(0.066, 0.233), (0.083, 0.268), (0.203, 0.274), (0.237, 0.265)],
           WASH, blue, 28)
    m.spun(0, y, 0, [(0.226, 0.26), (0.237, 0.27), (0.743, 0.27), (0.753, 0.274),
                     (0.767, 0.274), (0.767, 0.23), (0.757, 0.23)], PORCELAIN, BONE, 28)
    for h in (0.214, 0.717):
        m.spun(0, y, 0, [(h, 0.274), (h + 0.012, 0.275)], STEEL, IRON, 28)
    m.spun(0, y, 0, [(0.763, 0.242), (0.781, 0.236), (0.79, 0.197), (0.791, 0.0)], WASH, blue, 28)
    m.curve([(-0.075, y, 0.791), (-0.06, y, 0.829), (0.06, y, 0.829), (0.075, y, 0.791)],
            0.009, STEEL, INK)
    m.plank(0, -0.603, 0.527, 0.19, 0.021, 0.111, STEEL, IRON)
    m.rod((0.036, -0.61, 0.583), (0.036, -0.642, 0.583), 0.044, WASH, BONE, 16)
    m.plank(0.036, -0.645, 0.588, 0.005, 0.009, 0.028, STEEL, RUST)
    m.plank(-0.052, -0.618, 0.573, 0.053, 0.009, 0.017, STEEL, RUST)
    for side in (-1, 1):
        m.plank(side * 0.204, -0.123, 0.59, 0.044, 0.094, 0.451, WASH, blue)
    for h in (0.869, 0.973):
        m.rod((-0.205, -0.113, h), (0.205, -0.113, h), 0.051, WASH, BONE, 14)
    m.rod((0.216, -0.112, 0.975), (0.258, -0.112, 0.975), 0.02, STEEL, IRON)
    m.rod((0.258, -0.112, 0.975), (0.258, -0.285, 0.948), 0.015, STEEL, IRON)
    m.rod((0.244, -0.285, 0.948), (0.365, -0.285, 0.948), 0.023, STEEL, INK)
    m.curve([(-0.242, -0.44, 0.181), (-0.303, -0.437, 0.141), (-0.35, -0.413, 0.176),
             (-0.347, -0.406, 0.44), (-0.319, -0.388, 0.764), (-0.289, -0.381, 0.857),
             (-0.227, -0.378, 0.864), (-0.21, -0.371, 0.8)], 0.016, STEEL, IRON)
    return m


def rack(pantry):
    """Wall-hung kitchen crockery or folded towels over a slatted rack."""
    m = Piece()
    for x in (-0.496, 0.496):
        m.plank(x, -0.121, 0, 0.026, 0.228, 0.642, PINE, WALNUT, grain=True)
    for h in (0.046, 0.36, 0.613):
        m.plank(0, -0.121, h, 0.987, 0.211, 0.023, OAK)
        m.rod((-0.495, -0.214, h + 0.07), (0.495, -0.214, h + 0.07), 0.007, BRASS, PATINA)
    if pantry:
        for i, colour in enumerate([RUST, BONE, TEAL, PATINA, RUST, TEAL]):
            h = 0.181 + (i % 2) * 0.037
            x = i * 0.15 - 0.375
            m.spun(x, -0.117, 0.383, [(0, 0.061), (h - 0.023, 0.062), (h, 0.051), (h, 0.)],
                   WASH, colour)
            m.spun(x, -0.117, 0.383, [(h - 0.009, 0.058), (h + 0.009, 0.058),
                                      (h + 0.01, 0.)], STEEL, PATINA)
            m.spun(x, -0.117, 0.383, [(0.064, 0.0626), (0.124, 0.063)], PAPER, BONE)
        for j in range(3):
            m.put(cup(TEAL if j == 1 else BONE), (j * 0.158 - 0.391, -0.111, 0.069))
        for j in range(6):
            m.spun(0.21, -0.117, 0.069 + j * 0.023, [(0, 0.058), (0.036, 0.089),
                   (0.04, 0.089), (0.04, 0.086), (0.011, 0)], PORCELAIN, BONE)
    else:
        for stack in range(2):
            for i in range(3):
                col = [TEAL, BONE, RUST][(stack + i) % 3]
                m.pad((-0.236 + 0.461 * stack, -0.105, 0.105 + i * 0.067),
                      (0.388, 0.187, 0.075), LINEN, col, 0.267, 12, 5)
        for i, col in enumerate((TEAL, RUST, BONE, INK, BONE)):
            x = -0.368 + 0.116 * i
            h = 0.161 + 0.021 * (i % 3)
            m.spun(x, -0.104, 0.383, [(0, 0.038), (h - 0.036, 0.041), (h, 0.019),
                                      (h + 0.015, 0.019), (h + 0.015, 0)], WASH, col, 10)
        m.put(flowerpot(), (0.291, -0.108, 0.383))
    return m


def wash_stool():
    m = Piece()
    m.legs(0.289, 0.337, 0.412, 0.027, mat=PINE)
    m.plank(0, -0.168, 0.395, 0.363, 0.342, 0.045, PINE, BONE)
    m.spun(0, -0.172, 0.44, [(0., 0.115), (0.072, 0.179), (0.102, 0.191),
                              (0.099, 0.182), (0.079, 0.174), (0.01, 0.113), (0.01, 0.)],
           WASH, TEAL, 18)
    m.pad((-0.028, -0.178, 0.51), (0.205, 0.216, 0.108), LINEN, BONE, 0.45, 12, 6)
    return m
