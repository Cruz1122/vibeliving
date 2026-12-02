# El Aserrador (R4-19, #24)

Minijuego de las reuniones (GCD «Sawing meetings», figura 5, rediseño del equipo del 18/11/2026). El juego 3D sigue visible y abajo aparece la franja en pixel art del mock, en primera persona: dos manos con una sierra de dos mangos cortando un tronco, con un bosque detrás. Los personajes de la mesa dicen frases que terminan en «…» sin la última palabra (siempre de software). Las letras de esa palabra **aparecen una a una, con un fundido, en puntos distintos de la pantalla**: al escribir una aparece la siguiente. El jugador **interrumpe escribiéndolas todas** antes de que se acabe el tiempo. Cada letra es un golpe de sierra y cada acierto corta una madera. Una letra equivocada o el tiempo agotado cuentan como fallo, y el jugador suelta una palabra sin relación.

Contrato propuesto: `docs/contracts/presentation_sawing.md` (#23, PR #90). **Las frases son de R5; los tiempos y las consecuencias (precio, perder el proyecto, calidad, relación con el cliente), de R2.**

| Escena | Uso |
|---|---|
| `sawing_minigame.tscn` | **Pública.** Overlay a pantalla completa que solo bloquea el ratón en la franja. La franja ocupa el 26,7 % inferior (240/901, como el mock; escala x4 exacta a 1080p) `# PROVISIONAL (R5: alto de la franja)`; los bocadillos van justo encima, sobre el 3D. Abre sola, en espera. |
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

## Reglas provisionales

| Tema | Valor provisional | Dónde |
|---|---|---|
| Comparación | Sin mayúsculas ni tildes (`á` = `a`); la `ñ` cuenta como letra; se ignoran las teclas que no son letras o números. | `normalize()` |
| Letra equivocada | Fallo inmediato. | Del diseño |
| Tiempo por frase | El que llega en `seconds_per_phrase` (la vista no tiene constantes ni fórmula por letra). Empieza cuando aparece la primera letra; lo escrito después del límite no cuenta. Quién gana (2 de 3, 3 de 5) lo decide R2 con `meeting_finished`. | Parámetros de `start_meeting` (R2) |
| Ritmo | Intro 2 s, la frase aparece en 1,2 s, reacción 1,2 s, resumen 2 s. | `intro_seconds`, `speak_seconds`, `feedback_seconds`, `summary_seconds` |
| Letras | Cada letra aparece con un fundido de 0,3 s (se puede escribir de inmediato) en un punto distinto: entre el 6 % y el 94 % del ancho, desde el 7 % del alto hasta encima de los bocadillos, lejos de la esquina superior izquierda (HUD de barras) y separadas entre sí. La misma reunión, frase y letra dan siempre el mismo punto. Las ya escritas se ponen verdes, se desvanecen en 0,6 s y se borran; al fallar, la esperada se pone roja. | `letter_fade_seconds`, `letter_erase_seconds`, constantes `LETTER_*` y `HUD_CORNER` |
| Palabra al fallar | La de la frase (`blurt`) o una de relleno («¿Papaya?», «¡Calcetín!»…). | `BLURTS` (R5) |
| Teclas | Durante la reunión toda tecla imprimible va a la palabra y no llega al juego (WASD, E). Cada pulsación se evalúa una vez; la repetición de una tecla mantenida no cuenta. | `_input` (ASE-011) |
| Salir | Esc durante la reunión. | `_input` |

Valores inválidos, con `push_warning`: id vacío, sin frases, `phrase_count < 1` o `seconds_per_phrase <= 0` → no empieza; frase sin letras en `word` → se salta; menos frases válidas que `phrase_count` → juega las que hay; contexto desconocido → `project_meeting`.

## Ilustración (franja pixel art del mock)

- La franja es `sawing_strip.tscn` (ver `STRIP.md`, PR #107): pixel art de 480x72 en un `SubViewport` mostrado a escala entera (x4 a 1080p) con filtro Nearest, y paneles, texto y barra a resolución completa con la fuente Jersey 10 (OFL). Arte original dibujado por `assets_src/make_sprites.py`.
- Composición del mock: bosque con cielo, colinas y pinos en dos tonos, un tronco en perspectiva (con la cara de anillos abajo), la sierra (siempre dibujada delante del tronco: `SawRig.z_index = 1`) con mangos rojos sujetada por dos manos y la pila de troncos a la derecha. Arriba, «Minijuego: **El Aserrador**», la barra del corte y «Maderas: n/frases».
- Cómo la usa este script: cada letra correcta es un golpe de sierra con aserrín (`play_stroke`), la barra muestra la parte de la palabra ya escrita (`set_progress`) y cada acierto suma una madera, que aparece como tronco junto a la pila (`set_woods`). Al fallar, la sierra se detiene. Las flechas y el Esc propios de la franja están apagados: aquí se escribe y Esc lo maneja `_input`.
- `reduce_motion` apaga los golpes de sierra, el aserrín y el tecleo de las frases.
- Sobre la franja: el bocadillo de quien habla, el aviso «¡Interrumpe! Escribe las letras que aparecen» con el tiempo de la palabra, y la reacción del jugador. Las letras se reparten por la vista 3D (`LetterField`).
- El contexto (`project_meeting` / `daily`) por ahora no cambia el fondo: la franja tiene un solo escenario.
- Sin audio (bloqueado por licencia, #25).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd
```
