"""Cut a lined work jacket over the retained flannel. The side panels and
sleeves share a thirty-two point armhole. Creases travel around the cloth,
so they hold their shape in the low sun and the over-the-shoulder view.
"""
from math import copysign, cos, exp, pi, sin

from mathutils import Vector

from worker_mesh import blend, clamp, fade, mix, tint

DUCK = (86, 104, 106)
CLEAN = (65, 81, 85)
SUN = (105, 119, 116)
TRIM = (106, 77, 56)
THREAD = (159, 136, 104)
WOOL = (81, 77, 68)
BRASS = (185, 145, 91)

FRONT, UNDER, BACK, RISE = 12, 8, 18, 12
SEAM = pi / 3
ARMHOLE = 1.345
HEIGHTS = [.973, .977, .990, 1.006, 1.009, 1.021, 1.037, 1.057, 1.08, 1.103,
           1.12, 1.14, 1.157, 1.178, 1.20, 1.222, 1.241, 1.26, 1.287, 1.31,
           1.325, ARMHOLE]


def soft(x, centre, width):
    return exp(-((x - centre) / width) ** 2)


def panel(a, z, side):
    """Half a section from the placket to the centre of the back."""
    waist = soft(z, 1.093, .14)
    rx = .217 - .014 * waist
    ry = .166 - .011 * waist - .016 * fade(1.21, 1.36, z)
    q, k = (sin(a) ** .84 if 0 < a < pi else 0.), copysign(abs(cos(a)) ** .88, cos(a))
    hem = .004 * sin(5 * a + side * 3 * z) - .008 * abs(k) + .003 * side * q
    gap = .003 + .015 * fade(1.15, 1.38, z) + .011 * fade(1.05, .97, z)

    # A folded hem, compression at the belt line and the paired action pleats.
    fold = .0028 * cos(11 * a + side * 10 * z) + .0017 * sin(25 * a - 4 * z)
    fold += soft(z, 1.092, .092) * q * (
        .005 * sin(78 * z - 6 * a * side) + .003 * cos(133 * z + 3 * a))
    fold += .003 * (soft(z, .984, .016) - soft(z, 1.006, .003))
    if a > pi / 2:
        pleat = pi - a - .66 - .09 * (z - 1.18)
        fold += fade(1.02, 1.3, z) * (.0045 * soft(pleat, -.024, .07)
                                     - .0042 * soft(pleat, .066, .04))
    x = (rx + fold) * q + gap * clamp(1 - a / SEAM) ** 2
    y = -.027 - (ry + fold) * k + .002 * sin(z * 24 + side * a)
    return Vector((side * x, y, z + hem * fade(1.054, .973, z)))


def shoulder(q, v, side, back):
    """Curl each half of the yoke over to one common shoulder seam."""
    start = panel(pi - q * SEAM if back else q * SEAM, ARMHOLE, side)
    across = q if back else (BACK - FRONT + FRONT * q) / BACK
    h = v * pi / 2
    lift = sin(h)
    # The back rises high at the nape, the front is cut away over the shirt.
    crest = 1.554 - .014 * across + .006 * sin(2.5 * pi * across)
    edge = -.008 + .063 * fade(1 / 3, 0., across)
    x = mix(start.x, side * .222 * across, lift ** 1.6)
    y = mix(edge, start.y, cos(h))
    z = mix(ARMHOLE, crest, lift)
    y += sin(v * pi) * fade(.0, .17, q) * (.003 * sin(16 * q + side * 3 * v)
                        + .004 * cos(23 * q - 4 * v * side))
    y -= .012 * sin(v * pi) * (1 - q * .3) if not back else 0.
    return Vector((x, y, z))


def armhole(side):
    ring = [panel(mix(SEAM, pi - SEAM, i / UNDER), ARMHOLE, side)
            for i in range(UNDER)]
    ring += [shoulder(1., i / RISE, side, True) for i in range(RISE)]
    ring += [shoulder(1., 1 - i / RISE, side, False) for i in range(RISE)]
    return ring


def sleeve(a, x, side):
    """Biased compression folds in the crook and where the sleeve blouses."""
    fore = fade(.425, .685, x)
    cap = soft(x, .263, .102)
    elbow = soft(x, .452, .075)
    wrist = soft(x, .626, .051)
    cy = -.009 - .005 * fore
    cz = 1.471 + .015 * fade(.295, .673, x)
    r = .078 + .008 * cap - .017 * fore
    crease = .0029 * cos(8 * a + x * 18) + .0021 * sin(6 * a - x * 19 + side)
    crease += elbow * (.0051 * sin(x * 113 + 4 * cos(a + side))
                       + .0035 * sin(x * 171 - 3 * sin(a)))
    crease += wrist * (.006 * cos(x * 135 - 2.1 * sin(2 * a + side))
                       + .002 * sin(x * 187 + 5 * sin(a)))
    r += crease * fade(.675, .646, x) - .0125 * fade(.642, .674, x)
    return Vector((side * x, cy + (r + .005) * cos(a), cz + r * sin(a)))


def arm(out, fit, side):
    ring = armhole(side)
    stations = [.21, .223, .244, .266, .295, .33, .36, .38, .392, .406, .418,
                .43, .444, .459, .471, .489, .508, .531, .553, .578, .594,
                .606, .619, .632, .641, .653, .666, .676]

    def point(u, v):
        i = round(v * (len(stations) - 1))
        p = sleeve(pi * (2 * u - .75), stations[i], side)
        return ring[round(u * len(ring)) % len(ring)].lerp(p, [0., .31, .73, 1.][min(i, 3)])

    def dye(u, v, p):
        wear = .1 + .6 * fade(1.44, 1.561, p.z) + .45 * soft(v, .477, .11)
        return blend(CLEAN, SUN, wear)

    # Set the elbow panel into the sleeve so even the tightest arm bend
    # can't pull it away from the underlying weave.
    begin = len(out.faces)
    rows = out.grid(len(ring), len(stations) - 1, point, "canvas", dye, fit,
                    lambda u, v, p: (u * 1.82, abs(p.x) * 3.8), side < 0, "coat")
    first = len(out.colors) - len(ring) * (len(stations) - 1) * 4
    for row in range(7, 18):
        inset = 1 if row in (7, 17) else 0
        for column in range(7 + inset, 17 - inset):
            index = 32 * row + column
            for k, idx in enumerate(out.faces[begin + index]):
                wear = .54 * soft(abs(out.points[idx].x), .45, .052)
                out.colors[first + 4 * index + k] = blend((74, 81, 76), (123, 112, 91), wear)
    for column in (7, 17):
        path = [out.points[row[column][0]] for row in rows[8:18]]
        out.bead(path, .00138, "canvas", TRIM, fit, 4)

    # Woven cuff ends before the wrist. A shorter pull tab doubles back over it.
    cuff = [(.654, .048), (.66, .057), (.664, .0575), (.668, .055), (.698, .051),
            (.704, .052), (.711, .048), (.714, .037), (.702, .029)]

    def wrist(u, v):
        x, r = cuff[round(v * (len(cuff) - 1))]
        a = 2 * pi * u
        return Vector((x * side, -.012 + (r + .005) * cos(a), 1.486 + r * sin(a)))

    out.grid(22, len(cuff) - 1, wrist, "rib",
             lambda u, v, p: TRIM if v == .25 else WOOL,
             fit, lambda u, v, p: (u * 2, 3.8 * v * .055), side < 0, f"cuff{side}")

    def tab(u, v):
        a = .54 + 1.38 * u
        x = .669 + .025 * v
        r = .059 - .003 * v
        return Vector((x * side, -.012 + (r + .004) * cos(a), 1.486 + r * sin(a)))

    out.grid(8, 3, tab, "hide", TRIM, fit, lambda u, v, p: (.37 * u, .19 * v), side < 0)
    p = tab(.8, .5)
    out.snap(p, (0, -.08, 1), .0064, fit(p), BRASS)


def coat(out, stock):
    fit = stock.surface(4).fit
    start = len(out.faces)

    def dye(u, v, p):
        age = .37 + .21 * sin(9 * p.z + 8 * p.y) + .08 * sin(p.x * 39 + p.z * 3)
        age += .23 * fade(1.28, 1.54, p.z)
        soil = .3 * fade(1.067 + .018 * sin(p.x * 26), .955, p.z)
        return blend(blend(CLEAN, SUN, age), (84, 68, 51), soil)

    for side in (-1, 1):
        for offset, low, high, count in [(0., 0., SEAM, FRONT),
                                         (SEAM, SEAM, pi - SEAM, UNDER),
                                         (pi - SEAM, pi - SEAM, pi, BACK)]:
            out.grid(count, len(HEIGHTS) - 1,
                     lambda u, v: panel(mix(low, high, u),
                                        HEIGHTS[round(v * (len(HEIGHTS) - 1))], side),
                     "canvas", dye, fit,
                     lambda u, v, p: (.71 * (offset + u * (high - low)), p.z * 3.85),
                     side < 0, "coat")

        for back in (True, False):
            out.grid(BACK if back else FRONT, RISE,
                     lambda q, v: shoulder(q, v, side, back), "canvas", dye, fit,
                     lambda q, v, p: (q * .8, 3.85 * p.z + v ** 4 * .25),
                     (side < 0) != back, "coat")

    # Turn the hem back under the hips, where the jacket is visible
    # from below in jumps. Keep the return out of the trim projector.
    body = out.wrap(start)
    for side in (-1, 1):
        def hem(u, v):
            p = panel(pi * u, HEIGHTS[0], side)
            p.x *= 1 - .15 * v
            p.y = mix(p.y, -.022, .19 * v)
            p.z += .016 * v ** 3
            return p

        out.grid(42, 3, hem, "canvas", CLEAN, fit, lambda u, v, p: (2.3 * u, .135 * v),
                 side > 0, "coat")
        arm(out, fit, side)
        for height, width, color in [(1.006, .0014, SUN), (.98, .0015, TRIM)]:
            out.bead([panel(pi * i / 42, height, side) for i in range(43)],
                     width, "canvas", color, fit, 4)
    trim(out, body)
    collar(out, fit)
    return body

def trim(out, body):
    """Each piece takes the interpolated skin weights at its stitch line."""
    def onto(x, z, depth=.004, face=-1):
        p, _, w = body.cast((x, face * .45, z), (0, -face, 0))
        if p.y * face < -.003:
            raise ValueError(f"Missed {'back' if face > 0 else 'chest'} at {x}, {z}")
        p.y += face * depth
        return p, w

    def turn_in(sample, n, face, flip):
        # Close the free edges. Use the same weights on the two layers so
        # a patch cannot shear away from the skin when the wearer bends.
        def seal(u, v):
            p, w = sample(u)
            underneath, _ = onto(p.x, p.z, -.002, face)
            return p.lerp(underneath, v), w

        out.grid(n, 1, seal, "canvas", (75, 74, 64), None,
                 lambda u, v, p: (u * .33, v * .057), flip)

    def stud(point, face=-1):
        p, w = point
        out.snap(p, (0, face, 0), .0074, w, BRASS)

    # The bottom of the yoke is cut on a shallow V. The return is darker
    # than its sun-bleached upper edge, with two rows of top-stitching.
    def yoke(u, v):
        x = (2 * u - 1) * (.179 + v * .018)
        z = mix(1.361 + .029 * abs(2 * u - 1), 1.511, v)
        return onto(x, z, .004 + .004 * fade(.23, 0., v), 1)

    out.grid(36, 10, yoke, "canvas",
             lambda u, v, p: blend(CLEAN, SUN, .32 + .42 * v),
             None, lambda u, v, p: (p.x * 3.8, p.z * 3.8), True)

    turn_in(lambda u: yoke(u, 0.), 36, 1, False)

    def binding(sample, n, width, color):
        def trace(u, v):
            p, w = sample(u)
            return p + Vector((0., .0017, width * (v - .5))), w
        out.grid(n, 1, trace, "canvas", color, None, lambda u, v, p: (u * 2, v * .02), True)

    for v in (.005, .066):
        binding(lambda u: yoke(u, v), 36, .0023, THREAD if v > .01 else CLEAN)

    # The little cotton hanger loop buckles away from the back.
    def loop(u, v):
        a = u * pi
        return onto(-.027 * cos(a), 1.471 - .024 * sin(a) + (v - .5) * .012,
                    .007 + .011 * sin(a), 1)

    out.grid(12, 2, loop, "canvas", TRIM, None, lambda u, v, p: (.45 * u, .1 * v), True)

    for s in (-1, 1):
        # Rear pleat edges and waist adjuster with two holes.
        def pleat(u, v):
            x = s * (.116 + .018 * v + .008 * u)
            z = 1.029 + .35 * v
            return onto(x, z, .002 + .0015 * sin(pi * v) * u, 1)

        out.grid(2, 20, pleat, "canvas", lambda u, v, p: blend((57, 61, 60), DUCK, u), None,
                 lambda u, v, p: (.05 * u, v * 1.38), s > 0)

        def cinch(u, v):
            x = s * (.092 + .097 * u + .009 * (1 - u) ** 5 * abs(2 * v - 1))
            return onto(x, 1.041 + .035 * v - .007 * u, .0085 + .002 * cos(2 * pi * u), 1)

        out.grid(10, 4, cinch, "canvas", lambda u, v, p: blend(TRIM, CLEAN, sin(v * pi)),
                 None, lambda u, v, p: (u * .4, v * .14), s > 0)
        for v in (0., 1.):
            turn_in(lambda u: cinch(u, v), 10, 1, (s < 0) != (v == 1.))
        for u in (0., 1.):
            turn_in(lambda v: cinch(u, v), 4, 1, (s > 0) != (u == 1.))
        stud(cinch(.157, .5), 1)

        # Placket edge follows the opening precisely. A slim brass coil
        # appears between the flannel facing and the overlapping storm flap.
        def placket(u, v):
            z = .974 + .405 * v
            edge = panel(0., min(z, ARMHOLE), s)
            if z > ARMHOLE:
                edge = shoulder(0., (z - ARMHOLE) / .325, s, False)
            x = edge.x + s * (.0016 + u * (.034 if s == 1 else .021))
            return onto(x, z, .005 + .002 * sin(pi * u))

        out.grid(4, 27, placket, "canvas",
                 lambda u, v, p: blend(CLEAN, DUCK, sin(u * pi)), None,
                 lambda u, v, p: (.12 * u, 1.6 * v), s < 0)

        def coil(u, v):
            p, w = placket(u * .12, v)
            p.y -= .0016
            return p, w
        out.grid(1, 54, coil, "hardware",
                 lambda u, v, p: tint(BRASS, .53 + .32 * (round(v * 54) % 2)), None,
                 lambda u, v, p: (.02 * u, v * 1.62), s < 0)
        if s == 1:
            for i in range(5):
                stud(placket(.58, .046 + .21 * i))

        # Gusseted chest pockets and turned-over flaps.
        def pocket(u, v):
            corner = .011 * max(0., 1 - 6 * v) * (2 * u - 1)
            x = s * (.057 + .108 * u - corner)
            z = 1.232 + .141 * v + .008 * u + s * .004
            depth = .003 + .012 * (sin(pi * u) * sin(pi * v)) ** .55 + .005 * v
            return onto(x, z, depth)

        out.grid(9, 11, pocket, "canvas",
                 lambda u, v, p: blend(CLEAN, SUN, .54 * sin(pi * u)), None,
                 lambda u, v, p: (.48 * u, .52 * v), s < 0)

        def flap(u, v):
            z = 1.328 - (.018 - .016 * abs(2 * u - 1)) * (1 - v) + .051 * v + .008 * u
            x = s * (.053 + .116 * u)
            return onto(x, z + s * .004, .005 + .018 * (1 - v ** 3))

        out.grid(10, 5, flap, "canvas", lambda u, v, p: blend(SUN, DUCK, fade(0., .27, v)),
                 None, lambda u, v, p: (.47 * u, .21 * v), s < 0)
        turn_in(lambda u: flap(u, 0.), 10, -1, s > 0)
        for u in (0., 1.):
            turn_in(lambda v: flap(u, v), 5, -1, (s < 0) != (u == 1.))
        stud(flap(.5, .28))
        if s == 1:
            # The same three loom bars as on the cap.
            def label(u, v, offset=.001):
                p, w = pocket(.62 + .28 * u, .32 + .107 * v)
                p.y -= offset
                return p, w

            out.grid(4, 2, label, "hide", (158, 100, 65), None,
                     lambda u, v, p: (u * .19, v * .11))
            for k in range(3):
                out.grid(1, 1, lambda u, v: label(.2 + k * .22 + u * .096, .2 + .62 * v,
                                                  .00175),
                         "rib", (72, 56, 41), None, lambda u, v, p: (u * .03, v * .05))

        # Slanted hand-warmer welt and darker pocket mouth.
        def welt(u, v):
            x = s * (.073 + .093 * u + .02 * v)
            z = 1.044 + .114 * u - .014 * v + .009 * sin(pi * u)
            return onto(x, z, .002 + .003 * v)

        out.grid(12, 3, welt, "canvas",
                 lambda u, v, p: blend((44, 46, 44), DUCK, fade(.33, 1., v)), None,
                 lambda u, v, p: (.55 * u, .14 * v), s > 0)
        turn_in(lambda u: welt(u, 0.), 12, -1, s < 0)


def collar(out, fit):
    """Turned corduroy collar with a rolled, dark wool facing."""
    # Cross sections from the centre of the nape to each front point.
    # Follow the actual shirt into the opening so the outer lapel has depth.
    rings = [
        ((0., .099, 1.50), (0., .060, 1.59), (0., .045, 1.59)),
        ((.06, .091, 1.51), (.049, .051, 1.588), (.042, .036, 1.586)),
        ((.111, .063, 1.53), (.08, .02, 1.583), (.069, .013, 1.581)),
        ((.137, -.01, 1.551), (.087, -.032, 1.578), (.075, -.034, 1.576)),
        ((.14, -.06, 1.541), (.071, -.075, 1.566), (.062, -.071, 1.563)),
        ((.138, -.116, 1.523), (.054, -.115, 1.546), (.044, -.109, 1.539)),
        ((.132, -.146, 1.486), (.047, -.145, 1.512), (.037, -.139, 1.51)),
        ((.114, -.172, 1.445), (.036, -.173, 1.472), (.03, -.162, 1.471)),
        ((.101, -.188, 1.408), (.025, -.19, 1.424), (.02, -.176, 1.423)),
        ((.027, -.198, 1.37), (.021, -.195, 1.379), (.016, -.183, 1.379)),
    ]
    for side in (-1, 1):
        def sample(u, v):
            s = u * (len(rings) - 1)
            i = min(len(rings) - 2, int(s))
            a, b, c = [Vector(x).lerp(Vector(y), s - i) for x, y in zip(rings[i], rings[i+1])]
            a = a.lerp(b, .03 + .24 * fade(.25, .75, u) * fade(.99, .87, u))
            a.z -= .006 * sin(pi * u)
            p = a.lerp(b, v / .8) if v < .8 else b.lerp(c, (v - .8) / .2)
            bulge = sin(min(v / .8, 1.) * pi) * .008
            p.y += bulge * cos(pi * min(1., u * 1.4))
            p.x = side * (p.x + bulge * sin(pi * u))
            p.z += bulge * .63
            return p

        out.grid(27, 10, sample, "rib",
                 lambda u, v, p: blend(TRIM, WOOL, .88 * fade(.72, .96, v)), fit,
                 lambda u, v, p: (u * 2.48, v * .46), side > 0, "collar")
        # The lining turns in under the roll and meets the neck, even when
        # the head tilts to follow the sights.
        def lining(u, v):
            p = sample(u, 1.)
            close = fade(.88, .61, u)
            inset = Vector((p.x * (.72 - .11 * close), mix(p.y, -.037, .48 * close),
                            p.z - .034 - .055 * close))
            return p.lerp(inset, v)

        out.grid(27, 4, lining, "rib", (80, 65, 53), fit,
                 lambda u, v, p: (2.48 * u, .4 * v), side > 0, "collar")

        def return_fold(u, v):
            p = sample(u, 0.)
            n = Vector((-.018 * side * sin(pi * u), -.018 * cos(pi * min(1., u * 1.53)),
                        -.034 * sin(pi * u)))
            return p + n * v

        out.grid(27, 2, return_fold, "canvas", WOOL, fit, flip=side < 0, weld="collar")
        for v, width, color in [(0., .0024, CLEAN), (.08, .00082, THREAD)]:
            out.bead([sample(i / 27, v) for i in range(28)], width, "canvas", color, fit, 5)
