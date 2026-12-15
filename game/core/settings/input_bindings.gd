extends RefCounted
## Player key and gamepad bindings on top of the project's InputMap (user, 7/12).
## Each remappable action keeps one keyboard/mouse binding and one gamepad binding
## that the player can change from Opciones > Controles. Changes go to the InputMap
## at once and persist in their own file; reset brings back the project defaults.
## The project's extra bindings (a second key, a stick axis) stay unless the player
## replaces that device's binding.

const DEFAULT_PATH := "user://input.cfg"
const SECTION := "bindings"
const KEYBOARD: StringName = &"keyboard"
const PAD: StringName = &"pad"
## Bump when the default layout changes in a way that must not be overridden by an
## old input.cfg. Old files are ignored until the player saves a new binding.
const CONFIG_VERSION := 4
const VERSION_KEY := "version"

## Remappable actions and their label in Spanish, in menu order.
const ACTIONS: Array[Array] = [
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
	[&"quick_variant", "Cambiar vaper"], [&"attempt", "Intentar (computador)"], [&"pause", "Pausa"],
]

## Pairs of actions that may share a binding because they are never active in the same
## context: [use_item] in the world and while furnishing, [rotate_right] only while
## furnishing, [assign] only on an employee, [attempt] only at the computer.
const CONTEXT_PAIRS: Array[Array] = [
	[&"use_item", &"rotate_right"], [&"use_item", &"assign"], [&"attempt", &"jump"],
]

## The project's own bindings of every remappable action, read from ProjectSettings once.
## The live InputMap cannot be the source: by the time a second instance is made (after
## returning to the title) it already holds the player's bindings.
static var _project_defaults: Dictionary[StringName, Array] = {}

var _path: String
var _defaults: Dictionary[StringName, Array] = {}


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	_capture_project_defaults()
	for action: StringName in _project_defaults:
		_defaults[action] = _project_defaults[action]


static func _capture_project_defaults() -> void:
	if not _project_defaults.is_empty():
		return
	for entry in ACTIONS:
		var action: StringName = entry[0]
		var setting: Variant = ProjectSettings.get_setting("input/%s" % action, null)
		var events: Array = []
		if setting is Dictionary:
			for event: Variant in (setting as Dictionary).get("events", []):
				if event is InputEvent:
					events.append((event as InputEvent).duplicate())
		elif InputMap.has_action(action):
			events = InputMap.action_get_events(action).map(func(e: InputEvent) -> InputEvent: return e.duplicate())
		if not events.is_empty():
			_project_defaults[action] = events


## The actions bound to [param event] other than [param action], for every game action
## in the InputMap (the menu `ui_*` actions are not game controls and never count).
## Pairs listed in [constant CONTEXT_PAIRS] are not conflicts.
static func find_conflicts(action: StringName, event: InputEvent) -> Array[StringName]:
	var found: Array[StringName] = []
	var device: StringName = device_of(event)
	for other: StringName in InputMap.get_actions():
		if other == action or String(other).begins_with("ui_") or are_context_pair(action, other):
			continue
		for candidate: InputEvent in InputMap.action_get_events(other):
			if device_of(candidate) == device and candidate.is_match(event, true):
				found.append(other)
				break
	return found


static func are_context_pair(a: StringName, b: StringName) -> bool:
	for pair: Array in CONTEXT_PAIRS:
		if pair.has(a) and pair.has(b):
			return true
	return false


## Applies the saved bindings to the InputMap (call once at start).
func load_saved() -> void:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return
	if int(config.get_value(SECTION, VERSION_KEY, 1)) != CONFIG_VERSION:
		# The default layout changed: keep the project defaults instead of
		# resurrecting old bindings. Saving one binding upgrades the file.
		return
	for entry in ACTIONS:
		var action: StringName = entry[0]
		for device: StringName in [KEYBOARD, PAD]:
			var key: String = "%s/%s" % [action, device]
			if not config.has_section_key(SECTION, key):
				continue
			var event: Variant = config.get_value(SECTION, key)
			if event is InputEvent and device_of(event) == device:
				_replace(action, device, event)


## Binds [param event] to [param action] for its device, and saves it.
func set_binding(action: StringName, event: InputEvent) -> bool:
	var device: StringName = device_of(event)
	if not _defaults.has(action) or device == &"":
		return false
	_replace(action, device, event)
	var config := ConfigFile.new()
	config.load(_path)
	if int(config.get_value(SECTION, VERSION_KEY, 1)) != CONFIG_VERSION:
		# Discard the old layout instead of mixing it with the new binding.
		config = ConfigFile.new()
	config.set_value(SECTION, VERSION_KEY, CONFIG_VERSION)
	config.set_value(SECTION, "%s/%s" % [action, device], event)
	config.save(_path)
	return true


## Brings back the project defaults and forgets the saved bindings.
func reset() -> void:
	for action: StringName in _defaults:
		InputMap.action_erase_events(action)
		for event: InputEvent in _defaults[action]:
			InputMap.action_add_event(action, event.duplicate())
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


## {action: {&"keyboard": InputEvent or null, &"pad": InputEvent or null}} for the menu.
func get_bindings() -> Dictionary:
	var result := {}
	for entry in ACTIONS:
		var action: StringName = entry[0]
		if not InputMap.has_action(action):
			continue
		var row := {KEYBOARD: null, PAD: null}
		for event in InputMap.action_get_events(action):
			var device: StringName = device_of(event)
			if device != &"" and row[device] == null:
				row[device] = event
		result[action] = row
	return result


## Spanish labels of the remappable actions, in menu order.
static func get_labels() -> Array[Array]:
	return ACTIONS


static func device_of(event: InputEvent) -> StringName:
	if event is InputEventKey or event is InputEventMouseButton:
		return KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return PAD
	return &""


func _replace(action: StringName, device: StringName, event: InputEvent) -> void:
	for old in InputMap.action_get_events(action):
		if device_of(old) == device:
			InputMap.action_erase_event(action, old)
	var copy: InputEvent = event.duplicate()
	copy.device = -1
	InputMap.action_add_event(action, copy)
