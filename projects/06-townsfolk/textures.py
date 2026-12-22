#!/usr/bin/env python3
"""Write the townspeople's image maps into the game.

    python3 projects/06-townsfolk/textures.py

Colour stays at 2K (faces are seen from a metre away), normals and surface go
to 1K. The sources carry a specular map; the game wants roughness:

  <name>_<part>_diff.jpg    the photographs, as they come
  <name>_<part>_nor.jpg     the source normal map (green up)
  <name>_<part>_rough.jpg   roughness from the specular map; eyes are wet
  <name>_hair.png           hair cards: colour and coverage

Also writes the .import files, so Godot compresses and mipmaps them at once.
"""

import json
import os
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SOURCE = Path(os.environ.get("ROCKETBOX", ROOT / "assets/cache/rocketbox")) / "Assets/Avatars"
OUT = ROOT / "game/assets/people"
EYE = (0.20, 0.835, 0.36, 1.0)       # where every head sheet keeps its eyeball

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
        rough[y0:y1, x0:x1] = 0.09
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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key, who in json.loads((HERE / "cast.json").read_text())["people"].items():
        maps = {p.stem.split("_", 1)[1]: p for p in (SOURCE / who["avatar"] / "Textures").glob("*.tga")}
        small = who.get("small")                         # drivers are seen through a windshield
        for part in ("head", "body"):
            colour = Image.open(maps[f"{part}_color"]).convert("RGB")
            save(colour.resize((1024, 1024), Image.LANCZOS) if small else colour, f"{key}_{part}_diff.jpg", quality=90)
            nor = Image.open(maps[f"{part}_normal"]).convert("RGB").resize((1024, 1024), Image.LANCZOS)
            save(nor, f"{key}_{part}_nor.jpg", normal=1, quality=92)
            save(roughness(Image.open(maps[f"{part}_specular"]), part), f"{key}_{part}_rough.jpg", quality=88)
        if "opacity_color" in maps:
            save(hair(Image.open(maps["opacity_color"]).convert("RGBA")), f"{key}_hair.png", optimize=True)
        print(key, sorted(maps))
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".jpg", ".png"))
    print(f"{total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
