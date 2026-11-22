"""Music Forge: the soundtrack, composed as scores and synthesised from code.

Three original loops (menu waltz, builders' jig, battle march) and two
stingers. Instruments are physical or additive models: double-course lute
(Karplus-Strong), wooden flute with breath, bowed fiddle and cello with
formants, horns, a choir, drone, frame drum, war drums, tambourine and bells,
placed in stereo inside a synthetic stone hall (convolution reverb). Melodies
and chords are written out by hand below. Rendered with numpy, encoded to OGG
Vorbis with ffmpeg; loops are seamless because tails fold into the start.
"""
from __future__ import annotations

import subprocess
import wave
import zlib
from pathlib import Path

import numpy as np

from sfx import AUDIO_DIR

RATE = 32000
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name: str) -> float:
    """'F#4', 'Bb3' -> frequency."""
    semi = NOTE[name[0]]
    rest = name[1:]
    while rest and rest[0] in "#b":
        semi += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 440.0 * 2 ** ((12 * (int(rest) + 1) + semi - 69) / 12)


def rng_for(*parts: object) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(":".join(map(str, parts)).encode()))


def axis(seconds: float) -> np.ndarray:
    return np.arange(max(1, int(seconds * RATE))) / RATE


def adsr(n: int, attack: float, release: float, sustain: float = 1.0, decay: float = 0.1) -> np.ndarray:
    t = np.arange(n) / RATE
    total = n / RATE
    e = np.minimum(1.0, t / max(attack, 1e-4))
    e *= sustain + (1.0 - sustain) * np.exp(-np.maximum(t - attack, 0.0) / max(decay, 1e-4))
    e *= np.clip((total - t) / max(release, 1e-4), 0.0, 1.0)
    return e


def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    roll = 1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** 4) / (1.0 + (f / hi) ** 4)
    return np.fft.irfft(spec * roll, len(x))


def tone_balance(x: np.ndarray) -> np.ndarray:
    """Phone speakers: trim the sub-bass, open up the presence range."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    gain = 1.0 / (1.0 + (40.0 / np.maximum(f, 1.0)) ** 4)
    gain *= 0.58 + 0.42 / (1.0 + (115.0 / np.maximum(f, 1.0)) ** 3)
    gain *= 1.0 + 0.9 / (1.0 + (2300.0 / np.maximum(f, 1.0)) ** 2)
    gain *= 1.0 / (1.0 + (f / 14500.0) ** 8)
    return np.fft.irfft(spec * gain, len(x))


def formants(x: np.ndarray, peaks: list[tuple[float, float, float]], floor: float = 0.15) -> np.ndarray:
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    shape = np.full(len(f), floor)
    for center, width, gain in peaks:
        shape += gain * np.exp(-0.5 * ((f - center) / width) ** 2)
    return np.fft.irfft(spec * shape, len(x))


# ------------------------------------------------------------------ instruments
def string_pluck(freq: float, seconds: float, damp: float, r: np.random.Generator, bright: float = 0.5) -> np.ndarray:
    n = max(4, int(RATE / freq - 0.5))
    buf = r.uniform(-1, 1, n)
    for _ in range(int(1 + (1 - bright) * 5)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    pick = max(1, int(n * 0.18))
    buf = buf - np.roll(buf, pick)
    periods = int(seconds * RATE / n) + 2
    out = np.empty(periods * n)
    for k in range(periods):
        out[k * n:(k + 1) * n] = buf
        buf = damp * (0.5 * buf + 0.5 * np.roll(buf, 1))
    # correct the pitch lost to the integer delay length
    actual = RATE / (n + 0.5)
    count = int(seconds * RATE)
    return np.interp(np.arange(count) * (freq / actual), np.arange(len(out)), out, right=0.0)


def lute(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    length = max(seconds * 1.6, 0.9)
    a = string_pluck(freq, length, 0.996, r, 0.45 + 0.3 * vel)
    b = string_pluck(freq * 1.0025, length, 0.995, r, 0.4)
    x = a + 0.7 * b
    x = formants(x, [(210, 90, 0.9), (430, 140, 0.7), (1100, 500, 0.5), (2600, 1200, 0.35)], 0.22)
    return x / (np.max(np.abs(x)) + 1e-9) * vel * adsr(len(x), 0.002, 0.12)


def harp(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    x = string_pluck(freq, 1.8, 0.9985, r, 0.2)
    return x / (np.max(np.abs(x)) + 1e-9) * vel * adsr(len(x), 0.003, 0.4)


def vibrato(n: int, rate: float, depth: float, delay: float, r: np.random.Generator) -> np.ndarray:
    t = np.arange(n) / RATE
    amount = np.clip((t - delay) / 0.25, 0.0, 1.0) * depth
    return 1.0 + amount * np.sin(2 * np.pi * rate * t + r.uniform(0, 6.28))


def flute(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    n = int((seconds + 0.08) * RATE)
    phase = 2 * np.pi * np.cumsum(freq * vibrato(n, 5.1, 0.006, 0.16, r)) / RATE
    x = np.sin(phase) + 0.28 * np.sin(2 * phase + 0.4) + 0.14 * np.sin(3 * phase) + 0.05 * np.sin(4 * phase)
    breath = band(r.standard_normal(n), freq * 0.9, freq * 4.0)
    breath /= np.max(np.abs(breath)) + 1e-9
    chiff = np.exp(-np.arange(n) / RATE / 0.03)
    x = x * adsr(n, 0.05, 0.08, 0.85, 0.2) + breath * (0.05 + 0.22 * chiff) * adsr(n, 0.01, 0.08)
    return x * 0.6 * vel


def bowed(freq: float, seconds: float, vel: float, r: np.random.Generator, body: list, harmonics: int, attack: float) -> np.ndarray:
    n = int((seconds + 0.1) * RATE)
    phase = 2 * np.pi * np.cumsum(freq * vibrato(n, 5.6, 0.0055, 0.2, r)) / RATE
    x = np.zeros(n)
    for k in range(1, harmonics + 1):
        if freq * k > RATE * 0.45:
            break
        x += np.sin(k * phase + r.uniform(0, 6.28)) / k ** 0.95
    x = formants(x, body, 0.18)
    grit = band(r.standard_normal(n), 1500, 6000)
    x = x / (np.max(np.abs(x)) + 1e-9) + 0.02 * grit / (np.max(np.abs(grit)) + 1e-9)
    return x * adsr(n, attack, 0.11, 0.86, 0.25) * vel * 0.75


FIDDLE_BODY = [(290, 70, 0.8), (480, 110, 0.9), (1150, 300, 0.7), (2800, 900, 0.7)]
CELLO_BODY = [(110, 50, 0.9), (230, 80, 1.0), (420, 160, 0.7), (1200, 600, 0.35)]


def fiddle(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    return bowed(freq, seconds, vel, r, FIDDLE_BODY, 16, 0.045)


def strings(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    parts = [bowed(freq * d, seconds, vel, r, FIDDLE_BODY, 12, 0.09) for d in (0.996, 1.0, 1.004)]
    return sum(parts) / 2.0


def cello(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    return bowed(freq, seconds, vel, r, CELLO_BODY, 18, 0.06) * 1.15


def staccato(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    x = bowed(freq, min(seconds, 0.16), vel, r, CELLO_BODY, 16, 0.012)
    return x * np.exp(-np.arange(len(x)) / RATE / 0.14) * 1.5


def horn(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    n = int((seconds + 0.12) * RATE)
    t = np.arange(n) / RATE
    phase = 2 * np.pi * np.cumsum(freq * vibrato(n, 4.6, 0.003, 0.35, r) * (1.0 - 0.02 * np.exp(-t / 0.03))) / RATE
    swell = np.clip(t / 0.09, 0, 1) * (0.75 + 0.25 * np.exp(-t / 0.5))
    x = np.zeros(n)
    for k in range(1, 13):
        if freq * k > RATE * 0.45:
            break
        x += np.sin(k * phase) * np.exp(-k * (0.62 - 0.34 * vel * swell)) * (1.6 if k in (2, 3) else 1.0)
    return x * adsr(n, 0.05, 0.12, 0.85, 0.3) * vel * 0.9


def choir(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    n = int((seconds + 0.25) * RATE)
    x = np.zeros(n)
    for d in (0.994, 0.998, 1.003, 1.007):
        phase = 2 * np.pi * np.cumsum(freq * d * vibrato(n, 4.8 + d, 0.006, 0.1, r)) / RATE + r.uniform(0, 6.28)
        for k in range(1, 15):
            if freq * k > 7000:
                break
            x += np.sin(k * phase) / k
    x = formants(x, [(640, 90, 1.0), (1080, 110, 0.7), (2500, 250, 0.2), (3200, 300, 0.1)], 0.03)
    return x / (np.max(np.abs(x)) + 1e-9) * adsr(n, 0.28, 0.35) * vel * 0.7


def drone(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    x = sum(np.sin(2 * np.pi * freq * k * t + k) / k ** 0.8 for k in range(1, 14) if freq * k < 6000)
    x = x * (1.0 + 0.12 * np.sin(2 * np.pi * 6.3 * t))
    return x / (np.max(np.abs(x)) + 1e-9) * adsr(n, 0.3, 0.3) * vel * 0.5


def bell(freq: float, seconds: float, vel: float, r: np.random.Generator) -> np.ndarray:
    t = axis(1.8)
    x = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / d) for m, a, d in ((1, 1.0, 0.7), (2.76, 0.4, 0.35), (5.4, 0.2, 0.16)))
    return x * vel * 0.5


def frame_drum(vel: float, r: np.random.Generator, low: bool = True) -> np.ndarray:
    t = axis(0.45)
    f = (88 if low else 150) * (1 + 0.5 * np.exp(-t / 0.02))
    body = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / (0.13 if low else 0.07))
    skin = band(r.standard_normal(len(t)), 300, 3000) * np.exp(-t / 0.02)
    return (body + 0.5 * skin) * vel


def war_drum(vel: float, r: np.random.Generator) -> np.ndarray:
    t = axis(1.1)
    f = 52 * (1 + 0.9 * np.exp(-t / 0.025))
    body = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 0.3)
    second = np.sin(2 * np.pi * np.cumsum(f * 1.59) / RATE) * np.exp(-t / 0.12) * 0.5
    skin = band(r.standard_normal(len(t)), 150, 2200) * np.exp(-t / 0.03)
    return np.tanh((body + second + 0.7 * skin) * 1.4) * vel


def snare(vel: float, r: np.random.Generator) -> np.ndarray:
    t = axis(0.22)
    return (band(r.standard_normal(len(t)), 1200, 8000) * np.exp(-t / 0.06) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.04)) * vel


def tambourine(vel: float, r: np.random.Generator) -> np.ndarray:
    t = axis(0.16)
    x = band(r.standard_normal(len(t)), 5500, 14000) * np.exp(-t / 0.035)
    return x * vel


# ------------------------------------------------------------------ mixing
class Mix:
    def __init__(self, seconds: float) -> None:
        self.n = int(seconds * RATE)
        size = self.n + RATE * 5
        self.dry = np.zeros((2, size))
        self.wet = np.zeros((2, size))

    def add(self, sound: np.ndarray, at: float, gain: float, pan: float = 0.0, send: float = 0.25) -> None:
        i = int(round(at * RATE))
        if i < 0:
            sound, i = sound[-i:], 0
        end = min(self.dry.shape[1], i + len(sound))
        chunk = sound[: end - i] * gain
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        for ch, g in ((0, left), (1, right)):
            self.dry[ch, i:end] += chunk * g
            self.wet[ch, i:end] += chunk * g * send

    def master(self, loop: bool, hall: float = 1.7, loud: float = 0.9) -> np.ndarray:
        size = self.dry.shape[1]
        out = np.empty((2, size))
        for ch in range(2):
            r = rng_for("hall", ch)
            m = int(hall * 1.6 * RATE)
            t = np.arange(m) / RATE
            ir = r.standard_normal(m) * np.exp(-t / (hall / 4.2)) * np.clip(t / 0.012, 0, 1)
            ir = band(ir, 180, 5200)
            ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
            full = 2 ** int(np.ceil(np.log2(size + m)))
            rev = np.fft.irfft(np.fft.rfft(self.wet[ch], full) * np.fft.rfft(ir, full), full)[:size]
            out[ch] = self.dry[ch] + rev
        if loop:
            tail = out[:, self.n:]
            out = out[:, : self.n].copy()
            m = min(tail.shape[1], self.n)
            out[:, :m] += tail[:, :m]
        out = np.stack([tone_balance(out[ch]) for ch in range(2)])
        level = np.sqrt(np.mean(out ** 2)) + 1e-9
        # a steady, unfatiguing level with only the highest peaks rounded off
        out = np.tanh(out / level * 0.125)
        peak = np.max(np.abs(out)) + 1e-9
        return out * min(1.0, loud / peak)


def parse(score: str) -> list[tuple[str, float]]:
    """'D5/1.5 r/.5 | A4/2' -> [(note, beats)]; bars are only for the eye."""
    out = []
    for token in score.replace("|", " ").split():
        name, beats = token.split("/")
        out.append((name, float(beats)))
    return out


def line(mix: Mix, inst, score: str, start: float, beat: float, gain: float, pan: float, send: float, seed: str,
         legato: float = 0.98, humanize: float = 0.008, octave: int = 0) -> float:
    r = rng_for("line", seed)
    t = start
    for name, beats in parse(score):
        if name != "r":
            vel = float(np.clip(0.82 + r.uniform(-0.1, 0.12), 0.4, 1.0))
            note = inst(hz(name) * 2 ** octave, beats * beat * legato, vel, r)
            mix.add(note, t + r.uniform(-humanize, humanize), gain, pan, send)
        t += beats * beat
    return t


CHORDS = {
    "Dm": ["D", "F", "A"], "C": ["C", "E", "G"], "F": ["F", "A", "C"], "G": ["G", "B", "D"], "Am": ["A", "C", "E"],
    "Gm": ["G", "Bb", "D"], "Bb": ["Bb", "D", "F"], "A": ["A", "C#", "E"], "D": ["D", "F#", "A"],
}


def voiced(chord: str, octave: int) -> list[str]:
    notes = CHORDS[chord]
    out, last = [], -1
    octv = octave
    for n in notes:
        semi = NOTE[n[0]] + (1 if "#" in n else -1 if "b" in n else 0)
        if semi <= last:
            octv += 1
        out.append(f"{n}{octv}")
        last = semi
    return out


# ------------------------------------------------------------------ menu: "The Keep at Dawn" (waltz, D dorian)
MENU_A = """
A4/1.5 G4/.5 F4/.5 E4/.5 | G4/1.5 F4/.5 E4/1 | F4/1 D4/1 A4/1 | E4/2 C5/1 |
D5/1.5 C5/.5 A4/.5 G4/.5 | A4/1.5 G4/.5 F4/1 | B4/1 G4/.5 A4/.5 B4/1 | A4/3 |
A4/1.5 G4/.5 F4/.5 E4/.5 | G4/1 E4/1 C4/1 | F4/1 A4/1 C5/1 | D5/1.5 C5/.5 B4/1 |
A4/1 D5/1 F5/1 | E5/1.5 D5/.5 C5/1 | A4/1 B4/.5 C5/.5 E4/1 | D4/3 """
MENU_A_CHORDS = "Dm C Dm Am Dm F G Am Dm C F G Dm C Am Dm".split()
MENU_B = """
C5/1 A4/.5 C5/.5 F5/1 | E5/1.5 D5/.5 C5/1 | D5/1 A4/1 F4/1 | E4/1 A4/1 C5/1 |
B4/1 D5/1 G5/1 | F5/1.5 E5/.5 C5/1 | D5/1 B4/1 G4/1 | A4/3 |
C5/1 A4/.5 C5/.5 F5/1 | G5/1.5 F5/.5 E5/1 | F5/1 E5/.5 D5/.5 A4/1 | C5/1.5 B4/.5 A4/1 |
G4/1 B4/1 D5/1 | E5/1 C5/1 G4/1 | A4/1 C5/.5 B4/.5 A4/.5 G4/.5 | D4/3 """
MENU_B_CHORDS = "F C Dm Am G F G Am F C Dm Am G C Am Dm".split()
MENU_COUNTER = """
D4/3 | C4/3 | D4/2 F4/1 | E4/3 | F4/3 | F4/2 E4/1 | D4/3 | E4/3 |
F4/3 | E4/3 | F4/3 | G4/2 F4/1 | F4/3 | G4/2 E4/1 | C4/3 | D4/3 """


def menu() -> np.ndarray:
    beat = 60.0 / 92
    bar = beat * 3
    chords = MENU_A_CHORDS + MENU_B_CHORDS
    mix = Mix(bar * len(chords))
    r = rng_for("menu")
    for b, chord in enumerate(chords):
        t = b * bar
        tones = voiced(chord, 3)
        second = b >= 16
        # lute: bass note, then a rolling pattern in eighths
        mix.add(lute(hz(voiced(chord, 2)[0]), beat * 2.6, 0.9, r), t, 0.34, -0.1, 0.2)
        roll = [tones[0], tones[1], tones[2], voiced(chord, 4)[0], tones[2], tones[1]]
        for k, name in enumerate(roll):
            if k == 0 and not second:
                continue
            mix.add(lute(hz(name), beat * 0.9, 0.62 + 0.1 * (k == 3), r), t + k * beat / 2 + r.uniform(-0.006, 0.006), 0.19, -0.25, 0.3)
        if b >= 8:
            for k, name in enumerate(tones[:2]):
                mix.add(cello(hz(tones[0]) / (2 if k == 0 else 1), bar * 0.98, 0.5, r), t, 0.1, 0.25, 0.35)
        if second:
            for name in tones:
                mix.add(choir(hz(name) * 2, bar, 0.5, r), t, 0.045, r.uniform(-0.5, 0.5), 0.7)
            mix.add(frame_drum(0.6, r), t, 0.16, 0.0, 0.35)
            mix.add(frame_drum(0.4, r, False), t + beat * 2, 0.09, 0.1, 0.35)
            for k, name in enumerate(voiced(chord, 5)):
                if (b + k) % 2 == 0:
                    mix.add(harp(hz(name), 1.0, 0.5, r), t + (k + 1) * beat / 2, 0.06, 0.5, 0.6)
        if b % 8 == 0:
            mix.add(bell(hz("D6") if b % 16 == 0 else hz("A5"), 1.5, 0.5, r), t, 0.05, 0.4, 0.8)
    line(mix, flute, MENU_A, 0.0, beat, 0.3, 0.12, 0.45, "menu-a")
    line(mix, fiddle, MENU_COUNTER, 0.0, beat, 0.07, -0.4, 0.5, "menu-counter")
    line(mix, fiddle, MENU_B, 16 * bar, beat, 0.2, -0.15, 0.45, "menu-b")
    line(mix, flute, MENU_B, 16 * bar, beat, 0.17, 0.3, 0.5, "menu-b2")
    return mix.master(True, 2.1, 0.8)


# ------------------------------------------------------------------ building: "Hammers and Oak" (jig, D mixolydian)
JIG_A = """
D5/2 A4/1 B4/1 A4/1 F#4/1 | A4/1 B4/1 A4/1 F#4/1 E4/1 D4/1 | E4/2 G4/1 C5/2 G4/1 | E4/1 F#4/1 G4/1 E4/1 C4/1 E4/1 |
D5/2 A4/1 B4/1 A4/1 F#4/1 | G4/1 A4/1 B4/1 D5/2 B4/1 | C5/1 B4/1 A4/1 G4/1 F#4/1 E4/1 | D4/3 D4/2 E4/1 """
JIG_A2 = """
D5/1 E5/1 D5/1 B4/1 A4/1 F#4/1 | A4/1 B4/1 C5/1 A4/1 F#4/1 D4/1 | E4/1 F#4/1 G4/1 C5/2 B4/1 | G4/1 E4/1 G4/1 C5/2 E4/1 |
D5/1 E5/1 D5/1 B4/1 A4/1 F#4/1 | G4/2 B4/1 D5/1 E5/1 G5/1 | F#5/1 E5/1 D5/1 C5/1 B4/1 A4/1 | D5/3 D5/2 A4/1 """
JIG_B = """
F#5/2 D5/1 A4/2 D5/1 | F#5/1 G5/1 F#5/1 D5/1 B4/1 A4/1 | G5/2 E5/1 C5/2 E5/1 | G5/1 E5/1 C5/1 G4/1 C5/1 E5/1 |
D5/2 B4/1 G4/2 B4/1 | A4/1 D5/1 F#5/1 E5/1 D5/1 A4/1 | C5/1 D5/1 E5/1 G4/1 A4/1 B4/1 | D5/3 D5/3 """
JIG_A_CHORDS = "D D C C D G C D".split()
JIG_B_CHORDS = "D D C C G D C D".split()


def jig() -> np.ndarray:
    eighth = 60.0 / 108 / 3 * 1.02
    bar = eighth * 6
    plan = [("A", JIG_A), ("A", JIG_A2), ("B", JIG_B), ("B", JIG_B), ("A", JIG_A), ("A", JIG_A2), ("B", JIG_B), ("B", JIG_B)]
    mix = Mix(bar * 8 * len(plan))
    r = rng_for("jig")
    for p, (kind, tune) in enumerate(plan):
        start = p * 8 * bar
        chords = JIG_A_CHORDS if kind == "A" else JIG_B_CHORDS
        full = p >= 2
        for name, pan in (("D2", -0.2), ("A2", 0.2), ("D3", 0.0)):
            mix.add(drone(hz(name), bar * 8, 0.5, r), start, 0.05, pan, 0.3)
        for b, chord in enumerate(chords):
            t = start + b * bar
            for k, strength in ((0, 1.0), (2, 0.5), (3, 0.8), (5, 0.55)):
                for j, name in enumerate(voiced(chord, 3) + [voiced(chord, 4)[0]]):
                    mix.add(lute(hz(name), eighth * 1.6, 0.75 * strength, r), t + k * eighth + j * 0.008, 0.1, -0.3, 0.2)
            mix.add(cello(hz(voiced(chord, 2)[0]), eighth * 2.6, 0.8, r), t, 0.13, 0.15, 0.2)
            mix.add(cello(hz(voiced(chord, 2)[2]), eighth * 2.6, 0.7, r), t + 3 * eighth, 0.11, 0.15, 0.2)
            for k, vel in ((0, 1.0), (2, 0.35), (3, 0.75), (4, 0.25), (5, 0.45)):
                if p == 0 and k in (2, 4):
                    continue
                mix.add(frame_drum(vel, r, k in (0, 3)), t + k * eighth, 0.3, 0.05, 0.22)
            if full:
                for k in range(6):
                    mix.add(tambourine(0.8 if k in (0, 3) else 0.35, r), t + k * eighth, 0.07, 0.45, 0.15)
        lead, second = (fiddle, flute) if p % 4 < 2 or p >= 6 else (flute, fiddle)
        line(mix, lead, tune, start, eighth, 0.2, -0.1, 0.3, f"jig{p}", 0.86, 0.005)
        if p in (1, 3, 5, 6, 7):
            line(mix, second, tune, start, eighth, 0.13, 0.3, 0.35, f"jig2{p}", 0.86, 0.006, 1 if second is flute and p >= 6 else 0)
    return mix.master(True, 1.2, 0.78)


# ------------------------------------------------------------------ battle: "Storm the Gate" (march, D minor)
BATTLE_CHORDS = ("Dm Dm Bb C Dm Dm Bb A " "Dm F C Gm Bb C Dm Dm " "Bb F C Dm Bb F A A " "Dm C Bb A Dm C Bb Dm").split()
BATTLE_HORNS = """
D4/2 A4/1.5 G4/.5 | F4/2 A4/2 | G4/1.5 A4/.5 E4/2 | D4/1 G4/1 Bb4/2 |
D5/1.5 C5/.5 Bb4/1 A4/1 | C5/1.5 Bb4/.5 G4/2 | A4/1 F4/1 D4/1 F4/1 | D4/4 """
BATTLE_HIGH = """
F5/1 D5/1 Bb4/1 D5/1 | C5/1.5 A4/.5 F4/2 | E5/1 C5/1 G4/1 C5/1 | F5/1.5 E5/.5 D5/2 |
D5/1 F5/1 Bb5/2 | A5/1.5 G5/.5 F5/1 C5/1 | E5/1 C#5/1 A4/1 E5/1 | A5/2 G5/.5 F5/.5 E5/.5 C#5/.5 """
BATTLE_LAST = """
D5/1.5 E5/.5 F5/1 D5/1 | E5/1.5 D5/.5 C5/1 G4/1 | D5/1.5 C5/.5 Bb4/1 F4/1 | C#5/2 A4/1 E4/1 |
D5/1 F5/1 A5/2 | G5/1.5 F5/.5 E5/1 C5/1 | D5/1 Bb4/1 C5/1 C#5/1 | D5/4 """


def battle() -> np.ndarray:
    beat = 60.0 / 138
    bar = beat * 4
    mix = Mix(bar * len(BATTLE_CHORDS))
    r = rng_for("battle")
    for b, chord in enumerate(BATTLE_CHORDS):
        t = b * bar
        part = b // 8
        low = voiced(chord, 2)
        root = CHORDS[chord][0]
        # driving low strings in eighths
        pattern = [low[0], low[0], low[2], low[0], low[1], low[0], low[2], low[1]]
        for k, name in enumerate(pattern):
            accent = 1.0 if k in (0, 3, 6) else 0.62
            mix.add(staccato(hz(name), beat * 0.45, accent, r), t + k * beat / 2, 0.24, -0.2, 0.22)
            mix.add(staccato(hz(name) / 2, beat * 0.45, accent, r), t + k * beat / 2, 0.2, 0.15, 0.2)
        mix.add(cello(hz(root + "2"), bar * 0.95, 0.8, r), t, 0.1, 0.2, 0.3)
        # war drums, snare rolls, stick taps
        hits = [(0, 1.0), (1.5, 0.6), (2, 0.85), (3.5, 0.7)] if b % 2 == 0 else [(0, 1.0), (1, 0.45), (1.5, 0.6), (2.5, 0.8), (3, 0.7), (3.5, 0.75)]
        for at, vel in hits:
            mix.add(war_drum(vel, r), t + at * beat, 0.36, 0.0, 0.3)
        for k in range(8):
            mix.add(frame_drum(0.5 if k % 2 == 0 else 0.3, r, False), t + k * beat / 2, 0.1, 0.3, 0.2)
        if part >= 1:
            for at in (1, 3):
                mix.add(snare(0.8, r), t + at * beat, 0.16, -0.1, 0.3)
            for k in range(8):
                mix.add(tambourine(0.5 if k % 2 else 0.25, r), t + k * beat / 2, 0.05, 0.5, 0.15)
        if b % 8 == 7:
            for k in range(8):
                mix.add(snare(0.35 + 0.08 * k, r), t + 2 * beat + k * beat / 4, 0.15, -0.1, 0.3)
        # choir and held strings
        if part in (0, 2, 3):
            for name in voiced(chord, 3):
                mix.add(choir(hz(name), bar, 0.7, r), t, 0.06 if part else 0.045, r.uniform(-0.6, 0.6), 0.6)
        if part >= 2:
            for name in voiced(chord, 4):
                mix.add(strings(hz(name), bar * 0.96, 0.45, r), t, 0.05, r.uniform(-0.5, 0.5), 0.4)
        if part == 0 and b % 4 == 3:
            for k, name in enumerate(voiced(chord, 3)):
                mix.add(horn(hz(name), beat * 1.8, 0.9, r), t + 2 * beat, 0.1, -0.3 + 0.3 * k, 0.5)
        if b % 8 == 0:
            mix.add(bell(hz("D3"), 1.8, 0.8, r), t, 0.12, 0.0, 0.8)
    line(mix, horn, BATTLE_HORNS, 8 * bar, beat, 0.26, 0.0, 0.45, "horns", 0.95)
    line(mix, horn, BATTLE_HORNS, 8 * bar, beat, 0.13, 0.35, 0.45, "horns2", 0.95, 0.012, -1)
    line(mix, strings, BATTLE_HIGH, 16 * bar, beat, 0.2, -0.2, 0.4, "high", 0.96)
    line(mix, fiddle, BATTLE_HIGH, 16 * bar, beat, 0.1, 0.25, 0.4, "high2", 0.96)
    line(mix, strings, BATTLE_LAST, 24 * bar, beat, 0.18, -0.25, 0.4, "last", 0.96)
    line(mix, horn, BATTLE_LAST, 24 * bar, beat, 0.2, 0.1, 0.45, "last2", 0.95, 0.01, -1)
    return mix.master(True, 1.8, 0.82)


# ------------------------------------------------------------------ stingers
def victory() -> np.ndarray:
    beat = 60.0 / 112
    mix = Mix(6.0)
    r = rng_for("victory")
    line(mix, horn, "D4/.5 D4/.25 D4/.25 F#4/.5 A4/.5 D5/1.5 A4/.5 B4/.5 D5/.5 C5/.5 A4/.5 D5/3", 0, beat, 0.3, -0.1, 0.5, "v1", 0.92)
    line(mix, horn, "A3/.5 A3/.25 A3/.25 D4/.5 F#4/.5 A4/1.5 F#4/.5 G4/.5 B4/.5 G4/.5 E4/.5 F#4/3", 0, beat, 0.2, 0.3, 0.5, "v2", 0.92)
    for at, vel in ((0, 1.0), (0.5, 0.5), (1, 0.8), (2, 1.0), (4, 0.7), (4.5, 0.7), (5, 0.8), (5.5, 0.9), (6, 1.0)):
        mix.add(war_drum(vel, r), at * beat, 0.3, 0.0, 0.4)
    for name in voiced("D", 3):
        mix.add(choir(hz(name), beat * 4, 0.9, r), 6 * beat, 0.1, 0.0, 0.7)
    for k, name in enumerate(("D6", "F#6", "A6", "D6")):
        mix.add(bell(hz(name), 1.5, 0.6, r), (6 + k * 0.25) * beat, 0.08, 0.4, 0.8)
    return mix.master(False, 1.8, 0.85)[:, : int(6.2 * RATE)]


def defeat() -> np.ndarray:
    beat = 60.0 / 66
    mix = Mix(6.0)
    r = rng_for("defeat")
    line(mix, cello, "A3/1 F3/1 E3/1 D3/3", 0, beat, 0.34, 0.0, 0.6, "d1")
    line(mix, flute, "r/1 A4/.5 G4/.5 F4/1 D4/2", 0, beat, 0.18, 0.2, 0.6, "d2")
    for at in (0, 2, 3):
        mix.add(war_drum(0.6, r), at * beat, 0.25, 0.0, 0.5)
    for name in voiced("Dm", 3):
        mix.add(choir(hz(name), beat * 3, 0.7, r), 3 * beat, 0.07, 0.0, 0.8)
    return mix.master(False, 2.2, 0.8)[:, : int(6.2 * RATE)]


def write(path: Path, stereo: np.ndarray) -> None:
    data = (np.clip(stereo, -1, 1).T * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


TRACKS = {"music_menu": menu, "music_build": jig, "music_battle": battle, "music_victory": victory, "music_defeat": defeat}


def build() -> list[str]:
    written = []
    for name, compose in TRACKS.items():
        wav = AUDIO_DIR / f"{name}.wav"
        write(wav, compose())
        ogg = AUDIO_DIR / f"{name}.ogg"
        result = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "3", str(ogg)],
                                capture_output=True, text=True)
        if result.returncode != 0:
            raise RuntimeError(result.stderr)
        wav.unlink()
        written.append(f"audio/{name}.ogg")
    return written


if __name__ == "__main__":
    print(build())
