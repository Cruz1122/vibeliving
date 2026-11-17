extends Control
## Pause menu: Reanudar, Opciones and Salir over a dimmed screen. It does not pause
## the tree itself (R1 does); it runs with PROCESS_MODE_ALWAYS so it keeps working
## while the game is paused. Options are embedded and their intents are forwarded.
## Public API: game/presentation/menus/README.md.

## The player wants to go back to the game (button, `pause`, ui_cancel or ui_back).
signal resume_requested()
## The player wants to quit to the title screen.
signal quit_requested()
## Forwarded from the embedded options screen.
signal volume_change_requested(channel: StringName, value: float)
## Forwarded from the embedded options screen.
signal reduce_motion_change_requested(enabled: bool)

var _motion_off: bool = false
var _open_tween: Tween

@onready var _main: Control = $Center
@onready var _dim: ColorRect = $Dim
@onready var _motes: CPUParticles2D = $Motes
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _options: Control = $OptionsMenu
@onready var _resume: Button = %ResumeButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit: Button = %QuitButton


func _ready() -> void:
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_options_button.pressed.connect(show_options)
	_quit.pressed.connect(func() -> void: quit_requested.emit())
	_options.back_requested.connect(show_main)
	_options.volume_change_requested.connect(func(c: StringName, v: float) -> void: volume_change_requested.emit(c, v))
	_options.reduce_motion_change_requested.connect(func(on: bool) -> void: reduce_motion_change_requested.emit(on))
	visibility_changed.connect(_on_visibility_changed)
	show_main()
	if visible:
		_play_entrance()


## Shows the main pause buttons (also called when the options screen goes back).
func show_main() -> void:
	var from_options: bool = _options.visible
	_options.hide()
	_main.show()
	if is_visible_in_tree():
		var target: Button = _options_button if from_options else _resume
		target.grab_focus.call_deferred()


## Opens the embedded options screen.
func show_options() -> void:
	_main.hide()
	_options.show()


## True while the options screen is open.
func is_options_open() -> bool:
	return _options.visible


## Forwarded to the options screen (no intent emitted).
func set_volume(channel: StringName, value: float) -> void:
	_options.set_volume(channel, value)


## Shows the toggle state in the options (no intent emitted) and turns the pause
## animations off or on (entrance, header wave, button juice, motes).
func set_reduce_motion(enabled: bool) -> void:
	_options.set_reduce_motion(enabled)
	_motion_off = enabled
	_header.reduce_motion = enabled
	_motes.emitting = not enabled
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
