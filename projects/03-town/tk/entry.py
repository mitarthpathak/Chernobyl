"""A residence has a real threshold and its own hinged, two-sided leaves.

Keep the architectural dimensions on the glTF node. The game can then furnish
a house in its own local frame without maintaining a second address book or
guessing the locations of windows from their triangles.
"""

import json
import math

from mathutils import Vector

from .core import MeshBuilder, mul


class Dwelling(MeshBuilder):
    def __init__(self, lot, inset=0.0, height=2.70):
        super().__init__()
        self.lot = lot
        self.width = lot.house.width - 2 * inset
        self.inset = inset
        self.depth = lot.house.depth
        self.clearance = height
        self.windows = []
        self.entry = None
        self.backing = MeshBuilder()

    def window(self, wf, u, width, sill, head, state):
        """Record each sash measured from the start of its own wall face.

        While a home is unloaded, a dark panel sits just inside the reveal.
        The resident furniture and wallpaper replace that panel as we approach.
        """
        self.windows.append([wf.name, round(u, 3), round(width, 3), sill, head, state])
        p = [wf.at(x, y, -0.21) for x, y in ((u - 0.08, sill - 0.07), (u + width + 0.08, sill - 0.07),
                                               (u + width + 0.08, head + 0.08), (u - 0.08, head + 0.08))]
        self.backing.face(p, "window_lit" if state == "lit" else "interior_dark")

    def threshold(self, wf, u, width, height, colour, pair=False):
        self.entry = (u, width, height, colour, pair)
        # One continuous, gently worn stone tread out onto the porch deck.
        self.box((self.inset + u, -0.11, -0.06), (self.inset + u + width, 0.23, 0.015),
                 "concrete", color=(0.69, 0.64, 0.54))
        self.backing.face([wf.at(x, y, -0.24) for x, y in ((u - 0.08, 0), (u + width + 0.08, 0),
                                                            (u + width + 0.08, height), (u - 0.08, height))],
                          "interior_dark")
        # The structural subfloor remains under the streamed finish.
        self.box((self.inset, 0.0, -0.16), (self.inset + self.width, self.depth, -0.008),
                 "porch_deck", skip="-z", color=(0.32, 0.28, 0.22))

    def build_entry(self, frame, coll):
        u, width, height, colour, pair = self.entry
        lot = self.lot
        # The imported town traditionally places shell vertices in world space.
        # A moving door instead needs a local origin on the axis of the hinge.
        yaw = math.atan2(frame[1][0], frame[0][0])
        leaf_width = width / 2.0 if pair else width
        right = u > self.width * 0.6
        for secondary in range(2 if pair else 1):
            reverse = bool(secondary) if pair else right
            hinge = u + width - 0.025 if reverse else u + 0.025
            door = _leaf(leaf_width, height, colour, reverse, pair, lot.house.screen_door)
            name = f"entry_{lot.key}" + ("_mate" if secondary else "")
            obj = door.build(name, coll)
            obj.location = frame @ Vector((self.inset + hinge, 0.124, 0))
            obj.rotation_euler.z = yaw
            obj["opens_degrees"] = -92.0 if reverse else 92.0
            obj["lot"] = lot.key
            obj["address"] = lot.address
            obj["leaf_width"] = leaf_width
            obj["leaf_height"] = height
            obj["reverse"] = reverse
            if not secondary:
                obj["frontage"] = self.width
                obj["depth"] = self.depth
                obj["ceiling"] = self.clearance
                obj["door_at"] = u
                obj["opening"] = width
                obj["hinge"] = hinge
                obj["setback"] = 0.124
                obj["windows"] = json.dumps(self.windows, separators=(",", ":"))
        proxy = MeshBuilder()
        proxy.extend(self.backing, frame)
        proxy.build(f"shade_lot_{lot.key}", coll)
        # Upper rooms are closed. Only use bands between the upstairs windows,
        # leaving every ground-floor opening and the balcony free of occluders.
        if lot.house.storeys > 1:
            occ = MeshBuilder()
            occ.box((self.inset + 0.31, 0.30, self.clearance + 0.07),
                    (self.inset + self.width - 0.31, self.depth - 0.30, self.clearance + 0.51),
                    "concrete")
            world = MeshBuilder()
            world.extend(occ, frame)
            world.build(f"floor_{lot.key}-occonly", "collision").hide_render = True


def _leaf(width, height, colour, reverse, narrow, storm):
    """A mortised four-panel workman's door, brasswork on both faces.

    Include a beaded perimeter on doors with a winter screen. The screen frame,
    kick plate and mail slot travel with the door and never cross a clear opening.
    """
    m = MeshBuilder()
    start, end = -0.020, width - 0.030
    mid = (start + end) / 2
    m.box((start, -0.025, 0.021), (end, 0.025, height - 0.008), "door", color=colour, rot=True)
    brass = (0.56, 0.41, 0.23)
    for sign in (-1, 1):
        def trim(a, b, bottom, top, deep, outer, key="door", c=colour):
            f, g = sorted((sign * deep, sign * outer))
            m.box((a, f, bottom), (b, g, top), key, color=c, rot=True)

        for x in (start, end - 0.079):
            trim(x, x + 0.079, 0.039, height - 0.024, 0.025, 0.04, c=mul(colour, 0.77))
        for z in (0.07, 0.93, height - 0.126):
            trim(start + 0.078, end - 0.078, z, z + 0.10, 0.025, 0.037)
        spans = [(start + 0.14, end - 0.14)] if narrow else [(start + 0.12, mid - 0.04), (mid + 0.04, end - 0.12)]
        for x0, x1 in spans:
            for lo, hi in ((0.22, 0.87), (1.13, height - 0.19)):
                trim(x0, x1, lo, hi, 0.022, 0.035, c=mul(colour, 0.65))
                trim(x0 + 0.029, x1 - 0.029, lo + 0.029, hi - 0.029, 0.034, 0.041, c=mul(colour, 1.21))
        if storm and not narrow and sign < 0:
            bead = mul((0.68, 0.66, 0.58), 0.73)
            for x in (start + 0.03, end - 0.062):
                trim(x, x + 0.032, 0.034, height - 0.019, 0.04, 0.053, "trim", bead)
            for z in (0.03, height - 0.059):
                trim(start + 0.03, end - 0.03, z, z + 0.04, 0.041, 0.055, "trim", bead)
        if sign < 0:
            trim(start + 0.055, end - 0.055, 0.05, 0.193, 0.038, 0.044, "chrome_dull", brass)
            if not narrow:
                trim(mid - 0.148, mid + 0.148, 0.961, 1.04, 0.037, 0.05, "chrome_dull", brass)
                trim(mid - 0.121, mid + 0.121, 0.98, 1.015, 0.05, 0.057, "metal_rust", (0.21, 0.19, 0.18))
        x = end - 0.081
        trim(x - 0.033, x + 0.033, 0.86, 1.12, 0.038, 0.052, "metal_painted", brass)
        for z, r, start_y, d, r2 in ((0.91, 0.018, 0.05, 0.01, 0.016), (1.04, 0.022, 0.048, 0.04, 0.019),
                                      (1.04, 0.019, 0.084, 0.028, 0.041), (1.04, 0.041, 0.11, 0.025, 0.03)):
            m.cylinder((x, sign * start_y, z), (0, sign * d, 0), r, "chrome_dull", 10, r2, color=brass)
    for z in (0.19, 1.02, height - 0.26):
        m.cylinder((0, 0.048, z), (0, 0, 0.13), 0.017, "metal_rust", 8, color=brass)
    if reverse:
        # Reflect about the hinge. Keep the brass on the same side of the wall.
        m.verts = [Vector((-p.x, p.y, p.z)) for p in m.verts]
        m.faces = [tuple(reversed(face)) for face in m.faces]
        m.uvs = [list(reversed(uv)) for uv in m.uvs]
        m.cols = [list(reversed(col)) for col in m.cols]
    return m
