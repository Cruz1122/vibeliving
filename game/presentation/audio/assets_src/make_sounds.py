#!/usr/bin/env python3
"""Synthesizes every sound of game/presentation/audio/assets/ from code.

Own sounds only: oscillators, filtered noise and envelopes written here, with a fixed
seed per file. No samples, no third-party sounds, no AI generator (R5 decision of #25,
registry of #150). The same script always writes the same bytes.

Standard library only (Python 3.10+):
    python game/presentation/audio/assets_src/make_sounds.py            # write all
    python game/presentation/audio/assets_src/make_sounds.py --only sfx # one group
    python game/presentation/audio/assets_src/make_sounds.py --check    # verify bytes

--check renders twice in memory, compares both runs and compares them with the files on
disk and with checksums.sha256. Exit code 0 when everything matches.

Output: 16-bit mono PCM WAV at 22 050 Hz. Loops carry a "smpl" chunk with a forward
loop over the whole file, so Godot's "Detect From WAV" import loops them by itself.
"""
from __future__ import annotations

import argparse
import hashlib
import math
import random
import struct
import sys
from pathlib import Path

SR = 22050
TAU = 2.0 * math.pi
HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent / "assets"
CHECKSUMS = HERE / "checksums.sha256"


# ---------------------------------------------------------------- basic building blocks

def n_samples(seconds: float) -> int:
    return int(round(seconds * SR))


def buffer(seconds: float) -> list[float]:
    return [0.0] * n_samples(seconds)


def mix(dest: list[float], src: list[float], at: float = 0.0, gain: float = 1.0) -> None:
    """Adds src into dest starting at `at` seconds (clipped to dest)."""
    start = n_samples(at)
    end = min(len(dest), start + len(src))
    for i in range(start, end):
        dest[i] += src[i - start] * gain


def osc(wave: str, phase: float) -> float:
    """One sample of a periodic wave; phase in cycles."""
    p = phase - math.floor(phase)
    if wave == "sine":
        return math.sin(TAU * p)
    if wave == "triangle":
        return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p
    if wave == "square":
        return 1.0 if p < 0.5 else -1.0
    if wave == "pulse25":
        return 1.0 if p < 0.25 else -1.0
    if wave == "saw":
        return 2.0 * p - 1.0
    raise ValueError(wave)


def tone(seconds: float, freq: float, *, wave: str = "sine", freq_end: float | None = None,
         attack: float = 0.004, decay: float | None = None, release: float = 0.02,
         vibrato_hz: float = 0.0, vibrato_depth: float = 0.0, harmonics: tuple = ()) -> list[float]:
    """A note: exponential pitch glide to freq_end, attack, exponential decay (time
    constant `decay` s) or flat sustain, linear release at the end."""
    n = n_samples(seconds)
    out = [0.0] * n
    phase = 0.0
    a_n = max(1, n_samples(attack))
    r_n = max(1, n_samples(release))
    ratio = (freq_end / freq) if freq_end else 1.0
    for i in range(n):
        t = i / SR
        f = freq * (ratio ** (i / n)) if freq_end else freq
        if vibrato_hz:
            f *= 1.0 + vibrato_depth * math.sin(TAU * vibrato_hz * t)
        phase += f / SR
        s = osc(wave, phase)
        for k, amp in harmonics:
            s += amp * math.sin(TAU * phase * k)
        env = min(1.0, i / a_n)
        if decay:
            env *= math.exp(-t / decay)
        if i > n - r_n:
            env *= (n - i) / r_n
        out[i] = s * env
    return out


def noise(seconds: float, rng: random.Random) -> list[float]:
    return [rng.uniform(-1.0, 1.0) for _ in range(n_samples(seconds))]


def envelope(samples: list[float], attack: float, decay: float | None, release: float = 0.01) -> list[float]:
    n = len(samples)
    a_n = max(1, n_samples(attack))
    r_n = max(1, n_samples(release))
    out = [0.0] * n
    for i in range(n):
        env = min(1.0, i / a_n)
        if decay:
            env *= math.exp(-(i / SR) / decay)
        if i > n - r_n:
            env *= (n - i) / r_n
        out[i] = samples[i] * env
    return out


def lowpass(samples: list[float], cutoff: float) -> list[float]:
    a = 1.0 - math.exp(-TAU * cutoff / SR)
    y = 0.0
    out = [0.0] * len(samples)
    for i, x in enumerate(samples):
        y += a * (x - y)
        out[i] = y
    return out


def highpass(samples: list[float], cutoff: float) -> list[float]:
    low = lowpass(samples, cutoff)
    return [x - l for x, l in zip(samples, low)]


def bandpass(samples: list[float], center: float, q: float = 2.0, center_end: float | None = None) -> list[float]:
    """RBJ biquad band-pass (constant 0 dB peak); the center may glide."""
    out = [0.0] * len(samples)
    x1 = x2 = y1 = y2 = 0.0
    n = len(samples)
    ratio = (center_end / center) if center_end else 1.0
    for i, x in enumerate(samples):
        if i % 32 == 0:
            fc = center * (ratio ** (i / max(1, n))) if center_end else center
            fc = min(fc, SR * 0.45)
            w0 = TAU * fc / SR
            alpha = math.sin(w0) / (2.0 * q)
            a0 = 1.0 + alpha
            b0, b2 = alpha / a0, -alpha / a0
            a1, a2 = -2.0 * math.cos(w0) / a0, (1.0 - alpha) / a0
        y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, x
        y2, y1 = y1, y
        out[i] = y
    return out


def normalize(samples: list[float], peak: float) -> list[float]:
    top = max((abs(s) for s in samples), default=0.0)
    if top <= 0.0:
        return samples
    k = peak / top
    return [s * k for s in samples]


def fade_edges(samples: list[float], fade_in: float = 0.002, fade_out: float = 0.01) -> list[float]:
    n = len(samples)
    fi, fo = max(1, n_samples(fade_in)), max(1, n_samples(fade_out))
    out = list(samples)
    for i in range(min(fi, n)):
        out[i] *= i / fi
    for i in range(min(fo, n)):
        out[n - 1 - i] *= i / fo
    return out


def make_loop(samples: list[float], overlap: float) -> list[float]:
    """Seamless loop: the tail past the loop length is cross-faded into the head."""
    ov = n_samples(overlap)
    body = len(samples) - ov
    out = samples[:body]
    for i in range(ov):
        w = i / ov
        out[i] = samples[i] * w + samples[body + i] * (1.0 - w)
    return out


def midi(note: float) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


# ---------------------------------------------------------------- WAV writer

def wav_bytes(samples: list[float], loop: bool) -> bytes:
    pcm = bytearray()
    for s in samples:
        v = int(round(max(-1.0, min(1.0, s)) * 32767.0))
        pcm += struct.pack("<h", v)
    fmt = struct.pack("<HHIIHH", 1, 1, SR, SR * 2, 2, 16)
    chunks = b"fmt " + struct.pack("<I", len(fmt)) + fmt
    chunks += b"data" + struct.pack("<I", len(pcm)) + bytes(pcm)
    if len(pcm) % 2:
        chunks += b"\x00"
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(samples) - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    return b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks


# ---------------------------------------------------------------- SFX (#185, #25)
# Every function returns the samples of one file. Seeds are fixed per file.

def sfx_ui_click() -> list[float]:
    rng = random.Random(101)
    out = buffer(0.05)
    mix(out, tone(0.05, 2400.0, decay=0.006, attack=0.0005), gain=0.7)
    mix(out, envelope(highpass(noise(0.01, rng), 3000.0), 0.0005, 0.002), gain=0.5)
    return out


def sfx_button_press() -> list[float]:
    """The avatar presses the work key / button: press and release, mechanical."""
    rng = random.Random(102)
    out = buffer(0.17)
    for at, f, g in ((0.0, 1800.0, 1.0), (0.085, 1300.0, 0.6)):
        mix(out, envelope(bandpass(noise(0.03, rng), f, 3.0), 0.0005, 0.007), at, 0.9 * g)
        mix(out, tone(0.04, f * 0.5, decay=0.012, attack=0.0005), at, 0.6 * g)
    mix(out, tone(0.06, 140.0, decay=0.015, attack=0.001), 0.0, 0.5)
    return out


def sfx_hit() -> list[float]:
    """Vibecoding hit: quick rising major arpeggio, bright and short."""
    out = buffer(0.45)
    for k, note in enumerate((84, 88, 91)):  # C6 E6 G6
        mix(out, tone(0.3, midi(note), decay=0.11, harmonics=((2, 0.3), (3, 0.1))), 0.055 * k, 0.55)
    return out


def sfx_miss() -> list[float]:
    """Vibecoding miss: two falling buzzy notes, darker."""
    out = buffer(0.46)
    mix(out, lowpass(tone(0.18, midi(63), wave="square", decay=0.2), 1800.0), 0.0, 0.5)
    mix(out, lowpass(tone(0.28, midi(58), wave="square", freq_end=midi(56), decay=0.25), 1500.0), 0.17, 0.55)
    return out


def sfx_ui_error() -> list[float]:
    """Short notice for a refused action (not enough balance, locked)."""
    out = buffer(0.27)
    for at in (0.0, 0.13):
        mix(out, lowpass(tone(0.09, 160.0, wave="saw", attack=0.002, release=0.015), 1200.0), at, 0.8)
    return out


def sfx_purchase() -> list[float]:
    """Cash register: a mechanical "ka", a coin clink and the bell "ching"."""
    rng = random.Random(106)
    out = buffer(0.72)
    mix(out, envelope(bandpass(noise(0.05, rng), 2600.0, 1.5), 0.001, 0.012), 0.0, 0.9)
    mix(out, tone(0.08, 5200.0, decay=0.025), 0.03, 0.25)
    for f, d, g in ((2093.0, 0.32, 0.5), (2637.0, 0.26, 0.35), (3322.0, 0.2, 0.25), (4699.0, 0.12, 0.15)):
        mix(out, tone(0.62, f, decay=d, attack=0.001), 0.07, g)
    return out


def mallet(seconds: float, freq: float, decay: float) -> list[float]:
    """A soft rounded mallet note (marimba-like): sine body, a woody 4th partial that dies
    fast and a tiny felt "tok" on the attack."""
    body = tone(seconds, freq, decay=decay, attack=0.003, harmonics=((2, 0.08),))
    wood = tone(seconds, freq * 3.98, decay=decay * 0.18, attack=0.001)
    tok = tone(0.03, freq * 9.2, decay=0.004, attack=0.0005)
    out = buffer(seconds)
    mix(out, body, 0.0, 1.0)
    mix(out, wood, 0.0, 0.22)
    mix(out, tok, 0.0, 0.05)
    return out


def sfx_notification() -> list[float]:
    """Crews message (parody of the Teams chat ping): two soft, rounded mallet notes that
    rise quickly ("bu-dup"), short and polite, with an airy echo of the upper note. Our own
    interval and timing; it only evokes the kind of sound, it does not copy it."""
    out = buffer(0.62)
    low, high = midi(81), midi(86)  # A5 -> D6, a rising fourth
    mix(out, mallet(0.3, low, 0.075), 0.0, 0.55)
    mix(out, mallet(0.5, high, 0.13), 0.095, 0.62)
    mix(out, lowpass(mallet(0.36, high, 0.1), 2500.0), 0.2, 0.12)  # soft room echo
    return out


# Phone apps (parodies). Each one evokes the kind of signature sound of the real app
# (rhythm, pitch contour, timbre, length) with our own pitches and timing; nothing is
# recorded, downloaded or transcribed note for note.

def bubble(seconds: float, f0: float, f1: float, decay: float, glide: float) -> list[float]:
    """A water-drop "blup": a sine whose pitch jumps from f0 up to f1 in `glide` seconds
    (fast at first, then settling) and dies exponentially."""
    n = n_samples(seconds)
    out = [0.0] * n
    phase = 0.0
    g_n = max(1, n_samples(glide))
    a_n = max(1, n_samples(0.002))
    for i in range(n):
        k = min(1.0, i / g_n)
        f = f0 * (f1 / f0) ** (1.0 - (1.0 - k) ** 2)
        phase += f / SR
        env = min(1.0, i / a_n) * math.exp(-(i / SR) / decay)
        out[i] = (math.sin(TAU * phase) + 0.12 * math.sin(2.0 * TAU * phase)) * env
    return out


def sfx_message_sent() -> list[float]:
    """Mensajes, message sent (parody of WhatsApp's send sound): a short airy whoosh going
    up and a soft rising "pop"."""
    rng = random.Random(150)
    out = buffer(0.2)
    air = bandpass(noise(0.11, rng), 1400.0, 1.6, 5200.0)
    n = len(air)
    air = [s * math.sin(math.pi * i / n) ** 2 for i, s in enumerate(air)]
    mix(out, air, 0.0, 0.35)
    mix(out, bubble(0.12, 520.0, 1250.0, 0.03, 0.04), 0.045, 0.9)
    return out


def sfx_message_received() -> list[float]:
    """Mensajes, message received in an open chat (parody of WhatsApp's in-chat tone): two
    quick bubbly "blups", the second one higher."""
    out = buffer(0.3)
    mix(out, bubble(0.12, 700.0, 1050.0, 0.03, 0.025), 0.0, 0.8)
    mix(out, bubble(0.2, 950.0, 1400.0, 0.045, 0.025), 0.1, 0.85)
    return out


def sfx_linkedout_notification() -> list[float]:
    """LinkedOut notification (parody of LinkedIn's): a soft, rounded two-note chime, a
    quick grace note a fifth below the main one, mellow and low-passed."""
    out = buffer(0.5)

    def soft(seconds: float, freq: float, decay: float) -> list[float]:
        return lowpass(tone(seconds, freq, decay=decay, attack=0.006, harmonics=((2, 0.18), (3, 0.04))), 3000.0)

    mix(out, soft(0.2, midi(76), 0.05), 0.0, 0.6)     # E5
    mix(out, soft(0.42, midi(83), 0.11), 0.07, 0.75)  # B5
    return out


def sfx_scrolltok_swipe() -> list[float]:
    """ScrollTok clip change (parody of TikTok's swipe): a very short noise swipe that
    brightens upward and ends in a tiny snappy pop."""
    rng = random.Random(151)
    out = buffer(0.13)
    swipe = bandpass(noise(0.08, rng), 900.0, 2.2, 4200.0)
    n = len(swipe)
    tail = n_samples(0.008)
    swipe = [s * (i / n) ** 0.8 * min(1.0, (n - i) / tail) for i, s in enumerate(swipe)]
    mix(out, swipe, 0.0, 1.0)
    mix(out, tone(0.05, 1900.0, freq_end=2600.0, decay=0.008, attack=0.0005), 0.07, 0.45)
    mix(out, envelope(highpass(noise(0.01, rng), 3500.0), 0.0003, 0.002), 0.07, 0.4)
    return out


def sfx_step(variant: int) -> list[float]:
    rng = random.Random(110 + variant)
    out = buffer(0.13)
    cut = 420.0 + 90.0 * variant
    mix(out, envelope(lowpass(noise(0.1, rng), cut), 0.002, 0.028 + 0.004 * variant), 0.0, 1.0)
    mix(out, tone(0.08, 72.0 + 7.0 * variant, decay=0.025), 0.0, 0.6)
    return out


def sfx_use_object() -> list[float]:
    """Using a consumable or a device: a rising "bloop"."""
    rng = random.Random(120)
    out = buffer(0.24)
    mix(out, envelope(highpass(noise(0.01, rng), 2000.0), 0.0005, 0.003), 0.0, 0.4)
    mix(out, tone(0.16, 260.0, freq_end=720.0, decay=0.08, harmonics=((2, 0.2),)), 0.005, 0.8)
    return out


def sfx_sit() -> list[float]:
    """Sitting down at a desk or a meeting: cushion thump and a chair creak."""
    rng = random.Random(121)
    out = buffer(0.52)
    mix(out, envelope(lowpass(noise(0.15, rng), 320.0), 0.004, 0.05), 0.0, 1.0)
    mix(out, tone(0.12, 62.0, decay=0.04), 0.0, 0.7)
    creak = tone(0.28, 185.0, wave="saw", freq_end=150.0, vibrato_hz=31.0, vibrato_depth=0.08,
                 attack=0.03, release=0.08)
    mix(out, bandpass(creak, 900.0, 4.0), 0.14, 0.9)
    return out


def sfx_saw_cut() -> list[float]:
    """El Aserrador hit: two saw strokes and the log splitting."""
    rng = random.Random(130)
    out = buffer(0.56)
    for at, (f0, f1) in ((0.0, (2600.0, 1900.0)), (0.16, (2300.0, 1700.0))):
        stroke = bandpass(noise(0.14, rng), f0, 2.5, f1)
        n = len(stroke)
        stroke = [s * math.sin(math.pi * i / n) for i, s in enumerate(stroke)]
        mix(out, stroke, at, 0.8)
    mix(out, envelope(noise(0.06, rng), 0.0005, 0.012), 0.34, 0.9)
    mix(out, tone(0.18, 115.0, freq_end=80.0, decay=0.05), 0.34, 0.8)
    return out


def sfx_saw_jam() -> list[float]:
    """El Aserrador miss: the blade clanks and buzzes, stuck."""
    out = buffer(0.5)
    for f, d, g in ((523.0, 0.2, 0.4), (1307.0, 0.14, 0.3), (2011.0, 0.1, 0.25), (2903.0, 0.07, 0.2)):
        mix(out, tone(0.4, f, decay=d, attack=0.0008), 0.0, g)
    buzz = tone(0.32, 98.0, wave="square", vibrato_hz=18.0, vibrato_depth=0.05, attack=0.01, release=0.06)
    buzz = [s * (0.6 + 0.4 * math.sin(TAU * 22.0 * i / SR)) for i, s in enumerate(buzz)]
    mix(out, lowpass(buzz, 700.0), 0.09, 0.5)
    return out


def sfx_saw_victory() -> list[float]:
    out = buffer(1.0)
    notes = (72, 76, 79, 84)  # C5 E5 G5 C6
    for k, note in enumerate(notes):
        last = k == len(notes) - 1
        length = 0.5 if last else 0.12
        mix(out, lowpass(tone(length, midi(note), wave="pulse25", release=0.08 if last else 0.02,
                              vibrato_hz=6.0 if last else 0.0, vibrato_depth=0.01), 3500.0), 0.11 * k, 0.4)
    mix(out, tone(0.8, midi(48), wave="triangle", decay=0.4), 0.0, 0.5)
    return out


def sfx_saw_defeat() -> list[float]:
    """A deflating "wah wah wah wahhh" (humorous, El Aserrador)."""
    out = buffer(1.25)
    notes = (58, 57, 56, 55)  # Bb3 A3 Ab3 G3
    for k, note in enumerate(notes):
        last = k == len(notes) - 1
        length = 0.55 if last else 0.22
        voice = tone(length, midi(note), wave="saw", attack=0.03, release=0.1 if last else 0.04,
                     vibrato_hz=5.5 if last else 0.0, vibrato_depth=0.02)
        voice = bandpass(voice, 500.0, 1.2, 1100.0 if not last else 380.0)
        mix(out, voice, 0.24 * k, 1.0)
    return out


SFX = {
    "sfx/ui_click.wav": sfx_ui_click,
    "sfx/button_press.wav": sfx_button_press,
    "sfx/hit.wav": sfx_hit,
    "sfx/miss.wav": sfx_miss,
    "sfx/ui_error.wav": sfx_ui_error,
    "sfx/purchase.wav": sfx_purchase,
    "sfx/notification.wav": sfx_notification,
    "sfx/message_sent.wav": sfx_message_sent,
    "sfx/message_received.wav": sfx_message_received,
    "sfx/linkedout_notification.wav": sfx_linkedout_notification,
    "sfx/scrolltok_swipe.wav": sfx_scrolltok_swipe,
    "sfx/step_1.wav": lambda: sfx_step(1),
    "sfx/step_2.wav": lambda: sfx_step(2),
    "sfx/step_3.wav": lambda: sfx_step(3),
    "sfx/step_4.wav": lambda: sfx_step(4),
    "sfx/use_object.wav": sfx_use_object,
    "sfx/sit.wav": sfx_sit,
    "sfx/saw_cut.wav": sfx_saw_cut,
    "sfx/saw_jam.wav": sfx_saw_jam,
    "sfx/saw_victory.wav": sfx_saw_victory,
    "sfx/saw_defeat.wav": sfx_saw_defeat,
}

# name -> (function, is_loop, peak)
GROUPS: dict[str, dict[str, tuple]] = {
    "sfx": {name: (fn, False, 0.85) for name, fn in SFX.items()},
}


# ---------------------------------------------------------------- driver

def render(name: str, spec: tuple) -> bytes:
    fn, loop, peak = spec
    samples = normalize(fn(), peak)
    if not loop:
        samples = fade_edges(samples)
    return wav_bytes(samples, loop)


def selected(only: str) -> dict[str, tuple]:
    out: dict[str, tuple] = {}
    for group, files in GROUPS.items():
        if only in ("all", group):
            out.update(files)
    return out


def read_checksums() -> dict[str, str]:
    sums: dict[str, str] = {}
    if CHECKSUMS.exists():
        for line in CHECKSUMS.read_text(encoding="utf-8").splitlines():
            if line.strip():
                digest, name = line.split(maxsplit=1)
                sums[name.strip()] = digest
    return sums


def write_checksums(sums: dict[str, str]) -> None:
    lines = [f"{sums[name]}  {name}" for name in sorted(sums)]
    CHECKSUMS.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--only", default="all", choices=["all", *GROUPS.keys()])
    parser.add_argument("--check", action="store_true", help="verify instead of writing")
    parser.add_argument("--out", type=Path, default=ASSETS, help="output folder (default: ../assets)")
    args = parser.parse_args()
    files = selected(args.only)
    sums = read_checksums()
    failures = 0
    for name, spec in files.items():
        data = render(name, spec)
        digest = hashlib.sha256(data).hexdigest()
        if args.check:
            again = render(name, spec)
            on_disk = (args.out / name).read_bytes() if (args.out / name).exists() else b""
            problems = []
            if again != data:
                problems.append("two runs differ")
            if on_disk != data:
                problems.append("file on disk differs")
            if sums.get(name) != digest:
                problems.append("checksum differs")
            if problems:
                failures += 1
                print(f"FAIL {name}: {', '.join(problems)}")
            else:
                print(f"ok   {name}  {len(data)} bytes")
        else:
            path = args.out / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            sums[name] = digest
            print(f"wrote {name}  {len(data)} bytes")
    if not args.check and args.out == ASSETS:
        write_checksums(sums)
    if args.check:
        print(f"{len(files) - failures}/{len(files)} files match")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
