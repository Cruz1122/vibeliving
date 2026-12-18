# Licencias de los recursos de `audio/assets/`

Esta carpeta tiene dos orígenes:

1. **Sonidos propios generados por código.** La mayoría de los SFX, los ambientes, la
   música y las voces los sintetiza `../assets_src/make_sounds.py` (Python estándar, sin
   dependencias) con osciladores, ruido filtrado y envolventes, y una semilla fija por
   archivo. Encaja en la política de R5 del registro de #150 (§4.1: «efectos sintetizados
   localmente… o scripts de síntesis propios»).
2. **SFX y ambientes CC0 vendorizados el 2026-12-07.** Seis SFX (`door`, `miss`,
   `saw_victory`, `sit`, `step_1..4` y `ui_error`) y los nueve ambientes se sustituyeron por
   grabaciones bajo **CC0 1.0**, que no exige atribución. La revisión del 2026-12-08 volvió a
   cambiar `door`, `saw_victory`, `sit` y `ui_error` (ver abajo). Se registran aquí y en el registro
   de #150 para trazabilidad. El script **no** genera estos archivos; sus sumas SHA-256
   quedan fijas en `checksums.sha256` y el generador no las recalcula.

Regenerar los sonidos propios: `python game/presentation/audio/assets_src/make_sounds.py`.
Comprobar que el script da los mismos bytes: `python game/presentation/audio/assets_src/make_sounds.py --check`.

**Nota (como en `sawing/assets/LICENSES.md`):** el script lo escribió un asistente de IA
(Claude Code) bajo dirección de R4. El audio generado no sale de ningún modelo generativo:
cada muestra es el resultado determinista de fórmulas escritas en el script. Los SFX
vendorizados son grabaciones de Kenney, no audio generado con IA.

Formato: WAV PCM de 16 bits, mono. Los generados, 22 050 Hz; los SFX vendorizados, 44 100 Hz;
los ambientes vendorizados, 22 050 Hz. Godot los importa con compresión QOA.

**Parodias de apps:** Crews (Teams), Mensajes (WhatsApp) y LinkedOut (LinkedIn) evocan el
tipo de sonido de la app real pero se sintetizan desde cero con intervalo y tiempos propios.
ScrollTok (TikTok) no tiene sonido propio: cambiar de clip es solo visual. Stopify (Spotify)
tampoco tiene sonido propio: en Stopify suenan las canciones de la app.

## Revisión del 2026-12-08

Tras la revisión con la Mesa de sonidos, R4 eligió reemplazos en dos rondas con un selector
(`assets_src/options/index.html`): candidatos sintetizados por `make_sound_options.py`
(propios, sin IA generativa) y grabaciones **CC0 1.0** de Freesound, con la licencia comprobada
en la página de cada sonido el 2026-12-08. `install_sound_choices.py` recorta cada grabación a la
parte útil, la pasa a mono 22 050 Hz PCM 16 bits, la normaliza y cruza el final de los bucles.
Los sonidos de los minijuegos del Waste Station están en `hud/arcade/LICENSES.md`.

## SFX vendorizados (CC0 1.0)

| Archivo | Qué es | Origen | Pack / fuente | Licencia |
|---|---|---|---|---|
| `sfx/door.wav` | Puerta normal de madera: abrir | Freesound 125958 «Wooden door open-close», Ryding (0–0,8 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_close.wav` | Puerta normal: cerrar | [Freesound 125958](https://freesound.org/people/Ryding/sounds/125958/) «Wooden door open-close», Ryding (1,85–2,6 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_hotel_open.wav` | Puerta de hotel: abrir (manija, sin la parte de cerrar) | [Freesound 464568](https://freesound.org/people/Galbenshire/sounds/464568/) «Door_Handle», Galbenshire (0–0,75 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_hotel_close.wav` | Puerta de hotel: cerrar | [Freesound 583236](https://freesound.org/people/Profispiesser/sounds/583236/) «FX SaSc Door 11 Main Entrance Heavy Plastic», Profispiesser | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_auto_open.wav` | Puerta automática (Ntronix, D2): abrir | [Freesound 500762](https://freesound.org/people/waxsocks/sounds/500762/) «Sliding Door», waxsocks | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_auto_close.wav` | Puerta automática: cerrar | [Freesound 381380](https://freesound.org/people/FunWithSound/sounds/381380/) «Squeaky Garage Door Close», FunWithSound (primeros 2,4 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_glass_open.wav` | Corrediza de vidrio (balcón): abrir | [Freesound 378866](https://freesound.org/people/kijjaz/sounds/378866/) «20170101 Slide Glass Door 02», kijjaz | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/door_glass_close.wav` | Corrediza de vidrio: cerrar | [Freesound 208722](https://freesound.org/people/tompallant/sounds/208722/) «Wardrobe Sliding Door open close Slow metal 006», tompallant | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/window_open.wav` | Ventana: abrir | [Freesound 346884](https://freesound.org/people/TheBuilder15/sounds/346884/) «Open/Close Sliding Door2», TheBuilder15 | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/window_close.wav` | Ventana: cerrar | [Freesound 633985](https://freesound.org/people/Garuda1982/sounds/633985/) «plastic roof window opening and closing», Garuda1982 (1,35–2,7 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/sit.wav` | Sentarse en algo blando (cama/sofá) | [Freesound 547467](https://freesound.org/people/Sheyvan/sounds/547467/) «Fabric: Sitting down and Standing up (On Bed)», Sheyvan (0–0,75 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/stand.wav` | Levantarse del mismo sitio | [Freesound 547467](https://freesound.org/people/Sheyvan/sounds/547467/) «Fabric: Sitting down and Standing up (On Bed)», Sheyvan (2,1–2,85 s) | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/step_1.wav` … `step_4.wav` | Pasos en madera | `footstep_wood_000.ogg` … `003.ogg` | Kenney Impact Sounds | CC0 1.0 |
| `sfx/miss.wav` | Fallo de vibecoding | `error_003.ogg` | Kenney Interface Sounds | CC0 1.0 |
| `sfx/ui_error.wav` | Aviso de acción rechazada (compra sin dinero): doble «bonk» grave | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_ui`, opción `doble`) | 2026-12-08 | Del proyecto |
| `sfx/saw_victory.wav` | El Aserrador: reunión ganada (acorde de piano eléctrico) | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_aserrador`, `acorde`) | 2026-12-08 | Del proyecto |

Fuentes: <https://kenney.nl/assets/rpg-audio>, <https://kenney.nl/assets/impact-sounds>,
<https://kenney.nl/assets/interface-sounds> y
<https://github.com/Robj1925/free-sfx-library> (`soundkit`). Los archivos se descargaron el
2026-12-07 y se procesaron con ffmpeg: mono 44 100 Hz, PCM 16 bits, recorte, fundidos de
2–150 ms y normalización a 0.85 de pico. `sit.wav` mezcla el chirrido (`creak1`) con el golpe
(`impactPlank_medium_000`). Ninguna fuente exige atribución; el crédito es cortesía.

## Efectos (#185, #25) · bus `SFX` (la notificación va por `Crews`, que envía a `SFX`)

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `sfx/ui_click.wav` | Clic de botón: «pop» corto y suave | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_ui`, opción `pop`) | 2026-12-08 | Del proyecto |
| `sfx/ui_error.wav` | Aviso de acción rechazada | Reemplazado el 2026-12-08 por síntesis propia (ver «SFX vendorizados (CC0 1.0)»); el Kenney `error_007.ogg` ya no se distribuye | `make_sound_options.py` (`build_ui`, opción `doble`) | 2026-12-08 | Del proyecto |
| `sfx/purchase.wav` | Compra (caja registradora) | Sintetizado por script propio | `make_sounds.py` (`sfx_purchase`) | 2026-12-02 | Del proyecto |
| `sfx/notification.wav` | Aviso de Crews: parodia del aviso de chat de Teams (dos notas suaves de marimba que suben una cuarta, ~0,6 s) | Sintetizado por script propio | `make_sounds.py` (`sfx_notification`) | 2026-12-02 | Del proyecto |
| `sfx/message_sent.wav` | Mensajes, mensaje enviado: parodia del envío de WhatsApp (soplo de aire que sube y un «pop» suave, 0,2 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_message_sent`) | 2026-12-03 | Del proyecto |
| `sfx/message_received.wav` | Mensajes, mensaje recibido en el chat abierto: parodia del tono de WhatsApp (dos «blups» de burbuja, el segundo más agudo, 0,3 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_message_received`) | 2026-12-03 | Del proyecto |
| `sfx/linkedout_notification.wav` | Aviso de LinkedOut: parodia del aviso de LinkedIn (campanita suave y redonda de dos notas, 0,5 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_linkedout_notification`) | 2026-12-03 | Del proyecto |
| `sfx/hit.wav` | Acierto de vibecoding | Sintetizado por script propio | `make_sounds.py` (`sfx_hit`) | 2026-12-02 | Del proyecto |
| `sfx/miss.wav` | Fallo de vibecoding | Kenney `error_003.ogg` (vendor CC0) | — | 2026-12-07 | CC0 1.0 |
| `sfx/button_press.wav` | El avatar pulsa el botón (Enter) | Sintetizado por script propio | `make_sounds.py` (`sfx_button_press`) | 2026-12-02 | Del proyecto |
| `sfx/step_1.wav`, `sfx/step_2.wav`, `sfx/step_3.wav`, `sfx/step_4.wav` | Pasos de madera (cuatro variantes en rotación) | Kenney `footstep_wood_000..003.ogg` (vendor CC0) | — | 2026-12-07 | CC0 1.0 |
| `sfx/use_object.wav` | Usar un objeto | Sintetizado por script propio | `make_sounds.py` (`sfx_use_object`) | 2026-12-02 | Del proyecto |
| `sfx/sit.wav` | Sentarse | Reemplazado el 2026-12-08 por Freesound 547467, Sheyvan (ver «SFX vendorizados (CC0 1.0)»); la mezcla de Kenney ya no se distribuye | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |
| `sfx/saw_cut.wav` | El Aserrador: acierto (aserrado + dos campanitas) | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_aserrador`, `campana_doble`) | 2026-12-08 | Del proyecto |
| `sfx/saw_jam.wav` | El Aserrador: fallo (raspado + «boing» metálico) | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_aserrador`, `resorte`) | 2026-12-08 | Del proyecto |
| `sfx/saw_victory.wav` | El Aserrador: reunión ganada | Reemplazado el 2026-12-08 por síntesis propia (acorde de piano eléctrico, ver «SFX vendorizados (CC0 1.0)»); la fanfarria de Free SFX Library ya no se distribuye | `make_sound_options.py` (`build_aserrador`, `acorde`) | 2026-12-08 | Del proyecto |
| `sfx/saw_defeat.wav` | El Aserrador: reunión perdida | Sintetizado por script propio | `make_sounds.py` (`sfx_saw_defeat`) | 2026-12-02 | Del proyecto |
| `sfx/intro_letter.wav` | Animación de apertura: letra que cae | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_letter`) | 2026-12-17 | Del proyecto |
| `sfx/intro_jump.wav` | Animación de apertura: ficha que salta | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_jump`) | 2026-12-17 | Del proyecto |
| `sfx/intro_wink.wav` | Animación de apertura: guiño | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_wink`) | 2026-12-17 | Del proyecto |
| `sfx/intro_glasses_down.wav` | Animación de apertura: gafas que bajan | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_glasses_down`) | 2026-12-17 | Del proyecto |
| `sfx/intro_glasses_up.wav` | Animación de apertura: gafas que suben | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_glasses_up`) | 2026-12-17 | Del proyecto |
| `sfx/intro_spin.wav` | Animación de apertura: giro de la chispa | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_spin`) | 2026-12-17 | Del proyecto |
| `sfx/intro_snap.wav` | Animación de apertura: corchetes que cierran | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_snap`) | 2026-12-17 | Del proyecto |
| `sfx/intro_finale.wav` | Animación de apertura: brillo final | Sintetizado por script propio | `make_sounds.py` (`sfx_intro_finale`) | 2026-12-17 | Del proyecto |
| `sfx/door.wav` | Puerta que se abre (#186) | Reemplazado el 2026-12-08 por Freesound 125958, Ryding (ver «SFX vendorizados (CC0 1.0)»); el Kenney `doorOpen_1.ogg` ya no se distribuye | `install_sound_choices.py` | 2026-12-08 | CC0 1.0 |

## Ambiente (#186) · bus `Ambience` · bucles con bloque `smpl`

Los nueve ambientes son grabaciones **CC0 1.0** de
[Free SFX Library](https://github.com/Robj1925/free-sfx-library), normalizadas a 0.7 de pico,
mono 22 050 Hz, con recorte y crossfade de 0.4–0.75 s para que el bucle no tenga costura. Se
mezclan bajos (≈ −31 a −37 dBFS efectivos) para que no compitan con la música ni con los SFX.
El cruce de 50 ms de cada archivo se verifica en `test_audio_ambience_music.gd`.

| Archivo | Qué es | Origen (Free SFX Library) | Licencia |
|---|---|---|---|
| `ambience/amb_home.wav` | Casa: room tone de apartamento | `barty-motion-graphics/ambience/fs-426767-apartment-room-tone-wav.ogg` | CC0 1.0 |
| `ambience/amb_street.wav` | Calle: ambiente urbano | `redeclipse-ambience/city_15.ogg` | CC0 1.0 |
| `ambience/amb_office.wav` | Oficina tranquila: room tone | Freesound 405052, kyles (18 s, crossfade de 2 s) | CC0 1.0 |
| `ambience/amb_keys_a.wav`, `ambience/amb_keys_b.wav` | Teclados: dos capas de typing | `lavender-cc0-sounds/bb - Keyboard Sounds (Mar 2021)/Keyboard - Typing 2.wav` y `…/Keyboard - Typing Lots of Swears.wav` | CC0 1.0 |
| `ambience/amb_fan.wav` | Computadores: ventilador | `lavender-cc0-sounds/bb - Fans and Drones (Jul 2021)/Computer Fan.wav` | CC0 1.0 |
| `ambience/amb_corporate.wav` | Enterprise: aire acondicionado | `lavender-cc0-sounds/bb - Fans and Drones (Jul 2021)/Air Vent.wav` | CC0 1.0 |
| `ambience/amb_shop.wav` | D2 y Ntronix: nevera | `lavender-cc0-sounds/bb - Fans and Drones (Jul 2021)/Refridgerator.wav` | CC0 1.0 |
| `ambience/amb_office_active.wav` | Oficina activa: gente tecleando (entra con empleados trabajando) | Freesound 108695 «Office Ambience», DiArchangeli (18 s, crossfade de 2 s) | CC0 1.0 |
| `ambience/amb_ending.wav` | Desenlace: ambiente inquietante | `redeclipse-ambience/eerie_ambience.ogg` | CC0 1.0 |

## Música (#186) · bus `Music`

Composiciones propias generadas por el secuenciador del script (acordes, bajo, melodía con
semilla y batería). Las cinco canciones de referencia del GDD son música hecha con IA que R5
no aprobó (#150, «Requiere reemplazo»): estas las sustituyen. Títulos provisionales (R5).

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `music/mus_d2.wav` | Bucle: jingle de D2 | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_ntronix.wav` | Bucle: Ntronix (house suave de tienda de tecnología) | Sintetizado por script propio (elegido en la revisión del 2026-12-08) | `make_sound_options.py` (`build_music`, `showroom`) | 2026-12-08 | Del proyecto |
| `music/mus_startup.wav` | Bucle: oficina Startup (lo-fi) | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_enterprise.wav` | Bucle: oficina Enterprise (corporativa, mayor, sin amenaza) | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_ending.wav` | Bucle: cierre del desenlace | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_home_day.wav` | Bucle por secciones: casa de día (6:00-17:59) | Sintetizado por script propio (aprobado por el equipo en la revisión del 2026-12-16) | `make_sounds.py` (`ZONE_MUSIC`) | 2026-12-16 | Del proyecto |
| `music/mus_home_night.wav` | Bucle por secciones: casa de noche (18:00-5:59) | Sintetizado por script propio (aprobado por el equipo en la revisión del 2026-12-16) | `make_sounds.py` (`ZONE_MUSIC`) | 2026-12-16 | Del proyecto |
| `music/mus_street_day.wav` | Bucle por secciones: calle y parqueadero de día | Sintetizado por script propio (aprobado por el equipo en la revisión del 2026-12-16) | `make_sounds.py` (`ZONE_MUSIC`) | 2026-12-16 | Del proyecto |
| `music/mus_street_night.wav` | Bucle por secciones: calle y parqueadero de noche | Sintetizado por script propio (aprobado por el equipo en la revisión del 2026-12-16) | `make_sounds.py` (`ZONE_MUSIC`) | 2026-12-16 | Del proyecto |
| `music/mus_freelancer.wav` | Bucle por secciones: oficina en la etapa Freelancer | Sintetizado por script propio (aprobado por el equipo en la revisión del 2026-12-16) | `make_sounds.py` (`ZONE_MUSIC`) | 2026-12-16 | Del proyecto |
| `music/sto_hope.wav` | Bucle de las animaciones. Historia: esperanza | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_stress.wav` | Bucle de las animaciones. Historia: estrés | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_frustration.wav` | Bucle de las animaciones. Historia: frustración | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_dignity.wav` | Bucle de las animaciones. Historia: dignidad | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_goal.wav` | Bucle de las animaciones. Historia: meta | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_sly.wav` | Bucle de las animaciones. Cuento: picardía | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_road.wav` | Bucle de las animaciones. Cuento: camino | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_shore.wav` | Bucle de las animaciones. Cuento: la otra orilla | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_feast.wav` | Bucle de las animaciones. Cuento: buena vida | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_trouble.wav` | Bucle de las animaciones. Cuento: apuro | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/sto_craft.wav` | Bucle de las animaciones. Cuento: oficio | Sintetizado por script propio | `make_sounds.py` (`STORY_MUSIC`) | 2026-12-17 | Del proyecto |
| `music/song_1.wav` | Stopify: «Lo-fi para no entregar» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_2.wav` | Stopify: «Sinergia en do mayor» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_3.wav` | Stopify: «Daily de las ocho» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_4.wav` | Stopify: «Deploy un viernes» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_5.wav` | Stopify: «Ascensor al piso tres» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_6.wav` | Stopify, celular nivel 2: «Reunión que pudo ser correo» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_7.wav` | Stopify, celular nivel 3: «Cafeína y sprint» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |

Términos de uso: propios del proyecto, sin restricción de terceros; se pueden redistribuir con
el juego (itch.io, `REL-001`).

## Voces

Los personajes ya no tienen voces (se quitaron el 2026-12-08): las líneas solo muestran subtítulos.
