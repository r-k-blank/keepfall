"""Surface decorations: 8x8 sprites drawn in the air cell above exposed ground.

deco.png (Greenvale) and deco_frost.png (Frostpeak) share one layout so the
game picks sprites by index (KFTerrainView.DECO_*): 0-2 grass tufts, 3-5
flowers, 6 pebble, 7 mushroom. Sprites sit on the bottom row of their cell.
"""
from __future__ import annotations

from PIL import Image

from pf import OUT_DIR, P, grid_image, save

T = 8

GREEN = [
    # grass tufts
    ["........", "........", "........", "........", "........", "...g....", ".g.gG.g.", "gGgGgGgG"],
    ["........", "........", "........", "....g...", ".g..g...", ".gG.gGg.", "gGgGgGGg", "GgGGgGgG"],
    ["........", "........", "...g....", "...gg..g", ".g.gG..g", ".gGgG.gG", "gGgGGgGg", "GGgGgGGG"],
    # flowers: red, yellow, white
    ["........", "........", "...r....", "..rYr...", "...r....", "...g.g..", "..gGg...", ".gGgGg.."],
    ["........", ".....y..", "....yOy.", ".....y..", "..y..g..", ".yOy.g..", "..y.gG..", ".gGgGg.."],
    ["........", "........", "..w.....", ".wYw.w..", "..w.wYw.", "..g..w..", "..gGg.g.", ".gGgGg.."],
    # pebble, mushroom
    ["........", "........", "........", "........", "........", "........", "..sSs...", ".sSSSs.."],
    ["........", "........", "........", "........", "..rrr...", ".rwrwr..", "...k....", "..gkg..."],
]
FROST = [
    # snow tufts
    ["........", "........", "........", "........", "........", "........", "..w.....", ".wWw.wW."],
    ["........", "........", "........", "........", "........", "...w....", ".wWWw.w.", "wWWWWwWw"],
    ["........", "........", "........", "........", "....w...", "..wWWw..", ".wWWWWw.", "wWWWWWWw"],
    # ice crystals, frost-blue flower, dead twig
    ["........", "........", "...c....", "...c....", ".c.C.c..", "..cCc...", "...C....", "..cCc..."],
    ["........", "........", "....b...", "...bcb..", "....b...", "....k...", "...kk...", "..wWw..."],
    ["........", "........", "..k.....", "...k.k..", "...kk...", "....k...", "....k...", "..wWWw.."],
    # pebble with snow, frozen shrub
    ["........", "........", "........", "........", "........", "........", "..wWw...", ".sSSSs.."],
    ["........", "........", "........", "..c.....", ".cCc.c..", "..k.cCc.", "..k..k..", ".wWkWkw."],
]
GREEN_COLORS = {
    "g": P["g1"], "G": P["g2"], "r": (229, 87, 74), "Y": P["y0"], "y": P["y0"], "O": P["f1"], "w": (244, 246, 240),
    "s": P["s0"], "S": P["s1"], "k": (232, 220, 196),
}
FROST_COLORS = {
    "w": (244, 248, 252), "W": (206, 220, 236), "c": (190, 228, 246), "C": (132, 186, 222), "b": (110, 160, 230),
    "k": (110, 84, 68), "s": P["s0"], "S": P["s1"],
}


def sheet(sprites: list[list[str]], colors: dict) -> Image.Image:
    img = Image.new("RGBA", (T * len(sprites), T), (0, 0, 0, 0))
    for i, rows in enumerate(sprites):
        assert len(rows) == T and all(len(r) == T for r in rows), i
        img.alpha_composite(grid_image(rows, colors), (i * T, 0))
    return img


def build() -> list[str]:
    assert len(GREEN) == len(FROST)
    save(sheet(GREEN, GREEN_COLORS), OUT_DIR / "deco.png", preview_scale=6)
    save(sheet(FROST, FROST_COLORS), OUT_DIR / "deco_frost.png", preview_scale=6)
    return ["deco.png", "deco_frost.png"]


if __name__ == "__main__":
    print(build())
