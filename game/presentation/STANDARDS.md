# Estándares de UI — `game/presentation/` (R4)

Guía corta y verificable para construir interfaces en VibeLiving. Complementa
[`docs/architecture.md`](../../docs/architecture.md), [ADR-0001](../../docs/adr/0001_modularity_and_composition.md)
y [`AGENTS.md`](AGENTS.md). Si algo aquí contradice un ADR o un contrato aprobado, gana el ADR/contrato.

## 1. Estructura por feature

```text
game/presentation/
├── STANDARDS.md              # este documento
├── _stubs/                   # proveedores de estado simulado (descartables)
│   ├── bar_state_stub.tscn
│   ├── scripts/bar_state_stub.gd
│   └── tests/test_bar_state_stub.gd
├── theme/                    # Theme compartido (R4-04)
└── <feature>/                # hud/, phone/, computer/, menus/, sawing/ ...
    ├── <feature>.tscn        # escena pública: la única ruta que R1 instancia
    ├── <feature>_playground.tscn  # escena de prueba aislada (opcional)
    ├── scenes/               # sub-escenas internas
    ├── scripts/              # .gd de la feature
    ├── assets/               # imágenes, fuentes, audio usados solo aquí
    └── tests/                # scripts de prueba headless (test_*.gd)
```

- **Ejemplo real:** [`_stubs/`](_stubs/) ya sigue esta forma (escena pública en la raíz, `scripts/`, `tests/`).
- La escena pública y su playground viven en la raíz de la feature para que su ruta sea estable
  (`res://game/presentation/hud/hud.tscn`); lo interno va en subcarpetas y puede moverse sin avisar.
- Crea solo las subcarpetas que uses; no dejes carpetas vacías.
- Los assets viven junto a la feature que los usa (ADR-0001 §5). Lo compartido por varias features va en `theme/`.

## 2. Nombres

| Elemento | Regla | Ejemplo |
|---|---|---|
| Archivos `.gd`, `.tscn`, `.tres` | `snake_case` en minúscula, sin espacios (lo valida `tools/validate_structure.py`) | `hud_bar_row.tscn` |
| Carpetas | `snake_case` en minúscula | `hud/`, `_stubs/` |
| Nodos en escena | `PascalCase` | `StressBar`, `TintOverlay` |
| Señales de intención | verbo en pasado o `*_requested` | `phone_close_requested`, `prompt_submitted` |
| IDs de dominio | `StringName` en inglés, iguales a los del contrato | `&"dopamine"`, `&"stress"` |
| Parámetros provisionales | `@export` + comentario `# PROVISIONAL (R5: <decisión>)` | `@export var tint_alpha := 0.25 # PROVISIONAL (R5: intensidad del tinte)` |

## 3. API pública de cada escena: señales hacia arriba, métodos hacia abajo

- **Datos entran** por métodos públicos tipados en el nodo raíz de la escena: `set_bar_value(bar_id: StringName, value: float) -> void`.
- **Intenciones salen** por señales del nodo raíz: `signal phone_close_requested()`. La UI **no** decide reglas de dominio; solo avisa lo que el jugador quiso hacer.
- Quien compone (R1, en `game/app/`) conecta las señales y llama a los métodos. La escena nunca busca a su padre ni a hermanos.
- Documenta la API con comentarios `##` encima de cada método/señal pública. Lo que empieza por `_` es privado.
- Cambiar una API pública exige issue + `docs/contracts/<modulo>.md` actualizado + aprobación de R1 y afectados.

## 4. Reglas de dependencia (verificables)

1. **Cero referencias** a `res://game/<otro_modulo>/` desde `game/presentation/` (solo `presentation` y `core`). Lo valida `python tools/validate_structure.py`.
2. **Sin rutas absolutas del SceneTree** (`/root/...`, `get_tree().root.get_node(...)`) hacia otros módulos.
3. **Sin autoloads** ni `GameManager`/`EventBus` genéricos.
4. **Sin valores de balance inventados**: umbrales, tasas o duraciones que el GCD deja abiertos se exponen como `@export` marcados `PROVISIONAL`.
5. Cada escena entregada **abre sola**: `"$GODOT_PATH" --headless --path . --quit-after 60 res://game/presentation/<feature>/<feature>.tscn` sin errores en consola.

Comprobación rápida de las reglas 1 y 2:

```bash
python tools/validate_structure.py
grep -rn --include=*.gd --include=*.tscn -E '/root/|res://game/(app|gameplay|world|content)/' game/presentation/ || echo "OK: sin referencias prohibidas"
```

## 5. Patrón de stub (estado simulado)

Mientras el módulo real (p. ej. `game/gameplay/vitals/`, #36) no exista, la UI se prueba contra un **stub dentro de `presentation/`**:

- Vive en `_stubs/` y **imita la API del contrato** (mismos nombres de métodos, señales e IDs), nada más.
  Ejemplo: [`_stubs/scripts/bar_state_stub.gd`](_stubs/scripts/bar_state_stub.gd) expone `get_bar_value(bar_id)` y `signal bar_changed(bar_id, new_value)`, igual que espera `AppRoot.bind_vitals_to_hud` (#78).
- No contiene reglas de dominio (no simula desgaste, tasas ni fórmulas); solo guarda valores que alguien fija a mano.
- Solo lo usan playgrounds y tests de `presentation/`. **La escena pública nunca depende del stub**: recibe datos por sus métodos.
- Es **descartable**: cuando el contrato real se apruebe y el módulo exista, se borra el stub (o se ajusta si el contrato cambió) en una PR propia.

## 6. Resolución y layout

- Resolución base **1920×1080**, `stretch/mode = canvas_items`, `aspect = expand` (definido por R1 en `project.godot`, #31).
- Usa **containers y anclajes** (`MarginContainer`, `VBoxContainer`, `HBoxContainer`, anclas *Full Rect*), no posiciones absolutas.
- Texto legible a 1080p: tamaño de fuente mínimo **24 px** en HUD. `# PROVISIONAL (R5: tamaño mínimo de texto)`
- El nodo raíz de cada escena de UI es un `Control` con el Theme compartido asignado (`theme/vibeliving_theme.tres`, R4-04).
- Las acciones de entrada de UI disponibles son las de Godot (`ui_accept`, `ui_cancel`, …) y las del proyecto (`ui_confirm`, `ui_back`, `ui_nav_*`, `open_phone`, `pause`).

## 7. Pruebas y verificación

- Cada feature puede tener `tests/test_*.gd`: un script que `extends SceneTree`, prueba la API pública y termina con `quit(0)` si pasa o `quit(1)` si falla.
  Se ejecuta con `"$GODOT_PATH" --headless --path . -s res://game/presentation/<feature>/tests/test_<x>.gd`.
- Antes de abrir PR: `validate_structure.py`, `--import`, escena sola con `--quit-after 60` y los tests de la feature.
- No es posible verificar el aspecto visual en headless: cada PR incluye el comando para abrir la escena en el editor y una captura tomada por el autor.
