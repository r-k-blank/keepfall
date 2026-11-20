"""Biome variants by palette mapping: Frostpeak (snow) from the Greenvale art.

Pixel Forge art uses one palette, so a biome is a colour map applied to the
generated terrain atlas. Grass turns to snow and tree canopies to frosted pines.
Backgrounds have their own Frostpeak palette (backgrounds.py). Run after tiles.py.
"""
from __future__ import annotations

from PIL import Image

from pf import OUT_DIR, P, save
from tiles import MATERIALS, VARIANTS, T

SNOW = {
    P["g0"]: (244, 248, 252), P["g1"]: (218, 230, 240), P["g2"]: (176, 194, 212), P["g3"]: (118, 136, 160),
}
PINE = {
    P["g0"]: (196, 222, 212), P["g1"]: (64, 112, 96), P["g2"]: (42, 82, 74), P["g3"]: (26, 54, 54),
}


def remap(img: Image.Image, mapping: dict, box: tuple | None = None) -> Image.Image:
    out = img.copy()
    px = out.load()
    x0, y0, x1, y1 = box if box else (0, 0, out.width, out.height)
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in mapping:
                px[x, y] = mapping[(r, g, b)] + (a,)
    return out


def frost_terrain() -> Image.Image:
    atlas = Image.open(OUT_DIR / "terrain.png").convert("RGBA")
    leaves_row = MATERIALS.index("leaves") * VARIANTS * T
    leaves_box = (0, leaves_row, atlas.width, leaves_row + VARIANTS * T)
    above = remap(atlas, SNOW, (0, 0, atlas.width, leaves_row))
    below = remap(above, SNOW, (0, leaves_row + VARIANTS * T, atlas.width, atlas.height))
    return remap(below, PINE, leaves_box)


def build() -> list[str]:
    items = {
        "terrain_frost.png": frost_terrain(),
    }
    for name, img in items.items():
        save(img, OUT_DIR / name, preview_scale=4 if name.startswith("terrain") else 0)
    return list(items)


if __name__ == "__main__":
    print(build())
