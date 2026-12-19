"""A late-century enamel range, laminate cupboards, breakfast nook and crockery."""

from craft import (BONE, CHECK, GLASS, INK, IRON, NUT, OAK, PAPER, PATINA, PINE, PORCELAIN, RUST, STEEL,
                  TEAL, WALNUT, WASH, WHITE, Piece)
from sundries import cup


def kettle():
    m = Piece()
    m.spun(0, 0, 0, [(0, 0.073), (0.027, 0.101), (0.088, 0.103), (0.134, 0.086),
                      (0.149, 0.065), (0.15, 0.)], PORCELAIN, (0.2, 0.415, 0.45))
    m.spun(0, 0, 0, [(0.067, 0.104), (0.076, 0.104)], PORCELAIN, BONE)
    m.spun(0, 0, 0, [(0.147, 0.069), (0.157, 0.072), (0.163, 0.012), (0.176, 0.019),
                      (0.181, 0.016), (0.183, 0.)], STEEL, IRON)
    m.rod((-0.076, 0, 0.063), (-0.17, 0, 0.164), 0.031, PORCELAIN, TEAL, 12, 0.018)
    m.curve([(0, -0.088, 0.116), (0., -0.095, 0.196), (0., -0.062, 0.258), (0., 0.062, 0.258),
             (0., 0.095, 0.196), (0., 0.088, 0.116)], 0.01, STEEL, INK)
    return m


def hob():
    m = Piece()
    m.plank(0, -0.28, 0.009, 0.499, 0.51, 0.137, STEEL, IRON)
    m.plank(0, -0.289, 0.086, 0.557, 0.574, 0.716, PORCELAIN, BONE)
    m.plank(0, -0.288, 0.793, 0.571, 0.589, 0.074, PORCELAIN)
    m.plank(0, -0.033, 0.861, 0.561, 0.04, 0.104, PORCELAIN, BONE)
    m.plank(0, -0.58, 0.195, 0.524, 0.039, 0.489, PORCELAIN, (0.724, 0.694, 0.62))
    m.plank(0, -0.604, 0.274, 0.44, 0.023, 0.27, STEEL, INK)
    m.plank(0, -0.616, 0.295, 0.391, 0.007, 0.232, GLASS, (0.041, 0.038, 0.034))
    m.pull(0, -0.599, 0.618, 0.4, mat=STEEL, c=IRON)
    for i in range(5):
        x = (i - 2) * 0.103
        m.rod((x, -0.57, 0.75), (x, -0.607, 0.75), 0.028, STEEL, INK, 12)
        m.plank(x, -0.608, 0.748, 0.005, 0.003, 0.022, PORCELAIN)
    for x in (-0.135, 0.135):
        for y in (-0.166, -0.43):
            m.spun(x, y, 0.866, [(0., 0.101), (0.014, 0.087), (0.016, 0.)], STEEL, INK)
            for sign in (-1, 1):
                m.plank(x + sign * 0.099, y, 0.867, 0.061, 0.011, 0.033, STEEL, IRON)
                m.plank(x, y + sign * 0.099, 0.867, 0.011, 0.061, 0.033, STEEL, IRON)
    m.put(kettle(), (0.128, -0.174, 0.902), (0., 0., 0.36))
    return m


def fridge():
    m = Piece()
    m.plank(0, -0.284, 0.017, 0.489, 0.498, 0.09, STEEL, INK)
    m.pad((0, -0.28, 0.808), (0.601, 0.551, 1.514), PORCELAIN, BONE, 0.111, n=20, rows=10)
    m.plank(0, -0.533, 0.065, 0.582, 0.056, 1.483, STEEL, INK)
    for z, h in ((0.059, 1.076), (1.152, 0.407)):
        m.pad((0, -0.578, z + h / 2), (0.59, 0.112, h), PORCELAIN, (0.85, 0.854, 0.785),
              0.156, n=24, rows=10)
        m.pull(-0.204, -0.629, z + h - 0.189, 0.225, True, STEEL, IRON)
    m.plank(0.167, -0.643, 1.433, 0.127, 0.015, 0.023, STEEL, IRON)
    for x, z, colour in [(-0.07, 1.269, TEAL), (0.113, 1.316, RUST), (0.068, 1.062, PATINA)]:
        m.rod((x, -0.632, z), (x, -0.647, z), 0.017, PORCELAIN, colour)
    m.plank(0.115, -0.638, 1.204, 0.107, 0.003, 0.126, PAPER, BONE)
    return m


def tap(m, x, y, z):
    m.curve([(x, y, z), (x, y, z + 0.196), (x, y - 0.027, z + 0.225),
             (x, y - 0.125, z + 0.225), (x, y - 0.163, z + 0.177)], 0.013, STEEL, BONE, 10)
    for sign in (-1, 1):
        side = x + 0.091 * sign
        m.rod((side, y, z), (side, y, z + 0.054), 0.02, STEEL, BONE, 8)
        m.plank(side, y, z + 0.053, 0.061, 0.015, 0.015, PORCELAIN, TEAL if sign > 0 else RUST)


def sink():
    m = Piece()
    m.plank(0, -0.277, 0.004, 1.158, 0.51, 0.117, NUT, IRON)
    m.plank(0, -0.286, 0.098, 1.21, 0.572, 0.719, WASH, WALNUT)
    for x in (-0.401, 0, 0.401):
        m.door(x, -0.598, 0.106, 0.394, 0.694, WASH, WHITE, frame=False)
    # Laminate with a recessed stainless sink and draining ribs.
    for x, y, w, d in [(-0.57, -0.31, 0.079, 0.616), (0.278, -0.31, 0.665, 0.616),
                       (-0.293, -0.075, 0.476, 0.148), (-0.293, -0.571, 0.476, 0.094)]:
        m.plank(x, y, 0.806, w, d, 0.057, PORCELAIN, BONE)
    m.plank(-0.294, -0.342, 0.817, 0.477, 0.381, 0.007, STEEL, IRON)
    m.rod((-0.299, -0.328, 0.823), (-0.299, -0.328, 0.828), 0.032, STEEL, INK, 12)
    for i in range(7):
        m.plank(0.012 + i * 0.038, -0.345, 0.863, 0.009, 0.344, 0.005, STEEL, IRON)
    tap(m, -0.272, -0.089, 0.867)
    m.put(cup(TEAL), (0.368, -0.239, 0.865))
    m.put(cup(), (0.436, -0.417, 0.865), (0., 0., 1.4))
    m.plank(0, -0.032, 0.86, 1.21, 0.064, 0.076, PORCELAIN, BONE)
    return m


def cupboards():
    m = Piece()
    m.plank(0, -0.161, 0, 1.18, 0.322, 0.641, WASH, WALNUT)
    for i in (-1, 0, 1):
        m.door(i * 0.393, -0.347, 0.01, 0.384, 0.627, WASH, WHITE, (-1, 1, -1)[i + 1], False)
    m.plank(0, -0.171, -0.018, 1.201, 0.358, 0.021, NUT, WHITE)
    m.rod((-0.54, -0.147, -0.077), (0.54, -0.147, -0.077), 0.007, STEEL, BONE)
    for x in (-0.54, 0.54):
        m.rod((x, -0.147, -0.09), (x, -0.147, 0), 0.013, STEEL, IRON)
    for i in (-2, -1, 0, 1):
        x = i * 0.153
        m.rod((x, -0.155, -0.077), (x, -0.172, -0.261), 0.008, STEEL, IRON)
        m.pad((x, -0.169, -0.274), (0.052, 0.021, 0.073), STEEL, BONE, 0.8, n=8, rows=4)
    return m


def breakfast():
    m = Piece()
    m.legs(0.929, 0.646, 0.704, 0.034, OAK)
    m.plank(0, -0.323, 0.623, 0.96, 0.587, 0.103, OAK, WALNUT)
    m.plank(0, -0.323, 0.708, 1.043, 0.669, 0.039, PINE)
    m.plank(-0.112, -0.342, 0.748, 0.502, 0.683, 0.004, CHECK, BONE)
    m.plank(-0.112, -0.686, 0.589, 0.502, 0.006, 0.164, CHECK, BONE)
    for i in range(4):
        m.spun(0.094, -0.292, 0.751 + i * 0.013, [(0, 0.075), (0.022, 0.124), (0.025, 0.124),
                                               (0.005, 0.072), (0.005, 0)], PORCELAIN, BONE)
    m.put(cup(), (-0.234, -0.464, 0.752))
    m.put(cup(TEAL), (0.32, -0.239, 0.747), (0., 0, 0.51))
    return m


def chair():
    m = Piece()
    m.legs(0.335, 0.42, 0.427, 0.024, NUT, spread=0.021)
    m.plank(0, -0.219, 0.403, 0.414, 0.423, 0.042, NUT)
    m.pad((0, -0.218, 0.445), (0.391, 0.397, 0.042), WASH, WALNUT, 0.22)
    for x in (-0.167, 0.167):
        m.rod((x, -0.044, 0.422), (x, -0.014, 0.858), 0.019, NUT, WHITE)
        m.rod((x, -0.383, 0.205), (x, -0.034, 0.205), 0.011, NUT, BONE)
    for z in (0.642, 0.712, 0.782):
        m.plank(0., -0.027, z, 0.379, 0.028, 0.056, OAK)
    return m
