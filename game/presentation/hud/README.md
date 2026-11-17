# HUD de cuatro barras (R4-06)

- **Escena pública:** `res://game/presentation/hud/hud.tscn`, que R1 monta en `PresentationMount` (#78).
- **Contrato:** [`docs/contracts/presentation_hud.md`](../../../docs/contracts/presentation_hud.md) (#9, en estado *proposed*).
- **API:** `set_bar_value(bar_id: StringName, value: float)`, `get_bar_value(bar_id)` e `is_stress_tint_active()`. El HUD no emite señales.
- **IDs:** `dopamine`, `sleep`, `stress`, `rumination`.
- **Playground:** `hud_playground.tscn`. Cuatro deslizadores mueven el stub `_stubs/bar_state_stub.tscn`, que alimenta el HUD igual que lo hará `AppRoot`.
- **Test:** `"$GODOT_PATH" --headless --path . -s res://game/presentation/hud/tests/test_hud.gd`

## Aspecto y efectos

- Filas sin fondo: ícono, nombre en blanco con contorno oscuro y barra redondeada con el porcentaje (pequeño) **dentro** de la barra.
- **Dopamina:** iridiscencia fría (violeta, azul, cian, aguamarina, lavanda), sin colores cálidos ni destellos, con aspecto de «lucidez mística». Dos capas del degradado se mezclan como la luz sobre una pompa de jabón, con un velo de aurora y un brillo perlado; cuanto más alta, más se mueve y más brilla. Los colores se cambian en `rainbow_colors`.
- **Estrés:** la barra palpita desde el 50 %, y en cada latido crece y se tiñe de un rojo más intenso, sincronizado con el pulso (`stress_pulse_color`, `stress_pulse_redden`). Late más rápido y más fuerte al acercarse al 100 %. Al 100 % la barra se pone roja y la pantalla se tiñe de rojo, más intenso en los bordes.
- **Sueño:** desde el 60 % la pantalla se va oscureciendo hacia azul oscuro (con la misma forma que el tinte de estrés) y los párpados se cierran lentamente desde arriba y abajo, cada vez más.
- Los íconos (cerebro, Zz, rayo y nube) se dibujan por código y son provisionales hasta que exista el arte final.

## Configurar sin tocar código

Todos los parámetros viven en el recurso **`hud_style_default.tres`** (script `scripts/hud_style.gd`, tipo `HudStyle`). Ábrelo en el editor y cambia los valores en el Inspector, agrupados en *Bars*, *Dopamine iridescence*, *Stress* y *Sleep*. También se puede crear otro `.tres` (por ejemplo un preset de «movimiento reducido») y asignarlo a la propiedad `style` del nodo `Hud`.

- `reduce_motion`: apaga todo el movimiento (arcoíris, pulso y párpados) pero mantiene los tintes. Pensado para opciones de accesibilidad.
- Todos los valores son **PROVISIONALES (R5)**.
