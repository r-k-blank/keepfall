"""Decorations: 8x8 sprites in air cells, purely visual (KFTerrainView.deco_for).

One sheet per biome with the same layout (KFTerrainView.DECO_*):
  0-3 tufts, 4-7 flowers and oddities, 8 pebble, 9 mushroom or cactus,
  10 stalagmite, 11 rubble or bones, 12 glowing mushroom (cave floors),
  13 stalactite, 14 roots, 15 hanging vine (cave ceilings).
Floor sprites sit on the bottom row of their cell, ceiling sprites on the top.
"""
from __future__ import annotations

from PIL import Image

from pf import OUT_DIR, P, C, grid_image, save
from tiles import BIOME_PALETTES, biome_suffix, palette

T = 8

TUFTS = [
    ["........", "........", "........", "........", "........", "...1....", ".1.12.1.", "12122121"],
    ["........", "........", "........", "....0...", ".0..1...", ".12.122.", "12212221", "22122212"],
    ["........", "........", "...0....", "...1...0", ".0.12..1", ".1212.12", "12122221", "22212222"],
    ["........", "........", "........", "......0.", ".0...01.", ".01.112.", ".121122.", "12222222"],
]
BELL = ["........", "........", "...a....", "..aba...", "...a....", "...1.1..", "..121...", ".121212."]
TWIN = ["........", ".....a..", "....aba.", ".....a..", "..a..1..", ".aba.1..", "..a.12..", ".12121.."]
DAISY = ["........", "........", "..a.....", ".aba.a..", "..a.aba.", "..1..1..", "..121.1.", ".121211."]
SPRIG = ["........", "...a....", "..a.a...", "...1.a..", "..a1....", "...1.1..", "..121...", ".12121.."]
PUMPKIN = ["........", "........", "........", "....1...", "...21...", "..abba..", ".abaaba.", "..aaaa.."]
FERN = ["........", "........", "0.....0.", ".1...1..", "0.1.1.0.", ".1.2.1..", "..121...", "...2...."]
CRYSTALS = ["........", "...a....", "...a....", ".a.b.a..", "..aba...", "...b.a..", "..aba...", "...b...."]
TWIG = ["........", "........", "..t.....", "...t.t..", "...tt...", "....t...", "....t...", "..a0aa.."]
CACTUS = ["...a....", "...b....", ".a.b.a..", ".b.b.b..", ".bbbbb..", "...b....", "...b....", "..0b0..."]
CACTUS2 = ["........", "........", "...a....", "..aba...", "..bbb...", "..bab...", "..bbb...", "...b...."]
SKULL = ["........", "........", "........", "........", "..aaa...", ".aabaa..", ".ababa..", "..aaa..."]
REED = [".a....a.", ".a....a.", ".a.a..a.", ".1.a..1.", ".1.1.11.", ".1.1.1..", ".1.111..", "12121221"]
LILY = ["........", "........", "........", "...a....", "..aba...", ".0.a.0..", "01121110", ".111111."]
PEBBLE = ["........", "........", "........", "........", "........", "........", "..s0s...", ".sSSSs.."]
MUSHROOM = ["........", "........", "........", "........", "..aaa...", ".abaab..", "...k....", "..1k1..."]
STALAGMITE = ["........", "...s....", "...s....", "..sS....", "..sS....", "..sS.s..", ".ssS.S..", ".sSSsSd."]
RUBBLE = ["........", "........", "........", "........", "........", "..s...s.", ".sS..sSd", "sSSdsSSd"]
BONES = ["........", "........", "........", "........", "..a.....", ".aba..a.", ".aaa.a.a", "..a.aaa."]
GLOW = ["........", "........", "........", "..gGg...", ".gGGGg..", "...k..g.", "..gk.gGg", "...k..k."]
STALACTITE = [".sSSsSd.", ".sSS.S..", "..sS.s..", "..sS....", "..sS....", "...S....", "...s....", "........"]
ROOTS = ["t.t..t.t", "t.t..tt.", ".tt..t..", ".t...t..", ".t..t...", "..t.t...", "..t.....", "........"]
VINE = [".1..2...", ".2..1...", ".1..2...", ".21.1...", "..2.2...", "..1.....", "..2.....", "........"]

SETS: dict[str, dict] = {
    "greenvale": {"flowers": [BELL, TWIN, DAISY, FERN], "nine": MUSHROOM, "eleven": RUBBLE,
                  "a": [C("e5574a"), C("ffd75e"), C("f6f8f0"), C("e5574a")], "b": [C("ffd75e"), C("ffb347"), C("ffd75e"), C("ffd75e")]},
    "emberwood": {"flowers": [PUMPKIN, FERN, SPRIG, TWIN], "nine": MUSHROOM, "eleven": RUBBLE,
                  "a": [C("e8802c"), C("e57a33"), C("c2412f"), C("ffb347")], "b": [C("ffb85a"), C("ffd75e"), C("ffb347"), C("fff3a8")]},
    "frostpeak": {"flowers": [CRYSTALS, SPRIG, TWIG, CRYSTALS], "nine": TWIG, "eleven": BONES,
                  "a": [C("bfe6f7"), C("8fb6f2"), C("e6f0fa"), C("d9c8ff")], "b": [C("7fbbe6"), C("5a86e0"), C("b8d2ea"), C("9a86e0")]},
    "sunscar": {"flowers": [CACTUS, CACTUS2, SKULL, TWIG], "nine": CACTUS2, "eleven": BONES,
                "a": [C("a7c65a"), C("f08a8a"), C("f4ecd8"), C("8e6641")], "b": [C("5f8a3f"), C("5f8a3f"), C("4a3a34"), C("8e6641")]},
    "gloomfen": {"flowers": [REED, LILY, FERN, GLOW], "nine": MUSHROOM, "eleven": BONES,
                 "a": [C("8a5f3c"), C("e6c0f0"), C("94b46a"), C("8fe6d2")], "b": [C("6f4a30"), C("ffd75e"), C("5d8364"), C("d6fff2")]},
}
GLOW_COLORS = {"greenvale": ("8fe6d2", "d6fff2"), "emberwood": ("ffb85a", "fff0c0"), "frostpeak": ("8fc8ff", "e0f2ff"),
               "sunscar": ("f0a0e0", "ffe0fa"), "gloomfen": ("9cf08a", "e8ffd8")}


def sheet(biome: str) -> Image.Image:
    spec = SETS[biome]
    glow = [C(h) for h in GLOW_COLORS[biome]]
    base = {
        "0": P["g0"], "1": P["g1"], "2": P["g2"], "3": P["g3"], "s": P["s0"], "S": P["s1"], "d": P["s2"],
        "t": P["bark1"], "k": C("e8dcc4"), "g": glow[0], "G": glow[1],
    }
    sprites: list[tuple[list[str], dict]] = [(t, {}) for t in TUFTS]
    for i, rows in enumerate(spec["flowers"]):
        sprites.append((rows, {"a": spec["a"][i], "b": spec["b"][i]}))
    sprites.append((PEBBLE, {}))
    sprites.append((spec["nine"], {"a": C("d9534a") if biome != "sunscar" else spec["a"][1], "b": C("f6f2e8") if biome != "sunscar" else spec["b"][1]}))
    sprites.append((STALAGMITE, {}))
    sprites.append((spec["eleven"], {"a": C("e8e0cc"), "b": C("4a3a34")}))
    sprites.append((GLOW, {}))
    sprites.append((STALACTITE, {}))
    sprites.append((ROOTS, {}))
    sprites.append((VINE, {"1": P["v1"], "2": P["v2"]}))
    img = Image.new("RGBA", (T * len(sprites), T), (0, 0, 0, 0))
    for i, (rows, extra) in enumerate(sprites):
        assert len(rows) == T and all(len(r) == T for r in rows), (biome, i, rows)
        legend = dict(base)
        legend.update(extra)
        img.alpha_composite(grid_image(rows, legend), (i * T, 0))
    return img


def build() -> list[str]:
    written = []
    for biome in BIOME_PALETTES:
        with palette(biome):
            name = f"deco{biome_suffix(biome)}.png"
            save(sheet(biome), OUT_DIR / name, preview_scale=6)
            written.append(name)
    return written


if __name__ == "__main__":
    print(build())
