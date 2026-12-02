# Cinemáticas (R4-31, #139)

Secuencia final del juego: **noticiero ficticio de Admiria (S10) → montaje de imágenes fijas con subtítulos, de la oficina parada al protagonista con delantal en el D2 (S11) → créditos** con los cinco integrantes y el aviso de ficción. Solo **muestra** el guion que recibe y avisa cuándo empieza y termina; R1 decide qué hacer (bloquear al jugador, volver al menú de título, marcar la partida como terminada).

Contrato propuesto: [`docs/contracts/presentation_cinematics.md`](../../../docs/contracts/presentation_cinematics.md).
GDD 1.1.0: §3.2.1, §3.2.3, Tabla 25 (S10, S11), fig. 8 (p. 29-30), arte p. 40-42. Requisitos: NAR-003, NAR-013, NAR-014, NAR-020, UIX-008, PRG-023, AST-044.

| Escena / archivo | Uso |
|---|---|
| `ending_sequence.tscn` | **Pública.** `Control` a pantalla completa, oculto mientras no se usa, `process_mode = ALWAYS`. |
| `cinematics_playground.tscn` | Prueba aislada: un menú de título **de prueba** con el botón «Reproducir la secuencia final»; al llegar `ending_finished` vuelve a ese menú y cuenta las teclas que llegaron al «mundo» durante el final (debe ser 0). |
| `scripts/ending_still.gd` | Interno: las ilustraciones, dibujadas con primitivas de Godot (sin arte externo). |
| `scripts/ending_script_stub.gd` | **Stub** con una copia del texto de la PR #211 (#148, R5). Solo lo usan el playground y las pruebas; la escena pública nunca lo carga. Se borra cuando #148 se fusione. |
| `tests/test_ending_sequence.gd` | Pruebas headless. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/cinematics/cinematics_playground.tscn`
Pruebas: `"$GODOT_PATH" --headless --path . -s res://game/presentation/cinematics/tests/test_ending_sequence.gd`

## API pública (`ending_sequence.tscn`)

| Tipo | Firma | Cuándo |
|---|---|---|
| Método | `play_ending(script: Variant) -> bool` | Reproduce todo. `script` es un `EndingScriptData` (#148) o cualquier objeto o `Dictionary` con los mismos campos: `news_headline`, `news_lines`, `montage_lines`, `epilogue_location`, `credits_entries` (`area`, `handle`, `role`), `disclaimer`, `estimated_duration_seconds`. Los lee por nombre, sin depender de la clase. Devuelve `false` si ya se está reproduciendo o no hay titular. |
| Señal | `ending_started()` | Primer fotograma de la noticia. Desde aquí la vista consume toda la entrada. |
| Señal | `beat_changed(screen_id: StringName, beat_index: int)` | Cada pantalla nueva (`&"news"`, `&"montage"`, `&"credits"`). Útil para música. |
| Señal | `ending_finished()` | Terminaron los créditos y el fundido a negro. La vista queda en negro y deja de consumir la entrada: **R1 la oculta y muestra el menú de título** (PRG-023). |
| Método | `is_playing() -> bool` | `true` entre `ending_started` y `ending_finished`. |
| Método | `skip_beat()` | Siguiente pantalla (lo mismo que Enter o Espacio). |
| Método | `set_reduce_motion(enabled)` | Sin acercamiento lento en las imágenes ni cinta de noticias en movimiento. |
| Consulta | `get_current_screen()`, `get_beat_index()`, `get_beat_count()`, `get_subtitle_text()`, `get_current_still()`, `get_total_duration()` | Para pruebas. |

## Pantallas

1. **Noticia (una por cada `news_lines`):** «● EN VIVO», «Noticiero de la ciudad · noticia ficticia», gráfica de la «burbuja de la IA» que se desploma, logotipo ficticio de Admiria con el sello «DESTITUIDO», titular en el rótulo «ÚLTIMA HORA», cinta con el titular y la línea de la noticia como subtítulo.
2. **Montaje (una por cada `montage_lines`):** `office_error` (pantallas en ERROR, el equipo con las manos en la cabeza), `office_no_code` (editor en blanco y signos de interrogación), `building_silent` (el edificio de tres pisos apagado y «CERRADO» mientras los vecinos siguen con luz), `d2_storefront` (el protagonista con delantal en la puerta del D2) y `d2_register` (el protagonista detrás de la caja). La última línea del montaje siempre usa la última imagen: el epílogo termina en el D2. En las imágenes del D2 aparece una etiqueta con `epilogue_location`.
3. **Créditos:** «VibeLiving», los cinco integrantes (handle, rol y área del guion) y el aviso de ficción como subtítulo.

Cada pantalla tiene subtítulo. Ningún texto fijo nombra personas ni empresas reales: lo dibujado son marcas ficticias del GDD (D2, Speedmin, Human) y rótulos genéricos.

## Bloqueo de la entrada

Mientras `is_playing()`, `_input()` marca como atendido **todo** evento (teclado, ratón, mando): no llega a la interfaz de abajo ni a ningún `_unhandled_input()` (mundo, pausa). Godot entrega `_input()` primero a los últimos nodos del árbol, así que R1 monta esta escena **la última** dentro de `PresentationMount`. Lo que **no** puede impedir es el sondeo directo de `Input` (`Input.is_action_pressed`, típico del movimiento FPS): R1 desactiva el controlador del jugador entre `ending_started` y `ending_finished`.

## Parámetros provisionales (`@export`, `# PROVISIONAL (R5)`)

| Export | Valor | Nota |
|---|---|---|
| `news_line_seconds`, `montage_line_seconds`, `credits_seconds` | 6.0, 6.5, 14.0 | 3 × 6 + 5 × 6.5 + 14 + 1 de fundido = 65.5 s |
| `fade_seconds`, `final_fade_seconds` | 0.35, 1.0 | |
| `fit_to_script_duration` | `true` | Escala las duraciones para que el total sea `estimated_duration_seconds` (65 s en #211). |
| `allow_advance` | `true` | Enter / Espacio pasan a la siguiente pantalla. El GDD y los requisitos no dicen si el final se puede adelantar. |
| `min_seconds_before_advance` | 0.6 | Evita saltarse la noticia con una tecla que ya venía pulsada. |
| `montage_stills` | las cinco de arriba | Planos del montaje (NAR-014 deja el montaje a producción). |
| `push_in_zoom`, `ticker_speed`, `reduce_motion` | 0.05, 140, `false` | Movimiento. |

## Licencias

Sin recursos externos: las ilustraciones son primitivas de Godot dibujadas por código (`scripts/ending_still.gd`) y la fuente es la del tema (`theme/`).
