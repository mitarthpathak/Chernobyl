"""Decision points, pools of sodium light and traces of use on the paving."""

import math
import random

import bpy

from ..core import instance, light
from ..street_kit import Sectors
from .kit import APRON, BONE, IRON, OCHRE, PAVING, RUST, Block, Front, Parts, point, rect
from .streets import STREETS, classify, _height
from .terrain import crest


def _nameboards():
    for name, x, z, plaques in (
        ("market", -44.32, 9.59, ("ashgrove", "school_st")),
        ("school", -37.92, 18.62, ("ashgrove", "school_st")),
        ("west", -71.21, 18.67, ("ashgrove", "orchard")),
        ("east_gardens", -37.77, -22.38, ("garden", "school_st")),
        ("west_gardens", -71.14, -22.38, ("garden", "orchard")),
        ("court", -47.31, 50.50, ("works",)),
        ("track", -42.56, 132.45, ("works",)),
    ):
        y = APRON if name == "track" else _height(classify(x, z))
        site = Block("sign_" + name, x, z, y)
        h = 2.80 if len(plaques) == 2 else 2.05
        site.frame.rod((x, z, y - 0.03), (x, z, y + h), 0.039, "metal_painted", IRON, 8)
        site.frame.rod((x, z, y), (x, z, y + 0.26), 0.075, "metal_rust", RUST)
        site.solid.block(rect(x, z, 0.10, 0.10), y - 0.05, y + h)
        for i, plaque in enumerate(plaques):
            height = 0.253 if len(plaques) == 2 else 0.32
            width = 1.12 if len(plaques) == 2 else 1.32
            for sign in (-1, 1):
                alignment = (sign, 0) if i else (0, sign)
                if name == "track":
                    alignment = (sign, 0)
                f = Front((x, z), alignment)
                f.board(site.trim, plaque, 0, 0.081, width, y + h - height - 0.31 * i, height)
            site.frame.rod((x, z, y + h - 0.31 * i - height - 0.05),
                           (x, z, y + h - 0.31 * i - height), 0.06, "metal_rust", OCHRE)
        site.finish()


def _lantern():
    """Ribbed cast base, tapering iron column and a six-sided opal bowl."""
    p = Parts()
    for start, end, a, b, mat in (
        (0, 0.11, 0.25, 0.25, "metal_rust"),
        (0.11, 0.19, 0.25, 0.18, "metal_painted"),
        (0.19, 0.67, 0.18, 0.135, "metal_painted"),
        (0.67, 0.78, 0.16, 0.16, "metal_rust"),
        (0.78, 0.95, 0.16, 0.09, "metal_painted"),
        (0.95, 3.54, 0.083, 0.061, "metal_painted"),
        (3.54, 3.77, 0.089, 0.20, "metal_rust"),
        (3.77, 3.85, 0.22, 0.21, "metal_painted"),
        (3.85, 4.23, 0.18, 0.255, "sodium_on"),
        (4.23, 4.28, 0.32, 0.32, "metal_painted"),
        (4.28, 4.49, 0.32, 0.072, "metal_painted"),
        (4.49, 4.59, 0.057, 0.013, "metal_rust"),
    ):
        colour = BONE if mat == "sodium_on" else IRON
        p.rod((0, 0, start), (0, 0, end), a, mat, colour, 8, b)
    for i in range(8):
        u, v = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
        p.rod((u * 0.176, v * 0.176, 0.19), (u * 0.132, v * 0.132, 0.68), 0.017, "metal_rust", IRON, 4)
        p.rod((u * 0.19, v * 0.19, 3.84), (u * 0.26, v * 0.26, 4.24), 0.015, "metal_rust", IRON, 4)
    return p


def _sodium(copies):
    # One lamp marks the approach to each flight. The intervening wood stays dark.
    for n, (x, z, y) in enumerate(((-66.85, 4.43, PAVING), (-49.56, -6.44, PAVING),
                                    (-60.86, 20.14, PAVING), (-47.25, 62.69, crest(62.69)),
                                    (-42.73, 118.94, crest(118.94)), (-39.03, 123.26, APRON))):
        copies.put("standard", _lantern, (x, z, y))
        s = Block(f"light_{n}", x, z, y)
        s.solid.rod((x, z, y - 0.05), (x, z, y + 0.78), 0.19, "concrete", sides=7)
        s.solid.rod((x, z, y + 0.78), (x, z, y + 3.87), 0.083, "concrete", sides=6)
        s.finish()
        # The light lies in the glass. The linked glass and ribs do not cast shadows.
        light(f"street_sodium_foot_{n}", point(x, z, y + 4.03), "point", 140,
              (1.0, 0.55, 0.20), radius=0.19)


def _parking():
    # Linked copies have the same bodywork. Age, road grime, glass and
    # contact shadows follow the car's own transform in CarTreeDetail.
    for name, model, x, z, angle in (
        ("orchard", "car_sedan", -72.98, 2.69, 88),
        ("gardens", "car_mill_delivery", 30.02, -33.28, -164),
        ("mechanic", "car_wagon", -84.45, 15.78, 7),
        ("staff", "car_sedan", -50.64, 41.67, 178),
    ):
        y = _height(classify(x, z))
        mesh = bpy.data.objects[model].data
        instance(mesh, f"car_{name}", "cars", point(x, z, y), math.radians(angle))


def _wear():
    rng = random.Random(1988)
    dc = Sectors("decals_west")

    def stain(x, z, w, d, angle, key, tint=None):
        y = APRON if z > 121 else _height(classify(x, z))
        delta = 0.009 if key == "puddle" else rng.uniform(0.004, 0.007)
        dc.at(x, -z).card(point(x, z, y + delta), w, d, angle, key, flat=True, color=tint)

    for x0, z0, x1, z1, _, _ in STREETS:
        east = x1 - x0 > z1 - z0
        start, end = (x0, x1) if east else (z0, z1)
        for edge, sign in (((z0 if east else x0), -1), ((z1 if east else x1), 1)):
            for _ in range(round((end - start) / 3.66)):
                u = rng.uniform(start + 0.74, end - 0.74)
                v = edge + 0.66 * sign
                x, z = (u, v) if east else (v, u)
                if classify(x, z) == "sidewalk":
                    stain(x, z, rng.uniform(0.71, 1.24), 0.78, rng.uniform(0, math.pi), "decal_crack")
                v = edge - sign * rng.uniform(0.56, 1.45)
                x, z = (u, v) if east else (v, u)
                if x > -36 and z > -22:
                    continue
                a = (0 if east else math.pi / 2) + rng.uniform(-0.13, 0.13)
                roll = rng.random()
                if roll < 0.19:
                    stain(x, z, rng.uniform(1.3, 3.3), 0.88, a, "puddle")
                elif roll < 0.42:
                    stain(x, z, 1.68, 1.05, a, "decal_oil")
                elif roll < 0.86:
                    stain(x, z, 1.74, rng.uniform(0.68, 0.99), rng.uniform(-1.1, 1.1), "decal_crack")
                else:
                    stain(x, z, 0.69, 0.64, a, "decal_litter")
    for x, z, w, d in ((-57.74, -0.74, 22, 16.5), (-67.5, 47.76, 19.39, 2.0),
                       (-84, 14, 7.39, 6.0), (-29, 126.59, 37, 7.92), (29, -32.6, 7.31, 5.0)):
        for i in range(math.ceil(w * d / 9.28)):
            u, v = x + rng.uniform(-0.5, 0.5) * w, z + rng.uniform(-0.5, 0.5) * d
            key = rng.choice(("decal_leaves", "decal_crack", "decal_leaves", "decal_litter")
                             if z < 10 else ("decal_oil", "decal_tyre", "decal_crack", "puddle"))
            stain(u, v, rng.uniform(0.75, 1.76), 1.15, rng.uniform(-1.4, 1.4), key)
    # Short arcs of tyre rubber at three corners.
    for x, z, a in ((-74.8, 15.59, 0.46), (-41.39, -25.25, -0.21), (-68, 42.63, 1.52)):
        stain(x, z, 1.98, 3.44, a, "decal_tyre")
    dc.build("west_end")


def build(copies):
    _nameboards()
    _sodium(copies)
    _parking()
    _wear()
