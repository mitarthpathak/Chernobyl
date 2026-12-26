"""What nobody was filmed doing: raking, sweeping, reading a paper, warming the hands.

build.py copies a filmed clip (somebody just standing or sitting there) and then
lets these functions put the arms where the work is, frame by frame. The legs,
the breathing and the small shifts of weight stay those of the actor.

World axes: the person faces -Y, z is up, their left is +X. In every limb of the
skeleton x runs along the bone, a joint bends about -z; in a hand x is where the
fingers point and y where the palm looks.
"""
import math

from mathutils import Matrix, Quaternion, Vector

TAU = math.tau
PELVIS = "Bip01 Pelvis"
LOOSE = ((14, 20, 12), (4, 8, 8))                # how far each finger joint closes; the thumb's own three
FLAT = ((6, 8, 5), (0, 4, 4))
PINCH = ((34, 62, 40), (8, 18, 22))


def bone(side, name):
    return f"Bip01 {side} {name}"


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def wave(t, period, phase=0.0):
    return math.sin((t / period + phase) * TAU)


def frame(x, z):
    """The turn of a bone that runs along x and bends about z."""
    x = x.normalized()
    z = (z - x * z.dot(x)).normalized()
    y = z.cross(x)
    return Matrix((x, y, z)).transposed().to_quaternion()


class Body:
    """The skeleton at rest, and how to pose it."""

    def __init__(self, arm):
        self.rest = {b.name: b.matrix_local.to_quaternion().normalized() for b in arm.data.bones}
        self.head = {b.name: b.head_local.copy() for b in arm.data.bones}
        self.up = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
        self.order = [b.name for b in arm.data.bones]                  # parents come first
        self.under = {n: [] for n in self.order}
        for n in self.order:
            k = self.up[n]
            while k:
                self.under[k].append(n)
                k = self.up[k]
        self.tall = self.head[bone("L", "UpperArm")].z / 1.428          # 1 for the men
        self.grips = {}

    def learn(self, name, side, q):
        """Remember how the fingers of this hand are closed; `fingers` can then close either hand so."""
        kept = {}
        for f in range(5):
            above = bone(side, "Hand")
            for j in ("", "1", "2"):
                n = bone(side, f"Finger{f}{j}")
                if n in q:
                    kept[f"{f}{j}"] = (self.rest[above].inverted() @ self.rest[n]).inverted() @ (q[above].inverted() @ q[n])
                    above = n
        self.grips[name] = side, kept

    def joints(self, q, hips):
        at = {}
        for n in self.order:
            k = self.up[n]
            if n == PELVIS:
                at[n] = hips.copy()
            elif k in at:
                at[n] = at[k] + (self._turned(q, k) @ self.rest[k].inverted()) @ (self.head[n] - self.head[k])
        return at

    def _turned(self, q, n):
        while n not in q:
            n = self.up[n]
        return q[n]

    def spin(self, q, n, by):
        for k in [n] + self.under[n]:
            if k in q:
                q[k] = by @ q[k]

    def set(self, q, n, to):
        self.spin(q, n, to @ q[n].inverted())

    def limb(self, q, hips, upper, lower, end, target, pole):
        """Bring `end` to a place by bending the joint between, which points along `pole`."""
        at = self.joints(q, hips)
        s, e, w = at[upper], at[lower], at[end]
        a, b = (e - s).length, (w - e).length
        way = target - s
        far = min(max(way.length, abs(a - b) + 0.01), (a + b) * 0.998)
        way.normalize()
        n = (pole - way * pole.dot(way)).normalized()
        c = (a * a + far * far - b * b) / (2 * a * far)
        joint = s + way * a * c + n * a * math.sqrt(max(0.0, 1 - c * c))
        there = s + way * far
        x1, x2 = (joint - s).normalized(), (there - joint).normalized()
        hinge = -x1.cross(x2)
        if hinge.length < 1e-4:
            hinge = q[upper] @ Vector((0, 0, 1))
        self.set(q, upper, frame(x1, hinge))
        self.set(q, lower, frame(x2, hinge))

    def arm(self, q, hips, side, wrist, pole, hand=None):
        """`hand`: how it is turned in the world. Half of the roll is the forearm's."""
        up, fore, end = bone(side, "UpperArm"), bone(side, "Forearm"), bone(side, "Hand")
        self.limb(q, hips, up, fore, end, wrist, pole)
        if hand is None:
            return
        natural = q[fore] @ self.rest[fore].inverted() @ self.rest[end]
        x = q[fore] @ Vector((1, 0, 0))
        a, b = natural @ Vector((0, 0, 1)), hand @ Vector((0, 0, 1))
        a, b = a - x * a.dot(x), b - x * b.dot(x)
        roll = math.atan2(x.dot(a.cross(b)), a.dot(b))
        self.spin(q, fore, Quaternion(x, roll * 0.55))
        self.set(q, end, hand)

    def fingers(self, q, side, closed):
        """`closed`: a grip that was learnt, or degrees for the joints of the fingers and of the thumb."""
        hand = bone(side, "Hand")
        if isinstance(closed, str):
            whose, kept = self.grips[closed]
            for f in range(5):
                above = hand
                for j in ("", "1", "2"):
                    n = bone(side, f"Finger{f}{j}")
                    if n in q:
                        k = kept[f"{f}{j}"]
                        if whose != side:                     # the other hand is its mirror image
                            k = Quaternion((k.w, -k.x, -k.y, k.z))
                        q[n] = q[above] @ self.rest[above].inverted() @ self.rest[n] @ k
                        above = n
            return
        for f in range(5):
            above, name = hand, f"Finger{f}"
            for j, deg in enumerate(closed[0 if f else 1]):
                n = bone(side, name + ("" if j == 0 else str(j)))
                if n in q:
                    q[n] = q[above] @ self.rest[above].inverted() @ self.rest[n] @ Quaternion((0, 0, 1), math.radians(deg))
                    above = n

    @staticmethod
    def palm(side, thumb, palm):
        """A hand whose thumb side looks along `thumb` and whose palm looks along `palm`."""
        z = thumb.normalized() * (1 if side == "R" else -1)
        y = (palm - z * palm.dot(z)).normalized()
        return Matrix((y.cross(z), y, z)).transposed().to_quaternion()

    def hold(self, q, hips, side, point, thumb, palm, thick, pole, closed="fist"):
        """Close a hand round something `thick` metres in radius that runs along `thumb` through `point`.
        Returns where the middle of the fist came to be: an arm reaches only so far."""
        hand = self.palm(side, thumb, palm)
        off = hand @ Vector((0.082, 0.013 + thick, 0))
        self.arm(q, hips, side, point - off, pole, hand)
        self.fingers(q, side, closed)
        return self.joints(q, hips)[bone(side, "Hand")] + off

    def lower(self, q, hips, side, top, down, far, palm, thick, pole):
        """The second hand on a stick: up to `far` metres below the first, as low as this arm can reach."""
        up, fore, end = (bone(side, n) for n in ("UpperArm", "Forearm", "Hand"))
        long = ((self.head[fore] - self.head[up]).length + (self.head[end] - self.head[fore]).length) * 0.985
        shoulder = self.joints(q, hips)[up]
        off = self.palm(side, -down, palm) @ Vector((0.082, 0.013 + thick, 0))
        while far > 0.13 and (top + down * far - off - shoulder).length > long:
            far -= 0.004
        return self.hold(q, hips, side, top + down * far, -down, palm, thick, pole)

    def bend(self, q, forward, turn=0.0, side=0.0, head=0.5):
        """Bow, turn and lean from the hips up (degrees); the head gives back `head` of the bow."""
        for n in ("Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2"):
            legs = {k: q[k].copy() for k in q if "Thigh" in k or "Calf" in k or "Foot" in k or "Toe" in k}
            self.spin(q, n, Quaternion((0, 0, 1), math.radians(turn / 3)) @ Quaternion((0, 1, 0), math.radians(side / 3)) @ Quaternion((1, 0, 0), math.radians(forward / 3)))
            q.update(legs)
        self.spin(q, "Bip01 Neck", Quaternion((1, 0, 0), math.radians(-forward * head * 0.4)))
        self.spin(q, "Bip01 Head", Quaternion((1, 0, 0), math.radians(-forward * head * 0.6)))

    def shift(self, q, hips, by):
        """Move the hips and leave the feet where they are. Returns the new place of the hips."""
        at = self.joints(q, hips)
        feet = {s: (at[bone(s, "Foot")], q[bone(s, "Foot")].copy()) for s in "LR"}
        hips = hips + by
        for s, (where, turned) in feet.items():
            self.limb(q, hips, bone(s, "Thigh"), bone(s, "Calf"), bone(s, "Foot"), where, Vector((0.12 if s == "L" else -0.12, -1, 0)))
            self.set(q, bone(s, "Foot"), turned)
        return hips


def grip_frame(body, q, hips, side, thick):
    """Where a thing `thick` in radius sits in this hand as it is: origin in the fist, z to the thumb, -y away from the palm."""
    hand = q[bone(side, "Hand")]
    at = body.joints(q, hips)[bone(side, "Hand")]
    x, y, z = (hand @ Vector(v) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1 if side == "R" else -1)))
    p = at + x * 0.082 + y * (0.013 + thick)
    return p, x, y, z


def basis(at, z, y):
    """A placement from its z axis and roughly its y axis."""
    z = z.normalized()
    y = (y - z * y.dot(z)).normalized()
    return Matrix.Translation(at) @ Matrix((y.cross(z), y, z)).transposed().to_4x4()


BEAT = {"rake": 2.6, "sweep": 1.9}                # seconds to a stroke
RAKED = ((0.95, 0.02), (1.04, 0.15), (0.90, -0.10), (1.02, 0.06), (0.93, -0.16))      # how far out and to which side each stroke goes


# --- The gestures: f(body, turns of all bones, hips, seconds, length) -> hips, {thing: (hand, placement)} -----

def rake(b, q, hips, t, length):
    n = t / BEAT["rake"]
    k, u = int(n), n - int(n)
    pull = ease(u / 0.52) if u < 0.52 else 1 - ease((u - 0.52) / 0.48)              # 0 far out .. 1 drawn in
    lift = 0.0 if u < 0.52 else math.sin((u - 0.52) / 0.48 * math.pi)
    on = ease((u - 0.52) / 0.48)                                                    # over to the next stroke while it is in the air
    here, there = RAKED[k % len(RAKED)], RAKED[(k + 1) % len(RAKED)]
    reach, side = (a + (b_ - a) * on for a, b_ in zip(here, there))
    hips = b.shift(q, hips, Vector((0.0, -0.055 + 0.085 * pull, -0.035 + 0.012 * pull)))
    b.bend(q, 27 - 15 * pull, 7 * side - 20 + 10 * pull, 0, 0.35)
    top = Vector((-0.05, -0.33 + 0.12 * pull, (1.11 + 0.06 * pull) * b.tall))
    tip = Vector((0.14 + side, -0.40 - reach + 0.62 * pull, 0.012 + 0.10 * lift))
    down = (tip - top).normalized()
    top = b.hold(q, hips, "R", top, -down, Vector((0.25, 0.35, -0.6)), 0.0135, Vector((-0.75, 0.75, -0.35)))
    b.lower(q, hips, "L", top, down, 0.32, Vector((-0.75, 0.1, 0.55)), 0.0135, Vector((0.75, 0.35, -0.55)))
    return hips, {"rake": ("R", basis(top, -down, Vector((0, 1, 0))))}


def sweep(b, q, hips, t, length):
    u = (t / BEAT["sweep"]) % 1.0
    go = ease(u / 0.5) if u < 0.5 else 1 - ease((u - 0.5) / 0.5)
    lift = 0.0 if u < 0.5 else math.sin((u - 0.5) / 0.5 * math.pi)
    hips = b.shift(q, hips, Vector((-0.02 + 0.05 * go, -0.03, -0.022)))
    b.bend(q, 17, -18 + 20 * go, 0, 0.4)
    top = Vector((-0.05 + 0.02 * go, -0.30, 1.16 * b.tall))
    tip = Vector((-0.42 + 0.80 * go, -0.72 - 0.10 * math.sin(go * math.pi), 0.012 + 0.07 * lift))
    down = (tip - top).normalized()
    top = b.hold(q, hips, "R", top, -down, Vector((0.3, 0.3, -0.7)), 0.0135, Vector((-0.8, 0.5, -0.2)))
    b.lower(q, hips, "L", top, down, 0.36, Vector((-0.8, 0.2, 0.4)), 0.0135, Vector((0.8, 0.35, -0.5)))
    return hips, {"broom": ("R", basis(top, -down, Vector((0.0, 1, 0))))}


def warm(b, q, hips, t, length):
    rub = ease((math.sin(t / length * TAU * 2 - 0.8) - 0.55) / 0.25)                # twice in a clip, a few seconds each
    b.bend(q, 6 + 3 * wave(t, length), 0, 0, 0.0)
    for s, m in (("L", 1), ("R", -1)):
        drift = 0.014 * wave(t, length / 3, 0.2 * m)
        spread = 0.13 * (1 - rub) + 0.022 * rub
        point = Vector((m * spread, -0.40 + drift - 0.02 * rub, (1.02 + 0.05 * rub) * b.tall + 0.012 * wave(t, length / 2, 0.3 * m)))
        if rub > 0:
            point.y += m * 0.035 * rub * math.sin(t * 2.6 * TAU)
        palm = Vector((-m * (0.25 + 0.75 * rub), -0.55 * (1 - rub), -0.8 * (1 - rub)))
        fingers = Vector((-m * 0.12, -1.0, 0.42 + 0.2 * rub)).normalized()
        thumb = (palm.cross(fingers) if s == "L" else fingers.cross(palm))
        hand = b.palm(s, thumb, palm)
        b.arm(q, hips, s, point - hand @ Vector((0.08, 0, 0)), Vector((m * 0.75, 0.6, -0.55)), hand)
        b.fingers(q, s, FLAT)
    return hips, {}


def carry(b, q, hips, t, length, wide=0.19, thing="parcel", high=1.02):
    b.bend(q, -4, 0, 0, 0.4)
    y = -0.335
    z = high * b.tall + 0.004 * wave(t, length / 4)
    for s, m in (("L", 1), ("R", -1)):
        palm = Vector((-m, 0.0, 0.55))
        fingers = Vector((-m * 0.30, -1.0, -0.12)).normalized()
        thumb = (palm.cross(fingers) if s == "L" else fingers.cross(palm))
        hand = b.palm(s, thumb, palm)
        b.arm(q, hips, s, Vector((m * (wide + 0.014), y + 0.105, z - 0.065)), Vector((m * 0.55, 0.75, -0.6)), hand)
        b.fingers(q, s, LOOSE)
    return hips, {thing: ("R", Matrix.Translation((0, y - 0.02, z)))}


def tray(b, q, hips, t, length):
    return carry(b, q, hips, t, length, 0.245, "bread_tray", 1.03)


def torch(b, q, hips, t, length):
    """Only the right arm counts: the game lays it over whatever the legs do."""
    way = Vector((0.10 + 0.05 * wave(t, length / 2), -1.0, -0.10 + 0.03 * wave(t, length / 3))).normalized()
    point = Vector((-0.23, -0.33, 1.20 * b.tall))
    point = b.hold(q, hips, "R", point, way, Vector((0.9, 0.0, 0.3)), 0.0185, Vector((-0.7, 0.6, -0.7)))
    return hips, {"torch": ("R", basis(point, way, Vector((0, 0, 1))))}


def hands_up(b, q, hips, t, length):
    """What people do with a gun pointed at them."""
    for s, m in (("L", 1), ("R", -1)):
        shake = 0.005 * math.sin(t * TAU * 5.3 + m) + 0.012 * wave(t, length / 7, 0.21 * m)
        palm = Vector((-m * 0.12, -1.0, -0.10))
        fingers = Vector((m * 0.16, -0.12, 1.0)).normalized()
        thumb = (palm.cross(fingers) if s == "L" else fingers.cross(palm))
        hand = b.palm(s, thumb, palm)
        b.arm(q, hips, s, Vector((m * (0.33 + shake), -0.23, (1.53 + shake) * b.tall)), Vector((m * 0.9, 0.35, -0.75)), hand)
        b.fingers(q, s, FLAT)
    return hips, {}


def pockets(b, q, hips, t, length):
    b.bend(q, 5, 0, 0, 0.6)
    for s, m in (("L", 1), ("R", -1)):
        fingers = Vector((-m * 0.48, -0.42, -0.77)).normalized()
        palm = Vector((-m * 0.85, 0.25, -0.1))
        thumb = (palm.cross(fingers) if s == "L" else fingers.cross(palm))
        hand = b.palm(s, thumb, palm)
        b.arm(q, hips, s, Vector((m * 0.168, -0.030, 0.985 * b.tall)), Vector((m * 0.60, 0.95, -0.15)), hand)
        b.fingers(q, s, LOOSE)
    return hips, {}


def smoke(b, q, hips, t, length):
    """Two draws in a clip; the hand rests by the ribs between them."""
    u = (t / length * 2) % 1.0
    up = ease(u / 0.13) * (1 - ease((u - 0.30) / 0.15))
    b.bend(q, 2, 0, 0, 0.5)
    head = b.joints(q, hips)["Bip01 Head"]
    look = q["Bip01 Head"] @ b.rest["Bip01 Head"].inverted()
    lips = head + look @ Vector((0.012, -0.136, 0.026))
    low = Vector((-0.27, -0.215, 0.985 * b.tall))
    out = (look @ Vector((-0.42, -0.86, -0.18))).normalized().lerp(Vector((0.25, -0.8, 0.45)).normalized(), 1 - up).normalized()     # along the cigarette
    tip = low.lerp(lips, up) + Vector((-0.04, -0.05, 0.0)) * math.sin(up * math.pi)
    fingers = Vector((0.55, 0.42, 0.72)).normalized().lerp(Vector((0.55, -0.62, 0.35)).normalized(), 1 - up).normalized()
    palm = Vector((0.25, 0.95, -0.35)).lerp(Vector((0.7, 0.55, -0.3)), 1 - up)
    hand = b.palm("R", fingers.cross(palm), palm)
    hold_at = tip + out * 0.018
    b.arm(q, hips, "R", hold_at - hand @ Vector((0.150, 0.012, 0.016)), Vector((-0.75, 0.35, -0.75)), hand)
    b.fingers(q, "R", ((8, 14, 10), (10, 20, 20)))
    for f, closed in ((3, (35, 45, 25)), (4, (42, 50, 30))):
        above = bone("R", "Hand")
        for j, deg in enumerate(closed):
            n = bone("R", f"Finger{f}" + ("" if j == 0 else str(j)))
            if n in q:
                q[n] = q[above] @ b.rest[above].inverted() @ b.rest[n] @ Quaternion((0, 0, 1), math.radians(deg))
                above = n
    return hips, {"cigarette": ("R", basis(tip, out, Vector((0, 0, 1))))}


def read(b, q, hips, t, length):
    """Seated, with the paper open. Now and then a look over its edge."""
    away = ease((math.sin(t / length * TAU) - 0.80) / 0.12)
    b.bend(q, 5, 0, 0, 0.0)
    b.spin(q, "Bip01 Neck", Quaternion((1, 0, 0), math.radians(4 * (1 - away))))
    b.spin(q, "Bip01 Head", Quaternion((1, 0, 0), math.radians(7 * (1 - away))) @ Quaternion((0, 0, 1), math.radians(7 * wave(t, length / 5) * (1 - away))))
    middle = hips + Vector((0, -0.43, 0.40 - 0.035 * away + 0.004 * wave(t, length / 4)))
    tilt = Quaternion((1, 0, 0), math.radians(-24))
    for s, m in (("L", 1), ("R", -1)):
        point = middle + tilt @ Vector((m * 0.275, 0.018, -0.055))
        b.hold(q, hips, s, point, tilt @ Vector((-m * 0.35, -0.35, 1)), Vector((-m, -0.25, 0.1)), 0.004, Vector((m * 0.62, 0.55, -0.75)), PINCH)
    place = Matrix.Translation(middle) @ tilt.to_matrix().to_4x4()
    return hips, {"paper_open": ("R", place)}


def bag(b, q, hips, t, length):
    """An arm with something heavy at the end of it."""
    b.bend(q, 0, 0, -3, 0.0)
    point = Vector((0.275, -0.015, 0.80 * b.tall))
    point = b.hold(q, hips, "L", point, Vector((0.05, -1, 0.05)), Vector((-1, 0, 0)), 0.010, Vector((0.5, 1, 0)))
    return hips, {"shopping_bag": ("L", basis(point, Vector((0, 0, 1)), Vector((1, 0, 0))))}


MADE = {f.__name__: f for f in (rake, sweep, warm, carry, tray, torch, hands_up, pockets, smoke, read, bag)}


# --- How things sit in a hand that was filmed holding one -----------------------------------------

def filmed(b, name, q, hips):
    if name in ("drink", "sip"):
        p, x, y, z = grip_frame(b, q, hips, "R", 0.030)
        return {"cup": ("R", basis(p + z * 0.004, z, -y))}
    if name == "umbrella":
        p, x, y, z = grip_frame(b, q, hips, "L", 0.0115)
        up = (Vector((-0.06, 0.02, 1)) * 0.8 + z * 0.2).normalized()
        return {"umbrella": ("L", basis(p, up, Vector((0, 1, 0))))}
    if name == "phone":
        p, x, y, z = grip_frame(b, q, hips, "R", 0.014)
        head = b.joints(q, hips)["Bip01 Head"]
        look = q["Bip01 Head"] @ b.rest["Bip01 Head"].inverted()
        ear, mouth = head + look @ Vector((-0.086, 0.004, 0.075)), head + look @ Vector((-0.060, -0.118, 0.0))
        return {"handset": ("R", basis((ear + mouth) / 2 + look @ Vector((-0.012, -0.010, 0.0)), ear - mouth, look @ Vector((1, 0.3, 0))))}
    if name in ("clipboard", "writing"):
        p, x, y, z = grip_frame(b, q, hips, "L", 0.002)
        return {"clipboard": ("L", basis(p, (x + z * 0.35).normalized(), y))}
    if name == "picture":
        p, x, y, z = grip_frame(b, q, hips, "R", 0.02)
        head = b.joints(q, hips)["Bip01 Head"]
        look = q["Bip01 Head"] @ b.rest["Bip01 Head"].inverted()
        return {"camera": ("R", basis(head + look @ Vector((-0.02, -0.165, 0.085)), look @ Vector((0, 0, 1)), look @ Vector((0, 1, 0))))}
    return {}
