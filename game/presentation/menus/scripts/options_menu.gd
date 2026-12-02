extends Control
## Options of the GDD 1.1.0 (p. 37): one volume slider per audio channel, mouse
## sensitivity, field of view, interface scale, subtitles and the "reducir movimiento" toggle. It only
## emits intents; R1 applies and stores them (#153). Public API: menus/README.md.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The player moved a volume slider. [param value] is normalized 0.0-1.0.
signal volume_change_requested(channel: StringName, value: float)
## The player moved the sensitivity. [param value] multiplies the sensitivity of the
## controller (1.0 = its default).
signal mouse_sensitivity_change_requested(value: float)
## The player moved the field of view, in degrees.
signal fov_change_requested(degrees: float)
## The player moved the interface scale. [param scale] is a factor (1.0 = 100 %);
## R1 passes it to the HUD with set_ui_scale(scale).
signal ui_scale_change_requested(scale: float)
## The player turned the subtitles on or off.
signal subtitles_change_requested(enabled: bool)
## The player toggled "reducir movimiento".
signal reduce_motion_change_requested(enabled: bool)
## The player wants to leave the options screen (button, ui_cancel or ui_back).
signal back_requested()

## Audio channels shown, in order. # PROVISIONAL (R1: audio buses of #153)
const CHANNELS: Array[StringName] = [&"master", &"music", &"sfx", &"crews"]
const CHANNEL_LABELS: Dictionary[StringName, String] = {
	&"master": "Volumen general",
	&"music": "Música",
	&"sfx": "Efectos",
	&"crews": "Avisos de Crews",
}

## Starting value of every slider until R1 calls set_volume. # PROVISIONAL (R5: default volume)
@export_range(0.0, 1.0, 0.05) var default_volume: float = 0.8
## Mouse sensitivity range, as a multiplier. # PROVISIONAL (R5: the GDD fixes no range)
@export var mouse_sensitivity_min: float = 0.25
@export var mouse_sensitivity_max: float = 2.0
## Sensitivity until R1 calls set_mouse_sensitivity. # PROVISIONAL (R5: default)
@export var default_mouse_sensitivity: float = 1.0
## Field of view range, in degrees. # PROVISIONAL (R5: the GDD fixes no range)
@export var fov_min: float = 60.0
@export var fov_max: float = 100.0
## Field of view until R1 calls set_fov. # PROVISIONAL (R5: default; 75 is Godot's)
@export var default_fov: float = 75.0
## Interface scale range, as a factor. # PROVISIONAL (R5: the GDD fixes no range)
@export var ui_scale_min: float = 0.6
@export var ui_scale_max: float = 1.25
## Interface scale until R1 calls set_ui_scale. # PROVISIONAL (R5: default)
@export var default_ui_scale: float = 1.0
## Subtitles until R1 calls set_subtitles. # PROVISIONAL (R5: default)
@export var default_subtitles: bool = true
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
var _sensitivity: HSlider
var _fov: HSlider
var _ui_scale: HSlider

@onready var _backdrop: ColorRect = $Backdrop
@onready var _motes: CPUParticles2D = $Motes
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _grid: GridContainer = %VolumeGrid
@onready var _settings_grid: GridContainer = %SettingsGrid
@onready var _subtitles: Button = %Subtitles
@onready var _reduce_motion: Button = %ReduceMotion
@onready var _back: Button = %BackButton


func _ready() -> void:
	_backdrop.visible = show_backdrop
	_motes.visible = show_backdrop
	for channel in CHANNELS:
		var slider: HSlider = _add_slider_row(_grid, channel, CHANNEL_LABELS[channel], Vector2(0.0, 1.0), 0.05, default_volume, _percent)
		slider.value_changed.connect(func(v: float) -> void: volume_change_requested.emit(channel, v))
		_sliders[channel] = slider
	_sensitivity = _add_slider_row(_settings_grid, &"mouse_sensitivity", "Sensibilidad del ratón", Vector2(mouse_sensitivity_min, mouse_sensitivity_max), 0.05, default_mouse_sensitivity, _percent)
	_sensitivity.value_changed.connect(func(v: float) -> void: mouse_sensitivity_change_requested.emit(v))
	_fov = _add_slider_row(_settings_grid, &"fov", "Campo de visión", Vector2(fov_min, fov_max), 1.0, default_fov, _degrees)
	_fov.value_changed.connect(func(v: float) -> void: fov_change_requested.emit(v))
	_ui_scale = _add_slider_row(_settings_grid, &"ui_scale", "Escala de la interfaz", Vector2(ui_scale_min, ui_scale_max), 0.05, default_ui_scale, _percent)
	_ui_scale.value_changed.connect(func(v: float) -> void: ui_scale_change_requested.emit(v))
	_subtitles.set_pressed_no_signal(default_subtitles)
	_refresh_subtitles_text()
	_subtitles.toggled.connect(func(on: bool) -> void:
		_refresh_subtitles_text()
		subtitles_change_requested.emit(on))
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
	_show_value(_sliders[channel], value, "set_volume")


## Volume currently shown for [param channel]; 0.0 for unknown channels.
func get_volume(channel: StringName) -> float:
	return _sliders[channel].value if _sliders.has(channel) else 0.0


## Shows the mouse sensitivity (multiplier) without emitting an intent.
func set_mouse_sensitivity(value: float) -> void:
	_show_value(_sensitivity, value, "set_mouse_sensitivity")


func get_mouse_sensitivity() -> float:
	return _sensitivity.value


## Shows the field of view (degrees) without emitting an intent.
func set_fov(degrees: float) -> void:
	_show_value(_fov, degrees, "set_fov")


func get_fov() -> float:
	return _fov.value


## Shows the interface scale (factor, 1.0 = 100 %) without emitting an intent.
func set_ui_scale(factor: float) -> void:
	_show_value(_ui_scale, factor, "set_ui_scale")


func get_ui_scale() -> float:
	return _ui_scale.value


## Shows the state of the subtitles without emitting an intent.
func set_subtitles(enabled: bool) -> void:
	_subtitles.set_pressed_no_signal(enabled)
	_refresh_subtitles_text()


func is_subtitles() -> bool:
	return _subtitles.button_pressed


## Shows the accessibility toggle state (no intent emitted) and turns this
## screen's own animations off or on (entrance, header wave, button juice, motes).
func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion.set_pressed_no_signal(enabled)
	_refresh_reduce_motion_text()
	_motion_off = enabled
	_header.reduce_motion = enabled
	_motes.emitting = not enabled
	for button in [_subtitles, _reduce_motion, _back]:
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


func _refresh_subtitles_text() -> void:
	_subtitles.text = "Subtítulos: %s" % ("Sí" if _subtitles.button_pressed else "No")


func _refresh_reduce_motion_text() -> void:
	_reduce_motion.text = "Reducir movimiento: %s" % ("Sí" if _reduce_motion.button_pressed else "No")


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Adds "caption | slider | value" to [param grid] and returns the slider. The nodes
## are named after [param id]: &"fov" gives FovSlider and FovValue.
func _add_slider_row(grid: GridContainer, id: StringName, text: String, limits: Vector2, step: float, initial: float, format: Callable) -> HSlider:
	var caption := Label.new()
	caption.text = text
	caption.custom_minimum_size = Vector2(340, 0)  # same column in both grids
	caption.theme_type_variation = &"BoldLabel"
	caption.add_theme_font_size_override(&"font_size", 26)
	var slider := HSlider.new()
	slider.name = "%sSlider" % String(id).to_pascal_case()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = step
	slider.custom_minimum_size = Vector2(340, 48)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = initial
	_style_slider(slider)
	var value_label := Label.new()
	value_label.name = "%sValue" % String(id).to_pascal_case()
	value_label.custom_minimum_size = Vector2(96, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.theme_type_variation = &"BoldLabel"
	value_label.add_theme_font_size_override(&"font_size", 28)
	value_label.add_theme_color_override(&"font_color", Palette.BRAND_YELLOW)
	value_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	value_label.add_theme_constant_override(&"outline_size", 8)
	grid.add_child(caption)
	grid.add_child(slider)
	grid.add_child(value_label)
	slider.set_meta(&"refresh", func() -> void: value_label.text = format.call(slider.value))
	_refresh(slider)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# One selection for mouse and keyboard: hovering a slider takes the focus.
	slider.mouse_entered.connect(func() -> void:
		if slider.is_visible_in_tree():
			slider.grab_focus())
	slider.value_changed.connect(func(_v: float) -> void:
		_refresh(slider)
		_pop(value_label))
	return slider


## Chunky slider in the menu style: dark track with a thick outline, green fill
## with a bevel (like the buttons) and a cream knob with a dark outline that
## turns yellow on hover/focus.
func _style_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override(&"slider", _track_box())
	slider.add_theme_stylebox_override(&"grabber_area", _fill_box(Palette.BUTTON))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _fill_box(Palette.BUTTON_HOVER))
	slider.add_theme_icon_override(&"grabber", _knob_texture(Color(1.0, 0.973, 0.925)))
	slider.add_theme_icon_override(&"grabber_highlight", _knob_texture(Palette.BRAND_YELLOW))
	slider.add_theme_constant_override(&"center_grabber", 1)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Palette.BRAND_YELLOW
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(18)
	focus.set_expand_margin_all(8)
	slider.add_theme_stylebox_override(&"focus", focus)


func _track_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.05, 0.12)
	box.border_color = Color(0.38, 0.29, 0.58)  # same rim as the menu panel
	box.set_border_width_all(4)
	box.set_corner_radius_all(16)
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	return box


func _fill_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = color.darkened(0.3)  # bevel at the bottom
	box.border_width_bottom = 6
	box.set_corner_radius_all(16)
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	return box


static var _knob_cache: Dictionary = {}


## Round knob (38 px): dark outline, colored fill and a small highlight.
static func _knob_texture(fill: Color) -> Texture2D:
	var key: String = fill.to_html()
	if _knob_cache.has(key):
		return _knob_cache[key]
	var size_px: int = 38
	var image := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := Vector2(size_px, size_px) * 0.5
	for y in size_px:
		for x in size_px:
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(c)
			var color := Color(0, 0, 0, 0)
			if d <= 18.5:
				color = Palette.OUTLINE
				color.a = clampf(18.5 - d + 0.5, 0.0, 1.0)
			if d <= 13.0:
				var shade: Color = fill.darkened(0.18) if y > c.y + 3.0 else fill
				color = shade.lerp(Palette.OUTLINE, clampf(d - 12.5, 0.0, 1.0))
			if Vector2(x + 0.5, y + 0.5).distance_to(c + Vector2(-4, -5)) <= 3.5:
				color = Color(1, 1, 1, 0.9)
			image.set_pixel(x, y, color)
	var texture := ImageTexture.create_from_image(image)
	_knob_cache[key] = texture
	return texture


func _pop(label: Label) -> void:
	if _motion_off or not is_inside_tree():
		return
	label.pivot_offset = label.size * 0.5
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2(1.25, 1.25), 0.06)
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_value(slider: HSlider, value: float, method: String) -> void:
	if is_nan(value):
		push_warning("OptionsMenu.%s: NaN ignored." % method)
		return
	slider.set_value_no_signal(clampf(value, slider.min_value, slider.max_value))
	_refresh(slider)


func _refresh(slider: HSlider) -> void:
	(slider.get_meta(&"refresh") as Callable).call()


func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


func _degrees(value: float) -> String:
	return "%d°" % roundi(value)


func _focus_first() -> void:
	if is_visible_in_tree() and not _sliders.is_empty():
		_sliders[CHANNELS[0]].grab_focus.call_deferred()
