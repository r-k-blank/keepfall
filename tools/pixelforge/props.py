"""World props: arrows, bombs, team flags and spawn tents."""
from __future__ import annotations

from PIL import Image

from pf import OUT_DIR, P, TEAM, darker, grid_image, outline, save

ARROW = [
    "fF.....m.",
    "Fwwwwwwmm",
    "fF.....m.",
]
BOMB = [
    "....kY",
    "...k..",
    ".kkk..",
    "kgggk.",
    "kgGgk.",
    "kgggk.",
    ".kkk..",
]
FLAG_W, FLAG_H = 14, 20
POLE_X = 2

# Waving cloth, 9 wide x 6 tall, three frames.
CLOTH = [
    ["rrrrrrrrr", "rrrrrrrrR", "rrYYrrrRR", "rrYYrrrR.", "rrrrrrRR.", "RRRRRR..."],
    ["rrrrrrrr.", "rrrrrrrrR", "rrYYrrrrR", "rrYYrrrrR", "rrrrrrrR.", "RRRRRRR.."],
    ["rrrrrrrrR", "rrrrrrrRR", "rrYYrrRR.", "rrYYrrrRR", "rrrrrrrrR", "RRRRRRRR."],
]

TENT = [
    "...........WW...........",
    "..........rrrr..........",
    ".........rrrrrr.........",
    "........rrrrrrrr........",
    ".......rrrrRRrrrr.......",
    "......rrrrRkkRrrrr......",
    ".....rrrrRkkkkRrrrr.....",
    "....rrrrRkkkkkkRrrrr....",
    "...rrrrrRkkkkkkRrrrrr...",
    "..rrrrrrRkkkkkkRrrrrrr..",
    ".RRRRRRRRkkkkkkRRRRRRRR.",
    "WW.....................W",
]


def arrow() -> Image.Image:
    return outline(_pad(grid_image(ARROW, {"f": P["ui_text"], "F": P["f2"], "w": P["w0"], "m": P["m1"]})))


def bomb_frames() -> Image.Image:
    sheet = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    for i, spark in enumerate((P["f0"], P["f2"])):
        img = grid_image(BOMB, {"k": (40, 36, 50), "g": (66, 62, 80), "G": (120, 118, 140), "Y": spark})
        sheet.alpha_composite(outline(_pad(img)), (i * 8, 0))
    return sheet


def flag_frames(team: str) -> Image.Image:
    lg = {"r": TEAM[team]["r"], "R": TEAM[team]["R"], "Y": P["y0"]}
    sheet = Image.new("RGBA", (FLAG_W * len(CLOTH), FLAG_H), (0, 0, 0, 0))
    for i, rows in enumerate(CLOTH):
        img = Image.new("RGBA", (FLAG_W, FLAG_H), (0, 0, 0, 0))
        px = img.load()
        for y in range(1, FLAG_H - 1):
            px[POLE_X, y] = P["w1"] + (255,)
            px[POLE_X + 1, y] = P["w2"] + (255,)
        px[POLE_X, 0] = P["y0"] + (255,)
        px[POLE_X + 1, 0] = P["y1"] + (255,)
        cloth = grid_image(rows, lg, 9)
        img.alpha_composite(cloth, (POLE_X + 2, 2 + (i % 2)))
        sheet.alpha_composite(outline(img), (i * FLAG_W, 0))
    return sheet


def tent(team: str) -> Image.Image:
    img = grid_image(TENT, {"r": TEAM[team]["r"], "R": TEAM[team]["R"], "k": darker(TEAM[team]["T"], 0.6), "W": P["w2"]}, 24)
    return outline(_pad(img))


def _pad(img: Image.Image) -> Image.Image:
    out = Image.new("RGBA", (img.width + 2, img.height + 2), (0, 0, 0, 0))
    out.alpha_composite(img, (1, 1))
    return out


def build() -> list[str]:
    written = {"arrow.png": arrow(), "bomb.png": bomb_frames()}
    for team in TEAM:
        written[f"flag_{team}.png"] = flag_frames(team)
        written[f"tent_{team}.png"] = tent(team)
    for name, img in written.items():
        save(img, OUT_DIR / name, preview_scale=6)
    return list(written)


if __name__ == "__main__":
    print(build())
