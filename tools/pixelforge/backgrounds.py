"""Seamless parallax layers (512 px period): sky, clouds, far mountains, hills."""
from __future__ import annotations

import math
import random

from PIL import Image

from pf import OUT_DIR, P, PeriodicNoise, save

WIDTH = 512


def sky() -> Image.Image:
    bands = [P["sky0"], P["sky1"], P["sky2"], P["sky3"], P["sky4"], P["sky5"]]
    h, band_h = 270, 34
    img = Image.new("RGBA", (64, h))
    px = img.load()
    for y in range(h):
        band = min(len(bands) - 1, y // band_h)
        nxt = min(len(bands) - 1, band + 1)
        local = y % band_h
        for x in range(64):
            c = bands[band]
            if local == band_h - 2 and (x + y) % 4 == 0:
                c = bands[nxt]
            elif local == band_h - 1 and (x + y) % 2 == 0:
                c = bands[nxt]
            px[x, y] = c + (255,)
    return img


def clouds() -> Image.Image:
    img = Image.new("RGBA", (WIDTH, 90), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(4)
    for _ in range(5):
        cx, cy, s = rng.randrange(WIDTH), rng.randrange(18, 60), rng.uniform(0.7, 1.3)
        blobs = ((0, 0, 9), (11, -4, 11), (24, 0, 9), (12, 3, 9))
        for ox, oy, r in blobs:
            rr = r * s
            for y in range(int(cy + oy * s - rr), int(cy + oy * s + rr) + 1):
                for x in range(int(cx + ox * s - rr), int(cx + ox * s + rr) + 1):
                    if 0 <= y < 90 and (x - cx - ox * s) ** 2 + (y - cy - oy * s) ** 2 <= rr * rr:
                        shade = y > cy + 3 * s
                        px[x % WIDTH, y] = (P["cloud_sh"] if shade else P["cloud"]) + (255,)
    return img


def mountains() -> Image.Image:
    h = 150
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    n1, n2, n3 = PeriodicNoise(11, WIDTH, 8), PeriodicNoise(12, WIDTH, 24), PeriodicNoise(13, WIDTH, 40)
    tops = [int(78 - 52 * n1(x) - 14 * n2(x)) for x in range(WIDTH)]
    for x in range(WIDTH):
        top = tops[x]
        # light from the left: slopes rising to the right are lit; compare a
        # few pixels apart so single-pixel noise does not create stripes
        lit = tops[(x + 3) % WIDTH] <= tops[(x - 3) % WIDTH]
        snowline = int(44 + 8 * n3(x))
        for y in range(max(0, top), h):
            if y < snowline:
                c = P["snow"] if lit else P["snow_sh"]
            elif y < top + 30:
                c = P["far"] if lit else P["far_sh"]
            else:
                c = P["far_sh"]
            px[x, y] = c + (255,)
    return img


def hills() -> Image.Image:
    h = 110
    img = Image.new("RGBA", (WIDTH, h), (0, 0, 0, 0))
    px = img.load()
    n = PeriodicNoise(21, WIDTH, 10)
    for x in range(WIDTH):
        top = int(40 - 22 * n(x) + 5 * math.sin(x * 2 * math.pi / WIDTH * 6))
        bump = int(4 * abs(math.sin(x * 0.45)) + 3 * abs(math.sin(x * 2 * math.pi / WIDTH * 27)))
        for y in range(max(0, top - bump), h):
            px[x, y] = (P["hill_dark"] if y < top else P["hill"]) + (255,)
    return img


def build() -> list[str]:
    layers = {"bg_sky.png": sky(), "bg_clouds.png": clouds(), "bg_mountains.png": mountains(),
              "bg_hills.png": hills()}
    for name, img in layers.items():
        save(img, OUT_DIR / name)
    return list(layers)


if __name__ == "__main__":
    print(build())
