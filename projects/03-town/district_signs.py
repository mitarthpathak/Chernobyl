"""Original enamel signs and painted fascia boards for the West End.

Run once with Pillow, numpy and the system DejaVu fonts, as for detail_maps.py.
The image goes into source control so rebuilding the town needs no host fonts.
"""

from pathlib import Path

CREAM = (217, 204, 164)
FERN = (43, 66, 60)
UMBER = (95, 42, 32)
INDIGO = (39, 59, 69)
COPPER = (174, 109, 54)
CHARCOAL = (48, 45, 39)

# name, background, ink, main lettering, second line and type
SIGNS = [
    ("school", (167, 153, 128), CHARCOAL, "ASHGROVE  SCHOOL", "1 9 2 3", "serif"),
    ("grocer", FERN, CREAM, "VOLGA  GROCERY", "П Р О Д У К Т Ы", "serif"),
    ("bakery", UMBER, CREAM, "BAKERY", "ХЛЕБ   ·   КОФЕ", "serif"),
    ("shoes", CREAM, INDIGO, "SHOE REPAIR", "KEYS  CUT", "plain"),
    ("fruit", (189, 152, 91), UMBER, "APPLES    39¢  lb", "", "serif"),
    ("repair", INDIGO, CREAM, "ORCHARD  MOTOR", "SERVICE    /    PARTS", "plain"),
    ("freight", UMBER, CREAM, "CHERNOBYL  MILLS", "FREIGHT     •     TRACK  2", "plain"),
    ("works", (194, 155, 70), CHARCOAL, "MILL   STEPS", "PEDESTRIANS", "plain"),
    ("garden", FERN, CREAM, "GARDEN  LN", "", "plain"),
    ("ashgrove", FERN, CREAM, "ASHGROVE", "", "plain"),
    ("orchard", FERN, CREAM, "ORCHARD  RD", "", "plain"),
    ("school_st", FERN, CREAM, "SCHOOL  ST", "", "plain"),
    ("rail", (196, 150, 62), CHARCOAL, "KEEP  CLEAR", "", "plain"),
    ("milk", (190, 194, 175), INDIGO, "МОЛОКО", "M I L K", "serif"),
    ("plots", (102, 74, 51), CREAM, "GARDEN  CLUB", "P L O T S    1 – 8", "serif"),
    ("bridge", CHARCOAL, CREAM, "LOW  CLEARANCE", "14 FT   6 IN", "plain"),
]


SIGN_INDEX = {item[0]: i for i, item in enumerate(SIGNS)}


def label(draw, y, text, px, colour, serif):
    from PIL import ImageFont

    name = "DejaVuSerif-Bold.ttf" if serif else "DejaVuSans-Bold.ttf"
    font = ImageFont.truetype(name, px)
    while draw.textlength(text, font=font) > 442:
        font = ImageFont.truetype(name, font.size - 1)
    draw.text((256, y), text, font=font, fill=colour, anchor="mm")


def make_board(value, rng):
    from PIL import Image, ImageDraw

    key, background, ink, title, subtitle, style = value
    tile = Image.new("RGB", (512, 128), background)
    draw = ImageDraw.Draw(tile)
    if key != "school":
        draw.rounded_rectangle((10, 9, 501, 118), radius=12, outline=ink, width=3)
    else:
        for h in (14, 114):
            draw.line((22, h, 490, h), fill=ink, width=2)
    if subtitle:
        label(draw, 43, title, 57, ink, style == "serif")
        label(draw, 88, subtitle, 26, ink, False)
        if key in ("grocer", "bakery", "school", "milk"):
            for x in (66, 376):
                draw.line((x, 88, x + 70, 88), fill=ink, width=2)
    else:
        label(draw, 62, title, 64, ink, style == "serif")
    for x in (22, 490):
        for y in (22, 106):
            if key == "school":
                continue
            d = rng.uniform(8, 36)
            draw.polygon(((x - 3, y), (x + 2, y), (x - 1, min(127, y + d))), fill=COPPER)
            draw.ellipse((x - 4, y - 4, x + 4, y + 4), fill=CHARCOAL)
            draw.ellipse((x - 3, y - 4, x + 2, y + 1), fill=(148, 137, 110))
    # Chipped edges and fine diagonal scratches. Leave the wording legible at a distance.
    for _ in range(1540):
        x = rng.integers(5, 506)
        y = rng.integers(5, 122)
        edge = min(x, 512 - x, y, 128 - y)
        length = rng.integers(3, 12) if edge < 13 else rng.integers(1, 3)
        draw.line((x, y, x + length, y - 1), fill=(120, 105, 76) if rng.random() < 0.3 else background)
    return tile


def main():
    import numpy as np
    from PIL import Image

    sheet = Image.new("RGB", (1024, 1024))
    rng = np.random.default_rng(75)
    for i, value in enumerate(SIGNS):
        sheet.paste(make_board(value, rng), (512 * (i % 2), 128 * (i // 2)))
    cloud = rng.uniform(52, 207, (46, 36)).astype(np.uint8)
    shade = Image.fromarray(cloud).resize(sheet.size, Image.Resampling.BICUBIC)
    light = 0.72 + np.asarray(shade) / 590 + rng.normal(0, 0.044, sheet.size)
    toned = (np.asarray(sheet) * light[:, :, None]).clip(0, 255).astype(np.uint8)
    Image.fromarray(toned).save(Path(__file__).parent / "textures/decals/district_enamel.png")


if __name__ == "__main__":
    main()
