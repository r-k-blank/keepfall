"""Character sheets from a small skeletal rig.

A Pose describes joint angles; the rig places legs and arms (two segments
each), shears the torso, adds head, cloth, gear and tool, and drops the figure
so its lowest foot touches the ground. Cycles are functions of a phase, so
runs, climbs and swings have real in-between frames with anticipation, smear
and follow-through. Every layer gets its own outline, so overlapping limbs
stay readable. Characters face right; ANCHOR is the feet.

The Archer's bow (with both arms) is a separate sheet the game rotates toward
the aim around the shoulder (see "bow_pivot" in archer.json).
"""
from __future__ import annotations

import json
import math
from dataclasses import dataclass, field, replace

from PIL import Image

from pf import OUT, OUT_DIR, P, TEAM, Color, darker, grid_image, lerp, outline, save

FRAME_W, FRAME_H = 46, 40
ANCHOR = (21, 37)
THIGH, SHIN = 4.0, 4.2
UPPER, FORE = 3.6, 3.8
TORSO_H = 8

KNIGHT_HEAD = [
    "..Wmmmm...",
    ".WmmmmmM..",
    "WWmmmmmmM.",
    "WmmmmmmmmM",
    "Wmmkkkkkkk",
    "WmmmmymkMk",
    "WmmmmyMMMM",
    "MmmmmyMkMM",
    ".MMmmyMMM.",
    "..MMMMMM..",
]
KNIGHT_TORSO = [
    "..mWWmmM..",
    ".mWrrrrmM.",
    ".mrrrYrrM.",
    "..rrYYYR..",
    "..rrrYrR..",
    "..LLLyLL..",
    "..rrrrRR..",
    "..rrRrRT..",
    "..TrRTRT..",
]
ARCHER_HEAD = [
    "...rrrrR..",
    "..rrrrrrR.",
    ".rHrrrrrrR",
    ".rrrRRRRR.",
    "rrrRsssss.",
    "rrRRssses.",
    ".rRcssssss",
    ".RRcsSSs..",
    "..RRRss...",
    "...RRR....",
]
ARCHER_TORSO = [
    "...RRRR...",
    "..hhhqhH..",
    "..hhqhhH..",
    "..hqhhHH..",
    "..hhhhHH..",
    "..LLLYLL..",
    "..hhhhHH..",
    "..hhHhHH..",
    "...hHhH...",
]
BUILDER_HEAD = [
    "..oooooO..",
    ".owoooooO.",
    "rrrrrrrrRr",
    "OOOOOOOOOO",
    ".ccsssss..",
    ".ccssses..",
    ".ccssssss.",
    ".cccSScs..",
    "..cccccc..",
    "...cccc...",
]
BUILDER_TORSO = [
    "...rrrR...",
    "..rrrrrR..",
    "..rlllRR..",
    "..rlllLR..",
    "..rlLlLR..",
    "..LLYLLL..",
    "..RlllLR..",
    "..RllLLR..",
    "...lLlL...",
]
SHIELD_FRONT = ["MmmmmM.", "mrrrrrM", "mrYYYrM", "mrrYrrM", "mrrYrrM", "mRrrrRM", ".mRrRM.", "..mRM..", "...M..."]
SHIELD_SIDE = [".mM.", "mrRM", "mrRM", "mYRM", "mrRM", "mrRM", ".mM.", "..M."]
QUIVER = ["f.f.f", "F.F.F", "qqqqq", ".qqQq", ".qqQq", ".qqQq", "..qQq", "..qQ."]
PACK = ["lLLl", "LllL", "lYlL", "LllL", "lLLL"]

CLASS_COLORS: dict[str, dict] = {
    "knight": {"thigh": ("m1", "m2"), "shin": ("m2", "m3"), "boot": ("m1", "m3"), "upper": ("m1", "m2"), "fore": ("m2", "m3"), "hand": "m1"},
    "archer": {"thigh": ("h1", "d_h1"), "shin": ("boot", "boot_back"), "boot": ("boot", "boot_back"), "upper": ("h0", "h1"), "fore": ("l0", "l1"), "hand": "k0"},
    "builder": {"thigh": ("l1", "d_l1"), "shin": ("l1", "d_l1"), "boot": ("boot", "boot_back"), "upper": ("team", "team_dark"), "fore": ("k0", "k1"), "hand": "k0"},
}


@dataclass
class Pose:
    front: tuple[float, float] = (7.0, 3.0)      # thigh, shin (degrees from straight down, + forward)
    back: tuple[float, float] = (-8.0, -7.0)
    arm_f: tuple[float, float] = (18.0, 48.0)    # upper arm, forearm
    arm_b: tuple[float, float] = (-12.0, 14.0)
    lean: float = 0.0                            # torso shear in px, + forward
    breath: int = 0                              # torso and head drop
    head: tuple[int, int] = (0, 0)
    cloth: float = -12.0                         # cape / plume angle, - backwards
    tool: float | None = 62.0                    # degrees, 0 forward, 90 up
    tool_kind: str = ""                          # "" = class default
    shield: str = "back"                         # back, side or front
    arms: bool = True
    air: float = 0.0                             # lift above the ground (no foot contact)
    sink: float = 0.0
    spin: float = 0.0                            # rotates the whole figure (deaths)
    shift: float = 0.0
    smear: tuple[float, float, float] | None = None     # from angle, to angle, strength
    ring: float = 0.0                            # strength of a full spin smear
    blink: bool = False
    back_view: bool = False
    extra: dict = field(default_factory=dict)


def legend(team: str) -> dict:
    lg = {
        "o": P["y1"], "O": P["y2"], "w": P["y0"], "c": P["hair"], "s": P["k0"], "S": P["k1"], "e": (26, 20, 38),
        "l": P["l0"], "L": P["l1"], "Y": P["y0"], "y": P["y1"], "W": P["m0"], "m": P["m1"], "M": P["m2"],
        "k": OUT, "n": P["s1"], "h": P["h0"], "H": P["h1"], "q": P["w1"], "Q": P["w2"], "f": P["ui_text"], "F": TEAM[team]["r"],
    }
    lg.update(TEAM[team])
    return lg


def color_of(key: str, team: str) -> Color:
    if key == "team":
        return TEAM[team]["r"]
    if key == "team_dark":
        return TEAM[team]["R"]
    if key.startswith("d_"):
        return darker(P[key[2:]], 0.78)
    return P[key]


def vec(angle: float, length: float) -> tuple[float, float]:
    a = math.radians(angle)
    return math.sin(a) * length, math.cos(a) * length


class Layer:
    def __init__(self) -> None:
        self.img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
        self.px = self.img.load()

    def dot(self, x: float, y: float, c: Color, a: int = 255) -> None:
        xi, yi = int(math.floor(x)), int(math.floor(y))
        if 0 <= xi < FRAME_W and 0 <= yi < FRAME_H:
            self.px[xi, yi] = c + (a,)

    def limb(self, p0: tuple[float, float], p1: tuple[float, float], colors: tuple[Color, Color], wide: bool = True) -> None:
        """Two or three pixels thick, lit on the upper-left side."""
        hi, lo = colors
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        n = max(1, int(math.hypot(dx, dy) * 2))
        flat = abs(dx) > abs(dy)
        for i in range(n + 1):
            x, y = p0[0] + dx * i / n, p0[1] + dy * i / n
            if flat:
                self.dot(x, y - 0.5, hi)
                self.dot(x, y + 0.5, lo if wide else hi)
            else:
                self.dot(x - 0.5, y, hi)
                self.dot(x + 0.5, y, lo if wide else hi)

    def grid(self, rows: list[str], x: int, y: int, lg: dict, shear: float = 0.0) -> None:
        h = len(rows)
        for yy, row in enumerate(rows):
            off = round(shear * (h - 1 - yy) / max(1, h - 1))
            for xx, ch in enumerate(row):
                if ch != ".":
                    self.dot(x + xx + off, y + yy, lg[ch])

    def done(self) -> Image.Image:
        return outline(self.img)


def leg_points(pose: Pose, which: str) -> tuple[tuple[float, float], tuple[float, float]]:
    thigh, shin = getattr(pose, which)
    knee = vec(thigh, THIGH)
    foot = vec(shin, SHIN)
    return knee, (knee[0] + foot[0], knee[1] + foot[1])


def draw_leg(team: str, cls: str, hip: tuple[float, float], pose: Pose, which: str) -> Image.Image:
    colors = CLASS_COLORS[cls]
    layer = Layer()
    knee, foot = leg_points(pose, which)
    back = which == "back"

    def tone(key: str) -> tuple[Color, Color]:
        a, b = (color_of(k, team) for k in colors[key])
        return (darker(a, 0.72), darker(b, 0.7)) if back else (a, b)

    k = (hip[0] + knee[0], hip[1] + knee[1])
    f = (hip[0] + foot[0], hip[1] + foot[1])
    layer.limb(hip, k, tone("thigh"))
    layer.limb(k, f, tone("shin"))
    hi, lo = tone("boot")
    tilt = getattr(pose, which)[1]
    if tilt > -35:
        for x in range(4):
            layer.dot(f[0] - 1.5 + x, f[1], hi if x < 3 else lo)
            layer.dot(f[0] - 1.5 + x, f[1] + 1, lo)
    else:                       # foot trailing behind, toes down
        for x in range(3):
            layer.dot(f[0] - 1.5 + x, f[1], hi)
            layer.dot(f[0] - 1.5 + x, f[1] + 1, lo)
        layer.dot(f[0] - 1.5, f[1] + 2, lo)
    return layer.done()


def hand_at(shoulder: tuple[float, float], arm: tuple[float, float]) -> tuple[tuple[float, float], tuple[float, float]]:
    e = vec(arm[0], UPPER)
    elbow = (shoulder[0] + e[0], shoulder[1] + e[1])
    w = vec(arm[1], FORE)
    return elbow, (elbow[0] + w[0], elbow[1] + w[1])


def draw_arm(team: str, cls: str, shoulder: tuple[float, float], arm: tuple[float, float], back: bool) -> Image.Image:
    colors = CLASS_COLORS[cls]
    layer = Layer()
    elbow, hand = hand_at(shoulder, arm)

    def tone(key: str) -> tuple[Color, Color]:
        a, b = (color_of(k, team) for k in colors[key])
        return (darker(a, 0.74), darker(b, 0.7)) if back else (a, b)

    layer.limb(shoulder, elbow, tone("upper"))
    layer.limb(elbow, hand, tone("fore"))
    hc = color_of(colors["hand"], team)
    hc = darker(hc, 0.76) if back else hc
    layer.dot(hand[0] - 0.5, hand[1] - 0.5, hc)
    layer.dot(hand[0] + 0.5, hand[1] - 0.5, hc)
    layer.dot(hand[0] - 0.5, hand[1] + 0.5, darker(hc, 0.85))
    layer.dot(hand[0] + 0.5, hand[1] + 0.5, darker(hc, 0.85))
    return layer.done()


def draw_tool(kind: str, hand: tuple[float, float], angle: float) -> Image.Image:
    layer = Layer()
    a = math.radians(angle)
    ux, uy = math.cos(a), -math.sin(a)
    nx, ny = uy, -ux                        # upper-left normal for forward-pointing tools
    if nx + ny > 0:
        nx, ny = -nx, -ny

    def along(t: float, off: float = 0.0) -> tuple[float, float]:
        return hand[0] + ux * t + nx * off, hand[1] + uy * t + ny * off

    def bar(t0: float, t1: float, c: Color, off: float = 0.0) -> None:
        n = int(abs(t1 - t0) * 2) + 1
        for i in range(n + 1):
            x, y = along(t0 + (t1 - t0) * i / n, off)
            layer.dot(x, y, c)

    if kind == "sword":
        bar(2.0, 13.0, P["m1"], -0.45)
        bar(2.0, 13.6, P["m0"], 0.45)
        bar(3.0, 8.0, P["m2"], -0.45)
        for k in range(-2, 3):
            x, y = along(1.4, float(k))
            layer.dot(x, y, P["y1"] if k else P["y0"])
        bar(-1.4, 0.8, P["w2"])
        layer.dot(*along(-2.2), P["y0"])
    elif kind == "dagger":
        bar(1.5, 7.0, P["m0"], 0.3)
        bar(1.5, 6.0, P["m2"], -0.5)
        for k in (-1, 0, 1):
            layer.dot(*along(1.0, float(k)), P["y1"])
        bar(-1.0, 0.6, P["w2"])
    elif kind == "pick":
        bar(-3.0, 10.0, P["w1"], 0.0)
        bar(-3.0, 10.0, P["w3"], -0.9)
        for k in range(-5, 6):
            curve = -0.10 * k * k + 10.5
            x, y = along(curve, float(k))
            layer.dot(x, y, P["m0"] if abs(k) > 3 else P["m1"])
            x, y = along(curve - 1.0, float(k))
            layer.dot(x, y, P["m2"])
    elif kind == "hammer":
        bar(-2.0, 8.0, P["w1"], 0.0)
        for k in range(-2, 3):
            for t in (7.0, 8.0, 9.0):
                layer.dot(*along(t, float(k)), P["m0"] if t == 9.0 else P["m1"] if k < 1 else P["m2"])
    elif kind == "bomb":
        for dy in range(-2, 2):
            for dx in range(-2, 2):
                if abs(dx + 0.5) + abs(dy + 0.5) < 2.6:
                    layer.dot(hand[0] + dx + 1, hand[1] + dy - 2, (66, 62, 80) if dx + dy > -2 else (120, 118, 140))
        layer.dot(hand[0] + 1.5, hand[1] - 5, P["f0"])
    return layer.done()


def draw_cape(team: str, shoulder: tuple[float, float], angle: float, length: float, wave: float) -> Image.Image:
    layer = Layer()
    red, dark, deep = TEAM[team]["R"], TEAM[team]["T"], darker(TEAM[team]["T"], 0.8)
    n = int(length * 2)
    for i in range(n + 1):
        t = i / n
        bend = angle * (0.35 + 0.65 * t) + math.sin(wave + t * 4.0) * 9.0 * t
        dx, dy = vec(bend, t * length)
        side = math.radians(bend)
        nx, ny = math.cos(side), -math.sin(side)          # across the cloth
        width = 2.0 + 2.4 * t
        steps = int(width * 2) + 1
        for k in range(steps + 1):
            off = width * 0.35 - width * k / steps
            c = red if k < steps * 0.4 else dark if k < steps * 0.8 else deep
            layer.dot(shoulder[0] - 1.0 + dx + nx * off, shoulder[1] + dy + ny * off, c)
    return layer.done()


def draw_plume(team: str, top: tuple[float, float], angle: float) -> Image.Image:
    layer = Layer()
    r, dark = TEAM[team]["r"], TEAM[team]["R"]
    for i in range(9):
        t = i / 8.0
        a = math.radians(95 + (-angle) * 0.9 + t * 95)
        x = top[0] + math.cos(a) * (1.0 + i * 0.75) * 0.95
        y = top[1] - math.sin(a) * (2.0 + 2.6 * math.sin(t * 2.4)) - 0.5
        layer.dot(x, y, lerp(r, (255, 255, 255), 0.25) if i < 4 else r)
        layer.dot(x, y + 1, r if i < 7 else dark)
        layer.dot(x - 0.8, y + 1.6, dark)
    return layer.done()


def smear_arc(center: tuple[float, float], a0: float, a1: float, strength: float, reach: float, tint: Color) -> Image.Image:
    img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    px = img.load()
    lo, hi = min(a0, a1), max(a0, a1)
    for y in range(FRAME_H):
        for x in range(FRAME_W):
            dx, dy = x + 0.5 - center[0], center[1] - (y + 0.5)
            d = math.hypot(dx, dy)
            ang = math.degrees(math.atan2(dy, dx))
            if ang < lo - 1:
                ang += 360
            if not lo <= ang <= hi:
                continue
            # bright at the leading edge (a1), thin and faint at the tail
            k = (ang - a0) / (a1 - a0)
            inner = reach - 1.2 - 5.0 * k
            if inner <= d <= reach:
                edge = 1.0 if d > reach - 1.3 else 0.62
                alpha = int(255 * strength * (0.12 + 0.88 * k * k) * edge)
                px[x, y] = lerp(tint, (255, 255, 255), 0.35 + 0.65 * k) + (alpha,)
    return img


def ring_smear(center: tuple[float, float], strength: float, phase: float) -> Image.Image:
    img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    px = img.load()
    for y in range(FRAME_H):
        for x in range(FRAME_W):
            dx, dy = (x + 0.5 - center[0]) / 17.5, (y + 0.5 - center[1]) / 5.0
            d = math.hypot(dx, dy)
            if 0.74 <= d <= 1.0:
                ang = (math.atan2(dy, dx) - phase) % math.tau
                k = 1.0 - ang / math.tau
                if k > 0.2:
                    px[x, y] = (255, 250, 232, int(230 * strength * k * k * (1.0 if d > 0.88 else 0.55)))
    return img


GEAR = {"knight": "sword", "archer": "dagger", "builder": "pick"}


def render(cls: str, team: str, pose: Pose) -> Image.Image:
    lg = legend(team)
    feet = [leg_points(pose, w)[1][1] for w in ("front", "back")]
    hip_y = ANCHOR[1] - max(feet) - 1.4 - pose.air + pose.sink
    hip = (ANCHOR[0] + pose.shift, hip_y)
    torso_x, torso_y = int(round(hip[0])) - 5, int(round(hip_y)) - TORSO_H + pose.breath
    shoulder_f = (hip[0] + 1.2 + pose.lean, torso_y + 2.0)
    shoulder_b = (hip[0] - 1.8 + pose.lean, torso_y + 2.0)
    head_x = torso_x + int(round(pose.lean * 1.4)) + pose.head[0]
    head_y = torso_y - 9 + pose.head[1]
    kind = pose.tool_kind or GEAR[cls]
    elbow_f, hand_f = hand_at(shoulder_f, pose.arm_f)
    _, hand_b = hand_at(shoulder_b, pose.arm_b)
    layers: list[Image.Image] = []

    if cls == "knight":
        layers.append(draw_cape(team, (shoulder_b[0], shoulder_b[1] - 0.5), pose.cloth, 10.0, pose.extra.get("wave", 0.0)))
    if cls == "archer":
        q = Layer()
        q.grid(QUIVER, int(round(shoulder_b[0])) - 4, int(round(shoulder_b[1])) - 4, lg)
        layers.append(q.done())
    if cls == "builder":
        q = Layer()
        q.grid(PACK, int(round(shoulder_b[0])) - 3, int(round(shoulder_b[1])) - 1, lg)
        layers.append(q.done())
    if pose.arms:
        layers.append(draw_arm(team, cls, shoulder_b, pose.arm_b, True))
    if cls == "knight" and pose.shield == "back":
        s = Layer()
        s.grid(SHIELD_SIDE, int(round(hand_b[0])) - 3, int(round(hand_b[1])) - 4, lg)
        layers.append(s.done())
    layers.append(draw_leg(team, cls, (hip[0] - 1.2, hip[1]), pose, "back"))
    layers.append(draw_leg(team, cls, (hip[0] + 1.0, hip[1]), pose, "front"))
    torso = Layer()
    torso.grid({"knight": KNIGHT_TORSO, "archer": ARCHER_TORSO, "builder": BUILDER_TORSO}[cls], torso_x, torso_y, lg, pose.lean)
    layers.append(torso.done())
    head = Layer()
    rows = {"knight": KNIGHT_HEAD, "archer": ARCHER_HEAD, "builder": BUILDER_HEAD}[cls]
    if pose.blink:
        rows = [r.replace("e", "S") for r in rows]
    head.grid(rows, head_x, head_y, lg)
    if cls == "knight":
        layers.append(draw_plume(team, (head_x + 3.5, head_y), pose.cloth))
    layers.append(head.done())
    if cls == "knight" and pose.shield == "side":
        s = Layer()
        s.grid(SHIELD_FRONT, int(round(hip[0] + pose.lean)) - 2, torso_y + 1, lg)
        layers.append(s.done())
    show_tool = pose.tool is not None and (pose.arms or kind == "none")
    if show_tool and pose.tool is not None and not pose.back_view:
        layers.append(draw_tool(kind, hand_f, pose.tool))
    if pose.arms:
        layers.append(draw_arm(team, cls, shoulder_f, pose.arm_f, False))
    if cls == "knight" and pose.shield == "front":
        s = Layer()
        s.grid(SHIELD_FRONT, int(round(hip[0] + 4 + pose.lean)), torso_y - 1, lg)
        layers.append(s.done())

    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    for layer in layers:
        canvas.alpha_composite(layer)
    if pose.spin:
        canvas = canvas.rotate(pose.spin, resample=Image.NEAREST, center=(ANCHOR[0], ANCHOR[1] - 3))
        # keep the lowest pixel on the ground
        box = canvas.getbbox()
        if box is not None:
            dropped = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            dropped.alpha_composite(canvas.crop(box), (box[0], max(0, ANCHOR[1] + 1 - (box[3] - box[1]) - int(pose.air))))
            canvas = dropped
    center = (shoulder_f[0], shoulder_f[1] + 2.0)
    if pose.smear is not None:
        a0, a1, power = pose.smear
        tint = lerp(TEAM[team]["r"], (255, 240, 190), 0.7)
        canvas.alpha_composite(smear_arc(center, a0, a1, power, pose.extra.get("reach", 17.0), tint))
    if pose.ring:
        canvas.alpha_composite(ring_smear((hip[0], torso_y + 4.0), pose.ring, pose.extra.get("phase", 0.0)))
    return canvas


# ------------------------------------------------------------------ cycles
def idle(i: int, n: int) -> Pose:
    t = i / n * math.tau
    down = 1 if 0.25 < i / n < 0.8 else 0
    return Pose(breath=down, arm_f=(18 + 2 * math.sin(t), 50 + 3 * math.sin(t)), arm_b=(-12, 12 + 3 * math.cos(t)),
                cloth=-10 - 4 * math.sin(t), tool=62 + 2 * math.sin(t), blink=i == n - 1, extra={"wave": t})


def run(i: int, n: int, carry: bool = True) -> Pose:
    t = i / n * math.tau

    def leg(phase: float) -> tuple[float, float]:
        thigh = 42 * math.sin(phase)
        return thigh + 4, thigh - 6 - 62 * max(0.0, math.cos(phase + 0.15))

    swing = math.sin(t)
    lift = 1.2 if abs(math.sin(t)) > 0.75 else 0.0
    arm_f = (12 - 20 * swing, 58 - 14 * swing) if carry else (-40 * swing, 40 - 30 * swing)
    return Pose(front=leg(t), back=leg(t + math.pi), arm_f=arm_f, arm_b=(34 * swing - 6, 30 + 40 * max(0.0, swing)),
                lean=1.6, air=lift, cloth=-48 - 10 * math.sin(2 * t), tool=58 + 8 * swing, head=(0, 0), extra={"wave": t * 2})


JUMP = [
    Pose(front=(48, -20), back=(-8, -30), arm_f=(60, 110), arm_b=(-50, -20), lean=0.8, cloth=4, tool=80, air=1.0),
    Pose(front=(58, -10), back=(10, -48), arm_f=(40, 95), arm_b=(-35, 0), lean=0.8, cloth=-4, tool=72, air=1.0),
]
FALL = [
    Pose(front=(26, 2), back=(-26, -42), arm_f=(95, 130), arm_b=(-80, -70), lean=-0.5, cloth=-118, tool=96, air=1.0),
    Pose(front=(30, -6), back=(-30, -36), arm_f=(102, 138), arm_b=(-88, -78), lean=-0.5, cloth=-128, tool=102, air=1.0, extra={"wave": 2.0}),
]
LAND = [
    Pose(front=(62, -34), back=(34, -52), arm_f=(30, 70), arm_b=(-40, 0), lean=1.6, cloth=-70, tool=40, head=(0, 1)),
    Pose(front=(38, -18), back=(8, -30), arm_f=(22, 58), arm_b=(-24, 8), lean=0.8, cloth=-34, tool=54),
]
CLIMB = [
    Pose(front=(50, -40), back=(4, -20), arm_f=(150, 168), arm_b=(96, 140), lean=0.6, cloth=-6, tool=None, head=(0, 0), back_view=True, air=1.0),
    Pose(front=(30, -30), back=(22, -34), arm_f=(136, 160), arm_b=(118, 156), lean=0.6, cloth=-2, tool=None, back_view=True, air=1.0),
    Pose(front=(4, -20), back=(50, -40), arm_f=(96, 140), arm_b=(150, 168), lean=0.6, cloth=-6, tool=None, back_view=True, air=1.0),
    Pose(front=(22, -34), back=(30, -30), arm_f=(118, 156), arm_b=(136, 160), lean=0.6, cloth=-10, tool=None, back_view=True, air=1.0),
]
HURT = [Pose(front=(20, 6), back=(-22, -28), arm_f=(70, 120), arm_b=(-60, -30), lean=-2.2, head=(-1, 0), cloth=14, tool=110)]
DIE = [
    Pose(front=(22, 4), back=(-24, -30), arm_f=(90, 140), arm_b=(-80, -40), lean=-2.4, head=(-1, 0), cloth=20, tool=120),
    Pose(front=(36, 10), back=(-10, -20), arm_f=(120, 150), arm_b=(-100, -60), lean=-2.4, cloth=40, tool=None, spin=32, air=3.0),
    Pose(front=(44, 12), back=(4, -8), arm_f=(130, 160), arm_b=(-110, -80), lean=-1.6, cloth=40, tool=None, spin=64, air=2.0),
    Pose(front=(30, 14), back=(6, -4), arm_f=(140, 160), arm_b=(-120, -100), lean=-0.6, cloth=20, tool=None, spin=90, air=1.0),
    Pose(front=(24, 12), back=(8, 0), arm_f=(150, 165), arm_b=(-130, -120), lean=0.0, cloth=14, tool=None, spin=90, air=0.0, blink=True),
]
BRACE = dict(front=(34, 2), back=(-30, -32))


def arms_for(angle: float) -> tuple[float, float]:
    """Arm angles that put the hand where a tool held at `angle` wants it."""
    a = 90 - (90 - angle) * 1.0
    return a * 0.8 + 10, a * 0.95 + 24


def strike(angle: float, **kw) -> Pose:
    upper, fore = arms_for(angle)
    base = Pose(**BRACE, arm_f=(upper, fore), arm_b=(-34, 10), tool=angle, lean=0.6, cloth=-20)
    return replace(base, **kw)


KNIGHT_EXTRA = {
    "charge": ([strike(138, lean=-1.2, front=(40, 4), back=(-34, -30), cloth=-8),
                strike(144, lean=-1.2, front=(42, 4), back=(-34, -32), cloth=-12, breath=1),
                strike(148, lean=-1.4, front=(43, 4), back=(-35, -32), cloth=-16, breath=1, extra={"wave": 2.0})], 9.0, True),
    "slash": ([strike(128, lean=-0.8), strike(52, smear=(125, 30, 0.85), lean=1.0), strike(-18, smear=(95, -32, 1.0), lean=1.8, cloth=-36),
               strike(-46, smear=(20, -52, 0.45), lean=1.8, cloth=-44), strike(-38, lean=1.2, cloth=-30), strike(10, lean=0.6)], 22.0, False),
    "power": ([strike(152, lean=-1.8, front=(44, 4), back=(-38, -36)), strike(96, smear=(155, 80, 0.8), lean=0.6),
               strike(4, smear=(140, -12, 1.0), lean=2.4, cloth=-50, front=(52, 6), back=(-44, -52), extra={"reach": 20.0}),
               strike(-58, smear=(70, -66, 0.85), lean=2.6, cloth=-60, front=(54, 4), back=(-46, -56), extra={"reach": 20.0}),
               strike(-64, smear=(-10, -70, 0.35), lean=2.4, cloth=-48, front=(52, 4), back=(-44, -54), extra={"reach": 20.0}),
               strike(-60, lean=2.0, cloth=-36), strike(-30, lean=1.4, cloth=-28), strike(24, lean=0.8)], 16.0, False),
    "spin": ([strike(8, ring=0.7, extra={"phase": 0.0, "wave": 0.0}, cloth=-60), strike(176, ring=1.0, extra={"phase": 1.6}, cloth=40, lean=-0.6),
              strike(182, ring=1.0, extra={"phase": 3.1}, cloth=60, lean=-0.4), strike(4, ring=1.0, extra={"phase": 4.7}, cloth=-70, lean=0.6),
              strike(-4, ring=0.8, extra={"phase": 6.2}, cloth=-70), strike(176, ring=0.6, extra={"phase": 7.8}, cloth=50),
              strike(2, ring=0.4, extra={"phase": 9.4}, cloth=-50), strike(30, ring=0.15, extra={"phase": 10.6}, cloth=-30)], 16.0, False),
    "block": ([strike(120, shield="front", arm_b=(60, 80), lean=-0.4, front=(26, 2), back=(-22, -24)),
               strike(118, shield="front", arm_b=(58, 78), lean=-0.6, front=(26, 2), back=(-22, -24), breath=1)], 3.0, True),
    "rush": ([strike(150, shield="front", arm_b=(70, 90), lean=3.2, front=(62, -10), back=(-58, -74), cloth=-84),
              strike(154, shield="front", arm_b=(70, 90), lean=3.2, front=(-20, -60), back=(40, 10), cloth=-92, extra={"wave": 2.5})], 14.0, True),
    "throw": ([strike(150, tool_kind="bomb", lean=-1.4), strike(110, tool_kind="bomb", lean=-0.4), strike(30, tool=None, lean=1.8, cloth=-40),
               strike(10, tool=None, lean=1.2)], 14.0, False),
}
ARCHER_EXTRA = {
    "stab": ([strike(30, lean=-0.8, arm_f=(-30, 40), arms=True), strike(2, lean=2.0, arm_f=(86, 88), smear=(24, -8, 0.7), extra={"reach": 16.0}),
              strike(0, lean=2.2, arm_f=(88, 90)), strike(14, lean=1.0, arm_f=(40, 70))], 14.0, False),
    "draw": ([Pose(**BRACE, arms=False, tool=None, lean=-0.6, cloth=-10), Pose(**BRACE, arms=False, tool=None, lean=-0.8, breath=1, cloth=-14)], 3.0, True),
}
BUILDER_EXTRA = {
    "swing": ([strike(136, lean=-1.2), strike(84, smear=(130, 70, 0.6), lean=0.6, extra={"reach": 15.0}),
               strike(-20, smear=(84, -28, 0.8), lean=2.0, extra={"reach": 15.0}), strike(-40, lean=2.0), strike(6, lean=1.0)], 20.0, False),
    "hammer": ([strike(112, tool_kind="hammer", lean=-0.6), strike(50, tool_kind="hammer", lean=0.4), strike(-14, tool_kind="hammer", lean=1.4, smear=(50, -18, 0.5), extra={"reach": 13.0}),
                strike(20, tool_kind="hammer", lean=0.6)], 18.0, False),
    "place": ([Pose(arm_f=(30, 80), arm_b=(20, 70), tool=None, lean=0.4), Pose(arm_f=(78, 92), arm_b=(70, 88), tool=None, lean=1.6),
               Pose(arm_f=(60, 84), arm_b=(50, 78), tool=None, lean=0.8)], 16.0, False),
}


def base_anims(cls: str) -> dict:
    anims = {
        "idle": ([idle(i, 6) for i in range(6)], 5.0, True),
        "run": ([run(i, 8, cls != "archer") for i in range(8)], 15.0, True),
        "jump": (JUMP, 8.0, False),
        "fall": (FALL, 8.0, True),
        "land": (LAND, 14.0, False),
        "climb": (CLIMB, 8.0, True),
        "hurt": (HURT, 1.0, False),
        "die": (DIE, 11.0, False),
        "crew": ([Pose(front=(22, 4), back=(-18, -18), arm_f=(66, 84), arm_b=(56, 80), tool=None, lean=1.2, breath=b, cloth=-16) for b in (0, 1)], 2.5, True),
    }
    if cls == "archer":       # the rotating bow sheet brings the arms
        for name in ("idle", "run", "jump", "fall", "land", "hurt"):
            frames, fps, loop = anims[name]
            anims[name] = ([replace(p, arms=False, tool=None) for p in frames], fps, loop)
    return anims


def anims_for(cls: str) -> dict:
    anims = base_anims(cls)
    anims.update({"knight": KNIGHT_EXTRA, "archer": ARCHER_EXTRA, "builder": BUILDER_EXTRA}[cls])
    return anims


# ------------------------------------------------------------------ bow
BOW_SIZE = 30
BOW_PIVOT = (11, 15)
BOW_FRAMES = 4                 # relaxed, half drawn, fully drawn, released


def bow_frame(team: str, stage: int) -> Image.Image:
    img = Image.new("RGBA", (BOW_SIZE, BOW_SIZE), (0, 0, 0, 0))

    def put(c: Image.Image, x: float, y: float, col: Color) -> None:
        xi, yi = int(math.floor(x)), int(math.floor(y))
        if 0 <= xi < BOW_SIZE and 0 <= yi < BOW_SIZE:
            c.putpixel((xi, yi), col + (255,))

    px0, py0 = BOW_PIVOT
    grip = px0 + 9
    sleeve, sleeve_d = P["h0"], P["h1"]
    glove, skin = P["l0"], P["k0"]
    bend = [0.0, 1.2, 2.2, -0.4][stage]
    nock = [grip - 3.4, grip - 6.0, grip - 9.0, grip - 3.0][stage]
    # back arm: elbow out behind, hand at the string
    back = Image.new("RGBA", img.size, (0, 0, 0, 0))
    n = 14
    for i in range(n + 1):
        t = i / n
        ex, ey = px0 - 2.5 - (2.0 if stage in (1, 2) else 0.0), py0 + (2.5 if stage in (0, 3) else 0.5)
        x = (1 - t) ** 2 * px0 + 2 * (1 - t) * t * ex + t * t * nock
        y = (1 - t) ** 2 * py0 + 2 * (1 - t) * t * ey + t * t * py0
        put(back, x, y - 0.5, sleeve if t < 0.5 else glove)
        put(back, x, y + 0.5, sleeve_d if t < 0.5 else P["l1"])
    put(back, nock, py0 - 0.5, skin)
    put(back, nock, py0 + 0.5, P["k1"])
    img.alpha_composite(outline(back))
    # string
    string = Image.new("RGBA", img.size, (0, 0, 0, 0))
    tip_x = grip - 1.0 - bend
    for y in range(-11, 12):
        t = abs(y) / 11.0
        wob = math.sin(y * 1.3) * 0.7 if stage == 3 else 0.0
        put(string, nock + (tip_x - nock) * t + wob, py0 + y, (236, 230, 214))
    img.alpha_composite(string)
    # bow limbs: recurved
    limb = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for y in range(-11, 12):
        t = abs(y) / 11.0
        curve = 3.2 * math.sin(t * math.pi * 0.62) - 1.0
        x = grip + 2.0 - 3.0 * t * t - bend * t * t + curve * 0.6
        put(limb, x, py0 + y, P["w0"] if y < 0 else P["w1"])
        put(limb, x - 1, py0 + y, P["w2"])
    for y in (-2, -1, 0, 1):
        put(limb, grip + 1.2, py0 + y, TEAM[team]["r"])
    img.alpha_composite(outline(limb))
    # front arm to the grip
    arm = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for x in range(px0, grip + 1):
        put(arm, x, py0 - 0.5, sleeve if x < px0 + 4 else glove)
        put(arm, x, py0 + 0.5, sleeve_d if x < px0 + 4 else P["l1"])
    put(arm, grip + 1, py0 - 0.5, skin)
    put(arm, grip + 1, py0 + 0.5, P["k1"])
    img.alpha_composite(outline(arm))
    if stage in (1, 2):
        arrow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        for x in range(int(nock), grip + 5):
            put(arrow, x, py0 - 1.5, P["w0"])
        put(arrow, grip + 5, py0 - 1.5, P["m0"])
        put(arrow, grip + 6, py0 - 1.5, P["m0"])
        put(arrow, nock - 1, py0 - 2.5, TEAM[team]["r"])
        put(arrow, nock, py0 - 2.5, TEAM[team]["r"])
        img.alpha_composite(arrow)
    return img


def build() -> list[str]:
    written = []
    for cls in ("knight", "archer", "builder"):
        anims = anims_for(cls)
        poses: list[Pose] = []
        meta_anims = {}
        for name, (frames, fps, loop) in anims.items():
            meta_anims[name] = {"frames": list(range(len(poses), len(poses) + len(frames))), "fps": fps, "loop": loop}
            poses += frames
        for team in TEAM:
            sheet = Image.new("RGBA", (FRAME_W * len(poses), FRAME_H), (0, 0, 0, 0))
            for i, pose in enumerate(poses):
                sheet.alpha_composite(render(cls, team, pose), (i * FRAME_W, 0))
            name = f"{cls}_{team}.png"
            save(sheet, OUT_DIR / name)
            written.append(name)
        meta: dict = {"frame_size": [FRAME_W, FRAME_H], "anchor": list(ANCHOR), "animations": meta_anims}
        if cls == "archer":
            meta["bow_pivot"] = [1, -15]
            meta["bow_size"] = [BOW_SIZE, BOW_SIZE]
            meta["bow_center"] = list(BOW_PIVOT)
            meta["bow_frames"] = BOW_FRAMES
        (OUT_DIR / f"{cls}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8", newline=chr(10))
        written.append(f"{cls}.json")
    for team in TEAM:
        sheet = Image.new("RGBA", (BOW_SIZE * BOW_FRAMES, BOW_SIZE), (0, 0, 0, 0))
        for stage in range(BOW_FRAMES):
            sheet.alpha_composite(bow_frame(team, stage), (stage * BOW_SIZE, 0))
        save(sheet, OUT_DIR / f"bow_{team}.png", preview_scale=6)
        written.append(f"bow_{team}.png")
    return written


if __name__ == "__main__":
    print(build())
