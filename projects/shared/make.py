"""What the modelling scripts share: a mesh put together face by face, every
face with its place in one painted picture.

    sys.path.insert(0, str(HERE.parent / "shared"))
    from make import Make
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector          # noqa: F401  (Matrix: for the scripts that import it from here)

TAU = math.tau


def placer(regions, size, inset=5):
    """lay() for a picture of `size` pixels whose parts are in `regions` (x0, y0, x1, y1)."""
    def lay(region, u, v, inset=inset):
        x0, y0, x1, y1 = regions[region]
        x0, y0, x1, y1 = x0 + inset, y0 + inset, x1 - inset, y1 - inset
        return ((x0 + (x1 - x0) * u) / size, 1.0 - (y0 + (y1 - y0) * v) / size)
    return lay


class Make:
    """Collects faces with their place in the picture, then makes one object of them.

    A build script sets `Make.lay` (region, u, v -> a place in its picture) and
    `Make.material` (name -> material) before it makes anything."""

    lay = None
    material = None

    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.mat, self.smooth = name, [], [], [], [], []

    def point(self, p):
        self.v.append(Vector(p))
        return len(self.v) - 1

    def face(self, ids, uvs, mat="dull", smooth=True):
        self.f.append(ids), self.uv.append(uvs), self.mat.append(mat), self.smooth.append(smooth)

    def grid(self, rows, region, mat="dull", closed=True, flip=False, span=(0, 1, 0, 1), smooth=True, inset=5):
        """rows of points; u runs along a row, v from row to row."""
        ids = [[self.point(p) for p in r] for r in rows]
        n = len(rows[0])
        for j in range(len(rows) - 1):
            for i in range(n if closed else n - 1):
                k = (i + 1) % n
                q = [ids[j][i], ids[j + 1][i], ids[j + 1][k], ids[j][k]]
                den = n if closed else n - 1
                u0, u1 = span[0] + (span[1] - span[0]) * i / den, span[0] + (span[1] - span[0]) * (i + 1) / den
                v0, v1 = span[2] + (span[3] - span[2]) * j / (len(rows) - 1), span[2] + (span[3] - span[2]) * (j + 1) / (len(rows) - 1)
                t = [self.lay(region, u0, v0, inset), self.lay(region, u0, v1, inset), self.lay(region, u1, v1, inset), self.lay(region, u1, v0, inset)]
                self.face(q[::-1] if flip else q, t[::-1] if flip else t, mat, smooth)
        return ids

    def cap(self, ring, region, mat="dull", flip=False, at=None):
        """Close a ring of point ids with a fan."""
        mid = self.point(at if at is not None else sum((self.v[i] for i in ring), Vector()) / len(ring))
        n = len(ring)
        for i in range(n):
            a, b = i / n * TAU, (i + 1) / n * TAU
            q = [mid, ring[i], ring[(i + 1) % n]]
            t = [self.lay(region, 0.5, 0.5), self.lay(region, 0.5 + 0.45 * math.cos(a), 0.5 + 0.45 * math.sin(a)), self.lay(region, 0.5 + 0.45 * math.cos(b), 0.5 + 0.45 * math.sin(b))]
            self.face(q[::-1] if flip else q, t[::-1] if flip else t, mat)

    def tube(self, path, radii, region, sides=6, mat="dull", span=(0, 1, 0, 1), ends=True, twist=0.0, ridge=0.0):
        rows = []
        path = [Vector(p) for p in path]
        side = None
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            side = (side - d * side.dot(d)).normalized() if side else d.orthogonal().normalized()
            up = d.cross(side)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rows.append([p + (side * math.cos(a) + up * math.sin(a)) * r * (1 - ridge * (k % 2))
                         for k in range(sides) for a in [k / sides * TAU + twist * i]])
        ids = self.grid(rows, region, mat, True, True, span)
        if ends:
            self.cap(ids[0], region, mat, False)
            self.cap(ids[-1], region, mat, True)
        return ids

    def strip(self, path, width, side, region, mat="dull", fold=0.0, span=(0, 1, 0, 1), sag=None):
        """A leaf: three points across, folded down the middle; seen from both sides (the game draws both)."""
        rows = []
        for i, p in enumerate(path):
            t = i / (len(path) - 1)
            w = width(t) if callable(width) else width
            s = side(t) if callable(side) else side
            d = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
            up = d.cross(s).normalized()
            rows.append([Vector(p) - s * w + up * fold * w, Vector(p), Vector(p) + s * w + up * fold * w])
        self.grid(rows, region, mat, False, False, span)

    def shape(self, outline, m, region, mat="dull", fold=0.0):
        """A flat leaf from an outline in x, y with the stalk at 0, 0."""
        mid = self.point(m @ Vector((0, 0.42, fold)))
        ids = [self.point(m @ Vector((x, y, -abs(x) * fold * 1.5))) for x, y in outline]
        for i in range(len(ids)):
            j = (i + 1) % len(ids)
            uv = lambda x, y: self.lay(region, 0.5 + x * 0.42, 0.08 + y * 0.84)
            self.face([mid, ids[i], ids[j]], [uv(0, 0.42), uv(*outline[i]), uv(*outline[j])], mat, False)

    def object(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        names = sorted(set(self.mat))
        for n in names:
            me.materials.append(Make.material(n))
        layer = me.uv_layers.new(name="UVMap")
        k = 0
        for p, uvs in zip(me.polygons, self.uv):
            for t in uvs:
                layer.data[k].uv = t
                k += 1
        me.polygons.foreach_set("material_index", [names.index(m) for m in self.mat])
        me.polygons.foreach_set("use_smooth", self.smooth)
        bm = bmesh.new()                                            # every piece the same way out
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        return o
