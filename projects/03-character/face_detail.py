"""Stubble on the face, and the skin's normal and roughness maps for Godot.

    python3 projects/03-character/face_detail.py

Reads textures/skin_diff.jpg (MakeHuman's middle-aged male skin, the same UV
layout as game/assets/character/character_0.png) and writes
game/assets/character/skin_face.png: the same skin with two days' stubble
over the upper lip, chin, jaw and lower cheeks, left off the lips. It also
copies the skin, outfit, boots and hair normal and roughness maps that the
FBX from Mixamo left behind (scripts/character_look.gd puts them on).

In the atlas the head lies on its side: the top of the head to the left,
the chin at the right edge, the face's middle line across at y ~ 1043.
"""
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "projects/03-character/textures"
OUT = ROOT / "game/assets/character"

BEARD = (1935.0, 1046.0, 165.0, 335.0)   # centre x, y, radius across (down the face), along (ear to ear)
LIPS = (1861.0, 1042.0, 32.0, 62.0)
DARK = 0.24                              # how much the stubble darkens at its thickest


def ellipse(shape, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2


def main() -> None:
    skin = np.asarray(Image.open(SRC / "skin_diff.jpg").convert("RGB")).astype(np.float32) / 255.0
    h, w = skin.shape[:2]
    beard = np.clip((1.0 - ellipse((h, w), *BEARD)) * 2.2, 0.0, 1.0)
    lips = np.clip((1.0 - ellipse((h, w), *LIPS)) * 3.0, 0.0, 1.0)
    mask = beard * (1.0 - lips)
    mask = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))).astype(np.float32) / 255.0
    # the hairs: fine dark specks, denser in the middle of the mask
    rng = np.random.default_rng(1995)
    specks = rng.random((h, w)).astype(np.float32)
    specks = np.asarray(Image.fromarray((specks * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) / 255.0
    hairs = np.clip((specks - 0.47) * 6.0, 0.0, 1.0)
    shade = mask * (0.45 + 0.55 * hairs) * DARK
    tint = np.array([0.20, 0.16, 0.13], dtype=np.float32)      # dark brown, like the hair
    out = skin * (1.0 - shade[..., None]) + tint * shade[..., None] * 0.35
    Image.fromarray((np.clip(out, 0.0, 1.0) * 255).astype(np.uint8)).save(OUT / "skin_face.png", optimize=True)
    for name in ["skin_nor.jpg", "skin_rough.jpg", "outfit_nor.jpg", "outfit_rough.jpg", "boots_nor.jpg", "boots_rough.jpg", "hair_nor.jpg"]:
        shutil.copyfile(SRC / name, OUT / name)
    print("wrote", OUT / "skin_face.png", "and 7 maps")


if __name__ == "__main__":
    main()
