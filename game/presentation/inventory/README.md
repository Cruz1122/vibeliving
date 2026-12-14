# Inventario (estilo Minecraft / Roblox)

Pantalla de inventario que R1 monta en el juego (pedido del usuario, 7/12). Contrato: [`docs/contracts/presentation_inventory.md`](../../../docs/contracts/presentation_inventory.md).

- **Escena pública:** `inventory.tscn` (raíz `Control` a pantalla completa con el tema). Oscurece el fondo y bloquea el ratón.
- **Qué muestra:** una cuadrícula de ranuras cuadradas y gruesas (6 columnas, mínimo 4 filas, las vacías se ven), cada objeto girando despacio en 3D, la insignia `×4` abajo a la derecha si hay más de una unidad, el nombre en una etiqueta flotante al pasar el ratón o con el foco, un panel de detalles (modelo grande, nombre, `Cantidad: ×N`, descripción) con **Colocar en el mundo** y **Guardar en inventario**, la fila de **Acceso rápido** con el mismo formato del HUD (figuras por distancia a la ranura marcada, vidrio teñido con el color del objeto, giro lento, teclas dibujadas), y **Cerrar**. Todas las teclas se muestran como teclas dibujadas (`theme/scripts/key_cap.gd`): **F** (o **RT** en mando) Colocar en el mundo, **G** Guardar en inventario, **Tab** / **Esc** Cerrar, **1**-**4** asignar.
- **API:** `set_items(items)` (diccionarios `id`, `display_name`, `description`, `count`, `placeable`, `placed`, `model`, `icon_kind`), `set_hotbar(ids)`, `select_item(id)`, `set_reduce_motion(on)`. Señales: `hotbar_assign_requested(slot, item_id)`, `place_requested(item_id)`, `store_requested(item_id)`, `close_requested()`. La vista solo pide: R1 responde con `set_hotbar` / `set_items`.
- **Asignar al acceso rápido:** arrastrar un objeto a una ranura de abajo, elegirlo y pulsar 1-4, o elegirlo y hacer clic en la ranura. Si no hay nada elegido, pulsar una ranura muestra un aviso en el panel de detalles. Clic derecho vacía la ranura (`item_id = &""`).
- **Teclado y mando:** las acciones `ui_*` mueven el foco por la cuadrícula y el foco selecciona; un único anillo de foco del tema. `Tab` o `Esc` piden cerrar. Mientras está abierto, R1 debe apagar las teclas del HUD con `set_quick_access_input_enabled(false)`.
- **Rendimiento:** solo las ranuras con modelo crean un `SubViewport` pequeño (96 px; 80 px en el acceso rápido; 192 px en el detalle) con mundo 3D propio, la misma técnica que `set_slot_preview` del HUD (`scripts/item_preview.gd`). Se dibuja una vez cuando cambia el modelo y se queda quieta; solo la vista grande del detalle (el objeto seleccionado) gira, redibujando como máximo 12 veces por segundo y solo mientras se ve.
- **Playground:** `inventory_playground.tscn`. Su script hace de dueño del inventario (R1) con la lista del juego (Celular, WasteStation, Vaper nivel 1 y 2, Portátil básico, Papas, Speedmin) y los modelos sustitutos de `_models/` (el Vaper nivel 2 usa una primitiva). Responde a las intenciones; `Tab` cierra y vuelve a abrir.
- **Tests:** `"$GODOT_PATH" --headless --path . -s res://game/presentation/inventory/tests/test_inventory.gd`.

| Archivo | Qué hace |
|---|---|
| `scripts/inventory.gd` | Raíz: arma la pantalla, guarda ítems y acceso rápido, entrada y señales |
| `scripts/inventory_slot.gd` | Ranura de la cuadrícula (botón, modelo o ícono, insignia, arrastre) |
| `scripts/inventory_hotbar_slot.gd` | Ranura del acceso rápido con la figura del HUD (`hud/scripts/hud_quick_shape.gd`), recibe objetos arrastrados |
| `scripts/item_preview.gd` | Vista 3D pequeña que gira (SubViewport propio) |
| `scripts/inventory_playground.gd` | Stub del dueño del inventario para el playground |
