"""West End construction helpers, sharing the town's UV scale and materials.

Plans use Godot map coordinates (east, south), followed by height. The
conversion to the Blender axes happens here. Rectangles are west, north,
east, south. Detail, structure and collision are exported independently.
"""

import math

from mathutils import Matrix, Vector

from ..core import MeshBuilder, instance, mul

SOIL = -0.45
PAVING = -0.40
ROAD = -0.53
APRON = -3.185
SAGE = (0.30, 0.38, 0.32)
IRON = (0.28, 0.29, 0.27)
RUST = (0.63, 0.44, 0.35)
BONE = (0.79, 0.74, 0.61)
BRICK = (0.84, 0.78, 0.69)
MORTAR = (0.72, 0.68, 0.59)
SLATE = (0.27, 0.34, 0.37)
TIMBER = (0.78, 0.68, 0.55)
OCHRE = (0.74, 0.50, 0.25)
OXIDE = (0.50, 0.25, 0.18)


def point(x, z, height):
    return Vector((x, -z, height))


def rect(x, z, width, depth):
    return x - width / 2, z - depth / 2, x + width / 2, z + depth / 2


class Parts(MeshBuilder):
    """A surface batch. Only add a matching collider where a player can reach it."""

    def block(self, bounds, bottom, top, key="concrete", tint=None, skip="", rot=False):
        x0, z0, x1, z1 = bounds
        if min(x1 - x0, z1 - z0, top - bottom) <= 0.0005:
            raise ValueError(f"Empty {key} box {bounds} at {bottom}..{top}")
        self.box((x0, -z1, bottom), (x1, -z0, top), key, color=tint, skip=skip, rot=rot)

    def panel(self, corners, normal, key, tint=None, uv=None):
        """One polygon facing the given side. Reversing it must also reverse its UVs."""
        vertices = [point(*c) for c in corners]
        n = (vertices[1] - vertices[0]).cross(vertices[2] - vertices[0])
        if n.dot(point(*normal)) < 0.0:
            vertices.reverse()
            if uv:
                uv = list(reversed(uv))
        self.face(vertices, key, uvs=uv, color=tint)

    def top(self, bounds, height, key, tint=None):
        x0, z0, x1, z1 = bounds
        self.face([point(x, z, height) for x, z in ((x0, z1), (x1, z1), (x1, z0), (x0, z0))],
                  key, color=tint)

    def rod(self, a, b, radius, key="metal_rust", tint=None, sides=6, tip=None, caps="both"):
        start = point(*a)
        self.cylinder(start, point(*b) - start, radius, key, sides, tip, caps, tint)

    def beam(self, a, b, width, thickness, key="wood_weathered", tint=None):
        """Rectangular joist between arbitrary points, with a vertical short axis."""
        start, end = point(*a), point(*b)
        along = (end - start).normalized()
        if along.length < 0.1:
            raise ValueError(f"Empty beam at {a}")
        up = Vector((0, 0, 1)) if abs(along.z) < 0.99 else Vector((0, 1, 0))
        across = up.cross(along).normalized()
        rot = Matrix((along, across, along.cross(across))).transposed()
        half = Vector(((end - start).length, width, thickness)) * 0.5
        piece = MeshBuilder().box(-half, half, key, color=tint)
        self.extend(piece, Matrix.Translation((end + start) / 2) @ rot.to_4x4())

    def stain(self, x, z, y, width, depth, angle, key="decal_grime", tint=None):
        self.card(point(x, z, y), width, depth, angle, key, flat=True, color=tint)

    def age(self, rng, colour, variation=0.09):
        self.color = mul(colour, rng.uniform(1 - variation, 1 + variation))


class Block:
    """One site. The game can cull its detail without changing walkable surfaces."""

    def __init__(self, name, x, z, y=SOIL):
        self.name = name
        self.origin = point(x, z, y)
        self.frame, self.trim, self.near = Parts(), Parts(), Parts()
        self.solid, self.occluder = Parts(), Parts()

    def wall(self, bounds, bottom, top, key="brick", tint=BRICK, hide=False):
        self.frame.block(bounds, bottom, top, key, tint, skip="-z")
        self.solid.block(bounds, bottom, top)
        if hide:
            x0, z0, x1, z1 = bounds
            self.occluder.block((x0 + 0.13, z0 + 0.13, x1 - 0.13, z1 - 0.13),
                                bottom + 0.08, top - 0.14)

    def finish(self):
        for mb, name in (
            (self.frame, "district_" + self.name),
            (self.trim, "trim_" + self.name),
            (self.near, "close_" + self.name),
            (self.solid, "solid_" + self.name + "-colonly"),
            (self.occluder, self.name + "-occonly"),
        ):
            if mb.empty():
                continue
            technical = mb in (self.solid, self.occluder)
            obj = mb.build(name, "collision" if technical else "west_end", origin=self.origin)
            obj.hide_render = technical


class Copies:
    """Linked Blender meshes, batched by mesh and grid cell by town.gd."""

    def __init__(self):
        self.meshes = {}
        self.count = 0

    def put(self, key, make, pos, angle=0, size=1, category="repeat", tilt=(0, 0)):
        if key not in self.meshes:
            self.meshes[key] = make().build_mesh("west_" + key)
        self.count += 1
        return instance(self.meshes[key], f"{category}_{key}_{self.count}", "west_end",
                        point(*pos), angle, size, tilt)


def fence(block, a, b, y, height, tint=IRON, spacing=2.55):
    """A continuous wire fence with a pair of tension rails and turned end posts."""
    x0, z0 = a
    x1, z1 = b
    length = math.dist(a, b)
    n = math.ceil(length / spacing)
    wall = [(x0, z0, y + 0.03), (x1, z1, y + 0.03), (x1, z1, y + height), (x0, z0, y + height)]
    uv = [(0, 0), (length, 0), (length, height), (0, height)]
    for sign in (1, -1):
        block.frame.panel(wall, ((z1 - z0) * sign, (x0 - x1) * sign, 0), "chainlink", tint, uv)
    for h in (0.1, height):
        block.frame.rod((x0, z0, y + h), (x1, z1, y + h), 0.035, "metal_painted", tint)
    for i in range(n + 1):
        x, z = x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n
        block.frame.rod((x, z, y - 0.1), (x, z, y + height + 0.07), 0.046, "metal_rust", tint)
        block.trim.rod((x, z, y + height + 0.06), (x, z, y + height + 0.1),
                       0.055, "metal_painted", MORTAR, tip=0.01)
    block.solid.beam((x0, z0, y + height / 2), (x1, z1, y + height / 2), 0.09, height + 0.10,
                     "concrete")


class Front:
    """Local horizontal and outward offsets on a cardinal elevation."""

    def __init__(self, centre, normal):
        self.x, self.z = centre
        self.nx, self.nz = normal

    def p(self, u, depth, y):
        return (self.x + self.nz * u + self.nx * depth,
                self.z - self.nx * u + self.nz * depth, y)

    def bounds(self, u, depth, w, d):
        x, z, _ = self.p(u, depth, 0)
        return rect(x, z, w, d) if self.nz else rect(x, z, d, w)

    def panel(self, mesh, u, depth, w, y, h, mat, tint=None, uv=None):
        corners = (self.p(u - w / 2, depth, y), self.p(u + w / 2, depth, y),
                   self.p(u + w / 2, depth, y + h), self.p(u - w / 2, depth, y + h))
        mesh.panel(corners, (self.nx, self.nz, 0), mat, tint, uv)

    def board(self, mesh, label, u, depth, width, y, height):
        """Enamel face on a folded steel panel. UVs leave a gutter for mipmaps."""
        from district_signs import SIGN_INDEX

        i = SIGN_INDEX[label]
        a, b = (i % 2) * 0.5, 1 - (i // 2 + 1) / 8
        uv = [(a + s, b + t) for s, t in ((0.005, 0.005), (0.495, 0.005), (0.495, 0.12), (0.005, 0.12))]
        mesh.block(self.bounds(u, depth - 0.029, width + 0.036, 0.048),
                   y - 0.018, y + height + 0.018, "metal_rust", IRON)
        self.panel(mesh, u, depth, width, y, height, "district_enamel", uv=uv)
