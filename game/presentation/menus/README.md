# Menús (R4-15, #19)

Pantalla de título, menú de pausa y opciones mínimas. **Solo emiten intenciones**: no cambian de escena, no pausan el árbol y no tocan el audio. Quien compone (R1, en `game/app/`) conecta las señales y decide qué hacer.

| Escena pública | Qué muestra |
|---|---|
| `title_menu.tscn` | Fondo de cuarto morado, logo «VibeLiving» con las cuatro fichas de herramientas, botón verde «Haz click para comenzar» y el eslogan (mockup del GCD). |
| `pause_menu.tscn` | Pantalla atenuada con «Reanudar», «Opciones» y «Salir». Incluye `options_menu.tscn` dentro. `process_mode = ALWAYS`, para que funcione con el árbol pausado. |
| `options_menu.tscn` | Volumen general, música y efectos, y el interruptor de accesibilidad «Reducir movimiento». |
| `menus_playground.tscn` | Prueba aislada: título → juego simulado → Esc para pausar; muestra cada intención emitida. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/menus/menus_playground.tscn`

## API pública

### `title_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `start_requested()` | Botón, clic en cualquier parte, `ui_accept` o `ui_confirm`. |
| Método | `set_reduce_motion(enabled: bool) -> void` | Apaga la pulsación del botón. |
| Export | `pulse_period`, `pulse_amount` | `# PROVISIONAL (R5: title animation)` |

### `pause_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `resume_requested()` | «Reanudar», `pause`, `ui_cancel` o `ui_back` (con las opciones cerradas). |
| Señal | `quit_requested()` | «Salir». R1 decide si vuelve al título. |
| Señal | `volume_change_requested(channel: StringName, value: float)` | Reenviada desde las opciones. |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Reenviada desde las opciones. |
| Método | `set_volume(channel, value)`, `set_reduce_motion(enabled)` | Muestran el estado sin emitir. |
| Método | `show_main()`, `show_options()`, `is_options_open() -> bool` | Navegación interna. |

### `options_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `volume_change_requested(channel: StringName, value: float)` | Al mover un deslizador. `value` normalizado 0.0-1.0. |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Al pulsar «Reducir movimiento». |
| Señal | `back_requested()` | «Volver», `ui_cancel` o `ui_back`. |
| Método | `set_volume(channel: StringName, value: float) -> void` | Muestra el valor (recortado a 0-1) sin emitir. Canal desconocido o NaN: aviso y se ignora. |
| Método | `get_volume(channel) -> float`, `set_reduce_motion(enabled)`, `is_reduce_motion() -> bool` | Estado mostrado. |

Canales: `&"master"`, `&"music"`, `&"sfx"`. `# PROVISIONAL (R1/R5: buses de audio; el audio está bloqueado por #16 y #25)`. Volumen inicial `0.8`: `# PROVISIONAL (R5: volumen por defecto)`.

## «Reducir movimiento» sin acoplar módulos

Las opciones solo emiten `reduce_motion_change_requested(enabled)`. R1 lo conecta a cada escena con movimiento, por ejemplo:

```gdscript
# En game/app/ (R1), no en presentation:
pause_menu.reduce_motion_change_requested.connect(func(on: bool) -> void:
	var style := hud.style.duplicate()  # HudStyle (#10); no modificar el .tres compartido
	style.reduce_motion = on
	hud.style = style
	title_menu.set_reduce_motion(on))
```

El playground hace lo mismo con el título para demostrar el cableado. Ningún menú conoce al HUD.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_menus.gd
```

## Fuera de alcance

- Remapeo de controles (decisión abierta del GCD).
- Aplicar el volumen a buses de audio y guardar las opciones (R1).
