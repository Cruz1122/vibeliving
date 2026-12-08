# Consola de Debug (`game/app/debug/`)

Consola in-game para depuración rápida de economía, fases, ítems, tiempo, oficina, contratos, vitales y teletransporte.

## Controles

| Tecla | Acción |
| --- | --- |
| `\|` (o tecla a la izquierda del `1`) | Abrir / cerrar consola |
| `Esc` | Cerrar consola |
| `Tab` | Autocompletar comandos, aliases y argumentos (`item_id`, fases, contratos, destinos) |
| `↑` / `↓` | Navegar historial de comandos |
| `Enter` | Ejecutar comando |

Mientras la consola está abierta el jugador queda detenido, el mouse se libera y ningún atajo del juego (`M`, `E`, `F`, `0–5`, `Esc`) se filtra al gameplay.

## Estándar para ponchar comandos nuevos

Todo comando se registra sobre `DebugCommandRegistry` (normalmente dentro de `DebugCommands._register_commands()` en `game/app/debug/debug_commands.gd`, o desde un helper propio que reciba `console.registry`):

```gdscript
reg.register(
	"nombre_comando",              # nombre canónico (minúsculas)
	"nombre_comando <arg> [opt]",  # firma mostrada en `help`
	"Qué hace en una línea.",      # resumen en `help`
	_cmd_mi_comando,               # func(args: PackedStringArray) -> Dictionary
	PackedStringArray(["alias"]),  # aliases opcionales
	"categoria",                   # grupo en `help` (economia, items, empresa, ...)
	_complete_mi_comando,          # opcional: func(args: PackedStringArray) -> PackedStringArray
)
```

También existe `reg.register_spec({...})` si prefieres registrar por diccionario.

### Reglas del handler
1. Recibe `args: PackedStringArray` (solo argumentos, sin el nombre del comando).
2. Retorna **siempre** `DebugCommandRegistry.ok(mensaje)` o `DebugCommandRegistry.err(mensaje)`.
3. Usa los parsers compartidos:
   - `DebugCommandRegistry.parse_lukas(token)` → acepta enteros en lukas (`5000`, `-80`, `200l`, `200lukas`) y decimales/enteros en palos (`5p`, `1,5p`, `1.5palos`, `-2p`).
   - `DebugCommandRegistry.parse_int(token)` y `DebugCommandRegistry.parse_float(token)`.
4. Usa los métodos reales de dominio (`economy.credit`, `progression`, `company`, `contracts`, `_inventory.grant`, `session.clock`) y `CurrencyFormat.format(...)` para salidas de dinero.

## Batería de comandos incluida

| Categoría | Comando | Aliases | Ejemplo |
| --- | --- | --- | --- |
| general | `help [cmd]` | `?` | `help money` |
| general | `clear` | `cls` | `clear` |
| general | `status` | `info` | `status` |
| general | `play` | `skip_intro`, `start` | `play` |
| economia | `money <delta>` | `lukas`, `add_money`, `plata` | `money 5p` · `money -80` |
| economia | `set_money <monto>` | `balance` | `set_money 4999` |
| progresion | `stage <freelancer\|startup\|enterprise>` | `phase`, `fase` | `stage startup` |
| items | `give <item_id> [qty]` | `item`, `add_item` | `give computer_basic_laptop 2` |
| items | `items [filtro]` | `catalog`, `ls_items` | `items computer` |
| tiempo | `day [n]` | `next_day`, `sleep` | `day 5` |
| tiempo | `hour [n]` | `hours` | `hour 4` |
| tiempo | `time <HH>` | `set_hour` | `time 17` |
| empresa | `station [startup\|enterprise]` | `add_station` | `station startup` |
| empresa | `hire [indice\|id\|list]` | `contratar` | `hire` · `hire list` |
| empresa | `assign <emp\|all> <contract\|none>` | `asignar` | `assign all intro_dashboard_chispazo` |
| empresa | `tool <station\|all\|computer> <1..4>` | `herramienta` | `tool all 3` |
| empresa | `distract <on\|off\|auto>` | — | `distract on` |
| contratos | `contracts` | `ls_contracts` | `contracts` |
| contratos | `offer [contract_id]` | `add_offer` | `offer` |
| contratos | `accept <contract_id\|first>` | — | `accept first` |
| contratos | `complete [contract_id\|all]` | — | `complete all` |
| contratos | `deliver [contract_id\|all]` | — | `deliver all` |
| jugador | `vitals <full\|dopamine\|sleep\|stress\|rumination> [0..100]` | `bars` | `vitals full` · `vitals stress 80` |
| jugador | `psychosis [on\|off]` | `psicosis` | `psychosis on` · `psychosis off` |
| jugador | `tp <lugar\|x y z>` | `teleport`, `goto` | `tp startup` · `tp 0 1 0` |
| jugador | `room [room_id\|none]` | — | `room startup_floor_1` |

`vitals sleep 95` más `vitals stress 95` activan la psicosis al instante, porque `WellbeingCycle` la revisa con cada cambio de sueño o estrés. `psychosis on` hace ambas cosas de una vez y fija sueño y estrés en 95 %; `psychosis off` los baja a 50 % y las retira.
