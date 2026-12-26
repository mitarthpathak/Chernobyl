"""One picture for everything the harvest leaves on the porches: game/assets/autumn/autumn.jpg.

    python3 projects/10-autumn/textures.py

Drawn from nothing but noise and strokes. Where each surface lies in it is in
REGIONS, which build.py reads too (x0, y0, x1, y1 in pixels of 2048).
"""
from pathlib import Path

SIZE = 2048
REGIONS = {
    "orange": (0, 0, 1024, 512), "red": (1024, 0, 2048, 512), "pale": (0, 512, 1024, 1024),
    "flesh": (1024, 512, 1536, 1024), "stem": (1536, 512, 1792, 1024), "rotten": (1792, 512, 2048, 1024),
    "hay": (0, 1024, 1024, 1536), "hay_end": (1024, 1024, 1536, 1536), "burlap": (1536, 1024, 2048, 1536),
    "corn": (0, 1536, 512, 2048), "plaid": (512, 1536, 1024, 2048), "denim": (1024, 1536, 1536, 2048),
}
PLAIN = ["felt", "wood", "wax", "twine", "leaf_red", "leaf_orange", "leaf_yellow", "leaf_brown",
         "mum_rust", "mum_yellow", "mum_plum", "mum_leaf", "soot", "straw", "clay", "stitch"]
for _i, _n in enumerate(PLAIN):
    REGIONS[_n] = (1536 + _i % 4 * 128, 1536 + _i // 4 * 128, 1664 + _i % 4 * 128, 1664 + _i // 4 * 128)
RIBS = 12                                # drawn into the skins; build.py lays one on every rib


def main():
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter

    rng = np.random.default_rng(31)

    def field(w, h, cx, cy, octaves=4, wrap=True):
        """Smooth noise about 0.5, cx by cy cells to the picture, the same at both sides."""
        out = np.zeros((h, w))
        amp = total = 1.0
        for o in range(octaves):
            nx, ny = max(1, int(cx * 2 ** o)), max(1, int(cy * 2 ** o))
            if nx > w or ny > h:
                break
            g = rng.random((ny + 3, nx + (0 if wrap else 3)))
            x = np.arange(w) / w * nx
            y = np.arange(h) / h * ny
            i, j = x.astype(int), y.astype(int)
            fx, fy = x - i, y - j
            fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
            a = lambda di, dj: g[(j + dj)][:, (i + di) % g.shape[1]]
            out += amp * ((a(0, 0) * (1 - fx) + a(1, 0) * fx) * (1 - fy) + (a(0, 1) * (1 - fx) + a(1, 1) * fx) * fy - 0.5)
            total += amp
            amp *= 0.55
        return out / total * 2.2 + 0.5

    mix = lambda a, b, t: a + (np.asarray(b, float) - a) * np.clip(t, 0, 1)[..., None]
    ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    flat = lambda w, h, c: np.tile(np.asarray(c, float), (h, w, 1))
    sheet = np.zeros((SIZE, SIZE, 3))

    def put(name, img):
        x0, y0, x1, y1 = REGIONS[name]
        assert img.shape[:2] == (y1 - y0, x1 - x0), (name, img.shape)
        sheet[y0:y1, x0:x1] = img

    # --- Skins. Colours in sRGB 0..1. v runs from the stem down.
    def skin(w, h, ridge, groove, stain, scar):
        u = (np.arange(w) + 0.5) / w
        v = ((np.arange(h) + 0.5) / h)[:, None]
        rib = np.abs(np.sin(np.pi * u * RIBS))[None, :]
        streak = field(w, h, 90, 5, 3)
        c = mix(flat(w, h, groove), ridge, ramp(rib ** 0.7 + (streak - 0.5) * 0.7, 0.05, 0.95))
        c *= (0.90 + 0.22 * (field(w, h, 7, 4, 5) - 0.1))[..., None]
        c = mix(c, stain, ramp(0.20 - v + (field(w, h, 24, 6) - 0.5) * 0.20, 0.0, 0.16) * 0.75)            # round the stem
        c = mix(c, scar, ramp(v - 0.86 + (field(w, h, 10, 6) - 0.5) * 0.16, 0.0, 0.10) * 0.65)             # where it stood
        lay = field(w, h, 5, 3)
        c = mix(c, scar, ramp(lay * (1 - np.abs(u - 0.62)[None, :] * 3.0) + v * 0.3, 0.62, 0.80) * 0.55)     # and where it lay
        im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
        d = ImageDraw.Draw(im, "RGBA")
        for _ in range(w * 2):                                                                          # pores along the ribs
            x, y = rng.random() * w, (0.1 + 0.8 * rng.random()) * h
            l = rng.uniform(1, 5)
            d.line([(x, y), (x + rng.uniform(-0.6, 0.6), y + l)], fill=(255, 226, 170, int(rng.uniform(20, 85))), width=1)
        for _ in range(16):                                                                             # corky scratches
            x, y = rng.random() * w, rng.uniform(0.2, 0.8) * h
            p = [(x, y)]
            a = rng.uniform(0, 6.28)
            for _ in range(int(rng.uniform(4, 14))):
                a += rng.normal(0, 0.35)
                x, y = x + np.cos(a) * 6, y + np.sin(a) * 4
                p.append((x, y))
            d.line(p, fill=(176, 142, 92, 210), width=int(rng.uniform(1, 3)))
        for _ in range(26):                                                                             # earth and small wounds
            x, y, r = rng.random() * w, rng.uniform(0.15, 0.98) * h, rng.uniform(1, 5)
            d.ellipse([x - r, y - r * 0.8, x + r, y + r * 0.8], fill=(70, 46, 26, int(rng.uniform(60, 170))))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(0.6))) / 255.0

    put("orange", skin(1024, 512, (0.86, 0.43, 0.10), (0.66, 0.25, 0.04), (0.45, 0.42, 0.18), (0.80, 0.60, 0.32)))
    put("red", skin(1024, 512, (0.76, 0.27, 0.10), (0.50, 0.13, 0.05), (0.42, 0.30, 0.16), (0.70, 0.45, 0.28)))
    put("pale", skin(1024, 512, (0.72, 0.70, 0.60), (0.52, 0.53, 0.44), (0.40, 0.42, 0.26), (0.70, 0.60, 0.44)))

    w, h = 512, 512
    c = mix(flat(w, h, (0.88, 0.58, 0.20)), (0.97, 0.78, 0.38), field(w, h, 60, 14, 3))
    c = mix(c, (0.74, 0.40, 0.10), ramp(field(w, h, 9, 9, 5), 0.55, 0.85) * 0.6)
    put("flesh", c)
    w, h = 256, 512
    c = mix(flat(w, h, (0.36, 0.33, 0.19)), (0.62, 0.55, 0.36), ramp(np.abs(np.sin(np.pi * 6 * np.arange(w) / w))[None, :] + (field(w, h, 24, 4) - 0.5), 0.1, 1.0))
    c = mix(c, (0.20, 0.16, 0.10), ramp(field(w, h, 12, 10, 4), 0.58, 0.8) * 0.7)
    put("stem", c)
    c = mix(flat(w, h, (0.50, 0.29, 0.13)), (0.30, 0.17, 0.09), ramp(field(w, h, 6, 8, 5), 0.35, 0.7))
    c = mix(c, (0.56, 0.55, 0.48), ramp(field(w, h, 9, 12, 5), 0.60, 0.74) * 0.85)                        # mould
    c = mix(c, (0.09, 0.08, 0.07), ramp(field(w, h, 14, 20, 4), 0.66, 0.78) * 0.9)
    put("rotten", c)

    # --- Straw
    def straws(w, h, n, spread, length, wide=(1, 3)):
        im = Image.new("RGB", (w * 2, h * 2), (62, 47, 26))
        d = ImageDraw.Draw(im)
        for k in range(n):
            f = 0.42 + 0.58 * (k / n) ** 0.7
            tone = np.array([[214, 184, 116], [196, 160, 92], [226, 204, 146], [176, 142, 84], [158, 134, 78]][rng.integers(5)]) * f * rng.uniform(0.85, 1.08)
            a = rng.normal(0, spread)
            l = rng.uniform(*length) * 2
            x, y = rng.random() * w * 2, rng.random() * h * 2
            dx, dy = np.cos(a) * l / 2, np.sin(a) * l / 2
            for ox in (-w * 2, 0, w * 2):
                d.line([(x - dx + ox, y - dy), (x + dx + ox, y + dy)], fill=tuple(int(min(255, v)) for v in tone), width=int(rng.integers(wide[0], wide[1] + 1)) * 2)
        return np.asarray(im.resize((w, h), Image.LANCZOS)) / 255.0

    put("hay", straws(1024, 512, 11000, 0.34, (22, 90)))
    e = straws(512, 512, 5000, 1.6, (5, 16), (2, 3))
    im = Image.fromarray((e * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(1500):                                                   # cut ends: little rings
        x, y, r = rng.random() * 512, rng.random() * 512, rng.uniform(1.5, 3.2)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(70, 52, 28), outline=(222, 194, 130))
    put("hay_end", np.asarray(im) / 255.0)

    # --- Cloth
    y, x = np.mgrid[0:512, 0:512]
    weave = 0.5 + 0.25 * np.sin(x * np.pi / 3.0) * np.sign(np.sin(y * np.pi / 6.0)) + 0.25 * np.sin(y * np.pi / 3.0)
    c = mix(flat(512, 512, (0.40, 0.31, 0.20)), (0.70, 0.58, 0.41), ramp(weave + (field(512, 512, 60, 60, 2) - 0.5) * 0.9, 0.1, 0.95))
    c = mix(c, (0.27, 0.20, 0.13), ramp(field(512, 512, 5, 5, 5), 0.5, 0.8) * 0.7)
    put("burlap", c)
    band = lambda t, a, b: ((t % 128 >= a) & (t % 128 < b)).astype(float)
    c = flat(512, 512, (0.46, 0.12, 0.10))
    c = mix(c, (0.13, 0.13, 0.19), band(x, 20, 62) * 0.62)
    c = mix(c, (0.13, 0.13, 0.19), band(y, 20, 62) * 0.62)
    c = mix(c, (0.72, 0.64, 0.50), np.maximum(band(x, 88, 93), band(y, 88, 93)) * 0.6)
    c = mix(c, (0.60, 0.50, 0.44), 0.10 + 0.32 * ramp(field(512, 512, 5, 5, 5), 0.35, 0.8))                   # years in the sun
    c *= (0.86 + 0.24 * field(512, 512, 160, 160, 2))[..., None]
    put("plaid", c)
    twill = 0.5 + 0.5 * np.sin((x + y) * np.pi / 2.5)
    c = mix(flat(512, 512, (0.16, 0.21, 0.31)), (0.40, 0.47, 0.56), twill * 0.35 + ramp(field(512, 512, 5, 4, 5), 0.35, 0.8) * 0.55)
    c = mix(c, (0.30, 0.24, 0.17), ramp(field(512, 512, 7, 7, 4), 0.62, 0.85) * 0.7)
    put("denim", c)

    # --- Corn, dried: veins the long way (v)
    vein = field(512, 512, 110, 3, 2)
    c = mix(flat(512, 512, (0.55, 0.44, 0.26)), (0.80, 0.70, 0.49), ramp(vein, 0.25, 0.75))
    c = mix(c, (0.38, 0.28, 0.17), ramp(field(512, 512, 14, 6, 5), 0.55, 0.8) * 0.75)
    c = mix(c, (0.88, 0.80, 0.62), (np.abs((np.arange(512) % 128) - 64) < 4)[None, :].repeat(512, 0) * 0.6)
    put("corn", c)

    colours = {
        "felt": (0.13, 0.11, 0.10), "wood": (0.42, 0.35, 0.27), "wax": (0.88, 0.84, 0.72), "twine": (0.62, 0.50, 0.32),
        "leaf_red": (0.52, 0.12, 0.06), "leaf_orange": (0.70, 0.32, 0.08), "leaf_yellow": (0.76, 0.56, 0.18), "leaf_brown": (0.40, 0.25, 0.13),
        "mum_rust": (0.60, 0.22, 0.09), "mum_yellow": (0.84, 0.64, 0.17), "mum_plum": (0.38, 0.15, 0.27), "mum_leaf": (0.23, 0.29, 0.14),
        "soot": (0.05, 0.045, 0.04), "straw": (0.78, 0.66, 0.42), "clay": (0.60, 0.33, 0.22), "stitch": (0.10, 0.08, 0.07)}
    for n, col in colours.items():
        c = flat(128, 128, col) * (0.78 + 0.44 * field(128, 128, 6 if n != "wood" else 24, 6 if n != "wood" else 2, 4))[..., None]
        put(n, c)

    out = Path(__file__).resolve().parents[2] / "game/assets/autumn/autumn.jpg"
    Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(out, quality=90, subsampling=0)
    print(out, out.stat().st_size // 1000, "kB")


if __name__ == "__main__":
    main()
