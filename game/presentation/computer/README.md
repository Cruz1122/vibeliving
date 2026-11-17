# Pantalla del computador (R4-13, #17)

App «Torre de control», avance de la entrega, contrato activo, entrada de prompts (modo intercambiable) y botón «Entregar». Contrato propuesto: [`docs/contracts/presentation_computer.md`](../../../docs/contracts/presentation_computer.md) (#12, PR #85).

| Escena | Uso |
|---|---|
| `computer_screen.tscn` | **Pública.** `Control` de tamaño fijo **1600 × 1000** (16:10, como el mockup) `# PROVISIONAL (R5: tamaño de pantalla)`. Funciona igual como superposición 2D o dentro de un `SubViewport` (#20). |
| `computer_playground.tscn` | Prueba aislada: la pantalla dentro de un `SubViewport` al 75 % y controles que hacen de R1/R2 (avance, nivel, modo, contrato, entrega). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/computer/computer_playground.tscn`

## API pública (raíz)

| Tipo | Firma |
|---|---|
| Señal | `prompt_submitted(text: String, choice_index: int)` |
| Señal | `delivery_requested(contract_id: StringName)` |
| Señal | `computer_close_requested()` |
| Método | `set_tool_level(level: int)`, `get_tool_level() -> int` |
| Método | `set_progress(value: float)`, `get_progress() -> float` |
| Método | `set_contract(contract_id, client_name, title, deadline_label)`, `clear_contract()`, `get_contract_id()` |
| Método | `set_delivery_available(available: bool)`, `is_delivery_pending() -> bool` |
| Método | `set_prompt_enabled(enabled: bool)`, `set_prompt_mode(mode: StringName)`, `get_prompt_mode()`, `set_prompt_choices(choices: PackedStringArray)` |

## Modo de prompt (decisión abierta de R5)

`prompt_mode` (export) o `set_prompt_mode`: `&"free_text"`, `&"choices"`, `&"button"`, `&"hybrid"`. **Por defecto `hybrid`** `# PROVISIONAL (R5: modo de prompt)`: texto libre con sugerencias que llenan el campo y se pueden editar.

| Modo | Se ve | Emite |
|---|---|---|
| `free_text` | Campo + «Enviar» | `(texto, -1)` |
| `choices` | Solo sugerencias (o «Sin opciones» deshabilitado) | `(texto_de_la_opción, índice)` |
| `button` | Botón «Promptear» | `("", -1)` |
| `hybrid` | Sugerencias + campo + «Enviar» | `(texto, índice_si_no_se_editó_o_-1)` |

## Reglas que respeta

- No calcula avance ni calidad: enviar un prompt no cambia la barra; R2 responde con `set_progress`.
- El nivel de herramienta (0-3) solo cambia la barra de título y el nombre del asistente; las pieles completas llegan con #18. El contenido de la app es el mismo en todos los niveles (GCD).
- La app «se construye» al subir el avance (aparecen más tarjetas): es solo visual.
- «Entregar» se habilita solo con `set_delivery_available(true)` y queda «Entregando…» hasta que R1 llame a `clear_contract` o `set_delivery_available(false)`.
- Esc: la primera vez sale del campo de texto; fuera del campo emite `computer_close_requested`.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/computer/tests/test_computer_screen.gd
```
