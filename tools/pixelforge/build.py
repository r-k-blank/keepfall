"""Regenerates every generated asset: python tools/pixelforge/build.py"""
from __future__ import annotations

import backgrounds
import biomes
import characters
import music
import props
import sfx
import tiles
import ui
from pf import OUT_DIR


def main() -> None:
    written: list[str] = []
    for module in (tiles, characters, props, ui, backgrounds, biomes, sfx, music):
        written += module.build()
    print(f"Pixel Forge: {len(written)} files in {OUT_DIR}")


if __name__ == "__main__":
    main()
