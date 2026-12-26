#!/usr/bin/env python3
"""Write the townspeople's image maps into the game.

    python3 projects/06-townsfolk/textures.py             # everybody
    python3 projects/06-townsfolk/textures.py dale gus    # only these

Colour stays at 2K (faces are seen from a metre away), normals and surface go
to 1K. The sources carry a specular map; the game wants roughness:

  <name>_<part>_diff.jpg    the photographs, as they come
  <name>_<part>_nor.jpg     the source normal map (green up)
  <name>_<part>_rough.jpg   roughness from the specular map; eyes are wet
  <name>_hair.png           hair cards: colour and coverage
  <name>_glasses.png        lenses and frame

What a uniform adds (belt, helmet) has a sheet of its own, at 1K.

Also writes the .import files, so Godot compresses and mipmaps them at once.
"""

import json
import os
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SOURCE = Path(os.environ.get("ROCKETBOX", ROOT / "assets/cache/rocketbox")) / "Assets/Avatars"
OUT = ROOT / "game/assets/people"
EYE = (0.20, 0.835, 0.36, 1.0)       # where every head sheet keeps its eyeball
# Bare legs in November: these get opaque tights. Where the legs are on the sheet, and the wool.
FOOT = [(381, 262), (369, 278), (369, 306), (378, 336), (350, 368), (347, 409), (332, 444), (302, 502), (289, 544), (289, 610), (650, 610), (650, 262)]
TIGHTS = {
    "grace": ([[(0, 1228), (670, 1228), (670, 1775), (0, 1775)]], (27, 26, 30)),
    "beth": ([[(60, 1535), (640, 1535), (640, 2048), (60, 2048)], FOOT], (36, 38, 48)),
}

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/people/{name}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def save(image, name, normal=2, **options):
    path = OUT / name
    image.save(path, **options)
    settings = path.with_name(path.name + ".import")
    if not settings.exists():
        settings.write_text(IMPORT.format(name=name, normal=normal))


def roughness(spec, part):
    s = np.asarray(spec.convert("L").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
    if part == "head":
        rough = 0.72 - 0.95 * s                      # dry skin 0.7, an oily nose 0.4
        x0, y0, x1, y1 = (int(v * 1024) for v in EYE)
        rough[y0:y1, x0:x1] = 0.28                   # wet, but the sun must not flash in it
    else:
        rough = 0.93 - 1.15 * s                      # wool 0.9, leather and buckles 0.5
    return Image.fromarray((np.clip(rough, 0.09, 0.97) * 255).astype(np.uint8))


def hair(card):
    """Hair cards at half size, the strands' own colour carried on under the clear
    parts: the source is black there, which drew a dark edge round every strand."""
    a = np.asarray(card, np.float32) / 255.0
    colour, cover = a[..., :3], a[..., 3:]
    out, done = colour * cover, cover.copy()
    for radius in (2, 6, 18, 60):
        fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None]
        bell = np.exp(-2 * (np.pi * radius) ** 2 * (fx ** 2 + fy ** 2))[..., None]

        def soft(x):
            return np.fft.irfft2(np.fft.rfft2(x, axes=(0, 1)) * bell, x.shape[:2], axes=(0, 1)).clip(0)
        near, weight = soft(colour * cover), soft(cover)
        fill = np.clip(1.0 - done, 0, 1) * np.clip(weight * 8, 0, 1)
        out += fill * near / np.maximum(weight, 1e-4)
        done += fill
    out /= np.maximum(done, 1e-4)
    full = Image.fromarray((np.clip(np.concatenate([out, cover], -1), 0, 1) * 255).astype(np.uint8), "RGBA")
    # each channel by itself: a combined resize would weigh the colour by the cover again
    return Image.merge("RGBA", [c.resize((1024, 512), Image.LANCZOS) for c in full.split()])


def lettering(size):
    for name in ("DejaVuSans-Bold.ttf", "LiberationSans-Bold.ttf", "FreeSansBold.ttf", "arialbd.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    raise SystemExit("no bold sans-serif font for the officer's patches")


def round_the_edge(patch, text, radius, font, colour, top):
    """Letters on a circle, upright at its top or at its bottom."""
    middle = patch.width / 2
    wide = [font.getlength(c) + font.size * 0.10 for c in text]
    turn = -sum(wide) / 2 / radius
    for c, w in zip(text, wide):
        a = turn + w / 2 / radius
        turn += w / radius
        cell = Image.new("RGBA", (font.size * 2, font.size * 2))
        ImageDraw.Draw(cell).text((font.size, font.size), c, font=font, fill=colour, anchor="mm")
        cell = cell.rotate(-np.degrees(a) if top else np.degrees(a), Image.BICUBIC)
        x, y = middle + np.sin(a) * radius, middle - np.cos(a) * radius * (1 if top else -1)
        patch.alpha_composite(cell, (int(x - font.size), int(y - font.size)))


def star(draw, x, y, r, colour, points=5, inner=0.40):
    draw.polygon([(x + np.sin(i * np.pi / points) * r * (1 if i % 2 == 0 else inner),
                   y - np.cos(i * np.pi / points) * r * (1 if i % 2 == 0 else inner)) for i in range(points * 2)], fill=colour)


def town_police(sheet):
    """The source is a security guard: give him the town's shoulder patches, a badge and a name."""
    n = 4                                            # drawn four times as large
    navy, gold, silver = (24, 30, 48, 255), (176, 146, 78, 255), (176, 178, 182, 255)
    patch = Image.new("RGBA", (116 * n, 116 * n))
    d = ImageDraw.Draw(patch)
    d.ellipse((0, 0, 116 * n - 1, 116 * n - 1), fill=gold)
    d.ellipse((4 * n, 4 * n, 112 * n, 112 * n), fill=navy)
    d.ellipse((27 * n, 27 * n, 89 * n, 89 * n), outline=gold, width=2 * n)
    star(d, 58 * n, 58 * n, 25 * n, gold)
    star(d, 58 * n, 58 * n, 17 * n, navy)
    round_the_edge(patch, "CHERNOBYL", 41 * n, lettering(15 * n), gold, True)
    round_the_edge(patch, "POLICE", 42 * n, lettering(15 * n), gold, False)
    plate = Image.new("RGBA", (84 * n, 22 * n), silver)
    d = ImageDraw.Draw(plate)
    d.rectangle((0, 0, 84 * n - 1, 22 * n - 1), outline=(96, 98, 104, 255), width=2 * n)
    d.text((42 * n, 11 * n), "D. NOVAK", font=lettering(13 * n), fill=(26, 26, 30, 255), anchor="mm")
    badge = Image.new("RGBA", (60 * n, 76 * n))
    d = ImageDraw.Draw(badge)

    def shield(m, colour):
        d.polygon([(x * n, y * n) for x, y in ((30, m), (42, 8 + m * 0.4), (58 - m, 9 + m), (56 - m, 42), (46 - m * 0.5, 60 - m * 0.6), (30, 75 - m * 1.6),
                                                (14 + m * 0.5, 60 - m * 0.6), (4 + m, 42), (2 + m, 9 + m), (18, 8 + m * 0.4))], fill=colour)
    shield(0, (92, 94, 100, 255))
    shield(3, (196, 198, 203, 255))
    shield(7, (150, 152, 158, 255))
    d.ellipse((16 * n, 21 * n, 44 * n, 49 * n), fill=(54, 60, 84, 255), outline=(206, 208, 212, 255), width=2 * n)
    star(d, 30 * n, 35 * n, 11 * n, (206, 208, 212, 255))
    d.text((30 * n, 15 * n), "POLICE", font=lettering(9 * n), fill=(30, 32, 40, 255), anchor="mm")
    d.text((30 * n, 56 * n), "7", font=lettering(12 * n), fill=(30, 32, 40, 255), anchor="mm")
    out = sheet.convert("RGBA")
    cloth = out.crop((850, 922, 962, 966)).transpose(Image.FLIP_LEFT_RIGHT)      # the other side's shirt over the old name strip
    soft = Image.new("L", cloth.size)
    ImageDraw.Draw(soft).rectangle((6, 6, 105, 37), fill=255)
    out.paste(cloth, (1088, 922), soft.filter(ImageFilter.GaussianBlur(3)))
    for art, x, y in ((patch, 313, 1069), (patch, 1757, 1069), (plate, 897, 948), (badge, 1146, 914)):
        small = art.resize((art.width // n, art.height // n), Image.LANCZOS)
        out.alpha_composite(small, (x - small.width // 2, y - small.height // 2))
    return out.convert("RGB")


def tights(key, sheet):
    """Returns the sheet and where the wool is: the shape of the leg goes on showing in light and shade."""
    spots, wool = TIGHTS[key]
    a = np.asarray(sheet, np.float32)
    legs = Image.new("L", sheet.size)
    for spot in spots:                               # the sheet is the same on both sides
        ImageDraw.Draw(legs).polygon(spot, fill=255)
        ImageDraw.Draw(legs).polygon([(sheet.width - x, y) for x, y in spot], fill=255)
    skin = (np.asarray(legs) > 0) & (a[..., 0] - a[..., 2] > 20) & (a[..., 0] > 46)
    mask = Image.fromarray((skin * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    m = np.asarray(mask, np.float32)[..., None] / 255.0
    light = a.mean(-1, keepdims=True)
    form = np.asarray(Image.fromarray(np.clip(light[..., 0], 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(22)), np.float32)[..., None]
    rng = np.random.default_rng(len(key))
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    rib = 1.0 + 0.10 * np.sin(x * 2 * np.pi / 5.0) + 0.10 * rng.normal(0, 1, a.shape[:2])
    out = np.array(wool, np.float32) * rib[..., None] * (0.55 + 0.55 * np.clip(form / 150.0, 0.2, 1.3))
    return Image.fromarray(np.clip(a * (1 - m) + out * m, 0, 255).astype(np.uint8)), mask


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key, who in json.loads((HERE / "cast.json").read_text())["people"].items():
        if sys.argv[1:] and key not in sys.argv[1:]:
            continue
        maps = {re.sub("_a$", "", p.stem.split("_", 1)[1]): p for p in (SOURCE / who["avatar"] / "Textures").glob("*.tga")}
        small = who.get("small")                         # drivers are seen through a windshield
        for part in ("head", "body", "equipment", "helmet"):
            if f"{part}_color" not in maps:
                continue
            colour = Image.open(maps[f"{part}_color"]).convert("RGB")
            if key == "dale" and part == "body":
                colour = town_police(colour)
            wool = None
            if key in TIGHTS and part == "body":
                colour, wool = tights(key, colour)
            save(colour.resize((1024, 1024), Image.LANCZOS) if small or part in ("equipment", "helmet") else colour, f"{key}_{part}_diff.jpg", quality=90)
            nor = Image.open(maps[f"{part}_normal"]).convert("RGB").resize((1024, 1024), Image.LANCZOS)
            save(nor, f"{key}_{part}_nor.jpg", normal=1, quality=92)
            rough = roughness(Image.open(maps[f"{part}_specular"]), part)
            if wool:
                rough.paste(178, (0, 0), wool.resize(rough.size))
            save(rough, f"{key}_{part}_rough.jpg", quality=88)
        if "opacity_color" in maps:
            save(hair(Image.open(maps["opacity_color"]).convert("RGBA")), f"{key}_hair.png", optimize=True)
        if "glasses_opacity_color" in maps:
            save(Image.open(maps["glasses_opacity_color"]).convert("RGBA"), f"{key}_glasses.png", optimize=True)
        print(key, sorted(maps))
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".jpg", ".png"))
    print(f"{total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
