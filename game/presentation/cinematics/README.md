# Cinemáticas (R4-31, #139)

Secuencia final del juego: **noticiero ficticio de Admiria (S10) → montaje con subtítulos, de la oficina parada al protagonista con delantal en el D2 (S11) → créditos** con los cinco integrantes y el aviso de ficción. Solo **muestra** el guion que recibe y avisa cuándo empieza y termina; R1 decide qué hacer (bloquear al jugador, volver al menú de título, marcar la partida como terminada).

Contrato propuesto: [`docs/contracts/presentation_cinematics.md`](../../../docs/contracts/presentation_cinematics.md).
GDD 1.1.0: §3.2.1, §3.2.3, Tabla 25 (S10, S11), fig. 8 (p. 29-30), arte p. 40-42. Requisitos: NAR-003, NAR-013, NAR-014, NAR-020, UIX-008, PRG-023, AST-044.

| Escena / archivo | Uso |
|---|---|
| `ending_sequence.tscn` | **Pública.** `Control` a pantalla completa, oculto mientras no se usa, `process_mode = ALWAYS`. |
| `cinematics_playground.tscn` | Prueba aislada: un menú de título **de prueba** con el botón «Reproducir la secuencia final»; al llegar `ending_finished` vuelve a ese menú y cuenta las teclas que llegaron al «mundo» durante el final (debe ser 0). |
| `scripts/ending_stage.gd` | Interno: los decorados 3D low poly animados, construidos en tiempo de ejecución con los modelos de R3 que recibe por `set_model_library` y, donde falte un modelo, con primitivas de Godot (mismo estilo que el cuarto del menú de título). Vive en un `SubViewport` con `own_world_3d`. |
| `scripts/model_library_stub.gd` | **Stub** del playground y las pruebas: carga las copias de `game/presentation/_models/` y las devuelve como `id → PackedScene`. La escena pública nunca lo carga. |
| `assets/shaders/ending_vignette.gdshader` | Interno: viñeta morada suave sobre el 3D, como la del menú de título. |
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
| Método | `set_reduce_motion(enabled)` | Cámara quieta, sin parpadeos fuertes, cinta de noticias quieta. |
| Método | `set_model_library(models: Dictionary)` | Inyección de los modelos 3D de R3: `id → PackedScene`. **R1 inyectará los modelos reales de R3** (`game/world/`) con estos ids; el playground y las pruebas inyectan los sustitutos de `_models/`. Si falta un id, ese personaje o mueble sale con primitivas. Ids e ignorados: ver abajo. Llamarlo antes de `play_ending`; los decorados ya construidos que no estén en pantalla se rehacen con los modelos nuevos. |
| Consulta | `get_model_ids() -> PackedStringArray` | Ids que entienden los decorados. |
| Consulta | `get_current_screen()`, `get_beat_index()`, `get_beat_count()`, `get_subtitle_text()`, `get_current_still()`, `get_total_duration()` | Para pruebas. |

## Pantallas

Cada momento es un decorado 3D low poly animado (`get_current_still()` devuelve su id en el montaje), construido la primera vez que se muestra y oculto después: solo se dibuja el activo. Cámara con movimiento suave por plano (dolly, paneo o grúa), personajes de R3 animados con su esqueleto, luces y pantallas que parpadean, glow, niebla y viñeta. **Sin partículas**: el polvo flotante es solo de la pantalla de inicio. Un decorado nuevo entra con fundido desde negro; otro plano del mismo decorado entra por corte. Los textos (rótulos, subtítulos, créditos) son la capa 2D encima.

1. **Noticia (`news_studio`, una por cada `news_lines`):** plató con mesa, presentador low poly que gesticula y habla, pantalla con la gráfica «BURBUJA DE LA IA» que sube y se desploma (flecha roja) y el logo ficticio de Admiria con el sello «DESTITUIDO». El logo es una parodia de un gran fabricante de chips con diseño propio: placa hexagonal verde (#76B900), un ojo de curvas concéntricas (párpados, dos anillos abiertos girados como una espiral y pupila) y la palabra «ADMIRIA» en mayúsculas anchas; nunca usa la forma ni el nombre de la marca real. Tres planos: general con el sello (1.ª línea), la gráfica que revienta (2.ª), el presentador con los monitores en rojo (3.ª y siguientes). Encima, «● EN VIVO», «Noticiero de la ciudad · noticia ficticia», titular en el rótulo «ÚLTIMA HORA», cinta con el titular y la línea de la noticia como subtítulo.
2. **Montaje (una por cada `montage_lines`):** `office_error` (escritorios con pantallas en ERROR que parpadean en rojo, empleados de brazos cruzados, con las manos en la cabeza o girando la cabeza), `office_no_code` (el protagonista ante el teclado: las manos se acercan, dudan, tiemblan y se retiran; editor vacío y signos de interrogación), `building_silent` (el edificio de tres pisos de noche: las ventanas se apagan una a una, baja la persiana y aparece «CERRADO» mientras los vecinos siguen con luz), `d2_storefront` (fachada del D2 con letrero `epilogue_location` y la calle; el protagonista con delantal barre) y `d2_register` (el protagonista pasa productos por la caja y aparece «TOTAL»). La última línea del montaje siempre usa el último decorado: el epílogo termina en el D2. En los decorados del D2 aparece además la etiqueta 2D con `epilogue_location`.
3. **Créditos (`credits_night`):** toma lenta del D2 de noche (estrellas, farolas, el protagonista sentado mirando el cielo) bajo un velo oscuro; encima el logo «VibeLiving» del menú de título (`menus/scripts/title_logo.gd`, el mismo arco, contorno, brillo y rayos amarillos), los cinco integrantes (handle, rol y área del guion) y el aviso de ficción como subtítulo.

El protagonista se reconoce en todos los planos: es `protagonist.glb` (buzo morado con capucha, jean, pelo rizado oscuro y lentes); en el D2 lleva el delantal **azul D2** con el parche amarillo. El D2 de R3 es azul y amarillo, no verde, así que el delantal, el letrero, la caja y la etiqueta 2D del lugar usan esos colores.

**Logos de las marcas (comentario de Camilo, 2/12).** Siguen las referencias de R3 en `world/` y el video de mecánicas:

- **D2** (`world/environment/buildings/d2.blend`, «Logo D2 · *»): placa azul #215BD3 con esquinas recortadas y canto azul oscuro, borde blanco, una «D» blanca inclinada (su hueco es azul) y un «2» amarillo #FFE510 como superíndice. Con `d2.glb` inyectado, la fachada muestra **el logo del propio modelo** (no se dibuja otro encima) y el letrero colgante de la caja es una **copia de las mallas del logo del modelo**. Sin el modelo, el mismo logo se arma con los contornos trazados del `.blend` (pocos puntos, low poly) sobre una franja azul noche, como la fascia del modelo. Si `epilogue_location` no es «D2», el logo cede su lugar al nombre.
- **Speedmin** (`world/products/food/speedmin.blend` y la lata del video MECANICAS): amarillo limón #FAC721, «SPEEDMIN» en mayúsculas condensadas color carbón #171A1F y el rayo carbón debajo (contorno del rayo del modelo). Así es el afiche de la vitrina y, si no se inyecta `speedmin.glb`, la lata de respaldo de la caja.
- **Admiria** no tiene referencia en `world/`: conserva su logo propio.

## Modelos de R3 (inyección)

| Plano | Modelos (id) | Animación |
|---|---|---|
| `news_studio` | `anchor` | Reposo + brazos y cabeza al hablar (huesos `upper_arm/forearm`, `neck/head`) |
| `office_error` | `employee_m1`, `employee_f1` (sentados en `office_chair`), `employee_f2` (brazos cruzados), `employee_m2` (manos en la cabeza), `protagonist`, `computer_desk`, `monitor` (escala 0,1) con ERROR | Sentarse en el tramo 18-36, Reposo, giros de cabeza |
| `office_no_code` | `protagonist` sentado, `computer_desk`, `monitor`, `office_chair`, `desk_lamp`, `employee_f1` | Las manos van al teclado, tiemblan y se retiran |
| `building_silent` | `three_story_luxury_building` de noche | Paneles emisivos alineados a cada vidrio del modelo (se calculan de su malla) que se apagan uno a uno; persiana y CERRADO en su puerta |
| `d2_storefront` | `d2` (fachada), `protagonist` con delantal y escoba | Barre girando el pecho |
| `d2_register` | `d2` (interior), `cash_register`, `stocked_shelf_d2`, `double_sided_gondola_shelf_d2`, `chest_cooler_d2`, `tall_plant`, `speedmin` y `potato_chips` (escala 0,1) en la banda, `customer_f`, `protagonist` | Escanea con `upper_arm/forearm/hand.R`; la clienta mira el teléfono |
| `credits_night` | `d2` de noche, `protagonist` sentado en una caja | Mira el cielo |

Los personajes usan el `AnimationPlayer` del modelo en modo manual (Reposo en bucle, Sentarse fijo en su tramo sentado) y, después del clip, gestos por hueso con `Skeleton3D.set_bone_pose_rotation`. El delantal y la escoba van en `BoneAttachment3D` (`chest`, `pelvis`). Los muebles se apoyan en el suelo midiendo su caja (algunos traen el origen en el centro).

Cada pantalla tiene subtítulo. Ningún texto fijo nombra personas ni empresas reales: lo dibujado son marcas ficticias del GDD (D2, SPEEDMIN, Human) y rótulos genéricos.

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
| `ticker_speed`, `reduce_motion` | 140, `false` | Movimiento. `reduce_motion` deja la cámara quieta y quita parpadeos fuertes. |

## Licencias

Los modelos 3D son de R3 (equipo del proyecto) y llegan por inyección; lo demás son primitivas de Godot generadas por código (`scripts/ending_stage.gd`), la viñeta es un shader propio y la fuente es la del tema (`theme/`).
