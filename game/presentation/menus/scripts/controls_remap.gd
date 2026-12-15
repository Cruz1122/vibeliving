extends VBoxContainer
## Remapping list of Opciones > Controles (user, 7/12): one row per action with its
## keyboard/mouse binding and its gamepad binding (names of the controller family in use,
## Xbox when none is connected). Pressing a binding listens for the next key, mouse
## button, gamepad button or stick/trigger push of that column; Esc, the pad's ○/B and
## a click outside the button cancel (and are not bindable that way). The view only shows the
## bindings it receives ([method set_bindings]) and emits intents: whoever composes
## it applies them to the InputMap and saves them, then sends the bindings again.
## Look (7/12 redesign): each action is a glass blade on a straight spine
## (blade_list.gd) and each binding is shown as the game's keycap (key_cap.gd) inside
## its cut-corner button; the column titles line up with the buttons.

## The player chose [param event] for [param action] (its column follows the device).
signal binding_change_requested(action: StringName, event: InputEvent)
## The player asked to bring back the default controls.
signal reset_requested

## Test hook: a family name that replaces the detected one. Empty uses the connected pad.
static var forced_pad_family: StringName = &""

const InputBindings = preload("res://game/core/settings/input_bindings.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const JuicyButton = preload("res://game/presentation/menus/scripts/juicy_button.gd")
const BladeList = preload("res://game/presentation/menus/scripts/blade_list.gd")
const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
## Width of a binding button; the text is clipped so a long prompt never moves the table.
const BINDING_SIZE := Vector2(168, 44)
const CAP_SIZE: int = 18
const KEYBOARD: StringName = &"keyboard"
const PAD: StringName = &"pad"
## A stick or trigger counts once pushed this far.
const AXIS_THRESHOLD: float = 0.6
const XBOX: StringName = &"xbox"
const PLAYSTATION: StringName = &"playstation"
const NINTENDO: StringName = &"nintendo"
## Names of the pad buttons per controller family. Godot numbers them by position (A is
## the bottom button), so Nintendo's "B" sits where Xbox has "A".
const PAD_GLYPHS := {
	XBOX: {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Xbox", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_MISC1: "Compartir",
	},
	PLAYSTATION: {
		JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
		JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_START: "Options",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_MISC1: "Micrófono", JOY_BUTTON_TOUCHPAD: "Panel táctil",
	},
	NINTENDO: {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_BACK: "−", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "+",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		JOY_BUTTON_MISC1: "Captura",
	},
}
const PAD_TRIGGERS := {XBOX: ["LT", "RT"], PLAYSTATION: ["L2", "R2"], NINTENDO: ["ZL", "ZR"]}
const DPAD_BUTTONS := {
	JOY_BUTTON_DPAD_UP: "Cruceta ↑", JOY_BUTTON_DPAD_DOWN: "Cruceta ↓",
	JOY_BUTTON_DPAD_LEFT: "Cruceta ←", JOY_BUTTON_DPAD_RIGHT: "Cruceta →",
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
var _grid: Container
var _header: HBoxContainer
var _reset: Button
var _warning: Label
var _swap: Button
## Set when a new binding collided with another action: the binding that action can take
## in exchange (the one the changed action just lost). Cleared when listening starts.
var _swap_offer: Dictionary = {}
## Warning about a game action that is not in the table (the hotbar keys, for instance),
## set when a binding collides with it. Cleared when listening starts.
var _extra_conflict: String = ""
## Names of the game actions that have no row in the table.
const HIDDEN_ACTION_LABELS := {
	&"quick_1": "Casilla 1", &"quick_2": "Casilla 2", &"quick_3": "Casilla 3", &"quick_4": "Casilla 4",
	&"quick_wheel_up": "Rueda de casillas ↑", &"quick_wheel_down": "Rueda de casillas ↓",
	&"inventory_store": "Guardar en inventario",
}


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	_header = HBoxContainer.new()
	_header.name = "Header"
	_header.add_theme_constant_override(&"separation", int(BladeList.ROW_GAP))
	var margins: Vector2 = BladeList.content_margins()
	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override(&"margin_left", int(margins.x))
	header_margin.add_theme_constant_override(&"margin_right", int(margins.y))
	header_margin.add_child(_header)
	add_child(header_margin)
	for text: String in ["Acción", "Teclado y ratón", "Mando"]:
		var label := Label.new()
		label.text = text
		label.theme_type_variation = &"BoldLabel"
		label.add_theme_font_size_override(&"font_size", 18)
		label.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
		if text == "Acción":
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			label.custom_minimum_size = Vector2(BINDING_SIZE.x, 0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_header.add_child(label)
	_grid = BladeList.new()
	_grid.name = "Rows"
	_grid.group_size = 3
	_grid.first_index = 2  # after sensitivity and Invertir in the page cascade
	# Dense table: 44 px cells with a thin 3 px pad, so a short list needs no scroll.
	_grid.gap = 2.0
	_grid.pad_top = 3.0
	_grid.pad_bottom = 3.0
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_grid)
	_warning = Label.new()
	_warning.name = "ConflictWarning"
	_warning.theme_type_variation = &"BoldLabel"
	_warning.add_theme_font_size_override(&"font_size", 16)
	_warning.add_theme_color_override(&"font_color", Palette.STRESS)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning.visible = false
	add_child(_warning)
	_swap = JuicyButton.new()
	_swap.name = "SwapBinding"
	_swap.custom_minimum_size = Vector2(220, 40)
	_swap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_swap.add_theme_font_size_override(&"font_size", 16)
	_swap.neutral = true
	_swap.visible = false
	_swap.pressed.connect(_on_swap_pressed)
	add_child(_swap)
	var reset: Button = JuicyButton.new()
	reset.name = "ResetControls"
	reset.text = "Restablecer controles"
	reset.custom_minimum_size = Vector2(220, 44)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.add_theme_font_size_override(&"font_size", 18)
	reset.neutral = true
	reset.pressed.connect(reset_requested.emit)
	_reset = reset
	add_child(reset)
	_rebuild()


## The blades of the table (tests and the options page entrance).
func get_rows() -> Container:
	return _grid


## The «Restablecer controles» button, so the page can pin it below the scrolling table.
func get_reset_button() -> Button:
	return _reset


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
		if DPAD_BUTTONS.has(index):
			return DPAD_BUTTONS[index]
		return PAD_GLYPHS[pad_family()].get(index, "Botón %d" % index)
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
				return PAD_TRIGGERS[pad_family()][0]
			JOY_AXIS_TRIGGER_RIGHT:
				return PAD_TRIGGERS[pad_family()][1]
		return "Eje %d" % motion.axis
	return event.as_text()


## Controller family of the first connected pad, from its name; Xbox when there is no pad
## or the name is unknown (the most common layout).
static func pad_family() -> StringName:
	if forced_pad_family != &"":
		return forced_pad_family
	var pads: Array[int] = Input.get_connected_joypads()
	return family_of(Input.get_joy_name(pads[0])) if not pads.is_empty() else XBOX


static func family_of(joy_name: String) -> StringName:
	var lowered: String = joy_name.to_lower()
	for hint: String in ["ps5", "ps4", "ps3", "playstation", "dualsense", "dualshock", "sony"]:
		if lowered.contains(hint):
			return PLAYSTATION
	for hint: String in ["nintendo", "switch", "joy-con", "joycon", "pro controller"]:
		if lowered.contains(hint):
			return NINTENDO
	return XBOX


func _rebuild() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.free()
	_buttons.clear()
	for entry in _labels:
		var action: StringName = entry[0]
		var caption := Label.new()
		caption.text = entry[1]
		caption.theme_type_variation = &"BoldLabel"
		caption.add_theme_font_size_override(&"font_size", 20)
		caption.add_theme_color_override(&"font_color", Palette.TEXT)
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.custom_minimum_size = Vector2(120, 0)
		_grid.add_child(caption)
		for device: StringName in [KEYBOARD, PAD]:
			var button: Button = JuicyButton.new()
			button.name = "%s_%s" % [String(action).to_pascal_case(), String(device).to_pascal_case()]
			button.custom_minimum_size = BINDING_SIZE
			button.clip_text = true
			button.add_theme_font_size_override(&"font_size", 18)
			button.neutral = true
			button.pressed.connect(_start_listen.bind(button, action, device))
			var cap_box := CenterContainer.new()
			cap_box.name = "CapBox"
			cap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(cap_box)
			cap_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var cap: Control = KeyCap.make("", CAP_SIZE)
			cap.name = "Cap"
			cap_box.add_child(cap)
			_buttons["%s/%s" % [action, device]] = button
			_grid.add_child(button)
	_refresh_texts()


func _refresh_texts() -> void:
	for key: String in _buttons:
		var parts := key.split("/")
		var row: Dictionary = _bindings.get(StringName(parts[0]), {})
		_show_binding(_buttons[key], describe(row.get(StringName(parts[1]))))
	_refresh_warning()


## Lists bindings shared by two actions of the table, except the pairs that are never
## active in the same context (InputBindings.CONTEXT_PAIRS), and offers the swap for the
## binding that was just changed.
func _refresh_warning() -> void:
	if _warning == null:
		return
	var names := {}
	for entry: Array in _labels:
		names[StringName(entry[0])] = String(entry[1])
	var seen := {}
	var conflicts: Array[String] = []
	for action: StringName in _bindings:
		var row: Dictionary = _bindings[action]
		for device: StringName in [KEYBOARD, PAD]:
			var event: InputEvent = row.get(device)
			if event == null:
				continue
			var text: String = describe(event)
			var key := "%s/%s" % [device, text]
			if seen.has(key) and not InputBindings.are_context_pair(seen[key], action):
				conflicts.append("%s: %s y %s" % [text, names.get(seen[key], seen[key]), names.get(action, action)])
			else:
				seen[key] = action
	if not _extra_conflict.is_empty():
		conflicts.append(_extra_conflict)
	_warning.text = "Teclas repetidas (se permiten en contextos distintos): %s" % ", ".join(PackedStringArray(conflicts))
	_warning.visible = not conflicts.is_empty()
	_refresh_swap(names)


func _refresh_swap(names: Dictionary) -> void:
	if _swap == null:
		return
	var offer: Dictionary = _swap_offer
	var live: bool = not offer.is_empty() and _warning.visible
	if live:
		var other: StringName = offer["other"]
		var kept: InputEvent = _bindings.get(other, {}).get(offer["device"])
		var current: InputEvent = _bindings.get(offer["action"], {}).get(offer["device"])
		live = kept != null and current != null and describe(kept) == describe(current)
	_swap.visible = live
	if live:
		_swap.text = "Intercambiar con %s" % names.get(offer["other"], offer["other"])


func _on_swap_pressed() -> void:
	if _swap_offer.is_empty():
		return
	var offer: Dictionary = _swap_offer
	_swap_offer = {}
	_swap.visible = false
	# The other action takes what the changed action lost; the session then re-sends the bindings.
	binding_change_requested.emit(offer["other"], offer["previous"])


## "key: A y B" for the first game action outside the table that already uses
## [param event] (InputBindings scans every non-ui action), or "".
func _hidden_conflict(action: StringName, event: InputEvent) -> String:
	for other: StringName in InputBindings.find_conflicts(action, event):
		if not _bindings.has(other):
			var names := {}
			for entry: Array in _labels:
				names[StringName(entry[0])] = String(entry[1])
			return "%s: %s y %s" % [describe(event), names.get(action, action), HIDDEN_ACTION_LABELS.get(other, other)]
	return ""


## The other action of the table that already uses [param event] in [param device]'s
## column, or &"" when none does (or it is a context pair of [param action]).
func _conflicting_action(action: StringName, device: StringName, event: InputEvent) -> StringName:
	var text: String = describe(event)
	for other: StringName in _bindings:
		if other == action or InputBindings.are_context_pair(other, action):
			continue
		var bound: InputEvent = _bindings[other].get(device)
		if bound != null and describe(bound) == text:
			return other
	return &""


## Warning text shown under the table (tests).
func get_warning_text() -> String:
	return _warning.text if _warning != null else ""


## The binding is drawn as a keycap; the button keeps the plain text (tests, screen
## readers) but hides it while the cap is shown. Prompts and "—" stay plain text.
func _show_binding(button: Button, text: String, as_cap: bool = true) -> void:
	button.text = text
	var cap: Control = button.get_node_or_null("CapBox/Cap")
	var show_cap: bool = as_cap and text != "—" and cap != null
	if cap != null:
		cap.visible = show_cap
		if show_cap:
			cap.glyph = text
	var clear := Color(0, 0, 0, 0)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_outline_color"]:
		if show_cap:
			button.add_theme_color_override(state, clear)
		else:
			button.remove_theme_color_override(state)


func _start_listen(button: Button, action: StringName, device: StringName) -> void:
	_cancel_listen()
	_swap_offer = {}
	_extra_conflict = ""
	_refresh_warning()
	_listening = button
	_listen_action = action
	_listen_device = device
	_show_binding(button, "Pulsa una tecla…" if device == KEYBOARD else "Pulsa un botón…", false)


func _cancel_listen() -> void:
	_listening = null
	_listen_action = &""
	_listen_device = &""
	_refresh_texts()


func _input(event: InputEvent) -> void:
	if _listening == null or not is_visible_in_tree():
		return
	if _is_cancel(event):
		_cancel_listen()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed \
			and not _listening.get_global_rect().has_point((event as InputEventMouseButton).position):
		# A click elsewhere is not a binding: it only stops listening, and still reaches
		# whatever was clicked (another binding starts listening, for instance).
		_cancel_listen()
		return
	var chosen: InputEvent = _accept(event)
	if chosen == null:
		# While listening nothing else reacts (no focus moves, no clicks through).
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _listen_action
	var device: StringName = _listen_device
	var previous: InputEvent = _bindings.get(action, {}).get(device)
	var other: StringName = _conflicting_action(action, device, chosen)
	_cancel_listen()
	_swap_offer = {"action": action, "other": other, "device": device, "previous": previous} \
		if other != &"" and previous != null else {}
	_extra_conflict = _hidden_conflict(action, chosen)
	_refresh_warning()
	binding_change_requested.emit(action, chosen)


## Esc, or the pad's ○ / B (the button next to the bottom one), stops listening without
## binding anything.
func _is_cancel(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return (event as InputEventKey).physical_keycode == KEY_ESCAPE
	return event is InputEventJoypadButton and event.pressed \
		and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B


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
