# HUD: barras, saldo, hora y acceso rápido (R4-06, R4-28)

- **Escena pública:** `res://game/presentation/hud/hud.tscn`, que R1 monta en `PresentationMount` (#78).
- **Contrato:** [`docs/contracts/presentation_hud.md`](../../../docs/contracts/presentation_hud.md) (#9, en estado *proposed*).
- **API:** `set_bar_value(bar_id: StringName, value: float)`, `get_bar_value(bar_id)` e `is_stress_tint_active()`. Saldo, reloj y acceso rápido (#136): `set_balance`, `set_day`, `set_time`, `set_day_locked`, `set_quick_slot_count`, `set_selected_quick_slot`, `set_quick_access_visible`, `set_quick_access_input_enabled`. Única señal: `quick_slot_select_requested(slot_id)`.
- **IDs:** `dopamine`, `sleep`, `stress`, `rumination`.
- **Playground:** `hud_playground.tscn` (con un fondo de bloques de colores que hace de «mundo» para que se noten los efectos de pantalla). Cuatro deslizadores mueven el stub `_stubs/bar_state_stub.tscn`, que alimenta el HUD igual que lo hará `AppRoot`.
- **Test:** `"$GODOT_PATH" --headless --path . -s res://game/presentation/hud/tests/test_hud.gd` y lo mismo con `tests/test_hud_status.gd`

## Saldo, hora y acceso rápido (#136)

- Debajo de las barras: «Día 04 · 13:20» y el saldo en lucas con punto de miles. El negativo lleva signo menos (−80); el color solo lo refuerza. Hasta recibir datos muestra `--`.
- Aviso del límite de las 04:00 arriba al centro, solo mientras R1 lo indique con `set_day_locked`.
- Cinco ranuras abajo: celular, vaper, papas, Speedmin y Human. La elegida es más alta, con borde grueso y una flecha. El HUD **pide** la ranura y R1 la confirma.
- **El Aserrador** ocupa el 26,7 % inferior de la pantalla, la misma zona que las ranuras: en reuniones se llama a `set_quick_access_visible(false)`. Con el celular u otra pantalla abierta, `set_quick_access_input_enabled(false)` le cede la rueda.
- `scripts/hud_quick_input.gd` lee la rueda y las teclas 1-5. Es **PROVISIONAL (R1)** hasta que existan acciones en `project.godot`.
- `scripts/hud_state_stub.gd` es el stub del playground (saldo, reloj, unidades); se borra cuando lleguen #109 y #115.

## Aspecto y efectos

- Filas sin fondo: ícono, nombre en blanco con contorno oscuro y barra redondeada con el porcentaje (pequeño) **dentro** de la barra.
- **Dopamina:** iridiscencia fría (violeta, azul, cian, aguamarina, lavanda), sin colores cálidos ni destellos, con aspecto de «lucidez mística». Dos capas del degradado se mezclan como la luz sobre una pompa de jabón, con un velo de aurora y un brillo perlado; cuanto más alta, más se mueve y más brilla. Los colores se cambian en `rainbow_colors`.
- **Dopamina en pantalla («lucidez mística»):** desde el 70 % el mundo se transforma. Una aurora iridiscente fría fluye alrededor de todo el borde de la pantalla, el mundo detrás del HUD gana saturación (todo se ve más vivo), aparece una aberración cromática suave hacia los bordes, **ondas de luz difuminadas recorren el borde de la pantalla** como olas que crecen, se juntan y se desvanecen (más rápidas cuanta más dopamina) y el efecto respira lentamente. Shader `assets/shaders/dopamine_aura.gdshader`, que lee la pantalla de fondo.
- **Estrés:** la barra palpita desde el 50 %, y en cada latido crece y se tiñe de un rojo más intenso, sincronizado con el pulso (`stress_pulse_color`, `stress_pulse_redden`). Late más rápido y más fuerte al acercarse al 100 %. **Desde el 40 % (`stress_edge_start`) un resplandor rojo entra por los bordes de la pantalla**, cada vez más ancho, fuerte y rápido. Al 100 % la barra se pone roja y toda la pantalla se tiñe de rojo, más intenso en los bordes.
- **Elucubración:** la barra es **líquida**: se llena de izquierda a derecha como las demás, pero su borde es una superficie que ondula, con espuma, reflejos suaves y burbujitas; al cambiar el nivel el líquido chapotea y se calma (`liquid_*`). Al llegar al 100 % aparecen **una sola vez brillitos etéreos** (destellos lavanda, rosa, dorados y aguamarina que titilan y bajan despacio, `rumination_sparkle_*`). No se repiten mientras siga al 100 %; vuelven solo si baja y vuelve a subir.
- **Sueño:** desde el 60 % la pantalla se va oscureciendo hacia azul oscuro (con la misma forma que el tinte de estrés) y los párpados se cierran lentamente desde arriba y abajo, cada vez más.
- Los íconos (cerebro, Zz, rayo y nube) se dibujan por código y son provisionales hasta que exista el arte final.

## Configurar sin tocar código

Todos los parámetros viven en el recurso **`hud_style_default.tres`** (script `scripts/hud_style.gd`, tipo `HudStyle`). Ábrelo en el editor y cambia los valores en el Inspector, agrupados en *Bars*, *Dopamine iridescence*, *Dopamine screen effect*, *Stress*, *Rumination* y *Sleep*. También se puede crear otro `.tres` (por ejemplo un preset de «movimiento reducido») y asignarlo a la propiedad `style` del nodo `Hud`.

- `reduce_motion`: apaga todo el movimiento (iridiscencia, pulso, párpados, flujo de la aurora, ondas y aberración cromática) pero mantiene los tintes. Pensado para opciones de accesibilidad.
- Todos los valores son **PROVISIONALES (R5)**.
