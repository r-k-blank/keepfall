#!/usr/bin/env python3
"""Keepfall art spike: one mock gameplay frame drawn entirely from code.

Validates the art pipeline assumption of the plan: 8x8 tiles, 16x24 characters
authored as text grids with per-layer auto-outline, team palette swap,
tile lighting and a pixel HUD. Output: 480x270 art pixels, upscaled x4.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image

W, H, T = 480, 270, 8
COLS, ROWS = W // T, (H + T - 1) // T


def C(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


OUT = C("1a1426")
P = {
    "sky": [C("2b3a67"), C("35508a"), C("4a6fa5"), C("6b93bf"), C("97b9d3"), C("c7dbe0")],
    "far": C("6f80a6"), "far_sh": C("5d6d94"), "snow": C("e4ebf2"),
    "hill": C("466f66"), "hill_dark": C("33574f"), "castle_far": C("566f8f"),
    "cloud": C("f4f6f4"), "cloud_sh": C("c9d6de"),
    "g0": C("9bd35a"), "g1": C("5fa847"), "g2": C("3a7a3f"), "g3": C("25503a"),
    "d0": C("a8744a"), "d1": C("7f5236"), "d2": C("5e3a2a"), "d3": C("3f2620"),
    "s0": C("a3a5b2"), "s1": C("7a7c8c"), "s2": C("5a5c6d"), "s3": C("3b3c4d"),
    "b0": C("e3d6b3"), "b1": C("bbac8c"), "b2": C("8d7f6b"), "b3": C("5c5150"),
    "w0": C("d99c5e"), "w1": C("a86c3e"), "w2": C("7a4a2e"), "w3": C("4f2f22"),
    "m0": C("eef1f6"), "m1": C("b4bccd"), "m2": C("7c8299"), "m3": C("50546d"),
    "k0": C("f2c39a"), "k1": C("c98d6c"),
    "y0": C("ffd75e"), "y1": C("d9a23a"), "y2": C("9a6a2a"),
    "f0": C("fff3a8"), "f1": C("ffb347"), "f2": C("e0582f"),
    "l0": C("8c6046"), "l1": C("5e3f30"), "boot": C("3f2a26"),
    "h0": C("6aa055"), "h1": C("41703f"), "hair": C("6b4630"),
    "smoke": C("8a8796"),
}
TEAM = {
    "red": {"r": C("e5574a"), "R": C("b23a3f"), "T": C("7a2537")},
    "blue": {"r": C("5a8fe6"), "R": C("3a63bf"), "T": C("283f85")},
}

AIR, DIRT, STONE, BRICK, WOOD, PLAT, LADDER, DOOR_R, DOOR_B, GOLD = range(10)
SOLID = {DIRT, STONE, BRICK, WOOD, GOLD, DOOR_R, DOOR_B}
NATURAL = {DIRT, STONE, GOLD}
BK_NONE, BK_CAVE, BK_BRICK, BK_WOOD = range(4)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def mul(c, f):
    return tuple(max(0, min(255, int(c[i] * f))) for i in range(3))


class Noise1D:
    def __init__(self, seed, scale):
        rng = random.Random(seed)
        self.v = [rng.random() for _ in range(512)]
        self.scale = scale

    def __call__(self, x):
        x = x / self.scale
        i = int(math.floor(x))
        f = x - i
        f = (1 - math.cos(f * math.pi)) * 0.5
        return self.v[i % 512] * (1 - f) + self.v[(i + 1) % 512] * f


# ----------------------------------------------------------------- tiles
def tile_dirt(rng):
    t = [[P["d1"]] * 8 for _ in range(8)]
    for y in range(8):
        for x in range(8):
            r = rng.random()
            t[y][x] = P["d0"] if r < 0.12 else P["d2"] if r < 0.26 else P["d1"]
    for _ in range(2):
        x, y = rng.randrange(7), rng.randrange(8)
        t[y][x] = P["s1"]
        t[y][x + 1] = P["s2"]
    return t


def tile_stone(rng, gold=False):
    t = [[P["s1"]] * 8 for _ in range(8)]
    for y in range(8):
        for x in range(8):
            r = rng.random()
            if r < 0.10:
                t[y][x] = P["s0"]
            elif r < 0.22:
                t[y][x] = P["s2"]
    x, y = rng.randrange(8), rng.randrange(8)
    for _ in range(5):
        t[y][x] = P["s3"]
        x = max(0, min(7, x + rng.choice((-1, 0, 1))))
        y = max(0, min(7, y + 1))
    if gold:
        for _ in range(3):
            gx, gy = rng.randrange(1, 7), rng.randrange(1, 7)
            t[gy][gx] = P["y0"]
            t[gy][gx - 1] = P["y1"]
            t[gy + 1][gx] = P["y2"]
    return t


def tile_brick(rng):
    t = [[P["b1"]] * 8 for _ in range(8)]
    for y in range(8):
        row, yy = y // 4, y % 4
        for x in range(8):
            xx = (x + (0 if row == 0 else 4)) % 8
            if yy == 3 or xx == 7:
                c = P["b3"]
            elif yy == 0 or xx == 0:
                c = P["b0"]
            elif yy == 2:
                c = P["b2"]
            else:
                c = P["b1"] if rng.random() > 0.15 else P["b2"]
            t[y][x] = c
    return t


def tile_wood(rng):
    t = [[P["w1"]] * 8 for _ in range(8)]
    for y in range(8):
        row, yy = y // 4, y % 4
        seam = 5 if row == 0 else 2
        for x in range(8):
            if yy == 3:
                c = P["w3"]
            elif x == seam:
                c = P["w3"]
            elif yy == 0:
                c = P["w0"]
            else:
                c = P["w2"] if rng.random() < 0.18 else P["w1"]
            t[y][x] = c
    t[1][1] = P["m2"]
    t[5][6] = P["m2"]
    return t


def tile_platform():
    t = [[None] * 8 for _ in range(8)]
    for x in range(8):
        t[0][x], t[1][x], t[2][x], t[3][x] = P["w0"], P["w1"], P["w2"], P["w3"]
    for bx in (1, 6):
        t[4][bx] = P["w2"]
        t[5][bx] = P["w3"]
    return t


def tile_ladder():
    t = [[None] * 8 for _ in range(8)]
    for y in range(8):
        t[y][1], t[y][6] = P["w1"], P["w2"]
    for ry in (1, 5):
        for x in range(2, 6):
            t[ry][x] = P["w0"]
        t[ry + 1][2] = P["w3"]
    return t


def tile_door(team):
    """8x16 team door; the emblem uses the team colour."""
    tc = TEAM[team]
    t = [[P["w1"]] * 8 for _ in range(16)]
    for y in range(16):
        for x in range(8):
            if x in (0, 7) or y == 0:
                t[y][x] = P["w3"]
            elif x % 3 == 0:
                t[y][x] = P["w2"]
            elif x % 3 == 1:
                t[y][x] = P["w0"] if y % 5 else P["w1"]
    for by in (3, 12):
        for x in range(1, 7):
            t[by][x] = P["m2"]
        t[by][1] = t[by][6] = P["m0"]
    for y in range(6, 10):
        for x in range(2, 6):
            t[y][x] = tc["r"] if (x + y) % 2 else tc["R"]
    t[8][6] = P["y0"]
    return t


def darken_tile(t, f=0.48, tint=(28, 24, 40)):
    return [[None if c is None else lerp(tint, c, f) for c in row] for row in t]


# ----------------------------------------------------------------- sprites
LEGEND_BASE = {
    "w": P["m0"], "m": P["m1"], "M": P["m2"], "n": P["m3"],
    "s": P["k0"], "S": P["k1"], "e": OUT,
    "l": P["l0"], "L": P["l1"], "b": P["boot"],
    "y": P["y0"], "Y": P["y1"], "W": P["w1"], "V": P["w0"],
    "H": P["h0"], "h": P["h1"], "c": P["hair"], "o": P["y1"], "O": P["y2"],
    "f": P["m0"],
}


def grid_image(rows, team):
    legend = dict(LEGEND_BASE)
    legend.update(TEAM[team])
    w = 14
    img = Image.new("RGBA", (w + 2, len(rows) + 2), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        if len(row) != w:
            print(f"warning: row {y} has width {len(row)}: {row!r}", file=sys.stderr)
        for x, ch in enumerate(row[:w]):
            if ch != ".":
                px[x + 1, y + 1] = legend[ch] + (255,)
    return img


def outline(img, color=OUT):
    out = img.copy()
    src, dst = img.load(), out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
                    dst[x, y] = color + (255,)
                    break
    return out


def character(layers, team, flip=False):
    """Layers are drawn back to front; each gets its own outline."""
    canvas = None
    for rows in layers:
        layer = outline(grid_image(rows, team))
        canvas = layer if canvas is None else Image.alpha_composite(canvas, layer)
    return canvas.transpose(Image.FLIP_LEFT_RIGHT) if flip else canvas


KNIGHT_SWORD = [
    "..............",
    "..............",
    "..............",
    "............w.",
    "............wm",
    "............wm",
    "............wm",
    "............wm",
    "............wm",
    "............wm",
    "............wm",
    "...........YYY",
    "............L.",
    "............L.",
    "............Y.",
] + ["." * 14] * 7
KNIGHT_BODY = [
    "......rR......",
    ".....rRR......",
    "....mwwwwm....",
    "...mwwwwwmm...",
    "...mmmmmmMM...",
    "...MmmMssss...",
    "...MmmMsses...",
    "...MMmMssss...",
    "....MMMSSs....",
    "..mmrrrrrrmm..",
    "..mMrrrrrrMm..",
    "...MrrrrrrRmm.",
    "...TrrrrrrRMm.",
    "...LLLYLLLRm..",
    "...TrrrrrrR...",
    "...TRrrrrRT...",
    "...TRRrrRRT...",
    "....nmm.mmn...",
    "....Mmm.mmM...",
    "....Mmm.mmM...",
    "....LLL.LLL...",
    "....LLLL.LLLL.",
]
KNIGHT_SHIELD = ["." * 14] * 10 + [
    "......MmmmM...",
    "......MrrrM...",
    "......MrYrM...",
    "......MYYYM...",
    "......MrYrM...",
    "......MrrrM...",
    ".......MrM....",
    "........M.....",
] + ["." * 14] * 4

ARCHER_QUIVER = ["." * 14] * 4 + [
    "..f.f.........",
    "..rfr.........",
    "..LL..........",
    "..LlL.........",
    "..LlL.........",
    "..LlL.........",
    "..LLL.........",
] + ["." * 14] * 11
ARCHER_BODY = [
    "..............",
    ".....HHH......",
    "....HHHHH.....",
    "...HHHHHHH....",
    "..HHHHHHHHH...",
    "..HhHHHssss...",
    "..HhHHHsses...",
    "..hHHHHssss...",
    "...hHHHSSs....",
    "...HHrrrrHH...",
    "...HrrrrrrH...",
    "...TrrrrrrRss.",
    "...TrrrrrrR...",
    "...LLLYLLL....",
    "...TrrrrrrR...",
    "...TRrrrrRR...",
    "...TRRrrRRT...",
    "....LLl.lLL...",
    "....LLl.lLL...",
    "....LLl.lLL...",
    "....bbb.bbb...",
    "....bbbb.bbbb.",
]
ARCHER_BOW = [
    "..............",
    "..............",
    "..............",
    "..............",
    "..............",
    "...........V..",
    "...........mW.",
    "...........m.W",
    "...........m.W",
    "...........m.W",
    "...........m.W",
    "...........m.L",
    "...........m.W",
    "...........m.W",
    "...........m.W",
    "...........mW.",
    "...........W..",
] + ["." * 14] * 5
BUILDER_BODY = [
    "..............",
    "..............",
    "....oooooO....",
    "...oooooooO...",
    "...rrrrrrrRr..",
    "...ccsssss....",
    "...ccssses....",
    "...ccssssss...",
    "....cccccc....",
    "...rrcccccr...",
    "...rrlllllr...",
    "...Rrlllllr...",
    "...Rrlllllr...",
    "...RLLYLLLR...",
    "...Rrlllllr...",
    "...RRlllllR...",
    "...TRlllllRT..",
    "....LLL.LLL...",
    "....LLL.LLL...",
    "....LLL.LLL...",
    "....bbb.bbb...",
    "....bbbb.bbbb.",
]
BUILDER_PICK = [
    "..............",
    "..............",
    "..........m...",
    ".........mmmM.",
    "........M.W..M",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........Ws..",
    "..........Ws..",
    "..........W...",
] + ["." * 14] * 9


def knight(team, flip=False):
    return character([KNIGHT_SWORD, KNIGHT_BODY, KNIGHT_SHIELD], team, flip)


def archer(team, flip=False):
    return character([ARCHER_QUIVER, ARCHER_BODY, ARCHER_BOW], team, flip)


def builder(team, flip=False):
    return character([BUILDER_BODY, BUILDER_PICK], team, flip)


# ----------------------------------------------------------------- world
def surface_row(c):
    if c <= 15 or c >= 44:
        return 22
    base = 23.6 + 1.4 * math.sin(c * 0.33) + 0.8 * math.sin(c * 0.71 + 1.3)
    return int(round(base))


def build_world():
    fg = [[AIR] * COLS for _ in range(ROWS)]
    bk = [[BK_NONE] * COLS for _ in range(ROWS)]
    rng = random.Random(7)
    n = Noise1D(3, 5.0)
    for c in range(COLS):
        s = surface_row(c)
        for r in range(s, ROWS):
            depth = r - s
            stone = depth >= 4 + int(n(c * 1.7) * 3)
            fg[r][c] = STONE if stone else DIRT
            bk[r][c] = BK_CAVE
    # cave with gold
    cx, cy, rx, ry = 30.5, 29.2, 7.5, 2.4
    for r in range(ROWS):
        for c in range(COLS):
            if ((c - cx) / rx) ** 2 + ((r - cy) / ry) ** 2 < 1.0:
                fg[r][c] = AIR
    for c, r in ((36, 27), (37, 28), (24, 30), (38, 30)):
        if fg[r][c] == STONE:
            fg[r][c] = GOLD
    # red castle: tower 3..7, wall 8..13
    for r in range(12, 22):
        for c in range(3, 8):
            fg[r][c] = BRICK if c in (3, 7) or r == 12 else AIR
            bk[r][c] = BK_BRICK
    for c in (3, 5, 7):
        fg[11][c] = BRICK
    for r in range(12, 22):
        fg[r][5] = LADDER
    for c in (4, 6):
        fg[16][c] = PLAT
    fg[20][7] = DOOR_R
    fg[21][7] = DOOR_R
    for r in range(18, 22):
        for c in range(8, 14):
            fg[r][c] = BRICK
    for c in (8, 10, 12):
        fg[17][c] = BRICK
    # blue wooden fort: wall 46..49 (damaged), tower 50..54
    for r in range(18, 22):
        for c in range(46, 50):
            fg[r][c] = WOOD
    for c, r in ((47, 18), (48, 18), (48, 19)):
        fg[r][c] = AIR
    for r in range(14, 22):
        for c in range(50, 55):
            fg[r][c] = WOOD if c in (50, 54) or r == 14 else AIR
            bk[r][c] = BK_WOOD
    for c in (51, 52, 53):
        fg[18][c] = PLAT
    fg[20][50] = DOOR_B
    fg[21][50] = DOOR_B
    return fg, bk


# ----------------------------------------------------------------- render helpers
def put(px, x, y, c, a=255):
    if 0 <= x < W and 0 <= y < H:
        if a >= 255:
            px[x, y] = c + (255,)
        else:
            o = px[x, y]
            t = a / 255.0
            px[x, y] = (int(o[0] + (c[0] - o[0]) * t), int(o[1] + (c[1] - o[1]) * t),
                        int(o[2] + (c[2] - o[2]) * t), 255)


def blit_tile(px, t, x0, y0):
    for y, row in enumerate(t):
        for x, c in enumerate(row):
            if c is not None:
                put(px, x0 + x, y0 + y, c)


def circle_fill(px, cx, cy, r, color, a=255):
    for y in range(int(cy - r), int(cy + r) + 1):
        for x in range(int(cx - r), int(cx + r) + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(px, x, y, color, a)


def draw_background(img):
    px = img.load()
    sky = P["sky"]
    band_h = 26
    for y in range(H):
        band = min(len(sky) - 1, y // band_h)
        nxt = min(len(sky) - 1, band + 1)
        local = y % band_h
        c = sky[band]
        for x in range(W):
            cc = c
            if local == band_h - 2 and (x + y) % 4 == 0:
                cc = sky[nxt]
            elif local == band_h - 1 and (x + y) % 2 == 0:
                cc = sky[nxt]
            px[x, y] = cc + (255,)
    # clouds
    for (cx, cy, s) in ((70, 38, 1.0), (250, 26, 1.3), (400, 50, 0.9)):
        for (ox, oy, r) in ((0, 0, 9), (11, -4, 11), (24, 0, 9), (12, 3, 9)):
            circle_fill(px, cx + ox * s, cy + oy * s, r * s, P["cloud"])
        for x in range(int(cx - 8 * s), int(cx + 32 * s)):
            for y in range(int(cy + 4 * s), int(cy + 10 * s)):
                if px[x, y][:3] == P["cloud"]:
                    put(px, x, y, P["cloud_sh"])
    # far mountains
    n1, n2, n4 = Noise1D(11, 38.0), Noise1D(12, 13.0), Noise1D(13, 9.0)
    tops = [int(118 - 46 * n1(x) - 12 * n2(x)) for x in range(W + 1)]
    for x in range(W):
        top = tops[x]
        lit = x > 0 and top <= tops[x - 1]
        snowline = int(86 + 7 * n4(x))
        for y in range(top, H):
            if y < snowline:
                c = P["snow"] if lit else P["cloud_sh"]
            elif y < top + 34:
                c = P["far"] if lit else P["far_sh"]
            else:
                c = P["far_sh"]
            px[x, y] = c + (255,)
    # far castle silhouette
    for (x0, w, h) in ((352, 8, 30), (362, 22, 18), (386, 7, 26), (395, 14, 16)):
        base = 132
        for x in range(x0, x0 + w):
            for y in range(base - h, base):
                px[x, y] = P["castle_far"] + (255,)
        for x in range(x0, x0 + w, 3):
            px[x, base - h - 1] = P["castle_far"] + (255,)
    # hills with tree line
    n3 = Noise1D(21, 30.0)
    for x in range(W):
        top = int(150 - 18 * n3(x) + 5 * math.sin(x * 0.05))
        bump = int(4 * abs(math.sin(x * 0.45)) + 3 * abs(math.sin(x * 0.17)))
        for y in range(top - bump, H):
            px[x, y] = (P["hill_dark"] if y < top else P["hill"]) + (255,)


def draw_tree(px, x0, ground):
    for y in range(ground - 20, ground):
        for x in range(x0 - 1, x0 + 2):
            put(px, x, y, P["w3"] if x == x0 - 1 else P["w2"])
    put(px, x0 - 2, ground - 1, P["w3"])
    put(px, x0 + 2, ground - 1, P["w2"])
    blobs = ((0, -26, 9), (-7, -20, 7), (7, -21, 7), (0, -33, 6), (-3, -16, 5), (4, -15, 5))
    pts = {}
    for (ox, oy, r) in blobs:
        for y in range(-r, r + 1):
            for x in range(-r, r + 1):
                if x * x + y * y <= r * r:
                    pts[(x0 + ox + x, ground + oy + y)] = (ox + x, oy + y - (-24))
    trng = random.Random(x0)
    for (x, y), (lx, ly) in sorted(pts.items()):
        shade = lx * 0.35 + ly * 0.55 + trng.uniform(-1.5, 1.5)
        c = P["g0"] if shade < -5 else P["g1"] if shade < 2.5 else P["g2"]
        put(px, x, y, c)
    for (x, y) in pts:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in pts and not (x0 - 1 <= x + dx <= x0 + 1 and y + dy > ground - 21):
                put(px, x + dx, y + dy, P["g3"])


def compute_light(fg, torches):
    # Sky light comes from the natural ground line, so buildings do not cast
    # shadows into the soil; it then decays into solid terrain and caves.
    L = [[0.0] * COLS for _ in range(ROWS)]
    for c in range(COLS):
        for r in range(min(ROWS, surface_row(c))):
            L[r][c] = 1.0
    for (tc, tr) in torches:
        L[tr][tc] = max(L[tr][tc], 1.0)
    for _ in range(14):
        changed = False
        for r in range(ROWS):
            for c in range(COLS):
                best = L[r][c]
                for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    rr, cc = r + dr, c + dc
                    if 0 <= rr < ROWS and 0 <= cc < COLS:
                        decay = 0.16 if fg[r][c] in SOLID else 0.07
                        v = L[rr][cc] - decay
                        if v > best:
                            best = v
                if best > L[r][c] + 1e-6:
                    L[r][c] = best
                    changed = True
        if not changed:
            break
    return L


def apply_light(img, L, torches):
    px = img.load()
    levels = (0.06, 0.16, 0.3, 0.46, 0.64, 0.82, 1.0)
    dark = (14, 11, 22)
    for y in range(H):
        for x in range(W):
            fx, fy = x / T - 0.5, y / T - 0.5
            c0, r0 = int(math.floor(fx)), int(math.floor(fy))
            tx, ty = fx - c0, fy - r0

            def g(r, c):
                r = max(0, min(ROWS - 1, r))
                c = max(0, min(COLS - 1, c))
                return L[r][c]

            v = (g(r0, c0) * (1 - tx) * (1 - ty) + g(r0, c0 + 1) * tx * (1 - ty)
                 + g(r0 + 1, c0) * (1 - tx) * ty + g(r0 + 1, c0 + 1) * tx * ty)
            q = levels[0]
            for lv in levels:
                if v + ((x + y) % 2) * 0.03 >= lv:
                    q = lv
            if q >= 1.0:
                continue
            o = px[x, y]
            c = lerp(dark, o[:3], q)
            warm = 0.0
            for (tc, tr) in torches:
                d = math.hypot(x - (tc * T + 4), y - (tr * T + 3))
                warm = max(warm, max(0.0, 1 - d / 60.0))
            if warm > 0:
                c = lerp(c, (255, 176, 90), min(0.35, warm * 0.45))
                c = tuple(min(255, int(c[i] + o[i] * warm * 0.35)) for i in range(3))
            px[x, y] = c + (255,)


# ----------------------------------------------------------------- HUD
DIGITS = {
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "111", "001", "111"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
    ":": ["0", "1", "0", "1", "0"],
}


def stamp(hud, rows, x0, y0, colors, outline_color=OUT, a=255):
    """rows of chars; colors maps char -> rgb. Adds a 1px outline."""
    px = hud.load()
    pts = {}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colors:
                pts[(x0 + x, y0 + y)] = colors[ch]
    if outline_color is not None:
        for (x, y) in list(pts):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in pts and 0 <= q[0] < W and 0 <= q[1] < H:
                    px[q] = outline_color + (a,)
    for (x, y), c in pts.items():
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c + (a,)


def text(hud, s, x, y, color=(250, 244, 230)):
    for ch in s:
        g = DIGITS[ch]
        stamp(hud, g, x, y, {"1": color})
        x += len(g[0]) + 2


def ring(hud, cx, cy, r, color, a, fill=None, fa=0):
    px = hud.load()
    for y in range(cy - r - 1, cy + r + 2):
        for x in range(cx - r - 1, cx + r + 2):
            d = math.hypot(x - cx, y - cy)
            if fill is not None and d < r - 1.2:
                px[x, y] = fill + (fa,)
            elif r - 1.2 <= d < r + 0.3:
                px[x, y] = color + (a,)
            elif r + 0.3 <= d < r + 1.3:
                px[x, y] = OUT + (int(a * 0.8),)


def frame(hud, x0, y0, w, h, a=215):
    px = hud.load()
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            edge = x in (x0, x0 + w - 1) or y in (y0, y0 + h - 1)
            border = x in (x0 + 1, x0 + w - 2) or y in (y0 + 1, y0 + h - 2)
            if edge:
                c = OUT
            elif border:
                c = P["w1"] if y in (y0 + 1,) or x == x0 + 1 else P["w2"]
            else:
                c = (36, 28, 38)
            px[x, y] = c + (a,)
    for (x, y) in ((x0 + 1, y0 + 1), (x0 + w - 2, y0 + 1), (x0 + 1, y0 + h - 2), (x0 + w - 2, y0 + h - 2)):
        px[x, y] = P["m1"] + (a,)


HEART = [".11.11.", "1211111", "1111111", ".11111.", "..111..", "...1..."]
HEART_HALF = [".11.33.", "1211333", "1111333", ".11133.", "..113..", "...3..."]
ICON_WOOD = ["..111..", ".12221.", "1223221", "1232321", "1223221", ".12221.", "..111.."]
ICON_STONE = ["..11...", ".1221..", "122211.", "1222221", "1222221", ".11111."]
ICON_COIN = [".111.", "12221", "12321", "12221", ".111."]
FLAG = ["1....", "1222.", "12222", "1222.", "1....", "1...."]
ICON_SWORD = ["......33", ".....333", "....333.", "...333..", "4.333...", ".443....", "..44....", ".4..4..."]
ICON_SHIELD = ["2222222", "2111112", "2131312", "2133312", ".21312.", "..212..", "...2..."]
ICON_UP = ["...1...", "..111..", ".11111.", "1111111", "..111..", "..111..", "..111.."]
ICON_DASH = ["1..11..", ".1..11.", "..1..11", ".1..11.", "1..11.."]
ICON_PICK = [".3333..", "3....3.", "...4...", "...4...", "...4...", "...4..."]
ICON_PAUSE = ["11.11", "11.11", "11.11", "11.11", "11.11"]
ICON_SCROLL = ["1111111", "1222221", "1233321", "1222221", "1233221", "1222221", "1111111"]


def draw_hud(base, fg, team="red"):
    hud = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hc = {"1": TEAM["red"]["r"], "2": (255, 230, 220), "3": (70, 50, 60)}
    for i in range(5):
        stamp(hud, HEART if i < 4 else HEART_HALF, 6 + i * 9, 5, hc)
    res = [(ICON_WOOD, {"1": P["w2"], "2": P["w1"], "3": P["w0"]}, "120"),
           (ICON_STONE, {"1": P["s2"], "2": P["s0"]}, "45"),
           (ICON_COIN, {"1": P["y2"], "2": P["y0"], "3": (255, 250, 220)}, "30")]
    x = 6
    for icon, cols, val in res:
        stamp(hud, icon, x, 16, cols)
        text(hud, val, x + len(icon[0]) + 3, 17)
        x += len(icon[0]) + 6 + len(val) * 5 + 4
    # score panel
    frame(hud, 206, 2, 68, 17)
    stamp(hud, FLAG, 213, 7, {"1": P["w2"], "2": TEAM["red"]["r"]})
    text(hud, "2:1", 228, 8)
    stamp(hud, FLAG, 258, 7, {"1": P["w2"], "2": TEAM["blue"]["r"]})
    text(hud, "4:12", 227, 22, (230, 222, 200))
    # minimap
    mx, my, mw, mh = W - 88, 3, 64, 20
    frame(hud, mx, my, mw, mh, 200)
    px = hud.load()
    for yy in range(mh - 4):
        for xx in range(mw - 4):
            c = int(xx / (mw - 4) * COLS)
            r = int(yy / (mh - 4) * ROWS)
            k = fg[r][c]
            if k in SOLID:
                col = P["b1"] if k == BRICK else P["w1"] if k == WOOD else P["d1"] if r < 26 else P["s2"]
                px[mx + 2 + xx, my + 2 + yy] = col + (220,)
    for (wx, team_) in ((26, "red"), (29, "blue"), (6, "red"), (51, "blue"), (45, "blue")):
        px[mx + 2 + int(wx / COLS * (mw - 4)), my + 2 + 9] = TEAM[team_]["r"] + (255,)
    ring(hud, W - 12, 12, 8, P["m1"], 210, (36, 28, 38), 170)
    stamp(hud, ICON_PAUSE, W - 14, 10, {"1": (240, 236, 226)})
    # joystick
    ring(hud, 42, 228, 24, P["m1"], 150, (30, 26, 40), 70)
    ring(hud, 49, 226, 10, P["m0"], 210, P["m2"], 150)
    # action buttons
    ring(hud, 444, 232, 18, P["y0"], 220, (60, 40, 40), 150)
    stamp(hud, ICON_SWORD, 440, 228, {"3": P["m0"], "4": P["y1"]})
    ring(hud, 405, 216, 11, P["m1"], 200, (36, 30, 44), 140)
    stamp(hud, ICON_SHIELD, 402, 213, {"1": TEAM["red"]["R"], "2": P["m1"], "3": P["y0"]})
    ring(hud, 410, 250, 11, P["m1"], 200, (36, 30, 44), 140)
    stamp(hud, ICON_UP, 407, 247, {"1": (240, 236, 226)})
    ring(hud, 448, 197, 9, P["m1"], 200, (36, 30, 44), 140)
    stamp(hud, ICON_DASH, 445, 195, {"1": (150, 220, 255)})
    for k in range(0, 140):  # cooldown arc on special
        ang = -math.pi / 2 + k / 140 * math.pi * 1.3
        px[int(448 + math.cos(ang) * 9), int(197 + math.sin(ang) * 9)] = (150, 220, 255, 255)
    # hotbar
    slots = 6
    sw, gap = 18, 2
    x0 = (W - (slots * sw + (slots - 1) * gap)) // 2
    y0 = 248
    brick = tile_brick(random.Random(1))
    wood = tile_wood(random.Random(2))
    for i in range(slots):
        sx = x0 + i * (sw + gap)
        frame(hud, sx, y0, sw, sw, 205)
        if i == 1:
            for k in range(sw):
                for (xx, yy) in ((sx + k, y0), (sx + k, y0 + sw - 1), (sx, y0 + k), (sx + sw - 1, y0 + k)):
                    px[xx, yy] = P["y0"] + (255,)
        cx, cy = sx + 5, y0 + 5
        if i == 0:
            stamp(hud, ICON_PICK, sx + 5, y0 + 6, {"3": P["m1"], "4": P["w1"]})
        elif i in (1, 2):
            t = wood if i == 1 else brick
            for yy in range(8):
                for xx in range(8):
                    px[cx + xx, cy + yy] = t[yy][xx] + (255,)
        elif i == 3:
            door = tile_door(team)
            for yy in range(0, 16, 2):
                for xx in range(0, 8, 2):
                    px[sx + 7 + xx // 2, y0 + 5 + yy // 2] = door[yy][xx] + (255,)
        elif i == 4:
            lad = tile_ladder()
            for yy in range(8):
                for xx in range(8):
                    if lad[yy][xx]:
                        px[cx + xx, cy + yy] = lad[yy][xx] + (255,)
        elif i == 5:
            stamp(hud, ICON_SCROLL, sx + 5, y0 + 5, {"1": P["w2"], "2": (232, 220, 186), "3": (70, 110, 190)})
    text(hud, "99", x0 + 1 * (sw + gap) + 8, y0 + 11)
    return Image.alpha_composite(base, hud)


# ----------------------------------------------------------------- scene
def render(out_dir):
    fg, bk = build_world()
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    draw_background(img)
    sky_copy = img.copy()
    px = img.load()
    rng = random.Random(5)
    cache = {}

    def tile(kind, c, r):
        key = (kind, (c * 7 + r * 13) % 4)
        if key not in cache:
            trng = random.Random(hash(key) & 0xFFFF)
            cache[key] = {
                DIRT: lambda: tile_dirt(trng), STONE: lambda: tile_stone(trng),
                GOLD: lambda: tile_stone(trng, True), BRICK: lambda: tile_brick(trng),
                WOOD: lambda: tile_wood(trng), PLAT: tile_platform, LADDER: tile_ladder,
            }[kind]()
        return cache[key]

    # back walls
    for r in range(ROWS):
        for c in range(COLS):
            b = bk[r][c]
            if b == BK_NONE or fg[r][c] in SOLID:
                continue
            base = {BK_CAVE: DIRT, BK_BRICK: BRICK, BK_WOOD: WOOD}[b]
            blit_tile(px, darken_tile(tile(base, c, r), 0.58 if b == BK_CAVE else 0.55), c * T, r * T)
    # trees behind
    draw_tree(px, 20 * T + 3, surface_row(20) * T)
    draw_tree(px, 39 * T + 2, surface_row(39) * T)
    draw_tree(px, 33 * T + 6, surface_row(33) * T)
    # solid tiles, platforms, ladders, doors
    for r in range(ROWS):
        for c in range(COLS):
            k = fg[r][c]
            if k == AIR:
                continue
            if k in (DOOR_R, DOOR_B):
                if r > 0 and fg[r - 1][c] == k:
                    continue
                blit_tile(px, tile_door("red" if k == DOOR_R else "blue"), c * T, r * T)
                continue
            blit_tile(px, tile(k, c, r), c * T, r * T)
    # edges, grass, rounded corners
    def solid(r, c):
        if r < 0 or c < 0 or c >= COLS:
            return False
        if r >= ROWS:
            return True
        return fg[r][c] in SOLID

    sky_px = sky_copy.load()
    for r in range(ROWS):
        for c in range(COLS):
            k = fg[r][c]
            if k not in SOLID or k in (DOOR_R, DOOR_B):
                continue
            x0, y0 = c * T, r * T
            up, dn, lf, rt = not solid(r - 1, c), not solid(r + 1, c), not solid(r, c - 1), not solid(r, c + 1)
            edge = OUT
            if up and k == DIRT and bk[r - 1][c] == BK_NONE if r > 0 else False:
                for x in range(8):
                    put(px, x0 + x, y0, P["g0"] if rng.random() < 0.35 else P["g1"])
                    put(px, x0 + x, y0 + 1, P["g1"] if rng.random() < 0.6 else P["g2"])
                    if rng.random() < 0.55:
                        put(px, x0 + x, y0 + 2, P["g2"])
                    if rng.random() < 0.2:
                        put(px, x0 + x, y0 + 3, P["g2"])
                    if rng.random() < 0.32:
                        put(px, x0 + x, y0 - 1, P["g1"])
                        if rng.random() < 0.3:
                            put(px, x0 + x, y0 - 2, P["g0"])
            elif up:
                for x in range(8):
                    put(px, x0 + x, y0, edge, 150)
            if dn:
                for x in range(8):
                    put(px, x0 + x, y0 + 7, edge, 170)
            if lf:
                for y in range(8):
                    put(px, x0, y0 + y, edge, 160)
            if rt:
                for y in range(8):
                    put(px, x0 + 7, y0 + y, edge, 160)
            if k in NATURAL:
                for (cond, (x, y)) in (((up and lf), (0, 0)), ((up and rt), (7, 0)),
                                        ((dn and lf), (0, 7)), ((dn and rt), (7, 7))):
                    if cond:
                        put(px, x0 + x, y0 + y, sky_px[x0 + x, y0 + y][:3] if bk[r][c] == BK_NONE else (30, 24, 34))

    # torch in the cave
    torches = [(27, 29)]
    tx, ty = 27 * T + 3, 29 * T
    for y in range(ty + 3, ty + 9):
        put(px, tx, y, P["w2"])
    for (x, y, c) in ((tx, ty + 2, P["f2"]), (tx, ty + 1, P["f1"]), (tx - 1, ty + 2, P["f1"]),
                      (tx + 1, ty + 2, P["f2"]), (tx, ty, P["f0"]), (tx, ty - 1, P["f1"])):
        put(px, x, y, c)

    # falling chunk + debris
    chunk = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    cpx = chunk.load()
    for (ox, oy) in ((0, 0), (8, 0), (8, 8)):
        t = tile_wood(random.Random(ox + oy))
        for yy in range(8):
            for xx in range(8):
                cpx[ox + xx, oy + yy] = t[yy][xx] + (255,)
    chunk = outline(chunk.crop((0, 0, 16, 16)).resize((16, 16)))
    img.alpha_composite(chunk, (47 * T - 2, 15 * T - 6))
    for (dx, dy, c) in ((-4, 4, P["w1"]), (-6, 9, P["w2"]), (19, 2, P["w0"]), (21, 8, P["w2"]),
                        (-2, 15, P["w3"]), (17, 15, P["w1"]), (6, -4, P["w0"])):
        put(px, 47 * T - 2 + dx, 15 * T - 6 + dy, c)
        put(px, 47 * T - 1 + dx, 15 * T - 6 + dy, c)
    for k in range(5):
        put(px, 47 * T + 2 + k * 3, 15 * T - 10 - (k % 2), (240, 240, 230), 140)
    for (cx, cy, r) in ((372, 150, 5), (382, 147, 4), (366, 146, 3)):
        circle_fill(px, cx, cy, r, (200, 190, 175), 120)

    # fire + smoke on the blue tower roof
    frng = random.Random(9)
    for x in range(51 * T, 54 * T):
        h = frng.randint(3, 9)
        top = 14 * T - 1
        for k in range(h):
            c = P["f2"] if k < h * 0.4 else P["f1"] if k < h * 0.8 else P["f0"]
            if abs(x - 52.5 * T) < 6 and k > h * 0.5:
                c = P["f0"]
            put(px, x, top - k, c)
    for (cx, cy, r, a) in ((420, 92, 5, 150), (426, 82, 6, 120), (418, 72, 7, 90), (430, 62, 7, 60)):
        circle_fill(px, cx, cy, r, P["smoke"], a)

    # characters
    def place(spr, cx, feet):
        img.alpha_composite(spr, (int(cx - spr.width / 2), int(feet - spr.height + 1)))

    ground = surface_row(26) * T
    place(knight("red"), 204, ground)
    place(knight("blue", flip=True), 222, surface_row(27) * T)
    for k in range(12):  # slash arc
        ang = -1.1 + k * 0.17
        x = int(212 + math.cos(ang) * 12)
        y = int(ground - 14 + math.sin(ang) * 12)
        put(px, x, y, (255, 252, 230), 230)
        put(px, x - 1, y, (255, 230, 160), 160)
    place(archer("red"), 4 * T + 4, 12 * T)
    place(archer("blue", flip=True), 51 * T + 3, 14 * T)
    place(builder("blue"), 45 * T, 22 * T)
    place(builder("red"), 33 * T, 31 * T)
    # ghost block preview
    gx, gy = 47 * T, 18 * T
    for k in range(8):
        if k % 2 == 0:
            for (x, y) in ((gx + k, gy), (gx + k, gy + 7), (gx, gy + k), (gx + 7, gy + k)):
                put(px, x, y, (255, 255, 255), 220)
    # arrow in flight
    ax, ay = 150, 122
    for k in range(8):
        put(px, ax + k, ay + (k // 6), P["w1"])
    put(px, ax + 8, ay + 1, P["m0"])
    put(px, ax + 9, ay + 1, P["m1"])
    put(px, ax - 1, ay - 1, (240, 240, 240))
    put(px, ax - 1, ay + 1, (240, 240, 240))
    # red banner on the tower
    for y in range(60, 88):
        put(px, 5 * T + 3, y, P["w2"])
    for y in range(61, 72):
        for x in range(5 * T + 4, 5 * T + 4 + 12 - (y - 61) // 3):
            put(px, x, y, TEAM["red"]["r"] if (x + y) % 5 else TEAM["red"]["R"])
    for y in range(103, 112):
        put(px, 52 * T, y - 40, P["w2"])
    for y in range(64, 71):
        for x in range(52 * T - 10 + (y - 64) // 3, 52 * T):
            put(px, x, y, TEAM["blue"]["r"])

    L = compute_light(fg, torches)
    apply_light(img, L, torches)
    final = draw_hud(img, fg)
    final.save(out_dir / "keepfall_mockup_1x.png")
    final.resize((W * 4, H * 4), Image.NEAREST).save(out_dir / "keepfall_mockup_4x.png")

    # sprite sheet preview at 8x
    sheet = Image.new("RGBA", (6 * 20, 26), (60, 70, 90, 255))
    for i, spr in enumerate((knight("red"), archer("red"), builder("red"),
                             knight("blue", True), archer("blue", True), builder("blue", True))):
        sheet.alpha_composite(spr, (2 + i * 20, 1))
    sheet.resize((sheet.width * 8, sheet.height * 8), Image.NEAREST).save(out_dir / "keepfall_sprites_8x.png")


if __name__ == "__main__":
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")
    out.mkdir(parents=True, exist_ok=True)
    render(out)
    print("ok")
