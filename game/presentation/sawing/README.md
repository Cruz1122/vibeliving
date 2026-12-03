# El Aserrador (R4-19, #24)

Minijuego de las reuniones (GCD «Sawing meetings», figura 5, rediseño del equipo del 18/11/2026). El juego 3D sigue visible y abajo aparece la franja en pixel art del mock, en primera persona: dos manos con una sierra de dos mangos cortando un tronco, con un bosque detrás. Los personajes de la mesa dicen frases que terminan en «…» sin la última palabra (siempre de software). Las letras de esa palabra **aparecen una a una, con un fundido, en puntos distintos de la pantalla**: al escribir una aparece la siguiente. El jugador **interrumpe escribiéndolas todas** antes de que se acabe el tiempo. Cada letra es un golpe de sierra y cada acierto corta una madera. Una letra equivocada o el tiempo agotado cuentan como fallo, y el jugador suelta una palabra sin relación.

Contrato propuesto: `docs/contracts/presentation_sawing.md` (#23, PR #90). **Las frases son de R5; los tiempos y las consecuencias (precio, perder el proyecto, calidad, relación con el cliente), de R2.**

| Escena | Uso |
|---|---|
| `sawing_minigame.tscn` | **Pública.** Overlay a pantalla completa que solo bloquea el ratón en la franja. La franja ocupa el 26,7 % inferior (240/901, como el mock; escala x4 exacta a 1080p) `# PROVISIONAL (R5: alto de la franja)`; los bocadillos van justo encima, sobre el 3D. Abre sola, en espera. |
| `sawing_meeting_backdrop.tscn` | **Solo del playground y las demos.** La reunión en 3D detrás del minijuego, con los modelos de R3 inyectados (ver «Reunión 3D del playground»). En el juego, el mundo 3D lo pone R3 y los personajes y sus reacciones R1 (#173); el minijuego no depende de esta escena. |
| `sawing_playground.tscn` | Prueba aislada: **tipo de reunión** (tomar proyecto o daily: 3 frases de 8 s; recuperación de retraso: 5 frases de 5 s, GDD 1.1.0 tabla 15), frases y segundos por frase editables, «gana con» (hace de R2 solo para el registro) y registro de señales. Las frases de relleno se barajan en cada reunión. Durante la reunión el formulario se oculta para ver toda la pantalla; **F11** alterna pantalla completa. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/sawing/sawing_playground.tscn` (añade `--fullscreen` para abrir en pantalla completa)

## API (raíz)

| Método / señal | Descripción |
|---|---|
| `start_meeting(meeting_id, context, lines, phrase_count, seconds_per_phrase)` | `context`: `&"project_meeting"` (accionistas o interlocutor comercial) o `&"daily"` (empleados). `lines`: diccionarios `{speaker, text, word, blurt?}` en orden; se juegan las `phrase_count` primeras válidas. Cada frase tiene `seconds_per_phrase` segundos, sea cual sea su largo (normal 3 × 8 s, recuperación 5 × 5 s; los manda R1 con los valores de R2). Sin valores por defecto. Si ya hay una reunión, la cancela con `&"system"`. |
| `cancel_meeting()` | Emite `meeting_cancelled(id, &"system")`. Sin efecto en espera. |
| `type_letter(letter)` | Una letra escrita. La usan los eventos de teclado y las pruebas. |
| `advance(seconds)` | Avanza el tiempo partiendo el paso en cada cambio de fase, así el resultado no depende del frame rate. `_process` lo llama. |
| `word_resolved(meeting_id, line_index, hit)` | Al terminar cada palabra, en orden. |
| `meeting_finished(meeting_id, hits, misses)` | Tras la última frase y el resumen. Una sola vez. |
| `meeting_cancelled(meeting_id, reason)` | `&"player"` (Esc) o `&"system"`. Nunca va seguido de `meeting_finished`. |
| `reaction_requested(meeting_id, line_index, hit)` | Tras cada respuesta, justo después de `word_resolved`: pide la reacción de los interlocutores. R1 la reproduce en los personajes 3D (#173, `play_reaction(reaction_id)`) y puede devolver su subtítulo. |
| `show_reaction(meeting_id, line_index, reaction_id, text = "")` | Subtítulo de esa reacción: `text` si llega; si no, un rótulo según `reaction_id` (`awkward_silence`, `looks`, `question`, `indifferent`). Se ignora si no es la respuesta en pantalla. |

Lectura (R1 y pruebas): `get_subtitle_speaker()`, `get_subtitle_text()`, `get_interlocutors()`, `get_active_speaker()`, `get_reaction_speaker()`, `get_reaction_text()`, `get_time_left()`, `get_word_seconds()`, `get_shown_letters()`.

## Reglas provisionales

| Tema | Valor provisional | Dónde |
|---|---|---|
| Comparación | Sin mayúsculas ni tildes (`á` = `a`); la `ñ` cuenta como letra; se ignoran las teclas que no son letras o números. | `normalize()` |
| Letra equivocada | Fallo inmediato. | Del diseño |
| Tiempo por frase | El que llega en `seconds_per_phrase` (la vista no tiene constantes ni fórmula por letra). Empieza cuando aparece la primera letra; lo escrito después del límite no cuenta. Quién gana (2 de 3, 3 de 5) lo decide R2 con `meeting_finished`. | Parámetros de `start_meeting` (R2) |
| Ritmo | Intro 2 s, la frase aparece en 1,2 s, pausa tras cada respuesta 2 s (la reacción entra a los 0,8 s), resumen 2 s. | `intro_seconds`, `speak_seconds`, `feedback_seconds`, `reaction_delay_seconds`, `summary_seconds` |
| Rótulos de reacción | «(Silencio incómodo)», «(Se miran entre ellos)», «(Te miran esperando una explicación)», «(Sigue como si nada)». Texto de relleno. | `REACTION_CAPTIONS` (R5) |
| Letras | Cada letra aparece con un fundido de 0,3 s (se puede escribir de inmediato) en un punto distinto: entre el 6 % y el 94 % del ancho, desde el 7 % del alto hasta encima de los bocadillos, lejos de la esquina superior izquierda (HUD de barras) y separadas entre sí. La misma reunión, frase y letra dan siempre el mismo punto. Las ya escritas se ponen verdes, se desvanecen en 0,6 s y se borran; al fallar, la esperada se pone roja. | `letter_fade_seconds`, `letter_erase_seconds`, constantes `LETTER_*` y `HUD_CORNER` |
| Palabra al fallar | La de la frase (`blurt`) o una de relleno («¿Pingüino?», «¡Paraguas!»…): palabras sin relación con el software y sin regionalismos, entendibles en cualquier país hispanohablante (comentario del equipo del 1/12; lo comprueba `_test_no_regional_words`). | `BLURTS` (R5) |
| Teclas | Durante la reunión toda tecla imprimible va a la palabra y no llega al juego (WASD, E). Cada pulsación se evalúa una vez; la repetición de una tecla mantenida no cuenta. | `_input` (ASE-011) |
| Salir | Esc durante la reunión. | `_input` |

Valores inválidos, con `push_warning`: id vacío, sin frases, `phrase_count < 1` o `seconds_per_phrase <= 0` → no empieza; frase sin letras en `word` → se salta; menos frases válidas que `phrase_count` → juega las que hay; contexto desconocido → `project_meeting`.

## Ilustración (franja pixel art del mock)

- La franja es `sawing_strip.tscn` (ver `STRIP.md`, PR #107): pixel art de 480x72 en un `SubViewport` mostrado a escala entera (x4 a 1080p) con filtro Nearest, y paneles, texto y barra a resolución completa con la fuente Jersey 10 (OFL). Arte original dibujado por `assets_src/make_sprites.py`.
- Composición del mock: bosque con cielo, colinas y pinos en dos tonos, un tronco en perspectiva (con la cara de anillos abajo), la sierra (siempre dibujada delante del tronco, también al partirse o agrietarse: `SawRig.z_index = 1`) con mangos rojos sujetada por dos manos y la pila de troncos a la derecha. Arriba, «Minijuego: **El Aserrador**», la barra del corte y «Maderas: n/frases».
- Cómo la usa este script: cada letra correcta es un golpe de sierra con aserrín (`play_stroke`), la barra muestra la parte de la palabra ya escrita (`set_progress`) y cada acierto suma una madera, que aparece como tronco junto a la pila (`set_woods`).
- **El tronco muestra la respuesta** (comentario del equipo del 1/12), dentro de la pausa (como mucho el 90 % de `feedback_seconds`): al **acertar**, el tronco se parte en dos mitades que caen entre astillas y entra uno nuevo (`play_log_break`); al **fallar** (letra errada o tiempo), la sierra se atasca con la hoja en rojo y rebota, el tronco tiembla y queda una grieta hasta el próximo acierto (`play_jam`). El reloj es el de `advance()` (`seek_reaction`), así la pose no depende de los frames. La vista solo pinta lo que ya se resolvió. Las flechas y el Esc propios de la franja están apagados: aquí se escribe y Esc lo maneja `_input`.
- `reduce_motion` apaga los golpes de sierra, el aserrín y el tecleo de las frases. Las reacciones del tronco se siguen viendo, quietas: tronco partido y tronco nuevo sin movimiento; hoja roja y grieta sin rebote.
- Sobre la franja, a la izquierda (`Dialogue`): los **interlocutores** (`Interlocutors`, una ficha por persona en la mesa y «Tú»; la de quien habla, con un borde fino claro) y el **subtítulo** de cada línea hablada (`SpeechBubble`): quién habla y la frase incompleta, que se completa con las **letras escritas** (en el verde de la interfaz, negrita y subrayado) y, al acertar, con la palabra. A la derecha, «¡Interrumpe! Escribe las letras» con la **barra de tiempo** y los segundos que quedan (`WordTimer`, `TimeLeft`); en la pausa, en su lugar, el subtítulo de la respuesta del jugador («Tú: ¡Nube!» o la palabra absurda).
- **Sin casillas** (decisión del equipo del 1/12, reemplaza ASE-006 y la figura 14): las letras de la palabra aparecen una a una, regadas por la vista 3D (`LetterField`), la primera al empezar cada frase; las escritas se desvanecen.
- **Pausa y reacción** tras cada respuesta: dura `feedback_seconds`; la vista emite `reaction_requested` y, si llega `show_reaction`, a los `reaction_delay_seconds` el subtítulo pasa a la reacción del interlocutor. Mientras #173 no exista, el playground usa `scripts/sawing_reaction_stub.gd` (tras un fallo, cuatro reacciones en ciclo, así dos fallos seguidos difieren; tras un acierto, `nod`) y la reproduce en la reunión 3D del playground.
- **Resolución mínima:** ningún requisito la fija; se asume **1280x720**. Con `canvas_items` + `expand` se ve el layout de 1920x1080 a 2/3: todo texto mide al menos 28 px lógicos (18,7 px en pantalla). Las pruebas comprueban los cinco elementos a 1920x1080, 2520x1080 y 1920x1200: visibles, dentro de la pantalla, sin solaparse ni tapar la franja.
- La franja llena el ancho y el alto en cualquier proporción: el `SubViewport` crece y la zona extra repite el bosque aprobado en espejo (`BackgroundFill`); la composición del mock queda centrada a escala entera.
- El contexto (`project_meeting` / `daily`) no cambia la franja (un solo escenario, el bosque aprobado); lo que cambia es la reunión 3D de encima (abajo).
- **Paleta corta (decisión del 2/12):** subtítulo, aviso con la barra de tiempo, fichas, reacción y cartel usan solo `PANEL`/`PANEL_BORDER` (bordes de 1-2 px, sin sombra), `BACKGROUND` en el riel de la barra, un solo verde (`ACCENT`) para la barra, las letras escritas del subtítulo y el borde de la reacción al acertar, y `TEXT`/`TEXT_MUTED`. Sin amarillo ni rojo: el fallo lo dice el texto. Las letras regadas conservan el diseño del 1/12.
- Sin audio (bloqueado por licencia, #25).

## Reunión 3D del playground (`sawing_meeting_backdrop.tscn`)

El GDD (p. 18-19) pone la reunión en 3D, sentado y en primera persona, con los interlocutores en la mesa. En el juego ese mundo es de R3 y los personajes de R1 (#173); `sawing_meeting_backdrop.tscn` es un **sustituto visual de este módulo** para el playground y las demos, con el estilo del cuarto del menú principal (`menus/scripts/title_room.gd`): luces cálidas que respiran, pantallas que brillan, niebla, glow y una cámara que deriva. **Sin partículas** (ni polvo ni vapor): esas van solo en la pantalla de inicio (decisión del equipo del 2/12; lo comprueba la prueba).

- Un solo `SubViewportContainer` (`stretch`, mitad de resolución como el menú) con su propio mundo 3D. No toma el ratón. El playground lo pone **detrás** del minijuego, que sigue siendo una capa encima. **El minijuego no depende del fondo.**

### Modelos de R3 por inyección

- `set_model_library(models: Dictionary)`: id de modelo de R3 → `PackedScene` (`exec_m1`, `office_chair`, `laptop`…; la lista está en `MODEL_IDS`). El fondo **nunca carga modelos por su cuenta** (el validador prohíbe `res://game/world/` en presentation). **En el juego, R1 inyectará los modelos de R3 desde `game/world/` con este método**; el playground y las pruebas inyectan las copias de `presentation/_models/` (`sawing_playground.gd`, `load_stand_in_models()`).
- **Solo modelos de R3** (Diego, 2/12): con la biblioteca completa, toda la escena (edificio, muebles, pantallas, plantas, lámparas, pósteres, bebidas) es de modelos de R3; lo único que dibuja esta vista son las barras de la gráfica sobre el vidrio de los monitores (contenido de pantalla) y las luces. La prueba `test_sawing_meeting_models.gd` comprueba que cada malla de la sala pertenece a un modelo inyectado. `saltman_vs_husk_poster` no se usa (parodia a personas reales).
- Respaldo: si falta un id (o el valor no es una `PackedScene`), esa pieza es la de primitivas de antes. Sin `three_story_luxury_building` (sala de juntas) o `two_story_house` (daily), la sala usa las paredes, ventanas, cuadros, pizarra y lámparas de primitivas; sin la mesa del contexto (`oval_conference_table` o `computer_desk`), la distribución de primitivas; sin `office_chair`, los personajes se sientan en una silla de primitivas; sin `speedmin`, tazas de primitivas.
- **`project_meeting`:** último piso de `three_story_luxury_building` (girado 180°, `BOARDROOM_SHELL`), mirando a las puertas del balcón y la ventana de la fachada; sus bombillos de techo llevan una luz cálida. Los accionistas `exec_f1`, `exec_m2`, `exec_m1` y `exec_f2` (en ese orden de asiento) sentados en `office_chair` alrededor de `oval_conference_table`; dos con `laptop` y un `monitor` (los dos a escala 0,1) con la gráfica en la pantalla, `small_plant` y dos `speedmin` (0,1) en la mesa. Al fondo, `two_tier_tv_stand` con `monitor_without_stand` (0,1, con la gráfica), `desk_lamp` y `small_plant`; `tall_plant` en las esquinas. `# PROVISIONAL (R1: reparto)`.
- **`daily`:** planta baja de `two_story_house`, el edificio de la Startup según el GDD (girada 90°, `DAILY_SHELL`; decisión del usuario del 2/12), mirando a una pared lisa con tres pósteres por encima de las cabezas (`robot_workflow_poster`, `sawyers_poster`, `restart_engineer_poster`, donde estaba la pizarra); la fachada de vidrio queda a la derecha y la escalera, detrás de la cámara. El jugador está sentado con el equipo. Dos `computer_desk` uno junto al otro quedan entre la cámara y los empleados `employee_m2`, `employee_f1`, `employee_m1` y `employee_f2`, sentados en `office_chair` detrás de ellas: los dos del centro miran al jugador y los de las esquinas, en tres cuartos. Cada uno tiene su `laptop` (0,1); en el centro, `potato_chips` (0,1). Sin tazas por puesto: `speedmin` mide 33 cm a su escala real y taparía las caras, así que va solo en la mesa del rincón. En el rincón hay `coffee_table` con `desk_lamp`, `small_plant` y dos `speedmin`, `floor_lamp`, `pouf` (escala 0,2: viene a ×5) y `tall_plant`.
- **Sentados de verdad:** cada personaje reproduce «Sentarse» de su `AnimationPlayer` y se queda en un fotograma del tramo sentado (0,9 s, dentro de 18-36), en modo manual. Se baja hasta que la pelvis queda sobre el cojín (0,525 m) y los pies en el suelo, con la pelvis delante del respaldo. Las pruebas comprueban que ninguna mano ni antebrazo atraviesa el tablero, que las rodillas caben debajo y que nadie flota sobre la silla, en reposo, hablando y en cada reacción.
- **Animación sobre el esqueleto real** (`Rig_Humano`): después del `AnimationPlayer`, cada fotograma pone `Skeleton3D.set_bone_pose_rotation(hueso, base · giro)`, así nada se acumula. `spine`/`chest`: inclinación y respiración; `neck`/`head`: giro, asentir y balanceo; `upper_arm`/`forearm`: gestos. Los antebrazos se levantan un poco (`FOREARM_LIFT`) para que las manos descansen sobre la mesa.
- **Colores:** con el edificio, los de los modelos de R3 (paredes y techo del edificio, roble de la mesa, tapizado de la silla, plantas, bombillo cálido `ffe5b5`). La sala de primitivas de respaldo conserva los suyos (gris azulado y roble en la sala de juntas; salvia y terracota en la daily). La ropa viene con los modelos: los accionistas van de esmoquin, camisa formal, blusa lavanda y oscuros, y los empleados con camisas lisas de colores (azul, ladrillo, ciruela), así se distinguen. Las figuras de respaldo usan esos mismos tonos.

### Personas y reacciones

- **La que habla** (la ficha con borde claro, `get_active_speaker()`) te mira, gesticula con brazos y cabeza (y mueve la boca en las figuras de primitivas). Los demás miran hacia quien habla, a medio camino de la cámara (`LISTEN_TO_CAMERA`), para que se les vea la cara. Si habla «Tú», todos miran a la cámara. Los interlocutores ocupan los primeros asientos; los demás los llenan figuras sin nombre (`fill_empty_seats`).
- **Reacciones** (`play_reaction(reaction_id)`, el mismo nombre que expondrá #173), durante `reaction_seconds` (2 s): `awkward_silence` se quedan quietos mirándote; `looks` giran la cabeza hacia el de al lado; `question` el último que habló inclina tronco (`spine`/`chest`) hacia ti y levanta la mano; `indifferent` siguen como si nada mirando la mesa o el portátil; `nod` (acierto) asienten con el hueso `head`. El stub de #173 responde `nod` a un acierto y rota las cuatro tras un fallo `# PROVISIONAL (R3/R5)`.
- **`reduce_motion`** (el playground lo copia del minijuego): cámara quieta, sin respiración, gestos ni parpadeos; las reacciones se ven como poses quietas a las que se llega despacio (asentir es una leve inclinación).
- API (solo para el playground y R1): `set_model_library`, `get_model_ids`, `set_context`, `set_interlocutors`, `set_active_speaker`, `play_reaction`, `advance`; lectura para pruebas: `get_figure_names`, `find_figure`, `get_speaking_figure`, `get_reaction`, `get_figure_pose`, `get_figure_model_id`, `get_figure_skeleton`, `get_figure_root`, `get_table_box`, `get_camera`, `get_room`. El playground la mueve en `sync_backdrop()` como lo haría R1.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_meeting_backdrop.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_meeting_models.gd
```
