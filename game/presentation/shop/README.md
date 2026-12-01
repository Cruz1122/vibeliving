# Tienda (R4-29, #137)

Una sola pantalla para comprar y vender en D2 y Ntronix. Pinta los datos que recibe y emite intenciones; no cambia saldo ni inventario. API y reglas: [`docs/contracts/presentation_shop.md`](../../../docs/contracts/presentation_shop.md).

| Escena | Qué es |
|---|---|
| `shop.tscn` | Escena pública que monta R1. |
| `shop_playground.tscn` | Prueba aislada con un stub de saldo, catálogo y activos (`scripts/shop_stub.gd`). Los precios de prueba viven solo ahí. |

```bash
"$GODOT_PATH" --path . res://game/presentation/shop/shop_playground.tscn
"$GODOT_PATH" --headless --path . -s res://game/presentation/shop/tests/test_shop.gd
```

En el playground: comprar en D2, pulsar «Saldo 10» y fallar una compra, abrir Ntronix y vender la lámpara de 200 lucas (suma 100), cambiar de etapa para desbloquear productos. Esc cierra la tienda; con la tienda cerrada, Esc cuenta como pausa.

Sin recursos nuevos: usa el tema, la fuente, el botón y el desenfoque de `theme/` y `menus/`. Los íconos se dibujan por código (`scripts/shop_icon.gd`).
