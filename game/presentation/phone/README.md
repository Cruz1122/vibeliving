# Celular (R4-09, #13)

Menú dentro del mundo: carcasa vertical, barra de estado, pantalla de inicio con las cuatro apps y navegación (abrir app, Atrás, Inicio, Cerrar). Contrato propuesto: [`docs/contracts/presentation_phone.md`](../../../docs/contracts/presentation_phone.md) (#12, PR #85).

| Escena | Uso |
|---|---|
| `phone.tscn` | **Pública.** `Control` de tamaño fijo **480 × 960** `# PROVISIONAL (R5: tamaño del celular)`. R1 decide dónde colocarlo. |
| `phone_playground.tscn` | Prueba aislada con el stub `_stubs/phone_state_stub.tscn` y registro de intenciones. |
| `scenes/phone_home.tscn` | Interna: barra «Buscar» (filtra las apps; Enter abre la primera) y cuadrícula de apps, como un celular normal. «Silenciar» es la campana de la barra de estado. |
| `apps/placeholder_app.tscn` | Interna: app provisional hasta Crews (#14), LinkedOut (#15) y ScrollTok/Stopify (#16). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/phone/phone_playground.tscn`

## Implementado en esta tarjeta

| API (raíz) | Estado |
|---|---|
| `open_app`, `go_home`, `go_back`, `request_close`, `get_current_app` | Hecho |
| `phone_close_requested`, `mute_requested`, `scrolltok_stop_requested`, `crews_message_opened` (reenviada desde la app) | Hecho |
| `add_crews_message`, `set_crews_message_read`, `remove_crews_message`, `get_unread_count`, `get_crews_messages` | Hecho (contador en el ícono de Crews; la lista llega con #14) |
| `set_muted`, `set_status_time`, `set_scrolltok_active` | Hecho |
| Ofertas de contrato, LinkedOut, Stopify | #14, #15, #16 |

## Apps como escenas hijas intercambiables

`@export var app_scenes: Dictionary[StringName, PackedScene]` asigna una escena a cada id (`crews`, `linkedout`, `scrolltok`, `stopify`); los ids sin escena usan la app provisional. Convención interna (no es API pública):

- La app es un `Control` que llena el área de contenido.
- Si tiene `configure(app_id: StringName, display_name: String)`, el celular la llama antes de añadirla.
- Si tiene `signal message_opened(message_id: StringName)`, el celular la reenvía como `crews_message_opened`.
- Al salir de la app (Atrás, Inicio o Cerrar) la escena se libera.

## Navegación

- Atrás / `ui_cancel` / `ui_back`: desde una app vuelve al inicio; desde el inicio emite `phone_close_requested`.
- Cerrar: emite `scrolltok_stop_requested` (si ScrollTok estaba activo) y luego `phone_close_requested`.
- La navegación no emite señales; el estado del dominio (silenciado, leídos) solo cambia cuando R1 llama al método.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_phone.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/_stubs/tests/test_phone_state_stub.gd
```

## Íconos

Las cuatro fichas se dibujan con formas (sin imágenes externas). Son parodias genéricas de apps de ficción del GCD; no usan logotipos reales.
