# Tutorial: ayudas contextuales (R4-34 #142)

Ayudas tipo Driver.js (TUT-001): resaltan uno o varios elementos, muestran una instrucción corta y esperan. Se cierran con **Tab** o con el botón «Entendido» y **no bloquean el juego** (no pausan, no capturan el ratón ni las teclas del juego). Contrato: [`docs/contracts/presentation_tutorial.md`](../../../docs/contracts/presentation_tutorial.md).

| Archivo | Uso |
|---|---|
| `tutorial_help.tscn` | **Pública.** `Control` a pantalla completa que R1 monta encima del HUD. |
| `tutorial_playground.tscn` | Prueba aislada: cuarto low-poly del título, HUD, celular y sustitutos del acceso rápido y del aviso «E · Interactuar». Botones con los eventos del juego y «Recorrido automático» (para grabar la demo). F1 oculta el panel. |
| `stubs/tutorial_texts_stub.gd` | **COPIA** de los textos del catálogo de R5 (#195, PR #212). Solo playground y pruebas. Se borra cuando R1 inyecte el catálogo real. |
| `stubs/tutorial_flow_stub.gd` | Sustituto de R1 (#110, #154): cuándo sale cada ayuda, cuándo se completa y el registro guardado. Se borra al integrar. |
| `assets/shaders/spotlight.gdshader` | Oscurece todo menos los elementos resaltados. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/tutorial/tutorial_playground.tscn`

## Quién decide qué

- **La vista** pinta lo que recibe: textos (`set_help_texts`), ayudas ya hechas (`set_done_helps`), qué ayuda mostrar y qué resaltar (`show_help`, `set_help_targets`), y cuándo se completó (`complete_help`). Emite `help_shown`, `help_dismissed`, `help_completed` y `help_hidden`.
- **R1** decide cuándo sale cada ayuda y cuándo se cumple su paso, guarda el registro en la partida (#154) y se lo pasa a la vista al cargar. Una ayuda cerrada o completada no vuelve a salir.
- **R5** escribe los textos (#195). La vista no carga `game/content/`.

## Ayudas del día 1 (#142)

| Ayuda (id del catálogo) | Sale con | Se completa con | Resalta |
|---|---|---|---|
| `step_01_movement_phone` | partida nueva | abrir el celular | acceso rápido |
| `tip_pause_and_close` | abrir el celular | cerrarlo | nada |
| `tip_contracts_balance` | llega la oferta | aceptar el encargo | celular |
| `tip_world_interact` | aparece «E · Interactuar» | interactuar (sentarse) | el aviso |
| `step_03_contract_laptop` | aceptar el encargo | primer Enter | portátil (3D proyectado) |
| `step_04_complete_deliver` | primer Enter | entregar | portátil |
| `tip_quick_access_use` | recibir un objeto | usarlo | acceso rápido |
| `step_06_sleep_days` | entregar | dormir | cama (3D proyectada) |

Estos disparadores viven en el stub de R1: son la propuesta para #110, no reglas de la vista.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_help.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_flow.gd
```
