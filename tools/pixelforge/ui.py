"""UI kit: 3x5 pixel font, round touch buttons, joystick, hotbar slots, icons, app icon."""
from __future__ import annotations

import math

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, grid_image, outline, save

UI_DIR = OUT_DIR / "ui"

GLYPHS = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ!?',()%><="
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
    "!": ["010", "010", "010", "000", "010"], "?": ["110", "001", "010", "000", "010"],
    "'": ["010", "010", "000", "000", "000"], ",": ["000", "000", "000", "010", "100"],
    "(": ["001", "010", "010", "010", "001"], ")": ["100", "010", "010", "010", "100"],
    "%": ["101", "001", "010", "100", "101"], ">": ["100", "010", "001", "010", "100"],
    "<": ["001", "010", "100", "010", "001"],
    "=": ["000", "111", "000", "111", "000"],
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

HEART = [".11.11.", "1221221", "1222221", ".12221.", "..121..", "...1..."]
HEART_HALF = [".11.11.", "1223331", "1223331", ".12331.", "..131..", "...1..."]
HEART_EMPTY = [".11.11.", "1333331", "1333331", ".13331.", "..131..", "...1..."]

ICON_KNIGHT = [
    ".....yy.....",
    "...mmmmmm...",
    "..mmmmmmmM..",
    "..mmmmmmmMm.",
    "..MmkkkkkMm.",
    "..MmmmmmmM..",
    "..MMmmmmM...",
    "...MMMMMM...",
    "..nnnnnnnn..",
]
ICON_ARCHER = [
    "...hhhh..w..",
    "..hHHHHh.ww.",
    ".hHssssh..w.",
    ".hHsssesh.w.",
    ".hhssssh..w.",
    "..hhsss...w.",
    "..gggggg.ww.",
    ".gggggggg.w.",
]
ICON_BUILDER = [
    "....oooo....",
    "...oooooO...",
    "..oooooooO..",
    ".lllllllllO.",
    "..cssssss...",
    "..cssssess..",
    "..cssssss...",
    "...cccccc...",
    "..llllllll..",
]
ICON_SWORD = [
    ".......mM",
    "......mM.",
    ".....mM..",
    "....mM...",
    ".y.mM....",
    "..yM.....",
    "..yy.....",
    ".w..y....",
    "w........",
]
ICON_BOW = [
    "..ww.....",
    ".w..s....",
    "w....s...",
    "w.....s..",
    "w.....s..",
    "w....s...",
    ".w..s....",
    "..ww.....",
]
ICON_BOMB = ["....fY", "...k..", ".kkk..", "kgggk.", "kgGgk.", "kgggk.", ".kkk.."]
ICON_SHIELD = ["mmmmmm", "mrrrrm", "mryyrm", "mryyrm", "mrrrrm", ".mrrm.", "..mm.."]
ICON_DAGGER = ["....m", "...mM", "..mM.", ".yM..", "y.y..", ".w..."]
ICON_HAMMER = ["mmmmm", "mmmmm", "..w..", "..w..", "..w..", "..w.."]
ICON_RUSH = ["..mmmmmm", "1.mrrrrm", "..mryyrm", "11mryyrm", "..mrrrrm", "1..mrrm.", "....mm.."]
ICON_ROPE = ["..www..", ".w...w.", ".w.....", "..www..", ".....w.", ".w...w.", "..www..", "...w...", "...w..."]
ICON_SCAFFOLD = ["wwwwwwww", "WWWWWWWW", "w.w..w.w", ".w.ww.w.", "w.w..w.w"]
ICON_TOWER = ["c.c", "ccc", "c.c", "ccc", "c.c", "ccc", "c.c"]
ICON_GATE = ["c...", "cccc", "cccc", "cddc", "cddc", "cddc"]
ICON_WALL = ["c.c.c", "ccccc", "ccccc"]
ICON_FLAG = ["y......", "wrrrr..", "wrrrrr.", "wrrrr..", "w......", "w......", "w......"]
ICON_KILL = ["m...m", ".m.m.", "..m..", ".w.w.", "w...w"]


def font_strip() -> Image.Image:
    img = Image.new("RGBA", (len(GLYPHS) * 4, 5), (0, 0, 0, 0))
    px = img.load()
    for i, ch in enumerate(GLYPHS):
        for y, row in enumerate(FONT[ch]):
            for x, bit in enumerate(row):
                if bit == "1":
                    px[i * 4 + x, y] = (255, 255, 255, 255)
    return img


def font_outline_strip() -> Image.Image:
    """Each glyph's 1 px outline baked into a 5x7 cell (glyph at 1,1), so text
    needs one outline draw per glyph instead of four."""
    img = Image.new("RGBA", (len(GLYPHS) * 5, 7), (0, 0, 0, 0))
    px = img.load()
    for i, ch in enumerate(GLYPHS):
        for y, row in enumerate(FONT[ch]):
            for x, bit in enumerate(row):
                if bit != "1":
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    px[i * 5 + 1 + x + dx, 1 + y + dy] = (255, 255, 255, 255)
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
        "font_outline.png": font_outline_strip(),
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
        "heart_full.png": icon(HEART, {"1": (122, 30, 44), "2": (236, 72, 72)}),
        "heart_half.png": icon(HEART_HALF, {"1": (122, 30, 44), "2": (236, 72, 72), "3": (64, 44, 56)}),
        "heart_empty.png": icon(HEART_EMPTY, {"1": (90, 40, 52), "3": (52, 38, 48)}),
        "class_knight.png": icon(ICON_KNIGHT, {"y": P["y0"], "m": P["m1"], "M": P["m2"], "k": OUT, "n": P["s1"]}),
        "class_archer.png": icon(ICON_ARCHER, {"h": P["h1"], "H": P["h0"], "s": P["k0"], "e": OUT, "g": P["h0"], "w": P["w1"]}),
        "class_builder.png": icon(ICON_BUILDER, {"o": P["y1"], "O": P["y2"], "l": P["l1"], "c": P["hair"], "s": P["k0"], "e": OUT}),
        "icon_sword.png": icon(ICON_SWORD, {"m": P["m0"], "M": P["m2"], "y": P["y1"], "w": P["w2"]}),
        "icon_bow.png": icon(ICON_BOW, {"w": P["w1"], "s": (232, 226, 210)}),
        "icon_bomb.png": icon(ICON_BOMB, {"k": (40, 36, 50), "g": (66, 62, 80), "G": (120, 118, 140), "Y": P["f0"], "f": P["f1"]}),
        "icon_shield.png": icon(ICON_SHIELD, {"m": P["m1"], "r": P["m2"], "y": P["y1"]}),
        "icon_dagger.png": icon(ICON_DAGGER, {"m": P["m0"], "M": P["m2"], "y": P["y1"], "w": P["w2"]}),
        "icon_hammer.png": icon(ICON_HAMMER, {"m": P["m1"], "w": P["w1"]}),
        "icon_rush.png": icon(ICON_RUSH, {"m": P["m1"], "r": P["m2"], "y": P["y1"], "1": P["ui_text"]}),
        "icon_rope.png": icon(ICON_ROPE, {"w": (217, 190, 130)}),
        "icon_scaffold.png": icon(ICON_SCAFFOLD, {"w": P["w0"], "W": P["w2"]}),
        "icon_bp_tower.png": icon(ICON_TOWER, {"c": (150, 210, 240)}),
        "icon_bp_gate.png": icon(ICON_GATE, {"c": (150, 210, 240), "d": P["w1"]}),
        "icon_bp_wall.png": icon(ICON_WALL, {"c": (150, 210, 240)}),
        "icon_kill.png": icon(ICON_KILL, {"m": P["m0"], "w": P["w1"]}),
        "btn_tiny.png": ring(11, P["m1"], (36, 30, 44), 140),
    }
    for team in TEAM:
        items[f"icon_flag_{team}.png"] = icon(ICON_FLAG, {"y": P["y0"], "w": P["w1"], "r": TEAM[team]["r"]})
    for name, img in items.items():
        save(img, UI_DIR / name)
    save(app_icon(), OUT_DIR / "icon.png")
    return list(items) + ["icon.png"]


if __name__ == "__main__":
    print(build())
