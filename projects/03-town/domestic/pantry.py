"""Two counter arrangements for the long, narrow kitchens.

The top is 785 mm high. The tallest piece must clear a 1328 mm dish rack.
Shared wood, enamel and metal finishes are assigned to the mesh in Godot.
"""
from math import cos, pi, sin

from craft import (BONE, BRASS, CHECK, GLASS, INK, IRON, NUT, OAK, PAPER,
                   PATINA, PINE, PORCELAIN, RUST, STEEL, TEAL, WASH, Piece)


def sideboard(tea):
    """Painted pair of doors with a shallow drawer and a lipped top."""
    m = Piece()
    m.plank(0, -0.173, 0, 0.854, 0.304, 0.086, NUT, IRON)
    m.plank(0, -0.181, 0.081, 0.912, 0.349, 0.679, OAK)
    for d in (-1, 1):
        x = d * 0.221
        m.plank(x, -0.367, 0.101, 0.434, 0.023, 0.477, WASH)
        m.plank(x, -0.38, 0.133, 0.367, 0.006, 0.409, WASH, BONE)
        m.rod((d * 0.061, -0.377, 0.484), (d * 0.061, -0.402, 0.484), 0.014, BRASS, PATINA)
    m.plank(0, -0.367, 0.585, 0.875, 0.024, 0.154, PINE, BONE)
    m.pull(-0.196, -0.38, 0.665, 0.139)
    m.pull(0.196, -0.38, 0.665, 0.139)
    m.plank(0, -0.206, 0.754, 0.942, 0.412, 0.031, PORCELAIN, BONE)
    m.plank(0, -0.014, 0.785, 0.938, 0.022, 0.061, WASH)
    if tea:
        m.put(_samovar(), (-0.17, -0.184, 0.785))
        for x, y, angle in [(0.15, -0.246, -0.24), (0.307, -0.187, 0.62)]:
            m.put(_tea_glass(), (x, y, 0.785), (0, 0, angle))
    else:
        m.put(_bread_bin(), (0.177, -0.067, 0.785))
        # A cloth folded over the front lip, under the jars.
        m.plank(-0.23, -0.233, 0.785, 0.349, 0.37, 0.004, CHECK, BONE)
        m.plank(-0.23, -0.416, 0.585, 0.349, 0.004, 0.202, CHECK, BONE)
        for z in (0.603, 0.615):
            m.plank(-0.23, -0.419, z, 0.35, 0.003, 0.005, CHECK, RUST)
        for i, (x, y, h, tint) in enumerate([(-0.321, -0.14, 0.192, TEAL),
                                            (-0.16, -0.184, 0.134, RUST),
                                            (-0.268, -0.297, 0.116, PATINA)]):
            m.spun(x, y, 0.789, [(0, 0.052), (0.009, 0.059), (h - 0.03, 0.059),
                                  (h - 0.014, 0.049), (h, 0.049)], GLASS, tint)
            m.spun(x, y, 0.789, [(0.035, 0.06), (0.072, 0.06)], PAPER, BONE)
            m.spun(x, y, 0.789, [(h - 0.007, 0.053), (h + 0.004, 0.053),
                                  (h + 0.004, 0)], STEEL, BONE if i == 0 else IRON)
    return m


def _samovar():
    """Brass urn on a metal tray with ebonised handles and a lever tap."""
    m = Piece()
    m.spun(0, -0.028, 0, [(0, 0.178), (0.011, 0.193), (0.012, 0.187),
                           (0.005, 0.168), (0.005, 0)], STEEL, BONE, 24, 0.88)
    m.spun(0, 0, 0.005, [(0, 0.089), (0.013, 0.09), (0.022, 0.066), (0.057, 0.054),
                          (0.077, 0.065), (0.101, 0.062), (0.133, 0.095),
                          (0.182, 0.112), (0.264, 0.111), (0.303, 0.095),
                          (0.318, 0.096), (0.326, 0.112), (0.337, 0.112),
                          (0.365, 0.045), (0.369, 0.044), (0.407, 0.051),
                          (0.409, 0.039), (0.389, 0)], BRASS, (0.83, 0.542, 0.213), 24)
    for side in (-1, 1):
        a, b = side * 0.103, side * 0.169
        m.curve([(a, 0, 0.274), (b, 0, 0.265), (b, 0, 0.182), (a, 0, 0.19)],
                0.009, BRASS, PATINA)
        m.rod((b, 0, 0.185), (b, 0, 0.261), 0.014, NUT, INK)
        m.rod((0.076 * side, 0, 0.346), (0.076 * side, 0, 0.365), 0.011, NUT, INK)
    m.curve([(0, -0.078, 0.142), (0, -0.164, 0.142), (0, -0.177, 0.13),
             (0, -0.177, 0.107)], 0.012, BRASS, PATINA)
    m.rod((0, -0.152, 0.126), (0, -0.152, 0.185), 0.008, STEEL, BONE)
    m.rod((-0.027, -0.152, 0.188), (0.027, -0.152, 0.188), 0.006, NUT, INK)
    return m


def _tea_glass():
    m = Piece()
    m.spun(0, 0, 0, [(0, 0.043), (0.008, 0.044), (0.011, 0.036), (0.051, 0.038),
                      (0.054, 0.036)], BRASS, PATINA, 12)
    m.spun(0, 0, 0, [(0.05, 0.036), (0.103, 0.04), (0.103, 0.037),
                      (0.092, 0.036), (0.091, 0)], GLASS, (0.38, 0.19, 0.091), 12)
    m.curve([(0.035, 0, 0.054), (0.061, 0, 0.067), (0.065, 0, 0.022),
             (0.034, 0, 0.017)], 0.004, BRASS, PATINA, 6)
    return m


def _bread_bin():
    """Lacquered roll-top bread box with two end plates and a pull."""
    m = Piece()
    m.plank(0, -0.135, 0, 0.414, 0.269, 0.045, STEEL, IRON)
    m.plank(0, -0.056, 0.042, 0.409, 0.112, 0.18, WASH, TEAL)
    for side in (-1, 1):
        x = side * 0.205
        m.plank(x, -0.184, 0.04, 0.009, 0.154, 0.029, WASH, TEAL)
        arc = [(x, -0.11 - 0.155 * sin(i * pi / 22), 0.068 + 0.155 * cos(i * pi / 22))
               for i in range(12)]
        for a, b in zip(arc, arc[1:]):
            fan = [(x, -0.11, 0.068), a, b]
            m.face(fan[::side], WASH, color=TEAL)
        m.curve(arc, 0.005, WASH, TEAL)
    for i in range(11):
        angle = (i + 0.5) * pi / 22
        slat = Piece()
        slat.plank(0, 0, -0.006, 0.4, 0.024, 0.012, PINE, BONE)
        m.put(slat, (0, -0.11 - 0.152 * sin(angle), 0.068 + 0.152 * cos(angle)), (angle, 0, 0))
    m.plank(0, -0.265, 0.04, 0.403, 0.014, 0.036, WASH, TEAL)
    m.pull(0, -0.266, 0.061, 0.096)
    return m
