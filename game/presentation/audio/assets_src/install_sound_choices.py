#!/usr/bin/env python3
"""Installs the sounds chosen in the two picker rounds (eleccion_sonidos.md and
eleccion_sonidos_cc.md) into the game, cut to the part that matters.

Sources: options/<...>.wav (round 1, synthesized by make_sound_options.py) and
options/cc/<slot>/<n>_*.wav (round 2, CC0 recordings converted by import_cc_options.py).
Each entry: (source, destination, start s, end s, mode). Modes:
  cut   - keep [start, end) with short fades
  loop  - keep [start, end) and cross-fade the tail into the head so it loops seamlessly
  rawloop - the whole file, already seamless (round-1 music), marked as a loop
  hold  - stretch a sustained sound to `end` seconds by cross-fading its middle (a longer
          vape draw that is the same draw)
Output: 16-bit mono PCM WAV at 22 050 Hz. Files under game/world/ belong to R3: they go
to --r3-dir (outside the repo) for R3 to review, never into game/world/.

    python game/presentation/audio/assets_src/install_sound_choices.py --r3-dir <folder>
Needs numpy (development tool).
"""
from __future__ import annotations

import argparse
import struct
import wave
from pathlib import Path

import numpy as np

SR = 22050
HERE = Path(__file__).resolve().parent
OPT = HERE / "options"
CC = OPT / "cc"
CC2 = OPT / "cc2"
GAME = HERE.parents[2]  # game/
AUDIO = GAME / "presentation" / "audio" / "assets"
ARCADE = GAME / "presentation" / "hud" / "arcade" / "sounds"


def cc(slot: str, n: int, base: Path = CC) -> Path:
    return next((base / slot).glob(f"{n}_*.wav"))


# (source, destination, start, end, mode, peak)
PRESENTATION = [
    # Interface, El Aserrador, Ntronix (round 1, synthesized)
    (OPT / "ui/ui_click_c.wav", AUDIO / "sfx/ui_click.wav", 0, None, "cut", 0.45),
    (OPT / "ui/ui_error_a.wav", AUDIO / "sfx/ui_error.wav", 0, None, "cut", 0.55),
    (OPT / "aserrador/saw_cut_campana_doble.wav", AUDIO / "sfx/saw_cut.wav", 0, None, "cut", 0.75),
    (OPT / "aserrador/saw_jam_resorte.wav", AUDIO / "sfx/saw_jam.wav", 0, None, "cut", 0.75),
    (OPT / "aserrador/saw_victory_acorde.wav", AUDIO / "sfx/saw_victory.wav", 0, None, "cut", 0.6),
    (OPT / "music/mus_ntronix_showroom.wav", AUDIO / "music/mus_ntronix.wav", 0, None, "rawloop", 0.6),
    # Doors (round 2, CC0): the open-close recordings are split in two
    (cc("door_normal_open", 1), AUDIO / "sfx/door.wav", 0.0, 0.8, "cut", 0.8),
    (cc("door_normal_open", 1), AUDIO / "sfx/door_close.wav", 1.85, 2.6, "cut", 0.8),
    (cc("door_hotel_close", 1), AUDIO / "sfx/door_hotel_close.wav", 2.1, 3.4, "cut", 0.8),
    (cc("door_auto_open", 3), AUDIO / "sfx/door_auto_open.wav", 0.0, 2.25, "cut", 0.7),
    (cc("door_auto_close", 2), AUDIO / "sfx/door_auto_close.wav", 0.0, 2.4, "cut", 0.6),
    (cc("door_glass_slide_open", 2), AUDIO / "sfx/door_glass_open.wav", 0.0, 2.2, "cut", 0.75),
    (cc("door_glass_slide_close", 1), AUDIO / "sfx/door_glass_close.wav", 0.0, 2.4, "cut", 0.7),
    (cc("window_slide_open", 1), AUDIO / "sfx/window_open.wav", 0.0, 1.6, "cut", 0.7),
    (cc("window_slide_close", 3), AUDIO / "sfx/window_close.wav", 1.35, 2.7, "cut", 0.7),
    # Office ambience: quiet room tone (base) and the active layer with typing
    (cc("office_quiet_loop", 1), AUDIO / "ambience/amb_office.wav", 0.0, 18.0, "loop", 0.5),
    (cc("office_active_loop", 1), AUDIO / "ambience/amb_office_active.wav", 0.0, 18.0, "loop", 0.5),
    # Waste Station minigame banks
    (OPT / "minigames/taco/salto_pop.wav", ARCADE / "taco/jump.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/taco/deslizar_zip.wav", ARCADE / "taco/slide.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/taco/moneda_crujiente.wav", ARCADE / "taco/coin.wav", 0, None, "cut", 0.7),
    (cc("taco_lane_change", 3), ARCADE / "taco/lane.wav", 0, None, "cut", 0.7),
    (cc("taco_crash_shield", 3), ARCADE / "taco/crash_shield.wav", 0.0, 0.45, "cut", 0.8),
    (cc("taco_crash_lose", 1), ARCADE / "taco/crash.wav", 0, None, "cut", 0.8),
    (cc("taco_game_over", 3), ARCADE / "taco/game_over.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/pulso/corte_tajo.wav", ARCADE / "pulso/slash.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/pulso/impacto_seco.wav", ARCADE / "pulso/hit.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/pulso/impulso_viento.wav", ARCADE / "pulso/dash.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/pulso/reliquia_orbe.wav", ARCADE / "pulso/relic.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/pulso/ronda_verde.wav", ARCADE / "pulso/clear.wav", 0, None, "cut", 0.7),
    (cc("pulso_damage", 3), ARCADE / "pulso/hurt.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/orbita/salto_suave.wav", ARCADE / "orbita/jump.wav", 0, None, "cut", 0.7),
    (cc("orbita_double_jump", 5), ARCADE / "orbita/double_jump.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/orbita/recoger_cristal.wav", ARCADE / "orbita/collect.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/orbita/dano_bajada.wav", ARCADE / "orbita/hurt.wav", 0, None, "cut", 0.7),
    (cc("orbita_level_clear", 1), ARCADE / "orbita/clear.wav", 0.0, 2.9, "cut", 0.7),
    (OPT / "minigames/niebla/paso_hojas.wav", ARCADE / "niebla/step.wav", 0, None, "cut", 0.6),
    (OPT / "minigames/niebla/linterna_brillo.wav", ARCADE / "niebla/lantern.wav", 0, None, "cut", 0.6),
    (OPT / "minigames/niebla/hallazgo_misterio.wav", ARCADE / "niebla/found.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/niebla/salida_calma.wav", ARCADE / "niebla/clear.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/infernal/disparo_blaster.wav", ARCADE / "infernal/shoot.wav", 0, None, "cut", 0.7),
    (cc("infernal_reload", 3), ARCADE / "infernal/reload.wav", 0, None, "cut", 0.7),
    (cc("infernal_use", 1), ARCADE / "infernal/use.wav", 0, None, "cut", 0.6),
    (cc("infernal_enemy_hit", 1), ARCADE / "infernal/enemy_hit.wav", 0.0, 0.45, "cut", 0.75),
    (cc("infernal_damage", 1), ARCADE / "infernal/hurt.wav", 0.0, 0.7, "cut", 0.7),
    (cc("infernal_pickup", 2), ARCADE / "infernal/pickup.wav", 0.0, 0.95, "cut", 0.7),
    (cc("infernal_floor_clear", 1), ARCADE / "infernal/clear.wav", 0, None, "cut", 0.7),
    # Round 3 (cc2): sit and stand split from one take; hotel door: only the opening
    (cc("sit_sofa", 3, CC2), AUDIO / "sfx/sit.wav", 0.0, 0.75, "cut", 0.8),
    (cc("sit_sofa", 3, CC2), AUDIO / "sfx/stand.wav", 2.1, 2.85, "cut", 0.8),
    (cc("door_hotel_open", 5, CC2), AUDIO / "sfx/door_hotel_open.wav", 0.0, 0.75, "cut", 0.8),
    (CC2 / "console_boot/gen_b.wav", ARCADE / "ws_boot.wav", 0, None, "cut", 0.7),
    (cc("niebla_damage", 1, CC2), ARCADE / "niebla/hurt.wav", 0, None, "cut", 0.7),
    (OPT / "minigames/orbita/dash_neon_v2.wav", ARCADE / "orbita/dash.wav", 0, None, "cut", 0.7),
]

# game/world/first_person/sounds/ (R3): staged outside the repo
R3 = [
    (OPT / "fp/box_set_c.wav", "box_set.wav", 0, None, "cut", 0.6),
    (OPT / "fp/chips_crunch_b.wav", "chips_crunch.wav", 0, None, "cut", 0.7),
    (OPT / "fp/chips_open_a.wav", "chips_open.wav", 0, None, "cut", 0.7),
    (OPT / "fp/hands_swish_b.wav", "hands_swish.wav", 0, None, "cut", 0.5),
    (cc("speedmin_sip_short", 3), "speedmin_sip.wav", 1.0, 2.75, "cut", 0.7),
    (cc("speedmin_sip_long", 1), "speedmin_sip_long.wav", 0.0, 2.85, "cut", 0.7),
    (cc("can_drop_floor", 2), "speedmin_toss.wav", 0.0, 2.65, "cut", 0.75),
    (cc("chips_bag_drop", 1), "chips_toss.wav", 0.05, 1.25, "cut", 0.7),
    (cc("vape_draw_short", 2), "vape_draw.wav", 0.7, 1.8, "cut", 0.6),
    (cc("vape_draw_short", 2), "vape_draw_long.wav", 0.7, 3.0, "hold", 0.6),
    (cc("vape_exhale_short", 3, CC2), "vape_exhale.wav", 0, None, "cut", 0.6),
    (cc("vape_exhale_long", 1), "vape_exhale_long.wav", 0.0, 2.8, "cut", 0.6),
]


def read(path: Path) -> np.ndarray:
    with wave.open(str(path)) as w:
        assert w.getframerate() == SR and w.getnchannels() == 1 and w.getsampwidth() == 2, path
        return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0


def write(path: Path, x: np.ndarray, peak: float, loop: bool = False) -> None:
    """16-bit mono WAV; loops get a "smpl" chunk (forward loop over the whole file), as in
    make_sounds.py, so Godot's "Detect From WAV" import loops them by itself."""
    m = np.max(np.abs(x)) or 1.0
    pcm = (np.clip(x / m * peak, -1, 1) * 32767).round().astype("<i2").tobytes()
    fmt = struct.pack("<HHIIHH", 1, 1, SR, SR * 2, 2, 16)
    chunks = b"fmt " + struct.pack("<I", len(fmt)) + fmt + b"data" + struct.pack("<I", len(pcm)) + pcm
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(x) - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


def fades(x: np.ndarray, fin: float = 0.004, fout: float = 0.06) -> np.ndarray:
    x = x.copy()
    a, b = min(len(x), int(fin * SR)), min(len(x), int(fout * SR))
    x[:a] *= np.linspace(0, 1, a)
    x[len(x) - b:] *= np.linspace(1, 0, b) ** 2
    return x


def process(src: Path, start: float, end: float | None, mode: str) -> np.ndarray:
    x = read(src)
    if mode == "rawloop":
        return x
    if mode == "hold":
        # end = target length; the sustained middle of the draw is cross-faded with itself
        body = x[int(0.7 * SR): int(1.8 * SR)] if start == 0.7 else x[int(start * SR):]
        target = int(end * SR)
        head, mid = body[: int(0.25 * SR)], body[int(0.25 * SR): -int(0.25 * SR)]
        tail = body[-int(0.25 * SR):]
        xf = int(0.15 * SR)
        out = head.copy()
        while len(out) + len(tail) < target:
            seg = mid.copy()
            ramp = np.linspace(0, 1, xf)
            out[-xf:] = out[-xf:] * (1 - ramp) + seg[:xf] * ramp
            out = np.concatenate([out, seg[xf:]])
        out = np.concatenate([out[: target - len(tail)], tail])
        return fades(out)
    seg = x[int(start * SR): int(end * SR) if end else len(x)]
    if mode == "loop":
        xf = int(2.0 * SR)
        body, tail = seg[:-xf].copy(), seg[-xf:]
        ramp = np.linspace(0, 1, xf)
        body[:xf] = body[:xf] * ramp + tail * (1 - ramp)
        return body
    return fades(seg)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--r3-dir", type=Path, required=True)
    args = ap.parse_args()
    for src, dst, start, end, mode, peak in PRESENTATION:
        write(dst, process(src, start, end, mode), peak, mode in ("loop", "rawloop"))
        print(f"{dst.relative_to(GAME)}")
    for src, name, start, end, mode, peak in R3:
        write(args.r3_dir / name, process(src, start, end, mode), peak)
        print(f"R3 -> {args.r3_dir / name}")


if __name__ == "__main__":
    main()
