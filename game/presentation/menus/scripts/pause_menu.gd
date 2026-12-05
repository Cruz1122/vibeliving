extends Control
## Pause menu: Reanudar, Opciones and Salir over a dimmed screen. It does not pause
## the tree itself (R1 does); it runs with PROCESS_MODE_ALWAYS so it keeps working
## while the game is paused. Options are embedded and their intents are forwarded.
## Public API: game/presentation/menus/README.md.

## The player wants to go back to the game (button, `pause`, ui_cancel or ui_back).
signal resume_requested()
## The player wants to quit to the title screen. The menu shows QUIT_WARNING next to
## the button all the time, so the player has read it before this is emitted.
signal quit_requested()
## Forwarded from the embedded options screen.
signal volume_change_requested(channel: StringName, value: float)
## Forwarded from the embedded options screen.
signal mouse_sensitivity_change_requested(value: float)
## Forwarded from the embedded options screen.
signal fov_change_requested(degrees: float)
## Forwarded from the embedded options screen.
signal subtitles_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal ui_scale_change_requested(scale: float)
## Forwarded from the embedded options screen.
signal reduce_motion_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal invert_y_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal fullscreen_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal vsync_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal quality_preset_change_requested(preset: StringName)
## Forwarded from the embedded options screen.
signal msaa_change_requested(level: int)
## Forwarded from the embedded options screen.
signal shadow_distance_change_requested(meters: float)
## Forwarded from the embedded options screen.
signal shadow_quality_change_requested(level: int)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## UIX-007: the game only saves when the protagonist sleeps. # PROVISIONAL (R5: copy)
const QUIT_WARNING := "El juego guarda al dormir. Si sales ahora, pierdes el progreso del día actual."

var _motion_off: bool = false
var _open_tween: Tween

@onready var _main: Control = $Center
@onready var _dim: ColorRect = $Dim
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _options: Control = $OptionsMenu
@onready var _resume: Button = %ResumeButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit: Button = %QuitButton
@onready var _quit_warning: Label = %QuitWarning
@onready var _hints: Control = $Hints


func _ready() -> void:
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_options_button.pressed.connect(show_options)
	_quit.pressed.connect(func() -> void: quit_requested.emit())
	_quit.focus_entered.connect(_highlight_quit_warning.bind(true))
	_quit.focus_exited.connect(_highlight_quit_warning.bind(false))
	_quit_warning.text = QUIT_WARNING
	_highlight_quit_warning(false)
	_options.back_requested.connect(show_main)
	_options.volume_change_requested.connect(volume_change_requested.emit)
	_options.mouse_sensitivity_change_requested.connect(mouse_sensitivity_change_requested.emit)
	_options.fov_change_requested.connect(fov_change_requested.emit)
	_options.subtitles_change_requested.connect(subtitles_change_requested.emit)
	_options.ui_scale_change_requested.connect(ui_scale_change_requested.emit)
	_options.reduce_motion_change_requested.connect(reduce_motion_change_requested.emit)
	_options.invert_y_change_requested.connect(invert_y_change_requested.emit)
	_options.fullscreen_change_requested.connect(fullscreen_change_requested.emit)
	_options.vsync_change_requested.connect(vsync_change_requested.emit)
	_options.quality_preset_change_requested.connect(quality_preset_change_requested.emit)
	_options.msaa_change_requested.connect(msaa_change_requested.emit)
	_options.shadow_distance_change_requested.connect(shadow_distance_change_requested.emit)
	_options.shadow_quality_change_requested.connect(shadow_quality_change_requested.emit)
	visibility_changed.connect(_on_visibility_changed)
	show_main()
	_wire_focus_row()
	if visible:
		_play_entrance()


## Shows the main pause buttons (also called when the options screen goes back).
func show_main() -> void:
	var from_options: bool = _options.visible
	_options.hide()
	_main.show()
	_hints.show()
	if is_visible_in_tree():
		var target: Button = _options_button if from_options else _resume
		target.grab_focus.call_deferred()


## Opens the embedded options screen.
func show_options() -> void:
	_main.hide()
	_hints.hide()
	_options.show()


## True while the options screen is open.
func is_options_open() -> bool:
	return _options.visible


## Forwarded to the options screen (no intent emitted).
func set_volume(channel: StringName, value: float) -> void:
	_options.set_volume(channel, value)


## Forwarded to the options screen (no intent emitted).
func set_mouse_sensitivity(value: float) -> void:
	_options.set_mouse_sensitivity(value)


## Forwarded to the options screen (no intent emitted).
func set_fov(degrees: float) -> void:
	_options.set_fov(degrees)


## Forwarded to the options screen (no intent emitted).
func set_subtitles(enabled: bool) -> void:
	_options.set_subtitles(enabled)


## Forwarded to the options screen (no intent emitted).
func set_ui_scale(factor: float) -> void:
	_options.set_ui_scale(factor)


## Forwarded to the options screen (no intent emitted).
func set_invert_y(enabled: bool) -> void:
	_options.set_invert_y(enabled)


## Forwarded to the options screen (no intent emitted).
func set_fullscreen(enabled: bool) -> void:
	_options.set_fullscreen(enabled)


## Forwarded to the options screen (no intent emitted).
func set_vsync(enabled: bool) -> void:
	_options.set_vsync(enabled)


## Forwarded to the options screen (no intent emitted).
func set_quality_preset(preset: StringName) -> void:
	_options.set_quality_preset(preset)


## Forwarded to the options screen (no intent emitted).
func set_msaa(level: int) -> void:
	_options.set_msaa(level)


## Forwarded to the options screen (no intent emitted).
func set_shadow_distance(meters: float) -> void:
	_options.set_shadow_distance(meters)


## Forwarded to the options screen (no intent emitted).
func set_shadow_quality(level: int) -> void:
	_options.set_shadow_quality(level)


## Shows the toggle state in the options (no intent emitted) and turns the pause
## animations off or on (entrance, header wave, button juice).
func set_reduce_motion(enabled: bool) -> void:
	_options.set_reduce_motion(enabled)
	_motion_off = enabled
	_header.reduce_motion = enabled
	for button in [_resume, _options_button, _quit]:
		button.reduce_motion = enabled


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_options_open():
		return  # The options screen handles its own back action.
	var wants_back: bool = event.is_action_pressed(&"ui_cancel")
	for action in [&"pause", &"ui_back"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			wants_back = true
	if wants_back:
		get_viewport().set_input_as_handled()
		resume_requested.emit()


## The three actions form one horizontal row; left/right wrap at both ends.
func _wire_focus_row() -> void:
	var row: Array[Button] = [_resume, _options_button, _quit]
	for i in row.size():
		row[i].focus_neighbor_left = row[i].get_path_to(row[(i - 1 + row.size()) % row.size()])
		row[i].focus_neighbor_right = row[i].get_path_to(row[(i + 1) % row.size()])
		row[i].focus_neighbor_top = NodePath()
		row[i].focus_neighbor_bottom = NodePath()


## The warning is always on screen (muted); selecting Salir brightens it.
func _highlight_quit_warning(on: bool) -> void:
	_quit_warning.add_theme_color_override(&"font_color", Palette.TEXT if on else Palette.TEXT_MUTED)


func _on_visibility_changed() -> void:
	if visible:
		_options.hide()
		show_main()
		_play_entrance()


func _play_entrance() -> void:
	# The game behind blurs in and the panel pops in with a small bounce.
	if _open_tween != null:
		_open_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	var blur := _dim.material as ShaderMaterial
	if _motion_off or not is_inside_tree():
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		blur.set_shader_parameter(&"fade", 1.0)
		return
	_panel.scale = Vector2(0.84, 0.84)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.25)
