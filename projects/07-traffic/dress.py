"""What a car carries for its work: a light bar and shields, a boom and a hook,
ladders on a roof, a baker's name. build.py calls `dress` before it joins the parts.
"""
import math

import bmesh
from mathutils import Matrix, Vector

from liveries import uv


def place(car, key, at, sides=(1, -1), n=10, m=4, name="sign"):
    """Lettering on both flanks: `at(u, v, side)` is the point u of the way
    along towards the front and v of the way up."""
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    for s in sides:
        grid = [[bm.verts.new(at(i / n, j / m, s)) for j in range(m + 1)] for i in range(n + 1)]
        for i in range(n):
            for j in range(m):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                f = bm.faces.new([grid[a][b] for a, b in q])
                for loop, (a, b) in zip(f.loops, q):
                    u = a / n if s < 0 else 1 - a / n             # read from the left on either side
                    loop[layer].uv = uv(key, u, b / m)
                f.normal_update()
                if f.normal.y * s < 0:
                    f.normal_flip()
    return car.add(name, bm, "sign", 60, recalc=False)


def low(car, key, x0, x1, z0, z1, sides=(1, -1), out=0.0022):
    """On the doors, below the windows."""
    return place(car, key, lambda u, v, s: car.bow((x0 + (x1 - x0) * u, s * (car.side(x0 + (x1 - x0) * u, z0 + (z1 - z0) * v) + out), z0 + (z1 - z0) * v)), sides)


def high(car, key, x0, x1, v0, v1, sides=(1, -1)):
    """On the panels beside and behind the windows."""
    return place(car, key, lambda u, v, s: car.above(x0 + (x1 - x0) * u, v0 + (v1 - v0) * v, s, 0.0025), sides)


def flat(car, key, corners, facing, name="sign"):
    """On a flat place: lower left, lower right, upper right, upper left as it is read."""
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    f = bm.faces.new([bm.verts.new(Vector(c)) for c in corners])
    for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[layer].uv = uv(key, u, v)
    f.normal_update()
    if f.normal.dot(Vector(facing)) < 0:
        f.normal_flip()
    return car.add(name, bm, name, 60, recalc=False)


def dome(car, name, lo, hi, mat):
    """A moulded lens, softer at the top."""
    ob = car.box(name, lo, hi, mat, 0.022, 4, warp=False)
    top, low_ = hi[2], lo[2]
    cy, cx = (lo[1] + hi[1]) / 2, (lo[0] + hi[0]) / 2
    for v in ob.data.vertices:
        t = max(0.0, (v.co.z - low_) / (top - low_))
        v.co.x = cx + (v.co.x - cx) * (1 - 0.22 * t * t)
        v.co.y = cy + (v.co.y - cy) * (1 - 0.05 * t * t)
    return ob


def cruiser(car):
    roof = car.s["roof"]
    x0, x1 = -0.47, -0.17
    car.box("bar", (x0, -0.61, roof + 0.022), (x1, 0.61, roof + 0.052), "black", 0.012, 3, warp=False)
    for s in (-1, 1):
        car.box("bar_foot", (x0 + 0.08, s * 0.50 - 0.05, roof - 0.045), (x1 - 0.08, s * 0.50 + 0.05, roof + 0.03), "black", 0.01, 2, warp=False)
        a, b = sorted((s * 0.095, s * 0.60))
        dome(car, "dome", (x0 + 0.012, a, roof + 0.05), (x1 - 0.012, b, roof + 0.150), "red" if s > 0 else "blue")
    dome(car, "takedown", (x0 + 0.03, -0.09, roof + 0.05), (x1 - 0.03, 0.09, roof + 0.125), "reverse")
    # a push bar on the bumper
    x = car.nose + 0.115
    for s in (-1, 1):
        car.tube("push", [(x - 0.10, s * 0.27, 0.36), (x, s * 0.27, 0.40), (x + 0.012, s * 0.27, 0.62), (x - 0.02, s * 0.26, 0.80), (x - 0.07, s * 0.25, 0.86)], 0.021, "black", 8)
        car.box("push_pad", (x + 0.010, s * 0.27 - 0.026, 0.42), (x + 0.036, s * 0.27 + 0.026, 0.72), "rubber", 0.006, 2, warp=False)
    for z in (0.47, 0.70):
        car.tube("push_bar", [(x + 0.002, y, z) for y in (-0.27, -0.1, 0.1, 0.27)], 0.016, "black", 8)
    # the lamp by the driver's window
    y, z = car.belt(0.86)
    head = Vector((0.93, y + 0.045, z + 0.17))
    car.tube("spot_arm", [(0.80, y - 0.03, z + 0.06), (0.86, y + 0.02, z + 0.10), head - Vector((0.05, 0, 0.02))], 0.010, "chrome", 8)
    car.tube("spot", [head - Vector((0.07, 0, 0)), head - Vector((0.05, 0, 0)), head + Vector((0.03, 0, 0))], 0.062, "chrome", 16)
    car.tube("spot_glass", [head + Vector((0.029, 0, 0)), head + Vector((0.036, 0, 0))], 0.055, "reverse", 16)
    for yy, h in ((0.34, 0.95), (-0.30, 0.46)):
        zz = car.lid(-2.0, yy)
        car.tube("mast", [(-2.0, yy, zz - 0.01), (-2.0, yy, zz + 0.05)], 0.014, "black", 8)
        car.tube("mast_rod", [(-2.0, yy, zz + 0.04), (-2.03, yy, zz + h)], 0.0025, "black", 5)
    low(car, "shield", 0.12, 0.46, 0.605, 0.90)
    low(car, "police", -0.84, 0.72, 0.34, 0.512)
    low(car, "unit", 1.80, 1.95, 0.70, 0.835)
    low(car, "dial", -2.16, -1.76, 0.735, 0.82)
    z = lambda x, y: car.lid(x, y) + 0.003
    flat(car, "police_white", [(-2.20, 0.42, z(-2.20, 0.42)), (-2.20, -0.42, z(-2.20, 0.42)), (-1.98, -0.42, z(-1.98, 0.42)), (-1.98, 0.42, z(-1.98, 0.42))], (0, 0, 1))


def tow(car):
    a, b = car.s["bed"]
    deck = 1.02
    car.box("deck", (a - 0.04, -0.83, deck - 0.05), (b + 0.02, 0.83, deck + 0.012), "deck", 0.006, 1, warp=False)
    for s in (-1, 1):                                             # tool chests along both sides
        lo, hi = sorted((s * 0.52, s * 0.82))
        car.box("chest", (a + 0.10, lo, deck), (b - 0.05, hi, deck + 0.30), "paint", 0.012, 2, warp=False)
        for x in (a + 0.36, a + 1.08):
            car.box("chest_catch", (x - 0.05, s * 0.822 - 0.004, deck + 0.17), (x + 0.05, s * 0.822 + 0.004, deck + 0.215), "chrome", 0.002, 1, warp=False)
        # the mast and the boom: a pair of beams that meet over the tail
        car.tube("mast", [(b - 0.12, s * 0.40, deck), (b - 0.26, s * 0.17, deck + 0.92)], 0.040, "paint", 8)
        car.tube("stay", [(a + 0.62, s * 0.40, deck), (b - 0.28, s * 0.17, deck + 0.86)], 0.026, "paint", 8)
        car.tube("boom", [(b - 0.42, s * 0.26, deck + 0.10), (b - 0.95, s * 0.17, deck + 0.52), (a - 0.62, s * 0.055, deck + 1.16)], 0.046, "paint", 8)
    for t in (0.25, 0.55, 0.85):
        x, z, w = b - 0.42 + (a - 0.20 - b) * t, deck + 0.10 + 1.06 * t, 0.26 - 0.20 * t
        car.tube("rung", [(x, -w, z), (x, w, z)], 0.022, "paint", 8)
    car.tube("drum", [(b - 0.62, -0.17, deck + 0.20), (b - 0.62, 0.17, deck + 0.20)], 0.085, "steel", 18)
    for s in (-1, 1):
        car.tube("drum_cheek", [(b - 0.62, s * 0.17, deck + 0.20), (b - 0.62, s * 0.185, deck + 0.20)], 0.125, "deck", 18)
    top = Vector((a - 0.62, 0, deck + 1.16))
    car.tube("pulley", [top + Vector((0, -0.03, 0)), top + Vector((0, 0.03, 0))], 0.085, "steel", 18)
    car.tube("cable", [(b - 0.62, 0, deck + 0.285), top + Vector((0.02, 0, 0.088)), top + Vector((-0.06, 0, 0.06)), top + Vector((-0.086, 0, 0)), top + Vector((-0.086, 0, -0.62))], 0.0075, "steel", 6)
    foot = top + Vector((-0.086, 0, -0.62))
    car.box("block", (foot.x - 0.035, -0.025, foot.z - 0.13), (foot.x + 0.035, 0.025, foot.z + 0.02), "yellow", 0.01, 2, warp=False)
    car.tube("hook", [foot + Vector((r * math.cos(t) + 0.005, 0, -0.22 + r * math.sin(t))) for t, r in ((math.radians(100 - k * 26), 0.055 + 0.002 * k) for k in range(11))], 0.013, "yellow", 8)
    # the sling, folded up behind
    for s in (-1, 1):
        car.tube("sling", [(a - 0.05, s * 0.30, 0.52), (a - 0.40, s * 0.30, 0.50), (a - 0.55, s * 0.30, 0.58)], 0.030, "deck", 8)
    car.tube("sling_bar", [(a - 0.55, -0.62, 0.58), (a - 0.55, 0.62, 0.58)], 0.036, "deck", 10)
    for s in (-1, 1):
        for k in range(7):
            car.tube("chain", [(a - 0.55 + 0.012 * (k % 2), s * 0.56, 0.55 - 0.036 * k), (a - 0.55 - 0.012 * (k % 2), s * 0.56, 0.51 - 0.036 * k)], 0.007, "steel", 5)
    # amber lamps over the cab
    roof, x = car.s["roof"], -0.10
    roof -= 0.022
    car.box("bar", (x - 0.10, -0.52, roof + 0.012), (x + 0.10, 0.52, roof + 0.040), "black", 0.01, 2, warp=False)
    for s in (-1, 1):
        car.box("bar_foot", (x - 0.06, s * 0.44 - 0.04, roof - 0.09), (x + 0.06, s * 0.44 + 0.04, roof + 0.02), "black", 0.01, 2, warp=False)
        lo, hi = sorted((s * 0.26, s * 0.51))
        dome(car, "dome", (x - 0.085, lo, roof + 0.038), (x + 0.085, hi, roof + 0.155), "beacon")
    car.tube("work_lamp", [(b - 0.20, 0.0, deck + 0.98), (b - 0.27, 0.0, deck + 0.98)], 0.06, "reverse", 14)
    low(car, "tow", -0.30, 0.68, 0.705, 0.965)
    low(car, "tow_no", 1.72, 1.94, 0.80, 0.935)


def van(car):
    roof = car.s["roof"]
    sill = car.s["sill"]
    # cooperative: ladders on a rack, a beacon, the name on the side
    first = len(car.parts)
    z = roof + 0.085
    for x in (-2.1, -0.9, 0.35):
        car.tube("rack", [(x, -0.74, roof - 0.12), (x, -0.70, z), (x, 0.70, z), (x, 0.74, roof - 0.12)], 0.016, "black", 8)
    for y in (0.18, 0.56):
        car.box("rail", (-2.40, y - 0.014, z + 0.016), (0.75, y + 0.014, z + 0.082), "steel", 0.004, 1, warp=False)
    for k in range(11):
        x = -2.25 + k * 0.288
        car.tube("rung", [(x, 0.18, z + 0.05), (x, 0.56, z + 0.05)], 0.013, "steel", 8)
    car.tube("pipe", [(-2.0, -0.42, z + 0.075), (0.5, -0.42, z + 0.075)], 0.058, "white", 14)     # drawings and long fuses
    for x in (-2.0, 0.5):
        car.tube("pipe_cap", [(x - 0.03, -0.42, z + 0.075), (x + 0.03, -0.42, z + 0.075)], 0.065, "black", 14)
    car.tube("beacon_foot", [(0.72, -0.30, roof - 0.03), (0.72, -0.30, roof + 0.045)], 0.075, "black", 16)
    car.tube("beacon_dome", [(0.72, -0.30, roof + 0.045), (0.72, -0.30, roof + 0.15)], 0.062, "beacon", 16)
    high(car, "electric", -2.25, -0.35, 0.22, 0.82, (1,))
    high(car, "electric", -0.96, -0.02, 0.30, 0.62, (-1,))
    low(car, "electric_no", 0.72, 1.02, 0.80, 0.98)
    car.alone("opt_electric", first)
    first = len(car.parts)
    high(car, "bakery", -2.05, -0.60, 0.16, 0.90, (1,))
    high(car, "bakery", -2.30, -1.20, 0.22, 0.84, (-1,))
    car.alone("opt_bakery", first)
    # shelves and boxes, seen through the back windows
    for x0, x1 in ((-2.30, -1.35), (-1.25, -0.35)):
        for k, zz in enumerate((0.95, 1.35)):
            car.box("shelf", (x0, 0.46, zz), (x1, 0.80, zz + 0.02), "deck", 0.0, 1, warp=False)
            car.box("carton", (x0 + 0.08 + 0.1 * k, 0.50, zz + 0.02), (x0 + 0.46, 0.76, zz + 0.24 - 0.04 * k), "cloth", 0.004, 1, warp=False)
    car.box("bulkhead", (0.16, -0.80, 0.42), (0.19, 0.80, roof - 0.16), "dash", 0.0, 1, warp=False)
    car.box("step", (car.tail - 0.16, -0.50, sill + 0.08), (car.tail - 0.02, 0.50, sill + 0.115), "deck", 0.004, 1, warp=False)


def dials(car):
    """The faces behind the steering wheel, and two needles the game turns."""
    hub = Vector(car.pose["hands"])
    x, y, z = hub.x + 0.135, hub.y, hub.z + 0.050
    lean = Matrix.Rotation(math.radians(-14), 3, "Y")
    w, h = 0.160, 0.080

    def at(u, v, out=0.0):
        return Vector((x, y, z)) + lean @ Vector((-out, -u * w, v * h))
    car.box("binnacle", (x + 0.002, y - w - 0.02, z - h - 0.02), (x + 0.03, y + w + 0.02, z + h + 0.02), "dash", 0.008, 2, warp=False, turn=lean, about=(x, y, z))
    flat(car, "gauges", [at(-1, -1), at(1, -1), at(1, 1), at(-1, 1)], (-1, 0, 0), "gauge")
    # needle: its own z points at the driver, it lies along its own x at zero turn
    c = at(300 / 512 - 1, 1 - 290 / 256, 0.004)
    axis = (lean @ Vector((-1, 0, 0))).normalized()
    right = (lean @ Vector((0, -1, 0))).normalized()
    frame = Matrix((right, axis.cross(right), axis)).transposed()
    first = len(car.parts)
    car.tube("needle", [(-0.012, 0, 0), (0.062, 0, 0)], 0.0016, "red", 4)
    car.tube("needle_hub", [(0, 0, -0.002), (0, 0, 0.004)], 0.007, "black", 10)
    car.alone("needle", first, Matrix.Translation(c) @ frame.to_4x4())


def dress(car):
    dials(car)
    {"cruiser": cruiser, "tow": tow, "van": van}.get(car.kind, lambda c: None)(car)
