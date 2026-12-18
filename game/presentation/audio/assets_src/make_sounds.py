#!/usr/bin/env python3
"""Synthesizes the project's own sounds of game/presentation/audio/assets/ from code.

Generated here: oscillators, filtered noise and envelopes written in this script, with a
fixed seed per file. The vendored CC0 sounds (door, miss, sit, step, ui_error, saw_victory
and the ambience loops) are not generated here; see assets/LICENSES.md. No AI generator is
used. The same script always writes the same bytes for the generated files.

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


def sfx_use_object() -> list[float]:
    """Using a consumable or a device: a rising "bloop"."""
    rng = random.Random(120)
    out = buffer(0.24)
    mix(out, envelope(highpass(noise(0.01, rng), 2000.0), 0.0005, 0.003), 0.0, 0.4)
    mix(out, tone(0.16, 260.0, freq_end=720.0, decay=0.08, harmonics=((2, 0.2),)), 0.005, 0.8)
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


# Not generated here (see assets/LICENSES.md): the vendored CC0 recordings (doors, windows,
# miss, sit, step_1..4, amb_office*) and the candidates chosen in the 2026-12-08 review,
# rendered by make_sound_options.py and installed by install_sound_choices.py (ui_click,
# ui_error, saw_cut, saw_jam, saw_victory, music/mus_ntronix).
def glock(seconds: float, freq: float, decay: float) -> list[float]:
    """A small bell: a pure body and a bright partial that dies first."""
    out = tone(seconds, freq, decay=decay, attack=0.002)
    mix(out, tone(seconds, freq * 2.756, decay=decay * 0.3, attack=0.001), 0.0, 0.22)
    return out


# Opening animation: a soft toy box in C major, the key the first story starts in.

def sfx_intro_letter() -> list[float]:
    """A letter lands: one round wooden note (C5). The game raises its pitch letter by letter."""
    return mallet(0.5, midi(72), 0.12)


def sfx_intro_jump() -> list[float]:
    """A tile jumps in: a soft rising "bloop"."""
    return lowpass(bubble(0.3, 260.0, 620.0, 0.11, 0.2), 2600.0)


def sfx_intro_wink() -> list[float]:
    """The wink: a tiny blink and a bell that answers, "ti-ting"."""
    out = buffer(0.95)
    mix(out, bubble(0.08, 900.0, 1500.0, 0.02, 0.03), 0.0, 0.35)
    mix(out, glock(0.3, midi(88), 0.07), 0.03, 0.4)   # E6
    mix(out, glock(0.8, midi(91), 0.22), 0.12, 0.7)   # G6
    return out


def _slide(f0: float, f1: float) -> list[float]:
    return lowpass(tone(0.28, f0, freq_end=f1, attack=0.03, release=0.1, harmonics=((2, 0.15),),
                        vibrato_hz=9.0, vibrato_depth=0.012), 2800.0)


def sfx_intro_glasses_down() -> list[float]:
    """The sunglasses slide down: a short falling whistle."""
    return _slide(1250.0, 620.0)


def sfx_intro_glasses_up() -> list[float]:
    """The sunglasses go back up: the whistle rises and they click into place."""
    out = buffer(0.6)
    mix(out, _slide(620.0, 1250.0), 0.0, 0.8)
    mix(out, glock(0.35, midi(84), 0.08), 0.22, 0.6)
    return out


def sfx_intro_spin() -> list[float]:
    """The sparkle spins: a quick run of small bells with a little air."""
    rng = random.Random(161)
    out = buffer(1.1)
    for k, note in enumerate((79, 84, 86, 88, 91, 96)):
        mix(out, glock(0.6, midi(note), 0.14), 0.065 * k, 0.4)
    air = bandpass(noise(0.45, rng), 2500.0, 1.4, 7000.0)
    size = len(air)
    mix(out, [s * math.sin(math.pi * i / size) ** 2 for i, s in enumerate(air)], 0.0, 0.12)
    return out


def sfx_intro_snap() -> list[float]:
    """The code brackets snap shut: two dry wooden clicks."""
    rng = random.Random(162)
    out = buffer(0.2)
    for at, note in ((0.0, 79), (0.07, 84)):
        mix(out, envelope(bandpass(noise(0.02, rng), 2200.0, 3.0), 0.0005, 0.005), at, 0.5)
        mix(out, mallet(0.12, midi(note), 0.035), at, 0.7)
    return out


def sfx_intro_finale() -> list[float]:
    """Everybody lands and the name shines: a warm C major chord and bells going up."""
    out = buffer(2.4)
    for note, gain in ((48, 0.5), (60, 0.4), (64, 0.32), (67, 0.32), (74, 0.2)):
        mix(out, tone(2.4, midi(note), attack=0.02, decay=0.7, release=0.4, harmonics=((2, 0.2), (3, 0.06))), 0.0, gain)
    for k, note in enumerate((72, 76, 79, 84, 86, 91, 96)):
        mix(out, glock(1.4, midi(note), 0.3), 0.05 + 0.085 * k, 0.26)
    return lowpass(out, 5000.0)


SFX = {
    "sfx/button_press.wav": sfx_button_press,
    "sfx/hit.wav": sfx_hit,
    "sfx/purchase.wav": sfx_purchase,
    "sfx/notification.wav": sfx_notification,
    "sfx/message_sent.wav": sfx_message_sent,
    "sfx/message_received.wav": sfx_message_received,
    "sfx/linkedout_notification.wav": sfx_linkedout_notification,
    "sfx/use_object.wav": sfx_use_object,
    "sfx/saw_defeat.wav": sfx_saw_defeat,
    "sfx/intro_letter.wav": sfx_intro_letter,
    "sfx/intro_jump.wav": sfx_intro_jump,
    "sfx/intro_wink.wav": sfx_intro_wink,
    "sfx/intro_glasses_down.wav": sfx_intro_glasses_down,
    "sfx/intro_glasses_up.wav": sfx_intro_glasses_up,
    "sfx/intro_spin.wav": sfx_intro_spin,
    "sfx/intro_snap.wav": sfx_intro_snap,
    "sfx/intro_finale.wav": sfx_intro_finale,
}


# ---------------------------------------------------------------- loop helpers
# Short events are folded (fold_loop), so a sound crossing the end continues at the start.
# The ambience loops themselves are vendored CC0 audio (see assets/LICENSES.md).


def fold_loop(samples: list[float], body_seconds: float) -> list[float]:
    body = n_samples(body_seconds)
    out = samples[:body] + [0.0] * max(0, body - len(samples))
    for i in range(body, len(samples)):
        out[i - body] += samples[i]
    return out


# Ambience is vendored CC0 audio (see assets/LICENSES.md); this script does not generate it.
AMBIENCE = {}


# ---------------------------------------------------------------- music (#186)
# A tiny sequencer: chords, bass, a seeded melody and drums from 16-step patterns.

SCALES = {
    "major": (0, 2, 4, 5, 7, 9, 11),
    "minor": (0, 2, 3, 5, 7, 8, 10),
    "dorian": (0, 2, 3, 5, 7, 9, 10),
    "mixolydian": (0, 2, 4, 5, 7, 9, 10),
}


def scale_note(root: int, scale: str, degree: int) -> int:
    steps = SCALES[scale]
    octave, index = divmod(degree, 7)
    return root + 12 * octave + steps[index]


def inst(name: str, note: float, seconds: float) -> list[float]:
    f = midi(note)
    if name == "keys":  # electric piano, slightly wobbly (lo-fi)
        return tone(seconds, f, decay=0.9, release=0.08, vibrato_hz=0.6, vibrato_depth=0.002,
                    harmonics=((2, 0.25), (3, 0.05)))
    if name == "pad":
        return lowpass(tone(seconds, f, wave="triangle", attack=0.12, release=0.25), 1600.0)
    if name == "warm":  # slow, round pad for the animations
        return lowpass(tone(seconds, f, attack=min(0.5, seconds * 0.4), release=min(0.6, seconds * 0.4),
                            harmonics=((2, 0.22), (3, 0.06)), vibrato_hz=0.25, vibrato_depth=0.002), 1800.0)
    if name == "saw_pad":
        return lowpass(tone(seconds, f, wave="saw", attack=0.18, release=0.3, vibrato_hz=0.3, vibrato_depth=0.003), 1100.0)
    if name == "marimba":
        return tone(min(seconds, 0.5), f, decay=0.16, attack=0.002, harmonics=((4, 0.3),))
    if name == "pluck":  # ukulele-ish
        return lowpass(tone(min(seconds, 0.6), f, wave="saw", decay=0.13, attack=0.002), 2600.0)
    if name == "organ":
        return tone(seconds, f, attack=0.01, release=0.05, harmonics=((2, 0.5), (3, 0.3), (4, 0.15)))
    if name == "glock":
        return tone(min(seconds, 0.9), f, decay=0.3, attack=0.001, harmonics=((2.76, 0.25), (5.4, 0.1)))
    if name == "musicbox":
        return tone(min(seconds, 1.2), f, decay=0.45, attack=0.001, harmonics=((3, 0.2),))
    if name == "square":
        return lowpass(tone(seconds, f, wave="pulse25", attack=0.003, release=0.03, vibrato_hz=5.5, vibrato_depth=0.004), 5000.0)
    if name == "chip_tri":
        return tone(seconds, f, wave="triangle", attack=0.002, release=0.02)
    if name == "whistle":
        return tone(seconds, f, attack=0.04, release=0.06, vibrato_hz=5.0, vibrato_depth=0.008)
    if name == "bass":
        return lowpass(tone(seconds, f, wave="triangle", attack=0.005, release=0.04, harmonics=((2, 0.2),)), 900.0)
    if name == "synth_bass":
        return lowpass(tone(seconds, f, wave="saw", attack=0.004, decay=0.25, release=0.03), 600.0)
    raise ValueError(name)


def drum(name: str, rng: random.Random) -> list[float]:
    if name == "kick":
        return tone(0.22, 125.0, freq_end=42.0, decay=0.09, attack=0.001)
    if name == "snare":
        out = envelope(bandpass(noise(0.18, rng), 1900.0, 0.8), 0.001, 0.05)
        mix(out, tone(0.1, 190.0, decay=0.03), 0.0, 0.5)
        return out
    if name == "hat":
        return envelope(highpass(noise(0.05, rng), 6000.0), 0.0005, 0.012)
    if name == "clap":
        out = buffer(0.2)
        for k in range(3):
            mix(out, envelope(bandpass(noise(0.05, rng), 1500.0, 1.0), 0.0005, 0.01), 0.011 * k, 0.7)
        mix(out, envelope(bandpass(noise(0.15, rng), 1500.0, 1.0), 0.001, 0.04), 0.033, 0.8)
        return out
    if name == "rim":
        return tone(0.05, 1700.0, decay=0.008, attack=0.0005, harmonics=((1.6, 0.4),))
    if name == "shaker":
        return envelope(bandpass(noise(0.07, rng), 7000.0, 1.0), 0.01, 0.02)
    if name == "chip_noise":
        return envelope(noise(0.06, rng), 0.0005, 0.015)
    raise ValueError(name)


def pattern_hits(pattern: str) -> list[tuple[int, int]]:
    """'x' starts a hit, '-' holds it, '.' is a rest. Returns (step, length)."""
    hits = []
    for i, c in enumerate(pattern):
        if c == "x":
            length = 1
            while i + length < len(pattern) and pattern[i + length] == "-":
                length += 1
            hits.append((i, length))
    return hits


def melody(rng: random.Random, scale_len: int, bars: int, density: float, low: int, high: int) -> list[tuple[int, int, int]]:
    """A seeded walk over scale degrees in eighth notes: (bar, eighth, degree, eighths)."""
    notes = []
    degree = rng.randint(low + 2, high - 2)
    for bar in range(bars):
        e = 0
        while e < 8:
            if rng.random() < density:
                degree += rng.choice((-2, -1, -1, 0, 1, 1, 2))
                degree = max(low, min(high, degree))
                length = rng.choice((1, 1, 2, 2, 3)) if e < 7 else 1
                length = min(length, 8 - e)
                notes.append((bar, e, degree, length))
                e += length
            else:
                e += 1
    return notes


def compose(spec: dict) -> tuple[list[float], float]:
    """Renders a piece; returns (samples with tail, body seconds)."""
    rng = random.Random(spec["seed"])
    beat = 60.0 / spec["bpm"]
    bar = 4.0 * beat
    step = beat / 4.0
    bars = spec["bars"]
    body = bars * bar
    out = buffer(body + 2.5)
    swing = spec.get("swing", 0.0)
    root, scale = spec["root"], spec["scale"]
    prog = spec["progression"]

    def at(b: int, s: float) -> float:
        whole = int(s)
        return b * bar + s * step + (swing * step if whole % 2 == 1 else 0.0)

    for b in range(bars):
        degree = prog[b % len(prog)]
        chord = [scale_note(root, scale, degree + 2 * k) for k in range(spec.get("chord_size", 3))]
        name, pattern, gain = spec["chords"]
        for s, length in pattern_hits(pattern):
            for note in chord:
                mix(out, inst(name, note, length * step), at(b, s), gain / len(chord))
        name, pattern, gain = spec["bass"]
        bass_root = scale_note(root - 24, scale, degree)
        for k, (s, length) in enumerate(pattern_hits(pattern)):
            note = bass_root + (7 if spec.get("bass_fifths") and k % 2 else 0)
            mix(out, inst(name, note, length * step), at(b, s), gain)
        for name, pattern, gain in spec.get("drums", ()):
            for s, _length in pattern_hits(pattern):
                mix(out, drum(name, rng), at(b, s), gain * rng.uniform(0.85, 1.0))

    lead = spec.get("lead")
    if lead:
        name, gain, density, first_bar = lead
        motif = melody(rng, 7, 2, density, 4, 12)
        answer = melody(rng, 7, 2, density, 3, 11)
        for b in range(first_bar, bars):
            phrase = motif if ((b - first_bar) // 2) % 2 == 0 else answer
            for pb, e, degree, length in phrase:
                if pb != (b - first_bar) % 2:
                    continue
                note = scale_note(root + 12, scale, degree - 7)
                mix(out, inst(name, note, length * step * 2 * 0.95), at(b, e * 2), gain)
        if spec.get("final_root"):
            mix(out, inst(name, root + 12, bar), body - bar, gain * 0.8)

    if spec.get("lofi"):
        out = lowpass(out, 3200.0)
        crackle = random.Random(spec["seed"] + 1)
        for i in range(0, len(out), 1):
            if crackle.random() < 0.0009:
                out[i] += crackle.uniform(-0.25, 0.25)
    return out, body


def music_loop(spec: dict) -> list[float]:
    samples, body = compose(spec)
    return fold_loop(samples, body)


def music_song(spec: dict) -> list[float]:
    """A song that ends: its tail rings out and the last two seconds fade."""
    samples, body = compose(spec)
    samples = samples[: n_samples(body + 1.5)]
    fade = n_samples(2.0)
    n = len(samples)
    return [s * (min(1.0, (n - i) / fade)) for i, s in enumerate(samples)]


FOUR = "x...x...x...x..."
BACKBEAT = "....x.......x..."
EIGHTS = "x.x.x.x.x.x.x.x."

SONGS = {
    # Stopify: five reference songs (the GDD's concept list is AI music, not approved: these
    # are own compositions with placeholder titles) and two extras for better phones.
    "music/song_1.wav": dict(seed=301, bpm=78, bars=8, root=62, scale="dorian", progression=(0, 5, 3, 4),
                             chord_size=4, chords=("keys", "x-------..x-----", 0.5),
                             bass=("bass", "x.....x...x.....", 0.55), swing=0.18, lofi=True,
                             drums=(("kick", "x......x..x.....", 0.6), ("snare", BACKBEAT, 0.35), ("hat", EIGHTS, 0.12)),
                             lead=("keys", 0.35, 0.45, 2), final_root=True),
    "music/song_2.wav": dict(seed=302, bpm=116, bars=8, root=60, scale="major", progression=(0, 4, 5, 3),
                             chords=("marimba", "x..x..x...x..x..", 0.6), bass=("bass", "x...x.x.x...x.x.", 0.5),
                             drums=(("kick", FOUR, 0.55), ("clap", BACKBEAT, 0.35), ("shaker", "x.xxx.xxx.xxx.xx", 0.12)),
                             lead=("square", 0.22, 0.6, 2), final_root=True),
    "music/song_3.wav": dict(seed=303, bpm=132, bars=8, root=57, scale="minor", progression=(0, 5, 2, 6),
                             chords=("square", "x.x.x.x.x.x.x.x.", 0.25), bass=("chip_tri", "x.x.x.x.x.x.x.x.", 0.55),
                             bass_fifths=True,
                             drums=(("kick", "x.......x.x.....", 0.5), ("chip_noise", "....x.......x...", 0.4), ("chip_noise", "..x...x...x...x.", 0.12)),
                             lead=("square", 0.3, 0.7, 2), final_root=True),
    "music/song_4.wav": dict(seed=304, bpm=100, bars=8, root=52, scale="minor", progression=(0, 5, 2, 6),
                             chords=("saw_pad", "x---------------", 0.5), bass=("synth_bass", "x.x.x.x.x.x.x.x.", 0.5),
                             drums=(("kick", FOUR, 0.55), ("snare", BACKBEAT, 0.45), ("hat", "..x...x...x...x.", 0.15)),
                             lead=("whistle", 0.25, 0.4, 2), final_root=True),
    "music/song_5.wav": dict(seed=305, bpm=92, bars=8, root=65, scale="major", progression=(1, 4, 0, 5),
                             chord_size=4, chords=("organ", "x..x..x...x..x..", 0.35), bass=("bass", "x..x....x..x....", 0.5),
                             bass_fifths=True,
                             drums=(("rim", "x..x..x...x..x..", 0.2), ("shaker", EIGHTS, 0.12), ("kick", "x.......x.......", 0.35)),
                             lead=("glock", 0.3, 0.45, 2), final_root=True),
    "music/song_6.wav": dict(seed=306, bpm=84, bars=8, root=60, scale="major", progression=(0, 5, 3, 4),
                             chord_size=4, chords=("keys", "x-----x---------", 0.5), bass=("bass", "x.....x...x.....", 0.55),
                             swing=0.15, lofi=True,
                             drums=(("kick", "x.....x...x.....", 0.55), ("snare", BACKBEAT, 0.3), ("hat", EIGHTS, 0.1)),
                             lead=("musicbox", 0.35, 0.4, 2), final_root=True),
    "music/song_7.wav": dict(seed=307, bpm=120, bars=8, root=55, scale="mixolydian", progression=(0, 6, 3, 0),
                             chords=("pluck", "x.xx.x.xx.x.x.xx", 0.45), bass=("synth_bass", "x..x..x.x..x..x.", 0.5),
                             drums=(("kick", FOUR, 0.55), ("clap", BACKBEAT, 0.35), ("hat", "..x...x...x...x.", 0.15)),
                             lead=("whistle", 0.22, 0.55, 2), final_root=True),
}

PLACE_MUSIC = {
    # D2: a cheerful corner-shop jingle (organ and glockenspiel).
    "music/mus_d2.wav": dict(seed=401, bpm=104, bars=4, root=67, scale="major", progression=(0, 3, 4, 0),
                             chords=("organ", "..x...x...x...x.", 0.3), bass=("bass", "x...x...x...x...", 0.5),
                             bass_fifths=True, drums=(("rim", BACKBEAT, 0.2), ("shaker", EIGHTS, 0.1)),
                             lead=("glock", 0.35, 0.5, 0)),
    # Ntronix: shiny electronics-store synth.
    "music/mus_startup.wav": dict(seed=403, bpm=90, bars=4, root=64, scale="dorian", progression=(0, 3, 5, 4),
                                  chord_size=4, chords=("keys", "x-----x---------", 0.45), bass=("bass", "x.....x...x.....", 0.5),
                                  swing=0.15, lofi=True,
                                  drums=(("kick", "x.....x...x.....", 0.5), ("snare", BACKBEAT, 0.3), ("hat", EIGHTS, 0.1)),
                                  lead=("keys", 0.3, 0.4, 0)),
    # Enterprise: deliberately absurd corporate music. Major key, bright, no tension:
    # it never hints at the ending (ART-015).
    "music/mus_enterprise.wav": dict(seed=404, bpm=112, bars=8, root=62, scale="major", progression=(0, 4, 5, 3),
                                     chords=("pluck", "x.xx.x.xx.x.x.xx", 0.4), bass=("bass", "x...x.x.x...x.x.", 0.5),
                                     drums=(("kick", FOUR, 0.45), ("clap", BACKBEAT, 0.3), ("shaker", EIGHTS, 0.1)),
                                     lead=("marimba", 0.4, 0.6, 0)),
    # Ending: slow music box over a soft pad, a triumphant cadence for a defeat (irony).
    "music/mus_ending.wav": dict(seed=405, bpm=76, bars=8, root=60, scale="major", progression=(0, 3, 0, 4, 5, 3, 4, 0),
                                 chords=("pad", "x---------------", 0.45), bass=("bass", "x-------x-------", 0.4),
                                 lead=("musicbox", 0.4, 0.4, 0), final_root=True),
}

def sectioned_loop(base: dict, sections: list) -> list[float]:
    """Background music that moves on: each section shares the key and tempo but has its
    own chords, instruments and melody (a new seed), every tail rings into the next
    section, and the end folds onto the start so the whole piece loops. Used for the
    zone music, which plays for minutes: one short phrase on repeat tires the player."""
    pieces = []
    for index, (bars, changes) in enumerate(sections):
        spec = {**base, **changes, "bars": bars, "seed": base["seed"] * 10 + index}
        pieces.append(compose({k: v for k, v in spec.items() if v is not None}))
    total = sum(body for _samples, body in pieces)
    out = buffer(total + 2.5)
    at = 0.0
    for samples, body in pieces:
        mix(out, samples, at)
        at += body
    return fold_loop(out, total)


def zone_sections(leads: tuple, progressions: tuple, groove: tuple, light: tuple, full: tuple, soft: tuple) -> list:
    """Intro, A, B, a breather without drums, A', C and outro: about 2-3 minutes."""
    (lead_a, lead_b, lead_c), (prog_a, prog_b, prog_c) = leads, progressions
    return [
        (4, dict(progression=prog_a, chords=soft, drums=light, lead=None)),
        (8, dict(progression=prog_a, chords=full, drums=groove, lead=lead_a)),
        (8, dict(progression=prog_b, chords=full, drums=groove, lead=lead_b)),
        (4, dict(progression=prog_b, chords=soft, drums=(), lead=None)),
        (8, dict(progression=prog_a, chords=full, drums=groove, lead=lead_a)),
        (8, dict(progression=prog_c, chords=full, drums=groove, lead=lead_c)),
        (4, dict(progression=prog_a, chords=soft, drums=light, lead=None)),
    ]


# Zone music (approved by the team on 2026-12-16 after a second round of demos): soft,
# no lo-fi crackle, day and night variants. Home and street change with the hour; the
# freelancer office has its own focus beat.
ZONE_MUSIC = {
    "music/mus_home_day.wav": (
        dict(seed=51, bpm=76, root=65, scale="major", chord_size=4, swing=0.14, bass=("bass", "x.....x...x.....", 0.5)),
        zone_sections((("musicbox", 0.3, 0.38, 0), ("keys", 0.3, 0.32, 0), ("glock", 0.26, 0.36, 0)),
                      ((0, 5, 3, 4), (3, 4, 2, 5), (1, 4, 0, 5)),
                      (("kick", "x.....x...x.....", 0.4), ("rim", BACKBEAT, 0.16), ("hat", EIGHTS, 0.07)),
                      (("shaker", "..x...x...x...x.", 0.06),),
                      ("keys", "x-----x---------", 0.45), ("keys", "x---------------", 0.4))),
    "music/mus_home_night.wav": (
        dict(seed=52, bpm=66, root=62, scale="dorian", chord_size=4, bass=("bass", "x-------x-------", 0.4)),
        zone_sections((("keys", 0.28, 0.25, 0), ("musicbox", 0.24, 0.28, 0), ("keys", 0.26, 0.3, 0)),
                      ((0, 3, 5, 4), (5, 3, 0, 6), (3, 4, 2, 0)),
                      (("kick", "x.........x.....", 0.28), ("shaker", "..x...x...x...x.", 0.05)),
                      (("shaker", "..x...x...x...x.", 0.04),),
                      ("pad", "x-------x-------", 0.42), ("pad", "x---------------", 0.38))),
    "music/mus_street_day.wav": (
        dict(seed=53, bpm=88, root=55, scale="mixolydian", bass=("bass", "x...x.x.x...x.x.", 0.45), bass_fifths=True),
        zone_sections((("marimba", 0.35, 0.45, 0), ("pluck", 0.3, 0.4, 0), ("whistle", 0.16, 0.35, 0)),
                      ((0, 6, 3, 0), (3, 4, 0, 6), (4, 3, 6, 0)),
                      (("kick", "x.......x.......", 0.4), ("clap", BACKBEAT, 0.18), ("shaker", EIGHTS, 0.08)),
                      (("shaker", EIGHTS, 0.06),),
                      ("pluck", "x..x..x...x..x..", 0.4), ("pad", "x---------------", 0.3))),
    "music/mus_street_night.wav": (
        dict(seed=54, bpm=74, root=57, scale="minor", chord_size=4, swing=0.1, bass=("synth_bass", "x.....x.........", 0.4)),
        zone_sections((("glock", 0.22, 0.3, 0), ("keys", 0.26, 0.3, 0), ("musicbox", 0.22, 0.3, 0)),
                      ((0, 5, 2, 6), (0, 3, 5, 4), (5, 6, 0, 4)),
                      (("kick", "x.........x.....", 0.35), ("hat", "..x...x...x...x.", 0.06)),
                      (("hat", "..x...x...x...x.", 0.04),),
                      ("pad", "x---------------", 0.45), ("pad", "x-------x-------", 0.38))),
    "music/mus_freelancer.wav": (
        dict(seed=55, bpm=82, root=60, scale="dorian", chord_size=4, swing=0.12, bass=("bass", "x.....x...x.....", 0.5)),
        zone_sections((("keys", 0.28, 0.3, 0), ("marimba", 0.3, 0.35, 0), ("glock", 0.22, 0.3, 0)),
                      ((0, 3, 4, 3), (5, 3, 0, 4), (3, 4, 5, 4)),
                      (("kick", "x.....x...x.....", 0.42), ("snare", BACKBEAT, 0.18), ("hat", EIGHTS, 0.08)),
                      (("hat", EIGHTS, 0.05),),
                      ("keys", "x-----x---x-----", 0.42), ("keys", "x---------------", 0.38))),
}


def ambient_loop(layers: tuple) -> list[float]:
    """Music under an animation: soft layers of the same length, with a little echo that
    wraps round the loop so it never cuts."""
    pieces = [compose(spec) for spec in layers]
    body = pieces[0][1]
    dry = buffer(body + 2.5)
    for samples, _body in pieces:
        mix(dry, samples)
    dry = fold_loop(dry, body)
    size = len(dry)
    out = list(dry)
    for delay, gain in ((0.31, 0.30), (0.47, 0.22), (0.74, 0.15), (1.13, 0.09)):
        shift = n_samples(delay)
        for i in range(size):
            out[i] += dry[i - shift] * gain
    # The filter runs over the loop twice, so the start already carries the end's state.
    return lowpass(out + out, 4200.0)[size:]


def _story(bpm: int, seed: int, **spec) -> dict:
    return dict(seed=seed, bpm=bpm, bars=8, bass=("bass", "x" + "-" * 15, 0.0)) | spec


HELD = "x---------------"
HALVES = "x-------x-------"

# Music of the two stories, one loop per feeling. The loops of a story share tempo, length
# and notes (C major / A minor / D dorian), so the game passes from one to another in the
# middle of a phrase. Soft on purpose: it goes under the words.
STORY_MUSIC = {
    # The resignation: hope, stress, frustration, dignity, hope with a goal.
    "music/sto_hope.wav": (
        _story(72, 711, root=60, scale="major", progression=(0, 5, 3, 4), chords=("warm", HELD, 0.5),
               bass=("bass", HELD, 0.22), lead=("musicbox", 0.13, 0.28, 0)),),
    "music/sto_stress.wav": (
        _story(72, 712, root=57, scale="minor", progression=(0, 0, 5, 4), chords=("warm", HALVES, 0.5),
               bass=("bass", "x...x...x...x...", 0.2), drums=(("rim", "x...x...x...x...", 0.035),)),
        _story(72, 713, root=57, scale="minor", progression=(0, 0, 5, 4), chords=("marimba", "x.x.x.x.x.x.x.x.", 0.13))),
    "music/sto_frustration.wav": (
        _story(72, 714, root=57, scale="minor", progression=(5, 6, 3, 4), chords=("saw_pad", HELD, 0.26),
               bass=("bass", "x..x..x.x..x..x.", 0.24), drums=(("kick", "x..x....x..x....", 0.13),)),
        _story(72, 715, root=57, scale="minor", progression=(5, 6, 3, 4), chords=("warm", HALVES, 0.36),
               lead=("keys", 0.12, 0.35, 0))),
    "music/sto_dignity.wav": (
        _story(72, 716, root=60, scale="major", progression=(3, 4, 5, 3), chord_size=4, chords=("warm", HELD, 0.56),
               bass=("bass", HALVES, 0.26)),
        _story(72, 717, root=60, scale="major", progression=(3, 4, 5, 3), chords=("keys", "x-------....x---", 0.16),
               lead=("keys", 0.13, 0.3, 0))),
    "music/sto_goal.wav": (
        _story(72, 718, root=60, scale="major", progression=(0, 4, 5, 3), chords=("warm", HELD, 0.46),
               bass=("bass", "x.....x.x.......", 0.24), drums=(("shaker", "..x...x...x...x.", 0.025), ("kick", HALVES, 0.1))),
        _story(72, 719, root=60, scale="major", progression=(0, 4, 5, 3), chords=("pluck", "x..x..x...x..x..", 0.1),
               lead=("glock", 0.1, 0.4, 0))),
    # The sawyer: slyness, the road, the one left behind, the good life, trouble, the trade.
    "music/sto_sly.wav": (
        _story(92, 721, root=62, scale="dorian", progression=(0, 3, 0, 4), chords=("marimba", "..x...x...x...x.", 0.2),
               bass=("bass", "x.......x.......", 0.24), bass_fifths=True, drums=(("rim", BACKBEAT, 0.035),),
               lead=("pluck", 0.1, 0.4, 0)),
        _story(92, 722, root=62, scale="dorian", progression=(0, 3, 0, 4), chords=("warm", HELD, 0.26))),
    "music/sto_road.wav": (
        _story(92, 723, root=57, scale="minor", progression=(0, 3, 5, 4), chords=("warm", HELD, 0.48),
               bass=("bass", "x...x...x...x...", 0.18), lead=("keys", 0.12, 0.25, 0)),),
    "music/sto_shore.wav": (
        _story(92, 724, root=57, scale="minor", progression=(0, 5, 3, 0), chords=("warm", HELD, 0.46),
               bass=("bass", HELD, 0.16), lead=("musicbox", 0.11, 0.2, 0)),),
    "music/sto_feast.wav": (
        _story(92, 725, root=60, scale="major", progression=(0, 3, 4, 0), chords=("pluck", "x.xx.x..x.xx.x..", 0.13),
               bass=("bass", "x.....x.x.....x.", 0.24), bass_fifths=True, drums=(("shaker", EIGHTS, 0.025),),
               lead=("marimba", 0.14, 0.4, 0)),
        _story(92, 726, root=60, scale="major", progression=(0, 3, 4, 0), chords=("warm", HELD, 0.26))),
    "music/sto_trouble.wav": (
        _story(92, 727, root=62, scale="dorian", progression=(0, 1, 0, 6), chords=("marimba", EIGHTS, 0.15),
               bass=("bass", "x..x..x.x..x..x.", 0.26), drums=(("rim", "x..x..x...x.x...", 0.04), ("kick", HALVES, 0.1)),
               lead=("pluck", 0.1, 0.5, 0)),
        _story(92, 728, root=62, scale="dorian", progression=(0, 1, 0, 6), chords=("warm", HALVES, 0.26))),
    "music/sto_craft.wav": (
        _story(92, 729, root=60, scale="major", progression=(3, 0, 4, 5), chord_size=4, chords=("warm", HELD, 0.46),
               bass=("bass", HALVES, 0.22)),
        _story(92, 730, root=60, scale="major", progression=(3, 0, 4, 5), chords=("pluck", "x.....x...x.....", 0.11),
               lead=("keys", 0.13, 0.35, 0))),
}


# The character voices were removed on 2026-12-08: the characters have no voice sounds.

MUSIC_LOOPS = {name: (lambda spec=spec: music_loop(spec)) for name, spec in PLACE_MUSIC.items()}
MUSIC_SONGS = {name: (lambda spec=spec: music_song(spec)) for name, spec in SONGS.items()}
STORY_LOOPS = {name: (lambda layers=layers: ambient_loop(layers)) for name, layers in STORY_MUSIC.items()}
ZONE_LOOPS = {name: (lambda spec=spec: sectioned_loop(*spec)) for name, spec in ZONE_MUSIC.items()}

# name -> (function, is_loop, peak)
GROUPS: dict[str, dict[str, tuple]] = {
    "sfx": {name: (fn, False, 0.85) for name, fn in SFX.items()},
    "ambience": {name: (fn, True, 0.7) for name, fn in AMBIENCE.items()},
    "story": {name: (fn, True, 0.6) for name, fn in STORY_LOOPS.items()},
    "music": {**{name: (fn, True, 0.8) for name, fn in MUSIC_LOOPS.items()},
              **{name: (fn, True, 0.8) for name, fn in ZONE_LOOPS.items()},
              **{name: (fn, False, 0.8) for name, fn in MUSIC_SONGS.items()}},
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
