extends Control
## Options hub of the GDD 1.1.0 (p. 37): a hub with Sonido, Controles, Gráficos and
## Accesibilidad, each one a submenu instead of one long page. It only emits
## intents; R1 applies and stores them (#153).
## Gráficos exposes the quality presets, MSAA, shadow distance/quality, the field of
## view, the interface scale, fullscreen and VSync. The accessibility toggle is
## shown as «Reducir efectos visuales» and keeps the reduce_motion state/signal for compatibility.
## Pages (7/12 redesign, plain revision 8/12): the settings are laid out by
## blade_list.gd without any container of their own; captions, tracks and values share
## one content grid. The big animated header shows the open page («Sonido»…) and
## «Opciones» on the hub, so a page needs no title or badge of its own. Sliders are a glass pill track with a green fill and a circular knob
## (shaped_slider.gd). On/off rows are quiet glass with their title and a switch
## (toggle_figure.gd); segmented choices show the chosen cell in green. Gráficos uses
## two columns (Calidad / Ajustes) and needs no scroll; Controles pins «Restablecer
## controles» below the scrolling table. The title and the pause show the same panel.
## Public API: menus/README.md.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const ControlsRemap = preload("res://game/presentation/menus/scripts/controls_remap.gd")
const BladeList = preload("res://game/presentation/menus/scripts/blade_list.gd")
const ShapedSlider = preload("res://game/presentation/menus/scripts/shaped_slider.gd")
const ToggleFigure = preload("res://game/presentation/menus/scripts/toggle_figure.gd")
const JuicyButton = preload("res://game/presentation/menus/scripts/juicy_button.gd")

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
## The player turned «Mostrar valores de barras»: the HUD bars show their name and
## percentage all the time instead of only after a change (UX-D7).
signal bar_values_change_requested(enabled: bool)
## The player turned «Marcadores de objetivo»: the world marker toward the current
## objective (UX-D6, on by default).
signal objective_markers_change_requested(enabled: bool)
## The player moved «Sensibilidad del mando». [param value] multiplies the stick look speed.
signal pad_sensitivity_change_requested(value: float)
## The player turned «Alternar en vez de mantener»: run and the long interactions start on one
## press and end on the next.
signal hold_toggle_change_requested(enabled: bool)
## The player turned the «Reducir efectos visuales» toggle. [param enabled] is the
## reduce_motion state: true while the toggle reads «Sí» (effects reduced). The signal
## name is kept for compatibility.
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
## The player moved the render scale slider.
signal render_scale_change_requested(scale: float)
## The player enabled or disabled shadows.
signal shadows_enabled_change_requested(enabled: bool)
## The player selected an FPS cap, where 0 means uncapped.
signal fps_cap_change_requested(fps_cap: int)
## The player selected a windowed resolution.
signal window_size_change_requested(size: Vector2i)
## The player finished a slider change or closed the options screen.
signal preferences_commit_requested()
## The player chose [param event] for [param action] in Controles (keyboard or pad,
## by the event type). The composer applies it, saves it and calls set_input_bindings.
signal input_binding_change_requested(action: StringName, event: InputEvent)
## The player asked for the default controls back.
signal input_bindings_reset_requested()
## The player wants to leave the options screen (hub Volver, ui_cancel or ui_back).
signal back_requested()

## Category colour of each page: the same tints as the hub ring.
const PAGE_TINTS: Dictionary[StringName, Color] = {
	&"sound": Palette.SLEEP, &"controls": Palette.BRAND_YELLOW,
	&"graphics": Palette.RUMINATION, &"accessibility": Palette.DOPAMINE,
}
## Header word of each page; the hub keeps «Opciones».
const PAGE_TITLES: Dictionary[StringName, String] = {
	&"hub": "Opciones", &"sound": "Sonido", &"controls": "Controles",
	&"graphics": "Gráficos", &"accessibility": "Accesibilidad",
}
## Room kept at the right of an on/off row for its switch.
const SWITCH_W: float = 54.0
const SWITCH_RIGHT: float = 14.0
## Room between the edge of an on/off row's cell and its title.
const ROW_INSET: float = 18.0

## Audio channels shown, in order. # PROVISIONAL (R1: audio buses of #153)
const CHANNELS: Array[StringName] = [&"master", &"music", &"ambience", &"sfx", &"crews"]
const CHANNEL_LABELS: Dictionary[StringName, String] = {
	&"master": "Volumen general",
	&"music": "Música",
	&"ambience": "Ambiente",
	&"sfx": "Efectos",
	&"crews": "Avisos de Crews",
}
const HUB: StringName = &"hub"
## Clear space between a popped ring segment (with its glow) and the hub hint.
const HUB_HINT_MARGIN: float = 8.0
const PRESET_LABELS: Dictionary[StringName, String] = {
	&"low": "Bajo", &"medium": "Medio", &"high": "Alto", &"epic": "Épico",
}
const MSAA_LABELS: Array[String] = ["No", "2×", "4×", "8×"]
const SHADOW_QUALITY_LABELS: Array[String] = ["Baja", "Media", "Alta"]

## Starting value of every slider until R1 calls set_volume. # PROVISIONAL (R5: default volume)
@export_range(0.0, 1.0, 0.05) var default_volume: float = 0.8
## Mouse sensitivity range, as a multiplier. # PROVISIONAL (R5: the GDD fixes no range)
@export var mouse_sensitivity_min: float = 0.25
@export var mouse_sensitivity_max: float = 2.0
## Sensitivity until R1 calls set_mouse_sensitivity. # PROVISIONAL (R5: default)
@export var default_mouse_sensitivity: float = 1.0
## Field of view range, in degrees. # PROVISIONAL (R5: the GDD fixes no range)
@export var fov_min: float = 70.0
@export var fov_max: float = 110.0
## Horizontal field of view until R1 calls set_fov. # PROVISIONAL (R5: default)
@export var default_fov: float = 90.0
## Pad look sensitivity range, as a multiplier of the base stick speed.
@export var pad_sensitivity_min: float = 0.25
@export var pad_sensitivity_max: float = 3.0
@export var default_pad_sensitivity: float = 1.0
## Hold actions as toggles until R1 calls set_hold_toggle.
@export var default_hold_toggle: bool = false
## Interface scale range, as a factor. # PROVISIONAL (R5: the GDD fixes no range)
@export var ui_scale_min: float = 0.8
@export var ui_scale_max: float = 1.25
## Interface scale until R1 calls set_ui_scale. # PROVISIONAL (R5: default)
@export var default_ui_scale: float = 1.0
## Shadow draw distance range, in meters. # PROVISIONAL (R5: the GDD fixes no range)
@export var shadow_distance_min: float = 20.0
@export var shadow_distance_max: float = 120.0
## Shadow draw distance until R1 calls set_shadow_distance.
@export var default_shadow_distance: float = 60.0
## Render scale range for the graphics slider.
@export var render_scale_min: float = 0.5
@export var render_scale_max: float = 1.0
## Render scale until R1 calls set_render_scale.
@export var default_render_scale: float = 0.92
## FPS limit until R1 calls set_fps_cap; 0 means uncapped.
@export var default_fps_cap: int = 0
## Window size until R1 calls set_window_size.
@export var default_window_size: Vector2i = Vector2i(1920, 1080)
## Global shadow toggle until R1 calls set_shadows_enabled.
@export var default_shadows_enabled: bool = true
## Subtitles until R1 calls set_subtitles. # PROVISIONAL (R5: default)
@export var default_subtitles: bool = true
## Vertical look until R1 calls set_invert_y. # PROVISIONAL (R5: default)
@export var default_invert_y: bool = false
## Window mode until R1 calls set_fullscreen. # PROVISIONAL (R5: default)
@export var default_fullscreen: bool = false
## Vertical sync until R1 calls set_vsync. # PROVISIONAL (R5: default)
@export var default_vsync: bool = true
## Quality preset until R1 calls set_quality_preset.
@export var default_quality_preset: StringName = &"medium"
## MSAA level until R1 calls set_msaa.
@export var default_msaa: int = 1
## Shadow quality until R1 calls set_shadow_quality.
@export var default_shadow_quality: int = 1
## Bar names and percentages always shown until R1 calls set_bar_values.
@export var default_bar_values: bool = false
## Objective markers shown until R1 calls set_objective_markers (UX-D6: on).
@export var default_objective_markers: bool = true
## Reduce visual effects (reduce_motion) until R1 calls set_reduce_motion.
@export var default_reduce_motion: bool = false
## Draws the frosted backdrop and plays the entrance transition. The pause menu
## supplies both when it embeds these options.
@export var show_backdrop: bool = true:
	set(value):
		show_backdrop = value
		if is_node_ready():
			_backdrop.visible = show_backdrop

var _motion_off: bool = false
## True until a key or pad input arrives; pointer events set it again.
var _last_input_was_mouse: bool = true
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
var _pad_sensitivity: HSlider
var _ui_scale: HSlider
var _shadow_distance: HSlider
var _render_scale: HSlider
var _fps_cap_buttons: Array[Button] = []
var _window_size_buttons: Array[Button] = []
var _fps_cap_value: Label
var _window_size_value: Label
var _figures: Array[Control] = []

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _hub_page: Control = %HubPage
@onready var _hub_grid: Container = %HubGrid
@onready var _hub_hint_gap: Control = %HubHintGap
@onready var _sound_page: Control = %SoundPage
@onready var _controls_page: Control = %ControlsPage
var _remap: Control
var _remap_labels: Array = []
var _remap_bindings: Dictionary = {}
@onready var _graphics_page: Control = %GraphicsPage
@onready var _accessibility_page: Control = %AccessibilityPage
@onready var _grid: Container = %VolumeGrid
@onready var _controls_grid: Container = %ControlsGrid
@onready var _settings_grid: Container = %SettingsGrid
@onready var _window_size_hint: Label = %WindowSizeHint
@onready var _subtitles: Button = %Subtitles
@onready var _bar_values: Button = %BarValues
@onready var _objective_markers: Button = %ObjectiveMarkers
@onready var _hold_toggle: Button = %HoldToggle
@onready var _animations: Button = %ReduceMotion
@onready var _invert_y: Button = %InvertY
@onready var _fullscreen: Button = %Fullscreen
@onready var _vsync: Button = %Vsync
@onready var _shadows_enabled_button: Button = %ShadowsEnabled
@onready var _back: Button = %BackButton
@onready var _category_buttons: Dictionary[StringName, Button] = {
	&"sound": %SoundButton,
	&"controls": %ControlsButton,
	&"graphics": %GraphicsButton,
	&"accessibility": %AccessibilityButton,
}


func _ready() -> void:
	_backdrop.visible = show_backdrop
	_panel.add_theme_stylebox_override(&"panel", _options_panel_style())
	_hub_grid.resized.connect(_fit_hub_hint_gap)
	_fit_hub_hint_gap()
	_pages = {
		HUB: _hub_page, &"sound": _sound_page, &"controls": _controls_page,
		&"graphics": _graphics_page, &"accessibility": _accessibility_page,
	}
	for channel in CHANNELS:
		var slider: HSlider = _add_slider_row(_grid, channel, CHANNEL_LABELS[channel], Vector2(0.0, 1.0), 0.05, default_volume, _percent)
		slider.value_changed.connect(func(v: float) -> void: volume_change_requested.emit(channel, v))
		_sliders[channel] = slider
	_sensitivity = _add_slider_row(_controls_grid, &"mouse_sensitivity", "Sensibilidad del ratón", Vector2(mouse_sensitivity_min, mouse_sensitivity_max), 0.05, default_mouse_sensitivity, _multiplier)
	_sensitivity.value_changed.connect(func(v: float) -> void: mouse_sensitivity_change_requested.emit(v))
	_pad_sensitivity = _add_slider_row(_controls_grid, &"pad_sensitivity", "Sensibilidad del mando", Vector2(pad_sensitivity_min, pad_sensitivity_max), 0.05, default_pad_sensitivity, _multiplier)
	_pad_sensitivity.value_changed.connect(func(v: float) -> void: pad_sensitivity_change_requested.emit(v))
	_fov = _add_slider_row(_settings_grid, &"fov", "Campo de visión", Vector2(fov_min, fov_max), 1.0, default_fov, _degrees)
	_fov.value_changed.connect(func(v: float) -> void: fov_change_requested.emit(v))
	_ui_scale = _add_slider_row(_settings_grid, &"ui_scale", "Escala del HUD", Vector2(ui_scale_min, ui_scale_max), 0.05, default_ui_scale, _percent)
	_ui_scale.value_changed.connect(func(v: float) -> void: ui_scale_change_requested.emit(v))
	_shadow_distance = _add_slider_row(_settings_grid, &"shadow_distance", "Distancia de sombras", Vector2(shadow_distance_min, shadow_distance_max), 5.0, default_shadow_distance, _meters)
	_shadow_distance.value_changed.connect(func(v: float) -> void: _on_shadow_distance_moved(v))
	_render_scale = _add_slider_row(_settings_grid, &"render_scale", "Escala de render", Vector2(render_scale_min, render_scale_max), 0.01, default_render_scale, _percent)
	_render_scale.value_changed.connect(func(v: float) -> void: _on_render_scale_moved(v))
	_fps_cap_buttons = _add_choice_row(
		_settings_grid, &"fps_cap", "Límite de FPS", PlayerPreferences.FPS_CAP_OPTIONS,
		default_fps_cap, _fps_cap_label, _fps_cap_button_label,
		func(value: Variant) -> void: _on_fps_cap_selected(int(value)))
	_window_size_buttons = _add_choice_row(
		_settings_grid, &"window_size", "Tamaño de ventana", PlayerPreferences.WINDOW_SIZE_OPTIONS,
		default_window_size, _window_size_label, _window_size_label,
		func(value: Variant) -> void: _on_window_size_selected(Vector2i(value)))
	_setup_selectors()
	_subtitles.set_pressed_no_signal(default_subtitles)
	_refresh_subtitles_text()
	_subtitles.toggled.connect(func(on: bool) -> void:
		_refresh_subtitles_text()
		subtitles_change_requested.emit(on))
	_bar_values.set_pressed_no_signal(default_bar_values)
	_refresh_bar_values_text()
	_bar_values.toggled.connect(func(on: bool) -> void:
		_refresh_bar_values_text()
		bar_values_change_requested.emit(on))
	_objective_markers.set_pressed_no_signal(default_objective_markers)
	_refresh_objective_markers_text()
	_objective_markers.toggled.connect(func(on: bool) -> void:
		_refresh_objective_markers_text()
		objective_markers_change_requested.emit(on))
	_hold_toggle.set_pressed_no_signal(default_hold_toggle)
	_refresh_hold_toggle_text()
	_hold_toggle.toggled.connect(func(on: bool) -> void:
		_refresh_hold_toggle_text()
		hold_toggle_change_requested.emit(on))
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
	_shadows_enabled_button.set_pressed_no_signal(default_shadows_enabled)
	_refresh_shadows_enabled_text()
	_shadows_enabled_button.toggled.connect(_on_shadows_enabled_toggled)
	_remap = ControlsRemap.new()
	_remap.name = "ControlsRemap"
	%ControlsList.add_child(_remap)
	_remap.binding_change_requested.connect(input_binding_change_requested.emit)
	_remap.reset_requested.connect(input_bindings_reset_requested.emit)
	_remap.set_actions(_remap_labels)
	_remap.set_bindings(_remap_bindings)
	_pin_reset_button()
	_decorate_pages()
	_connect_page_navigation()
	set_invert_y(default_invert_y)
	set_fullscreen(default_fullscreen)
	set_vsync(default_vsync)
	set_reduce_motion(default_reduce_motion)
	set_msaa(default_msaa)
	set_shadow_distance(default_shadow_distance)
	set_shadow_quality(default_shadow_quality)
	set_render_scale(default_render_scale)
	set_fps_cap(default_fps_cap)
	set_window_size(default_window_size)
	set_shadows_enabled(default_shadows_enabled)
	set_quality_preset(default_quality_preset)
	_back.pressed.connect(_go_back)
	visibility_changed.connect(_on_visibility_changed)
	open_page(HUB)
	_on_visibility_changed()


## The options panel, the same in the title and in the pause.
func _options_panel_style() -> StyleBoxFlat:
	var box := (_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	box.set_corner_radius_all(20)
	box.corner_detail = 16
	box.anti_aliasing = true
	return box


## Remappable actions ([action id, Spanish label] pairs) and their current bindings
## ({action: {&"keyboard": InputEvent or null, &"pad": InputEvent or null}}).
func set_input_bindings(labels: Array, bindings: Dictionary) -> void:
	_remap_labels = labels
	_remap_bindings = bindings
	if _remap != null:
		_remap.set_actions(labels)
		_remap.set_bindings(bindings)


func get_controls_remap() -> Control:
	return _remap


## Room between the ring and the hint under it: the selected bottom segment
## (Gráficos) pops out toward the hint, and its glow must not touch the text.
func _fit_hub_hint_gap() -> void:
	var separation: int = _hub_page.get_theme_constant(&"separation")
	var height: float = maxf(_hub_grid.get_pop_reach() + HUB_HINT_MARGIN - separation * 2.0, 0.0)
	if not is_equal_approx(_hub_hint_gap.custom_minimum_size.y, height):
		_hub_hint_gap.custom_minimum_size.y = height


## Shows a page: &"hub", &"sound", &"controls", &"graphics" or &"accessibility".
func open_page(page: StringName) -> void:
	if not _pages.has(page):
		push_warning("OptionsMenu.open_page: unknown page '%s'." % page)
		return
	var previous_page := _current_page
	_current_page = page
	for id: StringName in _pages:
		_pages[id].visible = id == page
	_header.first_word = PAGE_TITLES.get(page, "Opciones")
	_play_page_entrance(page)
	_focus_page_first.call_deferred(previous_page)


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


## Shows the pad look sensitivity (multiplier) without emitting an intent.
func set_pad_sensitivity(value: float) -> void:
	_show_value(_pad_sensitivity, value, "set_pad_sensitivity")


func get_pad_sensitivity() -> float:
	return _pad_sensitivity.value


## Shows the hold/toggle option without emitting an intent.
func set_hold_toggle(enabled: bool) -> void:
	_hold_toggle.set_pressed_no_signal(enabled)
	_refresh_hold_toggle_text()


func is_hold_toggle() -> bool:
	return _hold_toggle.button_pressed


## Shows the horizontal field of view (degrees) without emitting an intent.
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


## Shows the render scale (0.5-1.0) without emitting.
func set_render_scale(scale: float) -> void:
	_show_value(_render_scale, scale, "set_render_scale")


func get_render_scale() -> float:
	return _render_scale.value


## Shows the FPS cap without emitting. Zero means uncapped.
func set_fps_cap(fps_cap: int) -> void:
	var index := PlayerPreferences.FPS_CAP_OPTIONS.find(fps_cap)
	if index < 0:
		push_warning("OptionsMenu.set_fps_cap: unsupported cap '%s'." % fps_cap)
		return
	_set_choice(_fps_cap_buttons, index, _fps_cap_value, _fps_cap_label(fps_cap))


func get_fps_cap() -> int:
	for index in _fps_cap_buttons.size():
		if _fps_cap_buttons[index].button_pressed:
			return PlayerPreferences.FPS_CAP_OPTIONS[index]
	return default_fps_cap


## Shows a supported window size without emitting.
func set_window_size(size: Vector2i) -> void:
	var index := PlayerPreferences.WINDOW_SIZE_OPTIONS.find(size)
	if index < 0:
		push_warning("OptionsMenu.set_window_size: unsupported size '%s'." % size)
		return
	_set_choice(_window_size_buttons, index, _window_size_value, _window_size_label(size))


func get_window_size() -> Vector2i:
	for index in _window_size_buttons.size():
		if _window_size_buttons[index].button_pressed:
			return PlayerPreferences.WINDOW_SIZE_OPTIONS[index]
	return default_window_size


## Shows why a selected window size cannot be applied in the current display mode.
func set_window_size_hint_visible(visible: bool) -> void:
	_window_size_hint.visible = visible


## Shows whether shadows are enabled without emitting.
func set_shadows_enabled(enabled: bool) -> void:
	_shadows_enabled_button.set_pressed_no_signal(enabled)
	_refresh_shadows_enabled_text()


func are_shadows_enabled() -> bool:
	return _shadows_enabled_button.button_pressed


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
	set_render_scale(values[&"render_scale"])
	set_shadows_enabled(values[&"shadows_enabled"])


func get_quality_preset() -> StringName:
	return _current_preset


## Shows the state of the subtitles without emitting an intent.
func set_subtitles(enabled: bool) -> void:
	_subtitles.set_pressed_no_signal(enabled)
	_refresh_subtitles_text()


## Shows the state of «Mostrar valores de barras» without emitting an intent.
func set_bar_values(enabled: bool) -> void:
	_bar_values.set_pressed_no_signal(enabled)
	_refresh_bar_values_text()


func is_bar_values() -> bool:
	return _bar_values.button_pressed


## Shows the state of «Marcadores de objetivo» without emitting an intent.
func set_objective_markers(enabled: bool) -> void:
	_objective_markers.set_pressed_no_signal(enabled)
	_refresh_objective_markers_text()


func is_objective_markers() -> bool:
	return _objective_markers.button_pressed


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
	for list: Control in _blade_lists(self):
		list.reduce_motion = enabled
		if enabled:
			list.finish_entrance()
	for slider: Node in find_children("*", "HSlider", true, false):
		if slider.get_script() == ShapedSlider:
			slider.reduce_motion = enabled
	for figure: Control in _figures:
		figure.reduce_motion = enabled


func is_reduce_motion() -> bool:
	return not _animations.button_pressed


## Alias of set_reduce_motion(!enabled): true shows the visual effects (reduce_motion false).
func set_animations(enabled: bool) -> void:
	set_reduce_motion(not enabled)


## True while the visual effects are shown (the «Reducir efectos visuales» toggle reads «No»).
func is_animations() -> bool:
	return _animations.button_pressed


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
	for page: StringName in _category_buttons:
		_category_buttons[page].pressed.connect(open_page.bind(page))


## Opened straight on a page (the pause's Controles): going back from it closes the
## options instead of stopping at the hub.
var back_closes_page: bool = false


func _go_back() -> void:
	if _current_page == HUB or back_closes_page:
		back_closes_page = false
		back_requested.emit()
	else:
		open_page(HUB)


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
	if level > 0:
		set_shadows_enabled(true)
	shadow_quality_change_requested.emit(level)


func _on_shadow_distance_moved(meters: float) -> void:
	_mark_custom_preset()
	shadow_distance_change_requested.emit(meters)


func _on_render_scale_moved(scale: float) -> void:
	_mark_custom_preset()
	render_scale_change_requested.emit(scale)


func _on_fps_cap_selected(fps_cap: int) -> void:
	_mark_custom_preset()
	fps_cap_change_requested.emit(fps_cap)


func _on_window_size_selected(size: Vector2i) -> void:
	_mark_custom_preset()
	window_size_change_requested.emit(size)


func _on_shadows_enabled_toggled(enabled: bool) -> void:
	_refresh_shadows_enabled_text()
	_mark_custom_preset()
	shadows_enabled_change_requested.emit(enabled)


## A knob no longer matches its preset: clear the preset buttons and remember it.
func _mark_custom_preset() -> void:
	_current_preset = PlayerPreferences.CUSTOM_PRESET
	for id: StringName in _preset_buttons:
		_preset_buttons[id].set_pressed_no_signal(false)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		preferences_commit_requested.emit()
		return
	open_page(HUB)
	# Entrance: the panel pops in with a small bounce and the backdrop fades in.
	if _open_tween != null:
		_open_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	var blur := _backdrop.material as ShaderMaterial
	if _motion_off or not show_backdrop:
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
	_sync_row_title(_subtitles)


func _refresh_objective_markers_text() -> void:
	_objective_markers.text = "Marcadores de objetivo: %s" % ("Sí" if _objective_markers.button_pressed else "No")
	_sync_row_title(_objective_markers)


func _refresh_hold_toggle_text() -> void:
	_hold_toggle.text = "Alternar en vez de mantener: %s" % ("Sí" if _hold_toggle.button_pressed else "No")
	_sync_row_title(_hold_toggle)


func _refresh_bar_values_text() -> void:
	_bar_values.text = "Mostrar valores de barras: %s" % ("Sí" if _bar_values.button_pressed else "No")
	_sync_row_title(_bar_values)


func _refresh_animations_text() -> void:
	_animations.text = "Reducir efectos visuales: %s" % ("Sí" if not _animations.button_pressed else "No")
	_sync_row_title(_animations)


func _refresh_invert_y_text() -> void:
	_invert_y.text = "Invertir eje Y: %s" % ("Sí" if _invert_y.button_pressed else "No")
	_sync_row_title(_invert_y)


func _refresh_fullscreen_text() -> void:
	_fullscreen.text = "Pantalla completa: %s" % ("Sí" if _fullscreen.button_pressed else "No")
	_sync_row_title(_fullscreen)


func _refresh_vsync_text() -> void:
	_vsync.text = "V-Sync: %s" % ("Sí" if _vsync.button_pressed else "No")
	_sync_row_title(_vsync)


func _refresh_shadows_enabled_text() -> void:
	_shadows_enabled_button.text = "Sombras: %s" % ("Sí" if _shadows_enabled_button.button_pressed else "No")
	_sync_row_title(_shadows_enabled_button)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_last_input_was_mouse = true
	elif event is InputEventKey or event is InputEventJoypadButton \
			or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_last_input_was_mouse = false


## True while the last input came from the pointer, the only case where hovering a
## slider may take the focus.
func is_last_input_mouse() -> bool:
	return _last_input_was_mouse


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_go_back()


## Size of every options slider (a blade row of about 500 px).
const SLIDER_SIZE := Vector2(300, 36)


func _add_choice_row(grid: Container, id: StringName, text: String, values: Array, initial: Variant, value_format: Callable, button_format: Callable, on_selected: Callable) -> Array[Button]:
	var caption := Label.new()
	caption.text = text
	caption.theme_type_variation = &"BoldLabel"
	caption.add_theme_font_size_override(&"font_size", 22)
	caption.add_theme_color_override(&"font_color", Palette.TEXT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "%sChoices" % String(id).to_pascal_case()
	row.custom_minimum_size = Vector2(0, 42)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 4)
	var value_label := Label.new()
	value_label.name = "%sValue" % String(id).to_pascal_case()
	value_label.custom_minimum_size = Vector2(88, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.theme_type_variation = &"BoldLabel"
	value_label.add_theme_font_size_override(&"font_size", 20)
	value_label.add_theme_color_override(&"font_color", Palette.TEXT)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.text = String(value_format.call(initial))
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for value: Variant in values:
		var button: Button = JuicyButton.new()
		button.name = "%s%d" % [String(id).to_pascal_case(), buttons.size()]
		button.text = String(button_format.call(value))
		button.tooltip_text = String(value_format.call(value))
		button.custom_minimum_size = Vector2(0, 42)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 16)
		button.toggle_mode = true
		button.button_group = group
		button.segmented = true
		button.toggled.connect(_on_choice_button_toggled.bind(value, value_label, value_format, on_selected))
		row.add_child(button)
		buttons.append(button)
	var selected_index := values.find(initial)
	for index in buttons.size():
		buttons[index].set_pressed_no_signal(index == selected_index)
	grid.add_child(caption)
	grid.add_child(row)
	grid.add_child(value_label)
	if id == &"fps_cap":
		_fps_cap_value = value_label
	else:
		_window_size_value = value_label
	return buttons


func _on_choice_button_toggled(pressed: bool, value: Variant, value_label: Label, value_format: Callable, on_selected: Callable) -> void:
	if not pressed:
		return
	value_label.text = String(value_format.call(value))
	_pop(value_label)
	on_selected.call(value)


func _set_choice(buttons: Array[Button], index: int, value_label: Label, value: String) -> void:
	for button_index in buttons.size():
		buttons[button_index].set_pressed_no_signal(button_index == index)
	value_label.text = value


## Adds "caption | slider | value" to [param grid] and returns the slider. The nodes
## are named after [param id]: &"fov" gives FovSlider and FovValue.
func _add_slider_row(grid: Container, id: StringName, text: String, limits: Vector2, step: float, initial: float, format: Callable) -> HSlider:
	var caption := Label.new()
	caption.text = text
	caption.theme_type_variation = &"BoldLabel"
	caption.add_theme_font_size_override(&"font_size", 22)
	caption.add_theme_color_override(&"font_color", Palette.TEXT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slider: HSlider = ShapedSlider.new()
	slider.name = "%sSlider" % String(id).to_pascal_case()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = step
	slider.custom_minimum_size = SLIDER_SIZE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = initial
	var value_label := Label.new()
	value_label.name = "%sValue" % String(id).to_pascal_case()
	value_label.custom_minimum_size = Vector2(88, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.theme_type_variation = &"BoldLabel"
	value_label.add_theme_font_size_override(&"font_size", 24)
	value_label.add_theme_color_override(&"font_color", Palette.TEXT)
	value_label.add_theme_constant_override(&"outline_size", 0)
	grid.add_child(caption)
	grid.add_child(slider)
	grid.add_child(value_label)
	slider.set_meta(&"refresh", func() -> void: value_label.text = format.call(slider.value))
	_refresh(slider)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# One selection for mouse and keyboard: hovering a slider takes the focus, unless
	# the last input came from a pad or the keyboard (a page change under a still
	# pointer must not steal the focus).
	slider.mouse_entered.connect(func() -> void:
		if slider.is_visible_in_tree() and _last_input_was_mouse:
			slider.grab_focus())
	slider.value_changed.connect(func(_v: float) -> void:
		_refresh(slider)
		_pop(value_label))
	slider.drag_ended.connect(func(_changed: bool) -> void: preferences_commit_requested.emit())
	slider.focus_exited.connect(preferences_commit_requested.emit)
	return slider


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


func _multiplier(value: float) -> String:
	var text := ("%.2f" % value).trim_suffix("0").trim_suffix("0").trim_suffix(".")
	return text + "×"


func _degrees(value: float) -> String:
	return "%d°" % roundi(value)


func _meters(value: float) -> String:
	return "%d m" % roundi(value)


func _fps_cap_label(fps_cap: int) -> String:
	return "Sin límite" if fps_cap == 0 else "%d FPS" % fps_cap


func _fps_cap_button_label(fps_cap: int) -> String:
	return "∞" if fps_cap == 0 else str(fps_cap)


func _window_size_label(size: Vector2i) -> String:
	return "%d × %d" % [size.x, size.y]


## Focuses the first interactive control of the current page.
func _focus_page_first(previous_page: StringName) -> void:
	if not is_visible_in_tree():
		return
	var target: Control = null
	match _current_page:
		&"hub":
			target = _category_buttons.get(previous_page, _category_buttons[&"sound"])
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
		target.grab_focus()


## The on/off rows (title and switch) and the scroll of Controles.
func _decorate_pages() -> void:
	for node: Node in find_children("*", "Button", true, false):
		var button := node as Button
		if button == null or not button.toggle_mode or button.button_group != null:
			continue  # segmented choices show their state with the selected cell
		_decorate_toggle_row(button)
	BladeList.style_scroll(%ControlsScroll, PAGE_TINTS[&"controls"])
	BladeList.style_scroll(%GraphicsScroll, PAGE_TINTS[&"graphics"])
	# Wheeling a long page must scroll it, not change a slider under the cursor.
	for slider: Node in find_children("*", "HSlider", true, false):
		if slider.get_script() == ShapedSlider:
			(slider as HSlider).scrollable = false


## «Restablecer controles» stays visible while the remap table scrolls: it moves from
## the remap list to a footer at the bottom of the Controles page.
func _pin_reset_button() -> void:
	var reset: Button = _remap.get_reset_button()
	if reset == null:
		return
	var wrap := MarginContainer.new()
	wrap.name = "ControlsFooter"
	wrap.add_theme_constant_override(&"margin_right", 14)
	wrap.add_theme_constant_override(&"margin_bottom", 8)
	%ControlsPage.add_child(wrap)
	var footer := HBoxContainer.new()
	footer.name = "Row"
	footer.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_child(footer)
	reset.reparent(footer, false)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.owner = self
	reset.unique_name_in_owner = true


## One on/off row: the button keeps its full text (tests, screen readers) but draws
## its title on the left and the switch on the right (no description: 8/12). The row
## itself is quiet glass; only the switch is green when on.
func _decorate_toggle_row(button: Button) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_outline_color"]:
		button.add_theme_color_override(state, Color(0, 0, 0, 0))
	var text := HBoxContainer.new()
	text.name = "RowText"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override(&"separation", 14)
	button.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = ROW_INSET  # inside the row's own glass cell
	text.offset_right = -(SWITCH_W + SWITCH_RIGHT + 10.0)
	var title := Label.new()
	title.name = "RowTitle"
	title.theme_type_variation = &"BoldLabel"
	title.add_theme_font_size_override(&"font_size", button.get_theme_font_size(&"font_size"))
	title.add_theme_color_override(&"font_color", Palette.TEXT)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(title)
	_sync_row_title(button)
	_figures.append(ToggleFigure.attach(button, SWITCH_W, 30.0, SWITCH_RIGHT))


## Copies the button's state text ("Subtítulos: Sí") into the visible row title.
func _sync_row_title(button: Button) -> void:
	var title := button.get_node_or_null("RowText/RowTitle") as Label
	if title != null:
		title.text = button.text


## Blade lists under [param node], in tree order (the order of the cascade).
func _blade_lists(node: Node) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in node.find_children("*", "Container", true, false):
		if child.get_script() == BladeList:
			out.append(child as Control)
	return out


## The page's settings slide in one after another. Only offsets and alpha change:
## sizes and Volver stay where they are.
func _play_page_entrance(page: StringName) -> void:
	var animate: bool = not _motion_off and is_visible_in_tree()
	for id: StringName in _pages:
		for list: Control in _blade_lists(_pages[id]):
			if id == page and animate:
				list.play_entrance()
			else:
				list.finish_entrance()
