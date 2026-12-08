#!/usr/bin/env python3
"""Candidates to replace the sounds marked «Cambiar» in the review (revision_sonidos.md),
plus the sounds that were missing: the Waste Station boot and one bank per arcade minigame.

Each candidate is synthesized here from formulas (oscillators, filtered noise, formant
voices, envelopes, a seeded RNG per file): own sounds, no AI generator, no recordings.
Nothing in the game changes: the files go to assets_src/options/ (ignored by Godot through
.gdignore and by git), with manifest.js for the picker (options/index.html).

Development tool: needs numpy (the game's make_sounds.py stays standard-library only; the
chosen candidates get ported there).
    python game/presentation/audio/assets_src/make_sound_options.py
Then open game/presentation/audio/assets_src/options/index.html in a browser.
"""
from __future__ import annotations

import hashlib
import json
import struct
import wave
from pathlib import Path

import numpy as np

SR = 22050
HERE = Path(__file__).resolve().parent
OUT = HERE / "options"
TAU = 2 * np.pi


class Sig(np.ndarray):
    """Signal: adding two of different lengths pads the shorter one with silence."""
    def __add__(self, other):
        if isinstance(other, np.ndarray) and other.ndim == 1 and self.ndim == 1 and len(other) != len(self):
            m = max(len(self), len(other))
            a = np.pad(np.asarray(self), (0, m - len(self)))
            b = np.pad(np.asarray(other), (0, m - len(other)))
            return (a + b).view(Sig)
        return np.ndarray.__add__(self, other)
    __radd__ = __add__


def S(x):
    return np.asarray(x).view(Sig)


# ------------------------------------------------------------------ building blocks

def rng_for(name: str) -> np.random.Generator:
    return np.random.default_rng(int(hashlib.sha1(name.encode()).hexdigest()[:8], 16))


def ns(sec: float) -> int:
    return max(1, int(round(sec * SR)))


def tt(n: int) -> np.ndarray:
    return np.arange(n) / SR


def buf(sec: float) -> np.ndarray:
    return S(np.zeros(ns(sec)))


def place(dest: np.ndarray, src: np.ndarray, at: float, gain: float = 1.0, wrap: bool = False) -> None:
    s = ns(at) if at > 0 else 0
    if wrap:
        idx = (s + np.arange(len(src))) % len(dest)
        np.add.at(dest, idx, src * gain)
        return
    e = min(len(dest), s + len(src))
    if e > s:
        dest[s:e] += src[: e - s] * gain


def norm(x: np.ndarray, peak: float = 0.8) -> np.ndarray:
    m = np.max(np.abs(x)) if len(x) else 0
    return x * (peak / m) if m > 1e-9 else x


def fade(x: np.ndarray, fin: float = 0.002, fout: float = 0.02) -> np.ndarray:
    x = x.copy()
    a, b = min(len(x), ns(fin)), min(len(x), ns(fout))
    x[:a] *= np.linspace(0, 1, a)
    x[len(x) - b:] *= np.linspace(1, 0, b)
    return x


def expdec(n: int, tau: float, attack: float = 0.002) -> np.ndarray:
    t = tt(n)
    e = np.exp(-t / max(tau, 1e-4))
    e = S(e)
    a = ns(attack)
    e[:a] *= np.linspace(0, 1, a)
    return e


def hann_env(n: int, peak_at: float = 0.5) -> np.ndarray:
    """Smooth rise and fall; peak_at in 0..1 of the length."""
    x = np.linspace(0, 1, n)
    p = min(max(peak_at, 0.01), 0.99)
    up = np.sin(0.5 * np.pi * np.clip(x / p, 0, 1)) ** 2
    down = np.cos(0.5 * np.pi * np.clip((x - p) / (1 - p), 0, 1)) ** 2
    return np.where(x < p, up, down)


def osc(freq, n: int, wave_: str = "sine", phase0: float = 0.0) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    ph = phase0 + np.cumsum(f) / SR
    p = S(ph - np.floor(ph))
    if wave_ == "sine":
        return np.sin(TAU * p)
    if wave_ == "tri":
        return np.where(p < 0.5, 4 * p - 1, 3 - 4 * p)
    if wave_ == "square":
        return np.where(p < 0.5, 1.0, -1.0)
    if wave_ == "pulse":
        return np.where(p < 0.25, 1.0, -1.0)
    if wave_ == "saw":
        return 2 * p - 1
    raise ValueError(wave_)


def glide(f0: float, f1: float, n: int, curve: float = 1.0) -> np.ndarray:
    x = np.linspace(0, 1, n) ** curve
    return f0 * (f1 / f0) ** x


def fft_shape(x: np.ndarray, gain_fn) -> np.ndarray:
    """Static filter in the frequency domain (circular: keeps loops seamless)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return S(np.fft.irfft(X * gain_fn(f), len(x)))


def band(lo: float | None = None, hi: float | None = None, order: float = 2.0):
    def g(f):
        out = np.ones_like(f)
        if lo:
            out *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
        if hi:
            out *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
        return out
    return g


def lp(x, hi, order=2.0):
    return fft_shape(x, band(None, hi, order))


def hp(x, lo, order=2.0):
    return fft_shape(x, band(lo, None, order))


def bp(x, lo, hi, order=2.0):
    return fft_shape(x, band(lo, hi, order))


def svf(x: np.ndarray, fc, q: float = 1.0, mode: str = "bp") -> np.ndarray:
    """State-variable filter with a time-varying cutoff (for sweeps)."""
    n = len(x)
    fcs = np.broadcast_to(np.asarray(fc, dtype=float), (n,))
    fk = 2 * np.sin(np.pi * np.clip(fcs, 20, SR / 6.5) / SR)
    damp = 1.0 / q
    low = bandv = 0.0
    out = np.empty(n)
    for i in range(n):
        low += fk[i] * bandv
        high = x[i] - low - damp * bandv
        bandv += fk[i] * high
        out[i] = bandv if mode == "bp" else (low if mode == "lp" else high)
    return S(out)


def noise(n: int, rng) -> np.ndarray:
    return S(rng.standard_normal(n))


def reverb(x: np.ndarray, decay: float, wet: float, rng, tone: float = 5000, loop: bool = False) -> np.ndarray:
    m = ns(decay * 3)
    ir = noise(m, rng) * np.exp(-tt(m) / decay)
    ir = lp(ir, tone)
    ir[: ns(0.012)] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    if loop:
        L = len(x)
        irp = np.zeros(L)
        k = min(L, m)
        irp[:k] = ir[:k]
        w = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(irp), L)
        return x + wet * w
    L = len(x) + m
    w = np.fft.irfft(np.fft.rfft(x, L) * np.fft.rfft(ir, L), L)
    y = np.concatenate([x, np.zeros(m)]) + wet * w
    # trim the silent tail
    nz = np.nonzero(np.abs(y) > 1e-4 * np.max(np.abs(y)))[0]
    return y[: nz[-1] + 1] if len(nz) else y


def partials(freq: float, n: int, ratios, amps, taus, wave_="sine") -> np.ndarray:
    out = np.zeros(n)
    for r, a, d in zip(ratios, amps, taus):
        out += a * osc(freq * r, n, wave_) * expdec(n, d, 0.001)
    return out


def midi(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


# ---------------------------------------------------------------- reusable instruments

def bell(freq: float, sec: float = 1.2, bright: float = 1.0) -> np.ndarray:
    n = ns(sec)
    return partials(freq, n, [1, 2.0, 2.76, 4.07, 5.4], [1, 0.45 * bright, 0.35 * bright, 0.15 * bright, 0.08 * bright],
                    [0.55 * sec, 0.3 * sec, 0.18 * sec, 0.1 * sec, 0.06 * sec])


def marimba(freq: float, sec: float = 0.6) -> np.ndarray:
    n = ns(sec)
    return partials(freq, n, [1, 3.9, 9.2], [1, 0.25, 0.06], [0.22, 0.05, 0.015])


def epiano(freq: float, sec: float) -> np.ndarray:
    n = ns(sec)
    t = tt(n)
    mod = np.sin(TAU * freq * 1.0 * t) * 1.4 * np.exp(-t / 0.25)
    car = np.sin(TAU * freq * t + mod)
    return car * expdec(n, sec * 0.45, 0.004) + 0.15 * np.sin(TAU * 2 * freq * t) * expdec(n, 0.3)


def pad(freqs, sec: float, rng, bright: float = 2500) -> np.ndarray:
    n = ns(sec)
    out = np.zeros(n)
    for f in freqs:
        for det in (-0.004, 0.0, 0.0045):
            out += osc(f * (1 + det), n, "saw", rng.random())
    out = lp(out, bright)
    return out * hann_env(n, 0.3)


def pluck(freq: float, sec: float = 0.4, rng=None) -> np.ndarray:
    """Karplus-Strong string."""
    n = ns(sec)
    p = max(2, int(SR / freq))
    rng = rng or np.random.default_rng(1)
    b = rng.uniform(-1, 1, p)
    out = np.empty(n)
    for i in range(n):
        v = b[i % p]
        out[i] = v
        b[i % p] = 0.996 * 0.5 * (v + b[(i + 1) % p])
    return out


def click(rng, center=3000, sec=0.012, q=3.0) -> np.ndarray:
    n = ns(sec)
    return svf(noise(n, rng), center, q) * expdec(n, sec / 4, 0.0003)


def thump(freq=90, sec=0.18, drop=0.6) -> np.ndarray:
    n = ns(sec)
    return osc(glide(freq, freq * drop, n), n) * expdec(n, sec / 3.5, 0.002)


def whoosh(rng, sec, f_start, f_end, q=1.4, peak_at=0.5) -> np.ndarray:
    n = ns(sec)
    return svf(noise(n, rng), glide(f_start, f_end, n), q) * hann_env(n, peak_at)


def crinkle(rng, sec, density=400, lo=2500, hi=9000, decay=0.004) -> np.ndarray:
    """Granular crackle: plastic bags, crunchy food."""
    n = ns(sec)
    out = np.zeros(n)
    count = int(density * sec)
    g = ns(0.012)
    grain_env = expdec(g, decay, 0.0002)
    for _ in range(count):
        s = rng.integers(0, max(1, n - g))
        out[s:s + g] += noise(g, rng) * grain_env * rng.uniform(0.2, 1.0)
    return bp(out, lo, hi)


# ---------------------------------------------------------------------- formant voices

VOWELS = {"a": (800, 1150, 2600), "e": (480, 1850, 2600), "i": (320, 2250, 3000),
          "o": (520, 880, 2500), "u": (350, 780, 2350)}
VOICE_BASE = {"grave": (98, 0.86), "media": (150, 1.0), "aguda": (225, 1.16), "jugador": (126, 0.95)}
SYLLABLES = {
    "habla": ["ba", "te", "ko", "mi", "lu", "sa"],
    "caricatura": ["pa", "ti", "mo", "be", "ku", "la"],
    "murmullo": ["mo", "nu", "ha", "lo", "mu", "ne"],
}


def voiced(f0: np.ndarray, F: np.ndarray, bw: tuple, rng, bright: float = 1.0, breath: float = 0.04) -> np.ndarray:
    """Additive formant synthesis: harmonics of f0 weighted by the formant curve F (n x 3)."""
    n = len(f0)
    jitter = 1 + 0.006 * lp(noise(n, rng), 40) / 0.15
    f0 = f0 * jitter
    out = np.zeros(n)
    kmax = int(5200 / np.min(f0))
    ph = np.cumsum(f0) / SR
    weights = (1.0, 0.55 * bright, 0.28 * bright)
    for k in range(1, kmax + 1):
        fk = k * f0
        g = np.zeros(n)
        for j in range(3):
            g += weights[j] / (1 + ((fk - F[:, j]) / (bw[j] * 0.5)) ** 2)
        g *= k ** -0.35
        g *= fk < 5200
        out += g * np.sin(TAU * k * ph)
    asp = noise(n, rng)
    asp = bp(asp, 300, 4000) * breath
    return out + asp


def consonant(c: str, rng, f0: float, fs: float) -> tuple[np.ndarray, str]:
    """Returns (noise part, onset kind) of a consonant."""
    if c == "s":
        n = ns(0.07)
        return hp(noise(n, rng), 4200 * fs) * hann_env(n, 0.6) * 0.35, "voiceless"
    if c == "t":
        n = ns(0.018)
        return bp(noise(n, rng), 2800 * fs, 6000) * expdec(n, 0.005) * 0.6, "voiceless"
    if c == "k":
        n = ns(0.025)
        return bp(noise(n, rng), 1400 * fs, 3200 * fs) * expdec(n, 0.007) * 0.6, "voiceless"
    if c == "p":
        n = ns(0.015)
        return lp(noise(n, rng), 1500) * expdec(n, 0.004) * 0.5, "voiceless"
    if c == "h":
        n = ns(0.05)
        return bp(noise(n, rng), 600, 3000) * hann_env(n, 0.7) * 0.18, "voiceless"
    return np.zeros(0), c  # b, m, n, l: voiced onsets


def syllable(text: str, voice: str, style: str, rng, f0_shift: float = 1.0) -> np.ndarray:
    base_f0, fs = VOICE_BASE[voice]
    c, v = text[0], text[1]
    if style == "habla":
        dur, curve, bright, breath = rng.uniform(0.15, 0.2), rng.uniform(-0.08, 0.1), 1.0, 0.035
    elif style == "caricatura":
        dur, curve, bright, breath = rng.uniform(0.075, 0.095), rng.uniform(-0.05, 0.05), 1.25, 0.02
        base_f0 *= 1.3
        fs *= 1.08
    else:
        dur, curve, bright, breath = rng.uniform(0.17, 0.22), rng.uniform(-0.06, 0.03), 0.55, 0.06
        base_f0 *= 0.95
    base_f0 *= f0_shift
    burst, onset = consonant(c, rng, base_f0, fs)
    n = ns(dur)
    f0 = glide(base_f0, base_f0 * (1 + curve), n)
    target = np.array(VOWELS[v]) * fs
    F = np.tile(target, (n, 1)).astype(float)
    trans = ns(0.035 if style != "caricatura" else 0.018)
    if onset in ("b", "m", "n", "l", "voiceless"):
        start = {"b": (250, 900, 2300), "m": (260, 1000, 2300), "n": (260, 1500, 2600),
                 "l": (360, 1300, 2700), "voiceless": tuple(target * np.array([0.8, 1.05, 1.0]))}[onset]
        start = np.array(start) * (fs if onset != "voiceless" else 1)
        k = min(trans, n)
        x = np.linspace(0, 1, k)[:, None]
        F[:k] = start + (target - start) * x
    bw = (80, 110, 170) if style != "murmullo" else (120, 160, 220)
    body = voiced(f0, F, bw, rng, bright, breath)
    env = np.ones(n)
    a, r = ns(0.012), ns(0.045 if style != "caricatura" else 0.025)
    env[:a] = np.linspace(0, 1, a)
    env[n - r:] *= np.linspace(1, 0, r)
    if onset in ("m", "n"):
        hum_n = ns(0.045)
        hum_f0 = np.full(hum_n, base_f0)
        hum = voiced(hum_f0, np.tile(np.array([260, 1200, 2400]) * fs, (hum_n, 1)), (60, 200, 300), rng, 0.2, 0.0)
        hum *= hann_env(hum_n, 0.7) * 0.45
        body = np.concatenate([hum, body * env])
    else:
        body = body * env
    if style == "murmullo":
        body = lp(body, 2200)
    out = np.concatenate([burst, np.zeros(ns(0.006)) if len(burst) else np.zeros(0), body]) if len(burst) else body
    return fade(out, 0.002, 0.01)


def voice_phrase(sylls: list[np.ndarray], rng, count: int = 12, gap: float = 0.03) -> np.ndarray:
    order = []
    while len(order) < count:
        i = int(rng.integers(0, len(sylls)))
        if not order or order[-1] != i:
            order.append(i)
    parts = []
    for j, i in enumerate(order):
        parts.append(sylls[i])
        g = gap * rng.uniform(0.6, 1.4)
        if j == 6:
            g = 0.22
        parts.append(np.zeros(ns(g)))
    return np.concatenate(parts)


# ------------------------------------------------------------------------- output

MANIFEST: list[dict] = []


def write(rel: str, x: np.ndarray, peak: float = 0.8) -> str:
    path = OUT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    y = norm(np.nan_to_num(x), peak)
    data = (np.clip(y, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    return rel


def item(group: str, id_: str, label: str, target: str, note: str, options: list[dict], ask: str = "") -> None:
    MANIFEST.append({"group": group, "id": id_, "label": label, "target": target, "note": note,
                     "ask": ask, "options": options})


def opt(key: str, desc: str, rel: str, x: np.ndarray, peak: float = 0.8, loop: bool = False, extra=None) -> dict:
    d = {"key": key, "desc": desc, "file": write(rel, x, peak), "loop": loop}
    if extra:
        d["extra"] = extra
    return d


# ---------------------------------------------------------------------------- voices

def build_voices() -> None:
    styles = {
        "habla": "Balbuceo natural: consonante + vocal con formantes de voz humana, sílabas de ~0,18 s.",
        "caricatura": "Balbuceo de caricatura: sílabas cortas (~0,08 s), más agudas y rápidas.",
        "murmullo": "Murmullo suave: m/n/h/l con vocales cerradas, filtrado y cálido, discreto.",
    }
    for voice in ("grave", "media", "aguda", "jugador"):
        options = []
        for style, desc in styles.items():
            rng = rng_for(f"voice/{voice}/{style}")
            sylls = []
            extra = []
            for i, text in enumerate(SYLLABLES[style]):
                s = syllable(text, voice, style, rng)
                sylls.append(s)
                extra.append(write(f"voices/{style}/{voice}_{i + 1}.wav", s, 0.75))
            phrase = voice_phrase(sylls, rng_for(f"phrase/{voice}/{style}"),
                                  16 if style == "caricatura" else 12, 0.012 if style == "caricatura" else 0.03)
            options.append(opt(style, desc + " Botón principal: una frase encadenada; abajo las 6 sílabas.",
                               f"voices/{style}/{voice}_frase.wav", phrase, 0.75, extra=extra))
        item("Voces", f"voice_{voice}", f"Voz {voice}", f"voices/{voice}_1..6.wav",
             "gibberish (suenan horribles)", options,
             "Elige el mismo estilo para las 4 voces para que suenen de la misma familia.")


# ------------------------------------------------------------------------- interface

def build_ui() -> None:
    r = rng_for("ui_click")
    a = click(r, 2200, 0.008, 2.5) * 0.9
    a2 = click(r, 1800, 0.008, 2.5) * 0.5
    x = buf(0.07)
    place(x, a, 0.0)
    place(x, a2, 0.045)
    place(x, lp(thump(400, 0.02, 0.8), 2000) * 0.25, 0)
    o1 = opt("raton", "Clic de ratón real: pulsar y soltar, apagado, sin agudos.", "ui/ui_click_a.wav", lp(x, 5000), 0.55)
    x = lp(click(r, 900, 0.03, 1.5), 3000) + 0.4 * thump(220, 0.03, 0.7)
    o2 = opt("tecla", "Tecla suave: un «toc» grave y corto, como una tecla de portátil.", "ui/ui_click_b.wav", x, 0.5)
    n = ns(0.025)
    x = osc(glide(520, 300, n), n) * expdec(n, 0.006, 0.0008)
    o3 = opt("pop", "Pop discreto: casi una burbuja, muy corto y bajito.", "ui/ui_click_c.wav", x, 0.45)
    item("Interfaz", "ui_click", "Clic de botón", "sfx/ui_click.wav",
         "Muy agudo; más acorde a la vida real, no tan fuerte.", [o1, o2, o3])

    r = rng_for("ui_error")
    x = buf(0.4)
    place(x, lp(osc(262, ns(0.13), "tri") * expdec(ns(0.13), 0.05), 1800), 0.0)
    place(x, lp(osc(220, ns(0.18), "tri") * expdec(ns(0.18), 0.07), 1800), 0.13)
    e1 = opt("doble", "Doble «bonk» grave y redondo, suave: «no se puede».", "ui/ui_error_a.wav", x, 0.55)
    x = buf(0.45)
    place(x, marimba(midi(67), 0.35), 0)
    place(x, marimba(midi(62), 0.4), 0.12)
    e2 = opt("marimba", "Dos notas de marimba descendentes, amables.", "ui/ui_error_b.wav", x, 0.55)
    n = ns(0.22)
    x = lp(osc(150, n, "square") * 0.5 + osc(151.5, n, "square") * 0.5, 700) * hann_env(n, 0.15)
    e3 = opt("zumbido", "Zumbido apagado y corto (tipo caja registradora que rechaza), sin aspereza.",
             "ui/ui_error_c.wav", x, 0.45)
    item("Interfaz", "ui_error", "Aviso de error", "sfx/ui_error.wav",
         "¿Dónde se usa? Muy basto. — Se usa al intentar comprar sin dinero suficiente (AudioDirector.play_purchase).",
         [e1, e2, e3])


# ----------------------------------------------------------------------------- avatar

def build_avatar() -> None:
    r = rng_for("sit")
    def cushion(sink: float, air: float, extra=None):
        x = buf(0.7)
        place(x, thump(75, 0.25, 0.7) * 0.9, 0.0)
        place(x, lp(noise(ns(0.45), r), 1400) * hann_env(ns(0.45), 0.15) * 0.35 * sink, 0.0)
        place(x, whoosh(r, 0.35, 700, 250, 0.8, 0.2) * 0.5 * air, 0.01)
        if extra is not None:
            place(x, extra, 0.05)
        return lp(x, 3500)
    o = [opt("cojin", "Cojín: golpe sordo + tela que se hunde + aire que sale.", "avatar/sit_a.wav", cushion(1.0, 1.0), 0.6),
         opt("sofa", "Sofá mullido: más hundimiento y tela, sin resortes.", "avatar/sit_b.wav",
             cushion(1.6, 0.6, crinkle(r, 0.4, 120, 800, 3000, 0.01) * 0.25), 0.6),
         opt("silla_oficina", "Silla de oficina acolchada: cojín + «psst» del pistón de gas.", "avatar/sit_c.wav",
             cushion(0.8, 0.8, hp(noise(ns(0.25), r), 3000) * hann_env(ns(0.25), 0.1) * 0.12), 0.6)]
    item("Avatar", "sit", "Sentarse", "sfx/sit.wav",
         "Sentarse en algo acolchado, no como una bisagra.", o)

    r = rng_for("door")
    def latch(at, x, pitch=1.0):
        place(x, click(r, 3200 * pitch, 0.015, 6) * 0.6, at)
        place(x, click(r, 2400 * pitch, 0.02, 6) * 0.5, at + 0.07)
    x = buf(0.9)
    latch(0.0, x)
    place(x, whoosh(r, 0.6, 300, 160, 0.9, 0.4) * 0.4, 0.1)
    d1 = opt("normal_a", "Puerta normal de madera: manija + pestillo + aire al abrir.", "doors/door_normal_a.wav", x, 0.6)
    x = buf(1.0)
    latch(0.0, x, 0.85)
    place(x, whoosh(r, 0.5, 260, 140, 0.9, 0.5) * 0.35, 0.12)
    place(x, lp(thump(110, 0.12, 0.8), 1500) * 0.4 + 0.3 * click(r, 1200, 0.03, 2), 0.75)
    d2 = opt("normal_b", "Puerta normal: abre y cierra con un golpe de madera suave.", "doors/door_normal_b.wav", x, 0.6)

    x = buf(1.2)
    for k, f in enumerate((1760, 2349)):
        n = ns(0.07)
        place(x, osc(f, n) * hann_env(n, 0.1) * 0.25, 0.0 + k * 0.1)
    place(x, lp(click(r, 900, 0.05, 2) + thump(140, 0.06, 0.9) * 0.6, 2500) * 0.8, 0.3)
    latch(0.38, x, 0.8)
    place(x, whoosh(r, 0.6, 250, 130, 0.9, 0.4) * 0.35, 0.45)
    h1 = opt("hotel", "Hotel: lector de tarjeta (bip-bip), cerradura pesada y apertura.", "doors/door_hotel_a.wav", x, 0.6)
    x = buf(1.0)
    place(x, lp(click(r, 700, 0.06, 1.5) + thump(120, 0.08, 0.9) * 0.7, 2000), 0.0)
    place(x, whoosh(r, 0.7, 240, 120, 0.8, 0.45) * 0.4, 0.12)
    h2 = opt("hotel_sin_tarjeta", "Hotel sin bip: manija gruesa metálica y puerta pesada.", "doors/door_hotel_b.wav", x, 0.6)

    x = buf(1.6)
    n = ns(1.3)
    motor = lp(osc(glide(90, 120, n), n, "saw"), 400) * hann_env(n, 0.5) * 0.18
    place(x, motor, 0.05)
    place(x, hp(noise(ns(0.35), r), 2500) * hann_env(ns(0.35), 0.1) * 0.2, 0.0)
    place(x, whoosh(r, 1.0, 400, 900, 0.8, 0.5) * 0.35, 0.2)
    a1 = opt("auto", "Automática de tienda (Ntronix, D2): «psst» neumático + motor + aire.", "doors/door_auto_a.wav", x, 0.55)
    x = x.copy()
    place(x, bell(midi(84), 0.9, 0.4) * 0.18, 0.0)
    place(x, bell(midi(79), 1.0, 0.4) * 0.18, 0.18)
    a2 = opt("auto_timbre", "Automática con timbre de bienvenida de dos notas.", "doors/door_auto_b.wav", x, 0.55)

    def slide(sec, rumble, glass_f, scale):
        x = buf(sec + 0.5)
        n = ns(sec)
        roll = lp(noise(n, r), 350) * hann_env(n, 0.3)
        ticks = (np.sin(TAU * 18 * tt(n)) > 0.97) * noise(n, r) * 0.3
        place(x, (roll + bp(ticks, 800, 3000)) * rumble, 0.0)
        for k, f in enumerate((glass_f, glass_f * 1.53, glass_f * 2.3)):
            place(x, osc(f, ns(0.25)) * expdec(ns(0.25), 0.05) * 0.12 * scale, sec - 0.05 + k * 0.01)
        place(x, lp(thump(150, 0.08, 0.8), 1500) * 0.3, sec - 0.05)
        return x
    s1 = opt("balcon", "Corrediza de vidrio (balcón): rodamiento del riel y vibración del vidrio al final.",
             "doors/door_slide_glass.wav", slide(1.0, 0.9, 2600, 1.0), 0.6)
    s2 = opt("ventana", "Ventana corrediza: más corta, liviana y aguda.", "doors/door_window.wav", slide(0.55, 0.6, 3400, 0.8), 0.55)
    item("Avatar", "door", "Puertas (varios tipos)", "sfx/door.wav (+ cues nuevos)",
         "Hay varias puertas: normal (este archivo), hotel manual, automáticas de Ntronix/D2, corredizas de vidrio y ventanas.",
         [d1, d2, h1, h2, a1, a2, s1, s2],
         "Elige UNA normal y marca en la nota cuáles de hotel/automática/corrediza/ventana quieres como cues nuevos.")


# ------------------------------------------------------------------------- aserrador

def saw_strokes(r, sec, strokes, rough=0.0) -> np.ndarray:
    n = ns(sec)
    t = tt(n)
    teeth = 0.55 + 0.45 * np.abs(np.sin(np.pi * 140 * t)) ** 3
    stroke_env = np.abs(np.sin(np.pi * strokes * t / sec)) ** 0.7
    center = 1600 + 900 * np.sin(np.pi * strokes * t / sec) + rough * 600 * np.sin(TAU * 23 * t)
    x = svf(noise(n, r), center, 1.6) * teeth * stroke_env
    return x * hann_env(n, 0.15)


def build_aserrador() -> None:
    r = rng_for("saw_cut")
    o = []
    for key, desc, freq, sec in (("campana", "Aserrado corto + campanita de acierto (aguda, clara).", midi(88), 1.2),
                                 ("campana_doble", "Aserrado + dos campanitas ascendentes.", midi(84), 1.3),
                                 ("tingle", "Aserrado + «ding» suave tipo triángulo.", midi(91), 1.4)):
        x = buf(0.45 + sec)
        place(x, saw_strokes(r, 0.42, 2) * 0.8, 0)
        if key == "campana_doble":
            place(x, bell(freq, sec * 0.6) * 0.35, 0.36)
            place(x, bell(freq * 1.335, sec) * 0.4, 0.48)
        elif key == "tingle":
            place(x, partials(freq, ns(sec), [1, 2.76, 5.4], [1, 0.3, 0.1], [0.5, 0.2, 0.08]) * 0.4, 0.38)
        else:
            place(x, bell(freq, sec) * 0.45, 0.38)
        o.append(opt(key, desc, f"aserrador/saw_cut_{key}.wav", x, 0.75))
    item("El Aserrador", "saw_cut", "Acierto: corte", "sfx/saw_cut.wav",
         "Al inicio bien que se escucha aserrar; al final una campana de acierto.", o)

    r = rng_for("saw_jam")
    def wang(f, sec=0.9, wob=7.0, depth=0.12):
        n = ns(sec)
        t = tt(n)
        fm = f * (1 + depth * np.sin(TAU * wob * t) * np.exp(-t / 0.5)) * glide(1.0, 0.85, n)
        y = osc(fm, n) + 0.5 * osc(fm * 2.01, n) + 0.25 * osc(fm * 3.02, n)
        return y * expdec(n, sec / 3, 0.003)
    o = []
    for key, desc, w in (("lamina", "Sierra que se traba (raspado irregular) + «wang» de lámina doblada.", wang(190)),
                         ("resorte", "Raspado torcido + «boing» metálico que vibra.", wang(150, 1.0, 11, 0.25)),
                         ("grave", "Atasque con golpe + «wauuun» grave y largo.", wang(110, 1.2, 5, 0.18))):
        x = buf(1.7)
        place(x, saw_strokes(r, 0.5, 1.5, rough=1.0) * 0.6, 0)
        place(x, click(r, 900, 0.05, 2) * 0.6 + 0, 0.48)
        place(x, w * 0.6, 0.5)
        o.append(opt(key, desc, f"aserrador/saw_jam_{key}.wav", x, 0.75))
    item("El Aserrador", "saw_jam", "Fallo: sierra trabada", "sfx/saw_jam.wav",
         "Debe sonar como cuando aserras mal y al final como un «wang».", o)

    o = []
    x = buf(1.4)
    for k, m in enumerate((72, 76, 79)):
        place(x, marimba(midi(m), 0.6) * 0.5, k * 0.11)
    place(x, marimba(midi(84), 0.9) * 0.4, 0.33)
    o.append(opt("marimba", "Arpegio corto de marimba (4 notas), cálido.", "aserrador/saw_victory_marimba.wav", x, 0.6))
    x = buf(1.8)
    place(x, bell(midi(84), 1.4, 0.5) * 0.4, 0)
    place(x, bell(midi(91), 1.5, 0.5) * 0.4, 0.16)
    o.append(opt("chime", "Dos campanas suaves, como un «listo» de oficina.", "aserrador/saw_victory_chime.wav",
                 reverb(x, 0.4, 0.25, rng_for("v2")), 0.6))
    x = buf(1.6)
    for k, m in enumerate((64, 67, 71, 74)):
        place(x, epiano(midi(m), 1.3) * 0.3, k * 0.05)
    o.append(opt("acorde", "Acorde de piano eléctrico rasgueado, discreto.", "aserrador/saw_victory_acorde.wav", x, 0.6))
    item("El Aserrador", "saw_victory", "Reunión ganada", "sfx/saw_victory.wav", "Opciones de victoria más discretas.", o)


# -------------------------------------------------------------------------- ambience

LOOP_SEC = 16.0


def keyboard_layer(r, n, rate, gain=1.0) -> np.ndarray:
    x = np.zeros(n)
    t = 0.0
    while t < n / SR:
        burst = r.integers(3, 14)
        for _ in range(burst):
            k = click(r, r.uniform(1500, 3500), 0.02, 2.5) * r.uniform(0.3, 1.0)
            place(x, k, t, gain, wrap=True)
            t += r.uniform(0.07, 0.18)
        t += r.exponential(1.0 / rate)
    return x


def office_bed(r, n, hum=0.15, hvac_cut=500) -> np.ndarray:
    return lp(noise(n, r), hvac_cut) * hum + 0.03 * np.sin(TAU * 120 * tt(n))


def murmur_layer(r, n, people=6) -> np.ndarray:
    x = np.zeros(n)
    voices = ["grave", "media", "aguda"]
    for p in range(people):
        v = voices[p % 3]
        t = r.uniform(0, n / SR)
        shift = r.uniform(0.9, 1.12)
        end = t + n / SR * r.uniform(0.3, 0.6)
        while t < end:
            s = syllable(str(r.choice(SYLLABLES["habla"])), v, "habla", r, shift)
            place(x, s, t, r.uniform(0.3, 0.7), wrap=True)
            t += len(s) / SR + r.uniform(0.0, 0.05) + (0.5 if r.random() < 0.1 else 0)
    return reverb(lp(x, 1800), 0.5, 0.7, r, 3000, loop=True)


def build_ambience() -> None:
    n = ns(LOOP_SEC)
    o = []
    for key, desc, rate, mouse in (("tranquila", "Oficina tranquila: teclados espaciados, clics de ratón, aire acondicionado.", 0.5, 0.5),
                                   ("activa", "Oficina activa: más teclados, impresora a lo lejos, sillas.", 1.2, 1.0),
                                   ("abierta", "Open space: teclados y ratones con reverberación de sala grande.", 0.9, 0.7)):
        r = rng_for(f"amb_office/{key}")
        x = office_bed(r, n)
        x += keyboard_layer(r, n, rate, 0.5)
        for _ in range(int(8 * mouse)):
            place(x, click(r, 2500, 0.01, 3) * 0.3, r.uniform(0, LOOP_SEC), wrap=True)
        if key == "activa":
            pr = lp(osc(80, ns(2.5), "saw"), 900) * (0.5 + 0.5 * (np.sin(TAU * 6 * tt(ns(2.5))) > 0)) * hann_env(ns(2.5), 0.2)
            place(x, pr * 0.08, 6.0, wrap=True)
            for _ in range(2):
                place(x, whoosh(r, 0.5, 900, 600, 4) * 0.05, r.uniform(0, LOOP_SEC), wrap=True)
        x = reverb(x, 0.6 if key == "abierta" else 0.3, 0.5 if key == "abierta" else 0.25, r, 4000, loop=True)
        o.append(opt(key, desc + " Sin voces.", f"ambience/amb_office_{key}.wav", x, 0.5, True))
    r = rng_for("murmur")
    o.append(opt("capa_voces", "Capa aparte de gente hablando (balbuceo lejano). Se activaría solo con más de 2 personas.",
                 "ambience/amb_office_voices.wav", murmur_layer(r, n), 0.4, True))
    item("Ambiente", "amb_office", "Oficina", "ambience/amb_office.wav (+ capa de voces nueva)",
         "Gente hablando solo cuando hay más de dos personas; teclados y sonidos de oficina.", o,
         "Elige una base sin voces; la capa de voces la conecto al número de empleados presentes.")

    o = []
    for key, desc in (("lobby", "Lobby corporativo: aire acondicionado grave, pasos en mármol, ascensor y teléfonos lejanos."),
                      ("piso_ejecutivo", "Piso ejecutivo: alfombra, teléfonos suaves, fotocopiadora, muy pulcro."),
                      ("torre", "Torre de vidrio: hum de edificio, ascensores, reverberación amplia.")):
        r = rng_for(f"amb_corp/{key}")
        x = lp(noise(n, r), 260) * 0.25 + 0.02 * np.sin(TAU * 60 * tt(n))
        if key == "lobby":
            t = 0.5
            while t < LOOP_SEC - 3:
                for k in range(r.integers(4, 9)):
                    place(x, click(r, 1800, 0.03, 4) * 0.35 + thump(160, 0.04) * 0.1, t + k * 0.55, wrap=True)
                t += r.uniform(4, 7)
            place(x, bell(midi(81), 1.4, 0.3) * 0.12, 9.0, wrap=True)
        if key in ("lobby", "piso_ejecutivo"):
            for at in (3.0, 12.5):
                for k in range(2):
                    rn = ns(0.35)
                    ring = osc(1250, rn) * (0.5 + 0.5 * np.sign(np.sin(TAU * 18 * tt(rn)))) * hann_env(rn, 0.1)
                    place(x, lp(ring, 2500) * 0.05, at + k * 0.5, wrap=True)
        if key == "piso_ejecutivo":
            cp = ns(3.0)
            copier = lp(noise(cp, r), 600) * (0.6 + 0.4 * np.sin(TAU * 1.3 * tt(cp))) * hann_env(cp, 0.3)
            place(x, copier * 0.12, 7.0, wrap=True)
            x += keyboard_layer(r, n, 0.3, 0.2)
        if key == "torre":
            for at in (2.0, 10.0):
                place(x, bell(midi(76), 1.6, 0.3) * 0.1, at, wrap=True)
                el = ns(2.5)
                place(x, lp(noise(el, r), 200) * hann_env(el, 0.5) * 0.25, at + 0.6, wrap=True)
        x = reverb(x, 1.2 if key != "piso_ejecutivo" else 0.4, 0.5, r, 3500, loop=True)
        o.append(opt(key, desc, f"ambience/amb_corporate_{key}.wav", x, 0.45, True))
    item("Ambiente", "amb_corporate", "Corporativo", "ambience/amb_corporate.wav",
         "Más a una empresa corporativa según el modelo.", o)


# ------------------------------------------------------------------------------ music

def drums(r, n, bpm, kick=0.5, hat=0.2, house=False) -> np.ndarray:
    x = np.zeros(n)
    beat = 60 / bpm
    beats = int(round(n / SR / beat))
    for b in range(beats):
        t = b * beat
        if house or b % 2 == 0:
            place(x, thump(110, 0.2, 0.45) * kick, t, wrap=True)
        for h in ((0.5,) if not house else (0.5,)):
            hh = hp(noise(ns(0.05), r), 7000) * expdec(ns(0.05), 0.012)
            place(x, hh * hat, t + h * beat, wrap=True)
        if b % 4 == 2 and not house:
            sn = bp(noise(ns(0.15), r), 1200, 6000) * expdec(ns(0.15), 0.04)
            place(x, sn * kick * 0.4, t, wrap=True)
    return x


def build_music() -> None:
    o = []
    chords = [(65, 69, 72, 76), (64, 67, 71, 74), (62, 65, 69, 72), (60, 64, 67, 71)]  # Fmaj7 Em7 Dm7 Cmaj7
    for key, desc, bpm in (("galeria", "Galería: pads cálidos + arpegio suave + pulso tranquilo (tech chill de centro comercial).", 96),
                           ("vitrina", "Vitrina: campanitas cristalinas y piano eléctrico, sin batería.", 84),
                           ("showroom", "Showroom: groove house muy suave y filtrado, moderno.", 112)):
        r = rng_for(f"ntronix/{key}")
        bar = 4 * 60 / bpm
        total = bar * 8
        n = ns(total)
        x = np.zeros(n)
        for i in range(8):
            ch = chords[i % 4]
            t0 = i * bar
            if key == "galeria":
                place(x, pad([midi(m) for m in ch], bar * 1.05, r, 1600) * 0.12, t0, wrap=True)
                for s in range(8):
                    m = ch[s % 4] + 12
                    place(x, lp(pluck(midi(m), 0.5, r), 3500) * 0.18, t0 + s * bar / 8, wrap=True)
                place(x, lp(osc(midi(ch[0] - 24), ns(bar), "tri"), 400) * hann_env(ns(bar), 0.05) * 0.25, t0, wrap=True)
            elif key == "vitrina":
                for m in ch:
                    place(x, epiano(midi(m), bar) * 0.12, t0, wrap=True)
                for s in range(4):
                    m = ch[(s * 3) % 4] + 24
                    place(x, bell(midi(m), 1.2, 0.3) * 0.08, t0 + s * bar / 4 + bar / 8, wrap=True)
            else:
                for s in range(4):
                    stab = sum(epiano(midi(m), 0.25) for m in ch)
                    place(x, stab * 0.07, t0 + s * bar / 4 + bar / 8, wrap=True)
                place(x, pad([midi(m) for m in ch], bar * 1.05, r, 1100) * 0.08, t0, wrap=True)
                for s in range(8):
                    place(x, lp(osc(midi(ch[0] - 24), ns(0.18), "saw"), 500) * expdec(ns(0.18), 0.08) * 0.3,
                          t0 + s * bar / 8 + bar / 16, wrap=True)
        if key == "galeria":
            x += drums(r, n, bpm, 0.35, 0.08)
        elif key == "showroom":
            x += drums(r, n, bpm, 0.3, 0.07, house=True)
        x = reverb(x, 0.9, 0.35, r, 6000, loop=True)
        o.append(opt(key, desc, f"music/mus_ntronix_{key}.wav", x, 0.6, True))
    item("Música de lugares", "mus_ntronix", "Ntronix", "music/mus_ntronix.wav",
         "Muy dura, parece de videojuego; música tecnológica de centro comercial, no tan intensa.", o,
         "Los de solo volumen (D2 −3 dB, Cierre −2 dB) los ajusto en gain_db sin opciones.")


# ---------------------------------------------------------------------- first person

def build_first_person() -> None:
    G = "Acciones en primera persona (R3)"
    r = rng_for("box_set")
    def wood(f, q=6, sec=0.12):
        n = ns(sec)
        body = partials(f, n, [1, 2.3, 3.9], [1, 0.4, 0.2], [0.03, 0.015, 0.008])
        return body + svf(noise(n, r), f * 4, q) * expdec(n, 0.004) * 0.3
    x = buf(0.2)
    place(x, wood(260), 0)
    o = [opt("tap", "Tap de madera seco, uno solo.", "fp/box_set_a.wav", x, 0.6)]
    x = buf(0.3)
    place(x, wood(240) * 0.6, 0)
    place(x, wood(250), 0.06)
    o.append(opt("doble", "Dos taps rápidos (apoya una esquina y luego toda la caja).", "fp/box_set_b.wav", x, 0.6))
    x = buf(0.3)
    place(x, wood(170, 3, 0.2) + thump(120, 0.1, 0.9) * 0.4, 0)
    o.append(opt("hueca", "Tap de caja de madera hueca, más grave.", "fp/box_set_c.wav", x, 0.6))
    item(G, "box_set", "Dejar la caja", "game/world/first_person/sounds/box_set.wav", "Sonido de madera como un tap.", o)

    r = rng_for("chips_crunch")
    def bite(dens, sec, low):
        x = crinkle(r, sec, dens, 1500, 8000, 0.003) * hann_env(ns(sec), 0.12)
        y = buf(sec + 0.05)
        place(y, x, 0)
        place(y, lp(thump(130, 0.06, 0.8), 800) * low, 0)
        return y
    o = [opt("mordisco", "Un mordisco crocante corto.", "fp/chips_crunch_a.wav", bite(900, 0.16, 0.3), 0.7)]
    x = buf(0.9)
    place(x, bite(900, 0.16, 0.3), 0)
    for k in range(3):
        place(x, bite(500, 0.1, 0.15) * 0.5, 0.28 + k * 0.2)
    o.append(opt("mordisco_masticar", "Mordisco + tres masticadas más suaves.", "fp/chips_crunch_b.wav", x, 0.7))
    o.append(opt("liviano", "Crocante liviano y agudo (papa delgada).", "fp/chips_crunch_c.wav", hp(bite(1400, 0.1, 0.0), 2500), 0.6))
    item(G, "chips_crunch", "Masticar papas", "game/world/first_person/sounds/chips_crunch.wav",
         "Un mordisco a una papa crocante, no un tambor.", o)

    r = rng_for("chips_open")
    x = buf(0.6)
    rip = svf(noise(ns(0.35), r), glide(900, 3000, ns(0.35)), 1.2) * (0.5 + 0.5 * np.abs(np.sin(TAU * 60 * tt(ns(0.35)))))
    place(x, rip * hann_env(ns(0.35), 0.3) * 0.7, 0.05)
    place(x, crinkle(r, 0.5, 250, 2500, 9000) * 0.5, 0)
    o = [opt("rasgar", "Rasgar la bolsa: desgarro de plástico + crujido.", "fp/chips_open_a.wav", x, 0.7)]
    x = buf(0.6)
    place(x, crinkle(r, 0.15, 400, 2000, 8000) * 0.5, 0)
    place(x, lp(thump(180, 0.08, 0.5), 1500) * 0.8 + hp(noise(ns(0.06), r), 1000) * expdec(ns(0.06), 0.01) * 0.6, 0.18)
    place(x, crinkle(r, 0.3, 200, 2500, 9000) * 0.4, 0.22)
    o.append(opt("pop", "Abrir de un tirón: crujido + «pop» del aire.", "fp/chips_open_b.wav", x, 0.7))
    x = crinkle(r, 0.8, 300, 2000, 9000) * hann_env(ns(0.8), 0.4)
    o.append(opt("arrugar", "Solo plástico arrugándose al abrir con cuidado.", "fp/chips_open_c.wav", x, 0.6))
    item(G, "chips_open", "Abrir el paquete de papas", "game/world/first_person/sounds/chips_open.wav", "Más opciones.", o)

    r = rng_for("hands")
    o = [opt("tela", "Roce de manga de tela, suave.", "fp/hands_swish_a.wav", lp(whoosh(r, 0.3, 500, 1500, 1.0, 0.5), 4000), 0.5),
         opt("aire", "Movimiento rápido de aire, corto.", "fp/hands_swish_b.wav", whoosh(r, 0.18, 1200, 600, 1.4, 0.35), 0.5)]
    x = buf(0.5)
    place(x, whoosh(r, 0.2, 600, 1400, 1.0) * 0.6, 0)
    place(x, whoosh(r, 0.2, 700, 1200, 1.0) * 0.4, 0.22)
    o.append(opt("doble", "Dos roces cortos (manos que se acomodan).", "fp/hands_swish_c.wav", lp(x, 4000), 0.5))
    item(G, "hands_swish", "Movimiento de manos", "game/world/first_person/sounds/hands_swish.wav", "Más opciones.", o)

    r = rng_for("sip")
    def slurp(sec, count, f0):
        x = buf(sec)
        for _ in range(count):
            bn = ns(0.03)
            bubble = osc(glide(f0 * r.uniform(0.8, 1.3), f0 * 2.5, bn), bn) * expdec(bn, 0.01)
            place(x, bubble * r.uniform(0.2, 0.6), r.uniform(0.02, sec - 0.05))
        place(x, bp(noise(len(x), r), 800, 3500) * hann_env(len(x), 0.4) * 0.12, 0)
        return x
    o = [opt("sorbo", "Sorbo: líquido que entra a la boca con burbujitas.", "fp/speedmin_sip_a.wav", slurp(0.45, 14, 500), 0.6),
         opt("sorbo_largo", "Sorbo más largo y lleno.", "fp/speedmin_sip_b.wav", slurp(0.8, 26, 420), 0.6),
         opt("sorbo_lata", "Sorbo desde lata (más aire y metálico).", "fp/speedmin_sip_c.wav",
             slurp(0.5, 12, 650) + np.pad(bp(noise(ns(0.3), r), 2500, 6000) * hann_env(ns(0.3), 0.2) * 0.1, (0, ns(0.2))), 0.6)]
    item(G, "speedmin_sip", "Sorbo de Speedmin", "game/world/first_person/sounds/speedmin_sip.wav", "Más opciones.", o)

    r = rng_for("swallow")
    def gulp(f, sec=0.25):
        n = ns(sec)
        y = lp(osc(glide(f, f * 0.5, n), n, "tri"), 600) * hann_env(n, 0.3)
        return y + lp(noise(n, r), 400) * hann_env(n, 0.4) * 0.3
    x = buf(0.4)
    place(x, gulp(220), 0)
    o = [opt("trago", "Un trago («gulp») grave.", "fp/speedmin_swallow_a.wav", x, 0.6)]
    x = buf(0.7)
    place(x, gulp(240), 0)
    place(x, gulp(200) * 0.8, 0.3)
    o.append(opt("dos_tragos", "Dos tragos seguidos.", "fp/speedmin_swallow_b.wav", x, 0.6))
    x = buf(0.6)
    place(x, gulp(220), 0)
    place(x, bp(noise(ns(0.25), r), 300, 2500) * hann_env(ns(0.25), 0.1) * 0.4, 0.28)
    o.append(opt("trago_ah", "Trago + exhalación de satisfacción («ahh» de aire).", "fp/speedmin_swallow_c.wav", x, 0.6))
    item(G, "speedmin_swallow", "Tragar Speedmin", "game/world/first_person/sounds/speedmin_swallow.wav",
         "¿Diferencia con el sorbo? El sorbo es el líquido entrando a la boca; tragar es el «gulp» de la garganta justo después.", o)

    r = rng_for("toss_can")
    def tink(at, x, g=1.0):
        place(x, partials(r.uniform(1800, 2200), ns(0.3), [1, 2.4, 3.9, 5.1], [1, 0.6, 0.4, 0.2], [0.08, 0.05, 0.03, 0.02]) * g, at)
    x = buf(0.9)
    tink(0.0, x)
    tink(0.18, x, 0.5)
    tink(0.3, x, 0.3)
    place(x, bp(noise(ns(0.3), r), 1500, 5000) * hann_env(ns(0.3), 0.1) * 0.15, 0.32)
    o = [opt("caneca", "Lata vacía cae en la caneca: «tin» metálico y rebotes.", "fp/speedmin_toss_a.wav", x, 0.6)]
    x = buf(0.5)
    tink(0.0, x, 0.6)
    place(x, lp(thump(140, 0.08, 0.8), 1500) * 0.5 + crinkle(r, 0.2, 200, 1500, 6000) * 0.3, 0.0)
    o.append(opt("bolsa_basura", "Lata cae sobre bolsa de basura (más apagado).", "fp/speedmin_toss_b.wav", x, 0.6))
    item(G, "speedmin_toss", "Botar la lata de Speedmin (nuevo)", "nuevo: game/world/first_person/sounds/speedmin_toss.wav",
         "Faltaba el de botar.", o)

    r = rng_for("toss_chips")
    x = buf(0.6)
    place(x, crinkle(r, 0.35, 350, 2000, 9000) * hann_env(ns(0.35), 0.3) * 0.6, 0)
    place(x, lp(thump(150, 0.08, 0.8), 1200) * 0.4, 0.3)
    o = [opt("bolsa", "Bolsa de papas arrugada cae a la caneca.", "fp/chips_toss_a.wav", x, 0.6)]
    x = buf(0.6)
    place(x, crinkle(r, 0.25, 500, 2000, 9000) * 0.6, 0)
    place(x, whoosh(r, 0.2, 800, 400, 1.0) * 0.3, 0.05)
    o.append(opt("arrugar_tirar", "Arrugar la bolsa y tirarla (crujido + aire).", "fp/chips_toss_b.wav", x, 0.6))
    item(G, "chips_toss", "Botar la bolsa de papas (nuevo)", "nuevo: game/world/first_person/sounds/chips_toss.wav",
         "Faltaba el de botar las papas.", o)

    r = rng_for("vape_draw")
    def inhale(sec, f0, f1, crackle):
        n = ns(sec)
        x = svf(noise(n, r), glide(f0, f1, n), 2.2) * hann_env(n, 0.75)
        x = hp(x, 500)
        if crackle:
            x += crinkle(r, sec, 60, 3000, 8000, 0.002) * hann_env(n, 0.6) * crackle
        return x
    o = [opt("inhalar", "Inhalación limpia por boquilla (aire que entra, sube de tono).", "fp/vape_draw_a.wav", inhale(1.1, 900, 1800, 0), 0.55),
         opt("inhalar_coil", "Inhalación + chisporroteo suave de la resistencia.", "fp/vape_draw_b.wav", inhale(1.2, 1000, 1900, 0.4), 0.55),
         opt("corta", "Calada corta.", "fp/vape_draw_c.wav", inhale(0.6, 1100, 2000, 0.2), 0.55)]
    item(G, "vape_draw", "Calada del vaper", "game/world/first_person/sounds/vape_draw.wav",
         "Que suene como inhalar, no como barrer.", o)

    r = rng_for("vape_exhale")
    def exhale(sec, f0, f1, q):
        n = ns(sec)
        return hp(svf(noise(n, r), glide(f0, f1, n), q) * hann_env(n, 0.15), 450)
    o = [opt("viento", "Exhalar tipo viento, sin graves.", "fp/vape_exhale_a.wav", exhale(1.4, 1800, 900, 0.9), 0.55),
         opt("soplido", "Soplido más concentrado y largo.", "fp/vape_exhale_b.wav", exhale(1.8, 2200, 1200, 1.6), 0.55),
         opt("suave", "Exhalación suave y corta.", "fp/vape_exhale_c.wav", exhale(1.0, 1500, 800, 0.8), 0.5)]
    item(G, "vape_exhale", "Exhalar el vaper", "game/world/first_person/sounds/vape_exhale.wav", "Mucho bass; más tipo viento.", o)


# --------------------------------------------------------------- Waste Station boot

def build_boot() -> None:
    o = []
    for key, desc, root, sec in (
            ("aire", "Soplo de aire que sube + acorde brillante que se abre y se desvanece (estilo consola moderna).", 64, 3.2),
            ("cristal", "Más cristalino: destellos agudos sobre un acorde amplio.", 69, 3.0),
            ("calido", "Más cálido y grave, muy envolvente.", 57, 3.6)):
        r = rng_for(f"boot/{key}")
        n = ns(sec)
        x = np.zeros(n)
        place(x, whoosh(r, 1.4, 300, 2600, 0.9, 0.75) * 0.25, 0.0)
        chord = [root, root + 7, root + 12, root + 16, root + 19, root + 24]
        sw = ns(sec - 0.6)
        for m in chord:
            f = midi(m)
            y = sum(osc(f * (1 + d), sw, "sine", r.random()) for d in (-0.003, 0, 0.0035))
            y = y * hann_env(sw, 0.35)
            place(x, y * 0.06, 0.6)
        for k in range(10 if key != "calido" else 5):
            m = chord[int(r.integers(2, len(chord)))] + 12
            place(x, bell(midi(m), 1.0, 0.4) * 0.04, 0.9 + r.uniform(0, 1.2))
        x = reverb(x, 1.4, 0.6, r, 7000)
        o.append(opt(key, desc, f"waste_station/boot_{key}.wav", fade(x, 0.01, 0.4), 0.7))
    item("Waste Station", "ws_boot", "Encender la consola (nuevo)", "nuevo: hud/arcade/sounds/ws_boot.wav", "Faltaba un sonido al iniciar el Waste Station, parecido al de una consola moderna.", o,
         "Lo hice original (aire + acorde que se abre + destellos); copiar el sonido exacto de una consola real infringe derechos.")


# ----------------------------------------------------------------- minigame banks

def blip(f0, f1, sec, wave_="square", tau=None, lowp=6000):
    n = ns(sec)
    y = osc(glide(f0, f1, n), n, wave_) * expdec(n, tau or sec / 3, 0.001)
    return lp(y, lowp)


def jingle(notes, step, wave_="square", sec=0.25, lowp=5000, gain=1.0):
    x = buf(step * len(notes) + sec)
    for k, m in enumerate(notes):
        place(x, blip(midi(m), midi(m), sec, wave_, sec / 2.5, lowp) * gain, k * step)
    return x


def build_minigames() -> None:
    G = "Bancos de minijuegos"
    r = rng_for("mg")
    banks = {
        ("taco", "Taco Express (runner)"): [
            ("salto", "Salto", [("pop", blip(300, 900, 0.18, "tri")), ("resorte", blip(200, 700, 0.25, "square", lowp=2500))]),
            ("deslizar", "Deslizarse", [("roce", whoosh(r, 0.35, 1500, 500, 1.0, 0.2)), ("zip", blip(900, 250, 0.2, "tri"))]),
            ("carril", "Cambiar de carril", [("swish", whoosh(r, 0.15, 800, 1600, 1.4, 0.4)), ("tic", blip(700, 500, 0.06, "tri"))]),
            ("moneda", "Recoger taco/moneda", [("ding", jingle([84, 91], 0.06, "square", 0.15, 4000)), ("crujiente", jingle([79, 86], 0.05, "tri", 0.18))]),
            ("choque", "Chocar", [("golpe", lp(noise(ns(0.3), r), 1200) * expdec(ns(0.3), 0.07) + thump(90, 0.3) * 0.8), ("cartoon", blip(500, 80, 0.45, "square", lowp=2000))]),
            ("fin", "Fin de partida", [("baja", jingle([67, 63, 60], 0.18, "tri", 0.35)), ("trombon", jingle([65, 64, 63, 58], 0.22, "saw", 0.4, 1500))]),
        ],
        ("pulso", "Pulso Verde (arena)"): [
            ("corte", "Cortar", [("filo", whoosh(r, 0.16, 2500, 900, 2.0, 0.3)), ("tajo", hp(whoosh(r, 0.2, 3500, 1200, 3.0, 0.25), 800))]),
            ("impacto", "Golpear enemigo", [("seco", click(r, 1200, 0.08, 1.5) + thump(150, 0.1) * 0.6), ("vegetal", crinkle(r, 0.12, 900, 800, 4000) + thump(120, 0.08) * 0.5)]),
            ("impulso", "Impulso (dash)", [("viento", whoosh(r, 0.3, 400, 2000, 1.2, 0.3)), ("pulso", blip(150, 600, 0.3, "sine", 0.15) + whoosh(r, 0.3, 600, 1800, 1.0) * 0.3)]),
            ("reliquia", "Pisar la reliquia", [("brillo", jingle([76, 83, 88], 0.07, "sine", 0.6, 8000)), ("orbe", bell(midi(81), 1.0) * 0.8)]),
            ("dano", "Recibir daño", [("golpe", thump(200, 0.2, 0.4) + click(r, 800, 0.05, 1.0) * 0.5), ("zumbido", blip(240, 120, 0.25, "saw", lowp=1500))]),
            ("ronda", "Ronda superada", [("verde", jingle([67, 71, 74, 79], 0.09, "tri", 0.4)), ("marimba", sum_place([(marimba(midi(m)), k * 0.1) for k, m in enumerate((72, 76, 79, 84))]))]),
        ],
        ("orbita", "Órbita Neón (plataformas)"): [
            ("salto", "Salto", [("neon", blip(400, 1200, 0.15, "pulse", lowp=5000)), ("suave", blip(500, 1100, 0.15, "sine", 0.08))]),
            ("doble", "Doble salto", [("neon", blip(800, 1800, 0.15, "pulse", lowp=6000)), ("chispa", jingle([84, 96], 0.04, "sine", 0.15, 8000))]),
            ("dash", "Dash", [("laser", blip(1500, 300, 0.2, "saw", lowp=4000)), ("aire", whoosh(r, 0.22, 600, 3000, 1.5, 0.2)), ("neon_v2", sum_place([(hp(whoosh(rng_for("orbita_dash_v2"), 0.24, 700, 4200, 1.8, 0.25), 400), 0.0), (blip(2200, 700, 0.16, "sine", 0.05) * 0.5, 0.0), (bell(midi(96), 0.3, 0.3) * 0.12, 0.05)]))]),
            ("recoger", "Recoger estrella", [("arpegio", jingle([88, 92, 95], 0.04, "pulse", 0.12, 6000)), ("cristal", bell(midi(93), 0.6) * 0.8)]),
            ("dano", "Caer / daño", [("bajada", blip(900, 150, 0.4, "pulse", lowp=3000)), ("glitch", blip(300, 280, 0.25, "square", 0.2) * (np.sign(np.sin(TAU * 30 * tt(ns(0.25)))) + 1) / 2)]),
            ("nivel", "Nivel superado", [("synth", jingle([72, 76, 79, 84, 88], 0.08, "pulse", 0.3, 5000)), ("pad", jingle([79, 84, 88], 0.12, "sine", 0.8, 8000))]),
        ],
        ("niebla", "Paso de Niebla (aventura)"): [
            ("paso", "Paso en la niebla", [("tierra", lp(noise(ns(0.12), r), 900) * expdec(ns(0.12), 0.03)), ("hojas", crinkle(r, 0.15, 300, 1000, 5000) * hann_env(ns(0.15), 0.2))]),
            ("linterna", "Encender linterna", [("click", click(r, 2500, 0.02, 4) + blip(200, 200, 0.4, "sine", 0.2) * 0.2), ("brillo", jingle([69, 76], 0.08, "sine", 0.8, 6000))]),
            ("hallazgo", "Encontrar objeto", [("campana", bell(midi(76), 1.2) * 0.7), ("misterio", jingle([69, 72, 76, 81], 0.12, "sine", 0.9, 4000))]),
            ("dano", "Susto / daño", [("grave", blip(110, 70, 0.6, "saw", 0.25, 600)), ("soplo", whoosh(r, 0.5, 2500, 300, 1.2, 0.1))]),
            ("salida", "Salir de la niebla", [("calma", jingle([64, 69, 71, 76], 0.2, "sine", 1.2, 5000)), ("campanas", sum_place([(bell(midi(m), 1.4) * 0.5, k * 0.18) for k, m in enumerate((76, 81, 88))]))]),
        ],
        ("infernal", "Infernal Resources (FPS)"): [
            ("disparo", "Disparar", [("grapadora", click(r, 1500, 0.04, 1.2) * 1.2 + thump(180, 0.12, 0.4)), ("blaster", blip(1400, 200, 0.18, "saw", lowp=3500) + lp(noise(ns(0.1), r), 3000) * expdec(ns(0.1), 0.02) * 0.6)]),
            ("recargar", "Recargar / cambiar arma", [("clac", sum_place([(click(r, 2000, 0.03, 5), 0.0), (click(r, 1400, 0.03, 5), 0.15)])), ("cajon", sum_place([(click(r, 900, 0.05, 2), 0.0), (whoosh(r, 0.2, 400, 900, 1.0) * 0.5, 0.05), (click(r, 1100, 0.05, 2), 0.25)]))]),
            ("usar", "Usar (clic derecho)", [("beep", blip(1000, 1000, 0.1, "square", lowp=3000)), ("tarjeta", jingle([88, 93], 0.06, "sine", 0.1, 6000))]),
            ("enemigo", "Impactar enemigo", [("papel", crinkle(r, 0.15, 800, 1500, 6000) + thump(140, 0.08) * 0.5), ("golpe", thump(220, 0.12, 0.5) + click(r, 900, 0.04, 1.5) * 0.6)]),
            ("dano", "Recibir daño", [("grave", thump(80, 0.35, 0.6) + lp(noise(ns(0.2), r), 600) * expdec(ns(0.2), 0.05) * 0.4), ("alarma", jingle([60, 59], 0.1, "square", 0.15, 1500))]),
            ("recoger", "Recoger café/munición", [("taza", partials(1700, ns(0.4), [1, 2.7, 4.1], [1, 0.4, 0.2], [0.12, 0.06, 0.03])), ("power", blip(300, 1200, 0.3, "tri"))]),
            ("piso", "Piso superado", [("fanfarria", jingle([60, 64, 67, 72], 0.1, "saw", 0.35, 2500)), ("ascensor", bell(midi(81), 1.2) * 0.5 + np.pad(bell(midi(77), 1.2) * 0.5, (ns(0.25), 0))[:ns(1.2)])]),
        ],
    }
    for (gid, gname), sounds in banks.items():
        for sid, label, variants in sounds:
            options = [opt(k, f"{gname}: {label.lower()} — variante «{k}».", f"minigames/{gid}/{sid}_{k}.wav", fade(x, 0.001, 0.03), 0.7)
                       for k, x in variants]
            item(G + " · " + gname, f"mg_{gid}_{sid}", label, f"nuevo: hud/arcade/sounds/{gid}/{sid}.wav", "", options)


def sum_place(parts) -> np.ndarray:
    length = max(at + len(x) / SR for x, at in parts) + 0.01
    out = buf(length)
    for x, at in parts:
        place(out, x, at)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").write_text("")
    (OUT / ".gitignore").write_text("*\n!.gitignore\n!.gdignore\n!index.html\n")
    build_voices()
    build_ui()
    build_avatar()
    build_aserrador()
    build_ambience()
    build_music()
    build_first_person()
    build_boot()
    build_minigames()
    (OUT / "manifest.js").write_text("window.SOUND_OPTIONS = " + json.dumps(MANIFEST, ensure_ascii=False, indent=1) + ";\n",
                                     encoding="utf-8")
    total = sum(len(i["options"]) for i in MANIFEST)
    print(f"{len(MANIFEST)} sonidos, {total} opciones en {OUT}")


if __name__ == "__main__":
    main()
