# Licencias de los recursos de `audio/assets/`

Todos los sonidos de esta carpeta son **propios del proyecto**: los sintetiza por código
`../assets_src/make_sounds.py` (Python estándar, sin dependencias) con osciladores, ruido
filtrado y envolventes, y una semilla fija por archivo. **No se usó ninguna muestra de
terceros, ninguna biblioteca de sonidos ni ningún generador de audio con IA.** Encaja en la
política de R5 del registro de #150 (§4.1: «efectos sintetizados localmente… o scripts de
síntesis propios (sin muestras de terceros)»).

Regenerar: `python game/presentation/audio/assets_src/make_sounds.py`.
Comprobar que el script da los mismos bytes: `python game/presentation/audio/assets_src/make_sounds.py --check`.
Las sumas SHA-256 de cada archivo están en `../assets_src/checksums.sha256`.

**Nota (como en `sawing/assets/LICENSES.md`):** el script lo escribió un asistente de IA
(Claude Code) bajo dirección de R4. El audio no sale de ningún modelo generativo: cada
muestra es el resultado determinista de fórmulas escritas en el script. Si el equipo decide
que esto también cuenta como «recurso generado con IA», anotarlo aquí y en el registro.

Formato: WAV PCM de 16 bits, mono, 22 050 Hz. Godot los importa con compresión QOA.

**Parodias de apps:** los sonidos de las apps del celular (Crews = Teams, Mensajes = WhatsApp, LinkedOut = LinkedIn, ScrollTok = TikTok) evocan el tipo de sonido de la app real (ritmo, contorno, timbre y duración) pero se sintetizan desde cero con intervalo y tiempos propios: no se grabó, descargó ni transcribió nota a nota ningún sonido de la app real. Stopify (Spotify) no tiene sonido propio: Spotify no tiene un sonido de interfaz característico que parodiar, y en Stopify suenan las canciones de la app.

## Efectos (#185, #25) · bus `SFX` (la notificación va por `Crews`, que envía a `SFX`)

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `sfx/ui_click.wav` | Clic de botón de interfaz | Sintetizado por script propio | `make_sounds.py` (`sfx_ui_click`) | 2026-12-02 | Del proyecto |
| `sfx/ui_error.wav` | Aviso corto de acción rechazada | Sintetizado por script propio | `make_sounds.py` (`sfx_ui_error`) | 2026-12-02 | Del proyecto |
| `sfx/purchase.wav` | Compra (caja registradora) | Sintetizado por script propio | `make_sounds.py` (`sfx_purchase`) | 2026-12-02 | Del proyecto |
| `sfx/notification.wav` | Aviso de Crews: parodia del aviso de chat de Teams (dos notas suaves de marimba que suben una cuarta, ~0,6 s) | Sintetizado por script propio | `make_sounds.py` (`sfx_notification`) | 2026-12-02 | Del proyecto |
| `sfx/message_sent.wav` | Mensajes, mensaje enviado: parodia del envío de WhatsApp (soplo de aire que sube y un «pop» suave, 0,2 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_message_sent`) | 2026-12-03 | Del proyecto |
| `sfx/message_received.wav` | Mensajes, mensaje recibido en el chat abierto: parodia del tono de WhatsApp (dos «blups» de burbuja, el segundo más agudo, 0,3 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_message_received`) | 2026-12-03 | Del proyecto |
| `sfx/linkedout_notification.wav` | Aviso de LinkedOut: parodia del aviso de LinkedIn (campanita suave y redonda de dos notas, 0,5 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_linkedout_notification`) | 2026-12-03 | Del proyecto |
| `sfx/scrolltok_swipe.wav` | ScrollTok, cambio de clip: parodia del deslizar de TikTok (barrido de ruido muy corto que acaba en un «pop», 0,13 s; síntesis propia) | Sintetizado por script propio | `make_sounds.py` (`sfx_scrolltok_swipe`) | 2026-12-03 | Del proyecto |
| `sfx/hit.wav` | Acierto de vibecoding | Sintetizado por script propio | `make_sounds.py` (`sfx_hit`) | 2026-12-02 | Del proyecto |
| `sfx/miss.wav` | Fallo de vibecoding | Sintetizado por script propio | `make_sounds.py` (`sfx_miss`) | 2026-12-02 | Del proyecto |
| `sfx/button_press.wav` | El avatar pulsa el botón (Enter) | Sintetizado por script propio | `make_sounds.py` (`sfx_button_press`) | 2026-12-02 | Del proyecto |
| `sfx/step_1.wav`, `sfx/step_2.wav`, `sfx/step_3.wav`, `sfx/step_4.wav` | Pasos (cuatro variantes en rotación) | Sintetizado por script propio | `make_sounds.py` (`sfx_step`) | 2026-12-02 | Del proyecto |
| `sfx/use_object.wav` | Usar un objeto | Sintetizado por script propio | `make_sounds.py` (`sfx_use_object`) | 2026-12-02 | Del proyecto |
| `sfx/sit.wav` | Sentarse | Sintetizado por script propio | `make_sounds.py` (`sfx_sit`) | 2026-12-02 | Del proyecto |
| `sfx/saw_cut.wav` | El Aserrador: acierto (corte) | Sintetizado por script propio | `make_sounds.py` (`sfx_saw_cut`) | 2026-12-02 | Del proyecto |
| `sfx/saw_jam.wav` | El Aserrador: fallo (sierra trabada) | Sintetizado por script propio | `make_sounds.py` (`sfx_saw_jam`) | 2026-12-02 | Del proyecto |
| `sfx/saw_victory.wav` | El Aserrador: reunión ganada | Sintetizado por script propio | `make_sounds.py` (`sfx_saw_victory`) | 2026-12-02 | Del proyecto |
| `sfx/saw_defeat.wav` | El Aserrador: reunión perdida | Sintetizado por script propio | `make_sounds.py` (`sfx_saw_defeat`) | 2026-12-02 | Del proyecto |
| `sfx/door.wav` | Puerta que se abre (#186) | Sintetizado por script propio | `make_sounds.py` (`sfx_door`) | 2026-12-02 | Del proyecto |

## Ambiente (#186) · bus `Ambience` · bucles de 8 s con bloque `smpl`

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `ambience/amb_home.wav` | Casa: nevera, cuarto, reloj, un carro lejos | Sintetizado por script propio | `make_sounds.py` (`amb_home`) | 2026-12-02 | Del proyecto |
| `ambience/amb_street.wav` | Calle: tráfico, dos carros, pito lejano, pájaros | Sintetizado por script propio | `make_sounds.py` (`amb_street`) | 2026-12-02 | Del proyecto |
| `ambience/amb_office.wav` | Oficina: aire acondicionado y luces | Sintetizado por script propio | `make_sounds.py` (`amb_office`) | 2026-12-02 | Del proyecto |
| `ambience/amb_keys_a.wav`, `ambience/amb_keys_b.wav` | Teclados (dos capas según empleados) | Sintetizado por script propio | `make_sounds.py` (`amb_keys`) | 2026-12-02 | Del proyecto |
| `ambience/amb_fan.wav` | Computadores: ventiladores | Sintetizado por script propio | `make_sounds.py` (`amb_fan`) | 2026-12-02 | Del proyecto |
| `ambience/amb_corporate.wav` | Enterprise: teléfono, impresora, murmullo | Sintetizado por script propio | `make_sounds.py` (`amb_corporate`) | 2026-12-02 | Del proyecto |
| `ambience/amb_shop.wav` | D2 y Ntronix: neveras y lector de caja | Sintetizado por script propio | `make_sounds.py` (`amb_shop`) | 2026-12-02 | Del proyecto |
| `ambience/amb_ending.wav` | Desenlace: el mostrador vacío de noche | Sintetizado por script propio | `make_sounds.py` (`amb_ending`) | 2026-12-02 | Del proyecto |

## Música (#186) · bus `Music`

Composiciones propias generadas por el secuenciador del script (acordes, bajo, melodía con
semilla y batería). Las cinco canciones de referencia del GDD son música hecha con IA que R5
no aprobó (#150, «Requiere reemplazo»): estas las sustituyen. Títulos provisionales (R5).

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `music/mus_d2.wav` | Bucle: jingle de D2 | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_ntronix.wav` | Bucle: música de Ntronix | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_startup.wav` | Bucle: oficina Startup (lo-fi) | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_enterprise.wav` | Bucle: oficina Enterprise (corporativa, mayor, sin amenaza) | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/mus_ending.wav` | Bucle: cierre del desenlace | Sintetizado por script propio | `make_sounds.py` (`PLACE_MUSIC`) | 2026-12-02 | Del proyecto |
| `music/song_1.wav` | Stopify: «Lo-fi para no entregar» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_2.wav` | Stopify: «Sinergia en do mayor» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_3.wav` | Stopify: «Daily de las ocho» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_4.wav` | Stopify: «Deploy un viernes» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_5.wav` | Stopify: «Ascensor al piso tres» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_6.wav` | Stopify, celular nivel 2: «Reunión que pudo ser correo» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |
| `music/song_7.wav` | Stopify, celular nivel 3: «Cafeína y sprint» | Sintetizado por script propio | `make_sounds.py` (`SONGS`) | 2026-12-02 | Del proyecto |

Términos de uso: propios del proyecto, sin restricción de terceros; se pueden redistribuir con
el juego (itch.io, `REL-001`).

## Voces estilizadas (#187) · bus `Voices`

Una sílaba por archivo (pulso glotal sintético filtrado por formantes de vocal, con o sin un
ataque de ruido). No hay voz grabada ni sintetizador de habla. El juego encadena las sílabas en
un orden pseudoaleatorio con semilla del texto, así que ninguna secuencia forma palabras.

| Archivo | Qué es | Origen | Script | Fecha | Licencia |
|---|---|---|---|---|---|
| `voices/grave_1.wav`, `voices/grave_2.wav`, `voices/grave_3.wav`, `voices/grave_4.wav`, `voices/grave_5.wav`, `voices/grave_6.wav` | Voz grave (personajes) | Sintetizado por script propio | `make_sounds.py` (`syllable`) | 2026-12-02 | Del proyecto |
| `voices/media_1.wav`, `voices/media_2.wav`, `voices/media_3.wav`, `voices/media_4.wav`, `voices/media_5.wav`, `voices/media_6.wav` | Voz media (personajes) | Sintetizado por script propio | `make_sounds.py` (`syllable`) | 2026-12-02 | Del proyecto |
| `voices/aguda_1.wav`, `voices/aguda_2.wav`, `voices/aguda_3.wav`, `voices/aguda_4.wav`, `voices/aguda_5.wav`, `voices/aguda_6.wav` | Voz aguda (personajes) | Sintetizado por script propio | `make_sounds.py` (`syllable`) | 2026-12-02 | Del proyecto |
| `voices/jugador_1.wav`, `voices/jugador_2.wav`, `voices/jugador_3.wav`, `voices/jugador_4.wav`, `voices/jugador_5.wav`, `voices/jugador_6.wav` | Voz del jugador | Sintetizado por script propio | `make_sounds.py` (`syllable`) | 2026-12-02 | Del proyecto |
