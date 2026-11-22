"""Sound Forge: every sound effect is synthesised from code (numpy), like the art.

Each sound is a small recipe of oscillators, filtered noise, plucked strings
and envelopes, rendered deterministically to 16-bit mono WAV at 22050 Hz in
game/assets/generated/audio/. Recipes are short on purpose: phones mix them
cheaply and the whole set stays tiny.
"""
from __future__ import annotations

import wave
import zlib
from pathlib import Path

import numpy as np

from pf import OUT_DIR

RATE = 22050
AUDIO_DIR = OUT_DIR / "audio"


def rng(name: str) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(name.encode()))


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def env(n: int, attack: float, decay: float) -> np.ndarray:
    """Linear attack then exponential decay (time constants in seconds)."""
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    return a * np.exp(-np.maximum(t - attack, 0.0) / max(decay, 1e-4))


def band_noise(r: np.random.Generator, seconds: float, lo: float, hi: float) -> np.ndarray:
    n = int(seconds * RATE)
    spec = np.fft.rfft(r.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    spec[(freqs < lo) | (freqs > hi)] = 0.0
    out = np.fft.irfft(spec, n)
    return out / (np.max(np.abs(out)) + 1e-9)


def sweep(f0: float, f1: float, seconds: float, shape: str = "sine") -> np.ndarray:
    t = t_axis(seconds)
    freq = f0 * (f1 / f0) ** (t / seconds)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    if shape == "square":
        return np.sign(np.sin(phase))
    if shape == "triangle":
        return 2.0 / np.pi * np.arcsin(np.sin(phase))
    if shape == "saw":
        return 2.0 * ((phase / (2 * np.pi)) % 1.0) - 1.0
    return np.sin(phase)


def pluck(freq: float, seconds: float, damping: float, r: np.random.Generator) -> np.ndarray:
    """Karplus-Strong plucked string."""
    n = int(seconds * RATE)
    period = max(2, int(RATE / freq))
    buf = r.uniform(-1, 1, period)
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = damping * 0.5 * (buf[i % period] + buf[(i + 1) % period])
    return out


def bells(freqs: list[float], seconds: float, decay: float) -> np.ndarray:
    t = t_axis(seconds)
    out = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / (decay * (1.0 + 300.0 / f))) for f in freqs)
    return out / len(freqs)


def mix(*parts: np.ndarray) -> np.ndarray:
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def notes(seq: list[tuple[float, float]], shape: str, gap: float = 0.0) -> np.ndarray:
    """(frequency Hz or 0 for rest, seconds) pairs, each with a short envelope."""
    out = []
    for f, d in seq:
        if f <= 0:
            out.append(np.zeros(int(d * RATE)))
            continue
        tone = sweep(f, f, d, shape) * env(int(d * RATE), 0.005, d * 0.45)
        out.append(tone)
        if gap:
            out.append(np.zeros(int(gap * RATE)))
    return np.concatenate(out)


# ------------------------------------------------------------------ recipes
def swing() -> np.ndarray:
    r = rng("swing")
    n = band_noise(r, 0.18, 500, 4000)
    return n * env(len(n), 0.05, 0.05) * np.linspace(0.6, 1.0, len(n)) * 0.7


def swing_heavy() -> np.ndarray:
    r = rng("swing_heavy")
    n = band_noise(r, 0.3, 250, 2500)
    return n * env(len(n), 0.09, 0.08) * 0.9


def hit() -> np.ndarray:
    r = rng("hit")
    thump = sweep(150, 55, 0.16) * env(int(0.16 * RATE), 0.002, 0.05)
    click = band_noise(r, 0.05, 1500, 6000) * env(int(0.05 * RATE), 0.001, 0.01)
    return mix(thump, click * 0.5)


def block() -> np.ndarray:
    r = rng("block")
    ring = bells([860, 1290, 2070, 2980, 3710], 0.45, 0.09)
    click = band_noise(r, 0.03, 2000, 8000) * env(int(0.03 * RATE), 0.001, 0.006)
    return mix(ring * 0.9, click * 0.6)


def bow_draw() -> np.ndarray:
    r = rng("bow_draw")
    creak = sweep(70, 110, 0.4, "saw") * 0.25 + band_noise(r, 0.4, 300, 1800) * 0.15
    return creak * env(len(creak), 0.12, 0.25)


def bow_shoot() -> np.ndarray:
    r = rng("bow_shoot")
    twang = pluck(196, 0.3, 0.996, r)
    whoosh = band_noise(r, 0.15, 800, 5000) * env(int(0.15 * RATE), 0.01, 0.04)
    return mix(twang * 0.8, whoosh * 0.35)


def arrow_hit() -> np.ndarray:
    r = rng("arrow_hit")
    knock = sweep(320, 180, 0.08) * env(int(0.08 * RATE), 0.001, 0.02)
    return mix(knock, band_noise(r, 0.04, 1000, 4000) * env(int(0.04 * RATE), 0.001, 0.008) * 0.4)


def fuse() -> np.ndarray:
    r = rng("fuse")
    hiss = band_noise(r, 0.35, 3000, 9000)
    crackle = (r.random(len(hiss)) < 0.01) * r.uniform(-1, 1, len(hiss))
    return (hiss * 0.25 + crackle * 0.6) * env(len(hiss), 0.02, 0.2)


def explosion() -> np.ndarray:
    r = rng("explosion")
    boom = sweep(90, 30, 1.1) * env(int(1.1 * RATE), 0.005, 0.35)
    rumble = band_noise(r, 1.1, 40, 900) * env(int(1.1 * RATE), 0.004, 0.3)
    crack = band_noise(r, 0.12, 1500, 9000) * env(int(0.12 * RATE), 0.001, 0.03)
    return mix(boom * 0.9, rumble * 0.8, crack * 0.5)


def dig(material: str) -> np.ndarray:
    r = rng("dig_" + material)
    if material == "stone":
        return mix(bells([1450, 2300, 3300], 0.12, 0.03) * 0.6,
                   band_noise(r, 0.06, 1500, 7000) * env(int(0.06 * RATE), 0.001, 0.012) * 0.7)
    if material == "wood":
        return mix(sweep(260, 170, 0.09) * env(int(0.09 * RATE), 0.001, 0.025),
                   band_noise(r, 0.05, 600, 3000) * env(int(0.05 * RATE), 0.001, 0.01) * 0.4)
    n = band_noise(r, 0.09, 150, 1600)
    return n * env(len(n), 0.002, 0.025) * 0.8


def place() -> np.ndarray:
    return sweep(220, 140, 0.07) * env(int(0.07 * RATE), 0.001, 0.02) * 0.8


def crumble() -> np.ndarray:
    r = rng("crumble")
    n = band_noise(r, 0.35, 120, 2500)
    grains = (r.random(len(n)) < 0.02).astype(float)
    grains = np.convolve(grains, np.exp(-np.arange(200) / 30.0))[: len(n)]
    return n * grains * env(len(n), 0.005, 0.15) * 0.9


def collapse() -> np.ndarray:
    r = rng("collapse")
    rumble = band_noise(r, 1.0, 30, 500) * env(int(1.0 * RATE), 0.01, 0.35)
    return mix(rumble, crumble() * 0.6)


def jump() -> np.ndarray:
    return sweep(300, 520, 0.08, "triangle") * env(int(0.08 * RATE), 0.004, 0.03) * 0.25


def land() -> np.ndarray:
    r = rng("land")
    return band_noise(r, 0.06, 80, 900) * env(int(0.06 * RATE), 0.001, 0.015) * 0.5


def death() -> np.ndarray:
    r = rng("death")
    tone = sweep(440, 110, 0.45, "square") * env(int(0.45 * RATE), 0.005, 0.18) * 0.18
    poof = band_noise(r, 0.3, 300, 3000) * env(int(0.3 * RATE), 0.01, 0.1) * 0.4
    return mix(tone, poof)


def rush() -> np.ndarray:
    r = rng("rush")
    n = band_noise(r, 0.3, 300, 3000)
    return n * env(len(n), 0.04, 0.1) * np.linspace(1.0, 0.5, len(n))


def flag_taken() -> np.ndarray:
    return notes([(523, 0.09), (659, 0.09), (784, 0.18)], "square") * 0.22


def flag_returned() -> np.ndarray:
    return notes([(659, 0.1), (494, 0.2)], "triangle") * 0.4


def flag_captured() -> np.ndarray:
    lead = notes([(523, 0.12), (659, 0.12), (784, 0.12), (1047, 0.4)], "square") * 0.2
    bass = notes([(131, 0.36), (196, 0.4)], "triangle") * 0.4
    return mix(lead, bass)


def horn() -> np.ndarray:
    t = t_axis(1.1)
    tone = sum(np.sin(2 * np.pi * 146.8 * k * t) / k for k in range(1, 7))
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5 * t)
    tone = sum(np.sin(2 * np.pi * 146.8 * k * np.cumsum(vib) / RATE) / k for k in range(1, 7))
    return tone * env(len(t), 0.15, 0.6) * 0.35


def click() -> np.ndarray:
    return sweep(1200, 900, 0.03, "triangle") * env(int(0.03 * RATE), 0.001, 0.008) * 0.35


def respawn() -> np.ndarray:
    return bells([880, 1320, 1760], 0.4, 0.08) * env(int(0.4 * RATE), 0.05, 0.12) * 0.5


def victory() -> np.ndarray:
    lead = notes([(392, 0.15), (523, 0.15), (659, 0.15), (784, 0.3), (659, 0.15), (784, 0.6)], "square") * 0.18
    bass = notes([(131, 0.45), (175, 0.45), (196, 0.6)], "triangle") * 0.4
    return mix(lead, bass)


def defeat() -> np.ndarray:
    lead = notes([(392, 0.25), (370, 0.25), (349, 0.25), (262, 0.7)], "triangle") * 0.4
    return lead


def tree_creak() -> np.ndarray:
    """Wood fibres snapping, then the rush of a falling crown."""
    r = rng("tree_creak")
    n = int(1.0 * RATE)
    out = np.zeros(n)
    t = 0.0
    while t < 0.75:
        i = int(t * RATE)
        snap = band_noise(r, 0.03, 500, 4000) * env(int(0.03 * RATE), 0.0005, 0.008)
        out[i:i + len(snap)] += snap * (0.35 + 0.5 * t)
        t += float(r.uniform(0.03, 0.13)) * (1.1 - t)
    groan = sweep(140, 70, 0.8, "saw") * env(int(0.8 * RATE), 0.15, 0.3) * 0.22
    out[:len(groan)] += groan
    rush_n = band_noise(r, 0.6, 600, 5000) * np.linspace(0.0, 0.4, int(0.6 * RATE)) ** 2
    out[-len(rush_n):] += rush_n
    return out


def catapult() -> np.ndarray:
    r = rng("catapult")
    thud = sweep(160, 50, 0.3) * env(int(0.3 * RATE), 0.002, 0.08)
    arm = band_noise(r, 0.35, 200, 2500) * env(int(0.35 * RATE), 0.02, 0.1) * 0.6
    rattle = band_noise(r, 0.5, 900, 3000) * env(int(0.5 * RATE), 0.1, 0.1) * 0.2
    return mix(mix(thud, arm), rattle)


def ballista() -> np.ndarray:
    r = rng("ballista")
    string = pluck(92, 0.4, 0.985, r) * 0.9
    whoosh = band_noise(r, 0.25, 800, 5000) * env(int(0.25 * RATE), 0.005, 0.06) * 0.5
    return mix(string, whoosh)


def ram() -> np.ndarray:
    r = rng("ram")
    boom = sweep(110, 40, 0.4) * env(int(0.4 * RATE), 0.001, 0.12)
    crack = band_noise(r, 0.15, 300, 3000) * env(int(0.15 * RATE), 0.001, 0.04) * 0.7
    return mix(boom, crack)


def machine_break() -> np.ndarray:
    return mix(collapse(), tree_creak() * 0.5)


def gather() -> np.ndarray:
    return notes([(880, 0.05), (1175, 0.09)], "triangle") * 0.3


def chop() -> np.ndarray:
    r = rng("chop")
    knock = sweep(420, 180, 0.09, "triangle") * env(int(0.09 * RATE), 0.001, 0.025)
    bark = band_noise(r, 0.1, 700, 4500) * env(int(0.1 * RATE), 0.001, 0.03) * 0.7
    return mix(knock, bark)


def spike_hit() -> np.ndarray:
    r = rng("spike")
    return mix(band_noise(r, 0.12, 2500, 8000) * env(int(0.12 * RATE), 0.001, 0.03), bells([2100, 2900], 0.2, 0.05) * 0.3)


SOUNDS = {
    "swing": swing, "swing_heavy": swing_heavy, "hit": hit, "block": block,
    "bow_draw": bow_draw, "bow_shoot": bow_shoot, "arrow_hit": arrow_hit,
    "fuse": fuse, "explosion": explosion,
    "dig_dirt": lambda: dig("dirt"), "dig_stone": lambda: dig("stone"), "dig_wood": lambda: dig("wood"),
    "place": place, "crumble": crumble, "collapse": collapse,
    "jump": jump, "land": land, "death": death, "rush": rush,
    "flag_taken": flag_taken, "flag_returned": flag_returned, "flag_captured": flag_captured,
    "horn": horn, "click": click, "respawn": respawn, "victory": victory, "defeat": defeat,
    "tree_creak": tree_creak, "catapult": catapult, "ballista": ballista, "ram": ram,
    "machine_break": machine_break, "gather": gather, "chop": chop, "spike_hit": spike_hit,
}


def write_wav(path: Path, samples: np.ndarray, peak: float = 0.9) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    s = samples / (np.max(np.abs(samples)) + 1e-9) * peak
    fade = min(64, len(s))
    s[-fade:] *= np.linspace(1.0, 0.0, fade)
    data = (s * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


LOUDNESS = {"gather": 0.45, "chop": 0.6, "jump": 0.35, "land": 0.5, "click": 0.5, "place": 0.6, "dig_dirt": 0.6, "swing": 0.6, "bow_draw": 0.5}


def build() -> list[str]:
    written = []
    for name, recipe in SOUNDS.items():
        write_wav(AUDIO_DIR / f"{name}.wav", recipe(), LOUDNESS.get(name, 0.9))
        written.append(f"audio/{name}.wav")
    return written


if __name__ == "__main__":
    print(build())
