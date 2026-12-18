# Cinemáticas (R4-31 #139, R4-43 #183, #184)

Secuencia final del juego: **noticiero ficticio de Admiria (S10) → montaje con subtítulos, de la oficina parada al protagonista con delantal en el D2 (S11) → créditos** con los cinco integrantes y el aviso de ficción. Solo **muestra** el guion que recibe y avisa cuándo empieza y termina; R1 decide qué hacer (bloquear al jugador, volver al menú de título, marcar la partida como terminada).

Contrato propuesto: [`docs/contracts/presentation_cinematics.md`](../../../docs/contracts/presentation_cinematics.md).
GDD 1.1.0: §3.2.1, §3.2.3, Tabla 25 (S10, S11), fig. 8 (p. 29-30), arte p. 40-42. Requisitos: NAR-003, NAR-013, NAR-014, NAR-020, UIX-008, PRG-023, AST-044.

| Escena / archivo | Uso |
|---|---|
| `ending_sequence.tscn` | **Pública.** `Control` a pantalla completa, oculto mientras no se usa, `process_mode = ALWAYS`. |
| `cinematics_playground.tscn` | Prueba aislada: un menú de título **de prueba** con los botones «Reproducir la secuencia final», «Reproducir la introducción» y «Reproducir el cuento del aserrador» (este último muestra «Desbloqueado: El Aserrador» al terminar); al llegar `ending_finished` vuelve a ese menú y cuenta las teclas que llegaron al «mundo» durante el final (debe ser 0). |
| `scripts/ending_stage.gd` | Interno: los decorados 3D low poly animados, construidos en tiempo de ejecución con los modelos de R3 que recibe por `set_model_library` y, donde falte un modelo, con primitivas de Godot (mismo estilo que el cuarto del menú de título). Vive en un `SubViewport` con `own_world_3d`. |
| `scripts/model_library_stub.gd` | **Stub** del playground y las pruebas: carga las copias de `game/presentation/_models/` y las devuelve como `id → PackedScene`. La escena pública nunca lo carga. |
| `assets/shaders/ending_vignette.gdshader` | Interno: viñeta morada suave sobre el 3D, como la del menú de título. |
| `scripts/ending_script_stub.gd` | **Stub** con una copia del texto de la PR #211 (#148, R5). Solo lo usan el playground y las pruebas; la escena pública nunca lo carga. Se borra cuando #148 se fusione. |
| `tests/test_ending_sequence.gd` | Pruebas headless. |
| `intro_cinematic.tscn` | **Pública.** Introducción S01 «la renuncia» (#183). Ver abajo. |
| `scripts/story_cinematic.gd` | Script de las cinemáticas cortas de historia: un plano 3D por subtítulo de un `CinematicScriptData` (#194). |
| `scripts/intro_stage.gd` | Interno: decorados 3D de la introducción. **Extiende `ending_stage.gd`** (misma cámara, luces, personajes con `Rig_Humano`, primitivas de respaldo) y añade sus decorados por los ganchos `_knows_set`, `_model_ids`, `_build_extra_set`, `_animate_extra_set`, `_animate_extra_rig`, que el final nunca usa. Las caras siguen la historia: `FEELINGS` dice, por plano (`"decorado:plano"`) y persona, qué emoción lleva desde cada segundo. El cordón del carné y la corbata van cosidos a la ropa (`_sewn`) y se doblan con ella. El puesto del protagonista en BuroSoft es el mismo en todas las escenas (`_cubicle`). |
| `scripts/intro_script_stub.gd` | **Stub** con una **copia** del texto de `intro_script.tres` de la PR #214 (#194, R5). Solo playground y pruebas. Se borra cuando #194 se fusione y R1 inyecte el recurso real. |
| `tests/test_intro_cinematic.gd` | Pruebas headless de la introducción. |
| `aserrador_cinematic.tscn` | **Pública.** Cuento S04 «Que pase el aserrador» (#184). Ver abajo. |
| `scripts/aserrador_stage.gd` | Interno: decorados 3D del cuento. **Extiende `intro_stage.gd`** por los mismos ganchos. |
| `scripts/aserrador_script_stub.gd` | **Stub** con las 15 frases del cuento (versión breve, ~70 s), una por plano. Solo playground y pruebas. |
| `tests/test_aserrador_cinematic.gd` | Pruebas headless del cuento. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/cinematics/cinematics_playground.tscn`
Pruebas: `"$GODOT_PATH" --headless --path . -s res://game/presentation/cinematics/tests/test_ending_sequence.gd` y `.../tests/test_intro_cinematic.gd` y `.../tests/test_aserrador_cinematic.gd`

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
| Método | `set_render_quality(msaa, render_scale)` | Antialiasing y escala 3D del decorado. Su `SubViewport` no hereda los del juego, así que R1 pasa las opciones gráficas del jugador. El contenedor (`theme/scripts/native_stage.gd`) dibuja un píxel por cada píxel real de la ventana, sea 720p, 1440p o 4K. |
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
| `d2_storefront` | `d2` (fachada), `protagonist` con delantal y escoba | Barre girando el pecho, con las dos manos en el palo |
| `d2_register` | `d2` (interior), `cash_register`, `stocked_shelf_d2`, `double_sided_gondola_shelf_d2`, `chest_cooler_d2`, `tall_plant`, `speedmin` y `potato_chips` (escala 0,1) en la banda, `customer_f`, `protagonist` | Pasa el producto en la palma derecha sobre el mostrador; la clienta mira el teléfono que sostiene con la derecha (la que levanta `CelularParado`) |
| `credits_night` | `d2` de noche, `protagonist` sentado en una caja | Mira el cielo |

Los personajes usan el `AnimationPlayer` del modelo en modo manual (Reposo en bucle, Sentarse fijo en su tramo sentado) y, después del clip, gestos por hueso con `Skeleton3D.set_bone_pose_rotation`. Las manos que tocan algo no se colocan a ojo: `_reach()` (la muñeca) y `_grip()` (la palma) doblan el brazo hasta un punto del mundo, y `_carried()` da ese punto cuando va en un hueso (el pecho, un muslo, la boca); así llegan al teclado (`_keys_of()`), la escoba, la cuerda de la tarabita, el plato o el tiple en cualquier pose. Lo comprueba `tests/test_cinematic_poses.gd`, con protagonista hombre y mujer. El delantal y la escoba van en `BoneAttachment3D` (`chest`, `pelvis`). Los muebles se apoyan en el suelo midiendo su caja (algunos traen el origen en el centro).

### Personajes modulares con esqueleto (`rig_male`, `rig_female`)

Las cinemáticas usan los maniquíes de game/world/characters/mannequins/ y su vestuario. El juego inyecta el reparto desde game/app/session/cinematic_models.gd.

| Tipo | Firma | Cuándo |
|---|---|---|
| Método | `set_protagonist_look(look: Dictionary)` | En `EndingSequence` y en las cinemáticas de historia. El atuendo del protagonista con las claves de arriba; las que falten salen del atuendo por defecto. Llamarlo antes de reproducir. |
| Consulta | `get_protagonist_outfit() -> Dictionary` (en el escenario) | El atuendo efectivo. |

Atuendo por defecto del protagonista (`DEFAULT_PROTAGONIST_LOOK`): hombre, buzo con capucha (`top 4`), jean (`bottom 1`), pelo rizado (`hair 4`), lentes (`glasses 1`), tenis (`shoes 1`), piel 3 (`RigOutfit.DEFAULT_LOOKS["male"]`). En una partida nueva el jugador elige sexo y peinado en «Crea tu personaje» (`../character_creator/`); `session_flow.gd` guarda ese atuendo en los hitos de la partida (`run_milestones.gd`, clave `protagonist_look`) y lo pasa con `set_protagonist_look()` a la introducción, al cuento (no lo usa: el protagonista no sale) y al final. La ropa es la de cada sexo por defecto (mujer: blusa de manga larga `top 2` en el morado del buzo, jean, lentes, tenis). Toda persona con rig lleva la cara de `RigOutfit.put_face()` (ojos punto, cejas neutras, sonrisa; clave `face` del atuendo) en el hueso `head`.

Cada pantalla tiene subtítulo. Ningún texto fijo nombra personas ni empresas reales: lo dibujado son marcas ficticias del GDD (D2, SPEEDMIN, Human) y rótulos genéricos.

## Bloqueo de la entrada

Mientras `is_playing()`, `_input()` marca como atendido **todo** evento (teclado, ratón, mando): no llega a la interfaz de abajo ni a ningún `_unhandled_input()` (mundo, pausa). Godot entrega `_input()` primero a los últimos nodos del árbol, así que R1 monta esta escena **la última** dentro de `PresentationMount`. Lo que **no** puede impedir es el sondeo directo de `Input` (`Input.is_action_pressed`, típico del movimiento FPS): R1 desactiva el controlador del jugador entre `ending_started` y `ending_finished`.

## Parámetros provisionales (`@export`, `# PROVISIONAL (R5)`)

| Export | Valor | Nota |
|---|---|---|
| `news_line_seconds`, `montage_line_seconds`, `credits_seconds` | 6.0, 6.5, 14.0 | 3 × 6 + 5 × 6.5 + 14 + 1 de fundido = 65.5 s |
| `fade_seconds`, `final_fade_seconds` | 0.35, 1.0 | |
| `fit_to_script_duration` | `true` | Escala las duraciones para que el total sea `estimated_duration_seconds` (65 s en #211). |
| `allow_advance` | `true` | Un toque de Enter o Espacio pasa a la siguiente pantalla. Mantenerlos `hold_skip_seconds` colorea toda la etiqueta y salta el resto del final. |
| `min_seconds_before_advance` | 0.6 | Evita saltarse la noticia con una tecla que ya venía pulsada. |
| `hold_skip_seconds` | 1.0 | El color cubre el letrero entero, no una barra interior. `0` lo desactiva. |
| `montage_stills` | las cinco de arriba | Planos del montaje (NAR-014 deja el montaje a producción). |
| `ticker_speed`, `reduce_motion` | 140, `false` | Movimiento. `reduce_motion` deja la cámara quieta y quita parpadeos fuertes. |

## Licencias

Los modelos 3D son de R3 (equipo del proyecto) y llegan por inyección; lo demás son primitivas de Godot generadas por código (`scripts/ending_stage.gd`), la viñeta es un shader propio y la fuente es la del tema (`theme/`).

## Introducción S01 «la renuncia» (#183, `intro_cinematic.tscn`)

GDD 1.1.0: Tabla 25 (S01), Tabla 26, §1.1, §3.2.1. Requisitos: NAR-003, NAR-004, NAR-015, NAR-016, AST-043. Guion: `intro_script.tres` de la PR #214 (#194), aquí copiado en `scripts/intro_script_stub.gd` hasta que R1 inyecte el real. Por el comentario de Camilo (2/12) el stub ajusta las líneas 1, 2, 3, 5 y 9 para que quede claro que es un recién graduado en su primer trabajo de pocos meses, sin plata y explotado; R5 debe pasarlas a `intro_script.tres`.

Misma técnica y aspecto que la secuencia final: decorados 3D low poly animados en un `SubViewport` propio, personajes de R3 inyectados con `set_model_library` (primitivas si falta un id), viñeta, subtítulos abajo, fundido desde negro al cambiar de decorado y corte entre planos del mismo decorado. **Sin partículas.** Bloquea la entrada igual que el final.

| Tipo | Firma | Cuándo |
|---|---|---|
| Método | `play_cinematic(script: Variant) -> bool` | `script` es un `CinematicScriptData` (#194) u objeto / `Dictionary` con `id`, `subtitles`, `estimated_duration_seconds`. Devuelve `false` si ya se reproduce o no hay subtítulos. |
| Señal | `cinematic_started(cinematic_id: StringName)` | Primer fotograma (`&"intro_resignation"`). Desde aquí consume la entrada. |
| Señal | `beat_changed(beat_index: int)` | Cada subtítulo nuevo. |
| Señal | `cinematic_finished(cinematic_id: StringName)` | Tras el último subtítulo y el fundido a negro. **R1 oculta la vista y da el control en la casa con −80 lucas** (NAR-004) y registra la escena como vista (#154). |
| Métodos | `is_playing()`, `skip_beat()`, `set_reduce_motion(enabled)`, `set_render_quality(msaa, render_scale)`, `set_model_library(models)`, `get_model_ids()` | Igual que en el final. Un toque de Enter o Espacio llama a `skip_beat()`. Mantenerlos `hold_skip_seconds` (1 s) colorea toda la etiqueta de izquierda a derecha y, al completarse, termina el resto de esa historia de una vez. Vale para cualquier id, incluida `aserrador_story`. |
| Consulta | `get_beat_index()`, `get_beat_count()`, `get_subtitle_text()`, `get_current_set()`, `get_current_shot()`, `get_total_duration()` | Para pruebas. |

Planos (`beat_shots`, un plano por subtítulo; el último subtítulo siempre usa el último plano):

1. `burosoft_desk:0` — el protagonista en el cubículo de su **primer empleo**, con el diploma «Ingeniería de Sistemas · Promoción 2026» (recién graduado) y el carné de BuroSoft (los tres datos de NAR-015 van en el subtítulo: recién graduado, veinteañero y sin experiencia laboral: BuroSoft es su primer empleo, decisión del usuario 6/12).
2. `burosoft_floor:0` — la oficina de BuroSoft de noche: todos tecleando, el reloj pasadas las siete, el letrero «¡AQUÍ SOMOS FAMILIA!» y el exjefe vigilando de brazos cruzados.
3. `burosoft_floor:1` — el exjefe junto al escritorio del protagonista, hablando.
4. `burosoft_desk:1` — el monitor con un chat de «Asistente IA» que escribe las respuestas.
5. `burosoft_floor:2` — casi medianoche: el piso vacío, solo él y su lámpara.
6. `burosoft_floor:3` — el exjefe le deja caer tres carpetas de clientes en el escritorio; el protagonista se sobresalta y deja de teclear.
7. `burosoft_desk:2` — suelta el teclado, apaga la pantalla y mira hacia otro lado.
8. `boss_office:0` — entra a la oficina del exjefe, deja el carné sobre el escritorio, se da vuelta y sale; el exjefe se lleva las manos a la cabeza.
9. `burosoft_street:0` — sale caminando (clip `Caminar`) con la misma caja abierta que luego está en su casa (`model_playtest_map._starter_box`) frente a la torre de BuroSoft al atardecer.
10. `home_start:0` — en su casa, sentado ante el portátil, que muestra «Torre de control · Saldo · −80 lucas» en rojo y con signo; al final la pantalla se apaga y ahí empieza el juego.

| Plano | Modelos (id) | Animación |
|---|---|---|
| `burosoft_desk` | `protagonist` (sentado), `computer_desk`, `monitor` (×0,1), `office_chair`, `small_plant`, `employee_f1` | Teclear; soltar el teclado y mirar a un lado |
| `burosoft_floor` | `protagonist`, `former_boss`, `employee_m1/m2/f1/f2` (sentados), `computer_desk`, `monitor`, `office_chair` | Teclear, brazos cruzados, hablar, ofrecer las carpetas |
| `boss_office` | `protagonist`, `former_boss`, `computer_desk`, `monitor` (en el extremo lejano del escritorio), `office_chair`, `tall_plant` | Entra caminando (`Caminar`), se inclina hasta que la palma toca la tabla y deja el carné, se da vuelta y sale caminando; el jefe, de brazos cruzados, se lleva las manos a la cabeza (nunca entran en el monitor: una prueba lo mide) |
| `burosoft_street` | `protagonist` | `Caminar` por el andén (pies sobre él) con la caja apoyada en los dos antebrazos |
| `home_start` | `protagonist`, `computer_desk`, `office_chair`, `laptop` (×0,1), `desk_lamp`, `floor_lamp`, `small_plant`, `phone_tier1`, `coffee_table` | Teclear |

**El exjefe (`former_boss`, NAR-016) solo aparece aquí**: ni el final ni otra escena de `presentation/` lo usan (una prueba lo comprueba). Con los rigs se viste como `INTRO_CAST["former_boss"]` (camisa formal, pantalón de vestir, pelo canoso, zapatos) y la escena le pone una corbata roja; sin ellos, el sustituto es `exec_m2.glb`. BuroSoft es ficticia.

Parámetros provisionales: `line_seconds = 6.0`, `fade_seconds = 0.35`, `final_fade_seconds = 1.0`, `fit_to_script_duration = true` (10 × 6 + 1 = 61 s, escalado a los 60 s del guion), `allow_advance = true`, `min_seconds_before_advance = 0.6`, `hold_skip_seconds = 1.0` (mantener Enter o Espacio colorea toda la etiqueta en 1 s, con las mismas esquinas redondeadas, y salta el resto de la intro; un toque sigue pasando al subtítulo siguiente), `beat_shots`. El saldo inicial (`opening_balance = -80`) es el fijo del GDD (p. 15 y 38).

## Cuento S04 «Que pase el aserrador» (#184, `aserrador_cinematic.tscn`)

GDD 1.1.0: Tabla 25 (S04), §3.2.1. Requisito: NAR-007. Versión breve del cuento de Jesús del Corral (dominio público; el usuario confirmó el permiso para uso interno, 5/12): **15 frases dadas por el equipo (6/12), una por plano, unos 70 s** (las 35 frases literales de 165 s eran demasiado largas). Están en `scripts/aserrador_script_stub.gd` (playground y pruebas); la prueba las lleva embebidas y comprueba texto, orden y número, y que cada una cabe en dos líneas. **Pendiente (R5):** `game/content/narrative/aserrador_story_script.tres` debe llevar estas mismas 15 frases y `estimated_duration_seconds = 70` para que los planos coincidan. `presentation/` no puede referenciar `content/`.

Mismo script que la introducción (`story_cinematic.gd`) y la misma técnica 3D low poly, sin partículas (el aserrín y el humo son cajitas low poly animadas). Los decorados no pintan ninguna palabra: el cuento lo cuentan solo los subtítulos.

Novedades de `story_cinematic.gd` (la introducción no las usa y no cambia):

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `unlock_requested(feature_id: StringName)` | Al terminar, justo antes de `cinematic_finished`, si `unlocks_feature` no está vacío. En el cuento: `&"aserrador"`. **R1 desbloquea El Aserrador** (lo registra #154). |
| Export | `unlocks_feature: StringName` | `&"aserrador"` en el cuento, vacío en la introducción. |
| Export | `play_once: bool` | `true` en el cuento: un segundo `play_cinematic` devuelve `false`. |
| Métodos | `has_played()`, `set_already_played(value)` | R1 restaura el estado al cargar una partida (#154: la escena sale una sola vez por partida). |

Planos (`beat_shots`, uno por frase):

| # | Plano | Qué se ve | Gente (id) |
|---|---|---|---|
| 1 | `cauca_hacienda:0` | La hacienda a medio hacer junto al Cauca, solo dos tablas en los caballetes; el narrador se encoge de hombros. Los dos hablan en campo abierto **delante** del armazón (`HACIENDA_HOUSE_Z = -6`: sus horcones y vigas quedan detrás, nunca alrededor ni entre la cámara y las caras) | `tale_owner`, `tale_newcomer` |
| 2 | `cauca_hacienda:1` | Simón, mano en el pecho: «Yo se las asierro» | `tale_owner`, `tale_newcomer` |
| 3 | `war_camp:0` | Guerra del 85, de noche: Simón y el indio desertan caminando (`Caminar`) con el fusil terciado a la espalda | `tale_newcomer`, `tale_indio` |
| 4 | `montana:0` | Cuatro días por el monte entre chontas, cansados (`Caminar`) | `tale_newcomer`, `tale_indio` |
| 5 | `rio_nus:0` | Desde la otra orilla el de la tarabita, a la vista entre los dos, les grita con las manos en la boca | `tale_ferryman`, `tale_newcomer`, `tale_indio` |
| 6 | `rio_nus:1` | Simón grita «¡Yo soy aserrador!»; después el indio, honrado, se encoge de hombros | `tale_newcomer`, `tale_indio` |
| 7 | `rio_nus:2` | El cajón de la tarabita lleva a Simón a la otra orilla; agarrado de sus cuerdas; el barquero hala la cuerda; el indio se queda, triste | los tres |
| 8 | `mina_conde:0` | El trato con el Conde: apretón de manos en el corredor; dos peones pasan con hachas (`Caminar`) | `tale_count`, `tale_newcomer`, `tale_peon` |
| 9 | `conde_noche:0` | De noche: Simón come del plato en las piernas (hasta `SUPPER_SECONDS`, sin tabaco) y luego canta con el tiple y el tabaco al Conde, su señora y sus dos hijos. La cámara mira entre los dos horcones centrales del corredor y la familia se sienta en arco: ningún horcón ni nadie tapa una cara | `tale_newcomer`, `tale_count`, `tale_lady`, `tale_child`, `tale_girl` |
| 10 | `monte_comino:0` | Marca un comino con el machete; luego, de rodillas en la quebrada, fuma y lava su ropa sobre una piedra | `tale_newcomer` |
| 11 | `aserradero:0` | Delante del andamio (`SAW_PIT_FRONT_Z`, en campo abierto, no entre sus postes), el compañero señala arriba y abajo: «¿de abajo o de arriba?»; Simón se rasca la pierna | `tale_sawyer`, `tale_newcomer` |
| 12 | `aserradero:1` | El chorro de aserrín cae sobre Simón, que corcovea; el compañero cae del andamio (`FALL`) y los dos quedan en el suelo, golpeados (ojo morado, nariz roja) y sin sombrero | `tale_sawyer`, `tale_newcomer` |
| 13 | `aserradero:2` | Simón le ofrece los dos reales y el compañero alarga la mano | `tale_sawyer`, `tale_newcomer` |
| 14 | `sopetran:0` | Su casa (techo a dos aguas) y los quince bueyes en el corral | `tale_newcomer` |
| 15 | `indio_solo:0` | Al atardecer, junto al Nus, el indio solo sentado en una piedra, cabizbajo, los antebrazos en los muslos | `tale_indio` |

La gente del cuento se viste sobre los rigs de R3 con `TALE_CAST`: Simón (camisa blanca y sombrero de paja), el indio de Boyacá, compañero de deserción de Simón (piel cobriza, tono 4 de 5; pelo negro; camisa y pantalón de manta lisos; descalzo; **sin lentes y sin ruana**), el barquero, el Conde (pelo canoso, sombrero de fieltro), su señora, el niño, la niña (`CHILD_SCALE`), los peones y el aserrador compañero. El barquero y los peones llevan alpargatas (tenis con la lona clara `ALPARGATA`), el aserrador zapatos. Los ríos (el Cauca, el Nus, la quebrada) son agua, nunca una vía: `_water()` pone un plano subdividido con `assets/shaders/river_water.gdshader` (azul verdoso, ondas lentas facetadas, quietas con `reduce_motion`), sin franjas encima, y orillas de barro en pendiente. La escena añade sombreros y objetos (fusiles, machete, hachas, tiple, tabaco con la brasa en la punta, serrucho grande, monedas). El protagonista del juego no aparece.

Parámetros provisionales: los mismos que la introducción, `line_seconds = 4.6`; el guion dura 70 s (15 planos de unos 4,7 s; Enter/Espacio avanza).
