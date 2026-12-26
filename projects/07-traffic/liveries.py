"""The lettering on the working cars of the town: one picture with clear ground.

    python3 projects/07-traffic/liveries.py      # -> game/assets/cars/liveries.png

Everything is drawn here; the names are the town's own. The paint has faded a
little and has scratches through it.
"""
import math
import random
from pathlib import Path

SIZE = 1024
# x, y, width, height from the top left
REGIONS = {
    "shield": (0, 0, 256, 256), "police": (256, 0, 512, 112), "police_white": (256, 112, 512, 112), "dial": (768, 0, 256, 64), "unit": (768, 64, 128, 128), "stop": (896, 64, 128, 128),
    "electric": (0, 256, 640, 160), "electric_no": (640, 256, 128, 80), "bakery": (0, 416, 512, 192), "tow": (512, 416, 512, 160),
    "schools": (0, 608, 1024, 64), "school_bus": (0, 672, 512, 96), "flash": (512, 672, 512, 64), "emergency": (512, 736, 256, 32), "bus_no": (768, 576, 96, 32),
    "mills": (0, 768, 1024, 64), "four": (0, 832, 512, 64), "gauges": (512, 768 + 64, 256, 128), "crest": (768, 832, 160, 160), "tow_no": (640, 336, 128, 80),
}


def uv(key, u, v):
    """Place (u to the right, v up, 0..1) in a region -> texture coordinates."""
    x, y, w, h = REGIONS[key]
    return ((x + 1 + u * (w - 2)) / SIZE, 1 - (y + 1 + (1 - v) * (h - 2)) / SIZE)


def main():
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
    import numpy as np
    fonts = Path("/usr/share/fonts")

    def font(name, size):
        return ImageFont.truetype(str(next(fonts.rglob(name))), size)
    bold, serif, plain = "Carlito-Bold.ttf", "Caladea-Bold.ttf", "Carlito-Regular.ttf"
    slant = "Carlito-BoldItalic.ttf"
    art = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

    def text(key, lines, colour, back=None):
        """Lines of (text, font, height, y from the top 0..1, wide), drawn as wide as asked."""
        x, y, w, h = REGIONS[key]
        tile = Image.new("RGBA", (w * 2, h * 2), back or (*colour[:3], 0))
        d = ImageDraw.Draw(tile)
        for words, name, tall, at, wide in lines:
            f = font(name, 200)
            box = f.getbbox(words)
            im = Image.new("L", (box[2] - box[0] + 8, box[3] - box[1] + 8), 0)
            ImageDraw.Draw(im).text((4 - box[0], 4 - box[1]), words, font=f, fill=255)
            tw = int(min(wide * w * 2, w * 2 - 4))
            th = int(tall * h * 2)
            im = im.resize((tw, th), Image.LANCZOS)
            d.bitmap(((w * 2 - tw) // 2, int(at * h * 2 - th / 2)), im, fill=(*colour, 255))
        art.paste(tile.resize((w, h), Image.LANCZOS), (x, y))

    def star(d, c, r, n, inner, fill, turn=-math.pi / 2):
        d.polygon([(c[0] + (r if k % 2 == 0 else r * inner) * math.cos(turn + k * math.pi / n), c[1] + (r if k % 2 == 0 else r * inner) * math.sin(turn + k * math.pi / n)) for k in range(2 * n)], fill=fill)

    # the police shield: a seven-pointed star with the town's name round it
    big = Image.new("RGBA", (1024, 1024), (20, 30, 60, 0))
    d = ImageDraw.Draw(big)
    star(d, (512, 512), 500, 7, 0.72, (24, 34, 70, 255))
    star(d, (512, 512), 476, 7, 0.72, (206, 170, 84, 255))
    star(d, (512, 512), 452, 7, 0.72, (30, 44, 92, 255))
    d.ellipse((222, 222, 802, 802), fill=(206, 170, 84, 255))
    d.ellipse((236, 236, 788, 788), fill=(30, 44, 92, 255))
    d.ellipse((352, 352, 672, 672), fill=(206, 170, 84, 255))
    d.ellipse((362, 362, 662, 662), fill=(226, 222, 206, 255))
    star(d, (512, 512), 128, 5, 0.42, (150, 32, 30, 255))
    f = font(bold, 92)
    for words, start, sense, r in (("CHERNOBYL", -90, 1, 221), ("POLICE", 90, -1, 221)):
        step = 17.5 if sense > 0 else 19
        for i, ch in enumerate(words):
            a = math.radians(start + sense * (i - (len(words) - 1) / 2) * step)
            g = Image.new("L", (140, 140), 0)
            ImageDraw.Draw(g).text((70, 70), ch, font=f, fill=255, anchor="mm")
            g = g.rotate(-math.degrees(a) - 90 if sense > 0 else -math.degrees(a) + 90, resample=Image.BICUBIC)
            d.bitmap((int(512 + r * math.cos(a)) - 70, int(512 + r * math.sin(a)) - 70), g, fill=(236, 226, 198, 255))
    art.paste(big.resize((256, 256), Image.LANCZOS), REGIONS["shield"][:2])

    text("police", [("POLICE", slant, 0.80, 0.5, 0.97)], (16, 22, 44))
    text("police_white", [("POLICE", slant, 0.80, 0.5, 0.97)], (226, 226, 222))
    text("dial", [("EMERGENCY  DIAL 911", slant, 0.52, 0.5, 0.95)], (16, 22, 44))
    text("unit", [("3", bold, 0.80, 0.5, 0.55)], (226, 226, 222))
    x, y, w, h = REGIONS["electric"]                         # a bolt through a ring, and the name beside it
    REGIONS["beside"] = (x + 112, y, w - 112, h)
    text("beside", [("RIDGE COUNTY", bold, 0.30, 0.24, 0.80), ("ELECTRIC COOPERATIVE", bold, 0.26, 0.60, 0.97), ("Owned by those it serves", "Carlito-Italic.ttf", 0.15, 0.88, 0.52)], (18, 62, 48))
    big = Image.new("RGBA", (440, 440), (18, 62, 48, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((30, 30, 410, 410), outline=(18, 62, 48, 255), width=34)
    d.polygon([(252, 60), (128, 244), (206, 244), (178, 384), (316, 186), (232, 186)], fill=(196, 122, 20, 255))
    logo = big.resize((92, 92), Image.LANCZOS)
    art.paste(logo, (x + 4, y + 16))
    text("electric_no", [("E-14", bold, 0.56, 0.5, 0.8)], (18, 62, 48))
    text("tow_no", [("2", bold, 0.8, 0.5, 0.36)], (232, 206, 120))
    text("bakery", [("Marsh's", "FreeSerifBoldItalic.ttf", 0.46, 0.27, 0.70), ("BAKERY", serif, 0.24, 0.66, 0.66), ("bread every morning since 1951", "Caladea-Italic.ttf", 0.13, 0.90, 0.72)], (112, 34, 28))
    text("tow", [("ORCHARD MOTOR", serif, 0.40, 0.27, 0.94), ("24 HR TOWING  ·  555-0131", bold, 0.24, 0.64, 0.86), ("Chernobyl", "Caladea-Italic.ttf", 0.16, 0.89, 0.26)], (232, 206, 120))
    text("schools", [("CHERNOBYL CONSOLIDATED SCHOOLS", bold, 0.74, 0.5, 0.96)], (14, 13, 12))
    text("school_bus", [("SCHOOL BUS", bold, 0.80, 0.5, 0.95)], (14, 13, 12))
    text("flash", [("STOP WHEN RED LIGHTS FLASH", bold, 0.62, 0.5, 0.95)], (14, 13, 12))
    text("emergency", [("EMERGENCY DOOR", bold, 0.66, 0.5, 0.94)], (150, 20, 16))
    text("bus_no", [("12", bold, 0.86, 0.5, 0.42)], (14, 13, 12))
    text("mills", [("CHERNOBYL MILLS", serif, 0.76, 0.5, 0.62)], (208, 188, 128))
    # the roll in the window over the driver
    x, y, w, h = REGIONS["four"]
    text("four", [("4  MILL ROAD", bold, 0.70, 0.5, 0.80)], (232, 226, 196), (10, 10, 11, 255))
    # the mill's crest: a sheep's fleece hung from a band, in a ring
    big = Image.new("RGBA", (640, 640), (208, 188, 128, 0))
    d = ImageDraw.Draw(big)
    gold = (208, 188, 128, 255)
    d.ellipse((20, 20, 620, 620), outline=gold, width=22)
    d.ellipse((58, 58, 582, 582), outline=gold, width=7)
    d.ellipse((170, 236, 450, 420), fill=gold)
    d.ellipse((420, 214, 500, 296), fill=gold)
    for k in (206, 262, 352, 404):
        d.rectangle((k, 396, k + 20, 486), fill=gold)
    d.arc((236, 120, 404, 300), 180, 360, fill=gold, width=14)
    art.paste(big.resize((160, 160), Image.LANCZOS), REGIONS["crest"][:2])
    # the stop sign on its arm
    big = Image.new("RGBA", (512, 512), (150, 20, 16, 0))
    d = ImageDraw.Draw(big)
    for r, c in ((252, (222, 220, 212, 255)), (232, (156, 20, 18, 255))):
        d.polygon([(256 + r * math.cos(math.pi / 8 + k * math.pi / 4), 256 + r * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)], fill=c)
    d.text((256, 262), "STOP", font=font(bold, 188), fill=(226, 224, 216, 255), anchor="mm")
    art.paste(big.resize((128, 128), Image.LANCZOS), REGIONS["stop"][:2])
    # dials: speed on the left, fuel and heat on the right
    x, y, w, h = REGIONS["gauges"]
    big = Image.new("RGBA", (1024, 512), (9, 9, 10, 255))
    d = ImageDraw.Draw(big)
    ink = (226, 222, 204, 255)

    def dial(c, r, a0, a1, marks, labels, size, thick=9):
        for i in range(marks + 1):
            a = math.radians(a0 + (a1 - a0) * i / marks)
            long = i % 2 == 0
            q = r - (40 if long else 22)
            d.line((c[0] + r * math.cos(a), c[1] - r * math.sin(a), c[0] + q * math.cos(a), c[1] - q * math.sin(a)), fill=ink, width=thick if long else thick // 2)
            if long and labels:
                k = r - 78
                d.text((c[0] + k * math.cos(a), c[1] - k * math.sin(a)), labels[i // 2], font=font(bold, size), fill=ink, anchor="mm")
    dial((300, 290), 236, 220, -40, 16, [str(v) for v in range(0, 90, 10)], 50)
    d.text((300, 395), "MPH", font=font(plain, 40), fill=ink, anchor="mm")
    d.rectangle((216, 428, 384, 472), fill=(28, 28, 27, 255), outline=(70, 70, 66, 255))
    d.text((300, 450), "094 216", font=font("DejaVuSansMono.ttf", 34), fill=ink, anchor="mm")
    dial((790, 150), 120, 160, 20, 4, ["E", "", "F"], 48)
    dial((790, 390), 120, 160, 20, 4, ["C", "", "H"], 48)
    art.paste(big.resize((w, h), Image.LANCZOS), (x, y))

    # age: scratches and thin places in the letters, not in the dials
    rng = random.Random(7)
    keep = art.crop((x, y, x + w, y + h))
    a = np.asarray(art).astype(np.float32)
    noise = Image.effect_noise((SIZE // 4, SIZE // 4), 90).resize((SIZE, SIZE), Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.2))
    n = np.asarray(noise).astype(np.float32) / 255
    fade = np.clip(1.25 - 1.1 * np.clip(n - 0.62, 0, 1) * 4, 0.25, 1)
    scratches = Image.new("L", (SIZE, SIZE), 255)
    ds = ImageDraw.Draw(scratches)
    for _ in range(420):
        px, py, ln, an = rng.random() * SIZE, rng.random() * SIZE, rng.uniform(6, 46), rng.gauss(0.1, 0.35)
        ds.line((px, py, px + ln * math.cos(an), py + ln * math.sin(an)), fill=rng.randint(60, 190), width=1)
    old = np.full((SIZE, SIZE, 1), 0.35, np.float32)          # the bus has stood longer than the others have driven
    for key in ("schools", "school_bus", "flash", "emergency", "mills", "crest", "tow"):
        rx, ry, rw, rh = REGIONS[key]
        old[ry:ry + rh, rx:rx + rw] = 0.8
    worn = fade * np.asarray(scratches).astype(np.float32) / 255
    a[..., 3] *= 1 - (1 - worn) * old[..., 0]
    art = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    art.paste(keep, (x, y))
    out = Path(__file__).resolve().parents[2] / "game/assets/cars/liveries.png"
    art.save(out, optimize=True)
    print("wrote", out, out.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
