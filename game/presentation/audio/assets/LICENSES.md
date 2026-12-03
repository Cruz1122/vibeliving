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
