"""Music Forge: looping tracks composed and synthesised from code.

Lute-like plucked arpeggios (Karplus-Strong), a triangle bass, a soft pad and
simple drums, in D minor for a medieval colour. Melodies follow the chord
tones with a seeded random walk, so every build produces the same music.
Rendered with numpy, encoded to OGG Vorbis with ffmpeg.
"""
from __future__ import annotations

import subprocess
import zlib

import numpy as np

from sfx import AUDIO_DIR, RATE, band_noise, env, pluck, write_wav

NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(name: str, octave: int) -> float:
    midi = 12 * (octave + 1) + NOTE[name]
    return 440.0 * 2 ** ((midi - 69) / 12)


CHORDS = {
    "Dm": ["D", "F", "A"], "C": ["C", "E", "G"], "A#": ["A#", "D", "F"], "F": ["F", "A", "C"],
    "G": ["G", "B", "D"], "Am": ["A", "C", "E"], "Gm": ["G", "A#", "D"],
}
SCALE = ["D", "E", "F", "G", "A", "A#", "C"]   # D natural minor


def tone(freq: float, seconds: float, shape: str) -> np.ndarray:
    t = np.arange(int(seconds * RATE)) / RATE
    if shape == "triangle":
        return 2.0 / np.pi * np.arcsin(np.sin(2 * np.pi * freq * t))
    if shape == "pad":
        return sum(2.0 / np.pi * np.arcsin(np.sin(2 * np.pi * freq * d * t)) for d in (0.997, 1.0, 1.004)) / 3.0
    return np.sin(2 * np.pi * freq * t)


def place(track: np.ndarray, sound: np.ndarray, at: float, gain: float) -> None:
    i = int(at * RATE)
    end = min(len(track), i + len(sound))
    if i < len(track):
        track[i:end] += sound[: end - i] * gain


def kick() -> np.ndarray:
    t = np.arange(int(0.25 * RATE)) / RATE
    freq = 120 * np.exp(-t * 18) + 45
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * env(len(t), 0.002, 0.08)


def snare(r: np.random.Generator) -> np.ndarray:
    return band_noise(r, 0.18, 900, 7000) * env(int(0.18 * RATE), 0.001, 0.05)


def hat(r: np.random.Generator) -> np.ndarray:
    return band_noise(r, 0.05, 6000, 10000) * env(int(0.05 * RATE), 0.001, 0.012)


def compose(name: str, bpm: float, progression: list[str], bars_per_chord: int, energy: float) -> np.ndarray:
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars_per_chord * len(progression)
    track = np.zeros(int(total * RATE) + RATE)
    melody_pos = 4  # index into SCALE, octave 4/5
    drum_r = np.random.default_rng(zlib.crc32((name + "drums").encode()))
    for ci, chord in enumerate(progression):
        notes = CHORDS[chord]
        for b in range(bars_per_chord):
            t0 = (ci * bars_per_chord + b) * bar
            # pad
            for n in notes:
                place(track, tone(hz(n, 3), bar, "pad") * env(int(bar * RATE), bar * 0.3, bar * 0.8), t0, 0.07)
            # bass on beats 1 and 3
            for k in (0, 2):
                f = hz(notes[0], 2)
                place(track, tone(f, beat * 1.8, "triangle") * env(int(beat * 1.8 * RATE), 0.01, beat * 0.8), t0 + k * beat, 0.32)
            # lute arpeggio in eighths
            pattern = [0, 1, 2, 1, 0, 2, 1, 2]
            for k, idx in enumerate(pattern):
                f = hz(notes[idx], 4 if idx else 3)
                place(track, pluck(f, beat * 1.2, 0.994, rng), t0 + k * beat / 2, 0.16)
            # melody: quarter or half notes walking the scale toward chord tones
            k = 0.0
            while k < 4:
                length = 1.0 if rng.random() < 0.7 else 2.0
                if rng.random() < 0.15 and energy < 0.5:
                    k += length
                    continue
                target = SCALE.index(notes[int(rng.integers(0, 3))]) + 7 * (1 if rng.random() < 0.5 else 0)
                melody_pos += int(np.sign(target - melody_pos)) if rng.random() < 0.8 else int(rng.integers(-1, 2))
                melody_pos = int(np.clip(melody_pos, 2, 11))
                n = SCALE[melody_pos % 7]
                octave = 4 + melody_pos // 7
                f = hz(n, octave)
                string = pluck(f, beat * length * 1.4, 0.997, rng) * 0.7
                body = tone(f, beat * length, "triangle") * env(int(beat * length * RATE), 0.02, beat * length * 0.5) * 0.3
                place(track, string, t0 + k * beat, 0.22)
                place(track, body, t0 + k * beat, 0.22)
                k += length
            # drums
            if energy > 0.5:
                for k in range(4):
                    place(track, kick(), t0 + k * beat, 0.5 if k % 2 == 0 else 0.35)
                    if k % 2 == 1:
                        place(track, snare(drum_r), t0 + k * beat, 0.28)
                for k in range(8):
                    place(track, hat(drum_r), t0 + k * beat / 2, 0.08)
            elif b % 2 == 1:
                place(track, kick(), t0, 0.25)
    # fold the tail into the start so the loop is seamless
    n = int(total * RATE)
    tail = track[n:]
    track = track[:n]
    track[: len(tail)] += tail
    return track


TRACKS = {
    "music_menu": dict(bpm=78, progression=["Dm", "A#", "F", "C", "Dm", "Gm", "A#", "Am"], bars_per_chord=1, energy=0.2),
    "music_battle": dict(bpm=118, progression=["Dm", "C", "A#", "C", "Dm", "C", "A#", "Am"], bars_per_chord=2, energy=0.9),
}


def build() -> list[str]:
    written = []
    for name, spec in TRACKS.items():
        samples = compose(name, **spec)
        wav = AUDIO_DIR / f"{name}.wav"
        write_wav(wav, samples, 0.8)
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
