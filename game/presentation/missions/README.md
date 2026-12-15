# Misiones: objetivos no invasivos

- **Escena pública:** `res://game/presentation/missions/mission_tracker.tscn`
  (`CanvasLayer`, arriba a la derecha debajo del saldo; se desplaza a la
  izquierda con un fade mientras el celular está abierto).
- **Datos:** `res://game/content/missions/mission_chain.tres`; esquemas en
  `game/core/schemas/missions/`.
- **Manager:** `game/app/missions/mission_manager.gd` (nodo de `SessionFlow`, no
  autoload: ADR-0001).
- **Contrato:** [`docs/contracts/presentation_missions.md`](../../../docs/contracts/presentation_missions.md).

La lista no tiene panel, caja ni fondo: título y sub-tareas con contorno/sombra.
Las teclas se dibujan con `KeyCap` a partir del **InputMap real**; no hay
teclas escritas en el texto. Cada tarea se rellena de verde de izquierda a
derecha, muestra un contador cuando es numérica y desaparece con un check al
completarse. Un `SubViewportContainer` transparente muestra el modelo low-poly
que pida la misión/tarea.

## Playground

Recorre las 12 misiones sin jugar, con botones para rellenar una tarea, completarla,
completar la misión, saltar entre misiones, activar el recorrido automático y probar
`reduce_motion` y la escala:

```bash
godot --path . res://game/app/missions/mission_playground.tscn
```

## Pruebas

```bash
godot --headless --path . -s res://game/presentation/missions/tests/test_mission_tracker.gd
godot --headless --path . -s res://tests/integration/test_mission_flow.gd
godot --headless --path . -s res://game/app/missions/tests/test_mission_playground.gd
```
Para ver la UI en el juego real, corre `game/app/app_root.tscn` o `main.tscn`
con ventana; no uses capturas headless para juzgar el anclaje (en headless el
tamaño de la ventana no es fiable).

## Cadena y pasos del tutorial (TUT)

La cadena trae **12 misiones**, en este orden (`mission_chain.tres`): `m01_first_steps`,
`m02_phone_unemployment`, `m04_dashboard_nobody_asked`, `m05_sleep_for_the_weak`,
`m03_basic_consumerism`, `m07_home_showroom`, `m06_boss_does_not_love_you`,
`m08_dopamine_express`, `m09_startup_pretend`, `m10_people_pretending`,
`m12_better_tools_same_vices`, `m13_enterprise_top_floor`. Los ids `m11` y `m14` no existen.

Correspondencia aproximada con los pasos del catálogo (`12_interface_controls_tutorial.md`):

- **TUT-002** (moverse y abrir el celular) → `m01_first_steps`, `m02_phone_unemployment`.
- **TUT-003** (LinkedOut y Crews) → `m02_phone_unemployment` (perfil y Mensajes).
- **TUT-004 / TUT-005** (primer encargo, portátil y entrega) → `m04_dashboard_nobody_asked`.
- **TUT-006** (barras, compra y descanso) → `m05_sleep_for_the_weak`, `m03_basic_consumerism`.
- **TUT-007** (dormir varios días → cinemática del cuento → Aserrador) **no tiene misión propia**: el
  desbloqueo del Aserrador es un hito narrativo que dispara el sueño, entre `m03_basic_consumerism` y
  `m06_boss_does_not_love_you`.
- **TUT-008** (primera reunión) → `m07_home_showroom`, `m06_boss_does_not_love_you`.
- **TUT-009** (Startup) → `m09_startup_pretend`, `m10_people_pretending`.
- **TUT-010** (Enterprise) → `m13_enterprise_top_floor`.
