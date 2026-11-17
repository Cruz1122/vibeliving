extends Control
## Minimal options: one volume slider per audio channel and the "reducir movimiento"
## accessibility toggle. It only emits intents; R1 applies them (audio buses,
## HudStyle.reduce_motion, title animation). Public API: menus/README.md.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The player moved a volume slider. [param value] is normalized 0.0-1.0.
signal volume_change_requested(channel: StringName, value: float)
## The player toggled "reducir movimiento".
signal reduce_motion_change_requested(enabled: bool)
## The player wants to leave the options screen (button, ui_cancel or ui_back).
signal back_requested()

## Audio channels shown, in order. # PROVISIONAL (R1/R5: audio buses; audio is blocked by #16 / #25)
const CHANNELS: Array[StringName] = [&"master", &"music", &"sfx"]
const CHANNEL_LABELS: Dictionary[StringName, String] = {
	&"master": "Volumen general",
	&"music": "Música",
	&"sfx": "Efectos",
}

## Starting value of every slider until R1 calls set_volume. # PROVISIONAL (R5: default volume)
@export_range(0.0, 1.0, 0.05) var default_volume: float = 0.8
## Draws the frosted backdrop and the floating motes (off when embedded in the
## pause menu, which has its own).
@export var show_backdrop: bool = true:
	set(value):
		show_backdrop = value
		if is_node_ready():
			_backdrop.visible = show_backdrop
			_motes.visible = show_backdrop

var _motion_off: bool = false
var _open_tween: Tween

var _sliders: Dictionary[StringName, HSlider] = {}
var _value_labels: Dictionary[StringName, Label] = {}

@onready var _backdrop: ColorRect = $Backdrop
@onready var _motes: CPUParticles2D = $Motes
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _grid: GridContainer = %VolumeGrid
@onready var _reduce_motion: Button = %ReduceMotion
@onready var _back: Button = %BackButton


func _ready() -> void:
	_backdrop.visible = show_backdrop
	_motes.visible = show_backdrop
	for channel in CHANNELS:
		_add_volume_row(channel)
	_reduce_motion.toggled.connect(func(on: bool) -> void:
		_refresh_reduce_motion_text()
		reduce_motion_change_requested.emit(on))
	_refresh_reduce_motion_text()
	_back.pressed.connect(func() -> void: back_requested.emit())
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## Shows [param value] for [param channel] without emitting an intent.
func set_volume(channel: StringName, value: float) -> void:
	if not _sliders.has(channel):
		push_warning("OptionsMenu.set_volume: unknown channel '%s'." % channel)
		return
	if is_nan(value):
		push_warning("OptionsMenu.set_volume: NaN for '%s' ignored." % channel)
		return
	_sliders[channel].set_value_no_signal(clampf(value, 0.0, 1.0))
	_refresh_label(channel)


## Volume currently shown for [param channel]; 0.0 for unknown channels.
func get_volume(channel: StringName) -> float:
	return _sliders[channel].value if _sliders.has(channel) else 0.0


## Shows the accessibility toggle state (no intent emitted) and turns this
## screen's own animations off or on (entrance, header wave, button juice, motes).
func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion.set_pressed_no_signal(enabled)
	_refresh_reduce_motion_text()
	_motion_off = enabled
	_header.reduce_motion = enabled
	_motes.emitting = not enabled
	for button in [_reduce_motion, _back]:
		button.reduce_motion = enabled


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		return
	_focus_first()
	# Entrance: the panel pops in with a small bounce and the backdrop fades in.
	if _open_tween != null:
		_open_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	var blur := _backdrop.material as ShaderMaterial
	if _motion_off:
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		blur.set_shader_parameter(&"fade", 1.0)
		return
	_panel.scale = Vector2(0.86, 0.86)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.25)


func is_reduce_motion() -> bool:
	return _reduce_motion.button_pressed


func _refresh_reduce_motion_text() -> void:
	_reduce_motion.text = "Reducir movimiento: %s" % ("Sí" if _reduce_motion.button_pressed else "No")


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _add_volume_row(channel: StringName) -> void:
	var caption := Label.new()
	caption.text = CHANNEL_LABELS.get(channel, String(channel))
	caption.custom_minimum_size = Vector2(260, 0)
	var slider := HSlider.new()
	slider.name = "%sSlider" % String(channel).capitalize()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(360, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = default_volume
	slider.add_theme_stylebox_override(&"slider", _slider_box(Palette.TRACK, 10))
	slider.add_theme_stylebox_override(&"grabber_area", _slider_box(Palette.BUTTON, 10))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _slider_box(Palette.BUTTON_HOVER, 10))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Palette.BRAND_YELLOW
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	focus.set_expand_margin_all(8)
	slider.add_theme_stylebox_override(&"focus", focus)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(90, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(caption)
	_grid.add_child(slider)
	_grid.add_child(value_label)
	_sliders[channel] = slider
	_value_labels[channel] = value_label
	_refresh_label(channel)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.value_changed.connect(func(v: float) -> void:
		_refresh_label(channel)
		_pop(value_label)
		volume_change_requested.emit(channel, v))


func _slider_box(color: Color, height: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(height / 2)
	box.content_margin_top = height / 2.0
	box.content_margin_bottom = height / 2.0
	return box


func _pop(label: Label) -> void:
	if _motion_off or not is_inside_tree():
		return
	label.pivot_offset = label.size * 0.5
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2(1.25, 1.25), 0.06)
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_label(channel: StringName) -> void:
	_value_labels[channel].text = "%d%%" % roundi(_sliders[channel].value * 100.0)


func _focus_first() -> void:
	if is_visible_in_tree() and not _sliders.is_empty():
		_sliders[CHANNELS[0]].grab_focus.call_deferred()
