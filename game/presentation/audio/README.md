# Audio (R4) · `game/presentation/audio/`

Sonidos de interfaz, vibecoding, avatar y El Aserrador (#185, #25); ambiente por lugar y
etapa, música y Stopify (#186); voces estilizadas con subtítulos (#187). El audio propio lo
sintetiza `assets_src/make_sounds.py`; los SFX vendorizados son de Kenney y los nueve
ambientes de Free SFX Library, todos **CC0 1.0**. Origen y licencia de cada archivo en
`assets/LICENSES.md`.

| Archivo | Qué es |
|---|---|
| `audio_director.tscn` | Escena pública. Un `Node` que R1 instancia una vez (sin autoload). |
| `audio_playground.tscn` | Banco de pruebas: un botón por sonido, volúmenes y registro del último sonido. |
| `sound_board.tscn` | **Mesa de sonidos**: todos los sonidos del juego (los del catálogo y cualquier .wav/.ogg/.mp3 bajo `res://game/`, incluidos el arcade del Waste Station y las acciones en primera persona). Permite escucharlos crudos o como en el juego, ver su forma de onda, formato y nivel, saber dónde se usan y marcarlos Mantener / Cambiar / Descartar con nota. La revisión se guarda en `user://sound_review.json` y se exporta a `user://revision_sonidos.md` (también al portapapeles). |
| `subtitle_bar.tscn` | Subtítulo de una línea hablada (quién y qué), abajo al centro. |
| `scripts/audio_buses.gd` | Stub de los buses y volúmenes de R1 (#153). |
| `scripts/audio_catalog.gd` | Qué sonidos existen, su archivo y su bus. |
| `assets_src/make_sounds.py` | Generador determinista de los sonidos propios; `--check` verifica sus bytes (no cubre los vendorizados). |

Abrir: `godot --path . res://game/presentation/audio/audio_playground.tscn` (banco) o `.../audio/sound_board.tscn` (mesa de sonidos).
Pruebas: `godot --headless --path . -s res://game/presentation/audio/tests/test_audio_sfx.gd`,
`.../tests/test_audio_ambience_music.gd`, `.../tests/test_audio_voices.gd` y `.../tests/test_audio_assets.gd`.

## Buses (stub de #153)

`Master` ← `Music`, `Ambience`, `SFX`; `Crews` y `Voices` → `SFX`. Se crean por código si
faltan (`ensure_buses`, idempotente); no se toca `project.godot` ni `default_bus_layout`.
Todo efecto sale por `SFX`; bajar `Crews` no toca nada más (UIX-015).
`# PROVISIONAL (R1: disposición final de #153)`

## API de `audio_director.tscn` (propuesta)

| Tipo | Firma | Uso |
|---|---|---|
| Señal | `cue_played(cue: StringName)` | Sonó un cue (registros y pruebas). |
| Método | `play_cue(cue) -> bool` | Suena el cue. Desconocido: aviso y `false`. Notificación con Crews silenciado: `false`. |
| Método | `play_purchase_result(accepted: bool) -> bool` | Junto a `shop.show_purchase_result`: caja si se aceptó, aviso de error si no. Nunca con la intención `purchase_requested`. |
| Método | `play_meeting_result(won: bool) -> bool` | Resultado de El Aserrador decidido por R2. |
| Método | `play_interaction(kind) -> bool` | Según `interaction_kind` de #44: `workstation`/`seat`/`meeting` se sienta; `stand` se levanta; `device`/`consumable`/`leisure`/`sleep` usa objeto; `portal` abre puerta. Otros: silencio. |
| Método | `notify_walked(distance: float)` / `reset_steps()` | R1 manda los metros caminados; suena un paso cada `step_distance`. Quieto: silencio. |
| Método | `set_notifications_muted(muted)` / `is_notifications_muted()` | El silencio del celular (lo decide R1/R2). |
| Método | `apply_volumes(volumes: Dictionary) -> int`, `set_channel_volume(channel, value) -> bool`, `get_channel_volume(channel) -> float` | Lineal 0-1 por canal: `master`, `music`, `ambience`, `sfx`, `crews`, `voices` (los cuatro de #177 más dos). 0 silencia el bus. NaN o canal desconocido: aviso. |
| Método | `bind_computer(node) -> bool` | `feedback_cue_requested(&"hit"/&"miss")` → acierto/fallo; `attempt_requested` → botón. |
| Método | `bind_sawing(node) -> bool` | `word_resolved` → corte/sierra trabada; `meeting_finished` → victoria si aciertos > fallos (si `sawing_result_by_majority`). |
| Método | `bind_avatar(node) -> bool` | `interaction_triggered` → `play_interaction(kind)`. |
| Método | `bind_buttons(root) -> int` | Cada `BaseButton` bajo `root` hace clic al pulsarse. |
| Método | `has_cue`, `get_cue_ids`, `get_cue_bus`, `get_cue_players`, `get_play_count`, `get_last_cue` | Lectura (pruebas). |
| Export | `step_distance` (0.75 m), `max_polyphony` (4), `sawing_result_by_majority` (sí) | `# PROVISIONAL` |

### Ambiente y música (#186)

| Tipo | Firma | Uso |
|---|---|---|
| Señal | `stopify_state_changed(track_index: int, playing: bool)` | R1 la reenvía a `phone.set_stopify_state`. |
| Método | `set_place(place_id) -> bool` | `home`, `street`, `parking`, `office`, `d2`, `ntronix` (`# PROVISIONAL (R1/R3)`); `&""` silencia. Cada lugar tiene su bucle; D2 y Ntronix tienen música propia. |
| Método | `set_stage(stage_id) -> bool` | `freelancer`, `startup`, `enterprise`, `ending`. En la oficina: Startup lo-fi; Enterprise música corporativa en modo mayor y actividad, que no cambia nunca (ART-015). `ending` reemplaza todo por ambiente y música de cierre propios (ART-016). |
| Método | `set_working_employees(count)` | Más empleados: teclados más fuertes, una segunda capa desde `second_keys_layer_from` y más ventiladores (ART-014). |
| Método | `set_phone_level(level)`, `get_stopify_titles() -> PackedStringArray` | Cinco canciones con el celular 1; la 6 con el 2 y la 7 con el 3 (`# PROVISIONAL (R5)`). R1 pasa los títulos a `phone.set_stopify_tracks`. |
| Método | `play_stopify(index) -> bool`, `pause_stopify()`, `stop_stopify()`, `get_stopify_state()` | La música del lugar cede mientras suena Stopify y vuelve en pausa. Al acabar una canción sigue la siguiente. |
| Método | `bind_phone(node) -> bool` | `stopify_play_requested` → `play_stopify`; `stopify_pause_requested` → `pause_stopify`. |
| Método | `get_place`, `get_stage`, `get_working_employees`, `get_office_density`, `get_active_layers`, `get_layer_db`, `get_current_music`, `is_music_yielding`, `get_loop_player` | Lectura (pruebas, banco). |
| Export | `fade_seconds` (1.5), `full_density_employees` (12), `second_keys_layer_from` (4), `keys_quiet_db`/`keys_full_db`, `fans_quiet_db`/`fans_full_db` | `# PROVISIONAL (R5)` |

`play_interaction(&"portal")` suena a puerta. Los cinco tipos de AUD-002 existen: calle
(`amb_street`), pasos (`step`), puertas (`door`), computadores (`amb_fan`) y timbres
(`notification`). Los ambientes son grabaciones CC0 de Free SFX Library, mezcladas bajas
para no tapar la música ni los SFX; las de la casa y la calle quedan unos 2 a 3 dB debajo de
la música del lugar, para que se oigan con ella.

### Voces y subtítulos (#187)

| Tipo | Firma | Uso |
|---|---|---|
| Señal | `line_spoken(speaker: String, text: String, seconds: float)` | Empezó una línea (sin sonido). |
| Señal | `subtitle_requested(speaker: String, text: String, seconds: float)` | Solo con subtítulos activos; texto vacío = borrar. Conéctala a `subtitle_bar.show_line`. |
| Método | `speak(speaker, text, show_subtitle := true) -> float` | Sin sonido: los personajes ya no tienen voces (2026-12-08). Emite `line_spoken` y, con subtítulos, `subtitle_requested`; devuelve cuánto dura la línea (más texto, más tiempo). |
| Método | `set_subtitles_enabled(enabled)`, `is_subtitles_enabled()` | El ajuste de #177: apagado borra el subtítulo y las voces siguen. |
| Método | `set_cinematic(active: bool)` | Durante una animación callan el lugar y Stopify. |
| Método | `play_story_beat(cinematic_id, beat) -> bool` | Música del subtítulo `beat` según lo que siente la escena (`AudioCatalog.STORY_BEATS`). Los bucles `sto_*` de una historia duran lo mismo y el siguiente entra donde iba el anterior. Van bajos, para que se oigan encima las palabras. |
| Export | `syllable_interval` (0.12 s), `chars_per_syllable` (6), `min_syllables` (2), `max_syllables` (14) | Duración de una línea. `# PROVISIONAL (R5)` |

`bind_sawing` además observa el estado de El Aserrador (no tiene señal de línea): cada
frase nueva hace hablar a quien la dice, la respuesta hace hablar al jugador y la reacción a
quien reacciona. No pide subtítulo: esa pantalla muestra los suyos.

`subtitle_bar.tscn`: `show_line(speaker, text, seconds)`, `clear()`, `is_showing()`; se oculta
sola tras `seconds + hold_seconds` (1.5 s, `# PROVISIONAL`). Nombre en texto (no solo color).

Los `bind_*` conectan por nombre de señal (duck typing): no precargan escenas de otras
carpetas. Ningún sonido suena sin una llamada o una señal de su acción (AUD-004).

## Cues

`ui_click`, `ui_error`, `purchase`, `notification` (bus `Crews`; suena como parodia del aviso de chat de Teams), `hit`, `miss`,
`button_press`, `step` (cuatro variantes en rotación), `use_object`, `sit`, `stand`, `saw_cut`,
`saw_jam`, `saw_victory`, `saw_defeat`.

### Apps del celular

Crews, Mensajes y LinkedOut son parodias del sonido de la app real (mismo tipo de ritmo,
contorno, timbre y duración), sintetizadas aquí con tonos y tiempos propios. ScrollTok no
tiene cue (cambiar de clip es solo visual). Van por `SFX` (solo Crews tiene canal propio) y
`set_notifications_muted` no las calla. Conectarlas al celular es de R1:
`play_cue(&"<cue>")` cuando ocurra el evento; esta carpeta no toca `phone/`.

| Cue | App (parodia de) | Evento del celular | Suena como |
|---|---|---|---|
| `message_sent` | Mensajes (WhatsApp) | El jugador envía un mensaje. | Soplo que sube y un «pop» suave, 0,2 s. |
| `message_received` | Mensajes (WhatsApp) | Llega un mensaje al chat abierto. | Dos «blups» de burbuja, el segundo más agudo, 0,3 s. |
| `linkedout_notification` | LinkedOut (LinkedIn) | Llega un aviso de LinkedOut. | Campanita suave de dos notas, 0,5 s. |

Stopify no tiene cue: Spotify no tiene un sonido de interfaz característico que parodiar,
y lo que suena en Stopify son sus canciones.

## Pendiente para R1

- Instanciar `audio_director.tscn`, llamar a los `bind_*` y conectar
  `options_menu.volume_change_requested` a `set_channel_volume`.
- Llamar a `notify_walked` con la distancia del controlador, a `play_purchase_result` con la
  respuesta de la tienda y a `play_cue(&"notification")` cuando llegue un aviso de Crews.
- Llamar a `set_place` al cruzar una puerta, a `set_stage` al ascender o al empezar el
  desenlace, a `set_working_employees` cuando cambie el conteo y a `set_phone_level` al
  comprar un celular; reenviar `stopify_state_changed` al celular.
- Se puede llamar a `set_place` aunque el director ya haya salido del árbol (al liberar la
  escena): guarda el estado sin reproducir nada y no registra errores.
- Reenviar `subtitles_change_requested` de las opciones a `set_subtitles_enabled`, instanciar
  `subtitle_bar.tscn` en la interfaz y llamar a `speak` en compras y diálogos fuera de El Aserrador.
- Al cerrar el juego con un sonido en curso, Godot en headless o con `--write-movie` avisa
  «resources still in use at exit»: pasa igual con un solo `AudioStreamPlayer` en autoplay
  (es del controlador de audio falso del motor). Las escenas de esta carpeta no suenan solas.
