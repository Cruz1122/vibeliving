# Tutorial: ayudas contextuales (R4-34 #142, R4-41 #181, R4-42 #182)

Ayudas tipo Driver.js (TUT-001): resaltan uno o varios elementos, muestran una instrucción corta y esperan. Se cierran con **F1** o con el botón «Entendido» y **no bloquean el juego** (no pausan, no capturan el ratón ni las teclas del juego). Contrato: [`docs/contracts/presentation_tutorial.md`](../../../docs/contracts/presentation_tutorial.md).

La tecla era **Tab** (R5), pero R1 asignó Tab al inventario y `SessionFlow._input` la recibe antes que la ayuda: con una ayuda visible, Tab abría el inventario. La tecla de cierre no puede pertenecer a ninguna acción del proyecto (lo comprueba una prueba); las letras son de El Aserrador y de los campos de LinkedOut, y Enter es del vibecoding. `# PROVISIONAL (R5)`.

Sin `targets`, la tarjeta deja libre la franja `avoid_band` (72 %–94 % del alto: el panel de tiempo del vibecoding con «Zona de acierto», Avance y Calidad, y el acceso rápido del HUD) y se coloca justo encima. Es solo un valor por defecto seguro: lo correcto sigue siendo que R1 pase `targets` (o `set_help_targets`) para ponerla junto a lo que explica.

| Archivo | Uso |
|---|---|
| `tutorial_help.tscn` | **Pública.** `Control` a pantalla completa que R1 monta encima del HUD. |
| `tutorial_playground.tscn` | Prueba aislada: cuarto low-poly del título, HUD, celular y sustitutos del acceso rápido y del aviso «Clic derecho · Interactuar». Botones con los eventos del juego y «Recorrido automático» (para grabar la demo). F2 oculta el panel (F1 cierra la ayuda). |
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
| `tip_world_interact` | aparece «Clic derecho · Interactuar» | interactuar (sentarse) | el aviso |
| `step_03_contract_laptop` | aceptar el encargo | primer Enter | portátil (3D proyectado) |
| `step_04_complete_deliver` | primer Enter | entregar | portátil |
| `tip_quick_access_use` | recibir un objeto | usarlo | acceso rápido |
| `step_06_sleep_days` | entregar | dormir | cama (3D proyectada) |

## LinkedOut y Crews, barras y dormir (#181)

| Ayuda | Sale con | Se completa con | Resalta |
|---|---|---|---|
| `step_02_linkedout_crews` | abrir el celular | perfil creado **y** Crews abierto (TUT-003); entonces el stub pide a R1 `send_intro_offer_by_crews` | botón de LinkedOut y, con el perfil hecho, el de Crews (etiqueta con el nombre de la app) |
| `step_05_bars_shop_rest` | cerrar el paso 4 | comprar algo o descansar (TUT-006) | las cuatro barras del HUD |
| `tip_bars_polarity` | cerrar el paso 5 | solo se cierra | las barras |
| `step_06_sleep_days` | cerrar el paso 5 y cada anochecer | fin de la cinemática del cuento (TUT-007). Dormir la oculta sin marcarla: vuelve el siguiente anochecer | la cama |
| `tip_leisure_time` | abrir ScrollTok | solo se cierra (cerrar el celular la oculta) | el celular |
| `tip_shower_elucubracion` | usar la ducha | solo se cierra | nada |

El stub guarda aparte las ayudas **cerradas** (`done`) y los pasos **completados** (`completed`, registro de #154) en `to_save()`; tras cargar, R1 pasa `get_done()` a `set_done_helps()` y ningún paso completado vuelve a salir.

## Primera reunión, Startup y Enterprise (#182)

| Ayuda | Sale con | Se completa con | Resalta |
|---|---|---|---|
| `step_07_first_meeting` | empieza una reunión, **solo después** de la cinemática del cuento | termina la reunión, gane o pierda (TUT-008) | palabra, reloj y efecto de la frase, cada uno con su etiqueta |
| `step_08_startup_hiring` | comprar Startup | asignar el primer empleado (TUT-009) | la estación (el escritorio en el playground) |
| `tip_team_supervision` | abrir el personal, desde Startup | solo se cierra | el celular |
| `step_09_enterprise_policies` | comprar Enterprise | abrir las políticas o delegar (TUT-010) | Crews (allí viven las políticas, OQ-14) |

Orden (TUT-011): el stub bloquea las reglas por `requires` (hechos previos) y `min_stage` (etapa comprada, guardada en la partida). Un hecho ocurrido **antes** del desbloqueo no completa el paso (asignar en Freelancer no cierra el paso 8). El texto del paso 9 no menciona los 14 días (prueba). Que la reunión cambie las condiciones del contrato es de R2: la vista solo resalta el efecto.

Estos disparadores viven en el stub de R1: son la propuesta para #110/#154, no reglas de la vista.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_help.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_flow.gd
```
