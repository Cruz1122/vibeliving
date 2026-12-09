extends Control
## Linterna: the phone flashlight app. It only shows a toggle and emits the intent;
## SessionFlow turns the real camera light on or off and mirrors the state back with
## set_on. Replaces the old L shortcut (the phone app is the only way to switch it).

## The player asked to turn the phone flashlight on (true) or off (false).
signal flashlight_change_requested(on: bool)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

var _on: bool = false
var _power: Button
var _state: Label


func _ready() -> void:
	_build()
	_refresh()


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Current state received from the session (or mirrored after a toggle).
func set_on(on: bool) -> void:
	_on = on
	if is_node_ready():
		_power.set_pressed_no_signal(on)
		_refresh()


func is_on() -> bool:
	return _on


func get_power_button() -> Button:
	return _power


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, UiTokens.SPACE_5)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	margin.add_child(column)

	var title := Label.new()
	title.text = "Linterna"
	title.theme_type_variation = &"BoldLabel"
	title.add_theme_font_size_override(&"font_size", UiTokens.TITLE)
	title.add_theme_color_override(&"font_color", Palette.TEXT)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "La luz del celular, sin misterio."
	subtitle.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	subtitle.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	_state = Label.new()
	_state.name = "StateLabel"
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.theme_type_variation = &"BoldLabel"
	_state.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	column.add_child(_state)

	_power = Button.new()
	_power.name = "PowerButton"
	_power.toggle_mode = true
	_power.custom_minimum_size = Vector2(0, 120)
	_power.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	_power.toggled.connect(_on_toggled)
	column.add_child(_power)

	var hint := Label.new()
	hint.text = "Se apaga al guardar el celular o cambiar de objeto."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	hint.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	column.add_child(hint)


func _on_toggled(on: bool) -> void:
	_on = on
	_refresh()
	flashlight_change_requested.emit(on)


func _refresh() -> void:
	if _power == null or _state == null:
		return
	_power.text = "Apagar" if _on else "Encender"
	_power.set_pressed_no_signal(_on)
	_state.text = "Encendida" if _on else "Apagada"
	_state.add_theme_color_override(&"font_color", Palette.BRAND_YELLOW if _on else Palette.TEXT_MUTED)
