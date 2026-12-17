# Crea tu personaje (`character_creator/`)

Pantalla de **dos fases** antes de una partida nueva, sin panel lateral ni contenedor oscuro: los controles flotan directamente sobre la escena 3D con el mismo lenguaje visual de figuras de vidrio del dinero y acceso rápido del HUD (`hud/scripts/hud_quick_shape.gd` + `inventory/scripts/inventory_shape_ring.gd`).

1. **Fase 1 (Identidad):** nombre (píldora translúcida de vidrio) y sexo (Hombre / Mujer) con plano completo del protagonista centrado en su cuarto.
2. **Fase 2 (Pelo):** estilo de pelo (misma píldora de vidrio readaptada con `<` / `>`) y rueda rotativa de **3 colores** a la vez (`anterior`, `activo`, `siguiente`), manteniendo exactamente las mismas proporciones y posiciones de Fase 1 mientras la cámara se acerca directamente a la cabeza.

| Archivo | Uso |
|---|---|
| `character_creator.tscn` | **Pública.** `Control` a pantalla completa con el tema compartido. |
| `character_creator_playground.tscn` | Prueba aislada con los maniquíes del juego y un registro de las señales. |
| `scripts/character_creator.gd` | Script de la pantalla, carrusel de 3 colores y transición de cámara entre fases. |
| `scripts/creator_glass_button.gd` | Botón de icono o muestra de color sobre figura de vidrio `HudQuickShape` (hexágono → círculo al seleccionarse) y anillo de foco `ShapeRing`. |
| `tests/test_character_creator.gd` | Pruebas headless (incluyendo paridad exacta de proporciones entre fases). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/character_creator/character_creator_playground.tscn`
Pruebas: `"$GODOT_PATH" --headless --path . -s res://game/presentation/character_creator/tests/test_character_creator.gd`

## API pública

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `look_confirmed(look: Dictionary)` | Botón icono «Empezar» (`▶`) en Fase 2 o `confirm()`; una segunda llamada en el mismo fotograma se ignora (Enter y clic juntos no confirman dos veces). `look` tiene las claves de atuendo de las cinemáticas (`sex`, `top`, `bottom`, `hair`, `glasses`, `shoes`, `skin`, `face`, y opcionalmente `top_color`, `hair_color` y `name`). |
| Señal | `back_requested()` | Botón icono «Menú» (casa) o `ui_cancel` desde Fase 1 (en Fase 2, `←` y `ui_cancel` vuelven a Fase 1). |
| Método | `set_model_library(models: Dictionary)` / `set_character_models(male, female)` | Inyección de los rigs (`rig_male`, `rig_female`). |
| Método | `get_model_ids() -> PackedStringArray` | `["rig_male", "rig_female"]` (vacío con fábrica de avatar). |
| Método | `use_live_room(world: World3D, stand: Transform3D, props: Array[Node3D])` / `get_preview_world()` / `get_hidden_props()` | La vista previa renderiza en vivo un mundo 3D existente (la casa real del jugador): el `SubViewport` comparte `world`, el estudio propio (entorno, sol, luz de borde) se apaga y personaje y cámara se ubican en `stand` (pose global, mismo encuadre). Los `props` que tapan al personaje o están en su sitio se ocultan y vuelven a mostrarse al salir del árbol. R1 lo llama en ambas entradas (personaje nuevo y armario). Sin llamarlo (playground, pruebas) se usa el estudio propio. |
| Fases | `set_step(step, animate)`, `get_step()`, `next_step()`, `previous_step()`, `get_camera_zoom()` | `Step.IDENTITY` (0) y `Step.HAIR` (1); transición suave de cámara (instantánea con `reduce_motion`). |
| Personalización | `set_character_name(value)`, `select_sex(sex)`, `select_hair(value)`, `step_hair(±1)`, `select_hair_color(index)`, `step_hair_color(±1)`, `set_look(look)`, `confirm()`, `set_reduce_motion(enabled)` | Cambiar de sexo conserva nombre y color de pelo. |
| Consultas | `get_character_name()`, `get_look()`, `get_hair_options()`, `get_hair_name()`, `get_hair_color_index()`, `get_visible_hair_color_indices()`, `get_hair_color_options()`, `get_preview()`, `get_focus_chain()` | Para pruebas y consumidores. |

## Opciones y lenguaje visual

- **Mismas proporciones entre fases:** la píldora superior (`300 × 48`), el bloque central (`208 × 72`) y los botones laterales conservan exactamente el mismo tamaño y posición al pasar de Fase 1 a Fase 2.
- **Lenguaje visual del dinero (`hud_balance.gd` / `hud_quick_shape.gd`):** hexágonos de vidrio translúcido con brillo superior, borde iluminado y giro lento; la opción activa (sexo seleccionado o color central) se muestra en círculo iluminado.
- **Píldora compartida:** `NameInput` (Fase 1) y `HairPill` (Fase 2) comparten exactamente el mismo contenedor de vidrio translúcido (`300 × 48`, radio `24 px`, borde `2 px`).
- **Color de pelo al pasar por encima:** con el anillo de colores abierto, pasar el mouse por un color (o llegar con teclado o mando) lo pone al instante. Clic, Enter, Esc o un clic fuera solo cierran el anillo y dejan el último color. Mientras el anillo se abre no cambia nada. Los tonos de piel funcionan igual: pasar por un tono lo pone y el clic solo cierra la lista. El sexo se elige solo con clic, porque reinicia peinado, piel y ropa.
- **Carrusel de 3 colores:** muestra únicamente `anterior` (hexágono `56 px`), `activo` (círculo `72 px`) y `siguiente` (hexágono `56 px`), rotando de forma cíclica por los 8 tonos (por clic o rueda del ratón; `Original` conserva la textura original del rig).
- **Acciones solo icono:** icono de **casa** (Menú en Fase 1) / `←` (Volver en Fase 2), y `→` (Siguiente en Fase 1) / `▶` (Empezar en Fase 2), sin etiquetas de texto.
- **Giro manual:** arrastrar con el ratón o usar el stick derecho en cualquiera de las dos fases; el giro automático espera `HAND_PAUSE` segundos tras girar a mano.
