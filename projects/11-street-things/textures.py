"""One picture for the things people carry and work with: game/assets/things/things.jpg.

    python3 projects/11-street-things/textures.py

Drawn with noise, strokes and a font; no outside pictures. Where each surface
lies is in REGIONS, which build.py reads too (x0, y0, x1, y1 in pixels of 2048).
"""
from pathlib import Path

SIZE = 2048
REGIONS = {
    "news_front": (0, 0, 640, 896), "news_inside": (640, 0, 1280, 896), "carton": (1280, 0, 1792, 512), "label": (1792, 0, 2048, 192),
    "cup": (1792, 192, 2048, 448), "leather": (1280, 512, 1792, 896), "shopbag": (1792, 448, 2048, 896),
    "canopy": (0, 896, 512, 1408), "drum": (512, 896, 1536, 1408), "panel": (1536, 896, 2048, 1408),
    "bread": (0, 1408, 512, 1664), "handle": (512, 1408, 1024, 1536), "straw": (512, 1536, 1024, 1664), "cone": (1024, 1408, 1536, 1664), "clip": (1536, 1408, 1792, 1664),
    "cabinet": (1792, 1408, 2048, 1664),
}
PLAIN = ["black", "rubber", "steel", "chrome", "red", "yellow", "white", "ash", "coal", "wood", "copper", "wire_red", "wire_blue", "lid", "glass", "ember",
         "paper", "filter", "brass", "grey", "orange", "green", "tape", "dough"]
for _i, _n in enumerate(PLAIN):
    REGIONS[_n] = (_i % 16 * 128, 1664 + _i // 16 * 128, _i % 16 * 128 + 128, 1792 + _i // 16 * 128)


def main():
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    rng = np.random.default_rng(5)
    fonts = "/usr/share/fonts/truetype/"

    def font(name, size):
        for f in (name, fonts + "dejavu/" + name, fonts + "liberation/" + name, "DejaVuSerif-Bold.ttf"):
            try:
                return ImageFont.truetype(f, size)
            except OSError:
                pass
        raise SystemExit(f"font {name} is missing")

    def field(w, h, cx, cy, octaves=4):
        """Smooth noise about 0.5, the same at the left and right edges."""
        out = np.zeros((h, w))
        amp = total = 1.0
        for o in range(octaves):
            nx, ny = max(1, int(cx * 2 ** o)), max(1, int(cy * 2 ** o))
            if nx > w or ny > h:
                break
            g = rng.random((ny + 3, nx))
            x, y = np.arange(w) / w * nx, np.arange(h) / h * ny
            i, j = x.astype(int), y.astype(int)
            fx, fy = x - i, y - j
            fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
            at = lambda di, dj: g[j + dj][:, (i + di) % nx]
            out += amp * ((at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) + (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy - 0.5)
            total += amp
            amp *= 0.55
        return out / total * 2.2 + 0.5

    sheet = Image.new("RGB", (SIZE, SIZE))
    box = lambda n: (REGIONS[n][2] - REGIONS[n][0], REGIONS[n][3] - REGIONS[n][1])

    def put(name, image):
        if not isinstance(image, Image.Image):
            image = Image.fromarray((np.clip(image, 0, 1) * 255).astype(np.uint8))
        assert image.size == box(name), (name, image.size)
        sheet.paste(image.convert("RGB"), REGIONS[name][:2])

    def plain(name, colour, grain=0.06, cx=4, cy=4, streak=0.0):
        w, h = box(name)
        c = np.tile(np.asarray(colour, float), (h, w, 1))
        c *= (1 + (field(w, h, cx, cy, 5) - 0.5) * grain * 2)[..., None]
        if streak:
            c *= (1 + (field(w, h, 3, 40, 3) - 0.5) * streak)[..., None]
        return c

    def dirty(c, much, colour=(0.10, 0.08, 0.06), cx=5):
        h, w = c.shape[:2]
        t = np.clip((field(w, h, cx, cx, 5) - 0.55) * 4, 0, 1)[..., None] * much
        return c * (1 - t) + np.asarray(colour) * t

    # --- The paper. Four sheets of nothing, set like news.
    def page(front):
        w, h = box("news_front")
        im = Image.fromarray((np.clip(plain("news_front", (0.76, 0.73, 0.65), 0.05), 0, 1) * 255).astype(np.uint8))
        d = ImageDraw.Draw(im)
        ink = (44, 42, 42)
        top = 24
        if front:
            d.text((w / 2, 52), "The Ridge Courier", font=font("DejaVuSerif-Bold.ttf", 50), fill=ink, anchor="mm")
            d.line((24, 88, w - 24, 88), fill=ink, width=2)
            d.text((28, 99), "CHERNOBYL AND THE VALLEY", font=font("DejaVuSerif.ttf", 11), fill=ink, anchor="lm")
            d.text((w - 28, 99), "FRIDAY, NOVEMBER 13, 1998   35c", font=font("DejaVuSerif.ttf", 11), fill=ink, anchor="rm")
            d.line((24, 110, w - 24, 110), fill=ink, width=2)
            for i, line in enumerate(["WHAT HAPPENS TO THE MILL?", "Town meeting ends without an answer"]):
                d.text((w / 2, 146 + i * 38), line, font=font("DejaVuSerif-Bold.ttf", 34 if i == 0 else 19), fill=ink, anchor="mm")
            top = 212
            # the mill from the road, in dots
            pw, ph = 392, 250
            sky = np.linspace(0.62, 0.80, ph)[:, None] * np.ones((1, pw)) + (field(pw, ph, 3, 3) - 0.5) * 0.12
            pic = Image.fromarray((np.clip(sky, 0, 1) * 255).astype(np.uint8))
            p = ImageDraw.Draw(pic)
            p.polygon([(0, 190), (90, 176), (250, 184), (pw, 168), (pw, ph), (0, ph)], fill=64)
            for k in range(7):
                p.polygon([(30 + k * 30, 170), (30 + k * 30, 132), (60 + k * 30, 150), (60 + k * 30, 170)], fill=70)
            p.rectangle((30, 150, 240, 196), fill=80)
            p.rectangle((240, 96, 340, 200), fill=58)
            for a in range(8):
                for b in range(4):
                    p.rectangle((248 + a * 11, 106 + b * 22, 254 + a * 11, 118 + b * 22), fill=104 if (a * 7 + b * 3) % 5 else 170)
            p.polygon([(352, 40), (364, 40), (369, 200), (347, 200)], fill=50)
            pic = np.asarray(pic.filter(ImageFilter.GaussianBlur(1.2)), float) / 255
            y, x = np.mgrid[0:ph, 0:pw]
            dots = 0.5 + 0.5 * np.cos((x + y) * 1.4) * np.cos((x - y) * 1.4)
            half = np.where(pic > dots * 0.8 + 0.08, 0.78, 0.24)
            im.paste(Image.fromarray((np.stack([half * 0.98, half * 0.95, half * 0.86], -1) * 255).astype(np.uint8)), (28, top))
            d.text((28, top + ph + 10), "The Chernobyl mill on Tuesday. Staff photo.", font=font("DejaVuSerif.ttf", 11), fill=ink, anchor="lm")
        n = 4
        wide = (w - 48 - (n - 1) * 14) / n
        for c in range(n):
            x = 24 + c * (wide + 14)
            y = top + (278 if front and c < 3 else 0)
            while y < h - 30:
                if rng.random() < 0.055 and y < h - 110:
                    for k in range(rng.integers(1, 3)):
                        d.rectangle((x, y + 4, x + wide * rng.uniform(0.6, 1.0), y + 11), fill=(52, 50, 50))
                        y += 15
                    y += 5
                last = rng.random() < 0.13
                d.line((x + (8 if rng.random() < 0.1 else 0), y, x + wide * (rng.uniform(0.3, 0.8) if last else 1.0), y), fill=(112, 108, 102), width=2)
                y += 5.4 + (3 if last else 0)
            if c:
                d.line((x - 7, top + (278 if front and c < 3 else 0), x - 7, h - 24), fill=(150, 146, 138), width=1)
        if not front:
            for x0, y0, x1, y1, t in ((330, 560, w - 24, h - 24, "HARVEST\nSUPPER\nSat. 5 pm\nCommunity Hall"), (24, 40, 310, 240, "RIDGE GAS\n& GROCERY\nThank you,\nChernobyl")):
                d.rectangle((x0, y0, x1, y1), fill=(196, 189, 170), outline=ink, width=3)
                d.multiline_text(((x0 + x1) / 2, (y0 + y1) / 2), t, font=font("DejaVuSerif-Bold.ttf", 27), fill=ink, anchor="mm", align="center", spacing=8)
        a = np.asarray(im, float) / 255
        crease = np.exp(-((np.arange(h) - h / 2) / 5) ** 2)[:, None, None] * 0.12
        return a * (1 - crease) * (1 + (field(w, h, 3, 3)[..., None] - 0.5) * 0.10)

    put("news_front", page(True))
    put("news_inside", page(False))

    # --- Packing
    w, h = box("carton")
    c = plain("carton", (0.56, 0.42, 0.27), 0.06, 3, 3)
    c *= (1 + 0.025 * np.sin(np.arange(w) / 3.1))[None, :, None]
    c = dirty(c, 0.25, (0.30, 0.22, 0.14))
    c[:, 226:286] = c[:, 226:286] * 0.35 + np.array([0.62, 0.52, 0.36]) * 0.65 * (1 + (field(60, h, 2, 9)[..., None] - 0.5) * 0.12)
    put("carton", c)
    w, h = box("label")
    im = Image.new("RGB", (w, h), (226, 223, 212))
    d = ImageDraw.Draw(im)
    d.rectangle((4, 4, w - 5, h - 5), outline=(40, 40, 40), width=2)
    d.text((14, 24), "TO:", font=font("DejaVuSans-Bold.ttf", 15), fill=(30, 30, 30), anchor="lm")
    d.multiline_text((52, 48), "14 ASHGROVE ST\nCHERNOBYL", font=font("DejaVuSansMono-Bold.ttf", 18), fill=(34, 34, 40), anchor="lm", spacing=5)
    x = 14
    while x < w - 20:
        t = int(rng.integers(1, 5))
        d.rectangle((x, 92, x + t - 1, 152), fill=(24, 24, 24))
        x += t + int(rng.integers(1, 5))
    d.text((w / 2, 170), "FRAGILE", font=font("DejaVuSans-Bold.ttf", 19), fill=(170, 36, 30), anchor="mm")
    put("label", im)
    w, h = box("cup")
    c = plain("cup", (0.83, 0.81, 0.76), 0.03)
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for y in (34, 206):
        d.rectangle((0, y, w, y + 5), fill=(36, 62, 96))
        for k in range(16):
            d.polygon([(k * 16, y + 9), (k * 16 + 8, y + 9), (k * 16 + 8, y + 17), (k * 16, y + 17)], fill=(36, 62, 96))
    for k in range(2):
        d.multiline_text((64 + k * 128, 118), "MARKET\nBAKERY", font=font("DejaVuSerif-Bold.ttf", 22), fill=(36, 62, 96), anchor="mm", align="center", spacing=5)
        d.text((64 + k * 128, 168), "since 1931", font=font("DejaVuSerif.ttf", 13), fill=(36, 62, 96), anchor="mm")
    put("cup", im)
    w, h = box("leather")
    c = plain("leather", (0.27, 0.155, 0.085), 0.16, 6, 6)
    c *= (0.93 + 0.14 * field(w, h, 60, 50, 2))[..., None]
    edge = np.minimum.reduce([np.arange(w)[None, :] * np.ones((h, 1)), (w - 1 - np.arange(w))[None, :] * np.ones((h, 1)), np.arange(h)[:, None] * np.ones((1, w)), (h - 1 - np.arange(h))[:, None] * np.ones((1, w))])
    c = c * (1 - 0.35 * np.exp(-edge / 9)[..., None]) + np.array([0.20, 0.13, 0.08]) * np.exp(-edge / 9)[..., None] * 0.6
    seam = (np.abs(edge - 20) < 1.4) & ((np.add.outer(np.arange(h), np.arange(w)) // 5) % 2 == 0)
    c[seam] = (0.62, 0.50, 0.34)
    put("leather", dirty(c, 0.3, (0.40, 0.28, 0.18)))
    w, h = box("shopbag")
    c = plain("shopbag", (0.80, 0.80, 0.78), 0.05)
    folds = field(w, h, 9, 2, 4)
    c *= (0.86 + 0.28 * folds)[..., None]
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for i in range(4):
        d.text((w / 2, 190 + i * 40), "THANK YOU", font=font("DejaVuSans-Bold.ttf", 30), fill=(176, 40, 36), anchor="mm")
    put("shopbag", im)

    # --- Cloth of the umbrella: one gore, rim at the bottom
    w, h = box("canopy")
    c = np.ones((h, w, 3)) * 0.62                     # tinted in the game
    weave = 0.96 + 0.04 * ((np.add.outer(np.arange(h), np.arange(w)) % 3) == 0)
    c *= weave[..., None] * (0.92 + 0.16 * field(w, h, 5, 3))[..., None]
    c *= (1 - 0.28 * np.exp(-np.minimum(np.arange(w), w - 1 - np.arange(w)) / 7.0))[None, :, None]
    c[-14:] *= 0.82
    put("canopy", c)

    # --- A drum that has had many fires in it. v 0 is the rim.
    w, h = box("drum")
    v = np.linspace(0, 1, h)[:, None]
    n, m = field(w, h, 7, 4, 6), field(w, h, 26, 12, 4)
    paint, rust, burnt, bare = (np.array(x) for x in ((0.10, 0.17, 0.25), (0.33, 0.145, 0.06), (0.055, 0.047, 0.043), (0.42, 0.24, 0.13)))
    c = np.tile(paint, (h, w, 1)) * (0.85 + 0.3 * m)[..., None]
    t = np.clip((n - 0.42 + (0.55 - v) * 1.1) * 5, 0, 1)[..., None]
    c = c * (1 - t) + rust * (0.6 + 0.8 * m)[..., None] * t
    t = np.clip((n * 0.5 + 0.62 - v * 2.0) * 3.4, 0, 1)[..., None]
    c = c * (1 - t) + burnt * (0.7 + 0.6 * m)[..., None] * t
    t = np.clip((field(w, h, 40, 5, 3) - 0.72) * 6, 0, 1)[..., None] * np.clip(1 - np.abs(v - 0.45) * 3, 0, 1)[..., None]
    put("drum", c * (1 - t) + bare * t)

    # --- Inside the box on the pole
    w, h = box("panel")
    c = dirty(plain("panel", (0.34, 0.35, 0.35), 0.08), 0.5)
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for col in (0, 1):
        for row in range(6):
            x, y = 130 + col * 140, 90 + row * 52
            d.rectangle((x, y, x + 112, y + 42), fill=(26, 26, 28), outline=(70, 70, 70), width=2)
            on = (row + col) % 3
            d.rectangle((x + 40, y + 10, x + 72, y + 32), fill=(14, 14, 14))
            d.rectangle((x + (42 if on else 56), y + 12, x + (56 if on else 70), y + 30), fill=(104, 104, 106))
            d.text((x + 14, y + 21), str(20 if row % 2 else 40), font=font("DejaVuSans-Bold.ttf", 13), fill=(190, 190, 186), anchor="mm")
    d.rectangle((190, 24, 320, 64), fill=(206, 170, 40))
    d.text((255, 44), "DANGER", font=font("DejaVuSans-Bold.ttf", 24), fill=(20, 18, 16), anchor="mm")
    d.rectangle((60, 430, 450, 470), fill=(120, 84, 48))
    for k in range(14):
        d.ellipse((74 + k * 27, 440, 92 + k * 27, 458), fill=(176, 150, 96), outline=(60, 44, 26))
    put("panel", im)

    # --- Bread
    w, h = box("bread")
    n = field(w, h, 5, 3, 5)
    u = np.linspace(0, 1, h)[:, None]
    crust = np.array([0.52, 0.27, 0.095]) * (0.62 + 0.76 * n)[..., None]
    pale = np.array([0.80, 0.60, 0.34])
    t = np.clip(np.abs(((np.arange(w)[None, :] / w * 5 + u * 0.5) % 1) - 0.5) * -9 + 1.2, 0, 1)[..., None] * np.clip(1.2 - np.abs(u - 0.3) * 4, 0, 1)[..., None]
    c = crust * (1 - t) + pale * (0.8 + 0.4 * n)[..., None] * t
    t = np.clip((u - 0.72) * 6, 0, 1)[..., None]
    c = c * (1 - t) + np.array([0.62, 0.42, 0.22]) * t
    flour = np.clip((field(w, h, 30, 16, 3) - 0.60) * 5, 0, 0.6)[..., None] * np.clip(1.1 - u * 2, 0, 1)[..., None]
    put("bread", c * (1 - flour) + np.array([0.88, 0.84, 0.76]) * flour)

    # --- Wood, straw, a cone, a sheet on a clipboard
    w, h = box("handle")
    grain = field(w, h, 2, 26, 4) * 0.6 + field(w, h, 5, 60, 2) * 0.4
    c = np.array([0.47, 0.335, 0.20]) * (0.72 + 0.56 * grain)[..., None]
    put("handle", dirty(c, 0.45, (0.20, 0.15, 0.10), 4))
    w, h = box("straw")
    c = np.array([0.62, 0.48, 0.24]) * (0.45 + 1.1 * field(w, h, 90, 2, 2))[..., None]
    c *= np.linspace(1.05, 0.72, h)[:, None, None]
    put("straw", c)
    w, h = box("cone")
    c = plain("cone", (0.80, 0.20, 0.045), 0.08)
    c[int(h * 0.30):int(h * 0.52)] = np.array([0.80, 0.80, 0.77]) * (0.9 + 0.2 * field(w, int(h * 0.52) - int(h * 0.30), 20, 4))[..., None]
    c[int(h * 0.62):int(h * 0.72)] = np.array([0.80, 0.80, 0.77]) * (0.9 + 0.2 * field(w, int(h * 0.72) - int(h * 0.62), 20, 4))[..., None]
    put("cone", dirty(c, 0.55, (0.16, 0.11, 0.08), 7))
    w, h = box("clip")
    im = Image.new("RGB", (w, h), (214, 211, 200))
    d = ImageDraw.Draw(im)
    d.text((14, 20), "VALLEY LIGHT & POWER   WORK ORDER", font=font("DejaVuSans-Bold.ttf", 10), fill=(40, 50, 90), anchor="lm")
    for k in range(13):
        y = 44 + k * 16
        d.line((14, y, w - 14, y), fill=(150, 160, 186), width=1)
        if k < 9:
            x = 18
            while x < w * rng.uniform(0.5, 0.92):
                step = rng.uniform(5, 16)
                d.line((x, y - rng.uniform(2, 9), x + step * 0.8, y - rng.uniform(2, 9)), fill=(34, 38, 70), width=1)
                x += step
    put("clip", im)
    c = dirty(plain("cabinet", (0.40, 0.42, 0.42), 0.07), 0.6, (0.26, 0.17, 0.10), 6)
    put("cabinet", c)

    for name, colour, grain in (("black", (0.045, 0.045, 0.048), 0.2), ("rubber", (0.075, 0.072, 0.07), 0.25), ("steel", (0.44, 0.45, 0.46), 0.12), ("chrome", (0.66, 0.67, 0.68), 0.05),
                                ("red", (0.44, 0.055, 0.04), 0.15), ("yellow", (0.78, 0.56, 0.06), 0.10), ("white", (0.82, 0.81, 0.78), 0.05), ("ash", (0.42, 0.40, 0.38), 0.5),
                                ("coal", (0.055, 0.048, 0.045), 0.7), ("wood", (0.40, 0.27, 0.15), 0.3), ("copper", (0.55, 0.27, 0.12), 0.2), ("wire_red", (0.52, 0.06, 0.05), 0.05),
                                ("wire_blue", (0.07, 0.14, 0.36), 0.05), ("lid", (0.80, 0.79, 0.77), 0.03), ("glass", (0.90, 0.92, 0.94), 0.02), ("ember", (0.95, 0.42, 0.10), 0.4),
                                ("paper", (0.86, 0.85, 0.82), 0.03), ("filter", (0.72, 0.46, 0.22), 0.15), ("brass", (0.62, 0.48, 0.22), 0.15), ("grey", (0.33, 0.34, 0.35), 0.1),
                                ("orange", (0.78, 0.24, 0.05), 0.08), ("green", (0.09, 0.20, 0.13), 0.12), ("tape", (0.12, 0.12, 0.13), 0.1), ("dough", (0.74, 0.60, 0.40), 0.1)):
        put(name, plain(name, colour, grain))
    out = Path(__file__).resolve().parents[2] / "game/assets/things/things.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out, quality=91)
    print(out, out.stat().st_size // 1000, "kB")


if __name__ == "__main__":
    main()
