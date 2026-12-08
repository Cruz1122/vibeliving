#!/usr/bin/env python3
"""Round 2 of the sound picker: real CC0 recordings instead of synthesized candidates.

Reads a SOURCES.txt (slot|path|url|author|license|title, one line per downloaded file),
converts every file to 16-bit mono WAV at 22 050 Hz (leading/trailing silence trimmed,
peak-normalized, short sounds capped at 6 s and loops at 30 s) and writes
assets_src/options/cc/ with manifest.js and a copy of the picker (options/index.html).

Development tool: needs numpy and soundfile (libsndfile reads ogg/mp3/flac/wav).
    python game/presentation/audio/assets_src/import_cc_options.py <SOURCES.txt> [carpeta, por defecto cc]
"""
from __future__ import annotations

import json
import shutil
import sys
import wave
from pathlib import Path

import numpy as np
import soundfile as sf

SR = 22050
HERE = Path(__file__).resolve().parent
OUT = HERE / "options" / "cc"

# slot -> (group, label, replaces, note from the review)
SLOTS: dict[str, tuple[str, str, str, str]] = {
    "voices_male": ("Voces", "Balbuceo de hombre", "voices/grave, media, jugador", "Gibberish de hombre adulto. Se cortarían en sílabas."),
    "voices_female": ("Voces", "Balbuceo de mujer", "voices/aguda", "Como «Female Gibberish», que te gustó; más opciones."),
    "vape_exhale_short": ("Primera persona (R3)", "Exhalar corto", "vape_exhale.wav", "Exhalar."),
    "voices": ("Voces", "Balbuceo (voces)", "voices/*_1..6.wav", "Que no suenen robóticas. Se cortarían en sílabas."),
    "sit_sofa": ("Avatar", "Sentarse en sofá", "sfx/sit.wav", "Como en un sofá, algo suave."),
    "door_normal_open": ("Puertas", "Puerta normal · abrir", "sfx/door.wav", "Abrir y cerrar por separado."),
    "door_normal_close": ("Puertas", "Puerta normal · cerrar", "nuevo: sfx/door_close.wav", ""),
    "door_hotel_open": ("Puertas", "Puerta de hotel · abrir", "nuevo: sfx/door_hotel_open.wav", "Sin tarjeta."),
    "door_hotel_close": ("Puertas", "Puerta de hotel · cerrar", "nuevo: sfx/door_hotel_close.wav", ""),
    "door_auto_open": ("Puertas", "Automática (Ntronix, D2) · abrir", "nuevo: sfx/door_auto_open.wav", "Sin el neumático."),
    "door_auto_close": ("Puertas", "Automática · cerrar", "nuevo: sfx/door_auto_close.wav", "Las de esta carpeta son de garaje; si no sirven, recorto el cierre de las de abrir."),
    "door_glass_slide_open": ("Puertas", "Corrediza de vidrio (balcón) · abrir", "nuevo: sfx/door_glass_open.wav", "Sin timbre al final."),
    "door_glass_slide_close": ("Puertas", "Corrediza de vidrio · cerrar", "nuevo: sfx/door_glass_close.wav", ""),
    "window_slide_open": ("Puertas", "Ventana · abrir", "nuevo: sfx/window_open.wav", "Sin timbre al final."),
    "window_slide_close": ("Puertas", "Ventana · cerrar", "nuevo: sfx/window_close.wav", ""),
    "office_quiet_loop": ("Ambiente", "Oficina · tranquila", "ambience/amb_office.wav", "Casi no se escucha nada, poco volumen, sin eco."),
    "office_active_loop": ("Ambiente", "Oficina · activa (tecleando)", "nuevo: ambience/amb_office_active.wav", "Cuando empiezan a teclear."),
    "corporate_quiet_loop": ("Ambiente", "Corporativo · tranquilo", "ambience/amb_corporate.wav", ""),
    "corporate_active_loop": ("Ambiente", "Corporativo · activo", "nuevo: ambience/amb_corporate_active.wav", ""),
    "speedmin_sip_short": ("Primera persona (R3)", "Sorbo corto de Speedmin", "speedmin_sip.wav", ""),
    "speedmin_sip_long": ("Primera persona (R3)", "Sorbo largo de Speedmin", "nuevo: speedmin_sip_long.wav", ""),
    "can_drop_floor": ("Primera persona (R3)", "Lata cae al suelo", "nuevo: speedmin_toss.wav", "Como una lata cayendo al suelo."),
    "chips_bag_drop": ("Primera persona (R3)", "Bolsa de papas cae al suelo", "nuevo: chips_toss.wav", "Solo suelta la bolsa al suelo."),
    "vape_draw_short": ("Primera persona (R3)", "Calada corta", "vape_draw.wav", ""),
    "vape_draw_long": ("Primera persona (R3)", "Calada larga", "nuevo: vape_draw_long.wav", "Se puede calar hasta que uno quiera."),
    "vape_exhale_short": ("Primera persona (R3)", "Exhalar corto", "vape_exhale.wav", "Tipo viento."),
    "vape_exhale_long": ("Primera persona (R3)", "Exhalar largo", "nuevo: vape_exhale_long.wav", "Más o menos según la calada."),
    "console_boot": ("Waste Station", "Encender la consola", "nuevo: hud/arcade/sounds/ws_boot.wav", "Viento suave y premium."),
    "taco_lane_change": ("Taco Express", "Cambiar de carril", "nuevo", ""),
    "taco_crash_shield": ("Taco Express", "Choque con escudo", "nuevo", ""),
    "taco_crash_lose": ("Taco Express", "Choque sin escudo (pierde)", "nuevo", ""),
    "taco_game_over": ("Taco Express", "Fin de partida", "nuevo", ""),
    "pulso_damage": ("Pulso Verde", "Recibir daño", "nuevo", ""),
    "orbita_double_jump": ("Órbita Neón", "Doble salto", "nuevo", "Lo mismo que el salto pero doble y algo más."),
    "orbita_dash": ("Órbita Neón", "Dash", "nuevo", ""),
    "orbita_level_clear": ("Órbita Neón", "Nivel superado", "nuevo", "Algo más celestial, bonito."),
    "niebla_damage": ("Paso de Niebla", "Susto / daño", "nuevo", ""),
    "infernal_reload": ("Infernal Resources", "Recargar / cambiar arma", "nuevo", ""),
    "infernal_use": ("Infernal Resources", "Usar (clic derecho)", "nuevo", ""),
    "infernal_enemy_hit": ("Infernal Resources", "Impactar enemigo", "nuevo", ""),
    "infernal_damage": ("Infernal Resources", "Recibir daño", "nuevo", ""),
    "infernal_pickup": ("Infernal Resources", "Recoger café/munición", "nuevo", ""),
    "infernal_floor_clear": ("Infernal Resources", "Piso superado", "nuevo", ""),
}


def load_mono(path: str) -> np.ndarray:
    data, sr = sf.read(path, always_2d=True, dtype="float64")
    x = data.mean(axis=1)
    if sr != SR:
        n = int(round(len(x) * SR / sr))
        x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    return x


def trim(x: np.ndarray, loop: bool, voice: bool = False) -> np.ndarray:
    if not loop:
        thr = 0.02 * np.max(np.abs(x)) if len(x) else 0
        idx = np.nonzero(np.abs(x) > thr)[0]
        if len(idx):
            x = x[max(0, idx[0] - int(0.01 * SR)): idx[-1] + int(0.05 * SR)]
    cap = (30 if loop else 6) * SR
    if voice:
        cap = 20 * SR
    if len(x) > cap:
        x = x[:cap]
        f = int(0.05 * SR)
        x[-f:] *= np.linspace(1, 0, f)
    return x


def write(path: Path, x: np.ndarray, peak: float) -> None:
    m = np.max(np.abs(x)) or 1
    y = np.clip(x / m * peak, -1, 1)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype("<i2").tobytes())


def main() -> None:
    sources = Path(sys.argv[1])
    global OUT
    if len(sys.argv) > 2:
        OUT = HERE / "options" / sys.argv[2]
    if OUT.exists():
        shutil.rmtree(OUT)
    by_slot: dict[str, list[dict]] = {}
    failed = []
    for line in sources.read_text(encoding="utf-8").splitlines():
        parts = line.split("|")
        if len(parts) < 6 or parts[0] not in SLOTS:
            continue
        slot, path, url, author, lic, title = parts[:6]
        loop = slot.endswith("_loop")
        try:
            x = trim(load_mono(path), loop, slot.startswith("voices"))
        except Exception as e:  # noqa: BLE001 - report and keep going
            failed.append(f"{path}: {e}")
            continue
        k = len(by_slot.setdefault(slot, [])) + 1
        rel = f"{slot}/{k}_{Path(path).stem}.wav"
        write(OUT / rel, x, 0.5 if loop else 0.8)
        by_slot[slot].append({"key": f"{k}. {title}"[:60], "file": rel, "loop": loop,
                              "desc": f"{title} — {author} · {lic} · {len(x) / SR:.1f} s",
                              "source": url, "author": author, "license": lic})
    manifest = []
    for slot, (group, label, target, note) in SLOTS.items():
        if by_slot.get(slot):
            manifest.append({"group": group, "id": "cc_" + slot, "label": label, "target": target,
                             "note": note, "ask": "", "options": by_slot[slot]})
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "manifest.js").write_text("window.SOUND_OPTIONS = " + json.dumps(manifest, ensure_ascii=False, indent=1) + ";\n",
                                     encoding="utf-8")
    html = (HERE / "options" / "index.html").read_text(encoding="utf-8")
    html = html.replace("vibeliving_sound_choice_v1", "vibeliving_sound_choice_" + OUT.name + "_v1")
    html = html.replace("<h1>Selector de sonidos</h1>", "<h1>Selector · grabaciones CC0</h1>")
    html = html.replace("eleccion_sonidos.md", "eleccion_sonidos_" + OUT.name + ".md")
    (OUT / "index.html").write_text(html, encoding="utf-8")
    print(f"{len(manifest)} sonidos, {sum(len(v) for v in by_slot.values())} grabaciones en {OUT}")
    for f in failed:
        print("FALLÓ:", f)


if __name__ == "__main__":
    main()
