#!/usr/bin/env python3
"""Voice candidates cut from a real CC0 gibberish recording (Freesound 800349, «Female
Gibberish» by cloyen), the one R4 liked in the picker.

The recording is split into syllables at the valleys of its loudness. Each of the game's
four voices (grave, media, aguda, jugador) gets six syllables, pitched per style:
  familia  - the same speaker: aguda at the original pitch, media / jugador / grave lower
  aldeano  - a mumbled «hmm» style (like a game villager): much lower, shorter, muffled
Output: options/voices4/ with manifest.js and the picker (phrases plus each syllable).

Development tool (numpy + soundfile):
    python game/presentation/audio/assets_src/make_voice_options.py <fs800349 audio file>
"""
from __future__ import annotations

import json
import sys
import wave
from pathlib import Path

import numpy as np
import soundfile as sf

SR = 22050
HERE = Path(__file__).resolve().parent
OUT = HERE / "options" / "voices4"

# voice -> semitones per style
STYLES = {
    "familia": {"aguda": 0.0, "media": -3.0, "jugador": -5.0, "grave": -7.0},
    "aldeano": {"aguda": -5.0, "media": -8.0, "jugador": -10.0, "grave": -12.0},
}
DESC = {
    "familia": "Misma persona en 4 tonos: aguda = la «Female Gibberish» original; media, jugador y grave más graves.",
    "aldeano": "Murmullo tipo aldeano: las mismas sílabas muy graves, cortas y apagadas («hmm»).",
}


def load(path: str) -> np.ndarray:
    d, sr = sf.read(path, always_2d=True)
    x = d.mean(axis=1)
    return np.interp(np.linspace(0, len(x) - 1, int(len(x) * SR / sr)), np.arange(len(x)), x)


def envelope(x: np.ndarray, win: float = 0.02) -> np.ndarray:
    k = int(win * SR)
    return np.sqrt(np.convolve(x ** 2, np.ones(k) / k, mode="same"))


def syllables(x: np.ndarray, count: int = 24) -> list[np.ndarray]:
    """Cuts at loudness valleys; keeps pieces 0.09–0.32 s long, loudest first."""
    env = envelope(x)
    thr = 0.18 * np.max(env)
    voiced = env > thr
    pieces = []
    i = 0
    n = len(x)
    while i < n:
        if voiced[i]:
            j = i
            while j < n and voiced[j]:
                j += 1
            seg_env = env[i:j]
            # split long voiced runs at their internal minima
            start = i
            cut_min = int(0.09 * SR)
            k = start + cut_min
            while k < j - cut_min:
                window = seg_env[k - start: min(j, k + int(0.2 * SR)) - start]
                m = k + int(np.argmin(window))
                if env[m] < 0.6 * np.max(env[start:m + 1]) and m - start >= cut_min:
                    pieces.append((start, m))
                    start = m
                    k = start + cut_min
                else:
                    k += int(0.02 * SR)
            pieces.append((start, j))
            i = j
        else:
            i += 1
    out = []
    for a, b in pieces:
        a = max(0, a - int(0.01 * SR))
        b = min(n, b + int(0.02 * SR))
        if 0.09 * SR <= b - a <= 0.32 * SR:
            out.append(x[a:b])
    out.sort(key=lambda s: -np.sqrt(np.mean(s ** 2)))
    return out[:count]


def shift(x: np.ndarray, semitones: float) -> np.ndarray:
    """Pitch by resampling (it also lengthens lower voices, which suits them)."""
    if semitones == 0:
        return x.copy()
    r = 2 ** (semitones / 12)
    n = int(len(x) / r)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / np.sqrt(1 + (f / cutoff) ** 4), len(x))


def finish(x: np.ndarray, peak: float = 0.75) -> np.ndarray:
    x = x.copy()
    a, b = int(0.006 * SR), int(0.03 * SR)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x / (np.max(np.abs(x)) or 1) * peak


def write(rel: str, x: np.ndarray) -> str:
    p = OUT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(p), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    return rel


def phrase(sylls: list[np.ndarray], seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    parts, last = [], -1
    for k in range(12):
        i = int(rng.integers(0, len(sylls)))
        while i == last:
            i = int(rng.integers(0, len(sylls)))
        last = i
        parts += [sylls[i], np.zeros(int(SR * (0.25 if k == 5 else rng.uniform(0.02, 0.06))))]
    return np.concatenate(parts)


def main() -> None:
    source = load(sys.argv[1])
    pool = syllables(source)
    print(f"{len(pool)} sílabas encontradas")
    manifest = []
    for v, voice in enumerate(("grave", "media", "aguda", "jugador")):
        options = []
        for style, table in STYLES.items():
            chosen = [pool[(v * 3 + k * 4) % len(pool)] for k in range(6)]  # different mix per voice
            out = []
            for s in chosen:
                y = shift(s, table[voice])
                if style == "aldeano":
                    y = lowpass(y[: int(0.22 * SR)], 1600)
                out.append(finish(y))
            extra = [write(f"{style}/{voice}_{k + 1}.wav", y) for k, y in enumerate(out)]
            options.append({"key": style, "desc": DESC[style] + " Botón: frase encadenada; abajo las 6 sílabas.",
                            "file": write(f"{style}/{voice}_frase.wav", phrase(out, v * 7 + len(style))),
                            "loop": False, "extra": extra})
        manifest.append({"group": "Voces", "id": f"v4_{voice}", "label": f"Voz {voice}",
                         "target": f"voices/{voice}_1..6.wav", "ask": "Elige el mismo estilo para las 4 voces.",
                         "note": "Hechas desde la «Female Gibberish» (Freesound 800349, cloyen, CC0).", "options": options})
    (OUT / "manifest.js").write_text("window.SOUND_OPTIONS = " + json.dumps(manifest, ensure_ascii=False, indent=1) + ";\n",
                                     encoding="utf-8")
    html = (HERE / "options" / "index.html").read_text(encoding="utf-8")
    html = html.replace("vibeliving_sound_choice_v1", "vibeliving_sound_choice_voices4_v1")
    html = html.replace("<h1>Selector de sonidos</h1>", "<h1>Selector · voces</h1>").replace("eleccion_sonidos.md", "eleccion_voces.md")
    (OUT / "index.html").write_text(html, encoding="utf-8")


if __name__ == "__main__":
    main()
