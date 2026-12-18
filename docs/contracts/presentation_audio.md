# Contrato de módulo: presentation_audio

- Estado: **propuesto**
- Responsable de la implementación: **R4 (`@GuzGuz0208`): `game/presentation/audio/`**
- Consumidores conocidos: **R1 (`@Cruz1122`), composición en `game/app/` (instancia el director, conecta las escenas y aplica las preferencias de #153). Emisores enlazados por duck typing: pantalla del computador (#141), El Aserrador (#180), controlador FPS (#44), menús (#177).**
- Aprobación técnica: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`); R5 (`@altamayo02`) para la mezcla, los valores provisionales y el registro de derechos (#150)**
- Referencia de diseño: **GDD 1.1.0 §2.8, §4.1, §4.5, §4.6 (Tabla 35), §4.8, §5.2, Tabla 34, p. 40-42. Requisitos AUD-001 a AUD-004, AST-039, AST-040, AST-042, ART-005, ART-007, ART-008, ART-009, ART-014, ART-015, ART-016, AST-041, ASE-005.**
- Issues: [#185](https://github.com/Cruz1122/vibeliving/issues/185) (`R4-45`), la parte de sonido de [#25](https://github.com/Cruz1122/vibeliving/issues/25), [#186](https://github.com/Cruz1122/vibeliving/issues/186) (`R4-46`) y [#187](https://github.com/Cruz1122/vibeliving/issues/187) (`R4-47`).

## Responsabilidad única

`audio_director.tscn` **reproduce** los sonidos del juego cuando se lo piden: una llamada a un método o una señal de una escena enlazada. También mantiene el ambiente y la música del lugar y la etapa que R1 le indica, reproduce Stopify y pide el subtítulo de cada línea hablada (los personajes no tienen voz). `subtitle_bar.tscn` muestra ese subtítulo. No decide nada: no sabe si un intento acierta, si una compra se acepta, quién gana una reunión, dónde está el jugador ni cuántos empleados trabajan. El audio es propio (sintetizado por `assets_src/make_sounds.py`) o grabaciones CC0/CC-BY; cada archivo está registrado en `assets/LICENSES.md`.

**Fuera de alcance:**
- Guardar y cargar las preferencias de volumen (R1, #153). Aquí solo se aplican.
- Decidir aciertos, compras o resultados de reuniones (R2).
- Saber el lugar, la etapa, los empleados trabajando o el nivel del celular (R1/R2 los mandan).
- La lista visible de Stopify en el celular (#16): R1 le pasa los títulos de aquí.
- El texto de los diálogos (R5) y guardar el ajuste de subtítulos (R1, #153/#177).
- Los subtítulos de El Aserrador: esa pantalla muestra los suyos (#180); aquí solo se emite `line_spoken`.
- Doblaje con actores.

## Entradas

### Escena

| Elemento | Valor |
|---|---|
| Escena pública | `res://game/presentation/audio/audio_director.tscn` |
| Tipo del nodo raíz | `Node`, `process_mode = ALWAYS` (los clics del menú de pausa suenan con el árbol en pausa). |
| Montaje | R1 la instancia **una sola vez** en la composición (sin autoload). |
| Dependencias para abrir | Ninguna: abre sola y en silencio. |

### Buses (stub de #153)

Al entrar al árbol, `ensure_buses()` crea por código los buses que falten (idempotente; no toca `project.godot` ni `default_bus_layout`):

| Bus | Envía a | Canal de volumen |
|---|---|---|
| `Master` | — | `&"master"` |
| `Music` | `Master` | `&"music"` |
| `Ambience` | `Master` | `&"ambience"` |
| `SFX` | `Master` | `&"sfx"` |
| `Crews` | `SFX` | `&"crews"` |
| `Voices` | `SFX` | `&"voices"` |

Todo efecto sale por `SFX`; la notificación de Crews va por `Crews`, que envía a `SFX`, así que bajar `crews` no toca nada más (UIX-015). `Voices` también envía a `SFX`; hoy nada suena por ahí. Los canales `master`, `music`, `ambience`, `sfx` y `crews` son los que emite el menú de opciones; `voices` no tiene deslizador y queda en 1.0 salvo que R1 lo mande. `# PROVISIONAL (R1: disposición final de #153)`

### Métodos públicos (nodo raíz)

| Firma | Quién llama | Descripción |
|---|---|---|
| `play_cue(cue: StringName, world_position: Variant = null) -> bool` | R1 | Suena el cue. Si se proporciona un `Vector3`, el sonido se reproduce en esa posición con atenuación por distancia, en un grupo acotado de `AudioStreamPlayer3D` (`POSITIONAL_POOL_SIZE` = 8) que se reutiliza: pasado el límite, el cue nuevo toma el jugador cuyo cue empezó antes (nunca el que acaba de empezar). Desconocido: `push_warning` y `false`. La notificación con Crews silenciado: `false`, sin sonido. Los cues con variantes (`step`) rotan en orden, nunca al azar. |
| `play_purchase_result(accepted: bool) -> bool` | R1 | Junto a `shop.show_purchase_result`: caja registradora si R2 aceptó, aviso de error si no. **Nunca** con la intención `purchase_requested`. |
| `play_meeting_result(won: bool) -> bool` | R1 | Victoria o derrota de El Aserrador según el veredicto de R2. |
| `play_interaction(interaction_kind: StringName) -> bool` | R1 o `bind_avatar` | `workstation`, `seat`, `meeting` → sentarse; `stand` → levantarse; `device`, `consumable`, `leisure`, `sleep` → usar objeto; `portal` → puerta. Otros tipos: silencio y `false`. `# PROVISIONAL (R1/R3: tipos de interacción)` |
| `notify_walked(distance: float) -> void` | R1 (cada frame) | Metros caminados desde la llamada anterior. Suena un paso cada `step_distance`, como máximo 2 por llamada (`MAX_STEPS_PER_NOTIFICATION`); el resto de una distancia grande (salto, teletransporte) se descarta. `0`, negativo o NaN: silencio. |
| `reset_steps() -> void` | R1 | Olvida el paso a medias (tras sentarse, cruzar una puerta o teletransportar). |
| `set_notifications_muted(muted: bool) -> void` / `is_notifications_muted() -> bool` | R1 | El silencio del celular (decidido por R1/R2). Los demás sonidos siguen. |
| `apply_volumes(volumes: Dictionary) -> int` | R1 (#153) | Lineal 0.0-1.0 por canal; devuelve cuántos aplicó. Claves `StringName` o `String`. 0.0 silencia el bus; mayor que 1 se recorta. |
| `set_channel_volume(channel: StringName, value: float) -> bool` / `get_channel_volume(channel) -> float` | R1 (conecta `options_menu.volume_change_requested`) | Un canal. Canal desconocido o NaN: aviso y `false`, sin cambios. |
| `bind_computer(node: Object) -> bool` | R1 | `feedback_cue_requested(&"hit"/&"miss")` → acierto o fallo; `attempt_requested(indicator_position, crossing_index)` → pulsar el botón (acepta también la señal de un argumento). `false` si el nodo no tiene ninguna de las dos señales. Enlazar dos veces no duplica. |
| `bind_sawing(node: Object) -> bool` | R1 | `word_resolved(meeting_id, line_index, hit)` → corte o sierra trabada; `meeting_finished(meeting_id, hits, misses)` → victoria si `hits > misses` (si `sawing_result_by_majority`). |
| `bind_avatar(node: Object) -> bool` | R1 | `interaction_triggered(interactable_id, interaction_kind, target)` → `play_interaction(interaction_kind)`. |
| `bind_buttons(root: Node) -> int` | R1 | Cada `BaseButton` bajo `root` (incluido) hace clic al pulsarse. Devuelve cuántos enlazó; los botones creados después necesitan otra llamada. |
| `has_cue`, `get_cue_ids`, `get_cue_bus`, `get_cue_players`, `get_play_count`, `get_last_cue` | Pruebas | Lectura. |

### Ambiente, música y Stopify (#186)

| Firma | Quién llama | Descripción |
|---|---|---|
| `set_place(place_id: StringName) -> bool` | R1 (al cruzar un límite de zona) | `home`, `street`, `parking`, `office`, `startup_office`, `enterprise_office`, `d2`, `ntronix`. Las oficinas físicas usan música por edificio, independientemente de la etapa de la partida. D2 y Ntronix tienen música propia; la calle no tiene música. `&""` silencia el lugar. Id desconocido: aviso, `false`, sin cambios. |
| `set_stage(stage_id: StringName) -> bool` | R1 (al ascender o al empezar el desenlace) | `freelancer`, `startup`, `enterprise` (ids de los datos de balance) y `ending`. En la oficina: Startup, lo-fi; Enterprise, música corporativa en modo mayor más actividad de empleados, sin cambio alguno al acercarse el final (ART-015). `ending` reemplaza todo por un ambiente y una música de cierre propios, esté donde esté el jugador (ART-016). |
| `set_working_employees(count: int) -> void` | R1 (con el conteo de R2) | En la oficina, más empleados = teclados más fuertes, una segunda capa desde `second_keys_layer_from` y ventiladores más fuertes (ART-014). Negativo se recorta a 0. No afecta a otros lugares. |
| `set_phone_level(level: int) -> void` | R1 (al comprar un celular) | 1 = básico. Si la canción que suena deja de estar disponible, se detiene. |
| `get_stopify_titles() -> PackedStringArray` | R1 | Títulos que lista Stopify con el celular actual: cinco con el 1, seis con el 2, siete con el 3. R1 los pasa a `phone.set_stopify_tracks`. `# PROVISIONAL (R5: títulos y desbloqueos)` |
| `play_stopify(track_index: int) -> bool` | R1 o `bind_phone` | Suena la canción; la misma en pausa se reanuda. Fuera de rango: aviso y `false`. La música del lugar cede mientras suena y vuelve en pausa. Al acabar una canción sigue la siguiente. |
| `pause_stopify() -> void` / `stop_stopify() -> void` | R1 o `bind_phone` | Pausa (se puede reanudar) o detiene. |
| `get_stopify_state() -> Dictionary` | R1, pruebas | `{track, playing, titles}`. |
| `bind_phone(node: Object) -> bool` | R1 | `stopify_play_requested(track_index)` → `play_stopify`; `stopify_pause_requested()` → `pause_stopify`. |
| `get_place`, `get_stage`, `get_working_employees`, `get_office_density`, `get_active_layers`, `get_layer_db`, `get_current_music`, `is_music_yielding`, `get_loop_player` | Pruebas, banco | Lectura del paisaje sonoro. |

Los bucles de ambiente van por `Ambience` y la música (lugar y Stopify) por `Music`. Cada cambio de lugar, etapa o música se funde en `fade_seconds`.

### Subtítulos (#187; sin voces desde 2026-12-08)

| Firma | Quién llama | Descripción |
|---|---|---|
| `speak(speaker: String, text: String, show_subtitle: bool = true) -> float` | R1 (compras, diálogos), `bind_sawing` | Calcula la duración de la línea (`ceil(len / chars_per_syllable)` acotado entre `min_syllables` y `max_syllables`, por `syllable_interval`, más 0.2 s), emite `line_spoken` y, si los subtítulos están activos y `show_subtitle`, `subtitle_requested`. No suena nada. Sin hablante: aviso y `0.0`. Devuelve los segundos de la línea. |
| `set_subtitles_enabled(enabled: bool) -> void` / `is_subtitles_enabled() -> bool` | R1 (reenvía `subtitles_change_requested` de #177) | Apagado: no se piden subtítulos y se borra el visible (`subtitle_requested("", "", 0.0)`); Por defecto, activados. |
| `set_cinematic(active: bool) -> void` | R1 (al empezar y terminar una animación) | Mientras dura callan el ambiente y la música del lugar y la canción de Stopify; al terminar vuelven. El desenlace (`set_stage(&"ending")`) conserva su sonido. |
| `play_story_beat(cinematic_id: StringName, beat: int) -> bool` | R1 (en cada `beat_changed` de la introducción y del cuento) | Pone el bucle de ese subtítulo (`AudioCatalog.STORY_BEATS`) con un fundido, en la misma posición del anterior. Un índice mayor que la lista conserva el último. `false` sin animación activa o sin música para ese id. |

`bind_sawing(node)` además observa el estado de solo lectura de El Aserrador (`get_phase_name`, `get_line_index`, `get_active_speaker`, `get_subtitle_text`, `get_reaction_text`), porque no tiene señal de inicio de línea: cada frase nueva hace hablar a quien la dice, la respuesta hace hablar al jugador y la reacción a quien reacciona. Lo hace con `show_subtitle = false`. Guarda una referencia débil: una reunión liberada se ignora.

### Escena `subtitle_bar.tscn`

| Elemento | Valor |
|---|---|
| Escena | `res://game/presentation/audio/subtitle_bar.tscn`: `Control` a pantalla completa que ignora el ratón, con el tema compartido. |
| Montaje | R1 la añade a `PresentationMount` y conecta `director.subtitle_requested` a `show_line`. |
| `show_line(speaker: String, text: String, seconds: float) -> void` | Muestra quién habla (texto en negrita, no solo color) y qué dice, abajo al centro, sobre un panel oscuro con borde. Se oculta sola tras `seconds + hold_seconds`. Texto vacío: borra. |
| `set_ui_scale(ui_scale: float) -> void` | Escala el texto con la opción «Escala del HUD» (nunca por debajo de 24 px). R1 la llama al cargar y al cambiar la opción. |
| `clear()`, `is_showing()`, `get_speaker_text()`, `get_line_text()`, `get_panel_rect()` | Borrar y lectura (pruebas). |
| Exports `# PROVISIONAL (R5)` | `hold_seconds = 1.5`, `max_width = 1200`, `font_size = 30`. |

Los `bind_*` conectan por nombre de señal (duck typing): no precargan escenas de otras carpetas.

### Cues

| Cue | Bus | Causa |
|---|---|---|
| `ui_click` | `SFX` | Pulsar un botón de interfaz. |
| `ui_error` | `SFX` | Acción rechazada (compra sin saldo, bloqueada). |
| `purchase` | `SFX` | Compra aceptada. |
| `notification` | `Crews` | Llega un aviso de Crews. |
| `message_sent` | `SFX` | Mensajes: el jugador envía un mensaje (parodia del envío de WhatsApp). R1 lo llama desde el celular. |
| `message_received` | `SFX` | Mensajes: llega un mensaje al chat abierto (parodia del tono de WhatsApp). R1 lo llama desde el celular. |
| `linkedout_notification` | `SFX` | Llega un aviso de LinkedOut (parodia del de LinkedIn). R1 lo llama desde el celular; `set_notifications_muted` no lo calla. |
| `hit`, `miss` | `SFX` | Resultado de vibecoding. |
| `button_press` | `SFX` | El avatar pulsa el botón (Enter en el computador). |
| `step` (4 variantes) | `SFX` | Pasos. |
| `use_object`, `sit`, `stand` | `SFX` | Usar un objeto, sentarse, levantarse. |
| `saw_cut`, `saw_jam`, `saw_victory`, `saw_defeat` | `SFX` | El Aserrador: acierto, fallo, reunión ganada o perdida (#25). |
| `door` | `SFX` | Cruzar una puerta (`play_interaction(&"portal")`, #186). |

Los cinco tipos de AUD-002 existen: calle (`amb_street`), pasos (`step`), puertas (`door`), computadores (`amb_fan`) y timbres (`notification`).

### Exports (todos `# PROVISIONAL`)

`step_distance = 0.75` (R5: largo del paso), `max_polyphony = 4` (R5: mezcla), `sawing_result_by_majority = true` (R2: quién gana una reunión; el GDD fija 2 de 3 y 3 de 5, es decir, mayoría). La ganancia de cada cue y de cada bucle (`gain_db`) está en `scripts/audio_catalog.gd` (R5: mezcla).

De #187 (R5): `syllable_interval = 0.12`, `chars_per_syllable = 6`, `min_syllables = 2`, `max_syllables = 14`.

De #186 (R5): `fade_seconds = 1.5`, `full_density_employees = 12`, `second_keys_layer_from = 4`, `keys_quiet_db = -2` (con un empleado el teclado ya suena 6 dB sobre el murmullo de la oficina tranquila), `keys_full_db = 0`, `fans_quiet_db = -6`, `fans_full_db = 4`.

## Salidas, eventos y señales

| Señal | Se emite cuando | Notas |
|---|---|---|
| `cue_played(cue: StringName)` | Un cue acaba de sonar. | Registros y pruebas. No se emite si el cue no sonó. |
| `stopify_state_changed(track_index: int, playing: bool)` | Stopify empezó, pausó, cambió o detuvo una canción (`-1` = ninguna). | R1 la reenvía a `phone.set_stopify_state(track_index, playing)`. |
| `line_spoken(speaker: String, text: String, seconds: float)` | Empezó una línea con su vocalización. | Se emite con subtítulos activos o no. |
| `subtitle_requested(speaker: String, text: String, seconds: float)` | Una línea pide subtítulo y los subtítulos están activos; o se apagaron (texto vacío = borrar). | R1 la conecta a `subtitle_bar.show_line`. |

## Invariantes

1. **Ningún sonido sin su causa (AUD-004).** El director no suena solo: ni `autoplay`, ni temporizadores propios. Solo suena por una llamada o una señal enlazada.
2. Los sonidos de interfaz son cortos (≤ 1.5 s) y distinguibles; acierto, error, compra y notificación difieren en duración o brillo (AUD-003, lo verifica una prueba).
3. Todo efecto sale por `SFX` (directo o a través de `Crews`).
4. Cada archivo de audio tiene origen y licencia en `assets/LICENSES.md` y su suma en `assets_src/checksums.sha256`; `make_sounds.py --check` regenera y compara los bytes.
5. Sin autoloads, sin rutas `/root/...`, sin referencias a `res://game/<otro_modulo>/`.
6. Sin lugar no hay ambiente ni música: el paisaje sonoro solo cambia con `set_place`, `set_stage`, `set_working_employees` y Stopify.
   Fuera del árbol (p. ej. mientras R1 libera la escena y un cuarto aún avisa `player_left_room`) el director acepta las llamadas y guarda el estado, pero no reproduce nada (`play_cue` devuelve `false`); si vuelve al árbol, los bucles activos arrancan de nuevo.
7. La música de Enterprise es siempre la misma pista brillante en modo mayor: ningún estado del juego la cambia antes del desenlace (ART-015). El desenlace tiene ambiente y música propios (ART-016).
8. Las canciones de Stopify son composiciones propias; las cinco de referencia del GDD (música hecha con IA) no están aprobadas por R5 (#150) y no se incluyen.
9. **Sin voces (ASE-005).** Los personajes no tienen voz; toda línea hablada se muestra como subtítulo.

## Dependencias permitidas

- `res://game/presentation/theme/` (solo el banco de pruebas) y lo integrado en Godot.
- `AudioServer` para crear buses y aplicar volúmenes (stub de #153, descartable cuando R1 publique la disposición de buses).

## Ciclo de vida

1. **Creación:** R1 instancia `audio_director.tscn` una vez; al entrar al árbol crea los buses que falten y sus reproductores.
2. **Configuración / inyección:** R1 llama a `apply_volumes` con las preferencias guardadas y a los `bind_*` con las escenas que compone.
3. **Uso:** las señales enlazadas suenan solas; R1 llama a `notify_walked`, `play_purchase_result`, `play_cue(&"notification")` y `set_notifications_muted` según el juego.
4. **Liberación:** al liberar el director, Godot desconecta sus señales; al liberar una escena enlazada, también.

## Errores y fallos

| Condición | Comportamiento | Respuesta del consumidor |
|---|---|---|
| Cue desconocido | `push_warning`, `false`, silencio. | Revisar el id. |
| Canal desconocido o volumen NaN | `push_warning`, `false`, sin cambios. | Revisar el canal. |
| `bind_*` con `null` o un nodo sin las señales | `false`, nada se conecta. | Revisar qué escena se pasó. |
| Notificación con Crews silenciado | `false`, silencio (es lo esperado). | — |
| Lugar o etapa desconocidos | `push_warning`, `false`, el paisaje sonoro no cambia. | Revisar el id. |
| Canción fuera de la lista del celular actual | `push_warning`, `false`, sigue lo que sonaba. | Usar `get_stopify_titles()`. |
| `speak` sin hablante | `push_warning`, `0.0`, sin subtítulo. | Mandar el nombre del personaje. |

## Pruebas de aceptación

`game/presentation/audio/tests/test_audio_sfx.gd`, `test_audio_ambience_music.gd`, `test_audio_voices.gd` y `test_audio_assets.gd`:

- [x] **Subtítulos (#187):** no hay archivos de voz; `speak` devuelve una duración acotada; con subtítulos activos se pide el subtítulo con su hablante y apagados se borra; la barra se ve dentro de 1920×1080, 2520×1080 y 1920×1200 y se oculta sola; El Aserrador emite cada frase, la respuesta y la reacción, y una reunión liberada se ignora.

- [x] **Ambiente y música (#186):** cada lugar tiene su bucle; D2 y Ntronix suenan distinto; la oficina se hace más densa con cada empleado; Enterprise no cambia de música con ningún conteo; el desenlace tiene lo suyo en cualquier lugar; Stopify lista 5, 6 o 7 canciones según el celular, la música del lugar cede y vuelve, un celular menor detiene una canción extra; los bucles se repiten solos y las canciones terminan; las fundidas llegan a su nivel y detienen lo que sale.

- [x] **Caso normal:** los buses existen y enrutan bien; los volúmenes se aplican y se leen; cada cue tiene sonido corto por `SFX`; acierto, error, compra y notificación difieren; cada señal enlazada suena una vez su cue.
- [x] **Casos límite:** nada suena al iniciar ni al enlazar; cue, canal o NaN inválidos rechazados; paso quieto o a medias en silencio; Crews silenciado; enlazar dos veces no duplica; el banco de pruebas cabe en 1920×1080, 2520×1080 y 1920×1200.
- [x] **Recursos:** cada archivo existe, pesa lo previsto (< 10 MiB), está en `LICENSES.md` y coincide con su suma; `make_sounds.py --check` da los mismos bytes.
- [x] **El módulo se usa sin la escena principal:** `audio_director.tscn` y `audio_playground.tscn` abren solas.
- [ ] **Compatible con los consumidores actuales:** pendiente de R1 (#153 y la composición).

## Qué debe hacer R1

- Instanciar `audio_director.tscn` una vez y llamar a `bind_computer`, `bind_sawing`, `bind_avatar` y `bind_buttons` con las escenas que compone.
- Conectar `options_menu.volume_change_requested` (y los reenvíos de pausa y título) a `set_channel_volume`, y aplicar lo guardado con `apply_volumes`.
- Llamar a `notify_walked` con la distancia del controlador, a `play_purchase_result` con la respuesta de la tienda, a `play_cue(&"notification")` al llegar un aviso de Crews y a `set_notifications_muted` con el silencio del celular.
- Llamar a `set_place` al cruzar una puerta, a `set_stage` al ascender y al empezar el desenlace, a `set_working_employees` cuando cambie el conteo y a `set_phone_level` al comprar un celular.
- Pasar `get_stopify_titles()` a `phone.set_stopify_tracks`, llamar a `bind_phone(phone)` y reenviar `stopify_state_changed` a `phone.set_stopify_state`.
- Añadir `subtitle_bar.tscn` a `PresentationMount`, conectar `subtitle_requested` a `show_line`, reenviar `subtitles_change_requested` (opciones, pausa, título) a `set_subtitles_enabled` y llamar a `speak` en las compras y los diálogos fuera de El Aserrador.

## Revisión y firma de consumidores

| Rol | Persona | Responsabilidad | Estado |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Aprobación técnica; buses de #153, composición y llamadas | Pendiente de revisión |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Veredicto de compras y reuniones | Pendiente de revisión |
| R5 (Diseño / QA) | `@altamayo02` | Mezcla y valores provisionales; registro de derechos (#150) | Pendiente de revisión |
