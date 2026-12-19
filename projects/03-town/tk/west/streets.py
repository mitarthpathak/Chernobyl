"""Connected pavement, road surface, drainage and overhead supply."""

import math
import random
from mathutils import Vector

from .. import street_kit as sk
from ..core import instance, light, mul
from .kit import Block, Parts, BONE, PAVING, ROAD, SOIL, point, rect

# Insets at the edge of BUILD match the old 13 cm kerbs and 5 cm verges.
# The last two entries are the sidewalk depths along X and Z respectively.
STREETS = (
    (-78.2, 10.2, -36, 18.1, 1.5, 1.6),       # Ashgrove
    (-78.2, -28.3, -71.8, 45.5, 1.3, 1.2),   # Orchard Road
    (-43.6, -28.3, -38.4, 45.5, 1.3, 1.2),   # School Street
    (-75, -28.3, 34, -22.9, 1.3, 1.2),       # Garden Lane
    (-75, 40.5, -41, 45.5, 1.3, 1.2),        # garage row
)
PAVED = (
    (-70.5, -10.5, -45.0, 8.6),       # market square
    (-61.4, 19.7, -54.6, 26.1),       # school entrance
    (-79.5, 46.7, -55.0, 55.0),       # garage hardstanding
    (-88.5, 10.4, -79.5, 17.6),       # workshop court
    (24.5, -36.2, 34.5, -29.5),       # court at the end of Garden Lane
)


def classify(x, z):
    if x >= -36 and z >= -22:
        return "old"
    paved = False
    for a, b, c, d, sx, sz in STREETS:
        if a <= x < c and b <= z < d:
            return "road"
        if a - sx <= x < c + sx and b - sz <= z < d + sz:
            paved = True
    if paved:
        return "sidewalk"
    if any(a <= x < c and b <= z < d for a, b, c, d in PAVED):
        return "concrete_yard"
    return "lawn_overgrown"


def _ticks(values, lo, hi, step):
    bounds = sorted({lo, hi, *(round(v, 4) for v in values if lo < v < hi)})
    points = [lo]
    for a, b in zip(bounds, bounds[1:]):
        n = math.ceil((b - a) / step)
        points.extend(a + (b - a) * i / n for i in range(1, n + 1))
    return points


def _height(kind):
    if kind == "road":
        return ROAD
    return SOIL if kind == "lawn_overgrown" else PAVING


def _shade(x, z, kind):
    if kind == "road":
        # Damp wheel tracks carry the old street's material into the extension.
        if 10.2 <= z <= 18.1:
            across, along, centre, width = z, x, 14.15, 7.9
        elif -28.3 <= z <= -22.9:
            across, along, centre, width = z, x, -25.6, 5.4
        elif z >= 40.5:
            across, along, centre, width = z, x, 43, 5
        else:
            across, along, centre, width = x, z, -75 if x < -55 else -41, 6.4 if x < -55 else 5.2
        track = abs(across - centre - 0.08 * math.sin(along * 0.38)) - width / 4
        c = 0.71 + 0.3 * math.exp(-((abs(track) - 0.72) / 0.34) ** 2)
        return (c, c, c * 1.03)
    if kind == "lawn_overgrown":
        v = 0.69 + 0.09 * math.sin(x * 0.45 + z * 0.8) + 0.055 * math.cos(z * 2.2 - x)
        return (v, v * 0.90, v * 0.84)
    c = 0.83 + 0.06 * math.cos(1.4 * x + 0.54 * z)
    return (c, c, c * 0.98)


def ground():
    """Build a single top at each cell. No intersecting sheets at crossings."""
    xs, zs = {-36}, {-22}
    for a, b, c, d, sx, sz in STREETS:
        xs.update((a - sx, a, c, c + sx))
        zs.update((b - sz, b, d, d + sz))
    for a, b, c, d in PAVED:
        xs.update((a, c))
        zs.update((b, d))
    xs = _ticks(xs, -102, 44, 2.25)
    zs = _ticks(zs, -51, 62, 2.25)
    surfaces = {}
    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            x, z = (x0 + x1) / 2, (z0 + z1) / 2
            kind = classify(x, z)
            if kind == "old":
                continue
            y = _height(kind)
            key = "lawns" if kind == "lawn_overgrown" else "streets"
            if key not in surfaces:
                surfaces[key] = Parts()
            m = surfaces[key]
            m.top((x0, z0, x1, z1), y, kind, _shade(x, z, kind))
            for u, v, a, b, c, d, normal in (
                    (x0 - 0.005, z, x0, z0, x0, z1, (-1, 0, 0)),
                    (x1 + 0.005, z, x1, z1, x1, z0, (1, 0, 0)),
                    (x, z0 - 0.005, x0, z0, x1, z0, (0, -1, 0)),
                    (x, z1 + 0.005, x1, z1, x0, z1, (0, 1, 0))):
                other = classify(u, v)
                lower = _height(other)
                if other == "old" or lower >= y:
                    continue
                m.panel(((a, b, lower), (c, d, lower), (c, d, y), (a, b, y)), normal,
                        "concrete", (0.53, 0.51, 0.46))
    for key, m in surfaces.items():
        m.build(f"ground_{key}_west", "ground", origin=point(-45, -5, SOIL))


def _crossing(m, x, z, span, horizontal, rng):
    for sign in (-1, 1):
        # Leave breaks where tyres scrubbed through the white paint.
        for i in range(12):
            if rng.random() < 0.18:
                continue
            d = span / 12
            s = -span / 2 + (i + 0.5) * d
            side = sign * 1.45
            uv = (x + s, z + side, d * 0.96, 0.14) if horizontal else (x + side, z + s, 0.14, d * 0.96)
            m.top(rect(*uv), ROAD + 0.006, "paint_white", mul(BONE, rng.uniform(0.49, 0.9)))


def markings():
    rng = random.Random(5611)
    b = Block("west_lines", -55, 14.15)
    for start, end in ((-71.3, -44.2), (-37.92, -36.0)):
        for d in (-0.115, 0.115):
            x = start
            while x < end - 0.01:
                length = min(rng.uniform(0.25, 2.1), end - x)
                if rng.random() > 0.08:
                    b.frame.top((x, 14.15 + d - 0.049, x + length, 14.15 + d + 0.049),
                                ROAD + 0.006, "paint_marking", mul(BONE, rng.uniform(0.66, 1.0)))
                x += length + rng.uniform(0.0, 0.09)
    _crossing(b.trim, -58, 14.15, 7.9, False, rng)
    _crossing(b.trim, -41, 6.9, 5.2, True, rng)
    for x in (-75, -41):
        for z in (9.55, 18.75):
            b.trim.top(rect(x + (1.2 if z < 14 else -1.2), z, 2.45, 0.27),
                       ROAD + 0.006, "paint_white", BONE)
    b.finish()


def gutters():
    """Kerb stones, joint tar, iron drains, damp edges and swept leaf bands."""
    rng = random.Random(712)
    for i, (a, b, c, d, sx, sz) in enumerate(STREETS):
        site = Block(f"drainage_{i}", (a + c) / 2, (b + d) / 2)
        along_x = (c - a) > (d - b)
        start, end = (a, c) if along_x else (b, d)
        n = math.ceil((end - start) / 1.55)
        for edge, sign in (((b if along_x else a), -1), ((d if along_x else c), 1)):
            def at(u, away):
                return (u, edge + away * sign) if along_x else (edge + away * sign, u)

            for j in range(n):
                length = (end - start) / n
                u = start + (j + 0.5) * length
                if any(classify(*at(u + du, 0.05)) != "sidewalk"
                       for du in (-length * 0.45, 0, length * 0.45)):
                    continue
                size = (length - 0.024, 0.16) if along_x else (0.16, length - 0.024)
                site.trim.block(rect(*at(u, 0.072), *size), ROAD - 0.03, PAVING + 0.008, "concrete",
                                mul(BONE, rng.uniform(0.74, 1.03)), skip="-z")
                w = (0.016, sz) if along_x else (sx, 0.016)
                site.near.top(rect(*at(u - length / 2, (sz if along_x else sx) / 2), *w),
                              PAVING + 0.003, "road_patch", (0.20, 0.19, 0.18))
                if j % 10 == 3:
                    _grille(site, *at(u, -0.25), along_x)
                if rng.random() < 0.74:
                    angle = 0 if along_x else math.pi / 2
                    site.near.stain(*at(u, -0.37), ROAD + 0.009, 1.7, rng.uniform(0.45, 0.7),
                                    angle, "decal_leaves")
        site.finish()


def _grille(site, x, z, horizontal):
    w, h = (0.58, 0.34) if horizontal else (0.34, 0.58)
    site.trim.top(rect(x, z, w, h), ROAD + 0.006, "interior_dark")
    for i in range(10):
        r = i * 0.06 - 0.27
        span = rect(x + r, z, 0.027, h) if horizontal else rect(x, z + r, w, 0.027)
        site.near.block(span, ROAD + 0.004, ROAD + 0.016, "manhole", (0.52, 0.5, 0.43), "-z")


def service():
    """Continuation of the old overhead line, with lamps at decision points."""
    # x, z, direction in plan, and the bearing of the lamp in Blender
    lines = [
        [(-46, 9.2, -90), (-64, 9.2, None), (-79, 9.2, -50), (-79, 27.5, 0), (-79, 44, None)],
        [(-79, 9.2, -50), (-79, -11, None), (-79, -29.1, 0), (-61, -29.1, None),
         (-44.3, -29.1, -60), (-26, -29.1, None), (-9.5, -29.1, -90),
         (8.3, -29.1, None), (27, -29.1, -90)],
        [(-44.3, -29.1, -60), (-44.3, -11.1, 180), (-46, 9.2, -90),
         (-44.3, 22.0, None), (-44.3, 39.9, -90), (-44.3, 47.6, None)],
    ]
    posts = set()
    pm = sk.shared("pole", sk._pole_mesh)
    lm = sk.shared("lamp_on", lambda: sk._lamp_mesh("on"))
    n = 0
    for line_id, line in enumerate(lines):
        wires = Parts()
        last = None
        for x, z, bearing in line:
            y = _height(classify(x, z))
            base = point(x, z, y)
            if (x, z) not in posts:
                posts.add((x, z))
                n += 1
                # Use the same prefixes as the old street for lamps, halos and pole collision.
                rot = math.pi / 2 if abs(z - 9.2) < 0.1 or z == -29.1 else 0
                instance(pm, f"pole_PW{n}", "poles", base, rot)
                if bearing is not None:
                    angle = math.radians(bearing)
                    instance(lm, f"streetlamp_PW{n}", "poles", base, angle)
                    head = base + point(1.87 * math.cos(angle), -1.87 * math.sin(angle), 6.58)
                    light(f"street_sodium_PW{n}", head, "point", 250, (1.0, 0.55, 0.20), radius=0.15)
            top = base + Vector((0, 0, 7.87))
            if last is not None:
                d = (top - last).length
                for offset, slouch in ((0.0, 0.063), (-0.8, 0.077), (0.8, 0.071)):
                    direction = (top - last).xy.normalized()
                    curve = [last.lerp(top, j / 12) +
                             Vector((-direction.y * offset, direction.x * offset,
                                     -slouch * d * math.sin(math.pi * j / 12))) for j in range(13)]
                    wires.tube(curve, 0.019, "wire", 3)
            last = top
        wires.build(f"wires_west_{line_id}", "poles")
