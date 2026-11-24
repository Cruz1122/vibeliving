# El Aserrador (R4-19, #24)

Minijuego de las reuniones (GCD «Sawing meetings», figura 5, rediseño del equipo del 18/11/2026). El juego 3D sigue visible y abajo aparece una franja de pixel art en primera persona: dos manos con una sierra de dos mangos cortando un tronco, con un bosque detrás. Los personajes de la mesa dicen frases que terminan en «…» sin la última palabra (siempre de software). Una burbuja de pensamiento muestra esa palabra y el jugador **interrumpe escribiéndola letra a letra** antes de que se acabe el tiempo. Cada letra es un golpe de sierra y cada acierto corta una madera. Una letra equivocada o el tiempo agotado cuentan como fallo, y el jugador suelta una palabra sin relación.

Contrato propuesto: `docs/contracts/presentation_sawing.md` (#23, PR #90). **Las frases son de R5; los tiempos y las consecuencias (precio, perder el proyecto, calidad, relación con el cliente), de R2.**

| Escena | Uso |
|---|---|
| `sawing_minigame.tscn` | **Pública.** Overlay a pantalla completa que solo bloquea el ratón en la franja. La franja ocupa el 30 % inferior `# PROVISIONAL (R5: alto de la franja)`; los bocadillos van justo encima, sobre el 3D. Abre sola, en espera. |
| `sawing_playground.tscn` | Prueba aislada: contexto, tiempos editables, frases de relleno y registro de señales. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/sawing/sawing_playground.tscn`

## API (raíz)

| Método / señal | Descripción |
|---|---|
| `start_meeting(meeting_id, context, lines, seconds_base, seconds_per_letter)` | `context`: `&"project_meeting"` (accionistas) o `&"daily"` (empleados). `lines`: diccionarios `{speaker, text, word, blurt?}` en orden. Tiempo por palabra = `seconds_base + seconds_per_letter × letras`. Si ya hay una reunión, la cancela con `&"system"`. |
| `cancel_meeting()` | Emite `meeting_cancelled(id, &"system")`. Sin efecto en espera. |
| `type_letter(letter)` | Una letra escrita. La usan los eventos de teclado y las pruebas. |
| `advance(seconds)` | Avanza el tiempo partiendo el paso en cada cambio de fase, así el resultado no depende del frame rate. `_process` lo llama. |
| `word_resolved(meeting_id, line_index, hit)` | Al terminar cada palabra, en orden. |
| `meeting_finished(meeting_id, hits, misses)` | Tras la última frase y el resumen. Una sola vez. |
| `meeting_cancelled(meeting_id, reason)` | `&"player"` (Esc) o `&"system"`. Nunca va seguido de `meeting_finished`. |

## Reglas provisionales

| Tema | Valor provisional | Dónde |
|---|---|---|
| Comparación | Sin mayúsculas ni tildes (`á` = `a`); la `ñ` cuenta como letra; se ignoran las teclas que no son letras o números. | `normalize()` |
| Letra equivocada | Fallo inmediato. | Del diseño |
| Tiempo por palabra | 1,5 s + 0,45 s por letra. Empieza cuando aparece la burbuja; lo escrito después del límite no cuenta. | Parámetros de `start_meeting` (R2) |
| Ritmo | Intro 2 s, la frase aparece en 1,2 s, reacción 1,2 s, resumen 2 s. | `intro_seconds`, `speak_seconds`, `feedback_seconds`, `summary_seconds` |
| Palabra al fallar | La de la frase (`blurt`) o una de relleno («¿Papaya?», «¡Calcetín!»…). | `BLURTS` (R5) |
| Salir | Esc durante la reunión. | `_input` |

Valores inválidos se recortan con `push_warning`: id vacío o sin frases → no empieza; frase sin letras en `word` → se salta; contexto desconocido → `project_meeting`; tiempos negativos → 0 (y 0 + 0 → 0,5 s).

## Pixel art

- `scripts/sawing_pixel_scene.gd` dibuja con rectángulos de píxel entero a **320 × 54** dentro de un `SubViewport` con filtro Nearest. Se escala por un **factor entero** (×6 a 1920 × 1080).
- Bosque de pinos con nubes rosas (cielo de mañana en `project_meeting`, de atardecer en `daily`). Tronco tumbado hacia la cámara: se ve el corte con corteza, albura, anillos, médula y grietas, y el cuerpo de corteza hacia atrás para dar profundidad. Sierra de dos mangos rojos sujeta por dos puños low poly gruesos (caras planas: nudillos claros, dedos, sombra y pulgar sobre el mango) con antebrazo y manga. Montón de troncos a la derecha mostrando sus anillos.
- Cada letra mueve la sierra y suelta aserrín; la ranura del tronco se hace más honda. Al acertar, una rodaja sale volando al montón; al fallar, la sierra se atasca y tiembla. `reduce_motion` apaga aserrín, caída y temblor.
- Encima, con la fuente del tema: «El Aserrador», la barra verde del corte (letras escritas / letras) y «Maderas: n/meta». Sobre la franja, el bocadillo blanco con quien habla y la frase, la burbuja de pensamiento con la palabra (lo escrito en verde) y su barra de tiempo amarilla, y la reacción del jugador (verde si acierta, roja si falla).
- Sin audio (bloqueado por licencia, #25).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd
```
