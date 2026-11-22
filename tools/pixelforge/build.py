"""Regenerates every generated asset: python tools/pixelforge/build.py"""
from __future__ import annotations

import backgrounds
import characters
import deco
import machines
import music
import props
import sfx
import tiles
import ui
import uikit
from pf import OUT_DIR


def main() -> None:
    written: list[str] = []
    for module in (tiles, deco, characters, props, machines, ui, uikit, backgrounds, sfx, music):
        written += module.build()
    print(f"Pixel Forge: {len(written)} files in {OUT_DIR}")


if __name__ == "__main__":
    main()
