"""UI kit: the 5x7 display font, the KEEPFALL logo, nine-slice frames for
panels, plates and buttons, and mode icons.

Nine-slice textures are drawn by game/ui/ui_skin.gd; their margins are listed
in NINE (keep both in sync). The big font's glyph widths go to font_big.json.
"""
from __future__ import annotations

import json

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, Color, grid_image, lerp, outline, save

UI_DIR = OUT_DIR / "ui"

GLYPHS = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ!?',()%><="
CELL = 7          # glyph cell width in the strips (5 px glyph + 1 px outline each side)
HEIGHT = 7

BIG: dict[str, list[str]] = {
    " ": ["...", "...", "...", "...", "...", "...", "..."],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    ":": [".", ".", "#", ".", ".", "#", "."],
    "/": ["..#", "..#", ".#.", ".#.", ".#.", "#..", "#.."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    "-": ["....", "....", "....", "####", "....", "....", "...."],
    ".": [".", ".", ".", ".", ".", ".", "#"],
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["####", "#...", "#...", "###.", "#...", "#...", "####"],
    "F": ["####", "#...", "#...", "###.", "#...", "#...", "#..."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    "J": ["...#", "...#", "...#", "...#", "...#", "#..#", ".##."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#...", "#...", "#...", "#...", "#...", "#...", "####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".###.", "#...#", "#....", ".###.", "....#", "#...#", ".###."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", ".#.#.", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "!": ["#", "#", "#", "#", "#", ".", "#"],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "'": ["#", "#", ".", ".", ".", ".", "."],
    ",": ["..", "..", "..", "..", "..", ".#", "#."],
    "(": ["..#", ".#.", "#..", "#..", "#..", ".#.", "..#"],
    ")": ["#..", ".#.", "..#", "..#", "..#", ".#.", "#.."],
    "%": ["##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##"],
    ">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."],
    "<": ["...#", "..#.", ".#..", "#...", ".#..", "..#.", "...#"],
    "=": ["....", "....", "####", "....", "####", "....", "...."],
}

# name -> (width, height, left, top, right, bottom); mirrored in ui_skin.gd
NINE: dict[str, tuple[int, int, int, int, int, int]] = {
    "panel": (12, 12, 4, 4, 4, 4),
    "plate": (8, 8, 3, 3, 3, 3),
    "btn": (10, 12, 3, 3, 3, 4),
}

BUTTON_STYLES: dict[str, dict[str, Color]] = {
    "normal": {"face": (66, 50, 62), "hi": (110, 88, 100), "hi2": (84, 66, 78), "shade": (52, 38, 50),
               "lip": (44, 32, 44), "lip_dark": (30, 22, 32)},
    "hot": {"face": (88, 68, 80), "hi": (138, 114, 122), "hi2": (108, 88, 98), "shade": (68, 52, 64),
            "lip": (52, 38, 50), "lip_dark": (34, 24, 36)},
    "sel": {"face": (168, 114, 46), "hi": P["y0"], "hi2": P["y1"], "shade": (138, 90, 38),
            "lip": (118, 76, 32), "lip_dark": (80, 50, 26)},
    "go": {"face": P["g1"], "hi": P["g0"], "hi2": (126, 190, 80), "shade": (76, 140, 60),
           "lip": P["g2"], "lip_dark": P["g3"]},
}


def glyph_width(ch: str) -> int:
    return len(BIG[ch][0])


def font_strips() -> tuple[Image.Image, Image.Image, list[int]]:
    fill = Image.new("RGBA", (len(GLYPHS) * CELL, HEIGHT + 2), (0, 0, 0, 0))
    ring = Image.new("RGBA", fill.size, (0, 0, 0, 0))
    fp, rp = fill.load(), ring.load()
    widths: list[int] = []
    for i, ch in enumerate(GLYPHS):
        rows = BIG[ch]
        assert len(rows) == HEIGHT and all(len(r) == len(rows[0]) for r in rows), ch
        widths.append(len(rows[0]))
        for y, row in enumerate(rows):
            for x, bit in enumerate(row):
                if bit != "#":
                    continue
                fp[i * CELL + 1 + x, 1 + y] = (255, 255, 255, 255)
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    rp[i * CELL + 1 + x + dx, 1 + y + dy] = (255, 255, 255, 255)
    return fill, ring, widths


def text_mask(text: str) -> list[list[bool]]:
    width = sum(glyph_width(ch) + 1 for ch in text) - 1
    mask = [[False] * width for _ in range(HEIGHT)]
    x0 = 0
    for ch in text:
        for y, row in enumerate(BIG[ch]):
            for x, bit in enumerate(row):
                if bit == "#":
                    mask[y][x0 + x] = True
        x0 += glyph_width(ch) + 1
    return mask


def logo() -> Image.Image:
    """KEEPFALL in beveled gold: the display font at x3 with a vertical
    gradient, lit top edges, dark lower edges, outline and a drop shadow."""
    k = 3
    small = text_mask("KEEPFALL")
    w, h = len(small[0]) * k + 1, HEIGHT * k + 1
    scaled = [[x < w - 1 and y < h - 1 and small[y // k][x // k] for x in range(w)] for y in range(h)]
    # one pixel of bold: strokes become 4 px wide
    mask = [[scaled[y][x] or (x > 0 and scaled[y][x - 1]) or (y > 0 and scaled[y - 1][x])
             or (x > 0 and y > 0 and scaled[y - 1][x - 1]) for x in range(w)] for y in range(h)]
    pad = 4
    img = Image.new("RGBA", (w + pad * 2, h + pad * 2 + 2), (0, 0, 0, 0))
    px = img.load()
    stops = [(0.0, P["f0"]), (0.3, P["y0"]), (0.7, P["y1"]), (1.0, P["y2"])]

    def grad(t: float) -> Color:
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t <= t1:
                return lerp(c0, c1, (t - t0) / (t1 - t0))
        return stops[-1][1]

    def inside(x: int, y: int) -> bool:
        return 0 <= x < w and 0 <= y < h and mask[y][x]

    # shadow and outline first (8-connected ring, then a 2 px drop shadow)
    for y in range(-2, h + 3):
        for x in range(-2, w + 2):
            if inside(x, y):
                continue
            near = any(inside(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if near:
                px[x + pad, y + pad] = OUT + (255,)
            elif any(inside(x + dx, y - 2 + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)) and y >= 0:
                px[x + pad, y + pad] = OUT + (150,)
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            c = grad(y / (h - 1))
            # the band (one art pixel) is shaded at its edges
            if not inside(x, y - 1):
                c = (255, 251, 222)
            elif not inside(x, y + 1) or not inside(x, y + 2):
                c = (122, 78, 34)
            elif not inside(x - 1, y):
                c = lerp(c, (255, 251, 222), 0.35)
            elif not inside(x + 1, y):
                c = lerp(c, (122, 78, 34), 0.35)
            px[x + pad, y + pad] = c + (255,)
    return img


def nine(name: str, colors: dict[str, Color], alpha: dict[str, int] | None = None) -> Image.Image:
    """Frames by distance from the edge; `colors` keys depend on the frame."""
    w, h, *_ = NINE[name]
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    a = alpha or {}
    for y in range(h):
        for x in range(w):
            d = min(x, y, w - 1 - x, h - 1 - y)
            lit = y == d or (x == d and y != h - 1 - d)
            corner = (x in (0, w - 1)) and (y in (0, h - 1))
            if name == "panel":
                if corner:
                    continue
                if d == 0:
                    key = "edge"
                elif d == 1:
                    key = "frame_hi" if lit else "frame_lo"
                    if x in (1, w - 2) and y in (1, h - 2):
                        key = "rivet"
                elif d == 2:
                    key = "inner"
                elif d == 3 and y == 3:
                    key = "top"
                else:
                    key = "fill"
            elif name == "plate":
                if corner:
                    continue
                key = "edge" if d == 0 else ("hi" if lit else "lo") if d == 1 else "fill"
            else:  # button
                if corner:
                    continue
                if x in (0, w - 1) or y in (0, h - 1):
                    key = "edge"
                elif y == 1:
                    key = "hi"
                elif y == h - 2:
                    key = "lip_dark"
                elif y == h - 3:
                    key = "lip"
                elif x == 1:
                    key = "hi2"
                elif x == w - 2:
                    key = "shade"
                else:
                    key = "face"
            c = colors.get(key, OUT)
            px[x, y] = c + (a.get(key, 255),)
    return img


def button(style: str, pressed: bool = False) -> Image.Image:
    colors = dict(BUTTON_STYLES[style])
    colors["edge"] = OUT
    if pressed:
        colors["hi"] = colors["shade"]
        colors["hi2"] = colors["face"]
        colors["lip"] = colors["face"]
        colors["lip_dark"] = colors["shade"]
    return nine("btn", colors)


def slot(selected: bool) -> Image.Image:
    s = 20
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = img.load()
    for y in range(s):
        for x in range(s):
            d = min(x, y, s - 1 - x, s - 1 - y)
            if x in (0, s - 1) and y in (0, s - 1):
                continue
            top_left = x + y < s - 1
            if selected:
                if d == 0:
                    c, a = P["y0"], 255
                elif d == 1:
                    c, a = (P["f0"] if top_left else P["y1"]), 255
                elif d == 2:
                    c, a = (92, 60, 34), 255
                else:
                    c, a = lerp((88, 64, 50), (64, 46, 42), y / s), 225
            else:
                if d == 0:
                    c, a = OUT, 255
                elif d == 1:
                    c, a = ((30, 22, 32) if top_left else (96, 78, 88)), 245
                else:
                    c, a = lerp((34, 26, 38), (50, 39, 52), y / s), 205
            px[x, y] = c + (a,)
    return img


ICON_CONQUEST = [
    "y..........y",
    "wrrrr..bbbbw",
    "wrrrrrbbbbbw",
    "wRrrr..bbbBw",
    "w..........w",
    "w..........w",
    "w..........w",
    "ww........ww",
]
ICON_SIEGE = [
    "..y.y.y..",
    "..yyyyy..",
    "..yrrry..",
    "..yrRry..",
    "..yrrry..",
    "yyyyyyyyy",
    "yrrrrrrry",
    "yYYYYYYYy",
    ".Y.....Y.",
    ".Y.....Y.",
]
ICON_DUEL = [
    "m.........m",
    ".m.......M.",
    "..m.....M..",
    "...m...M...",
    "....m.M....",
    ".....m.....",
    "..y.M.m.y..",
    "...y...y...",
    "..w.y.y.w..",
    ".w.......w.",
    "y.........y",
]
ICON_CROWN = ["y.y.y", "yyyyy", "yRyRy", "yyyyy"]
ICON_SOUND_ON = ["...m...", "..mm.m.", "mmmm..m", "mmmm..m", "mmmm..m", "..mm.m.", "...m..."]
ICON_SOUND_OFF = ["...m...", "..mm...", "mmmm.r.", "mmmm..r", "mmmm.r.", "..mm...", "...m..."]


def icon(rows: list[str], colors: dict) -> Image.Image:
    img = grid_image(rows, colors)
    pad = Image.new("RGBA", (img.width + 2, img.height + 2), (0, 0, 0, 0))
    pad.alpha_composite(img, (1, 1))
    return outline(pad)


def build() -> list[str]:
    fill, ring, widths = font_strips()
    items: dict[str, Image.Image] = {
        "font_big.png": fill,
        "font_big_outline.png": ring,
        "logo.png": logo(),
        "panel.png": nine("panel", {"edge": OUT, "frame_hi": (150, 104, 66), "frame_lo": (92, 56, 38),
                                    "rivet": P["y0"], "inner": (22, 16, 26), "top": (54, 43, 57),
                                    "fill": (36, 28, 40)}, {"top": 238, "fill": 238}),
        "plate.png": nine("plate", {"edge": OUT, "hi": (86, 72, 94), "lo": (34, 26, 40), "fill": (28, 22, 34)},
                          {"edge": 215, "hi": 215, "lo": 215, "fill": 175}),
        "btn.png": button("normal"),
        "btn_hot.png": button("hot"),
        "btn_sel.png": button("sel"),
        "btn_go.png": button("go"),
        "btn_down.png": button("hot", pressed=True),
        "slot.png": slot(False),
        "slot_selected.png": slot(True),
        "mode_conquest.png": icon(ICON_CONQUEST, {"y": P["y0"], "w": P["w1"], "r": TEAM["red"]["r"],
                                                  "R": TEAM["red"]["R"], "b": TEAM["blue"]["r"], "B": TEAM["blue"]["R"]}),
        "mode_siege.png": icon(ICON_SIEGE, {"y": P["y0"], "Y": P["y2"], "r": TEAM["red"]["R"], "R": TEAM["red"]["r"]}),
        "mode_duel.png": icon(ICON_DUEL, {"m": P["m0"], "M": P["m1"], "y": P["y0"], "w": P["w1"]}),
        "icon_crown.png": icon(ICON_CROWN, {"y": P["y0"], "R": TEAM["red"]["r"]}),
        "icon_sound_on.png": icon(ICON_SOUND_ON, {"m": P["m0"]}),
        "icon_sound_off.png": icon(ICON_SOUND_OFF, {"m": P["m1"], "r": TEAM["red"]["r"]}),
    }
    for name, img in items.items():
        save(img, UI_DIR / name, preview_scale=6 if name in ("logo.png", "panel.png", "btn.png") else 0)
    meta = {"glyphs": GLYPHS, "widths": widths, "cell": CELL, "height": HEIGHT,
            "nine": {k: list(v[2:]) for k, v in NINE.items()}}
    (UI_DIR / "font_big.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    return list(items) + ["font_big.json"]


if __name__ == "__main__":
    print(build())
