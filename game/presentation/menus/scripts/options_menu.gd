extends Control
## Options hub of the GDD 1.1.0 (p. 37): a hub with Sonido, Controles, Gráficos and
## Accesibilidad, each one a submenu instead of one long page. It only emits
## intents; R1 applies and stores them (#153).
## Gráficos exposes the quality presets, MSAA, shadow distance/quality, the field of
## view, the interface scale, fullscreen and VSync. The accessibility toggle is
## shown as «Animaciones» and keeps the reduce_motion state/signal for compatibility.
## Public API: menus/README.md.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")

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
## The player turned the «Animaciones» toggle on (true) or off (false). The signal
## name is kept for compatibility: on = reduce_motion false, off = reduce_motion true.
signal reduce_motion_change_requested(enabled: bool)
## The player wants to invert the vertical look axis.
signal invert_y_change_requested(enabled: bool)
## The player wants the window in fullscreen (true) or windowed (false).
signal fullscreen_change_requested(enabled: bool)
## The player wants vertical sync on (true) or off (false).
signal vsync_change_requested(enabled: bool)
## The player chose a quality preset (PlayerPreferences.QUALITY_PRESETS).
signal quality_preset_change_requested(preset: StringName)
## The player chose an MSAA level (Viewport.MSAA_DISABLED .. MSAA_8X).
signal msaa_change_requested(level: int)
## The player moved the shadow draw distance, in meters.
signal shadow_distance_change_requested(meters: float)
## The player chose a shadow quality level (0 low, 1 medium, 2 high).
signal shadow_quality_change_requested(level: int)
## The player wants to leave the options screen (hub Volver, ui_cancel or ui_back).
signal back_requested()

## Audio channels shown, in order. # PROVISIONAL (R1: audio buses of #153)
const CHANNELS: Array[StringName] = [&"master", &"music", &"sfx", &"crews"]
const CHANNEL_LABELS: Dictionary[StringName, String] = {
	&"master": "Volumen general",
	&"music": "Música",
	&"sfx": "Efectos",
	&"crews": "Avisos de Crews",
}
const HUB: StringName = &"hub"
const PRESET_LABELS: Dictionary[StringName, String] = {
	&"low": "Bajo", &"medium": "Medio", &"high": "Alto", &"epic": "Épico",
}
const MSAA_LABELS: Array[String] = ["Desactivado", "2×", "4×", "8×"]
const SHADOW_QUALITY_LABELS: Array[String] = ["Baja", "Media", "Alta"]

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
## Shadow draw distance range, in meters. # PROVISIONAL (R5: the GDD fixes no range)
@export var shadow_distance_min: float = 20.0
@export var shadow_distance_max: float = 120.0
## Shadow draw distance until R1 calls set_shadow_distance.
@export var default_shadow_distance: float = 80.0
## Subtitles until R1 calls set_subtitles. # PROVISIONAL (R5: default)
@export var default_subtitles: bool = true
## Vertical look until R1 calls set_invert_y. # PROVISIONAL (R5: default)
@export var default_invert_y: bool = false
## Window mode until R1 calls set_fullscreen. # PROVISIONAL (R5: default)
@export var default_fullscreen: bool = false
## Vertical sync until R1 calls set_vsync. # PROVISIONAL (R5: default)
@export var default_vsync: bool = true
## Quality preset until R1 calls set_quality_preset.
@export var default_quality_preset: StringName = &"high"
## MSAA level until R1 calls set_msaa.
@export var default_msaa: int = 2
## Shadow quality until R1 calls set_shadow_quality.
@export var default_shadow_quality: int = 1
## Animations (reduce_motion false) until R1 calls set_reduce_motion.
@export var default_reduce_motion: bool = false
## Draws the frosted backdrop (off when embedded in the
## pause menu, which has its own).
@export var show_backdrop: bool = true:
	set(value):
		show_backdrop = value
		if is_node_ready():
			_backdrop.visible = show_backdrop

var _motion_off: bool = false
var _open_tween: Tween
var _current_page: StringName = HUB
var _current_preset: StringName = &"high"

var _pages: Dictionary[StringName, Control] = {}
var _sliders: Dictionary[StringName, HSlider] = {}
var _preset_buttons: Dictionary[StringName, Button] = {}
var _msaa_buttons: Array[Button] = []
var _shadow_quality_buttons: Array[Button] = []
var _sensitivity: HSlider
var _fov: HSlider
var _ui_scale: HSlider
var _shadow_distance: HSlider

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _hub_page: Control = %HubPage
@onready var _sound_page: Control = %SoundPage
@onready var _controls_page: Control = %ControlsPage
@onready var _graphics_page: Control = %GraphicsPage
@onready var _accessibility_page: Control = %AccessibilityPage
@onready var _grid: GridContainer = %VolumeGrid
@onready var _controls_grid: GridContainer = %ControlsGrid
@onready var _settings_grid: GridContainer = %SettingsGrid
@onready var _subtitles: Button = %Subtitles
@onready var _animations: Button = %ReduceMotion
@onready var _invert_y: Button = %InvertY
@onready var _fullscreen: Button = %Fullscreen
@onready var _vsync: Button = %Vsync
@onready var _back: Button = %BackButton


func _ready() -> void:
	_backdrop.visible = show_backdrop
	_pages = {
		HUB: _hub_page, &"sound": _sound_page, &"controls": _controls_page,
		&"graphics": _graphics_page, &"accessibility": _accessibility_page,
	}
	for channel in CHANNELS:
		var slider: HSlider = _add_slider_row(_grid, channel, CHANNEL_LABELS[channel], Vector2(0.0, 1.0), 0.05, default_volume, _percent)
		slider.value_changed.connect(func(v: float) -> void: volume_change_requested.emit(channel, v))
		_sliders[channel] = slider
	_sensitivity = _add_slider_row(_controls_grid, &"mouse_sensitivity", "Sensibilidad del ratón", Vector2(mouse_sensitivity_min, mouse_sensitivity_max), 0.05, default_mouse_sensitivity, _percent)
	_sensitivity.value_changed.connect(func(v: float) -> void: mouse_sensitivity_change_requested.emit(v))
	_fov = _add_slider_row(_settings_grid, &"fov", "Campo de visión", Vector2(fov_min, fov_max), 1.0, default_fov, _degrees)
	_fov.value_changed.connect(func(v: float) -> void: fov_change_requested.emit(v))
	_ui_scale = _add_slider_row(_settings_grid, &"ui_scale", "Escala de la interfaz", Vector2(ui_scale_min, ui_scale_max), 0.05, default_ui_scale, _percent)
	_ui_scale.value_changed.connect(func(v: float) -> void: ui_scale_change_requested.emit(v))
	_shadow_distance = _add_slider_row(_settings_grid, &"shadow_distance", "Distancia de sombras", Vector2(shadow_distance_min, shadow_distance_max), 5.0, default_shadow_distance, _meters)
	_shadow_distance.value_changed.connect(func(v: float) -> void: _on_shadow_distance_moved(v))
	_setup_selectors()
	_restore_classic_toggle_style()
	_subtitles.set_pressed_no_signal(default_subtitles)
	_refresh_subtitles_text()
	_subtitles.toggled.connect(func(on: bool) -> void:
		_refresh_subtitles_text()
		subtitles_change_requested.emit(on))
	_animations.toggled.connect(func(on: bool) -> void:
		_refresh_animations_text()
		reduce_motion_change_requested.emit(not on))
	_invert_y.toggled.connect(func(on: bool) -> void:
		_refresh_invert_y_text()
		invert_y_change_requested.emit(on))
	_fullscreen.toggled.connect(func(on: bool) -> void:
		_refresh_fullscreen_text()
		fullscreen_change_requested.emit(on))
	_vsync.toggled.connect(func(on: bool) -> void:
		_refresh_vsync_text()
		vsync_change_requested.emit(on))
	_connect_page_navigation()
	set_invert_y(default_invert_y)
	set_fullscreen(default_fullscreen)
	set_vsync(default_vsync)
	set_reduce_motion(default_reduce_motion)
	set_msaa(default_msaa)
	set_shadow_distance(default_shadow_distance)
	set_shadow_quality(default_shadow_quality)
	set_quality_preset(default_quality_preset)
	_back.pressed.connect(func() -> void: back_requested.emit())
	visibility_changed.connect(_on_visibility_changed)
	open_page(HUB)
	_on_visibility_changed()


## Shows a page: &"hub", &"sound", &"controls", &"graphics" or &"accessibility".
func open_page(page: StringName) -> void:
	if not _pages.has(page):
		push_warning("OptionsMenu.open_page: unknown page '%s'." % page)
		return
	_current_page = page
	for id: StringName in _pages:
		_pages[id].visible = id == page
	_focus_page_first.call_deferred()


## Page currently shown, by the names of open_page().
func current_page() -> StringName:
	return _current_page


func is_page_visible(page: StringName) -> bool:
	return _pages.has(page) and _pages[page].visible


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


## Shows the shadow draw distance (meters) without emitting an intent.
func set_shadow_distance(meters: float) -> void:
	_show_value(_shadow_distance, meters, "set_shadow_distance")


func get_shadow_distance() -> float:
	return _shadow_distance.value


## Shows the MSAA level (0-3) without emitting an intent.
func set_msaa(level: int) -> void:
	var clamped := clampi(level, 0, _msaa_buttons.size() - 1)
	for index in _msaa_buttons.size():
		_msaa_buttons[index].set_pressed_no_signal(index == clamped)


func get_msaa() -> int:
	for index in _msaa_buttons.size():
		if _msaa_buttons[index].button_pressed:
			return index
	return clampi(default_msaa, 0, _msaa_buttons.size() - 1)


## Shows the shadow quality level (0 low, 1 medium, 2 high) without emitting.
func set_shadow_quality(level: int) -> void:
	var clamped := clampi(level, 0, _shadow_quality_buttons.size() - 1)
	for index in _shadow_quality_buttons.size():
		_shadow_quality_buttons[index].set_pressed_no_signal(index == clamped)


func get_shadow_quality() -> int:
	for index in _shadow_quality_buttons.size():
		if _shadow_quality_buttons[index].button_pressed:
			return index
	return clampi(default_shadow_quality, 0, _shadow_quality_buttons.size() - 1)


## Shows a quality preset and the knobs it sets, without emitting. &"custom" leaves
## the current knobs and only clears the preset selection.
func set_quality_preset(preset: StringName) -> void:
	var values := PlayerPreferences.preset_values(preset)
	if values.is_empty() and preset != PlayerPreferences.CUSTOM_PRESET:
		push_warning("OptionsMenu.set_quality_preset: unknown preset '%s'." % preset)
		return
	_current_preset = preset
	for id: StringName in _preset_buttons:
		_preset_buttons[id].set_pressed_no_signal(id == preset)
	if values.is_empty():
		return
	set_msaa(values[&"msaa"])
	set_shadow_quality(values[&"shadow_quality"])
	_show_value(_shadow_distance, values[&"shadow_distance"], "set_quality_preset")


func get_quality_preset() -> StringName:
	return _current_preset


## Shows the state of the subtitles without emitting an intent.
func set_subtitles(enabled: bool) -> void:
	_subtitles.set_pressed_no_signal(enabled)
	_refresh_subtitles_text()


func is_subtitles() -> bool:
	return _subtitles.button_pressed


## Shows the vertical-look inversion without emitting an intent.
func set_invert_y(enabled: bool) -> void:
	_invert_y.set_pressed_no_signal(enabled)
	_refresh_invert_y_text()


func is_invert_y() -> bool:
	return _invert_y.button_pressed


## Shows the window mode without emitting an intent.
func set_fullscreen(enabled: bool) -> void:
	_fullscreen.set_pressed_no_signal(enabled)
	_refresh_fullscreen_text()


func is_fullscreen() -> bool:
	return _fullscreen.button_pressed


## Shows the vertical sync without emitting an intent.
func set_vsync(enabled: bool) -> void:
	_vsync.set_pressed_no_signal(enabled)
	_refresh_vsync_text()


func is_vsync() -> bool:
	return _vsync.button_pressed


## Shows the accessibility toggle state (no intent emitted) and turns this
## screen's own animations off or on (entrance, header wave, button juice).
func set_reduce_motion(enabled: bool) -> void:
	_animations.set_pressed_no_signal(not enabled)
	_refresh_animations_text()
	_motion_off = enabled
	_header.reduce_motion = enabled
	for button: Node in find_children("*", "Button", true, false):
		if button.has_method(&"is_hot"):
			button.set(&"reduce_motion", enabled)


func is_reduce_motion() -> bool:
	return not _animations.button_pressed


## Alias of set_reduce_motion(!enabled): true shows and allows animations.
func set_animations(enabled: bool) -> void:
	set_reduce_motion(not enabled)


## True when the «Animaciones» toggle is on.
func is_animations() -> bool:
	return _animations.button_pressed


## The toggle controls keep the 8df60b3 thin-border style instead of the PS5 card
## the shared juicy_button paints now. The hub and the page-back buttons are new
## and reuse the shared component as is.
func _restore_classic_toggle_style() -> void:
	for node: Node in find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.toggle_mode:
			_apply_classic_toggle(button)


func _apply_classic_toggle(button: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.remove_theme_stylebox_override(state)
	var normal := MenuStyle.thin(button.get_theme_stylebox(&"normal"))
	var selected := MenuStyle.thin(button.get_theme_stylebox(&"hover"))
	var pressed := MenuStyle.thin(button.get_theme_stylebox(&"pressed"))
	var disabled := MenuStyle.thin(button.get_theme_stylebox(&"disabled"))
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", normal)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", disabled)
	button.add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(20))
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		button.remove_theme_color_override(color)
	button.remove_theme_constant_override(&"outline_size")
	# juicy_button keeps the two boxes it swaps on focus; hand it the originals.
	button.set(&"_normal_box", normal)
	button.set(&"_selected_box", selected)
	button.set(&"press_scale", 0.94)
	var bar := button.get_node_or_null(^"SelectionBar") as ColorRect
	if bar != null:
		bar.color = Color(bar.color.r, bar.color.g, bar.color.b, 0.0)
	var shine := button.get_node_or_null(^"Shine") as ColorRect
	if shine != null:
		(shine.material as ShaderMaterial).set_shader_parameter(&"corner_radius", 18.0)


func _setup_selectors() -> void:
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var button: Button = get_node_or_null("%%Preset%s" % String(preset).capitalize()) as Button
		if button == null:
			continue
		_preset_buttons[preset] = button
		button.toggled.connect(func(on: bool) -> void:
			if on:
				_on_preset_pressed(preset))
	_msaa_buttons = []
	_msaa_buttons.assign([%MsaaOff, %Msaa2x, %Msaa4x, %Msaa8x])
	for level in _msaa_buttons.size():
		_msaa_buttons[level].toggled.connect(func(on: bool) -> void:
			if on:
				_on_msaa_pressed(level))
	_shadow_quality_buttons = []
	_shadow_quality_buttons.assign([%ShadowQualityLow, %ShadowQualityMedium, %ShadowQualityHigh])
	for level in _shadow_quality_buttons.size():
		_shadow_quality_buttons[level].toggled.connect(func(on: bool) -> void:
			if on:
				_on_shadow_quality_pressed(level))


func _connect_page_navigation() -> void:
	(%SoundButton as Button).pressed.connect(open_page.bind(&"sound"))
	(%ControlsButton as Button).pressed.connect(open_page.bind(&"controls"))
	(%GraphicsButton as Button).pressed.connect(open_page.bind(&"graphics"))
	(%AccessibilityButton as Button).pressed.connect(open_page.bind(&"accessibility"))
	(%SoundBack as Button).pressed.connect(open_page.bind(HUB))
	(%ControlsBack as Button).pressed.connect(open_page.bind(HUB))
	(%GraphicsBack as Button).pressed.connect(open_page.bind(HUB))
	(%AccessibilityBack as Button).pressed.connect(open_page.bind(HUB))


func _on_preset_pressed(preset: StringName) -> void:
	set_quality_preset(preset)
	quality_preset_change_requested.emit(preset)


func _on_msaa_pressed(level: int) -> void:
	_mark_custom_preset()
	for index in _msaa_buttons.size():
		_msaa_buttons[index].set_pressed_no_signal(index == level)
	msaa_change_requested.emit(level)


func _on_shadow_quality_pressed(level: int) -> void:
	_mark_custom_preset()
	for index in _shadow_quality_buttons.size():
		_shadow_quality_buttons[index].set_pressed_no_signal(index == level)
	shadow_quality_change_requested.emit(level)


func _on_shadow_distance_moved(meters: float) -> void:
	_mark_custom_preset()
	shadow_distance_change_requested.emit(meters)


## A knob no longer matches its preset: clear the preset buttons and remember it.
func _mark_custom_preset() -> void:
	_current_preset = PlayerPreferences.CUSTOM_PRESET
	for id: StringName in _preset_buttons:
		_preset_buttons[id].set_pressed_no_signal(false)


## Drops the two static knob textures so a headless quit does not report cached
## resources still in use. Live sliders keep their own reference.
func _exit_tree() -> void:
	_knob_cache.clear()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		return
	open_page(HUB)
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


func _refresh_subtitles_text() -> void:
	_subtitles.text = "Subtítulos: %s" % ("Sí" if _subtitles.button_pressed else "No")


func _refresh_animations_text() -> void:
	_animations.text = "Animaciones: %s" % ("Sí" if _animations.button_pressed else "No")


func _refresh_invert_y_text() -> void:
	_invert_y.text = "Invertir eje Y: %s" % ("Sí" if _invert_y.button_pressed else "No")


func _refresh_fullscreen_text() -> void:
	_fullscreen.text = "Pantalla completa: %s" % ("Sí" if _fullscreen.button_pressed else "No")


func _refresh_vsync_text() -> void:
	_vsync.text = "V-Sync: %s" % ("Sí" if _vsync.button_pressed else "No")


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		if _current_page != HUB:
			open_page(HUB)
			return
		back_requested.emit()


## Adds "caption | slider | value" to [param grid] and returns the slider. The nodes
## are named after [param id]: &"fov" gives FovSlider and FovValue.
func _add_slider_row(grid: GridContainer, id: StringName, text: String, limits: Vector2, step: float, initial: float, format: Callable) -> HSlider:
	var caption := Label.new()
	caption.text = text
	caption.custom_minimum_size = Vector2(340, 0)  # same column in every grid
	caption.theme_type_variation = &"BoldLabel"
	caption.add_theme_font_size_override(&"font_size", 24)
	var slider := HSlider.new()
	slider.name = "%sSlider" % String(id).to_pascal_case()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = step
	slider.custom_minimum_size = Vector2(340, 44)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = initial
	_style_slider(slider)
	var value_label := Label.new()
	value_label.name = "%sValue" % String(id).to_pascal_case()
	value_label.custom_minimum_size = Vector2(96, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.theme_type_variation = &"BoldLabel"
	value_label.add_theme_font_size_override(&"font_size", 26)
	value_label.add_theme_color_override(&"font_color", Palette.TEXT)
	value_label.add_theme_constant_override(&"outline_size", 0)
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


## Slider in the menu style: dark track with a thin rim, green fill with a thin
## bevel (like the buttons) and a cream knob that turns white on hover/focus; the
## focus is the shared thin light ring.
func _style_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override(&"slider", _track_box())
	slider.add_theme_stylebox_override(&"grabber_area", _fill_box(Palette.BUTTON))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _fill_box(Palette.BUTTON_HOVER))
	slider.add_theme_icon_override(&"grabber", _knob_texture(Color(1.0, 0.973, 0.925)))
	slider.add_theme_icon_override(&"grabber_highlight", _knob_texture(Palette.TEXT))
	slider.add_theme_constant_override(&"center_grabber", 1)
	slider.add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(18, 8.0))


func _track_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.05, 0.12)
	box.border_color = Palette.PANEL_BORDER  # same rim as the menu panel
	box.set_border_width_all(MenuStyle.BORDER)
	box.set_corner_radius_all(16)
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


func _fill_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = color.darkened(0.3)  # bevel at the bottom
	box.border_width_bottom = MenuStyle.BORDER
	box.set_corner_radius_all(16)
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


static var _knob_cache: Dictionary = {}


## Round knob (38 px): thin dark rim, colored fill and a small highlight.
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
			if d <= 17.0:
				var shade: Color = fill.darkened(0.18) if y > c.y + 3.0 else fill
				color = shade.lerp(Palette.OUTLINE, clampf(d - 16.5, 0.0, 1.0))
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


func _meters(value: float) -> String:
	return "%d m" % roundi(value)


## Focuses the first interactive control of the current page.
func _focus_page_first() -> void:
	if not is_visible_in_tree():
		return
	var target: Control = null
	match _current_page:
		&"hub":
			target = %SoundButton as Control
		&"sound":
			target = _sliders[CHANNELS[0]]
		&"controls":
			target = _sensitivity
		&"graphics":
			var preset_button: Button = _preset_buttons.get(_current_preset) as Button
			target = preset_button if preset_button != null else _preset_buttons.get(&"low") as Control
		&"accessibility":
			target = _subtitles
	if target != null and target.is_visible_in_tree():
		target.grab_focus.call_deferred()
