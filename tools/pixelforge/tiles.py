"""Terrain atlas: 17 materials x 3 variants x 16 edge masks of 8x8 tiles.

Atlas layout (read by game/presentation/terrain_view.gd):
  column = edge mask (bit 1 up, 2 right, 4 down, 8 left exposed)
  row    = material_index * VARIANTS + variant
The material order must match KFBlocks.ATLAS_ROW in game/content/blocks.gd.
"""
from __future__ import annotations

import random
import zlib

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, Color, darker, lerp, save, tile_to_image

T = 8
VARIANTS = 3
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8
MATERIALS = [
    "dirt", "stone", "bedrock", "gold_ore", "wood_block", "stone_block",
    "platform", "ladder", "trunk", "leaves", "dirt_wall", "stone_wall",
    "rope", "scaffold", "keystone", "door_red", "door_blue", "throne",
]
NATURAL = {"dirt", "stone", "bedrock", "gold_ore"}
Tile = list[list[Color | None]]


def fill(c: Color | None) -> Tile:
    return [[c] * T for _ in range(T)]


def base_dirt(rng: random.Random) -> Tile:
    t = fill(P["d1"])
    for y in range(T):
        for x in range(T):
            r = rng.random()
            t[y][x] = P["d0"] if r < 0.12 else P["d2"] if r < 0.26 else P["d1"]
    for _ in range(2):
        x, y = rng.randrange(T - 1), rng.randrange(T)
        t[y][x], t[y][x + 1] = P["s1"], P["s2"]
    return t


def base_stone(rng: random.Random, dark: bool = False) -> Tile:
    a, b, c, d = (P["s2"], P["s3"], P["s1"], OUT) if dark else (P["s1"], P["s2"], P["s0"], P["s3"])
    t = fill(a)
    for y in range(T):
        for x in range(T):
            r = rng.random()
            if r < 0.10:
                t[y][x] = c
            elif r < 0.24:
                t[y][x] = b
    x, y = rng.randrange(T), 0
    for _ in range(6):
        t[y][x] = d
        x = max(0, min(T - 1, x + rng.choice((-1, 0, 1))))
        y = min(T - 1, y + 1)
    return t


def base_gold(rng: random.Random) -> Tile:
    t = base_stone(rng)
    for _ in range(3):
        gx, gy = rng.randrange(1, T - 1), rng.randrange(1, T - 1)
        t[gy][gx] = P["y0"]
        t[gy][gx - 1] = P["y1"]
        t[gy + 1][gx] = P["y2"]
    return t


def base_brick(rng: random.Random) -> Tile:
    t = fill(P["b1"])
    for y in range(T):
        row, yy = y // 4, y % 4
        for x in range(T):
            xx = (x + (0 if row == 0 else 4)) % T
            if yy == 3 or xx == T - 1:
                c = P["b3"]
            elif yy == 0 or xx == 0:
                c = P["b0"]
            elif yy == 2:
                c = P["b2"]
            else:
                c = P["b1"] if rng.random() > 0.15 else P["b2"]
            t[y][x] = c
    return t


def base_wood(rng: random.Random) -> Tile:
    t = fill(P["w1"])
    for y in range(T):
        row, yy = y // 4, y % 4
        seam = 5 if row == 0 else 2
        for x in range(T):
            if yy == 3 or x == seam:
                c = P["w3"]
            elif yy == 0:
                c = P["w0"]
            else:
                c = P["w2"] if rng.random() < 0.18 else P["w1"]
            t[y][x] = c
    t[1][1] = P["m2"]
    t[5][6] = P["m2"]
    return t


def natural_edges(t: Tile, mask: int, grass: bool, rng: random.Random) -> Tile:
    t = [row[:] for row in t]
    if grass and mask & UP:
        for x in range(T):
            t[0][x] = P["g0"] if rng.random() < 0.4 else P["g1"]
            t[1][x] = P["g1"] if rng.random() < 0.65 else P["g2"]
            if rng.random() < 0.55:
                t[2][x] = P["g2"]
            if rng.random() < 0.2:
                t[3][x] = P["g2"]
        for side, col in ((LEFT, 0), (RIGHT, T - 1)):
            if mask & side:
                for y in range(3):
                    t[y][col] = P["g2"]
    for side, cells in (
        (UP, [(x, 0) for x in range(T)]),
        (DOWN, [(x, T - 1) for x in range(T)]),
        (LEFT, [(0, y) for y in range(T)]),
        (RIGHT, [(T - 1, y) for y in range(T)]),
    ):
        if mask & side and not (side == UP and grass):
            for x, y in cells:
                if t[y][x] is not None:
                    t[y][x] = darker(t[y][x], 0.62)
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
                t[1][x] = lerp(t[1][x], (255, 255, 255), 0.18)
    if mask & DOWN:
        for x in range(T):
            t[T - 1][x] = OUT
    if mask & LEFT:
        for y in range(T):
            t[y][0] = OUT
    if mask & RIGHT:
        for y in range(T):
            t[y][T - 1] = OUT
    return t


def platform_tile(mask: int) -> Tile:
    t = fill(None)
    for x in range(T):
        t[0][x], t[1][x], t[2][x], t[3][x] = OUT, P["w0"], P["w1"], P["w3"]
    t[2][3] = P["w2"]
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


def trunk_tile(mask: int, rng: random.Random) -> Tile:
    t = fill(None)
    for y in range(T):
        t[y][1], t[y][6] = OUT, OUT
        t[y][2] = P["w3"]
        t[y][3] = P["w2"]
        t[y][4] = P["w1"] if (y + rng.randrange(2)) % 3 else P["w0"]
        t[y][5] = P["w2"]
    if mask & DOWN:
        t[T - 1][0], t[T - 1][1], t[T - 2][0] = OUT, P["w3"], None
        t[T - 1][7], t[T - 1][6], t[T - 2][7] = OUT, P["w2"], None
    if mask & UP:
        for x in range(2, 6):
            t[0][x] = OUT
        t[1][3], t[1][4] = P["w0"], P["y1"]
    return t


def leaves_tile(mask: int, rng: random.Random) -> Tile:
    t = fill(None)
    for y in range(T):
        for x in range(T):
            shade = (x - y) * 0.4 + rng.uniform(-1.5, 1.5)
            t[y][x] = P["g0"] if shade > 1.8 else P["g1"] if shade > -1.6 else P["g2"]
    # carve rounded edges where the canopy ends
    for side, cells in (
        (UP, lambda i: (i, 0)), (DOWN, lambda i: (i, T - 1)),
        (LEFT, lambda i: (0, i)), (RIGHT, lambda i: (T - 1, i)),
    ):
        if mask & side:
            for i in range(T):
                x, y = cells(i)
                if rng.random() < 0.7 or i in (0, T - 1):
                    t[y][x] = None
    for cond, pts in (
        (mask & UP and mask & LEFT, [(1, 0), (0, 1), (1, 1)]),
        (mask & UP and mask & RIGHT, [(6, 0), (7, 1), (6, 1)]),
        (mask & DOWN and mask & LEFT, [(0, 6), (1, 7), (1, 6)]),
        (mask & DOWN and mask & RIGHT, [(7, 6), (6, 7), (6, 6)]),
    ):
        if cond:
            for x, y in pts:
                t[y][x] = None
    # dark rim on the new boundary
    rim = [row[:] for row in t]
    for y in range(T):
        for x in range(T):
            if t[y][x] is None:
                continue
            for dx, dy, side in ((1, 0, RIGHT), (-1, 0, LEFT), (0, 1, DOWN), (0, -1, UP)):
                nx, ny = x + dx, y + dy
                inside = 0 <= nx < T and 0 <= ny < T
                if (inside and t[ny][nx] is None) or (not inside and mask & side):
                    rim[y][x] = P["g3"]
                    break
    return rim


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


def wall_tile(base: Tile) -> Tile:
    tint = (26, 22, 36)
    return [[None if c is None else lerp(tint, c, 0.5) for c in row] for row in base]


def stable_seed(*parts: object) -> int:
    """Python's hash() is salted per process; art must be reproducible."""
    return zlib.crc32(":".join(str(p) for p in parts).encode())


def make_tile(material: str, variant: int, mask: int) -> Tile:
    rng = random.Random(stable_seed(material, variant))
    edge_rng = random.Random(stable_seed(material, variant, mask))
    if material == "dirt":
        return natural_edges(base_dirt(rng), mask, True, edge_rng)
    if material == "stone":
        return natural_edges(base_stone(rng), mask, False, edge_rng)
    if material == "bedrock":
        return natural_edges(base_stone(rng, dark=True), mask, False, edge_rng)
    if material == "gold_ore":
        return natural_edges(base_gold(rng), mask, False, edge_rng)
    if material == "wood_block":
        return placed_edges(base_wood(rng), mask)
    if material == "stone_block":
        return placed_edges(base_brick(rng), mask)
    if material == "platform":
        return platform_tile(mask)
    if material == "ladder":
        return ladder_tile(mask)
    if material == "trunk":
        return trunk_tile(mask, rng)
    if material == "leaves":
        return leaves_tile(mask, edge_rng)
    if material == "dirt_wall":
        return wall_tile(base_dirt(rng))
    if material == "stone_wall":
        return wall_tile(base_stone(rng))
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
    raise ValueError(material)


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


def build() -> list[str]:
    atlas = Image.new("RGBA", (16 * T, len(MATERIALS) * VARIANTS * T), (0, 0, 0, 0))
    for mi, material in enumerate(MATERIALS):
        for v in range(VARIANTS):
            for mask in range(16):
                img = tile_to_image(make_tile(material, v, mask))
                atlas.alpha_composite(img, (mask * T, (mi * VARIANTS + v) * T))
    save(atlas, OUT_DIR / "terrain.png", preview_scale=4)
    save(crack_stages(), OUT_DIR / "cracks.png")
    return ["terrain.png", "cracks.png"]


if __name__ == "__main__":
    print(build())
