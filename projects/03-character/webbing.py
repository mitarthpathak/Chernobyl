"""Cotton rifle sling in the slung pose.

Only the end loops use rigid Spine2 weights. Across the shoulder and chest
the strap follows the jacket. The two eyelets are in the same rest frame
as CharacterRig._make_sling. The game swaps it with the hand attachment.
"""
from math import cos, pi, sin

from mathutils import Vector

from worker_mesh import Tailor, blend, combine, fade, mix

SPINE = {"mixamorig_Spine2": 1.}
SURPLUS = (77, 73, 60)
WORN = (126, 109, 76)
BRONZE = (125, 105, 76)


def sling(arm, body):
    out = Tailor()
    # Convert the slung transform from the character's frame (-Z forward)
    # to the source mesh (+X to the character's left and -Y forward).
    pivot = arm.matrix_world @ arm.data.bones["mixamorig_Spine2"].head_local
    grip = pivot + Vector((.07, .19, -.16))
    barrel = Vector((-.57, 0., .82)).normalized()
    front = grip + .35 * barrel
    stock = grip - .267 * barrel
    # Centreline from the fore-end, over the right shoulder, across the
    # breast and under the left elbow to the stock. The last column is
    # how far the band twists on its route, expressed as a surface normal.
    stations = [
        (front, (0, 1, 1)),
        ((-.137, .135, 1.519), (0, 1, 1)),
        ((-.147, .100, 1.531), (0, 1, 1)),
        ((-.154, .062, 1.541), (0, .4, 1)),
        ((-.156, .023, 1.545), (0, .2, 1)),
        ((-.155, -.013, 1.549), (0, -.2, 1)),
        ((-.152, -.054, 1.54), (0, -.4, 1)),
        ((-.145, -.09, 1.529), (0, -.67, 1)),
        ((-.137, -.119, 1.517), (0, -1, .75)),
        ((-.127, -.15, 1.495), (0, -1, .54)),
        ((-.108, -.178, 1.461), (0, -1, .2)),
        ((-.080, -.202, 1.419), (0, -1, .11)),
        ((-.045, -.213, 1.38), (0, -1, 0)),
        ((-.005, -.218, 1.342), (0, -1, 0)),
        ((.038, -.214, 1.303), (0, -1, 0)),
        ((.073, -.207, 1.271), (.19, -1, 0)),
        ((.109, -.189, 1.234), (.32, -1, 0)),
        ((.141, -.165, 1.194), (.54, -1, 0)),
        ((.173, -.135, 1.162), (.83, -1, 0)),
        ((.196, -.098, 1.128), (1, -.44, 0)),
        ((.21, -.05, 1.092), (1, -.22, 0)),
        ((.214, -.001, 1.065), (1, 0, 0)),
        ((.218, .054, 1.041), (1, .14, 0)),
        ((.222, .104, 1.023), (1, .22, 0)),
        ((.225, .145, 1.013), (1, .37, -.15)),
        (stock, (1, .52, -.32)),
    ]
    centres = [Vector(p) for p, _ in stations]
    frames = []
    length = 0.
    count = len(centres) - 1
    for i, p in enumerate(centres):
        tangent = (centres[min(i + 1, count)] - centres[max(0, i - 1)]).normalized()
        across = tangent.cross(Vector(stations[i][1])).normalized()
        normal = across.cross(tangent).normalized()
        # The attachment folds to half width at the two swivels.
        across *= mix(.011, .019, fade(0., 3., min(i, count - i)))
        if i:
            length += (p - centres[i - 1]).length
        frames.append((p, across, normal, length))

    def band(u, v, depth=0.):
        i = round(v * count)
        p, across, normal, _ = frames[i]
        point = p + across * (u * 2 - 1) + normal * (.002 * sin(pi * u) + depth)
        fixed = max(fade(3., 0., i), fade(count - 5, count, i))
        weights = combine([body.fit(point), SPINE], [1 - fixed, fixed])
        return point, weights

    def dye(u, v, p):
        edge = abs(2 * u - 1)
        return blend(SURPLUS, WORN, .23 + .58 * fade(.63, .99, edge) + .10 * sin(37 * v))

    for depth in (.0015, -.0015):
        out.grid(6, count, lambda u, v: band(u, v, depth), "canvas", dye, None,
                 lambda u, v, p: (u * .26, frames[round(v * count)][3] * 7.), depth < 0, "sling")
    for side in (0., 1.):
        out.grid(1, count, lambda u, v: band(side, v, (u - .5) * .003), "canvas",
                 WORN, None, lambda u, v, p: (u * .02, v * 6.), side < .5, "sling")

    # A folded leather keeper and an oxidised rectangular adjustment buckle.
    for index in (10, 14):
        p, x, n, _ = frames[index]
        y = n.cross(x).normalized()
        q = p + .005 * n

        def keeper(u, v):
            r = q + x * ((u - .5) * 2.35) + y * (.034 * (v - .5))
            return r, body.fit(r)

        out.grid(6, 4, keeper, "hide", (91, 65, 48), None,
                 lambda u, v, p: (u * .33, v * .24))
        if index == 10:
            out.snap(q, n, .0054, body.fit(q), BRONZE)
        else:
            corners = [q + s * x * 1.21 + t * y * .018 + .002 * n
                       for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
            out.bead(corners, .003, "hardware", BRONZE, body.fit, 7)
            out.bead([q + s * x * 1.22 + .002 * n for s in (-1, 1)],
                     .0024, "hardware", BRONZE, body.fit, 6)

    # Small rolled loops intersect the model at the two attachment points.
    for p in (front, stock):
        y = Vector((0, 1, 0))
        x = barrel.cross(y)
        path = [p + .021 * (cos(i * pi / 9) * x + sin(i * pi / 9) * y) for i in range(19)]
        out.bead(path, .003, "hardware", BRONZE, SPINE, 5)
    return out.finish(arm, "ShoulderSling")
