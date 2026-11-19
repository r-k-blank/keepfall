"""Pixel Forge core: palette, sprite grids, outlines and image helpers.

All game art is authored as code or text grids and rendered here, so it is
reproducible, versioned in git and constrained to a single palette.
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "game" / "assets" / "generated"
PREVIEW_DIR = ROOT / "art" / "preview"

Color = tuple[int, int, int]


def C(h: str) -> Color:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


OUT = C("1a1426")
P: dict[str, Color] = {
    "sky0": C("2b3a67"), "sky1": C("35508a"), "sky2": C("4a6fa5"), "sky3": C("6b93bf"),
    "sky4": C("97b9d3"), "sky5": C("c7dbe0"),
    "far": C("6f80a6"), "far_sh": C("5d6d94"), "snow": C("e4ebf2"), "snow_sh": C("c9d6de"),
    "hill": C("466f66"), "hill_dark": C("33574f"), "hill_far": C("557a78"),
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
    "l0": C("8c6046"), "l1": C("5e3f30"), "boot": C("3f2a26"), "boot_back": C("2c1e1e"),
    "h0": C("6aa055"), "h1": C("41703f"), "hair": C("6b4630"),
    "ui_dark": C("241c26"), "ui_text": C("faf4e6"), "ui_dim": C("b9ad98"),
}
TEAM: dict[str, dict[str, Color]] = {
    "red": {"r": C("e5574a"), "R": C("b23a3f"), "T": C("7a2537")},
    "blue": {"r": C("5a8fe6"), "R": C("3a63bf"), "T": C("283f85")},
}


def lerp(a: Color, b: Color, t: float) -> Color:
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))  # type: ignore[return-value]


def darker(c: Color, f: float = 0.72) -> Color:
    return lerp(OUT, c, f)


def grid_image(rows: list[str], legend: dict[str, Color], width: int | None = None) -> Image.Image:
    w = width if width is not None else max(len(r) for r in rows)
    img = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row[:w]):
            if ch != ".":
                if ch not in legend:
                    raise KeyError(f"unknown legend char {ch!r} in row {y}: {row!r}")
                px[x, y] = legend[ch] + (255,)
    return img


def outline(img: Image.Image, color: Color = OUT) -> Image.Image:
    """Adds a 1 px 4-connected outline around opaque pixels (same canvas size)."""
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


def place(canvas: Image.Image, img: Image.Image, x: int, y: int) -> None:
    canvas.alpha_composite(img, (x, y))


def tile_to_image(tile: list[list[Color | None]]) -> Image.Image:
    img = Image.new("RGBA", (len(tile[0]), len(tile)), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(tile):
        for x, c in enumerate(row):
            if c is not None:
                px[x, y] = c + (255,)
    return img


def save(img: Image.Image, path: Path, preview_scale: int = 0) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    if preview_scale:
        PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
        big = Image.new("RGBA", img.size, (60, 70, 90, 255))
        big.alpha_composite(img)
        big = big.resize((img.width * preview_scale, img.height * preview_scale), Image.NEAREST)
        big.save(PREVIEW_DIR / (path.stem + f"_{preview_scale}x.png"))


class PeriodicNoise:
    """1D value noise that repeats exactly every `period` pixels (seamless layers)."""

    def __init__(self, seed: int, period: int, cells: int) -> None:
        rng = random.Random(seed)
        self.v = [rng.random() for _ in range(cells)]
        self.period = period
        self.cells = cells

    def __call__(self, x: float) -> float:
        f = (x % self.period) / self.period * self.cells
        i = int(math.floor(f))
        t = f - i
        t = (1 - math.cos(t * math.pi)) * 0.5
        return self.v[i % self.cells] * (1 - t) + self.v[(i + 1) % self.cells] * t
