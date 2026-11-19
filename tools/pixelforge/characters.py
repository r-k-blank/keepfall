"""Modular character sheets.

Each frame is composed back to front from: back leg, front leg, head+torso,
tool layer (arm + tool, rotated around the shoulder). Every layer gets its own
outline so overlapping parts stay readable. Frames are 24x28; the feet line is
row 27 and the body centre is column 12 (see ANCHOR).
"""
from __future__ import annotations

import json

from PIL import Image

from pf import OUT_DIR, P, TEAM, darker, grid_image, outline, save

FRAME_W, FRAME_H = 24, 28
ANCHOR = (12, 27)
BODY_X, BODY_Y = 5, 5          # where the 14x22 body grid sits in the frame
GRID_W = 14

HEAD_TORSO = [
    "..............",
    "..............",
    "....oooooO....",
    "...oooooooO...",
    "...rrrrrrrRr..",
    "...ccsssss....",
    "...ccssses....",
    "...ccssssss...",
    "....cccccc....",
    "...rrccccrr...",
    "...Rrlllllr...",
    "...Rrlllllr...",
    "...Rrlllllr...",
    "...RLLYLLLr...",
    "...Rrlllllr...",
    "...RRlllllR...",
    "...TRlllllRT..",
]

TOOL_PICK = [
    "..............",
    "..............",
    "........mmmmm.",
    ".......M..W..M",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........W...",
    "..........r...",
    "..........r...",
    ".........ss...",
    "..........W...",
    "..........W...",
]
SHOULDER = (10, 9)  # pivot of the tool layer, in grid coordinates

# Single-leg poses, 7 wide; hip occupies columns 2-3. 't' trouser, 'f' boot.
LEG = {
    "stand": ["..tt...", "..tt...", "..tt...", "..tt...", "..fff.."],
    "fwd": ["..tt...", "...tt..", "....tt.", "....tt.", "....fff"],
    "back": ["..tt...", ".tt....", "tt.....", "tt.....", "fff...."],
    "lift": ["..tt...", ".tt....", "tff....", ".......", "......."],
    "pass": ["..tt...", "..ttt..", "...tt..", "..ff...", "......."],
    "tuck": ["..tt...", "..ttt..", "...ff..", ".......", "......."],
}
LEG_ROW = 17
BACK_HIP, FRONT_HIP = 5, 7

# name, torso dy, back leg, front leg, tool angle (degrees, counter-clockwise)
FRAMES = [
    ("idle0", 0, "stand", "stand", 0),
    ("idle1", 1, "stand", "stand", 0),
    ("run0", 1, "back", "fwd", 0),
    ("run1", 0, "lift", "stand", 0),
    ("run2", 0, "pass", "stand", 0),
    ("run3", 1, "fwd", "back", 0),
    ("run4", 0, "stand", "lift", 0),
    ("run5", 0, "stand", "pass", 0),
    ("jump", 0, "back", "tuck", -15),
    ("fall", 0, "lift", "fwd", 12),
    ("swing0", 0, "back", "fwd", 70),
    ("swing1", 0, "back", "fwd", -40),
    ("swing2", 1, "back", "fwd", -105),
    ("climb0", 0, "stand", "lift", 25),
    ("climb1", 0, "lift", "stand", 25),
]
ANIMATIONS = {
    "idle": {"frames": [0, 1], "fps": 2.0, "loop": True},
    "run": {"frames": [2, 3, 4, 5, 6, 7], "fps": 12.0, "loop": True},
    "jump": {"frames": [8], "fps": 1.0, "loop": False},
    "fall": {"frames": [9], "fps": 1.0, "loop": False},
    "swing": {"frames": [10, 11, 12], "fps": 14.0, "loop": False},
    "climb": {"frames": [13, 14], "fps": 6.0, "loop": True},
}


def legend(team: str) -> dict:
    lg = {
        "o": P["y1"], "O": P["y2"], "c": P["hair"], "s": P["k0"], "S": P["k1"], "e": (26, 20, 38),
        "l": P["l0"], "L": P["l1"], "Y": P["y1"], "W": P["w1"], "m": P["m1"], "M": P["m2"],
        "D": darker(P["l1"], 0.78), "b": P["boot"], "B": P["boot_back"],
    }
    lg.update(TEAM[team])
    return lg


def layer(rows: list[str], team: str, x: int, y: int) -> Image.Image:
    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    canvas.alpha_composite(grid_image(rows, legend(team)), (x, y))
    return canvas


def leg_layer(pose: str, hip: int, back: bool, team: str) -> Image.Image:
    mapping = {"t": "D" if back else "L", "f": "B" if back else "b"}
    rows = ["".join(mapping.get(ch, ".") for ch in row) for row in LEG[pose]]
    return layer(rows, team, BODY_X + hip - 2, BODY_Y + LEG_ROW)


def tool_layer(team: str, dy: int, angle: float) -> Image.Image:
    img = layer(TOOL_PICK, team, BODY_X, BODY_Y + dy)
    if angle:
        cx = BODY_X + SHOULDER[0] + 0.5
        cy = BODY_Y + dy + SHOULDER[1] + 0.5
        img = img.rotate(angle, resample=Image.NEAREST, center=(cx, cy))
    return img


def frame(team: str, spec: tuple) -> Image.Image:
    _, dy, back_pose, front_pose, angle = spec
    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    for part in (
        leg_layer(back_pose, BACK_HIP, True, team),
        leg_layer(front_pose, FRONT_HIP, False, team),
        layer(HEAD_TORSO, team, BODY_X, BODY_Y + dy),
        tool_layer(team, dy, angle),
    ):
        canvas.alpha_composite(outline(part))
    return canvas


def build() -> list[str]:
    written = []
    for team in TEAM:
        sheet = Image.new("RGBA", (FRAME_W * len(FRAMES), FRAME_H), (0, 0, 0, 0))
        for i, spec in enumerate(FRAMES):
            sheet.alpha_composite(frame(team, spec), (i * FRAME_W, 0))
        name = f"builder_{team}.png"
        save(sheet, OUT_DIR / name, preview_scale=6)
        written.append(name)
    meta = {"frame_size": [FRAME_W, FRAME_H], "anchor": list(ANCHOR), "animations": ANIMATIONS}
    (OUT_DIR / "builder.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    written.append("builder.json")
    return written


if __name__ == "__main__":
    print(build())
