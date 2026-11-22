"""Siege engines, drawn in parts that game/presentation/machine_view.gd moves:
wheels roll, the catapult arm swings, the ballista bow aims and is drawn, the
ram's log strikes. Every part faces right; pivots are listed in machines.json
relative to the engine's bottom centre. Also boulders, bolts and icons.
"""
from __future__ import annotations

import json
import math

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, C, Color, grid_image, lerp, outline, save

UI_DIR = OUT_DIR / "ui"
W0, W1, W2, W3 = P["w0"], P["w1"], P["w2"], P["w3"]
I0, I1, I2, I3 = P["m0"], P["m1"], P["m2"], P["m3"]


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()

    def dot(self, x: int, y: int, c: Color) -> None:
        if 0 <= x < self.img.width and 0 <= y < self.img.height:
            self.px[x, y] = c + (255,)

    def rect(self, x: int, y: int, w: int, h: int, c: Color) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.dot(xx, yy, c)

    def beam(self, x: int, y: int, w: int, h: int) -> None:
        """Horizontal timber: lit top, dark bottom, a little grain."""
        for yy in range(h):
            for xx in range(w):
                c = W0 if yy == 0 else W3 if yy == h - 1 else W1
                if yy not in (0, h - 1) and (xx * 5 + yy * 3 + x) % 7 == 0:
                    c = W2
                self.dot(x + xx, y + yy, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: Color, thick: int = 1, hi: Color | None = None) -> None:
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / n)
            y = round(y0 + (y1 - y0) * i / n)
            for k in range(thick):
                self.dot(x + k, y, hi if hi is not None and k == 0 else c)

    def disc(self, cx: float, cy: float, r: float, c: Color) -> None:
        for y in range(self.img.height):
            for x in range(self.img.width):
                if math.hypot(x + 0.5 - cx, y + 0.5 - cy) <= r:
                    self.dot(x, y, c)

    def done(self) -> Image.Image:
        return outline(self.img)


def wheel(size: int) -> Image.Image:
    c = Canvas(size, size)
    mid = size / 2
    r = mid - 1.0
    c.disc(mid, mid, r, W2)
    c.disc(mid, mid, r - 1.2, W3)
    for k in range(4):
        a = k * math.pi / 4
        c.line(round(mid - 0.5 - math.cos(a) * (r - 1)), round(mid - 0.5 - math.sin(a) * (r - 1)),
               round(mid - 0.5 + math.cos(a) * (r - 1)), round(mid - 0.5 + math.sin(a) * (r - 1)), W1)
    c.disc(mid, mid, 1.3, I1)
    return c.done()


def catapult_base(team: str) -> Image.Image:
    c = Canvas(30, 20)
    red, dark = TEAM[team]["r"], TEAM[team]["R"]
    c.line(9, 12, 13, 3, W2, 2, W1)
    c.line(21, 12, 16, 3, W2, 2, W1)
    c.beam(11, 2, 8, 3)
    c.rect(12, 2, 1, 3, I2)
    c.rect(17, 2, 1, 3, I2)
    c.beam(2, 11, 26, 4)
    for x in (4, 14, 24):
        c.rect(x, 11, 2, 4, I2)
        c.dot(x, 12, I0)
    c.disc(25, 9.5, 2.4, I3)
    c.disc(25, 9.5, 1.2, I1)
    c.rect(3, 6, 1, 5, W3)
    c.rect(4, 6, 5, 2, red)
    c.rect(4, 8, 3, 1, dark)
    return c.done()


def catapult_arm() -> Image.Image:
    c = Canvas(28, 11)
    c.beam(2, 4, 18, 3)
    c.rect(4, 4, 2, 3, I2)
    c.rect(11, 4, 1, 3, (217, 190, 130))
    c.rect(19, 2, 7, 1, W1)
    c.rect(19, 8, 7, 1, W3)
    c.rect(25, 3, 1, 5, W2)
    c.rect(19, 3, 6, 5, W3)
    c.rect(18, 3, 1, 5, W1)
    return c.done()


def ballista_base(team: str) -> Image.Image:
    c = Canvas(24, 18)
    red = TEAM[team]["r"]
    c.line(11, 7, 5, 14, W2, 2, W1)
    c.line(11, 7, 17, 14, W2, 2, W1)
    c.beam(3, 13, 18, 3)
    c.rect(10, 4, 4, 10, W1)
    c.rect(10, 4, 1, 10, W0)
    c.rect(13, 4, 1, 10, W3)
    c.rect(10, 8, 4, 2, red)
    c.rect(9, 3, 6, 2, I1)
    c.rect(9, 4, 6, 1, I3)
    return c.done()


def ballista_bow(stage: int) -> Image.Image:
    """stage 0 empty, 1 loaded, 2 half drawn, 3 fully drawn."""
    c = Canvas(28, 21)
    mid = 10
    c.beam(3, mid - 1, 19, 4)
    c.rect(20, mid - 1, 2, 4, I2)
    bend = [0, 0, 1, 2][stage]
    for y in range(1, 20):
        t = (y - mid) / 9.0
        x = round(17 - bend * abs(t) * 2.0 - 3.2 * t * t)
        c.dot(x, y, W1)
        c.dot(x + 1, y, W0 if y < mid else W2)
    tip = round(17 - bend * 2.0 - 3.2)
    for y in (1, 19):
        c.dot(tip, y, I0)
        c.dot(tip - 1, y, I1)
    nock = [12, 12, 8, 5][stage]
    for side in (-1, 1):
        c.line(tip, mid + side * 9, nock, mid, (232, 226, 210))
    if stage > 0:
        c.line(nock, mid, 23, mid, W0)
        c.rect(22, mid - 1, 3, 3, I1)
        c.dot(25, mid, I0)
        c.dot(nock + 1, mid - 1, (232, 226, 210))
        c.dot(nock + 1, mid + 1, (232, 226, 210))
    return c.done()


def ram_frame(team: str) -> Image.Image:
    c = Canvas(34, 25)
    red, dark = TEAM[team]["r"], TEAM[team]["R"]
    for x in (6, 26):
        c.rect(x, 8, 2, 12, W1)
        c.rect(x + 1, 8, 1, 12, W3)
    c.beam(3, 18, 28, 3)
    for x in range(1, 33):
        edge = abs(x - 16.5) / 16.5
        top = int(1 + edge * 8)
        for y in range(top, 11 if edge < 0.92 else top + 2):
            shade = (x // 3) % 2
            base = lerp(red, dark, 0.25 if shade == 0 else 0.75)
            c.dot(x, y, lerp(base, (255, 255, 255), 0.25) if y == top else base)
    for x in range(2, 32, 4):
        c.dot(x, 10, P["y1"])
    c.rect(1, 9, 32, 1, W2)
    for x in (10, 22):
        for y in range(11, 15):
            c.dot(x, y, I1 if y % 2 else I3)
    return c.done()


def ram_log() -> Image.Image:
    c = Canvas(32, 9)
    c.rect(2, 2, 23, 5, W1)
    c.rect(2, 2, 23, 1, W0)
    c.rect(2, 6, 23, 1, W3)
    for x in (5, 12, 19):
        c.rect(x, 2, 1, 5, W3)
    c.rect(2, 2, 1, 5, W2)
    c.rect(24, 1, 5, 7, I2)
    c.rect(24, 1, 5, 1, I0)
    c.rect(24, 7, 5, 1, I3)
    c.rect(29, 3, 2, 3, I1)
    c.dot(30, 4, I0)
    return c.done()


def boulder() -> Image.Image:
    c = Canvas(9, 9)
    c.disc(4.5, 4.5, 3.4, P["s1"])
    for x, y, col in ((3, 2, P["s0"]), (2, 3, P["s0"]), (3, 3, P["s0"]), (5, 5, P["s2"]), (6, 4, P["s2"]), (5, 6, P["s2"]), (4, 6, P["s3"])):
        c.dot(x, y, col)
    return c.done()


def bolt() -> Image.Image:
    c = Canvas(17, 7)
    c.rect(2, 3, 11, 1, W0)
    c.rect(2, 4, 11, 1, W2)
    c.rect(13, 2, 2, 3, I1)
    c.dot(15, 3, I0)
    c.rect(1, 2, 3, 1, (232, 226, 210))
    c.rect(1, 5, 3, 1, (200, 190, 170))
    return c.done()


ICON_CATAPULT = [".mm.........", "m..ww.......", ".mm..ww.....", "......ww.w..", ".......wwW..", "......Wwww..", ".....W.ww.W.",
                 "..wwwwwwwwww", "..WWWWWWWWWW", "...oo....oo.", "..o..o..o..o", "...oo....oo."]
ICON_BALLISTA = ["....w.......", ".....w......", ".....sw.....", "....s..w....", "...s...w....", "wwwwwwwwwwmm", "...s...w....",
                 "....s..w....", ".....sw.....", "....Ww......", "...W..W.....", "..W....W...."]
ICON_RAM = ["......rr....", "....rrrrrr..", "..rrrrrrrrrr", ".RRRRRRRRRRR", "..W.......W.", "wwwwwwwwwwmm", "WWWWWWWWWWmM", "..W.......W.",
            "wwwwwwwwwwww", "..oo....oo..", ".o..o..o..o.", "..oo....oo.."]
ICON_HAND = ["...k.k......", "...kkk.k....", "...kkkkk....", ".k.kkkkkk...", ".kkkkkkkk...", ".kkkkkkkk...", "..kkkkkkK...",
             "...kkkkK....", "...KKKK....."]
ICON_COAL = ["..111..", ".12221.", "1222331", "1223331", "1233331", ".13331.", "..111.."]
ICON_IRON = [".......", "..1111.", ".122221", "1222231", "1111111", "1333331", "1111111"]


def icon(rows: list[str], colors: dict) -> Image.Image:
    w = max(len(r) for r in rows)
    img = grid_image([r.ljust(w, ".") for r in rows], colors)
    pad = Image.new("RGBA", (img.width + 2, img.height + 2), (0, 0, 0, 0))
    pad.alpha_composite(img, (1, 1))
    return outline(pad)


PIVOTS = {
    # machine-local offsets from the bottom centre (facing right)
    "catapult": {"base": [-15, -19], "arm": [-1, -13], "arm_pivot": [4, 5], "wheels": [[-8, -4], [9, -4]], "wheel": 10, "bucket": 19},
    "ballista": {"base": [-12, -17], "bow": [0, -12], "bow_pivot": [9, 10], "wheels": [[-6, -3], [6, -3]], "wheel": 8},
    "ram": {"base": [-17, -23], "log": [-14, -12], "wheels": [[-9, -4], [9, -4]], "wheel": 10},
}


def build() -> list[str]:
    items: dict[str, Image.Image] = {
        "wheel_10.png": wheel(10), "wheel_8.png": wheel(8), "catapult_arm.png": catapult_arm(), "ram_log.png": ram_log(),
        "boulder.png": boulder(), "bolt.png": bolt(),
    }
    sheet = Image.new("RGBA", (28 * 4, 21), (0, 0, 0, 0))
    for stage in range(4):
        sheet.alpha_composite(ballista_bow(stage), (stage * 28, 0))
    items["ballista_bow.png"] = sheet
    for team in TEAM:
        items[f"catapult_{team}.png"] = catapult_base(team)
        items[f"ballista_{team}.png"] = ballista_base(team)
        items[f"ram_{team}.png"] = ram_frame(team)
    for name, img in items.items():
        save(img, OUT_DIR / name, preview_scale=6 if "_red" in name else 0)
    wood = {"w": W1, "W": W2, "m": I1, "M": I2, "o": W2, "s": (232, 226, 210), "r": TEAM["red"]["r"], "R": TEAM["red"]["R"]}
    icons = {
        "icon_catapult.png": icon(ICON_CATAPULT, wood), "icon_ballista.png": icon(ICON_BALLISTA, wood),
        "icon_ram.png": icon(ICON_RAM, wood), "icon_hand.png": icon(ICON_HAND, {"k": P["k0"], "K": P["k1"]}),
        "icon_coal.png": icon(ICON_COAL, {"1": C("17151f"), "2": C("6a6a82"), "3": C("3a3848")}),
        "icon_iron.png": icon(ICON_IRON, {"1": C("5a6278"), "2": C("dfe5ee"), "3": C("a3acbd")}),
    }
    for name, img in icons.items():
        save(img, UI_DIR / name)
    (OUT_DIR / "machines.json").write_text(json.dumps(PIVOTS, indent=1), encoding="utf-8", newline="\n")
    return list(items) + [f"ui/{n}" for n in icons] + ["machines.json"]


if __name__ == "__main__":
    print(build())
