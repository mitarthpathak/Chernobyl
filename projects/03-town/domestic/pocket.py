"""Small removable things on the hall shelf, and the switch by the door.

Local -Y faces the viewer. Optical barrels and countersinks need considerably
more sides than the same fittings seen at the scale of the whole house.
"""
from math import cos, sin, tau, pi

from craft import (BONE, BRASS, DENIM, GLASS, INK, IRON, MILK, PAPER, PATINA, PORCELAIN,
                   RUST, STEEL, TEAL, WHITE, Piece)

SILVER = (0.81, 0.78, 0.70)
PETROL = (0.028, 0.064, 0.074)


def plate():
    """A rounded Bakelite surround with two slotted screws, 82 × 119 mm."""
    m = Piece()
    m.pad((0, -0.004, 0), (0.082, 0.012, 0.119), PORCELAIN, BONE, 0.21, n=16, rows=8)
    m.pad((0, -0.009, 0), (0.054, 0.012, 0.071), PORCELAIN, IRON, 0.17, n=12, rows=6)
    for height in (-0.046, 0.046):
        m.rod((0, -0.006, height), (0, -0.011, height), 0.004, STEEL, PATINA, 12)
        m.plank(0, -0.0113, height, 0.006, 0.001, 0.0011, STEEL, INK)
    return m


def rocker():
    m = Piece()
    m.pad((0, 0, 0), (0.046, 0.022, 0.061), PORCELAIN, (0.60, 0.50, 0.374),
          0.25, n=16, rows=8)
    m.plank(0, -0.011, 0.016, 0.0175, 0.002, 0.0042, MILK, (0.9, 0.42, 0.16))
    for i in range(3):
        m.plank(0, -0.011, -0.021 + i * 0.0037, 0.021, 0.002, 0.001, PORCELAIN, BONE)
    return m


def mug():
    """Empty enamelware with a rolled rim, foot and hand-stamped cornflowers."""
    m = Piece()
    m.spun(0, 0, 0, [(0.003, 0), (0.003, 0.028), (0, 0.0295), (0, 0.032),
                      (0.005, 0.035), (0.086, 0.042), (0.086, 0.039),
                      (0.009, 0.032), (0.009, 0.)], PORCELAIN, BONE, 48)
    m.spun(0, 0, 0, [(0.083, 0.04165), (0.0845, 0.043), (0.0875, 0.0435),
                      (0.089, 0.042), (0.089, 0.039), (0.088, 0.038), (0.082, 0.039)],
           PORCELAIN, PETROL, 48)
    for z in (0.012, 0.074, 0.078):
        r = 0.0353 + 0.007 * (z - 0.005) / 0.081
        m.spun(0, 0, 0, [(z, r), (z + 0.0016, r + 0.00014)], PORCELAIN, TEAL, 48)
    for x, z in ((0.04, 0.073), (0.036, 0.019)):
        m.rod((x - 0.004, 0, z), (x + 0.005, 0, z), 0.008, PORCELAIN, BONE, 16)
    m.curve([(0.04 + cos(pi / 2 - pi * i / 20) * 0.027, 0.,
              0.046 + sin(pi / 2 - pi * i / 20) * 0.027) for i in range(21)],
            0.005, PORCELAIN, BONE, 12)

    def point(a, z, over=0.00036):
        r = 0.035 + (z - 0.005) * 0.007 / 0.081 + over
        return sin(a) * r, -cos(a) * r, z

    def stroke(a, z, angle, size, w, ink):
        # Stagger the vanishing point of each dab for a slightly uneven stamp.
        def pt(u, v):
            return point(a + (u*cos(angle) - v*sin(angle)) / 0.039,
                         z + v*cos(angle) + u*sin(angle))
        for i in range(6):
            t = i * pi / 6
            s = t + pi / 6
            ring = [pt(size*i/6, -w*sin(t)), pt(size*(i+1)/6, -w*sin(s)),
                    pt(size*(i+1)/6, w*sin(s)), pt(size*i/6, w*sin(t))]
            if i == 0:
                ring.pop()
            if i == 5:
                ring.pop(1)
            m.face(ring, PORCELAIN, color=ink)

    for j, a in enumerate((0, 1.02, 2.11, pi, pi + 1, tau - 1.03)):
        z = 0.048 + 0.004 * cos(3*a)
        for i in (-1, 1):
            stroke(a, 0.025, pi/2 - 1.03*i, 0.018, 0.0035, TEAL)
        stroke(a, 0.018, pi/2, z - 0.018, 0.00058, TEAL)
        for i in range(9):
            stroke(a, z, tau*i/9 + j, 0.011 + 0.002*cos(5*i), 0.00246,
                   (0.08, 0.206, 0.38) if i % 2 else (0.122, 0.283, 0.394))
        m.face([point(a + 0.096*cos(i*tau/10), z + 0.0038*sin(i*tau/10), 0.00078)
                for i in range(10)], PORCELAIN, color=(0.83, 0.477, 0.07))
    # Fine scratches through the enamel on the base.
    for i in range(9):
        a = 12.3 * i
        m.face([point(a, 0.007), point(a + 0.086, 0.008),
                point(a + 0.022, 0.01)], STEEL, color=IRON)
    return m


def _screw(m, x, y, z, side=1, radius=0.0019):
    m.rod((x, y - side*0.001, z), (x, y + side*0.00042, z), radius, STEEL, SILVER, 12)
    m.plank(x, y + side*0.0005, z - 0.00027, radius*1.64, 0.00033, 0.00054, STEEL, INK)


def _knob(m, x, y, z, r, h, material=STEEL, c=SILVER):
    m.rod((x, y, z), (x, y, z+h), r, material, c, 32)
    for i in range(26):
        a = tau*i/26
        u, v = x + r*cos(a), y + r*sin(a)
        m.rod((u, v, z+0.0004), (u, v, z+h-0.0006), 0.00045, material, c, 5)


def rangefinder():
    """Thread mount camera with a pressed top, winding wheels and cloth back."""
    m = Piece()
    m.pad((0, -0.021, 0.039), (0.14, 0.042, 0.078), STEEL, SILVER, 0.15, 24, 10)
    m.pad((0, -0.021, 0.033), (0.141, 0.044, 0.052), DENIM, (0.148, 0.138, 0.116),
          0.14, 28, 10)
    m.plank(0, -0.021, 0.0, 0.128, 0.035, 0.004, STEEL, SILVER)
    m.plank(0, -0.021, 0.076, 0.129, 0.036, 0.002, STEEL, SILVER)
    for s in (-1, 1):
        x = s * 0.066
        m.rod((x, -0.021, 0.055), (x + s*0.008, -0.021, 0.055), 0.0032, STEEL, IRON, 16)
        m.curve([(s*(0.076+0.004*cos(tau*i/24)), -0.021, 0.055+0.005*sin(tau*i/24))
                 for i in range(24)], 0.00088, STEEL, SILVER, 7, True)
        _knob(m, 0.052*s, -0.021, 0.077, 0.011, 0.008)
        m.rod((0.052*s, -0.021, 0.084), (0.052*s, -0.021, 0.0856), 0.007, STEEL, IRON, 24)
        for z in (0.011, 0.055):
            _screw(m, 0.058*s, 0.0011, z)
    m.plank(0., -0.019, 0.078, 0.021, 0.019, 0.0025, STEEL, INK)
    for s in (-1, 1):
        m.plank(0.008*s, -0.019, 0.0805, 0.005, 0.019, 0.0015, STEEL, SILVER)
    _knob(m, -0.018, -0.019, 0.077, 0.006, 0.008, STEEL, IRON)
    m.rod((-0.031, -0.03, 0.077), (-0.031, -0.03, 0.083), 0.005, STEEL, SILVER, 20)
    m.rod((-0.031, -0.03, 0.083), (-0.031, -0.03, 0.0835), 0.002, STEEL, INK, 12)
    for x, w in ((-0.04, 0.011), (0.041, 0.024)):
        m.plank(x, -0.042, 0.059, w+0.004, 0.004, 0.015, STEEL, IRON)
        m.plank(x, -0.044, 0.061, w, 0.001, 0.011, GLASS, PETROL)
        _screw(m, x*0.59, -0.042, 0.066, -1)
    m.rod((0.041, 0, 0.066), (0.041, 0.004, 0.066), 0.008, STEEL, INK, 24)
    m.rod((0.041, 0.004, 0.066), (0.041, 0.005, 0.066), 0.0057, GLASS, TEAL, 24)
    # Tripod socket and rear latch.
    m.rod((0.029, -0.022, 0.0001), (0.029, -0.022, -0.0003), 0.007, BRASS, PATINA, 20)
    m.rod((0.029, -0.022, -0.0003), (0.029, -0.022, -0.0007), 0.004, STEEL, INK, 20)
    m.plank(-0.064, 0.001, 0.022, 0.006, 0.004, 0.024, STEEL, IRON)
    m.plank(-0.064, 0.003, 0.023, 0.0046, 0.003, 0.009, STEEL, SILVER)
    # Focus ring, aperture witness marks, curved front element and retaining lip.
    for front, rear, r, mat, c in (
            (0.046, 0.038, 0.028, STEEL, SILVER), (0.049, 0.046, 0.025, STEEL, IRON),
            (0.061, 0.049, 0.022, STEEL, INK), (0.065, 0.061, 0.022, STEEL, SILVER),
            (0.074, 0.065, 0.021, STEEL, INK), (0.075, 0.074, 0.021, STEEL, SILVER),
            (0.0755, 0.075, 0.0203, STEEL, INK), (0.076, 0.0755, 0.014, STEEL, IRON),
            (0.077, 0.076, 0.013, STEEL, INK)):
        m.rod((0, -rear, 0.035), (0, -front, 0.035), r, mat, c, 48)
    for i in range(50):
        x, h = cos(i*tau/50), sin(i*tau/50)
        m.rod((0.022*x, -0.051, 0.035+0.022*h), (0.022*x, -0.060, 0.035+0.022*h),
              0.00076, STEEL, INK, 5)
        m.rod((0.021*x, -0.066, 0.035+0.021*h),
              (0.021*x, -0.066-(0.005 if i % 5 == 0 else 0.0023), 0.035+0.021*h),
              0.00032, STEEL, WHITE, 5)
    for i in range(6):
        a = tau*i/6
        _screw(m, 0.0248*sin(a), -0.046, 0.035+0.0248*cos(a), -1, 0.0016)
    m.rod((0., -0.048, 0.060), (0., -0.048, 0.061), 0.00162, PORCELAIN, RUST, 10)
    m.pad((0, -0.077, 0.035), (0.022, 0.005, 0.022), GLASS,
          (0.08, 0.136, 0.182), 1.0, 32, 14)
    return m


def alarm_clock():
    """Twin bells, two winders, silent hands and twelve minute groups."""
    m = Piece()
    plum = (0.372, 0.085, 0.058)
    z = 0.071
    m.rod((0, -0.002, z), (0, -0.051, z), 0.058, PORCELAIN, plum, 48)
    m.rod((0, -0.051, z), (0, -0.055, z), 0.058, STEEL, PATINA, 48, 0.055)
    m.rod((0, -0.055, z), (0, -0.056, z), 0.052, PAPER, BONE, 48)
    m.rod((0, -0.002, z), (0, 0, z), 0.051, STEEL, IRON, 48)
    for s in (-1, 1):
        m.rod((0.024*s, -0.03, 0.029), (0.039*s, -0.03, 0.001),
              0.0046, STEEL, SILVER, 16, 0.002)
        m.rod((0.039*s, -0.03, 0.003), (0.039*s, -0.03, 0.0), 0.0055, STEEL, INK, 16)
        m.rod((0.023*s, -0.025, 0.117), (0.042*s, -0.025, 0.157),
              0.003, BRASS, PATINA, 12)
        bell = Piece()
        bell.spun(0, 0, 0, [(0.016, 0), (0.013, 0.012), (0.009, 0.018),
                             (0, 0.025), (0, 0.028), (0.014, 0.0184),
                             (0.019, 0.011), (0.02, 0.0045), (0.021, 0)],
                  PORCELAIN, plum, 28)
        bell.spun(0, 0, 0, [(0.0, 0.028), (0.003, 0.027)], BRASS, PATINA, 28)
        m.put(bell, (0.032*s, -0.025, 0.136), (0, 0.42*s, 0))
        m.rod((s*0.018, -0.002, z), (s*0.018, 0.011, z), 0.003, BRASS, PATINA, 16)
        m.pad((s*0.018, 0.01, z), (0.022, 0.003, 0.011), BRASS, PATINA,
              0.4, 12, 6, (0, s*0.64, 0))
        _screw(m, 0.04*s, 0, z, 1, 0.0029)
    m.curve([(0.024*cos(i*pi/20), -0.025, 0.127+0.042*sin(i*pi/20))
             for i in range(21)], 0.0019, BRASS, PATINA, 8)
    m.rod((0, -0.025, 0.125), (0, -0.025, 0.142), 0.0018, STEEL, IRON, 10)
    m.rod((-0.007, -0.025, 0.142), (0.007, -0.025, 0.142), 0.0045, STEEL, SILVER, 12)
    for i in range(60):
        u, v = sin(i*tau/60), cos(i*tau/60)
        r = 0.039 if i % 5 == 0 else 0.046
        m.rod((u*r, -0.0561, z+v*r), (u*0.049, -0.0561, z+v*0.049),
              0.0016 if i % 5 == 0 else 0.00046, PAPER, PETROL, 5)
    for a, length, w, colour, d in (
            (-1.04, 0.031, 0.0027, INK, 0.058),
            (1.09, 0.041, 0.0019, INK, 0.062),
            (2.71, 0.045, 0.00085, RUST, 0.065)):
        u, v = sin(a), cos(a)
        m.rod((-u*0.009, -d, z-v*0.009), (u*length, -d, z+v*length),
              w, PORCELAIN, colour, 8, w*0.63)
    m.rod((0, -0.053, z), (0, -0.067, z), 0.004, BRASS, PATINA, 16)
    return m
