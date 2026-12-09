extends RefCounted
## Stand-in for what R1 passes to OptionsMenu.set_input_bindings (session_flow.gd
## reads InputBindings in game/core). Presentation cannot reach that module, so the
## menus playground and the capture script use this copy to show a filled remap
## table. Not used by the public scenes. # PROVISIONAL (R1: mirrors InputBindings.ACTIONS)

const LABELS: Array = [
	[&"move_forward", "Avanzar"], [&"move_backward", "Retroceder"],
	[&"move_left", "Izquierda"], [&"move_right", "Derecha"],
	[&"look_up", "Mirar arriba"], [&"look_down", "Mirar abajo"],
	[&"look_left", "Mirar a la izquierda"], [&"look_right", "Mirar a la derecha"],
	[&"run", "Correr"], [&"jump", "Saltar"], [&"interact", "Interactuar"],
	[&"use_item", "Usar objeto"], [&"open_phone", "Celular"], [&"inventory", "Inventario"],
	[&"assign", "Asignar empleado"], [&"assign_waste_display", "Asignar pantalla a WasteStation"],
	[&"rotate_left", "Girar a la izquierda"],
	[&"rotate_right", "Girar a la derecha"], [&"hands_free", "Manos libres"],
	[&"quick_prev", "Casilla anterior"], [&"quick_next", "Casilla siguiente"],
	[&"quick_variant", "Cambiar vaper"], [&"pause", "Pausa"],
]


## The first keyboard/mouse and the first pad event of each action in the project's
## InputMap, in the shape set_input_bindings expects.
static func bindings() -> Dictionary:
	var out: Dictionary = {}
	for entry: Array in LABELS:
		var action: StringName = entry[0]
		var keyboard: InputEvent = null
		var pad: InputEvent = null
		if InputMap.has_action(action):
			for event: InputEvent in InputMap.action_get_events(action):
				if keyboard == null and (event is InputEventKey or event is InputEventMouseButton):
					keyboard = event
				elif pad == null and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
					pad = event
		out[action] = {&"keyboard": keyboard, &"pad": pad}
	return out


## Fills the remap table of every OptionsMenu under [param menu] (title or pause).
static func feed(menu: Node) -> void:
	var options := menu.find_child("OptionsMenu", true, false) as Control
	if options == null and menu.has_method(&"set_input_bindings"):
		options = menu as Control
	if options != null:
		options.set_input_bindings(LABELS, bindings())
