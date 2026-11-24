# El Aserrador (R4-19, #24)

Minijuego de las reuniones (GCD «Sawing meetings», figura 5, rediseño del equipo del 18/11/2026). El juego 3D sigue visible y abajo aparece una franja de pixel art en primera persona: dos manos con una sierra de dos mangos cortando un tronco, con un bosque detrás. Los personajes de la mesa dicen frases que terminan en «…» sin la última palabra (siempre de software). Una burbuja de pensamiento muestra esa palabra y el jugador **interrumpe escribiéndola letra a letra** antes de que se acabe el tiempo. Cada letra es un golpe de sierra y cada acierto corta una madera. Una letra equivocada o el tiempo agotado cuentan como fallo, y el jugador suelta una palabra sin relación.

Contrato propuesto: `docs/contracts/presentation_sawing.md` (#23, PR #90). **Las frases son de R5; los tiempos y las consecuencias (precio, perder el proyecto, calidad, relación con el cliente), de R2.**

| Escena | Uso |
|---|---|
| `sawing_minigame.tscn` | **Pública.** Overlay a pantalla completa que solo bloquea el ratón en la franja. La franja ocupa el 26 % inferior, como el mock `# PROVISIONAL (R5: alto de la franja)`; los bocadillos van justo encima, sobre el 3D. Abre sola, en espera. |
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

## Pixel art (compuesto como el mock)

- `scripts/sawing_pixel_scene.gd` dibuja con píxeles enteros dentro de un `SubViewport` de unas **40 filas**. Al escalarse pasa por `shaders/soft_pixel.gdshader`, que deja cada píxel plano y suaviza solo sus bordes (como el mock); se ajusta con `pixel_softness` (0,55, 0 = píxel duro) `# PROVISIONAL (R5)`. Los contornos son marrón oscuro cálido, no negros. El minijuego elige un factor entero a partir del alto de la franja (×7 a 1080p) y ensancha el viewport para que el arte **llene la franja de borde a borde** en cualquier resolución.
- Bosque denso en tres capas con troncos, cielo lila con nubes rosas (atardecer en `daily`) y suelo más oscuro hacia el jugador.
- En primera persona: tronco de pie con la parte de arriba redonda e iluminada sobre la sierra y la base ancha abajo. Sierra gruesa con dientes grandes y mangos rojos altos en «D», centrados en la hoja. Dos manos low poly entran de lado: el antebrazo sube en diagonal desde la esquina de abajo, el dorso queda por fuera del mango y solo la punta (el pulgar) se mete en el hueco de la «D», como en el mock.
- A la derecha, una pirámide 3-2-1 de troncos tumbados con los anillos mirando a la sierra; cada acierto lanza un tronco al montón.
- Cada letra mueve la sierra y suelta astillas por los dos lados; la cara del corte muestra más anillos a medida que avanza. Al fallar, la sierra se atasca y tiembla. `reduce_motion` apaga astillas, vuelo y temblor.
- HUD de la franja como el mock: píldoras oscuras con borde rosado e ícono de tronco, «Minijuego: **El Aserrador**» (en amarillo), la barra verde del corte y «Maderas: n/meta». Usa la fuente del tema; una fuente pixel (OFL) acercaría más el texto al mock.
- Sobre la franja: el bocadillo de quien habla, la burbuja de pensamiento con la palabra y su tiempo, y la reacción del jugador.
- Sin audio (bloqueado por licencia, #25).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd
```
