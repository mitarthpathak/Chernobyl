"""Portrait, handwear, cap, denim and boots for the millworker."""
from math import atan2, cos, exp, pi, sin

from mathutils import Vector

from worker_mesh import blend, clamp, combine, fade, mix, tint

WHITE = (255, 255, 255)
INDIGO = (68, 81, 96)
FADE = (98, 111, 123)
LEATHER = (109, 79, 54)
TAN = (156, 120, 81)
HEAD = {"mixamorig_Head": 1.}


def bell(x, r):
    return exp(-(x / r) ** 2)


def retain(out, src, part, mat, shape, paint, uv=None):
    """Reuse the source UVs unless a cut needs its own grain direction."""
    remap, colors = {}, {}
    for i in src.groups[part]:
        p = src.points[i]
        n = src.normals[i]
        remap[i] = out.vertex(shape(p, n), src.weights[i])
        colors[i] = paint(p, n) if callable(paint) else paint
    for ids, original in src.panels[part]:
        coords = [uv(src.points[i]) for i in ids] if uv else original
        out.face([remap[i] for i in ids], mat, [colors[i] for i in ids], coords)


def portrait(out, stock):
    # Work in rest space and deform the brows and lashes with the face.
    # Leave eye centres fixed for first-person sight alignment.
    def sculpt(p, normal):
        x, y, z = p
        a = abs(x)

        def pad(xx, yy, zz, rx, ry, rz):
            return bell(a - xx, rx) * bell(y - yy, ry) * bell(z - zz, rz)

        jaw = pad(.055, -.087, 1.605, .034, .07, .034)
        chin = pad(0., -.138, 1.585, .03, .032, .019)
        brow = pad(.027, -.149, 1.705, .03, .023, .008)
        eye = pad(.032, -.146, 1.69, .019, .02, .009)
        temple = pad(.062, -.118, 1.686, .014, .035, .016)
        cheek = pad(.048, -.129, 1.662, .032, .028, .018)
        hollow = pad(.045, -.118, 1.629, .026, .03, .029)
        bridge = pad(.0, -.162, 1.669, .012, .019, .025)
        nose = pad(.0, -.17, 1.647, .012, .018, .015)
        neck = bell(z - 1.547, .042)
        corner = pad(.022, -.147, 1.618, .012, .02, .01)
        lip = pad(.001, -.155, 1.619, .023, .015, .009)
        x1 = x * (1. + .081 * jaw + .039 * cheek - .051 * hollow + .044 * neck
                  + .09 * chin - .025 * temple + .12 * nose)
        y1 = y - .0043 * chin - .0038 * brow + .0027 * hollow - .0028 * cheek
        y1 += .0011 * eye - .0025 * bridge - .0027 * nose + .0014 * lip
        z1 = z - .0022 * chin - .0013 * brow + .0008 * cheek - .0008 * nose
        # A set mouth, one eyebrow a fraction higher, a slight bend in the nose.
        z1 += x * (.037 * corner + .027 * brow)
        x1 += .0014 * bridge - .0005 * nose
        # Tuck the hidden base of the neck inside the recut shoulder.
        under = fade(1.557, 1.525, z)
        x1 = mix(x1, clamp((x1 + .063) / .126) * .126 - .063, under)
        y1 = mix(y1, -.032 + .68 * (y1 + .032), under)
        return Vector((x1, y1, z1))

    def face_dye(p, n):
        x, y, z = p
        a = abs(x)
        eye = bell(z - 1.684, .013) * bell(a - .032, .021) * fade(-.109, -.137, y)
        crease = bell(z - 1.678 - .10 * (a - .03), .0029) * bell(a - .031, .018)
        flush = bell(a - .05, .022) * bell(z - 1.661, .021) * fade(-.081, -.12, y)
        flush += bell(a, .02) * bell(z - 1.644, .014) * fade(-.137, -.174, y)
        flush += .9 * fade(.069, .084, a) * bell(z - 1.67, .034)
        beard = fade(1.645, 1.606, z) * fade(1.55, 1.59, z) * fade(-.051, -.103, y)
        base = blend((244, 240, 236), (243, 219, 209), clamp(flush))
        base = blend(base, (219, 204, 199), clamp(eye + .47 * crease))
        # Lower lid, fold at the nose, and a shallow break in the left brow.
        lid = bell(z - 1.678 - .11 * (a - .026), .0018) * bell(a - .033, .014)
        line = bell(a - .014 + .44 * (z - 1.636), .0023) * bell(z - 1.63, .016)
        furrow = bell(a - .0048, .0015) * bell(z - 1.71, .011)
        age = (.094 * lid + .051 * line + .075 * furrow) * fade(-.102, -.139, y)
        base = blend(tint(base, 1 - age), (183, 181, 179), .82 * beard)
        return tint(base, .87 + .13 * fade(1.536, 1.629, z))

    retain(out, stock, 0, "skin", sculpt, face_dye)
    for part in (12, 13, 14, 15, 16, 17):
        retain(out, stock, part, "lashes", sculpt, (194, 187, 174))
    for part, side in ((26, 1), (27, -1)):
        retain(out, stock, part, "eyes", sculpt, WHITE,
               lambda p: (.5 + (p.x - side * .0301) / .032, .5 + (p.z - 1.6902) / .032))

    def hair(p, n):
        t = fade(1.689, 1.741, p.z)
        return Vector((p.x * (1 - .16 * t), mix(p.y, -.051, .18 * t), p.z - .019 * t))

    retain(out, stock, 1, "hair", hair,
           lambda p, n: blend((235, 227, 204), WHITE, fade(1.72, 1.617, p.z)))


def cap(out):
    # Rolled lower edge, standing ribbed band, return, pleated crown.
    # The last four stations draw into six little darts around the crown.
    profile = [
        (.84, .011), (.92, .0), (.97, .0), (1., .005), (1.009, .011),
        (1.011, .018), (1.008, .033), (1., .041), (.986, .044),
        (.952, .046), (.924, .043), (.925, .049), (.944, .055),
        (.94, .064), (.908, .079), (.842, .095), (.733, .112),
        (.582, .127), (.392, .136), (.217, .141), (.094, .143), (0., .143),
    ]
    navy = (58, 63, 69)
    faded = (95, 98, 97)

    def make(a, i):
        radius, height = profile[i]
        top = fade(.043, .143, height)
        base = .029 * cos(a) + .0045 * sin(a) + .0031 * cos(2 * a + .5)
        z = 1.687 + height + base * (1 - top)
        # Leave room for the forehead under the forward edge.
        z += (.003 * cos(a) + .0027 * sin(3 * a + .8)) * (1. - top)
        ease = .007 * sin(3 * a - 10 * height) + .009 * sin(9 * a)
        pinch = max(0., cos(6 * a + .7)) ** 8
        radius *= 1. + ease - top ** 2 * .16 * pinch
        x = .094 * radius * sin(a) - .007 * top
        y = -.053 - .116 * radius * cos(a) + .012 * top
        return Vector((x, y, z - .003 * top * pinch * radius))

    # Single point at the crown, with UVs split per meridian.
    def point(u, v):
        p = make(2 * pi * u, round(v * (len(profile) - 1)))
        if v == 1.:
            p.z = 1.83
        return p

    def dye(u, v, p):
        i = round(v * (len(profile) - 1))
        fold = .14 if i in (0, 1, 10, 11) else .42
        faded_edge = .41 if i in (3, 8, 9) else .0
        return blend(navy, faded, fold + faded_edge + .067 * sin(34 * u + 7 * v))

    out.grid(60, len(profile) - 1, point, "rib", dye, HEAD,
             lambda u, v, p: (u * 4, 1.3 * v), weld="cap")
    for j in range(6):
        a = (2 * pi * j - .7) / 6
        out.bead([make(a, i) for i in range(13, 21)], .00124, "rib", navy, HEAD, 4)

    # Woven tab turned over the cuff. Three contrasting vertical bartacks.
    def label(u, v, extra=0.):
        a = 1.06 + .283 * u
        p = make(a, 3).lerp(make(a, 8), v * .76)
        return p + Vector((sin(a), -cos(a), 0)) * (.0021 + extra)

    out.grid(6, 4, label, "hide", (162, 117, 71), HEAD, lambda u, v, p: (u * .16, v * .18))
    for j in range(3):
        out.grid(1, 1, lambda u, v: label(.22 + .205 * j + .071 * u, .26 + v * .47, .00067),
                 "rib", (76, 61, 52), HEAD, lambda u, v, p: (.02 * u, .08 * v))

def gloves(out, stock):
    """Thin split leather over all ten joint chains, canvas on the backs."""
    for part, side in ((2, -1), (3, 1)):
        def shell(p, n):
            pad = fade(.817, .786, abs(p.x))
            return p + (.00072 + .00086 * pad) * n

        def wear(p, n):
            x = abs(p.x)
            tops = fade(-.12, .68, n.z)
            knuckles = bell(x - .816, .022) + .7 * bell(x - .855, .013)
            tips = fade(.864, .894, x) + fade(-.084, -.102, p.y)
            fold = .034 * cos(x * 216 + p.y * 72)
            return tint(blend(LEATHER, TAN, tops * .47 + knuckles * .32),
                        .96 + fold - .25 * tips - .21 * (1 - tops))

        start = len(out.faces)
        retain(out, stock, part, "hide", shell, wear,
               lambda p: (p.x * 7, (p.y + .56 * p.z) * 7))
        hand = out.wrap(start)

        def back(u, v, extra=0.):
            x = .706 + .10 * u - .004 * (v - .5)
            y = -.012 - .012 * u + (.041 + .024 * u) * (v - .5)
            p, _, w = hand.cast((x * side, y, 1.58), (0, 0, -1))
            p.z += .0015 + .0012 * sin(pi * u) * sin(pi * v) + extra
            return p, w

        out.grid(11, 8, back, "canvas",
                 lambda u, v, p: blend(LEATHER, (148, 121, 82), sin(v * pi) ** .5),
                 None, lambda u, v, p: (u * .52, v * .33), side < 0)
        for lane in (.24, .48, .72):
            out.grid(8, 2, lambda u, v: back(.26 + .62 * u, lane + v * .04,
                                            .0004 + .0013 * sin(pi * v)),
                     "hide", TAN, None, lambda u, v, p: (u * .29, .014 * v), side < 0)

        # Elastic draw at the wrist, hidden partly under the jacket cuff.
        radii = [.03, .036, .036, .034, .033, .035, .034, .025]

        def gauntlet(u, v):
            a = 2 * pi * u
            r = radii[round(v * (len(radii) - 1))]
            return Vector((side * (.697 + .033 * v), -.012 + (r + .004) * cos(a),
                           1.489 + r * .91 * sin(a)))

        out.grid(20, len(radii) - 1, gauntlet, "hide",
                 lambda u, v, p: blend(LEATHER, TAN, .7 * sin(pi * 3 * v) ** 6), hand.fit,
                 lambda u, v, p: (u * 1.6, v * .27), side < 0, f"glove{part}")


def jeans(out, stock):
    """Subdivide the original denim without modifying its skinning at the knees.

    Fold axes are oblique across the front of the leg, reversing direction
    behind the knee. A broader calf and turned hem break the old straight line.
    """
    def shape(p):
        a = abs(p.x)
        z = p.z
        side = 1 if p.x > 0 else -1
        axis = mix(.197, .096, clamp((z - .122) / .831))
        y = p.y + .022
        angle = atan2(y, a - axis)
        s = sin(angle)
        q = cos(angle)
        phase = 2.6 * q + 1.7 * s + side
        shin = fade(.744, .327, z)
        crease = .0052 * bell(z - .489, .111) * (sin(z * 91 + phase)
                                                  + .87 * cos(z * 115 - 2.1 * phase))
        crease += .008 * bell(z - .201, .096) * (cos(101 * z + 1.5 * phase)
                                                 + .52 * cos(168 * z - phase))
        crease += .0039 * bell(z - .829, .12) * cos(76 * z - phase * 2)
        crease += .003 * cos(9 * angle + z * 2.4)
        add = (.007 + .007 * shin + .83 * crease) * fade(.944, .835, z)
        add *= fade(0., .062, a)
        return Vector((p.x + side * q * add, p.y + s * add, z))

    def age(p):
        a, y, z = abs(p.x), p.y, p.z
        side = 1 if p.x > 0 else -1
        sun = fade(.061, -.087, y)
        knee = bell(z - .526, .109)
        seam = bell(y + .017, .009) * fade(.13, .20, a)
        cast = .16 + .15 * sin(16 * z + side) + .079 * cos(94 * z + side * p.x * 33)
        color = blend(INDIGO, FADE, clamp(cast + .47 * sun * knee + .077 * sun + .53 * seam))
        dirt = fade(.29 + .042 * sin(a * 118), .09, z)
        return blend(color, (91, 83, 68), .77 * dirt)

    start = len(out.faces)
    for face, tex in stock.panels[5]:
        assert len(face) == 4
        positions = [stock.points[i] for i in face]
        weights = [stock.weights[i] for i in face]

        def factors(u, v):
            return ((1 - u) * (1 - v), u * (1 - v), u * v, (1 - u) * v)

        def point(u, v):
            f = factors(u, v)
            p = sum((k * x for k, x in zip(f, positions)), Vector((0, 0, 0)))
            return shape(p), combine(weights, f)

        def uv(u, v, p):
            return 8.6 * sum((k * t for k, t in zip(factors(u, v), tex)), Vector((0, 0)))

        out.grid(2, 2, point, "canvas", lambda u, v, p: age(p), None, uv, weld="denim")


    denim = out.wrap(start)
    for side in (-1, 1):
        # Double stitch on the outseam. Use the actual bent cloth as a
        # pattern so the seam runs into the wrinkles over the boot.
        def seam(u, v):
            z = .145 + .796 * v
            y = -.018 + .008 * u - .022 * sin(pi * v) + .006 * sin(6 * pi * v)
            p, _, w = denim.cast((.36 * side, y, z), (-side, 0., 0.))
            p.x += side * (.0014 + .001 * sin(pi * u))
            return p, w

        out.grid(3, 60, seam, "canvas",
                 lambda u, v, p: blend(INDIGO, (149, 135, 105), abs(2 * u - 1) * .7),
                 None, lambda u, v, p: (u * .04, v * 3.4), side < 0)


def wardrobe(out, stock):
    # The existing shirt has an opening and folded collar. Keep it behind
    # the heavier jacket and straighten the checks across the chest.
    retain(out, stock, 8, "flannel",
           lambda p, n: Vector((p.x, p.y + .003, p.z)), WHITE,
           lambda p: ((p.x + .46 * p.y) * 7., p.z * 7.))
    jeans(out, stock)
    for part in (6, 7, 10, 11):
        def shape(p, n):
            r = .00265 * fade(.009, .045, p.z)
            return p + r * n

        def scuff(p, n):
            return blend((178, 164, 153), (255, 243, 222),
                         max(fade(.023, .048, p.z), fade(-.14, -.2, p.y)))
        retain(out, stock, part, "boots", shape, scuff)
    for part in range(18, 26):
        retain(out, stock, part, "hide", lambda p, n: p + .0028 * n + Vector((0, -.002, .002)),
               (114, 91, 62), lambda p: (p.x * 14, (p.y + p.z) * 8))


def make(out, stock):
    portrait(out, stock)
    cap(out)
    gloves(out, stock)
    wardrobe(out, stock)
