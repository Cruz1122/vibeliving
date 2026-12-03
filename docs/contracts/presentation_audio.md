# Contrato de módulo: presentation_audio

- Estado: **propuesto**
- Responsable de la implementación: **R4 (`@GuzGuz0208`): `game/presentation/audio/`**
- Consumidores conocidos: **R1 (`@Cruz1122`), composición en `game/app/` (instancia el director, conecta las escenas y aplica las preferencias de #153). Emisores enlazados por duck typing: pantalla del computador (#141), El Aserrador (#180), controlador FPS (#44), menús (#177).**
- Aprobación técnica: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`); R5 (`@altamayo02`) para la mezcla, los valores provisionales y el registro de derechos (#150)**
- Referencia de diseño: **GDD 1.1.0 §4.1, §4.5, §4.8, §5.2, Tabla 34, p. 40-42. Requisitos AUD-003, AUD-004, AST-040, ART-005, ART-008, ART-009.**
- Issues: [#185](https://github.com/Cruz1122/vibeliving/issues/185) (`R4-45`) y la parte de sonido de [#25](https://github.com/Cruz1122/vibeliving/issues/25).

## Responsabilidad única

`audio_director.tscn` **reproduce** los sonidos del juego cuando se lo piden: una llamada a un método o una señal de una escena enlazada. No decide nada: no sabe si un intento acierta, si una compra se acepta ni quién gana una reunión. Todo el audio es propio, sintetizado por `assets_src/make_sounds.py` (determinista, sin muestras de terceros ni IA), y está registrado en `assets/LICENSES.md`.

**Fuera de alcance:**
- Guardar y cargar las preferencias de volumen (R1, #153). Aquí solo se aplican.
- Decidir aciertos, compras o resultados de reuniones (R2).
- Ambiente, música y Stopify (#186). Voces y subtítulos (#187).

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
| `Voices` | `Master` | `&"voices"` |

Todo efecto sale por `SFX`; la notificación de Crews va por `Crews`, que envía a `SFX`, así que bajar `crews` no toca nada más (UIX-015). Los canales `master`, `music`, `sfx` y `crews` son los que emite el menú de opciones (#177); `ambience` y `voices` no tienen deslizador y quedan en 1.0 salvo que R1 los mande. `# PROVISIONAL (R1: disposición final de #153)`

### Métodos públicos (nodo raíz)

| Firma | Quién llama | Descripción |
|---|---|---|
| `play_cue(cue: StringName) -> bool` | R1 | Suena el cue. Desconocido: `push_warning` y `false`. La notificación con Crews silenciado: `false`, sin sonido. Los cues con variantes (`step`) rotan en orden, nunca al azar. |
| `play_purchase_result(accepted: bool) -> bool` | R1 | Junto a `shop.show_purchase_result`: caja registradora si R2 aceptó, aviso de error si no. **Nunca** con la intención `purchase_requested`. |
| `play_meeting_result(won: bool) -> bool` | R1 | Victoria o derrota de El Aserrador según el veredicto de R2. |
| `play_interaction(interaction_kind: StringName) -> bool` | R1 o `bind_avatar` | `workstation`, `seat`, `meeting` → sentarse; `device`, `consumable`, `leisure`, `sleep` → usar objeto. Otros tipos: silencio y `false`. `# PROVISIONAL (R1/R3: tipos de interacción)` |
| `notify_walked(distance: float) -> void` | R1 (cada frame) | Metros caminados desde la llamada anterior. Suena un paso cada `step_distance`. `0`, negativo o NaN: silencio. |
| `reset_steps() -> void` | R1 | Olvida el paso a medias (tras sentarse, cruzar una puerta o teletransportar). |
| `set_notifications_muted(muted: bool) -> void` / `is_notifications_muted() -> bool` | R1 | El silencio del celular (decidido por R1/R2). Los demás sonidos siguen. |
| `apply_volumes(volumes: Dictionary) -> int` | R1 (#153) | Lineal 0.0-1.0 por canal; devuelve cuántos aplicó. Claves `StringName` o `String`. 0.0 silencia el bus; mayor que 1 se recorta. |
| `set_channel_volume(channel: StringName, value: float) -> bool` / `get_channel_volume(channel) -> float` | R1 (conecta `options_menu.volume_change_requested`) | Un canal. Canal desconocido o NaN: aviso y `false`, sin cambios. |
| `bind_computer(node: Object) -> bool` | R1 | `feedback_cue_requested(&"hit"/&"miss")` → acierto o fallo; `attempt_requested(indicator_position)` → pulsar el botón. `false` si el nodo no tiene ninguna de las dos señales. Enlazar dos veces no duplica. |
| `bind_sawing(node: Object) -> bool` | R1 | `word_resolved(meeting_id, line_index, hit)` → corte o sierra trabada; `meeting_finished(meeting_id, hits, misses)` → victoria si `hits > misses` (si `sawing_result_by_majority`). |
| `bind_avatar(node: Object) -> bool` | R1 | `interaction_triggered(interactable_id, interaction_kind, target)` → `play_interaction(interaction_kind)`. |
| `bind_buttons(root: Node) -> int` | R1 | Cada `BaseButton` bajo `root` (incluido) hace clic al pulsarse. Devuelve cuántos enlazó; los botones creados después necesitan otra llamada. |
| `has_cue`, `get_cue_ids`, `get_cue_bus`, `get_cue_players`, `get_play_count`, `get_last_cue` | Pruebas | Lectura. |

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
| `scrolltok_swipe` | `SFX` | ScrollTok cambia de clip (parodia del deslizar de TikTok). R1 lo llama desde el celular. Stopify no tiene cue: Spotify no tiene sonido de interfaz característico. |
| `hit`, `miss` | `SFX` | Resultado de vibecoding. |
| `button_press` | `SFX` | El avatar pulsa el botón (Enter en el computador). |
| `step` (4 variantes) | `SFX` | Pasos. |
| `use_object`, `sit` | `SFX` | Usar un objeto, sentarse. |
| `saw_cut`, `saw_jam`, `saw_victory`, `saw_defeat` | `SFX` | El Aserrador: acierto, fallo, reunión ganada o perdida (#25). |

### Exports (todos `# PROVISIONAL`)

`step_distance = 0.75` (R5: largo del paso), `max_polyphony = 4` (R5: mezcla), `sawing_result_by_majority = true` (R2: quién gana una reunión; el GDD fija 2 de 3 y 3 de 5, es decir, mayoría). La ganancia de cada cue (`gain_db`) está en `scripts/audio_catalog.gd` (R5: mezcla).

## Salidas, eventos y señales

| Señal | Se emite cuando | Notas |
|---|---|---|
| `cue_played(cue: StringName)` | Un cue acaba de sonar. | Registros y pruebas. No se emite si el cue no sonó. |

## Invariantes

1. **Ningún sonido sin su causa (AUD-004).** El director no suena solo: ni `autoplay`, ni temporizadores propios. Solo suena por una llamada o una señal enlazada.
2. Los sonidos de interfaz son cortos (≤ 1.5 s) y distinguibles; acierto, error, compra y notificación difieren en duración o brillo (AUD-003, lo verifica una prueba).
3. Todo efecto sale por `SFX` (directo o a través de `Crews`).
4. Cada archivo de audio tiene origen y licencia en `assets/LICENSES.md` y su suma en `assets_src/checksums.sha256`; `make_sounds.py --check` regenera y compara los bytes.
5. Sin autoloads, sin rutas `/root/...`, sin referencias a `res://game/<otro_modulo>/`.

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

## Pruebas de aceptación

`game/presentation/audio/tests/test_audio_sfx.gd` y `test_audio_assets.gd`:

- [x] **Caso normal:** los buses existen y enrutan bien; los volúmenes se aplican y se leen; cada cue tiene sonido corto por `SFX`; acierto, error, compra y notificación difieren; cada señal enlazada suena una vez su cue.
- [x] **Casos límite:** nada suena al iniciar ni al enlazar; cue, canal o NaN inválidos rechazados; paso quieto o a medias en silencio; Crews silenciado; enlazar dos veces no duplica; el banco de pruebas cabe en 1920×1080, 2520×1080 y 1920×1200.
- [x] **Recursos:** cada archivo existe, pesa lo previsto (< 10 MiB), está en `LICENSES.md` y coincide con su suma; `make_sounds.py --check` da los mismos bytes.
- [x] **El módulo se usa sin la escena principal:** `audio_director.tscn` y `audio_playground.tscn` abren solas.
- [ ] **Compatible con los consumidores actuales:** pendiente de R1 (#153 y la composición).

## Qué debe hacer R1

- Instanciar `audio_director.tscn` una vez y llamar a `bind_computer`, `bind_sawing`, `bind_avatar` y `bind_buttons` con las escenas que compone.
- Conectar `options_menu.volume_change_requested` (y los reenvíos de pausa y título) a `set_channel_volume`, y aplicar lo guardado con `apply_volumes`.
- Llamar a `notify_walked` con la distancia del controlador, a `play_purchase_result` con la respuesta de la tienda, a `play_cue(&"notification")` al llegar un aviso de Crews y a `set_notifications_muted` con el silencio del celular.

## Revisión y firma de consumidores

| Rol | Persona | Responsabilidad | Estado |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Aprobación técnica; buses de #153, composición y llamadas | Pendiente de revisión |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Veredicto de compras y reuniones | Pendiente de revisión |
| R5 (Diseño / QA) | `@altamayo02` | Mezcla y valores provisionales; registro de derechos (#150) | Pendiente de revisión |
