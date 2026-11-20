"""Sky and seamless parallax layers (512 px period) for every biome.

Layers, far to near: sky gradient, sun, far clouds, far mountains, clouds,
mountains, treeline (with a distant keep) and hills. Each biome is a palette;
file names get a "_frost" suffix for Frostpeak. The bottom row of the treeline
and hills is a flat colour that game/presentation/background_view.gd extends
downwards (FILLS there must match "tree"/"hill" here).
"""
from __future__ import annotations

import math
import random

from PIL import Image

from pf import OUT_DIR, Color, PeriodicNoise, lerp, save

WIDTH = 512

GREEN: dict = {
    "sky": [(0.0, (36, 54, 104)), (0.38, (58, 94, 156)), (0.72, (118, 162, 206)), (1.0, (204, 226, 228))],
    "sun_core": (255, 250, 226), "sun_glow": (255, 238, 176),
    "cloud": (248, 249, 246), "cloud_mid": (224, 233, 240), "cloud_sh": (186, 202, 224),
    "cloud_far": (212, 226, 240), "cloud_far_sh": (180, 200, 226),
    "mfar": (124, 146, 188), "mfar_sh": (110, 130, 174), "mfar_snow": (208, 222, 238),
    "mnear": (104, 118, 162), "mnear_sh": (86, 98, 142), "mnear_dark": (76, 86, 128),
    "snow": (238, 242, 248), "snow_sh": (198, 212, 230),
    "tree": (64, 102, 100), "tree_hi": (84, 126, 112), "tree_dark": (54, 88, 90),
    "castle": (98, 114, 142), "castle_sh": (82, 96, 126), "castle_win": (58, 68, 96), "roof": (124, 86, 98),
    "hill": (70, 111, 102), "hill_hi": (96, 140, 112), "hill_dark": (56, 94, 86), "bush": (52, 90, 80),
}
FROST: dict = {
    "sky": [(0.0, (34, 48, 90)), (0.38, (66, 96, 148)), (0.72, (150, 178, 214)), (1.0, (228, 236, 244))],
    "sun_core": (255, 255, 250), "sun_glow": (226, 238, 255),
    "cloud": (249, 251, 253), "cloud_mid": (228, 235, 243), "cloud_sh": (194, 206, 224),
    "cloud_far": (222, 230, 242), "cloud_far_sh": (192, 204, 224),
    "mfar": (152, 168, 198), "mfar_sh": (136, 152, 184), "mfar_snow": (226, 233, 244),
    "mnear": (128, 142, 176), "mnear_sh": (108, 122, 158), "mnear_dark": (94, 106, 142),
    "snow": (244, 247, 251), "snow_sh": (206, 218, 234),
    "tree": (74, 102, 112), "tree_hi": (216, 228, 240), "tree_dark": (60, 86, 98),
    "castle": (120, 134, 164), "castle_sh": (104, 118, 150), "castle_win": (76, 88, 118), "roof": (134, 104, 120),
    "hill": (190, 206, 224), "hill_hi": (236, 242, 249), "hill_dark": (160, 178, 202), "bush": (140, 160, 184),
}
BIOMES = {"": GREEN, "_frost": FROST}


def rgba(c: Color, a: int = 255) -> tuple[int, int, int, int]:
    return c + (a,)


def sky(pal: dict) -> Image.Image:
    """A 1x128 gradient; the game stretches it with linear filtering."""
    h = 128
    img = Image.new("RGBA", (1, h))
    stops = pal["sky"]
    for y in range(h):
        t = y / (h - 1)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t <= t1:
                img.putpixel((0, y), rgba(lerp(c0, c1, (t - t0) / (t1 - t0))))
                break
    return img


def sun(pal: dict) -> Image.Image:
    size = 49
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = size // 2
    rings = [(5.5, pal["sun_core"], 255), (7.5, pal["sun_glow"], 235), (11.5, pal["sun_glow"], 70),
             (17.5, pal["sun_glow"], 34), (24.0, pal["sun_glow"], 14)]
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            for radius, color, alpha in rings:
                if d <= radius:
                    px[x, y] = rgba(color, alpha)
                    break
    return img


def clouds(pal: dict, far: bool) -> Image.Image:
    h = 60 if far else 84
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(41 if far else 4)
    count = 9 if far else 5
    for i in range(count):
        cx = int((i + rng.uniform(0.1, 0.9)) * WIDTH / count)
        base = rng.randrange(14, 40) if far else rng.randrange(36, 70)
        scale = rng.uniform(0.6, 1.0) if far else rng.uniform(0.8, 1.35)
        if far:
            length = int(rng.randrange(26, 54) * scale)
            thick = rng.randrange(3, 6)
            for x in range(-length // 2, length // 2 + 1):
                edge = 1.0 - (2.0 * x / length) ** 2
                top = base - int(thick * edge + 0.5)
                for y in range(top, base + 1):
                    color = pal["cloud_far_sh"] if y >= base - 1 else pal["cloud_far"]
                    px[(cx + x) % WIDTH, y] = rgba(color, 230)
            continue
        blobs = [(0, 0, 9), (11, -5, 11), (24, -1, 9), (34, 2, 6), (-10, 2, 6), (12, 2, 9)]
        height = 0
        cells: dict[tuple[int, int], float] = {}
        for ox, oy, r in blobs:
            rr = r * scale
            bx, by = cx + ox * scale, base - 6 * scale + oy * scale
            for y in range(int(by - rr), int(by + rr) + 1):
                for x in range(int(bx - rr), int(bx + rr) + 1):
                    if y > base or (x - bx) ** 2 + (y - by) ** 2 > rr * rr:
                        continue
                    # how high inside its own puff: 0 at the top, 1 at the bottom
                    local = (y - (by - rr)) / (2 * rr)
                    key = (x % WIDTH, y)
                    cells[key] = min(cells.get(key, 1.0), local)
                    height = max(height, base - y)
        for (x, y), local in cells.items():
            if 0 <= y < h:
                if y >= base - 1:
                    color = pal["cloud_sh"]
                elif local > 0.62 or y >= base - 3:
                    color = pal["cloud_mid"]
                else:
                    color = pal["cloud"]
                px[x, y] = rgba(color)
    return img


def ridge_heights(seed: int, base: int, amp: float, detail: float) -> list[int]:
    big = PeriodicNoise(seed, WIDTH, 7)
    mid = PeriodicNoise(seed + 1, WIDTH, 19)
    fine = PeriodicNoise(seed + 2, WIDTH, 64)
    tops = []
    for x in range(WIDTH):
        n = big(x)
        peak = 1.0 - abs(2.0 * n - 1.0)          # folded noise: sharp crests
        tops.append(int(base - amp * (0.55 * n + 0.45 * peak) - 12 * mid(x) - detail * fine(x)))
    return tops


def mountains(pal: dict, far: bool) -> Image.Image:
    h = 120 if far else 150
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    if far:
        tops = ridge_heights(31, 70, 46, 3)
        body, shade, snow = pal["mfar"], pal["mfar_sh"], pal["mfar_snow"]
        snow_sh, dark = lerp(snow, body, 0.35), shade
    else:
        tops = ridge_heights(11, 92, 58, 5)
        body, shade, snow = pal["mnear"], pal["mnear_sh"], pal["snow"]
        snow_sh, dark = pal["snow_sh"], pal["mnear_dark"]
    # Light comes from the upper left. Faces follow a smoothed profile, and
    # deeper pixels sample further right so ridges slant down from the peaks.
    radius = 9
    smooth = [sum(tops[(x + d) % WIDTH] for d in range(-radius, radius + 1)) / (2 * radius + 1) for x in range(WIDTH)]
    raw = [smooth[(x + 4) % WIDTH] - smooth[(x - 4) % WIDTH] for x in range(WIDTH)]
    # hysteresis: nearly flat stretches keep the previous face, so no slivers
    slope = [0.0] * WIDTH
    state = -1.0
    for x in list(range(WIDTH)) * 2:
        if raw[x] < -0.6:
            state = -1.0
        elif raw[x] > 0.6:
            state = 1.0
        slope[x] = state
    snow_noise = PeriodicNoise(13 if not far else 33, WIDTH, 40)
    ragged = PeriodicNoise(14 if not far else 34, WIDTH, 128)
    crest = min(tops)
    for x in range(WIDTH):
        top = max(0, tops[x])
        snowline = int(crest + (11 if far else 15) + 8 * snow_noise(x) + 3 * ragged(x))
        for y in range(top, h):
            depth = y - top
            lit = slope[(x + depth // 3) % WIDTH] <= 0.0
            if y < snowline:
                c = snow if lit else snow_sh
            elif depth < (30 if far else 38):
                c = body if lit else shade
            else:
                c = shade if far else dark
            px[x, y] = rgba(c)
    return img


def _tree(px, x0: int, ground: int, kind: int, size: int, pal: dict, h: int) -> None:
    body, hi, dark = pal["tree"], pal["tree_hi"], pal["tree_dark"]
    frost = pal is FROST
    if kind == 0:   # pine: tiers that widen downwards
        height = size * 2 + 4
        cells: set[tuple[int, int]] = set()
        for dy in range(height):
            tier = (height - dy) % 4
            half = int((height - dy) * size / height) - (1 if tier == 1 else 0)
            for dx in range(-half, half + 1):
                cells.add((dx, ground - dy))
        for dx, y in cells:
            if not 0 <= y < h:
                continue
            c = body
            if (dx, y - 1) not in cells:
                c = hi if frost or dx <= 0 else body
            elif (dx - 1, y) not in cells and not frost:
                c = hi
            elif (dx + 1, y) not in cells:
                c = dark
            px[(x0 + dx) % WIDTH, y] = rgba(c)
    else:           # round crown on a short trunk
        r = size
        cy = ground - r - 2
        for y in range(cy - r, ground + 1):
            for x in range(-r, r + 1):
                inside = x * x + (y - cy) ** 2 <= r * r + r
                trunk = abs(x) <= 0 and y > cy
                if not (inside or trunk) or not (0 <= y < h):
                    continue
                c = body
                if inside and (x + (y - cy)) < -r * 0.9:
                    c = hi
                elif inside and (x + (y - cy)) > r * 0.9:
                    c = dark
                px[(x0 + x) % WIDTH, y] = rgba(c)


def _castle(px, x0: int, ground: int, pal: dict, h: int) -> None:
    stone, sh, win, roof = pal["castle"], pal["castle_sh"], pal["castle_win"], pal["roof"]

    def rect(x: int, y: int, w: int, hh: int, c: Color) -> None:
        for yy in range(y, y + hh):
            for xx in range(x, x + w):
                if 0 <= yy < h:
                    px[(x0 + xx) % WIDTH, yy] = rgba(c)

    rect(0, ground - 14, 24, 14, stone)          # curtain wall
    for i in range(0, 24, 3):
        rect(i, ground - 16, 2, 2, stone)
    rect(18, ground - 14, 6, 14, sh)
    rect(9, ground - 7, 6, 7, win)               # gate
    for tx in (-3, 22):                           # towers
        rect(tx, ground - 24, 7, 24, stone)
        rect(tx + 5, ground - 24, 2, 24, sh)
        for i in range(4):                        # pointed roofs
            rect(tx - 1 + i, ground - 25 - i, 9 - 2 * i, 1, roof)
        rect(tx + 3, ground - 33, 1, 4, sh)       # flag pole
        rect(tx + 4, ground - 33, 3, 2, roof)
        rect(tx + 3, ground - 19, 1, 3, win)
    rect(8, ground - 22, 8, 8, stone)             # keep
    rect(14, ground - 22, 2, 8, sh)
    for i in range(0, 8, 3):
        rect(8 + i, ground - 24, 2, 2, stone)
    rect(11, ground - 19, 2, 3, win)


def treeline(pal: dict) -> Image.Image:
    h = 64
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    ground_noise = PeriodicNoise(51, WIDTH, 8)
    grounds = [int(46 - 6 * ground_noise(x)) for x in range(WIDTH)]
    for x in range(WIDTH):
        for y in range(grounds[x], h):
            px[x, y] = rgba(pal["tree"])
    rng = random.Random(52)
    x = 0
    castle_at = 300
    while x < WIDTH:
        if castle_at - 10 <= x <= castle_at + 34:
            x = castle_at + 36
            continue
        kind = 0 if rng.random() < 0.55 else 1
        size = rng.randrange(4, 8)
        _tree(px, x, grounds[x % WIDTH] + 1, kind, size, pal, h)
        x += rng.randrange(size + 1, size * 2 + 2)
    _castle(px, castle_at, grounds[castle_at + 12] + 1, pal, h)
    return img


def hills(pal: dict) -> Image.Image:
    h = 110
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    n = PeriodicNoise(21, WIDTH, 10)
    tops = [int(40 - 22 * n(x) + 5 * math.sin(x * 2 * math.pi / WIDTH * 6)) for x in range(WIDTH)]
    rng = random.Random(22)
    bumps = [0] * WIDTH
    x = 0
    while x < WIDTH:                      # bushes along the crest
        r = rng.randrange(2, 5)
        for dx in range(-r, r + 1):
            bumps[(x + dx) % WIDTH] = max(bumps[(x + dx) % WIDTH], int(math.sqrt(max(0, r * r - dx * dx))))
        x += rng.randrange(r * 2, r * 2 + 10)
    for x in range(WIDTH):
        top = tops[x]
        lit = tops[(x + 2) % WIDTH] <= tops[(x - 2) % WIDTH]
        for y in range(max(0, top - bumps[x]), h):
            if y < top:
                c = pal["bush"] if y > top - bumps[x] else pal["hill_hi"] if lit else pal["bush"]
            elif y == top:
                c = pal["hill_hi"] if lit else pal["hill"]
            elif y < top + 6 and not lit:
                c = pal["hill_dark"]
            else:
                c = pal["hill"]
            px[x, y] = rgba(c)
    return img


def build() -> list[str]:
    written: list[str] = []
    for suffix, pal in BIOMES.items():
        layers = {
            "bg_sky": sky(pal), "bg_sun": sun(pal), "bg_clouds_far": clouds(pal, True),
            "bg_mountains_far": mountains(pal, True), "bg_clouds": clouds(pal, False),
            "bg_mountains": mountains(pal, False), "bg_treeline": treeline(pal), "bg_hills": hills(pal),
        }
        for name, img in layers.items():
            save(img, OUT_DIR / f"{name}{suffix}.png")
            written.append(f"{name}{suffix}.png")
    return written


if __name__ == "__main__":
    print(build())
