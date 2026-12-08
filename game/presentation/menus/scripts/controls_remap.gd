extends VBoxContainer
## Remapping list of Opciones > Controles (user, 7/12): one row per action with its
## keyboard/mouse binding and its gamepad binding (PlayStation names). Pressing a
## binding listens for the next key, mouse button, gamepad button or stick/trigger
## push of that column; Esc cancels (and is not bindable). The view only shows the
## bindings it receives ([method set_bindings]) and emits intents: whoever composes
## it applies them to the InputMap and saves them, then sends the bindings again.

## The player chose [param event] for [param action] (its column follows the device).
signal binding_change_requested(action: StringName, event: InputEvent)
## The player asked to bring back the default controls.
signal reset_requested

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const JuicyButton = preload("res://game/presentation/menus/scripts/juicy_button.gd")
const KEYBOARD: StringName = &"keyboard"
const PAD: StringName = &"pad"
## A stick or trigger counts once pushed this far.
const AXIS_THRESHOLD: float = 0.6
const PAD_BUTTONS := {
	JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
	JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_START: "Options",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "Cruceta ↑", JOY_BUTTON_DPAD_DOWN: "Cruceta ↓",
	JOY_BUTTON_DPAD_LEFT: "Cruceta ←", JOY_BUTTON_DPAD_RIGHT: "Cruceta →",
	JOY_BUTTON_MISC1: "Micrófono", JOY_BUTTON_TOUCHPAD: "Panel táctil",
}
const MOUSE_BUTTONS := {
	MOUSE_BUTTON_LEFT: "Clic izquierdo", MOUSE_BUTTON_RIGHT: "Clic derecho",
	MOUSE_BUTTON_MIDDLE: "Clic central", MOUSE_BUTTON_WHEEL_UP: "Rueda ↑",
	MOUSE_BUTTON_WHEEL_DOWN: "Rueda ↓", MOUSE_BUTTON_XBUTTON1: "Botón lateral 1",
	MOUSE_BUTTON_XBUTTON2: "Botón lateral 2",
}

var _labels: Array = []
var _bindings: Dictionary = {}
var _buttons: Dictionary = {}  # "action/device" -> Button
var _listening: Button = null
var _listen_action: StringName = &""
var _listen_device: StringName = &""
var _grid: GridContainer


func _ready() -> void:
	add_theme_constant_override(&"separation", 12)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 6)
	scroll.add_child(_grid)
	var reset: Button = JuicyButton.new()
	reset.name = "ResetControls"
	reset.text = "Restablecer controles"
	reset.custom_minimum_size = Vector2(340, 52)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.add_theme_font_size_override(&"font_size", 22)
	reset.pressed.connect(reset_requested.emit)
	add_child(reset)
	_rebuild()


## Actions in order, as [action id, Spanish label] pairs.
func set_actions(labels: Array) -> void:
	_labels = labels
	if is_node_ready():
		_rebuild()


## {action: {&"keyboard": InputEvent or null, &"pad": InputEvent or null}}.
func set_bindings(bindings: Dictionary) -> void:
	_bindings = bindings
	_cancel_listen()
	_refresh_texts()


func is_listening() -> bool:
	return _listening != null


## Text shown for [param action] in [param device]'s column (tests).
func get_binding_text(action: StringName, device: StringName) -> String:
	var button: Button = _buttons.get("%s/%s" % [action, device])
	return button.text if button != null else ""


## Starts listening as if the binding button was pressed (tests, gamepad focus).
func listen(action: StringName, device: StringName) -> void:
	var button: Button = _buttons.get("%s/%s" % [action, device])
	if button != null:
		_start_listen(button, action, device)


## Readable name of a binding: keys, mouse buttons and PlayStation pad names.
static func describe(event: InputEvent) -> String:
	if event == null:
		return "—"
	if event is InputEventKey:
		var key: InputEventKey = event
		var code: Key = key.keycode
		if code == KEY_NONE:
			# The headless display server cannot map layouts; show the US-layout name there.
			code = key.physical_keycode if DisplayServer.get_name() == "headless" \
				else DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
		return OS.get_keycode_string(code) if code != KEY_NONE else "?"
	if event is InputEventMouseButton:
		return MOUSE_BUTTONS.get((event as InputEventMouseButton).button_index, "Ratón")
	if event is InputEventJoypadButton:
		var index: int = (event as InputEventJoypadButton).button_index
		return PAD_BUTTONS.get(index, "Botón %d" % index)
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var positive: bool = motion.axis_value > 0.0
		match motion.axis:
			JOY_AXIS_LEFT_X:
				return "Stick izq. →" if positive else "Stick izq. ←"
			JOY_AXIS_LEFT_Y:
				return "Stick izq. ↓" if positive else "Stick izq. ↑"
			JOY_AXIS_RIGHT_X:
				return "Stick der. →" if positive else "Stick der. ←"
			JOY_AXIS_RIGHT_Y:
				return "Stick der. ↓" if positive else "Stick der. ↑"
			JOY_AXIS_TRIGGER_LEFT:
				return "L2"
			JOY_AXIS_TRIGGER_RIGHT:
				return "R2"
		return "Eje %d" % motion.axis
	return event.as_text()


func _rebuild() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.free()
	_buttons.clear()
	for header in ["Acción", "Teclado y ratón", "Mando"]:
		var label := Label.new()
		label.text = header
		label.theme_type_variation = &"BoldLabel"
		label.add_theme_font_size_override(&"font_size", 20)
		label.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
		_grid.add_child(label)
	for entry in _labels:
		var action: StringName = entry[0]
		var caption := Label.new()
		caption.text = entry[1]
		caption.custom_minimum_size = Vector2(300, 0)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.theme_type_variation = &"BoldLabel"
		caption.add_theme_font_size_override(&"font_size", 22)
		_grid.add_child(caption)
		for device: StringName in [KEYBOARD, PAD]:
			var button: Button = JuicyButton.new()
			button.name = "%s_%s" % [String(action).to_pascal_case(), String(device).to_pascal_case()]
			button.custom_minimum_size = Vector2(280, 42)
			button.add_theme_font_size_override(&"font_size", 22)
			button.pressed.connect(_start_listen.bind(button, action, device))
			_buttons["%s/%s" % [action, device]] = button
			_grid.add_child(button)
	_refresh_texts()


func _refresh_texts() -> void:
	for key: String in _buttons:
		var parts := key.split("/")
		var row: Dictionary = _bindings.get(StringName(parts[0]), {})
		(_buttons[key] as Button).text = describe(row.get(StringName(parts[1])))


func _start_listen(button: Button, action: StringName, device: StringName) -> void:
	_cancel_listen()
	_listening = button
	_listen_action = action
	_listen_device = device
	button.text = "Pulsa una tecla…" if device == KEYBOARD else "Pulsa un botón…"


func _cancel_listen() -> void:
	_listening = null
	_listen_action = &""
	_listen_device = &""
	_refresh_texts()


func _input(event: InputEvent) -> void:
	if _listening == null or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_cancel_listen()
		get_viewport().set_input_as_handled()
		return
	var chosen: InputEvent = _accept(event)
	if chosen == null:
		# While listening nothing else reacts (no focus moves, no clicks through).
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _listen_action
	_cancel_listen()
	binding_change_requested.emit(action, chosen)


## The event to bind from [param event], or null when it does not fit the column.
func _accept(event: InputEvent) -> InputEvent:
	if _listen_device == KEYBOARD:
		if event is InputEventKey and event.pressed and not event.echo:
			var key := InputEventKey.new()
			key.physical_keycode = (event as InputEventKey).physical_keycode
			if key.physical_keycode == KEY_NONE:
				key.keycode = (event as InputEventKey).keycode
			return key
		if event is InputEventMouseButton and event.pressed:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = (event as InputEventMouseButton).button_index
			mouse.pressed = true
			return mouse
	else:
		if event is InputEventJoypadButton and event.pressed:
			var pad := InputEventJoypadButton.new()
			pad.button_index = (event as InputEventJoypadButton).button_index
			pad.pressed = true
			return pad
		if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= AXIS_THRESHOLD:
			var motion := InputEventJoypadMotion.new()
			motion.axis = (event as InputEventJoypadMotion).axis
			motion.axis_value = signf((event as InputEventJoypadMotion).axis_value)
			return motion
	return null
