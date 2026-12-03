# Franja pixel del aserrado (R4-19, parte visual, #24)

Reproduce la franja inferior del mock (diapositivas 5-6 y figura 5 del GCD): panel «Minijuego: Aserrar maderas», barra de avance, panel «Maderas: n/meta», bosque, tronco, sierra de dos mangos sujetada por dos manos y pila de troncos. **Solo dibuja lo que recibe: no tiene reglas.**

| Escena | Uso |
|---|---|
| `sawing_strip.tscn` | Vista. `Control` anclado abajo, ancho completo, 26,7 % del alto. Arte en un `SubViewport` de 480x72 mostrado con escala entera (x4 a 1080p) y filtro Nearest; paneles, textos y barra son `Control`s a resolución completa. Fuera de 16:9 el `SubViewport` crece hasta llenar la franja (630x72 en 2520x1080, 480x80 en 1920x1200): la composición del mock queda centrada abajo y el resto repite `bg.png` en espejo (`BackgroundFill`, #180). |
| `sawing_strip_playground.tscn` | Prueba aislada. Abre en la **pose fija de comparación** (43 %, 0/5, sierra centrada, aserrín quieto, sin animación). **M** pasa al modo interactivo (← → o clic izquierdo/derecho aserran; Esc cancela). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/sawing/sawing_strip_playground.tscn`

> Nombres: se llama `sawing_strip` y no `sawing_minigame` porque la PR #95 («El Aserrador», abierta) ya crea `sawing_minigame.tscn` con otra API (`start_meeting`, contrato propuesto #90). Cuál de las dos API queda es decisión de R1/R5; esta vista puede servir a cualquiera.

## API (raíz de `sawing_strip.tscn`)

| Método / señal | Descripción |
|---|---|
| `configure(progress, woods, goal, initial_advantage, opponent_rhythm)` | Fija todo de una vez. Recorta: progreso a 0-1, meta ≥ 1, ritmo ≥ 0. |
| `set_progress(value)` | Progreso de la madera actual, 0-1 (barra). |
| `set_woods(current, goal = 0)` | «Maderas: n/meta» y un tronco suelto por madera junto a la pila (hasta 5). `goal <= 0` conserva la meta. |
| `set_initial_advantage(woods)` / `set_opponent_rhythm(woods_per_second)` | `# PROVISIONAL (R5-09)`. Se guardan y se leen con `get_*`; la vista aún no los dibuja (el mock no muestra al oponente). |
| `set_title(title)` | Texto verde del panel izquierdo («Minijuego: …»). Por defecto «Aserrar maderas». |
| `play_stroke(direction)` | Anima un golpe de sierra (-1/1) con aserrín. |
| `show_still_pose()` | Sierra centrada, aserrín pintado, sin partículas. |
| `play_log_break(available_seconds = -1)` | **Acierto** (lo decide quien llama): el tronco se parte en dos mitades que se separan, se vuelcan y caen entre astillas, y sube un tronco nuevo desde abajo, por detrás de la sierra, que se acomoda en su sitio (usuario, 3/12). Dura `break_seconds` o menos si `available_seconds` (la pausa) es menor; con 0 salta al tronco nuevo. |
| `play_jam(available_seconds = -1)` | **Fallo** (lo decide quien llama): la sierra se atasca con la hoja en rojo y rebota, el tronco tiembla y queda una grieta hasta el próximo tronco nuevo. Dura `jam_seconds` o menos. |
| `seek_reaction(seconds)` | Lleva la reacción al instante dado (lo que se ve es función pura del tiempo). Con `reaction_self_timed = false`, quien la usa la mueve así; si no, avanza sola con `_process`. |
| `finish_reaction()` / `reset_log()` | Salta al final de la reacción / deja un tronco limpio sin grieta. |
| `report_result(winner, player_woods, opponent_woods)` | Reenvía el resultado **que decidió la lógica** como `match_finished`. |
| `cancel(reason = &"system")` | Emite `match_cancelled(reason)`. |
| `signal match_finished(winner, player_woods, opponent_woods)` | Resultado. |
| `signal match_cancelled(reason)` | `&"player"` (Esc) o `&"system"`. |
| `signal stroke_input(direction)` | Intención del jugador con ← → (`ui_left`/`ui_right`). La interpreta la lógica. |

Lectura: `get_progress()`, `get_woods()`, `get_goal()`, `get_initial_advantage()`, `get_opponent_rhythm()`, `get_wood_text()`, `get_pixel_scale()`, `get_visible_loose_logs()`, `get_log_state()` (`whole`, `cracked`, `split`, `entering`, `jammed`), `get_reaction_seconds()`, `is_saw_jammed()`, `get_saw_tint()`.

Con `reduce_motion` las dos reacciones se siguen viendo, pero quietas: las mitades separadas 4 px sin caer ni astillas, el tronco nuevo aparece sin deslizarse, y al fallar la hoja roja y la grieta sin rebote ni temblor.

## Valores provisionales

| Parámetro | Valor | Decide |
|---|---|---|
| `strip_height_ratio` | 0,267 (240/901 del mock) | R5 |
| `saw_travel`, `stroke_seconds` | 6 px nativos, 0,18 s | R5-09 |
| `read_keyboard` (← →), `cancel_with_escape` | activos | R5-09 / R1 (acciones `saw_*`) |
| Meta por defecto | 5 | R5-09 |
| Golpes por madera del playground | 8 (solo demo) | R5-09 |
| `break_seconds` (mitades 55 %, tronco nuevo 30 %, reposo 15 %), `jam_seconds` | 1,4 s y 0,9 s como máximo | R5 (ritmo) |

## Arte

`assets_src/make_sprites.py` dibuja todos los PNG con Pillow a 480x72, calcando posiciones y paleta de `r4-kit/sawing_reference/template_480x72.png`. Licencias en `assets/LICENSES.md`.

Reacciones (comentario del equipo del 1/12), con el mismo script y la misma paleta, sin tocar los sprites aprobados (la prueba compara su md5): `log_half_left.png` / `log_half_right.png` (el tronco aprobado, `log_dome` + `log_cut`, cortado por una línea en zigzag con la madera clara de dentro al aire), `log_crack.png` (grieta del atasco) y `splinter.png` (astilla 3x2). En el playground, al completar una madera el tronco se parte; **X** muestra un fallo de muestra.

## Comparación con el mock

```bash
"$GODOT_PATH" --path . --resolution 1920x1080 --write-movie _shots/saw.png --quit-after 30 res://game/presentation/sawing/sawing_strip_playground.tscn
python r4-kit/sawing_reference/compare_strip.py _shots/saw00000029.png _shots/compare.png
```

## Pruebas

`"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_strip.gd` (escala x4, relleno en 2520x1080 y 1920x1200, recortes, contador, troncos sueltos, señales, Esc, pose fija, demo y sierra delante del tronco).
