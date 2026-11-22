"""Sky and seamless parallax layers (512 px period) for every biome.

Layers, far to near: sky gradient, sun or moon, far clouds, far mountains,
clouds, mountains, treeline (with a distant keep) and hills. Skies depend on
the time of day, clouds are shared (tinted in game), the rest comes in one
palette per biome (file suffix "_<biome>", none for Greenvale). The bottom row
of the treeline and hills is a flat colour that the game extends downwards
(FILLS in game/presentation/background_view.gd must match "tree"/"hill").
"""
from __future__ import annotations

import math
import random

from PIL import Image

from pf import OUT_DIR, Color, PeriodicNoise, lerp, save

WIDTH = 512

GREEN: dict = {
    "mfar": (134, 160, 202), "mfar_sh": (118, 144, 190), "mfar_snow": (222, 234, 246),
    "mnear": (108, 126, 172), "mnear_sh": (90, 106, 154), "mnear_dark": (78, 92, 138),
    "snow": (244, 248, 252), "snow_sh": (206, 220, 238),
    "tree": (66, 112, 104), "tree_hi": (92, 144, 116), "tree_dark": (54, 94, 92),
    "castle": (112, 128, 160), "castle_sh": (94, 108, 142), "castle_win": (62, 74, 106), "roof": (146, 92, 100),
    "hill": (82, 132, 108), "hill_hi": (126, 178, 116), "hill_dark": (64, 110, 96), "bush": (60, 106, 88),
    "trees": "mixed",
}
EMBER: dict = {
    "mfar": (176, 148, 172), "mfar_sh": (156, 128, 158), "mfar_snow": (238, 222, 228),
    "mnear": (146, 108, 128), "mnear_sh": (122, 88, 112), "mnear_dark": (104, 74, 100),
    "snow": (244, 230, 228), "snow_sh": (214, 194, 204),
    "tree": (164, 88, 62), "tree_hi": (228, 138, 68), "tree_dark": (126, 64, 58),
    "castle": (140, 112, 126), "castle_sh": (118, 92, 110), "castle_win": (76, 58, 78), "roof": (116, 60, 70),
    "hill": (186, 130, 74), "hill_hi": (236, 186, 98), "hill_dark": (150, 98, 66), "bush": (158, 88, 58),
    "trees": "mixed",
}
FROST: dict = {
    "mfar": (152, 168, 198), "mfar_sh": (136, 152, 184), "mfar_snow": (226, 233, 244),
    "mnear": (128, 142, 176), "mnear_sh": (108, 122, 158), "mnear_dark": (94, 106, 142),
    "snow": (244, 247, 251), "snow_sh": (206, 218, 234),
    "tree": (74, 102, 112), "tree_hi": (216, 228, 240), "tree_dark": (60, 86, 98),
    "castle": (120, 134, 164), "castle_sh": (104, 118, 150), "castle_win": (76, 88, 118), "roof": (134, 104, 120),
    "hill": (190, 206, 224), "hill_hi": (236, 242, 249), "hill_dark": (160, 178, 202), "bush": (140, 160, 184),
    "trees": "pine", "snowy": True,
}
SUN: dict = {
    "mfar": (222, 172, 138), "mfar_sh": (204, 152, 124), "mfar_snow": (238, 198, 158),
    "mnear": (204, 134, 100), "mnear_sh": (178, 112, 88), "mnear_dark": (154, 96, 80),
    "snow": (230, 170, 124), "snow_sh": (210, 148, 110),
    "tree": (198, 150, 92), "tree_hi": (140, 150, 78), "tree_dark": (104, 116, 66),
    "castle": (186, 136, 102), "castle_sh": (162, 114, 90), "castle_win": (104, 72, 64), "roof": (150, 82, 66),
    "hill": (230, 186, 114), "hill_hi": (252, 222, 152), "hill_dark": (202, 154, 94), "bush": (170, 146, 80),
    "trees": "palm", "mesa": True,
}
GLOOM: dict = {
    "mfar": (112, 130, 140), "mfar_sh": (100, 117, 130), "mfar_snow": (136, 152, 158),
    "mnear": (84, 103, 112), "mnear_sh": (72, 89, 99), "mnear_dark": (61, 78, 89),
    "snow": (112, 128, 132), "snow_sh": (98, 114, 121),
    "tree": (54, 76, 76), "tree_hi": (78, 102, 90), "tree_dark": (43, 62, 67),
    "castle": (80, 94, 104), "castle_sh": (68, 80, 92), "castle_win": (40, 50, 60), "roof": (72, 56, 74),
    "hill": (64, 88, 78), "hill_hi": (94, 120, 94), "hill_dark": (51, 72, 70), "bush": (46, 67, 65),
    "trees": "willow",
}
BIOMES = {"": GREEN, "_emberwood": EMBER, "_frostpeak": FROST, "_sunscar": SUN, "_gloomfen": GLOOM}
CLOUDS: dict = {
    "cloud": (250, 251, 250), "cloud_mid": (226, 235, 243), "cloud_sh": (190, 206, 227),
    "cloud_far": (222, 234, 246), "cloud_far_sh": (190, 208, 232),
}
## Sky gradients, sun/moon colours and glow per time of day.
SKIES: dict = {
    "day": {"sky": [(0.0, (62, 112, 190)), (0.4, (104, 162, 220)), (0.75, (168, 208, 236)), (1.0, (234, 241, 232))],
            "core": (255, 251, 230), "glow": (255, 240, 184), "size": 5.5},
    "dawn": {"sky": [(0.0, (78, 90, 158)), (0.4, (156, 136, 186)), (0.7, (244, 178, 158)), (1.0, (255, 226, 178))],
             "core": (255, 238, 198), "glow": (255, 196, 140), "size": 7.0},
    "dusk": {"sky": [(0.0, (52, 46, 104)), (0.35, (122, 74, 132)), (0.65, (226, 116, 108)), (0.85, (252, 170, 100)), (1.0, (255, 214, 140))],
             "core": (255, 214, 150), "glow": (255, 140, 92), "size": 8.5},
    "overcast": {"sky": [(0.0, (112, 126, 146)), (0.5, (150, 163, 178)), (1.0, (206, 214, 216))],
                 "core": (236, 238, 236), "glow": (220, 226, 228), "size": 4.5},
    "night": {"sky": [(0.0, (22, 30, 78)), (0.5, (40, 58, 118)), (0.8, (66, 92, 154)), (1.0, (108, 134, 182))],
              "core": (240, 244, 255), "glow": (170, 190, 240), "size": 6.5, "moon": True},
}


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
    size = 57
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = size // 2
    r = pal["size"]
    moon = pal.get("moon", False)
    rings = [(r, pal["core"], 255), (r + 1.6, pal["glow"], 215 if not moon else 120), (r + 6.0, pal["glow"], 70),
             (r + 12.0, pal["glow"], 34), (r + 19.0, pal["glow"], 15)]
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            for radius, color, alpha in rings:
                if d <= radius:
                    px[x, y] = rgba(color, alpha)
                    break
    if moon:
        for mx, my, mr in ((-2, -2, 1.6), (2, 1, 1.2), (-1, 3, 1.0)):
            for y in range(size):
                for x in range(size):
                    if math.hypot(x - c - mx, y - c - my) <= mr:
                        px[x, y] = (206, 214, 238, 255)
    return img


def stars() -> Image.Image:
    """Tileable star field for night skies."""
    img = Image.new("RGBA", (256, 160), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(77)
    for _ in range(90):
        x, y = rng.randrange(256), rng.randrange(150)
        a = rng.choice((90, 140, 200, 255))
        px[x, y] = (235, 240, 255, a)
        if a == 255 and rng.random() < 0.35:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[(x + dx) % 256, min(159, max(0, y + dy))] = (200, 214, 255, 110)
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


def mesa_heights(seed: int, base: int, amp: float) -> list[int]:
    """Flat-topped desert buttes with steep sides."""
    n = PeriodicNoise(seed, WIDTH, 9)
    f = PeriodicNoise(seed + 1, WIDTH, 48)
    tops = []
    for x in range(WIDTH):
        v = n(x)
        level = 0.0 if v < 0.38 else 1.0 if v > 0.56 else (v - 0.38) / 0.18
        tall = 0.75 + 0.25 * round(n(x * 0.5 + 40) * 2) / 2
        tops.append(int(base - amp * level * tall - 3 * f(x)))
    return tops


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
        tops = mesa_heights(31, 72, 40) if pal.get("mesa") else ridge_heights(31, 70, 46, 3)
        body, shade, snow = pal["mfar"], pal["mfar_sh"], pal["mfar_snow"]
        snow_sh, dark = lerp(snow, body, 0.35), shade
    else:
        tops = mesa_heights(11, 98, 52) if pal.get("mesa") else ridge_heights(11, 92, 58, 5)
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
    frost = bool(pal.get("snowy"))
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
    elif kind == 2:  # palm: a leaning trunk with drooping fronds
        height = size * 2 + 3
        for dy in range(height):
            x = x0 + dy // 5
            if 0 <= ground - dy < h:
                px[x % WIDTH, ground - dy] = rgba(dark)
        cx, cy = x0 + height // 5, ground - height
        for side in (-1, 1):
            for i in range(1, size + 1):
                for yy in (cy + (i * i) // (size + 2) - 1, cy + (i * i) // (size + 2) + 1 - i // 3):
                    if 0 <= yy < h:
                        px[(cx + side * i) % WIDTH, yy] = rgba(hi if yy < cy + 1 else dark)
    else:           # round crown on a short trunk
        r = size
        cy = ground - r - 2
        for y in range(cy - r, ground + 1):
            for x in range(-r, r + 1):
                inside = x * x + (y - cy) ** 2 <= r * r + r
                trunk = (abs(x) <= 0 and y > cy) or (kind == 3 and abs(x) in (r - 1, r - 2) and cy <= y <= cy + r and x * x <= r * r)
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
        style = pal.get("trees", "mixed")
        kind = {"pine": 0, "palm": 2, "willow": 3 if rng.random() < 0.7 else 0}.get(style, 0 if rng.random() < 0.55 else 1)
        if style == "palm" and rng.random() < 0.6:
            x += rng.randrange(6, 16)
            continue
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
    items: dict[str, Image.Image] = {"bg_clouds_far": clouds(CLOUDS, True), "bg_clouds": clouds(CLOUDS, False), "bg_stars": stars()}
    for name, pal in SKIES.items():
        items[f"bg_sky_{name}"] = sky(pal)
        items[f"bg_sun_{name}"] = sun(pal)
    for suffix, pal in BIOMES.items():
        items[f"bg_mountains_far{suffix}"] = mountains(pal, True)
        items[f"bg_mountains{suffix}"] = mountains(pal, False)
        items[f"bg_treeline{suffix}"] = treeline(pal)
        items[f"bg_hills{suffix}"] = hills(pal)
    for name, img in items.items():
        save(img, OUT_DIR / f"{name}.png")
    return [f"{name}.png" for name in items]


if __name__ == "__main__":
    print(build())
