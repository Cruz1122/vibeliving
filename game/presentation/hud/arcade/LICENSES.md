# Recursos de los juegos de Waste Station

Las figuras, escenarios, animaciones y controles de Pulso Verde, Órbita Neón y Paso de Niebla se construyen con primitivas y código de este proyecto. Los cinco archivos WAV sueltos de `sounds/` se sintetizaron localmente con osciladores y ruido filtrado. Son recursos originales del proyecto, sin muestras, música ni imágenes de terceros.

## Intro de encendido (`ws_boot_intro.gd`)

El contenedor de reciclaje facetado, el aro con flechas y el logotipo «WASTE STATION» extruido (`TextMesh` con Fredoka) se construyen con primitivas de Godot en tiempo de ejecución. No usan modelos, texturas ni imágenes externas. Suena `sounds/ws_boot.wav` (ver abajo).

## Tipografías de las cabinas

Las cabinas reutilizan dos fuentes ya incluidas en el proyecto, sin descargar recursos nuevos:

- **Fredoka** (`game/presentation/menus/assets/fonts/fredoka_variable.ttf`): SIL Open Font License 1.1, licencia en `game/presentation/menus/assets/fonts/OFL.txt`.
- **Jersey 10** (`game/presentation/sawing/assets/fonts/jersey10_regular.ttf`): SIL Open Font License 1.1, licencia en `game/presentation/sawing/assets/fonts/OFL.txt`.

## Bancos de sonido por juego (2026-12-08)

Elegidos por R4 con el selector de `game/presentation/audio/assets_src/options/`. Las grabaciones de Freesound se comprobaron como CC0 en su página el 2026-12-08 y se recortaron con `install_sound_choices.py` (mono 22 050 Hz, PCM 16 bits).

| Archivo | Qué es | Origen y licencia |
|---|---|---|
| `sounds/taco/jump.wav` | Salto | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/taco/slide.wav` | Deslizarse | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/taco/coin.wav` | Recoger taco | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/taco/lane.wav` | Cambiar de carril | [Freesound 882287](https://freesound.org/people/Qvantor/sounds/882287/) «Cartoon Zip Run Away», Qvantor — CC0 1.0 |
| `sounds/taco/crash_shield.wav` | Choque con escudo | [Freesound 588277](https://freesound.org/people/marchelonia/sounds/588277/) «Sword hitting a shield», marchelonia — CC0 1.0 (0–0,45 s) |
| `sounds/taco/crash.wav` | Choque sin escudo | [Freesound 391669](https://freesound.org/people/jeckkech/sounds/391669/) «crash.wav», jeckkech — CC0 1.0 |
| `sounds/taco/game_over.wav` | Fin de partida | [Freesound 878327](https://freesound.org/people/Qvantor/sounds/878327/) «8-Bit Game Over», Qvantor — CC0 1.0 |
| `sounds/pulso/slash.wav` | Cortar | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/pulso/hit.wav` | Golpear enemigo | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/pulso/dash.wav` | Impulso | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/pulso/relic.wav` | Pisar la reliquia | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/pulso/clear.wav` | Ronda superada | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/pulso/hurt.wav` | Recibir daño | [Freesound 878323](https://freesound.org/people/Qvantor/sounds/878323/) «8-Bit Hurt», Qvantor — CC0 1.0 |
| `sounds/orbita/jump.wav` | Salto | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/orbita/collect.wav` | Recoger estrella | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/orbita/hurt.wav` | Caer / daño | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/orbita/double_jump.wav` | Doble salto | Kenney «Digital Audio» (`phaseJump3`), mirror de OpenGameArt — CC0 1.0 según Kenney; la página no se pudo volver a abrir el 2026-12-08 (403), pendiente de confirmar |
| `sounds/orbita/clear.wav` | Nivel superado | [Freesound 753335](https://freesound.org/people/Vrymaa/sounds/753335/) «Magic - Plucks», Vrymaa — CC0 1.0 (0–2,9 s) |
| `sounds/niebla/step.wav` | Paso | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/niebla/lantern.wav` | Encender linterna | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/niebla/found.wav` | Encontrar objeto | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/niebla/clear.wav` | Salir de la niebla | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/infernal/shoot.wav` | Disparar | Sintetizado (`make_sound_options.py`) — del proyecto |
| `sounds/infernal/reload.wav` | Recargar | [Freesound 804823](https://freesound.org/people/Filmsounduser/sounds/804823/) «gun reload», Filmsounduser — CC0 1.0 |
| `sounds/infernal/use.wav` | Usar | [Freesound 671105](https://freesound.org/people/adh.dreaming/sounds/671105/) «Classic Click», adh.dreaming — CC0 1.0 |
| `sounds/infernal/enemy_hit.wav` | Impactar enemigo | [Freesound 383882](https://freesound.org/people/deleted_user_7146007/sounds/383882/) «Punch Punching Fist To Skin Hit», deleted_user_7146007 — CC0 1.0 (0–0,45 s) |
| `sounds/infernal/hurt.wav` | Recibir daño | [Freesound 256603](https://freesound.org/people/Kodack/sounds/256603/) «Male Grunts», Kodack — CC0 1.0 (0–0,7 s) |
| `sounds/infernal/pickup.wav` | Recoger | [Freesound 698768](https://freesound.org/people/IENBA/sounds/698768/) «Game Pickup», IENBA — CC0 1.0 (0–0,95 s) |
| `sounds/infernal/clear.wav` | Piso superado | [Freesound 528958](https://freesound.org/people/Beetlemuse/sounds/528958/) «Level Up / Mission Complete», Beetlemuse — CC0 1.0 |
| `sounds/ws_boot.wav` | Encender la consola del Waste Station | Sintetizado (`make_sound_options.py` vía ronda 3, «premium_brillante»: soplo, graves, acorde y destellos FM) — del proyecto; original, no copia el sonido de ninguna consola |
| `sounds/orbita/dash.wav` | Dash | Sintetizado (`make_sound_options.py`, `neon_v2`) — del proyecto |
| `sounds/niebla/hurt.wav` | Recibir daño | [Freesound 419173](https://freesound.org/people/Aklemta/sounds/419173/) «Player hurt», Aklemta — CC0 1.0 |
