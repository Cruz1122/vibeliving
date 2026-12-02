# Tienda (R4-29, #137)

**Decisión del equipo del 1/12: compra física; R5 registra el cambio frente a la tabla 30 del GDD.** En D2 y Ntronix el jugador se acerca al objeto expuesto y lo compra ahí, sin pantalla de catálogo. La venta, que no tiene objeto en el mundo, pasa a un panel compacto que R1 abre desde un mostrador o donde decida.

Las escenas pintan los datos que reciben y emiten intenciones; no deciden precios ni si se puede pagar, y no cambian saldo ni inventario. API y reglas: [`docs/contracts/presentation_shop.md`](../../../docs/contracts/presentation_shop.md).

| Escena | Qué es |
|---|---|
| `shop.tscn` | Etiqueta flotante junto al artículo (nombre, precio en lucas, nivel, «E · Comprar» o el motivo del bloqueo), confirmación pequeña Sí/No y aviso con la respuesta. R1 la coloca con `show_item_prompt(item_id, data, screen_position)` y `hide_item_prompt()`, y abre la confirmación con `open_purchase_confirm()`. |
| `sell_panel.tscn` | Panel compacto de venta con los activos y su precio de recompra ya calculado. |
| `shop_playground.tscn` | Prueba aislada: cuatro exhibidores simulados (rectángulos de color), un mostrador de recompra y un stub de saldo, catálogo y activos (`scripts/shop_stub.gd`). Los precios de prueba viven solo en el stub. |

```bash
"$GODOT_PATH" --path . res://game/presentation/shop/shop_playground.tscn
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_sell_panel.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop_playground.gd
```

En el playground: acerca el cursor a un exhibidor o pulsa 1-4 para ver su etiqueta; E (o clic en el exhibidor) abre la confirmación. El 1 (Silla) se puede comprar, el 2 (Celular, nivel 2) muestra «Saldo insuficiente» con 200 lucas, el 3 y el 4 están bloqueados por etapa. «Etapa» los desbloquea y «Saldo 10» / «Saldo 10.000» cambian el saldo. El 5 (o clic en el mostrador) abre el panel de venta: vender la lámpara de 200 lucas suma 100. Esc cancela la confirmación o cierra el panel sin pausar; con solo la etiqueta, Esc cuenta como pausa.

Sin recursos nuevos: usa el tema, la paleta, la fuente, el botón y el desenfoque de `theme/` y `menus/`. Los íconos (candado, aviso, visto y la flecha de la etiqueta) se dibujan por código (`scripts/shop_icon.gd`).
