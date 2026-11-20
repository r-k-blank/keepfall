"""Modular character sheets for every class and team.

Each frame is composed back to front from: back gear (quiver, slung shield),
back leg, front leg, head+torso, tool layer (arm + tool, rotated around the
shoulder) and front gear (raised shield). Every layer gets its own outline so
overlapping parts stay readable. Frames are 24x28; the feet line is row 27 and
the body centre is column 12 (see ANCHOR). Characters face right.

The Archer's bow is a separate sheet (bow_<team>.png) that the game rotates
toward the aim; its pivot is the shoulder (see "bow_pivot" in archer.json).
"""
from __future__ import annotations

import json

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, darker, grid_image, outline, save

FRAME_W, FRAME_H = 24, 28
ANCHOR = (12, 27)
BODY_X, BODY_Y = 5, 5          # where the 14x22 body grid sits in the frame
SHOULDER = (10, 9)             # pivot of the tool layer, in body-grid coordinates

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
    "...rrccccrr...",
    "...Rrlllllr...",
    "...Rrlllllr...",
    "...Rrlllllr...",
    "...RLLYLLLr...",
    "...Rrlllllr...",
    "...RRlllllR...",
    "...TRlllllRT..",
]

KNIGHT_BODY = [
    "..............",
    "......rr......",
    "....mmmmmM....",
    "...mmmmmmmM...",
    "...mmmmmmmMm..",
    "...MmmkkkkkM..",
    "...MmmmmmmmM..",
    "...MMmmmmmM...",
    "....MMMMMM....",
    "...nnrrrrnn...",
    "...nrrrrrrn...",
    "...nrrYYrrn...",
    "...nrrYYrrn...",
    "...nLLLLLLn...",
    "...nrrrrrrn...",
    "...nRrrrrRn...",
    "...TRRRRRRT...",
]

ARCHER_BODY = [
    "..............",
    "..............",
    ".....RRRRR....",
    "....RrrrrrR...",
    "...RrrrrrrrR..",
    "..fRrcsssss...",
    "..FRrcsssess..",
    "..fRRcssssss..",
    "..qqRRssss....",
    "..qqRhhhhhR...",
    "..qqhhhhhhh...",
    "..qqhhhhhhh...",
    "..qqhLLYLLh...",
    "...qhhhhhhh...",
    "....HhhhhhH...",
    "....HhhhhhH...",
    "....TRhhhRT...",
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

TOOL_SWORD = [
    "..............",
    "..........M...",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    "........YYYYY.",
    ".........ss...",
    "..........Y...",
]

TOOL_DAGGER = [
    "..............",
    "..............",
    "..............",
    "..............",
    "..............",
    "..............",
    "..........M...",
    "..........mM..",
    "..........mM..",
    "..........mM..",
    ".........YYY..",
    ".........ss...",
]

SHIELD_FRONT = [
    "MMMMMM",
    "MrrrrM",
    "MrYYrM",
    "MrYYrM",
    "MrrrrM",
    "MRrrRM",
    ".MRRM.",
    "..MM..",
]
SHIELD_BACK = [
    "MMMM.",
    "MRRRM",
    "MRYRM",
    "MRRRM",
    "MRRRM",
    ".MRM.",
]

# Single-leg poses, 7 wide; hip occupies columns 2-3. 't' trouser, 'f' boot.
LEG = {
    "stand": ["..tt...", "..tt...", "..tt...", "..tt...", "..fff.."],
    "fwd": ["..tt...", "...tt..", "....tt.", "....tt.", "....fff"],
    "back": ["..tt...", ".tt....", "tt.....", "tt.....", "fff...."],
    "lift": ["..tt...", ".tt....", "tff....", ".......", "......."],
    "pass": ["..tt...", "..ttt..", "...tt..", "..ff...", "......."],
    "tuck": ["..tt...", "..ttt..", "...ff..", ".......", "......."],
    "wide": ["..tt...", ".tt....", ".tt....", "tt.....", "fff...."],
}
LEG_ROW = 17
BACK_HIP, FRONT_HIP = 5, 7

# name, torso dy, back leg, front leg, tool, tool angle (degrees, counter-clockwise), shield
BASE_FRAMES = [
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
    ("climb0", 0, "stand", "lift", 25),
    ("climb1", 0, "lift", "stand", 25),
]
BASE_ANIMS = {
    "idle": ([0, 1], 2.0, True),
    "run": ([2, 3, 4, 5, 6, 7], 12.0, True),
    "jump": ([8], 1.0, False),
    "fall": ([9], 1.0, False),
    "climb": ([10, 11], 6.0, True),
}

CLASSES = {
    "builder": {
        "body": BUILDER_BODY,
        "tool": TOOL_PICK,
        "legs": ("l1", "d_l1", "boot", "boot_back"),
        "extra_frames": [
            ("swing0", 0, "back", "fwd", 70),
            ("swing1", 0, "back", "fwd", -40),
            ("swing2", 1, "back", "fwd", -105),
        ],
        "extra_anims": {"swing": ([12, 13, 14], 14.0, False)},
    },
    "knight": {
        "body": KNIGHT_BODY,
        "tool": TOOL_SWORD,
        "legs": ("m2", "m3", "m3", "k_out"),
        "shield": True,
        "carry": -35,
        "extra_frames": [
            ("charge", 0, "back", "fwd", 80),
            ("slash0", 0, "back", "fwd", 60),
            ("slash1", 0, "back", "fwd", -40),
            ("slash2", 1, "back", "fwd", -100),
            ("power0", 1, "wide", "fwd", 120),
            ("power1", 1, "wide", "fwd", 0),
            ("power2", 1, "wide", "fwd", -115),
            ("spin0", 0, "back", "fwd", -90),
            ("spin1", 0, "fwd", "back", 90),
            ("block", 1, "back", "fwd", 140, "front"),
        ],
        "extra_anims": {
            "charge": ([12], 1.0, False),
            "slash": ([13, 14, 15], 16.0, False),
            "power": ([16, 17, 18], 14.0, False),
            "spin": ([19, 20, 19, 20], 16.0, False),
            "block": ([21], 1.0, False),
            "swing": ([13, 14, 15], 14.0, False),
        },
    },
    "archer": {
        "body": ARCHER_BODY,
        "tool": TOOL_DAGGER,
        "legs": ("h1", "d_h1", "boot", "boot_back"),
        "hide_tool": True,
        "extra_frames": [
            ("stab0", 0, "back", "fwd", -45, None, True),
            ("stab1", 0, "back", "fwd", -90, None, True),
            ("draw", 0, "back", "fwd", 0),
        ],
        "extra_anims": {"stab": ([12, 13, 13], 14.0, False), "draw": ([14], 1.0, False)},
    },
}


def legend(team: str) -> dict:
    lg = {
        "o": P["y1"], "O": P["y2"], "c": P["hair"], "s": P["k0"], "S": P["k1"], "e": (26, 20, 38),
        "l": P["l0"], "L": P["l1"], "Y": P["y1"], "W": P["w1"], "m": P["m1"], "M": P["m2"],
        "D": darker(P["l1"], 0.78), "b": P["boot"], "B": P["boot_back"], "k": OUT,
        "n": P["s1"], "h": P["h0"], "H": P["h1"], "q": P["w2"], "f": P["ui_text"], "F": TEAM[team]["r"],
    }
    lg.update(TEAM[team])
    return lg


def color_of(key: str) -> tuple:
    if key == "k_out":
        return darker(P["m3"], 0.7)
    if key.startswith("d_"):
        return darker(P[key[2:]], 0.78)
    return P[key]


def layer(rows: list[str], team: str, x: int, y: int) -> Image.Image:
    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    canvas.alpha_composite(grid_image(rows, legend(team)), (x, y))
    return canvas


def leg_layer(pose: str, hip: int, back: bool, team: str, colors: tuple) -> Image.Image:
    front_t, back_t, front_f, back_f = colors
    lg = {"t": color_of(back_t if back else front_t), "f": color_of(back_f if back else front_f)}
    img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    canvas_rows = LEG[pose]
    tile = Image.new("RGBA", (len(canvas_rows[0]), len(canvas_rows)), (0, 0, 0, 0))
    px = tile.load()
    for yy, row in enumerate(canvas_rows):
        for xx, ch in enumerate(row):
            if ch != ".":
                px[xx, yy] = lg[ch] + (255,)
    img.alpha_composite(tile, (BODY_X + hip - 2, BODY_Y + LEG_ROW))
    return img


def tool_layer(tool: list[str], team: str, dy: int, angle: float) -> Image.Image:
    img = layer(tool, team, BODY_X, BODY_Y + dy)
    if angle:
        cx = BODY_X + SHOULDER[0] + 0.5
        cy = BODY_Y + dy + SHOULDER[1] + 0.5
        img = img.rotate(angle, resample=Image.NEAREST, center=(cx, cy))
    return img


def frame(cls: str, team: str, spec: tuple, base: bool = False) -> Image.Image:
    info = CLASSES[cls]
    name, dy, back_pose, front_pose, angle = spec[:5]
    if base:
        angle += info.get("carry", 0)
    shield = spec[5] if len(spec) > 5 else None
    show_tool = spec[6] if len(spec) > 6 else not info.get("hide_tool", False)
    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    parts = []
    if info.get("shield") and shield != "front":
        parts.append(layer(SHIELD_BACK, team, BODY_X + 1, BODY_Y + dy + 9))
    parts += [
        leg_layer(back_pose, BACK_HIP, True, team, info["legs"]),
        leg_layer(front_pose, FRONT_HIP, False, team, info["legs"]),
        layer(info["body"], team, BODY_X, BODY_Y + dy),
    ]
    if show_tool:
        parts.append(tool_layer(info["tool"], team, dy, angle))
    if shield == "front":
        parts.append(layer(SHIELD_FRONT, team, BODY_X + 9, BODY_Y + dy + 8))
    for part in parts:
        canvas.alpha_composite(outline(part))
    return canvas


# ------------------------------------------------------------------ bow
BOW_SIZE = 20
BOW_PIVOT = (10, 10)
BOW_DRAW = [13, 11, 9]          # string x for relaxed / half / full draw


def bow_frame(team: str, stage: int) -> Image.Image:
    img = Image.new("RGBA", (BOW_SIZE, BOW_SIZE), (0, 0, 0, 0))
    px = img.load()
    sleeve = P["h1"]
    hand = P["k0"]
    wood, wood_dark = P["w1"], P["w2"]
    string = (232, 226, 210)
    sx = BOW_DRAW[stage]
    # arm from the shoulder to the grip
    for x in range(10, 15):
        px[x, 10] = sleeve + (255,)
        px[x, 11] = darker(sleeve, 0.8) + (255,)
    # limbs: an arc bulging forward
    limb = [(16, 3), (16, 4), (17, 5), (17, 6), (17, 7), (17, 8), (16, 9), (16, 10), (16, 11), (17, 12), (17, 13),
            (17, 14), (17, 15), (16, 16), (16, 17)]
    for x, y in limb:
        px[x, y] = wood + (255,)
        if x - 1 >= 0:
            px[x - 1, y] = wood_dark + (255,) if y in (3, 17) else px[x - 1, y]
    px[16, 2] = TEAM[team]["r"] + (255,)
    px[16, 18] = TEAM[team]["r"] + (255,)
    # string from the tips to the nock point
    for y in range(3, 18):
        t = abs(y - 10) / 7.0
        x = round(sx + (15 - sx) * t)
        px[x, y] = string + (255,)
    px[15, 10] = hand + (255,)
    px[15, 11] = hand + (255,)
    if stage > 0:
        for x in range(sx, 19):
            px[x, 10] = P["w0"] + (255,)
        px[19, 10] = P["m1"] + (255,)
        px[sx, 9] = TEAM[team]["r"] + (255,)
        px[sx, 11] = TEAM[team]["r"] + (255,)
        px[sx - 1, 10] = hand + (255,)
        px[sx - 1, 11] = hand + (255,)
    return outline(img)


def build() -> list[str]:
    written = []
    for cls, info in CLASSES.items():
        frames = BASE_FRAMES + info["extra_frames"]
        for team in TEAM:
            sheet = Image.new("RGBA", (FRAME_W * len(frames), FRAME_H), (0, 0, 0, 0))
            for i, spec in enumerate(frames):
                sheet.alpha_composite(frame(cls, team, spec, i < len(BASE_FRAMES)), (i * FRAME_W, 0))
            name = f"{cls}_{team}.png"
            save(sheet, OUT_DIR / name, preview_scale=6)
            written.append(name)
        anims = dict(BASE_ANIMS)
        anims.update(info["extra_anims"])
        meta = {
            "frame_size": [FRAME_W, FRAME_H],
            "anchor": list(ANCHOR),
            "animations": {k: {"frames": v[0], "fps": v[1], "loop": v[2]} for k, v in anims.items()},
        }
        if cls == "archer":
            meta["bow_pivot"] = [BODY_X + SHOULDER[0] - ANCHOR[0], BODY_Y + SHOULDER[1] + 1 - ANCHOR[1]]
            meta["bow_size"] = [BOW_SIZE, BOW_SIZE]
            meta["bow_center"] = list(BOW_PIVOT)
        (OUT_DIR / f"{cls}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8", newline=chr(10))
        written.append(f"{cls}.json")
    for team in TEAM:
        sheet = Image.new("RGBA", (BOW_SIZE * 3, BOW_SIZE), (0, 0, 0, 0))
        for stage in range(3):
            sheet.alpha_composite(bow_frame(team, stage), (stage * BOW_SIZE, 0))
        save(sheet, OUT_DIR / f"bow_{team}.png", preview_scale=6)
        written.append(f"bow_{team}.png")
    return written


if __name__ == "__main__":
    print(build())
