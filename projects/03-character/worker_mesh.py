"""Sew skinned pattern pieces together in metres, Z up, front towards -Y.

All the panels ultimately share one mesh and armature. Keep UVs and linear
dyes on the corners, so a seam in the cloth doesn't split the skin weights.
"""
from collections import defaultdict
from math import cos, pi, sin, sqrt

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc


def clamp(x):
    return min(max(x, 0.), 1.)


def fade(lo, hi, x):
    t = clamp((x - lo) / (hi - lo))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def tint(color, light):
    return tuple(c * light for c in color)


def blend(a, b, t):
    return tuple(mix(x, y, t) for x, y in zip(a, b))


def linear(c):
    x = clamp(c / 255)
    return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4


def srgb(x):
    return 12.92 * x if x < .0031308 else 1.055 * x ** (1. / 2.4) - .055


def combine(weights, factors):
    result = defaultdict(float)
    for row, factor in zip(weights, factors):
        for name, w in row.items():
            result[name] += factor * w
    return result


def four(weights):
    # Keep the same four-influence budget in Blender, GLB and Godot.
    strongest = sorted(weights.items(), key=lambda pair: -pair[1])[:4]
    total = sum(w for _, w in strongest if w > .0001)
    if not total:
        raise ValueError("Unweighted point")
    return {name: w / total for name, w in strongest if w > .0001}


def islands(mesh):
    """Connected components in stable size order on the pinned source FBX."""
    parent = list(range(len(mesh.vertices)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for edge in mesh.edges:
        a, b = edge.vertices
        parent[root(a)] = root(b)
    parts = defaultdict(list)
    for i in range(len(parent)):
        parts[root(i)].append(i)
    return sorted(parts.values(), key=len, reverse=True)


class Surface:
    """Project onto the actual animated triangulation, including its weights."""

    def __init__(self, points, faces, weights):
        self.points = points
        self.weights = weights
        self.tris = [(f[0], a, b) for f in faces for a, b in zip(f[1:], f[2:])]
        self.tree = BVHTree.FromPolygons(points, self.tris, all_triangles=True)

    def at(self, point, index):
        ids = self.tris[index]
        bary = poly_3d_calc([self.points[i] for i in ids], point)
        return four(combine([self.weights[i] for i in ids], bary))

    def fit(self, p):
        near, _, i, _ = self.tree.find_nearest(p)
        return self.at(near, i)

    def cast(self, start, heading):
        p, n, i, _ = self.tree.ray_cast(start, heading)
        if p is None:
            raise ValueError(f"Pattern falls outside garment at {start}")
        return p, n, self.at(p, i)


class Stock:
    """Keep the head, hands, shoes, jeans and undershirt of the game character."""

    def __init__(self, obj):
        mesh = obj.data
        mesh.calc_loop_triangles()
        self.groups = islands(mesh)
        if list(map(len, self.groups[:6])) != [4494, 1755, 1689, 1689, 1659, 886]:
            raise ValueError("Expected the project's skinned character.fbx in the T pose")
        self.part = {i: j for j, g in enumerate(self.groups) for i in g}
        self.points = [obj.matrix_world @ v.co for v in mesh.vertices]
        normal = obj.matrix_world.to_3x3().inverted().transposed()
        self.normals = [(normal @ v.normal).normalized() for v in mesh.vertices]
        names = [g.name for g in obj.vertex_groups]
        self.weights = [{names[g.group]: g.weight for g in v.groups} for v in mesh.vertices]
        self.panels = defaultdict(list)
        uv = mesh.uv_layers.active.data
        for face in mesh.polygons:
            idx = self.part[face.vertices[0]]
            coords = [uv[li].uv.copy() for li in face.loop_indices]
            self.panels[idx].append((tuple(face.vertices), coords))

    def surface(self, *parts):
        faces = [f for n in parts for f, _ in self.panels[n]]
        return Surface(self.points, faces, self.weights)


class Tailor:
    def __init__(self):
        self.points, self.weights, self.faces = [], [], []
        self.uvs, self.colors, self.fabrics = [], [], []
        self.seams = {}
        self.ao = []

    def vertex(self, co, weights, weld=None):
        p = Vector(co)
        if weld is not None:
            key = (weld, *(round(x, 6) for x in p))
            if key in self.seams:
                return self.seams[key]
            self.seams[key] = len(self.points)
        self.points.append(p)
        self.weights.append(four(weights(p) if callable(weights) else weights))
        return len(self.points) - 1

    def face(self, ids, mat, colors, uv, flip=False):
        if len(set(ids)) < 3:
            return
        order = list(range(len(ids)))
        if flip:
            order.reverse()
        seen = set()
        for k in order:
            if ids[k] in seen:
                continue
            seen.add(ids[k])
            self.uvs.extend(uv[k])
            self.colors.append(colors[k])
        self.faces.append(tuple(dict.fromkeys(ids[k] for k in order)))
        self.fabrics.append(mat)

    def grid(self, nx, ny, cut, mat, dye, fit, uv=None, flip=False, weld=None):
        """The signed front normal is d(cut)/du cross d(cut)/dv."""
        rows = []
        for j in range(ny + 1):
            row = []
            v = j / ny
            for i in range(nx + 1):
                u = i / nx
                point = cut(u, v)
                if fit is None:
                    point, weights = point
                else:
                    weights = fit
                idx = self.vertex(point, weights, weld)
                co = self.points[idx]
                col = dye(u, v, co) if callable(dye) else dye
                tex = uv(u, v, co) if uv else (u, v)
                row.append((idx, col, tex))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(nx):
                ids, col, tex = zip(a[i], a[i + 1], b[i + 1], b[i])
                self.face(ids, mat, col, tex, flip)
        return rows

    def wrap(self, start):
        return Surface(self.points, self.faces[start:], self.weights)

    def bead(self, path, radius, mat, dye, fit, sides=5):
        """Round piping following a seam, with parallel transport at turns."""
        pts = list(map(Vector, path))
        frames, length = [], 0.
        for i, p in enumerate(pts):
            tangent = (pts[min(i + 1, len(pts) - 1)] - pts[max(0, i - 1)]).normalized()
            if i == 0:
                n = tangent.orthogonal().normalized()
            else:
                n = (n - tangent * n.dot(tangent)).normalized()
                length += (p - pts[i - 1]).length
            frames.append((p, n, tangent.cross(n), length))

        def position(u, v):
            p, n, b, _ = frames[round(v * (len(pts) - 1))]
            return p + radius * (cos(2 * pi * u) * n + sin(2 * pi * u) * b)

        self.grid(sides, len(pts) - 1, position, mat, dye, fit,
                  lambda u, v, p: (u * radius * 15, v * length * 3), weld=len(self.faces))

    def snap(self, p, normal, radius, weights, dye=(165, 130, 83)):
        """A rolled brass press stud with a recessed centre."""
        n = Vector(normal).normalized()
        a = n.orthogonal().normalized()
        b = n.cross(a)
        rings = [(1., -.27), (1., .18), (.81, .39), (.48, .39), (.32, .23), (0., .23)]

        def lathe(u, v):
            r, h = rings[round(v * (len(rings) - 1))]
            return p + radius * (n * h + r * (a * cos(2 * pi * u) + b * sin(2 * pi * u)))

        self.grid(10, len(rings) - 1, lathe, "hardware",
                  lambda u, v, p: tint(dye, .65 + .35 * sin(pi * v)), weights,
                  lambda u, v, p: (.2 * u, .1 * v), weld=len(self.faces))

    def shade(self, mesh, samples=14):
        """Short cosine-weighted rays at seams, cloth interstices and folds."""
        tree = BVHTree.FromPolygons(self.points, self.faces)
        rays = []
        for k in range(samples):
            t = (k + .5) / samples
            angle = k * 2.39996323
            rays.append((sqrt(t) * cos(angle), sqrt(t) * sin(angle), sqrt(1 - t)))
        for vert in mesh.vertices:
            n = vert.normal
            a = n.orthogonal().normalized()
            b = n.cross(a)
            origin = vert.co + .0007 * n
            shade = 0.
            for x, y, z in rays:
                _, _, _, d = tree.ray_cast(origin, a * x + b * y + n * z, .065)
                if d is not None:
                    shade += (1 - d / .065) ** 2
            self.ao.append(max(.39, 1. - .68 * shade / samples))

    def finish(self, arm, label="Millworker"):
        mesh = bpy.data.meshes.new(label)
        mesh.from_pydata(self.points, [], self.faces, shade_flat=False)
        mesh.update()
        if mesh.validate(verbose=True):
            raise ValueError("Invalid geometry in pattern")
        obj = bpy.data.objects.new(label, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = arm
        obj.matrix_world = Matrix.Identity(4)
        rig = obj.modifiers.new("Armature", "ARMATURE")
        rig.object = arm
        for name in sorted({key for row in self.weights for key in row}):
            obj.vertex_groups.new(name=name)
        for i, weights in enumerate(self.weights):
            for name, w in weights.items():
                obj.vertex_groups[name].add([i], w, "REPLACE")

        slots = list(dict.fromkeys(self.fabrics))
        for name in slots:
            mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
            shader = mat.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value = (1., 1., 1., 1.)
            mat.use_backface_culling = True
            mesh.materials.append(mat)
        mesh.polygons.foreach_set("material_index", [slots.index(m) for m in self.fabrics])
        mesh.uv_layers.new(name="Cut").data.foreach_set("uv", self.uvs)
        self.shade(mesh)
        dye = mesh.color_attributes.new(name="Dye", type="FLOAT_COLOR", domain="CORNER")
        colors = []
        for loop in mesh.loops:
            light = self.ao[loop.vertex_index]
            # The Compatibility renderer multiplies colours in display
            # space. Store sRGB dye, and opt into its conversion in Forward+.
            colors.extend(srgb(linear(x) * light) for x in self.colors[loop.index])
            colors.append(1.)
        dye.data.foreach_set("color", colors)
        mesh.color_attributes.active_color_index = 0
        mesh.update()
        mesh.calc_loop_triangles()
        print(f"WORKER {label} {len(mesh.vertices):,} points, {len(mesh.loop_triangles):,} triangles, "
              f"{len(slots)} surfaces, {len(obj.vertex_groups)} weighted bones")
        return obj
