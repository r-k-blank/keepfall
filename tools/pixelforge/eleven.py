"""Optional ElevenLabs client: studio music tracks for the game.

The key is read from the ELEVENLABS_API_KEY environment variable or from the
git-ignored `.env` file in the repository root. It is never printed, logged or
written anywhere else. Requests only carry a generic description of the music.

  python tools/pixelforge/eleven.py status          plan and remaining credits
  python tools/pixelforge/eleven.py generate NAME   buy one draft (uses credits!)
  python tools/pixelforge/eleven.py master [NAME]   drafts -> game/assets/music

Nothing here runs from build.py: tracks are generated on purpose, one by one,
kept as drafts in builds/music_drafts/ (git-ignored) and only the mastered,
looped OGG files are committed. KFAudio prefers game/assets/music/<name>.ogg
over the code-composed track with the same name.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
MUSIC_DIR = ROOT / "game" / "assets" / "music"
DRAFTS = ROOT / "builds" / "music_drafts"
API = "https://api.elevenlabs.io"
MODEL = "music_v2_5"
RATE = 44100
LOUDNESS = -17.5          # integrated LUFS of every loop

LOOP_NOTE = " Continuous even energy so it can loop, no slow intro, no fade out, no final ending. Instrumental only, no vocals with words."
TRACKS: dict[str, dict] = {
    "music_menu": {"seconds": 80, "loop": True, "prompt":
        "Warm, inviting medieval fantasy theme in D dorian, gentle 3/4 waltz around 90 BPM. Fingerpicked lute and harp, a wooden "
        "flute carries a memorable, singable melody, answered by solo fiddle; cello, soft frame drum and a light humming choir "
        "pad join later. Hopeful, adventurous, cozy hearth feeling, intimate stone-hall acoustics." + LOOP_NOTE},
    "music_build": {"seconds": 80, "loop": True, "prompt":
        "Lively medieval folk dance for villagers raising a castle, 6/8 jig around 112 BPM, D mixolydian. Fiddle and recorder trade "
        "a catchy tune over strummed lute, hurdy-gurdy drone, bodhran, tambourine and hand claps. Playful, busy, optimistic, "
        "work-song spirit." + LOOP_NOTE},
    "music_battle": {"seconds": 95, "loop": True, "prompt":
        "Driving heroic medieval battle music in D minor, 4/4 at 136 BPM. Pounding war drums, galloping low-string ostinato, bold "
        "horns with a memorable heroic theme, urgent fiddles, tambourine, wordless choir swells. Intense, brave and energetic, "
        "never bleak." + LOOP_NOTE},
    "music_siege": {"seconds": 95, "loop": True, "prompt":
        "Dark epic medieval siege march in D minor, heavy 4/4 at 104 BPM. Giant drums, low brass, anvil strikes and rhythmic wooden "
        "creaks like siege engines, bowed cellos and basses, ominous wordless male choir, a determined horn theme rising over it. "
        "Relentless, weighty, cinematic." + LOOP_NOTE},
    "music_victory": {"seconds": 9, "loop": False, "prompt":
        "Short triumphant medieval victory fanfare: bright horns, drums, bells and choir, bold rising melody in D major ending on a "
        "big resolved chord. Instrumental only."},
    "music_defeat": {"seconds": 9, "loop": False, "prompt":
        "Short somber medieval defeat cue: solo cello and wooden flute, slow falling melody in D minor, one distant drum, ends "
        "softly resolved. Instrumental only."},
}


def api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    env = ROOT / ".env"
    if not key and env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if line.startswith("ELEVENLABS_API_KEY="):
                key = line.split("=", 1)[1].strip()
    if not key:
        raise SystemExit("Set ELEVENLABS_API_KEY or put it in .env (never in the code).")
    return key


def request(method: str, path: str, body: dict | None = None, timeout: int = 600) -> bytes:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("xi-api-key", api_key())
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        raise SystemExit(f"HTTP {error.code}: {error.read().decode(errors='replace')[:600]}")


def status() -> None:
    info = json.loads(request("GET", "/v1/user/subscription", timeout=30))
    for field in ("tier", "status", "character_count", "character_limit", "can_extend_character_limit",
                  "allowed_to_extend_character_limit", "next_character_count_reset_unix", "billing_period"):
        print(f"{field}: {info.get(field)}")


def generate(name: str) -> Path:
    spec = TRACKS[name]
    out = DRAFTS / f"{name}.mp3"
    if out.exists():
        raise SystemExit(f"{out} exists already: delete or rename it before buying another take.")
    audio = request("POST", "/v1/music?output_format=auto", {
        "prompt": spec["prompt"], "music_length_ms": spec["seconds"] * 1000, "force_instrumental": True, "model_id": MODEL})
    DRAFTS.mkdir(parents=True, exist_ok=True)
    out.write_bytes(audio)
    print(f"{out.name}: {len(audio) // 1024} KB")
    return out


# ------------------------------------------------------------------ mastering
def decode(path: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def features(x: np.ndarray, hop: int) -> np.ndarray:
    """Per-frame chroma plus spectral flux: what makes two moments sound alike."""
    mono = x.mean(1)
    size = 4096
    window = np.hanning(size)
    count = max(1, (len(mono) - size) // hop)
    freqs = np.fft.rfftfreq(size, 1.0 / RATE)
    pitch = np.full(len(freqs), -1)
    ok = (freqs > 70) & (freqs < 2500)
    pitch[ok] = np.round(12 * np.log2(freqs[ok] / 440.0)).astype(int) % 12
    out = np.zeros((count, 14))
    previous = np.zeros(len(freqs))
    for i in range(count):
        mag = np.abs(np.fft.rfft(mono[i * hop:i * hop + size] * window))
        for p in range(12):
            out[i, p] = mag[pitch == p].sum()
        out[i, :12] /= out[i, :12].sum() + 1e-9
        out[i, 12] = np.maximum(0.0, mag - previous).sum()
        out[i, 13] = mag.sum()
        previous = mag
    for c in (12, 13):
        out[:, c] = out[:, c] / (out[:, c].max() + 1e-9) * 0.5
    return out


def trim_silence(x: np.ndarray, floor_db: float = -45.0) -> np.ndarray:
    level = np.abs(x).max(1)
    loud = np.nonzero(level > 10 ** (floor_db / 20))[0]
    return x[loud[0]:loud[-1] + 1] if len(loud) else x


def best_loop(x: np.ndarray) -> tuple[int, int, float]:
    """Start and end sample whose following seconds sound most alike."""
    hop = 1024
    f = features(x, hop)
    span = int(3.5 * RATE / hop)
    n = len(f)
    starts = range(0, int(min(n * 0.2, 14 * RATE / hop)), 2)
    ends = range(int(n * 0.72), n - span)
    best = (-1.0, 0, n - span)
    flat = np.stack([f[i:i + span].ravel() for i in range(n - span)])
    flat -= flat.mean(1, keepdims=True)
    flat /= np.linalg.norm(flat, axis=1, keepdims=True) + 1e-9
    for s in starts:
        score = flat[list(ends)] @ flat[s]
        # prefer longer loops when two joins are about as good
        score = score + 0.02 * (np.arange(len(score)) / max(1, len(score))) - 0.004 * s * hop / RATE
        k = int(np.argmax(score))
        if score[k] > best[0]:
            best = (float(score[k]), s, list(ends)[k])
    return best[1] * hop, best[2] * hop, best[0]


def refine(x: np.ndarray, start: int, end: int) -> int:
    """Sample-accurate end: align the waveform after `end` with the one after `start`."""
    width = int(0.5 * RATE)
    ref = x[start:start + width].mean(1)
    shifts = range(-1024, 1025, 8)
    scores = [float(np.dot(ref, x[end + k:end + k + width].mean(1))) if end + k >= 0 and end + k + width <= len(x) else -1e9 for k in shifts]
    return end + list(shifts)[int(np.argmax(scores))]


def make_loop(x: np.ndarray) -> tuple[np.ndarray, float]:
    start, end, score = best_loop(x)
    end = refine(x, start, end)
    fade = int(0.35 * RATE)
    fade = min(fade, len(x) - end, start + fade)
    body = x[start:end].copy()
    # what follows the loop end fades out while the loop start fades in
    t = np.linspace(0.0, np.pi / 2, fade)[:, None]
    body[:fade] = body[:fade] * np.sin(t) + x[end:end + fade] * np.cos(t)
    return body, score


def phone_balance(x: np.ndarray) -> np.ndarray:
    """Phone speakers lose the sub-bass: keep it to a third of the energy and
    open the presence range a little."""
    out = np.empty_like(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    mono = np.abs(np.fft.rfft(x.mean(1))) ** 2
    share = mono[f < 120].sum() / (mono.sum() + 1e-9)
    low = float(np.clip(np.sqrt(0.5 * (1 - share) / max(share, 1e-3)) if share > 0.33 else 1.0, 0.25, 1.0))
    gain = low + (1.0 - low) / (1.0 + (135.0 / np.maximum(f, 1.0)) ** 4)
    gain *= 1.0 / (1.0 + (32.0 / np.maximum(f, 1.0)) ** 4)
    gain *= 1.0 + 0.4 / (1.0 + (2600.0 / np.maximum(f, 1.0)) ** 2)
    for ch in range(2):
        out[:, ch] = np.fft.irfft(np.fft.rfft(x[:, ch]) * gain, len(x))
    return out


def lufs(path: Path) -> float:
    text = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float([line for line in text.splitlines() if line.strip().startswith("I:")][-1].split()[1])


def master(name: str) -> None:
    draft = DRAFTS / f"{name}.mp3"
    x = phone_balance(trim_silence(decode(draft)))
    note = ""
    if TRACKS[name]["loop"]:
        x, score = make_loop(x)
        note = f" loop match {score:.2f}"
    else:
        fade = int(0.6 * RATE)
        x[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    tmp = DRAFTS / f"{name}.wav"

    def write(samples: np.ndarray) -> None:
        data = np.clip(samples, -1, 1).astype("<f4").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", str(tmp)],
                       input=data, check=True)

    write(x)
    gain = 10 ** ((LOUDNESS - lufs(tmp)) / 20)
    y = x * gain
    limit = 0.84
    over = np.abs(y) > limit * 0.8
    y = np.where(over, np.sign(y) * (limit * 0.8 + limit * 0.2 * np.tanh((np.abs(y) - limit * 0.8) / (limit * 0.2))), y)
    write(y)
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    out = MUSIC_DIR / f"{name}.ogg"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp), "-c:a", "libvorbis", "-q:a", "4", str(out)], check=True)
    print(f"{out.name}: {len(y) / RATE:.1f} s, {lufs(out):.1f} LUFS, peak {20 * np.log10(np.abs(y).max()):.1f} dB, {out.stat().st_size // 1024} KB{note}")
    tmp.unlink()


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["status"]:
        status()
    elif len(args) == 2 and args[0] == "generate":
        generate(args[1])
    elif args and args[0] == "master":
        for track in (args[1:] or [n for n in TRACKS if (DRAFTS / f"{n}.mp3").exists()]):
            master(track)
    else:
        raise SystemExit(__doc__)
