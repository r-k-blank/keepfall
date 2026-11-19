"""UI kit: 3x5 pixel font, round touch buttons, joystick, hotbar slots, icons, app icon."""
from __future__ import annotations

import math

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, grid_image, outline, save

UI_DIR = OUT_DIR / "ui"

GLYPHS = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ"
FONT = {
    " ": ["...", "...", "...", "...", "..."],
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "111", "001", "111"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
    ":": ["000", "010", "000", "010", "000"], "/": ["001", "001", "010", "100", "100"],
    "+": ["000", "010", "111", "010", "000"], "-": ["000", "000", "111", "000", "000"],
    ".": ["000", "000", "000", "000", "010"],
    "A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
    "C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
    "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"], "J": ["001", "001", "001", "101", "010"],
    "K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
    "M": ["101", "111", "111", "101", "101"], "N": ["110", "101", "101", "101", "101"],
    "O": ["010", "101", "101", "101", "010"], "P": ["110", "101", "110", "100", "100"],
    "Q": ["010", "101", "101", "110", "011"], "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"], "V": ["101", "101", "101", "101", "010"],
    "W": ["101", "101", "111", "111", "101"], "X": ["101", "101", "010", "101", "101"],
    "Y": ["101", "101", "010", "010", "010"], "Z": ["111", "001", "010", "100", "111"],
}

ICON_PICK = [
    "..mmmmmm....",
    ".m......M...",
    "m....W...M..",
    ".....W....M.",
    ".....W......",
    ".....W......",
    ".....W......",
    ".....W......",
    ".....W......",
    "....WWW.....",
]
ICON_JUMP = ["...1...", "..111..", ".11111.", "1111111", "..111..", "..111..", "..111.."]
ICON_WOOD = ["..111..", ".12221.", "1223221", "1232321", "1223221", ".12221.", "..111.."]
ICON_STONE = ["..11...", ".1221..", "122211.", "1222221", "1222221", ".11111."]
ICON_GOLD = [".111.", "12221", "12321", "12221", ".111."]


def font_strip() -> Image.Image:
    img = Image.new("RGBA", (len(GLYPHS) * 4, 5), (0, 0, 0, 0))
    px = img.load()
    for i, ch in enumerate(GLYPHS):
        for y, row in enumerate(FONT[ch]):
            for x, bit in enumerate(row):
                if bit == "1":
                    px[i * 4 + x, y] = (255, 255, 255, 255)
    return img


def ring(radius: int, ring_color, fill_color, fill_alpha: int, ring_alpha: int = 235) -> Image.Image:
    size = radius * 2 + 3
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = radius + 1
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d < radius - 1.0:
                px[x, y] = fill_color + (fill_alpha,)
            elif d < radius + 0.4:
                px[x, y] = ring_color + (ring_alpha,)
            elif d < radius + 1.4:
                px[x, y] = OUT + (int(ring_alpha * 0.8),)
    return img


def slot(selected: bool) -> Image.Image:
    s = 20
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = img.load()
    for y in range(s):
        for x in range(s):
            edge = x in (0, s - 1) or y in (0, s - 1)
            border = x in (1, s - 2) or y in (1, s - 2)
            if edge:
                c, a = (P["y0"] if selected else OUT), 255
            elif border:
                c, a = (P["y1"] if selected else (P["w1"] if (x == 1 or y == 1) else P["w2"])), 235
            else:
                c, a = P["ui_dark"], 190
            px[x, y] = c + (a,)
    for x, y in ((1, 1), (s - 2, 1), (1, s - 2), (s - 2, s - 2)):
        px[x, y] = (P["y0"] if selected else P["m1"]) + (255,)
    return img


def icon(rows: list[str], colors: dict) -> Image.Image:
    img = grid_image(rows, colors)
    pad = Image.new("RGBA", (img.width + 2, img.height + 2), (0, 0, 0, 0))
    pad.alpha_composite(img, (1, 1))
    return outline(pad)


def app_icon() -> Image.Image:
    rows = [
        "................................",
        "................................",
        "...................T............",
        "...................Trrrr........",
        "...................Trrrrrr......",
        "...................Trrrr........",
        "...................T............",
        "...........bb..bb..bb..bb.......",
        "...........bb..bb..bb..bb.......",
        "...........bbbbbbbbbbbbbb.......",
        "...........bBBbbbbbbBBbbb.......",
        "...........bbbbbbbbbbbbbb.......",
        "...........bbbbBBbbbbbbbb.......",
        "...........bbbbbbbbbbbbbb.......",
        "...........bbbbbkkbbbbbbb.......",
        "...........bbbbkkkkbbbbbb.......",
        ".....bb.bb.bbbbkkkkbbbbbb.bb.bb.",
        ".....bbbbb.bbbbbbbbbbbbbb.bbbbb.",
        ".....bBbbb.bbBbbbbbbbbBbb.bbbBb.",
        ".....bbbbbbbbbbbbbbbbbbbbbbbbbb.",
        ".....bbbBbbbbbbbbbbbbbbbbbbBbbb.",
        ".....bbbbbbbbbbbbwwwwbbbbbbbbbb.",
        ".....bbbbbbbbbbbwwwwwwbbbbbbbbb.",
        ".....bbBbbbbbbbbwwwwwwbbbbBbbbb.",
        "..gggbbbbbbbbbbbwwwwwwbbbbbbbbbgg",
        ".ggggggggggggggggggggggggggggggg",
        "gggGGgggggGGggggggggGGggggggGGgg",
        "dddddddddddddddddddddddddddddddd",
        "ddDddddDdddddDdddddddDddddDddddd",
        "dddddddddddddddddddddddddddddddd",
        "dDddddddddDdddddddDddddddddDdddd",
        "dddddddddddddddddddddddddddddddd",
    ]
    colors = {
        "T": P["w2"], "r": TEAM["red"]["r"], "b": P["b1"], "B": P["b2"], "k": OUT,
        "w": P["w1"], "g": P["g1"], "G": P["g0"], "d": P["d1"], "D": P["d2"],
    }
    base = Image.new("RGBA", (32, 32), P["sky3"] + (255,))
    px = base.load()
    for y in range(32):
        c = P["sky2"] if y < 10 else P["sky3"] if y < 20 else P["sky4"]
        for x in range(32):
            px[x, y] = c + (255,)
    sprite = outline(grid_image(rows, colors, 32))
    base.alpha_composite(sprite)
    return base.resize((192, 192), Image.NEAREST)


def build() -> list[str]:
    items = {
        "font.png": font_strip(),
        "btn_action.png": ring(20, P["y0"], (60, 40, 44), 150),
        "btn_small.png": ring(14, P["m1"], (36, 30, 44), 140),
        "joy_base.png": ring(24, P["m1"], (30, 26, 40), 70, 150),
        "joy_knob.png": ring(10, P["m0"], P["m2"], 160, 220),
        "slot.png": slot(False),
        "slot_selected.png": slot(True),
        "icon_pick.png": icon(ICON_PICK, {"m": P["m1"], "M": P["m2"], "W": P["w1"]}),
        "icon_jump.png": icon(ICON_JUMP, {"1": P["ui_text"]}),
        "icon_wood.png": icon(ICON_WOOD, {"1": P["w2"], "2": P["w1"], "3": P["w0"]}),
        "icon_stone.png": icon(ICON_STONE, {"1": P["s2"], "2": P["s0"]}),
        "icon_gold.png": icon(ICON_GOLD, {"1": P["y2"], "2": P["y0"], "3": (255, 250, 220)}),
    }
    for name, img in items.items():
        save(img, UI_DIR / name)
    save(app_icon(), OUT_DIR / "icon.png")
    return list(items) + ["icon.png"]


if __name__ == "__main__":
    print(build())
