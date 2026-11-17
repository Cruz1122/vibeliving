# HUD de cuatro barras (R4-06)

- **Escena pública:** `res://game/presentation/hud/hud.tscn`, que R1 monta en `PresentationMount` (#78).
- **Contrato:** [`docs/contracts/presentation_hud.md`](../../../docs/contracts/presentation_hud.md) (#9, en estado *proposed*).
- **API:** `set_bar_value(bar_id: StringName, value: float)`, `get_bar_value(bar_id)` e `is_stress_tint_active()`. El HUD no emite señales.
- **IDs:** `dopamine`, `sleep`, `stress`, `rumination`.
- **Playground:** `hud_playground.tscn`. Cuatro deslizadores mueven el stub `_stubs/bar_state_stub.tscn`, que alimenta el HUD igual que lo hará `AppRoot`.
- **Test:** `"$GODOT_PATH" --headless --path . -s res://game/presentation/hud/tests/test_hud.gd`

Aspecto tomado de los mockups del GCD: cada barra va en una píldora oscura, con barra redondeada y borde claro, y Dopamina con relleno arcoíris. Con estrés al 100 % la barra se pone roja y la pantalla se tiñe de rojo, más intenso en los bordes (shader `assets/shaders/stress_tint.gdshader`). Los íconos (cerebro, Zz, rayo y nube) se dibujan por código y son provisionales hasta que exista el arte final.

Valores provisionales (`@export` en el nodo raíz): `transition_duration` 0.25 s, `tint_base_alpha` 0.22 y `tint_edge_alpha` 0.6.
