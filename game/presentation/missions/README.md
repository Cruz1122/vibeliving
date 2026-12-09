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

Recorre las 14 misiones sin jugar, con botones para rellenar una tarea, completarla,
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
