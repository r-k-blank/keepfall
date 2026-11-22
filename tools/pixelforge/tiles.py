"""Terrain atlas per biome: 28 materials x 8 variants x 16 edge masks of 8x8 tiles.

Atlas layout (read by game/presentation/terrain_view.gd):
  column = edge mask (bit 1 up, 2 right, 4 down, 8 left exposed)
  row    = material_index * VARIANTS + variant
  variant = set * 4 + (x & 1) + 2 * (y & 1): every material is painted on a
  16x16 toroidal macro texture (two sets), so rock and soil read as large
  shapes instead of per-tile noise.
The material order must match KFBlocks.ATLAS_ROW in game/content/blocks.gd.

foliage_<biome>.png holds 16x16 leaf clusters (row = lit/mid/dark, column =
variant) that the game draws over LEAVES cells so crowns look lush.
"""
from __future__ import annotations

import math
import random
import zlib
from contextlib import contextmanager

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, C, Color, darker, lerp, save, tile_to_image

T = 8
M = 16
VARIANTS = 8
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8
MATERIALS = [
    "dirt", "stone", "bedrock", "gold_ore", "wood_block", "stone_block",
    "platform", "ladder", "trunk", "leaves", "dirt_wall", "stone_wall",
    "rope", "scaffold", "keystone", "door_red", "door_blue", "throne",
    "coal_ore", "iron_ore", "crystal", "iron_block", "spikes_red", "spikes_blue", "torch", "keg",
    "brick_wall", "wood_wall",
]
Tile = list[list[Color | None]]

# Vegetation has its own keys (v*), so crowns and grass can differ per biome.
for _i in range(4):
    P.setdefault(f"v{_i}", P[f"g{_i}"])
P.setdefault("bark0", P["w1"])
P.setdefault("bark1", P["w2"])
P.setdefault("bark2", P["w3"])

BIOME_PALETTES: dict[str, dict[str, Color]] = {
    "greenvale": {
        "g0": C("a9dd62"), "g1": C("6bb84c"), "g2": C("41883f"), "g3": C("275339"),
        "v0": C("a2d85e"), "v1": C("62ad49"), "v2": C("3a7d41"), "v3": C("23503a"),
    },
    "emberwood": {
        "g0": C("e2bf62"), "g1": C("b98d43"), "g2": C("87602f"), "g3": C("553a28"),
        "v0": C("ffb54a"), "v1": C("e57a33"), "v2": C("b3472c"), "v3": C("742a2c"),
        "d0": C("ae7a55"), "d1": C("83553f"), "d2": C("613b30"), "d3": C("412723"),
        "bark0": C("a27a5c"), "bark1": C("75543f"), "bark2": C("4c352b"),
    },
    "frostpeak": {
        "g0": C("f7fbff"), "g1": C("dfe9f3"), "g2": C("b4c6da"), "g3": C("7f93b0"),
        "v0": C("eef6fb"), "v1": C("5f9484"), "v2": C("346458"), "v3": C("1f4141"),
        "d0": C("a08672"), "d1": C("78624f"), "d2": C("574438"), "d3": C("3a2e29"),
        "s0": C("aab6cc"), "s1": C("8190ab"), "s2": C("5e6b88"), "s3": C("3d4661"),
        "bark0": C("8f6b4f"), "bark1": C("664a37"), "bark2": C("413027"),
    },
    "sunscar": {
        "g0": C("ffe7a8"), "g1": C("efc878"), "g2": C("cf9d58"), "g3": C("a07545"),
        "v0": C("c4d65a"), "v1": C("86ab45"), "v2": C("577d3d"), "v3": C("365333"),
        "d0": C("e9c07c"), "d1": C("cf9f61"), "d2": C("ac7c4b"), "d3": C("7e583b"),
        "s0": C("d8a883"), "s1": C("b48364"), "s2": C("8b614f"), "s3": C("5e413c"),
        "bark0": C("b98a58"), "bark1": C("8e6641"), "bark2": C("5f4330"),
    },
    "gloomfen": {
        "g0": C("9aae5c"), "g1": C("6b8650"), "g2": C("4a6448"), "g3": C("2f4540"),
        "v0": C("8fae74"), "v1": C("5d8364"), "v2": C("3d5f56"), "v3": C("254045"),
        "d0": C("85735f"), "d1": C("64564a"), "d2": C("4a403b"), "d3": C("322c2d"),
        "s0": C("8c9a97"), "s1": C("687876"), "s2": C("4c5a5c"), "s3": C("323d43"),
        "bark0": C("7a6a5c"), "bark1": C("574b43"), "bark2": C("382f2f"),
    },
}
FOLIAGE_STYLE = {"greenvale": "round", "emberwood": "round", "frostpeak": "needle", "sunscar": "frond", "gloomfen": "droop"}


@contextmanager
def palette(biome: str):
    old = dict(P)
    P.update(BIOME_PALETTES[biome])
    try:
        yield
    finally:
        P.clear()
        P.update(old)


def biome_suffix(biome: str) -> str:
    return "" if biome == "greenvale" else f"_{biome}"


def stable_seed(*parts: object) -> int:
    """Python's hash() is salted per process; art must be reproducible."""
    return zlib.crc32(":".join(str(p) for p in parts).encode())


def fill(c: Color | None) -> Tile:
    return [[c] * T for _ in range(T)]


# ------------------------------------------------------------------ macro textures
def torus_noise(seed: int, cells: int) -> list[list[float]]:
    rng = random.Random(seed)
    v = [[rng.random() for _ in range(cells)] for _ in range(cells)]
    out = [[0.0] * M for _ in range(M)]
    step = M / cells
    for y in range(M):
        for x in range(M):
            fx, fy = x / step, y / step
            ix, iy = int(fx), int(fy)
            tx, ty = fx - ix, fy - iy
            tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
            a = v[iy % cells][ix % cells] * (1 - tx) + v[iy % cells][(ix + 1) % cells] * tx
            b = v[(iy + 1) % cells][ix % cells] * (1 - tx) + v[(iy + 1) % cells][(ix + 1) % cells] * tx
            out[y][x] = a * (1 - ty) + b * ty
    return out


def torus_points(seed: int, count: int, min_d: float) -> list[tuple[float, float]]:
    rng = random.Random(seed)
    pts: list[tuple[float, float]] = []
    for _ in range(600):
        if len(pts) >= count:
            break
        p = (rng.uniform(0, M), rng.uniform(0, M))
        if all(torus_d(p, q) >= min_d for q in pts):
            pts.append(p)
    return pts


def torus_d(a: tuple[float, float], b: tuple[float, float]) -> float:
    dx = abs(a[0] - b[0])
    dy = abs(a[1] - b[1])
    return math.hypot(min(dx, M - dx), min(dy, M - dy))


def macro_rock(seed: int, tones: tuple[Color, Color, Color, Color], count: int = 7, min_d: float = 4.2) -> Tile:
    """Rounded rocks: toroidal Voronoi cells lit from the upper left."""
    hi, mid, lo, gap = tones
    pts = torus_points(seed, count, min_d)
    rng = random.Random(seed + 7)
    tone = [rng.choice((mid, mid, lerp(mid, hi, 0.28), lerp(mid, lo, 0.4))) for _ in pts]
    out: Tile = [[mid] * M for _ in range(M)]
    for y in range(M):
        for x in range(M):
            p = (x + 0.5, y + 0.5)
            order = sorted((torus_d(p, q), i) for i, q in enumerate(pts))
            d1, i = order[0]
            edge = order[1][0] - d1
            qx = (p[0] - pts[i][0] + M / 2) % M - M / 2
            qy = (p[1] - pts[i][1] + M / 2) % M - M / 2
            if edge < 0.9:
                c = gap
            elif edge < 2.2 and qx + qy < -1.2:
                c = hi
            elif edge < 2.2 and qx + qy > 1.4:
                c = lo
            else:
                c = tone[i]
            out[y][x] = c
    return out


def macro_soil(seed: int) -> Tile:
    n = torus_noise(seed, 4)
    f = torus_noise(seed + 1, 8)
    rng = random.Random(seed + 2)
    out: Tile = [[P["d1"]] * M for _ in range(M)]
    for y in range(M):
        for x in range(M):
            v = n[y][x] * 0.65 + f[y][x] * 0.35
            out[y][x] = P["d0"] if v > 0.63 else P["d2"] if v < 0.4 else P["d1"]
    for _ in range(4):
        x, y = rng.randrange(M), rng.randrange(M)
        out[y][x] = P["s0"]
        out[y][(x + 1) % M] = P["s1"]
        out[(y + 1) % M][x] = P["s2"]
        out[(y + 1) % M][(x + 1) % M] = P["d3"]
    for _ in range(5):
        out[rng.randrange(M)][rng.randrange(M)] = P["d3"]
    return out


def macro_brick(seed: int) -> Tile:
    rng = random.Random(seed)
    out: Tile = [[P["b1"]] * M for _ in range(M)]
    for row in range(4):
        off = 0 if row % 2 == 0 else 4
        for col in range(2):
            base = rng.choice((P["b1"], P["b1"], lerp(P["b1"], P["b0"], 0.35), lerp(P["b1"], P["b2"], 0.4)))
            for yy in range(4):
                for xx in range(8):
                    x, y = (col * 8 + off + xx) % M, row * 4 + yy
                    if yy == 3 or xx == 7:
                        c = P["b3"]
                    elif yy == 0:
                        c = lerp(base, P["b0"], 0.7)
                    elif xx == 0:
                        c = lerp(base, P["b0"], 0.4)
                    elif yy == 2 and rng.random() < 0.7:
                        c = lerp(base, P["b2"], 0.5)
                    else:
                        c = base
                    out[y][x] = c
    return out


def macro_plank(seed: int) -> Tile:
    rng = random.Random(seed)
    out: Tile = [[P["w1"]] * M for _ in range(M)]
    for row in range(4):
        seam = (rng.randrange(3, 13) + row * 5) % M
        base = rng.choice((P["w1"], lerp(P["w1"], P["w0"], 0.25), lerp(P["w1"], P["w2"], 0.3)))
        grain = [rng.random() for _ in range(M)]
        for yy in range(4):
            for x in range(M):
                y = row * 4 + yy
                if yy == 3:
                    c = P["w3"]
                elif x == seam:
                    c = P["w3"]
                elif yy == 0:
                    c = lerp(base, P["w0"], 0.65)
                elif yy == 2 and grain[x] < 0.45:
                    c = lerp(base, P["w2"], 0.7)
                else:
                    c = base
                out[y][x] = c
        for nail in ((seam + 2) % M, (seam - 2) % M):
            out[row * 4 + 1][nail] = P["m2"]
    return out


def cut(macro: Tile, variant: int) -> Tile:
    qx, qy = (variant & 1) * T, ((variant >> 1) & 1) * T
    return [[macro[qy + y][qx + x] for x in range(T)] for y in range(T)]


def base_for(material: str, variant: int) -> Tile:
    group = variant // 4
    seed = stable_seed(material, group)
    if material == "dirt":
        return cut(macro_soil(seed), variant)
    if material == "stone":
        return cut(macro_rock(seed, (P["s0"], P["s1"], P["s2"], P["s3"])), variant)
    if material == "bedrock":
        return cut(macro_rock(seed, (P["s2"], P["s3"], OUT, OUT), 6, 4.8), variant)
    if material == "wood_block":
        return cut(macro_plank(seed), variant)
    if material == "stone_block":
        return cut(macro_brick(seed), variant)
    raise ValueError(material)


# ------------------------------------------------------------------ edges
def natural_edges(t: Tile, mask: int, grass: bool, rng: random.Random) -> Tile:
    t = [row[:] for row in t]
    for side, outer, inner in (
        (DOWN, [(x, T - 1) for x in range(T)], [(x, T - 2) for x in range(T)]),
        (LEFT, [(0, y) for y in range(T)], [(1, y) for y in range(T)]),
        (RIGHT, [(T - 1, y) for y in range(T)], [(T - 2, y) for y in range(T)]),
        (UP, [(x, 0) for x in range(T)], [(x, 1) for x in range(T)]),
    ):
        if not mask & side or (side == UP and grass):
            continue
        for x, y in outer:
            t[y][x] = darker(t[y][x], 0.5)
        for x, y in inner:
            if side == UP:
                t[y][x] = lerp(t[y][x], (255, 255, 255), 0.2)
            else:
                t[y][x] = darker(t[y][x], 0.82)
    if grass and mask & UP:
        for x in range(T):
            drip = rng.choice((2, 3, 3, 4, 4, 5))
            for y in range(drip):
                if y == 0:
                    c = P["g0"] if rng.random() < 0.62 else P["g1"]
                elif y == 1:
                    c = P["g1"] if rng.random() < 0.8 else P["g0"]
                elif y < drip - 1:
                    c = P["g1"] if rng.random() < 0.35 else P["g2"]
                else:
                    c = P["g2"] if rng.random() < 0.5 else P["g3"]
                t[y][x] = c
            if drip < T:
                t[drip][x] = darker(t[drip][x], 0.7)
        for side, col in ((LEFT, 0), (RIGHT, T - 1)):
            if mask & side:
                for y in range(1, 5):
                    t[y][col] = P["g1"] if y < 2 else P["g2"] if y < 4 else P["g3"]
    for cond, (x, y) in (
        (mask & UP and mask & LEFT, (0, 0)), (mask & UP and mask & RIGHT, (T - 1, 0)),
        (mask & DOWN and mask & LEFT, (0, T - 1)), (mask & DOWN and mask & RIGHT, (T - 1, T - 1)),
    ):
        if cond:
            t[y][x] = None
    return t


def placed_edges(t: Tile, mask: int) -> Tile:
    t = [row[:] for row in t]
    if mask & UP:
        for x in range(T):
            t[0][x] = OUT
            if t[1][x] is not None:
                t[1][x] = lerp(t[1][x], (255, 255, 255), 0.25)
    if mask & DOWN:
        for x in range(T):
            t[T - 1][x] = OUT
            if t[T - 2][x] is not None:
                t[T - 2][x] = darker(t[T - 2][x], 0.8)
    if mask & LEFT:
        for y in range(T):
            t[y][0] = OUT
    if mask & RIGHT:
        for y in range(T):
            t[y][T - 1] = OUT
    return t


# ------------------------------------------------------------------ special tiles
NUGGETS = {
    "gold_ore": ("ffe98a", "f2c14a", "b07a2a"),
    "coal_ore": ("6a6a82", "2c2a3a", "17151f"),
    "iron_ore": ("f0c3a4", "cf8f70", "85533f"),
    "crystal": ("e6fbff", "7fd0f5", "5a68d8"),
}


def ore_tile(material: str, variant: int, rng: random.Random) -> Tile:
    t = cut(macro_rock(stable_seed("stone", variant // 4), (P["s0"], P["s1"], P["s2"], P["s3"])), variant)
    hi, mid, lo = (C(h) for h in NUGGETS[material])
    if material == "crystal":
        for bx, by, h in ((rng.randrange(1, 3), 7, 5), (rng.randrange(4, 6), 7, 6)):
            for k in range(h):
                y = by - k
                w = 2 if k < h - 2 else 1
                for x in range(bx, bx + w):
                    if 0 <= x < T and 0 <= y < T:
                        t[y][x] = hi if x == bx and k > 0 else mid if k > 1 else lo
                if bx - 1 >= 0 and k < h - 1:
                    t[y][bx - 1] = darker(lo, 0.6)
        return t
    spots = [(2, 2), (5, 4), (2, 6)] if variant % 2 == 0 else [(5, 2), (2, 4), (5, 6)]
    for sx, sy in spots:
        x, y = sx + rng.choice((-1, 0)), sy + rng.choice((-1, 0))
        t[y][x], t[y][x + 1] = hi, mid
        t[y + 1][x], t[y + 1][x + 1] = mid, lo
        if x + 2 < T:
            t[y][x + 2] = mid
            t[y + 1][x + 2] = lo
        if y + 2 < T:
            t[y + 2][x] = lo
            t[y + 2][x + 1] = darker(P["s3"], 0.7)
        if x - 1 >= 0:
            t[y + 1][x - 1] = darker(P["s3"], 0.8)
    return t


def platform_tile(mask: int) -> Tile:
    t = fill(None)
    for x in range(T):
        t[0][x], t[1][x], t[2][x], t[3][x] = OUT, P["w0"], P["w1"], P["w3"]
    t[2][3] = P["w2"]
    t[1][5] = lerp(P["w0"], P["w1"], 0.5)
    if mask & LEFT:
        t[1][0] = t[2][0] = OUT
        t[4][1], t[5][1], t[6][1] = P["w2"], P["w2"], P["w3"]
    if mask & RIGHT:
        t[1][T - 1] = t[2][T - 1] = OUT
        t[4][T - 2], t[5][T - 2], t[6][T - 2] = P["w2"], P["w2"], P["w3"]
    return t


def ladder_tile(mask: int) -> Tile:
    t = fill(None)
    for y in range(T):
        t[y][1], t[y][2] = OUT, P["w1"]
        t[y][5], t[y][6] = P["w2"], OUT
    for ry in (1, 5):
        for x in range(3, 5):
            t[ry][x] = P["w0"]
            t[ry + 1][x] = P["w3"]
    if mask & UP:
        t[0][1], t[0][2], t[0][5], t[0][6] = None, OUT, OUT, None
    if mask & DOWN:
        t[T - 1][2], t[T - 1][5] = P["w3"], P["w3"]
    return t


def trunk_tile(mask: int, variant: int, rng: random.Random) -> Tile:
    t = fill(None)
    a, b, c = P["bark0"], P["bark1"], P["bark2"]
    for y in range(T):
        t[y][0], t[y][7] = None, None
        t[y][1], t[y][6] = OUT, OUT
        t[y][2] = c
        t[y][3] = b
        t[y][4] = a
        t[y][5] = b
    groove = variant % 4
    for y in range(T):
        if (y + groove) % 4 == 0:
            t[y][3] = c
        if (y + groove * 2) % 5 == 1:
            t[y][4] = lerp(a, (255, 255, 255), 0.18)
        if (y + groove) % 6 == 3:
            t[y][5] = c
    if variant % 8 == 5:
        t[3][3], t[3][4], t[4][3], t[4][4] = OUT, c, c, b   # a knot
    if mask & DOWN:
        t[T - 1][0], t[T - 1][1], t[T - 1][6], t[T - 1][7] = OUT, c, b, OUT
        t[T - 2][1], t[T - 2][6] = c, b
        t[T - 2][0], t[T - 2][7] = OUT, OUT
        t[T - 3][0], t[T - 3][7] = None, None
    if mask & UP:
        for x in range(2, 6):
            t[0][x] = OUT
        t[1][3], t[1][4] = P["w0"], P["y1"]
    return t


def leaves_tile(mask: int, rng: random.Random) -> Tile:
    """Dark filling behind the foliage clusters; exposed sides are pulled in."""
    t = fill(None)
    for y in range(T):
        for x in range(T):
            t[y][x] = P["v2"] if rng.random() < 0.4 else P["v3"]
    for side, line in (
        (UP, lambda i, k: (i, k)), (DOWN, lambda i, k: (i, T - 1 - k)),
        (LEFT, lambda i, k: (k, i)), (RIGHT, lambda i, k: (T - 1 - k, i)),
    ):
        if mask & side:
            for i in range(T):
                for k in range(2 if rng.random() < 0.6 else 3):
                    x, y = line(i, k)
                    t[y][x] = None
    return t


def rope_tile(mask: int) -> Tile:
    t = fill(None)
    light, dark = (217, 190, 130), (150, 118, 72)
    for y in range(T):
        t[y][3] = light if y % 3 else dark
        t[y][4] = dark if y % 3 else light
        t[y][2] = OUT
        t[y][5] = OUT
    if mask & UP:
        for x in range(1, 7):
            t[0][x] = OUT
        t[1][2], t[1][5] = light, light
    if mask & DOWN:
        t[T - 1][3], t[T - 1][4] = OUT, OUT
        t[T - 2][2], t[T - 2][5] = None, None
    return t


def scaffold_tile(mask: int) -> Tile:
    t = fill(None)
    for x in range(T):
        t[0][x], t[1][x], t[2][x] = OUT, P["w0"], P["w2"]
    for i in range(3, T):
        t[i][(i * 2 + 1) % T] = P["w2"]
        t[i][(T - i * 2 - 2) % T] = P["w3"]
    if mask & LEFT:
        t[1][0] = t[2][0] = OUT
    if mask & RIGHT:
        t[1][T - 1] = t[2][T - 1] = OUT
    return t


def keystone_tile(mask: int, rng: random.Random) -> Tile:
    t = fill(P["b1"])
    for y in range(T):
        for x in range(T):
            r = rng.random()
            t[y][x] = P["b0"] if r < 0.18 else P["b2"] if r < 0.3 else P["b1"]
    for x in range(T):
        t[3][x] = P["b2"]
    for x, y in ((3, 1), (4, 1), (2, 2), (5, 2), (3, 4), (4, 4), (2, 5), (5, 5), (3, 6), (4, 6)):
        t[y][x] = P["y1"]
    t[2][3], t[2][4], t[5][3], t[5][4] = P["y0"], P["y0"], P["y0"], P["y2"]
    return placed_edges(t, mask)


def door_tile(team: str, mask: int) -> Tile:
    band, band_dark = TEAM[team]["r"], TEAM[team]["R"]
    t = fill(P["w1"])
    for y in range(T):
        for x in range(T):
            t[y][x] = P["w1"] if (x // 2) % 2 == 0 else P["w2"]
            if x in (1, 3, 5) and y % 4 == 2:
                t[y][x] = P["w3"]
    for x in range(1, T - 1):
        t[3][x] = band
        t[4][x] = band_dark
    t[3][2], t[3][5] = P["m1"], P["m1"]
    if not mask & UP and not mask & DOWN:
        t[5][5], t[5][6] = P["m2"], P["m1"]
    return placed_edges(t, mask | LEFT | RIGHT)


def throne_tile(mask: int) -> Tile:
    """Gilded frame around crimson velvet; the top row gets a little crown."""
    t = fill(TEAM["red"]["R"])
    for y in range(T):
        for x in range(T):
            if (x + y) % 4 == 0:
                t[y][x] = TEAM["red"]["r"]
    for i in range(T):
        if mask & UP:
            t[0][i] = P["y1"]
            t[1][i] = P["y0"] if i % 2 == 0 else P["y1"]
        if mask & DOWN:
            t[T - 1][i] = P["y2"]
            t[T - 2][i] = P["y1"]
        if mask & LEFT:
            t[i][0] = P["y2"]
            t[i][1] = P["y1"]
        if mask & RIGHT:
            t[i][T - 1] = P["y2"]
            t[i][T - 2] = P["y1"]
    if mask & UP:
        for x in (2, 4, 6):
            t[0][x] = P["y0"]
    t[4][3], t[4][4], t[3][3], t[3][4] = P["y0"], P["y1"], P["y1"], P["y0"]
    return placed_edges(t, mask)


def iron_tile(variant: int, mask: int) -> Tile:
    t = fill(C("8f98ac"))
    for y in range(T):
        for x in range(T):
            if (x + y * 2 + variant) % 9 == 0:
                t[y][x] = C("9ea7ba")
            if (x * 2 - y + variant * 3) % 11 == 0:
                t[y][x] = C("7d869b")
    for i in range(T):
        t[0][i] = C("c4ccdb")
        t[i][0] = C("aab3c4")
        t[T - 1][i] = C("5a6278")
        t[i][T - 1] = C("6a7288")
    for x, y in ((1, 1), (6, 1), (1, 6), (6, 6)):
        t[y][x] = C("e6ebf3")
        t[min(T - 1, y + 1)][x] = C("5a6278")
    return placed_edges(t, mask)


SPIKES = ["........", ".#...#..", ".#...#.#", ".##.##.#", "o#o.#o##", "o#oo#o#o", "oo#oo#oo", "bbbbbbbb"]


def spikes_tile(team: str) -> Tile:
    key = {"#": C("eef1f6"), "o": C("8f98ac"), "b": TEAM[team]["R"], ".": None}
    t = [[key[ch] for ch in row] for row in SPIKES]
    for x in range(T):
        if x % 3 == 0:
            t[7][x] = TEAM[team]["r"]
    return t


def torch_tile() -> Tile:
    rows = ["........", "........", "...ff...", "..fFFf..", "...kk...", "...wW...", "...wW...", "...wW..."]
    key = {"f": P["f1"], "F": P["f0"], "k": C("4a3a34"), "w": P["w1"], "W": P["w3"], ".": None}
    return [[key[ch] for ch in row] for row in rows]


def keg_tile(mask: int) -> Tile:
    rows = [".oofoo..", "oWwwWwo.", "ommmmmo.", "oWwwwWo.", "oWwkwWo.", "ommmmmo.", "oWwwwWo.", ".ooooo.."]
    key = {"o": OUT, "w": P["w1"], "W": P["w2"], "m": P["m2"], "f": (217, 190, 130), "k": TEAM["red"]["r"], ".": None}
    return [[key[ch] for ch in row] for row in rows]


def wall_tile(base: Tile, strength: float = 0.5) -> Tile:
    tint = (24, 21, 36)
    return [[None if c is None else lerp(tint, c, strength) for c in row] for row in base]


def make_tile(material: str, variant: int, mask: int) -> Tile:
    rng = random.Random(stable_seed(material, variant))
    edge_rng = random.Random(stable_seed(material, variant, mask))
    if material == "dirt":
        return natural_edges(base_for("dirt", variant), mask, True, edge_rng)
    if material in ("stone", "bedrock"):
        return natural_edges(base_for(material, variant), mask, False, edge_rng)
    if material in NUGGETS:
        return natural_edges(ore_tile(material, variant, rng), mask, False, edge_rng)
    if material in ("wood_block", "stone_block"):
        return placed_edges(base_for(material, variant), mask)
    if material == "platform":
        return platform_tile(mask)
    if material == "ladder":
        return ladder_tile(mask)
    if material == "trunk":
        return trunk_tile(mask, variant, rng)
    if material == "leaves":
        return leaves_tile(mask, edge_rng)
    if material == "dirt_wall":
        return wall_tile(base_for("dirt", variant), 0.46)
    if material == "stone_wall":
        return wall_tile(base_for("stone", variant), 0.44)
    if material == "brick_wall":
        return wall_tile(base_for("stone_block", variant), 0.55)
    if material == "wood_wall":
        return wall_tile(base_for("wood_block", variant), 0.5)
    if material == "rope":
        return rope_tile(mask)
    if material == "scaffold":
        return scaffold_tile(mask)
    if material == "keystone":
        return keystone_tile(mask, rng)
    if material in ("door_red", "door_blue"):
        return door_tile(material[5:], mask)
    if material == "throne":
        return throne_tile(mask)
    if material == "iron_block":
        return iron_tile(variant, mask)
    if material in ("spikes_red", "spikes_blue"):
        return spikes_tile(material[7:])
    if material == "torch":
        return torch_tile()
    if material == "keg":
        return keg_tile(mask)
    raise ValueError(material)


# ------------------------------------------------------------------ foliage
FOLIAGE = 16
FOLIAGE_VARIANTS = 6


def foliage_cluster(style: str, tone: int, variant: int) -> Image.Image:
    """One leaf cluster. tone 0 = sunlit top, 1 = middle, 2 = shaded underside."""
    rng = random.Random(stable_seed("foliage", style, variant))
    s = FOLIAGE
    inside = [[False] * s for _ in range(s)]

    def disc(cx: float, cy: float, r: float) -> None:
        for y in range(s):
            for x in range(s):
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                    inside[y][x] = True

    if style in ("round", "droop"):
        ox, oy = rng.uniform(-1.4, 1.4), rng.uniform(-1.2, 1.2)
        disc(8 + ox, 8 + oy, rng.uniform(4.2, 5.0))
        for k in range(6):
            a = k * math.tau / 6 + rng.uniform(-0.5, 0.5)
            disc(8 + ox + math.cos(a) * 3.7, 8 + oy + math.sin(a) * 3.1, rng.uniform(1.9, 3.1))
        if style == "droop":
            for x in range(3, 13, 2):
                for y in range(10, 12 + rng.randrange(0, 4)):
                    if y < s:
                        inside[y][x] = True
    elif style == "needle":
        for tip_x, w, y0, y1 in ((8, 6.5, 2, 13), (4, 3.2, 6, 14), (12, 3.2, 6, 14)):
            for y in range(y0, y1):
                half = w * (y - y0 + 1) / (y1 - y0)
                for x in range(s):
                    if abs(x + 0.5 - tip_x) <= half - (0.8 if (y + x) % 3 == 0 else 0.0):
                        inside[y][x] = True
    else:  # frond
        for k, (dx, droop) in enumerate(((-1, 0.10), (1, 0.10), (-1, 0.02), (1, 0.02), (-1, 0.2), (1, 0.2))):
            for i in range(9):
                x = 8 + dx * i
                y = 6 + int(droop * i * i) - (2 if k in (2, 3) else 0) + (1 if i > 6 else 0)
                for yy in (y, y + 1):
                    if 0 <= x < s and 0 <= yy < s:
                        inside[yy][x] = True
        disc(8, 7, 2.2)

    ramp = {
        0: (P["v0"], P["v1"], P["v2"]),
        1: (lerp(P["v1"], P["v0"], 0.3), P["v1"], P["v2"]),
        2: (P["v1"], lerp(P["v1"], P["v2"], 0.65), P["v3"]),
    }[tone]
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = img.load()

    def has(x: int, y: int) -> bool:
        return 0 <= x < s and 0 <= y < s and inside[y][x]

    for y in range(s):
        for x in range(s):
            if not inside[y][x]:
                continue
            light = (8 - y) * 0.16 + (8 - x) * 0.07 + rng.uniform(-0.75, 0.75)
            c = ramp[0] if light > 0.55 else ramp[2] if light < -0.75 else ramp[1]
            # rims stay quiet inside a crown, or every cluster reads as a scale
            if not has(x, y - 1) or not has(x - 1, y):
                if tone == 0 or (tone == 1 and rng.random() < 0.3):
                    c = ramp[0]
            if not has(x, y + 1) or not has(x + 1, y):
                if tone == 2:
                    c = P["v3"]
                elif rng.random() < 0.6:
                    c = ramp[2]
            px[x, y] = c + (255,)
    # leaf marks: small light chevrons read as leaves from afar
    for _ in range(5 if style in ("round", "droop") else 3):
        x, y = rng.randrange(4, 12), rng.randrange(4, 12)
        if has(x, y) and has(x + 1, y) and has(x, y + 1):
            px[x, y] = ramp[0] + (255,)
            if has(x + 1, y + 1):
                px[x + 1, y + 1] = ramp[2] + (255,)
    if style == "needle" and tone == 0 and P["v0"][2] > 230:     # snow on top
        for x in range(s):
            for y in range(s):
                if has(x, y) and not has(x, y - 1):
                    for k in range(2):
                        if has(x, y + k):
                            px[x, y + k] = ((244, 249, 253) if k == 0 else (206, 222, 236)) + (255,)
    return img


def foliage_sheet(biome: str) -> Image.Image:
    sheet = Image.new("RGBA", (FOLIAGE * FOLIAGE_VARIANTS, FOLIAGE * 3), (0, 0, 0, 0))
    for tone in range(3):
        for v in range(FOLIAGE_VARIANTS):
            sheet.alpha_composite(foliage_cluster(FOLIAGE_STYLE[biome], tone, v), (v * FOLIAGE, tone * FOLIAGE))
    return sheet


def crack_stages() -> Image.Image:
    img = Image.new("RGBA", (T * 3, T), (0, 0, 0, 0))
    px = img.load()
    paths = [
        [(3, 2), (4, 3), (4, 4)],
        [(3, 2), (4, 3), (4, 4), (2, 1), (5, 5), (6, 5), (1, 4), (2, 4)],
        [(3, 2), (4, 3), (4, 4), (2, 1), (5, 5), (6, 5), (1, 4), (2, 4), (1, 0), (6, 6), (5, 2),
         (6, 1), (0, 5), (3, 6), (2, 7), (4, 5)],
    ]
    for stage, pts in enumerate(paths):
        for x, y in pts:
            px[stage * T + x, y] = OUT + (215,)
    return img


def build_atlas() -> Image.Image:
    atlas = Image.new("RGBA", (16 * T, len(MATERIALS) * VARIANTS * T), (0, 0, 0, 0))
    for mi, material in enumerate(MATERIALS):
        for v in range(VARIANTS):
            for mask in range(16):
                img = tile_to_image(make_tile(material, v, mask))
                atlas.alpha_composite(img, (mask * T, (mi * VARIANTS + v) * T))
    return atlas


def build() -> list[str]:
    written: list[str] = []
    for biome in BIOME_PALETTES:
        with palette(biome):
            suffix = biome_suffix(biome)
            save(build_atlas(), OUT_DIR / f"terrain{suffix}.png")
            save(foliage_sheet(biome), OUT_DIR / f"foliage{suffix}.png", preview_scale=4)
            written += [f"terrain{suffix}.png", f"foliage{suffix}.png"]
    save(crack_stages(), OUT_DIR / "cracks.png")
    return written + ["cracks.png"]


if __name__ == "__main__":
    print(build())
