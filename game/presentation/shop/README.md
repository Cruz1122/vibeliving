# Tienda (R4-29, #137)

**Decisión del equipo del 1/12: compra física; R5 registra el cambio frente a la tabla 30 del GDD.** En D2 y Ntronix el jugador se acerca al objeto expuesto y lo compra ahí, sin pantalla de catálogo. La venta, que no tiene objeto en el mundo, pasa a un panel compacto que R1 abre desde un mostrador o donde decida.

Las escenas pintan los datos que reciben y emiten intenciones; no deciden precios ni si se puede pagar, y no cambian saldo ni inventario. API y reglas: [`docs/contracts/presentation_shop.md`](../../../docs/contracts/presentation_shop.md).

| Escena | Qué es |
|---|---|
| `shop.tscn` | Texto flotante junto al artículo, sin panel detrás (con una sombra suave): nombre, precio en palabras con `CurrencyFormat` («200 lucas», «9 palos»), sin insignia «$» y el botón «Mantén E para comprar». Mantener la tecla llena el botón con un verde tenue y, al completarse, emite la compra; soltar antes cancela sin emitir. Sin confirmación aparte. El saldo insuficiente es una línea de texto más; un artículo bloqueado por etapa no escribe línea (revisión del equipo del 2/12): su botón se atenúa. En ambos casos el botón no se llena. R1 la coloca con `show_item_prompt(item_id, data, screen_position)` y `hide_item_prompt()`, y empieza a llenar con `start_purchase_hold()`. |
| `sell_panel.tscn` | Panel compacto de venta con los activos y su precio de recompra ya calculado; cada fila se vende con el mismo patrón, «Mantén E para vender» (la tecla sigue el atajo actual de `interact`) (ratón, Enter o el botón de interactuar). |
| `shop_catalog.tscn` | **Catálogo retirado por decisión del usuario (5/12): las tiendas no tienen menú de compras.** Lo creó R1 en #249 y se conserva con la misma API (`configure`, `set_products`, `set_assets`, `show_purchase_result`, `show_sale_result` y las señales `purchase_requested`, `sale_requested`, `close_requested`) para no romper `main.tscn`. Ya no tiene lista, descripción ni «Volver»: `configure()` solo muestra un aviso corto con el estilo del aviso de interacción («Entra a D2 y acércate a un producto para comprarlo»), lo deja 2,5 s y emite `close_requested` para volver al mundo. No toma el ratón ni el foco; los demás métodos guardan los datos y no hacen nada más. **Pendiente para la compra física:** R1 sustituye `_open_shop` por interactuables por producto que usen la etiqueta de `shop.tscn` («Mantén E para comprar»); R3 amuebla el interior de D2 y Ntronix con los modelos de `game/world/furnishings/stores` y `game/world/products`. |
| `shop_playground.tscn` | Prueba aislada: cuatro exhibidores simulados (rectángulos de color), un mostrador de recompra y un stub de saldo, catálogo y activos (`scripts/shop_stub.gd`). Los precios de prueba viven solo en el stub. |

```bash
"$GODOT_PATH" --path . res://game/presentation/shop/shop_playground.tscn
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_sell_panel.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop_playground.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop_catalog.gd
```

En el playground: acerca el cursor a un exhibidor o pulsa 1-4 para ver su etiqueta; mantén E (o el clic sobre el exhibidor) hasta que el botón se llene para comprar. El 1 (Silla) se puede comprar, el 2 (Celular) muestra «Saldo insuficiente» con 200 lucas, el 3 y el 4 están bloqueados por etapa (botón atenuado, sin línea de etapa). «Etapa» los desbloquea y «Saldo 10» / «Saldo 10.000» cambian el saldo. El 5 (o clic en el mostrador) abre el panel de venta: mantener «Vender» de la lámpara de 200 lucas suma 100. Esc cierra el panel sin pausar; con solo la etiqueta, Esc cuenta como pausa. El tiempo de mantener es `hold_seconds` (0,8 s, PROVISIONAL R5).

Sin recursos nuevos: usa el tema, la paleta, la fuente y el desenfoque de `theme/` y `menus/`. El botón de mantener (`scenes/hold_button.tscn`) dibuja su relleno por código; el candado de las filas y la insignia «$» del precio también (`scripts/shop_icon.gd`).
