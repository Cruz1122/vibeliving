# Minijuego de aserrar (R4-19, #24)

Núcleo jugable de las «reuniones de aserrado» del GCD (figura 5): una franja de pixel art en la parte inferior de la pantalla donde el jugador y un oponente asierran madera. Corre la carrera y **entrega el resultado por señal**; nunca decide qué significa ganar (eso es de R2).

Contrato propuesto: `docs/contracts/presentation_sawing.md` (#23, PR #90). **Todos los valores abiertos en el GCD son provisionales.**

| Escena | Uso |
|---|---|
| `sawing_minigame.tscn` | **Pública.** `Control` anclado abajo, ancho completo, alto `strip_height_ratio` = 40 % `# PROVISIONAL (R5: alto de la franja)`. Abre sola en espera. |
| `sawing_playground.tscn` | Prueba aislada: parámetros editables de `start_match`, botones empezar/cancelar y registro de señales. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/sawing/sawing_playground.tscn`

## API (raíz)

| Método / señal | Descripción |
|---|---|
| `start_match(match_id, context, player_label, opponent_label, player_head_start, opponent_head_start, player_power, opponent_pace, wood_goal, duration_seconds)` | Empieza una carrera. Todos los números llegan de R2 vía R1. Si ya hay una, la cancela con `&"system"`. |
| `cancel_match()` | Detiene la carrera y emite `match_cancelled(id, &"system")`. Sin efecto en espera. |
| `is_running()`, `get_woods(side)` | Estado para R1 y pruebas. |
| `saw_key(left: bool)` | Una pulsación de la entrada provisional (la usan los eventos de entrada y las pruebas). |
| `match_finished(match_id, winner, player_woods, opponent_woods)` | `winner` = `&"player"`, `&"opponent"` o `&"tie"`; maderas enteras con ventaja incluida. Una sola vez por partida, tras ~2 s de pantalla de resultado. |
| `match_cancelled(match_id, reason)` | `&"player"` (Esc, rendirse) o `&"system"`. Nunca va seguido de `match_finished`. |

## Mecánica provisional (reemplazable)

| Tema | Valor provisional | Dónde cambiarlo |
|---|---|---|
| Controles | Alternar `ui_left` / `ui_right` (o clic izquierdo / derecho). Cada alternancia es un golpe; repetir lado no hace nada; la primera pulsación solo agarra la sierra. | `left_action`, `right_action`; otra entrada puede llamar `saw_key()` |
| Dificultad | 8 golpes × `player_power` = 1 madera | `strokes_per_wood` |
| Cuenta atrás | 3 s, no cuenta para el tiempo | `countdown_seconds` |
| Pantalla de resultado | 2 s antes de la señal | `result_seconds` |
| Empate | Mismas maderas **enteras** al acabar el tiempo; la parcial no desempata | `_check_end` |
| Oponente | `opponent_pace` maderas/s con vaivén ±20 % por segundo, sembrado con `match_id` (reproducible). No reacciona al jugador. | `opponent_wobble` |
| Rendirse | Esc durante la cuenta atrás o la carrera | `_unhandled_input` |

Valores inválidos se recortan con aviso (`push_warning`): `match_id` vacío no empieza; contexto desconocido → `client_meeting`; meta < 1 → 1; ventajas, ritmo y duración negativos → 0; potencia ≤ 0 → 0,1.

## Pixel art

- `scripts/sawing_pixel_scene.gd` dibuja con rectángulos de píxel entero a **320 × 72** dentro de un `SubViewport` con filtro Nearest.
- La vista se escala por un **factor entero** (×6 a 1920 × 1080) y se centra; el borde sobrante es el contorno oscuro de la paleta.
- Dos contextos visuales: `client_meeting` (ventana con ciudad, logo, planta, cliente con corbata amarilla) y `team_meeting` (app proyectada, empleados dormidos con «Z»).
- Cada lado: caballete, tronco con muesca que se hace más honda con la madera parcial, sierra que se mueve con cada golpe, aserrín (se apaga con `reduce_motion`) y montón de maderas cortadas.
- Encima, con la fuente del tema: nombre, «Maderas: n/meta», barra de avance (amarilla el jugador, verde el oponente), reloj y la cuenta atrás / resultado.
- Sin audio (bloqueado por licencia, #25).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd
```
