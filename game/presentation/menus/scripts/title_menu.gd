extends Control
## Title screen (GCD mockup, with life): a living 3D background, the curved
## animated "VibeLiving" logo with floating tool tiles, the green "Haz click para
## comenzar" button with a pulse and a shine, and the slogan.
## On start it emits the intent and plays an exit transition: the menu flies
## toward the camera and fades, revealing the game behind it.
## Public API: game/presentation/menus/README.md.

## The player wants to start: start button, a click anywhere, or ui_accept / ui_confirm.
## Emitted once per title session (call reset_title() to show the title again).
signal start_requested()
## The exit transition ended; R1 can hide or free the title now.
signal exit_transition_finished()

const BACKGROUND_MODES: Array[StringName] = [&"builtin_room", &"live_game"]

## "builtin_room": the menu's own low-poly bedroom (until the game can be shown).
## "live_game": no own background; the already loaded game (rendered by R1 behind
## the presentation layer) is the background, so the exit reveals the real place
## where the player is. # PROVISIONAL (R1/R3: enable when the live world is ready)
@export_enum("builtin_room", "live_game") var background_mode: String = "builtin_room":
	set(value):
		if not BACKGROUND_MODES.has(StringName(value)):
			push_warning("TitleMenu: unknown background mode '%s'." % value)
			return
		background_mode = value
		if is_node_ready():
			_apply_background_mode()
## Turns off every movement on the title (3D camera drift, logo wave and shine,
## floating tiles, button pulse and shine, intro, parallax; the exit becomes a
## short fade without zoom).
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_apply_reduce_motion()
## Seconds per pulse of the start button. # PROVISIONAL (R5: title animation)
@export var pulse_period: float = 1.8
## Extra scale at the top of the pulse. # PROVISIONAL (R5: title animation)
@export var pulse_amount: float = 0.035
## Seconds between shine sweeps on the button. # PROVISIONAL (R5: title animation)
@export var button_shine_period: float = 3.2
## Pixels the UI leans away from the mouse (the 3D room leans toward it).
@export var parallax_pixels: float = 10.0
## Seconds of the exit transition (zoom toward the camera + fade). # PROVISIONAL (R5)
@export var exit_duration: float = 0.9
## Final scale of the menu at the end of the exit zoom. # PROVISIONAL (R5)
@export var exit_zoom: float = 2.2

var _time: float = 0.0
var _intro: Tween
var _exit: Tween
var _exiting: bool = false

@onready var _start_button: Button = %StartButton
@onready var _room: Node3D = %TitleRoom
@onready var _scene3d: Control = $Scene3D
@onready var _vignette: Control = $Vignette
@onready var _logo: Control = %Logo
@onready var _center: Control = $Center
@onready var _shine: ColorRect = %ButtonShine
@onready var _slogan: Label = $Center/Stack/Slogan
@onready var _icons: Array[Node] = $Center/Stack/Icons.get_children()


func _ready() -> void:
	_start_button.pressed.connect(_request_start)
	_start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_button.resized.connect(_on_button_resized)
	_on_button_resized()
	_apply_background_mode()
	_apply_reduce_motion()
	_start_button.grab_focus.call_deferred()
	if not reduce_motion:
		_play_intro()


func _process(delta: float) -> void:
	if reduce_motion or _exiting:
		return
	_time += delta
	if pulse_period > 0.0:
		var s: float = 1.0 + pulse_amount * (0.5 + 0.5 * sin(_time / pulse_period * TAU))
		_start_button.scale = Vector2(s, s)
	if button_shine_period > 0.0:
		var cycle: float = fmod(_time, button_shine_period) / 0.9
		(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", cycle * 1.5 - 0.25 if cycle <= 1.0 else -1.0)
	var half: Vector2 = size * 0.5
	if half.x > 0.0 and half.y > 0.0:
		var mouse: Vector2 = ((get_local_mouse_position() - half) / half).clamp(Vector2(-1, -1), Vector2(1, 1))
		_room.set_parallax(mouse)
		_center.position = _center.position.lerp(-mouse * parallax_pixels, clampf(delta * 3.0, 0.0, 1.0))


## Turns the decorative motion on or off (for R1, from the options intent).
func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled


## Selects the background: &"builtin_room" or &"live_game".
func set_background_mode(mode: StringName) -> void:
	background_mode = String(mode)


func get_background_mode() -> StringName:
	return StringName(background_mode)


## True while the exit transition runs (and after it, until reset_title()).
func is_exiting() -> bool:
	return _exiting


## Shows the title again from scratch (for example after "Salir" in the pause menu).
func reset_title() -> void:
	if _exit != null:
		_exit.kill()
	_exiting = false
	_center.scale = Vector2.ONE
	_center.modulate.a = 1.0
	_vignette.modulate.a = 1.0
	_scene3d.modulate.a = 1.0
	_room.push = 0.0
	show()
	_start_button.grab_focus.call_deferred()
	if not reduce_motion:
		_play_intro()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_request_start()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_accept") or (InputMap.has_action(&"ui_confirm") and event.is_action_pressed(&"ui_confirm")):
		get_viewport().set_input_as_handled()
		_request_start()


func _request_start() -> void:
	if _exiting:
		return  # A double click must not start the game twice.
	_exiting = true
	start_requested.emit()
	_play_exit()


func _play_exit() -> void:
	if _intro != null:
		_intro.kill()
	_center.pivot_offset = _center.size * 0.5
	_exit = create_tween().set_parallel(true)
	if reduce_motion:
		_exit.tween_property(_center, "modulate:a", 0.0, 0.25)
		_exit.tween_property(_vignette, "modulate:a", 0.0, 0.25)
	else:
		# The menu flies toward the camera and fades; the background pushes in.
		_exit.tween_property(_center, "scale", Vector2(exit_zoom, exit_zoom), exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_exit.tween_property(_center, "modulate:a", 0.0, exit_duration * 0.8).set_delay(exit_duration * 0.2)
		_exit.tween_property(_vignette, "modulate:a", 0.0, exit_duration)
		if background_mode == "builtin_room":
			_room.push_in(exit_duration)
	if background_mode == "builtin_room":
		# The built-in room is only a stand-in for the game: fade it out at the end.
		if reduce_motion:
			_exit.tween_property(_scene3d, "modulate:a", 0.0, 0.25)
		else:
			_exit.tween_property(_scene3d, "modulate:a", 0.0, exit_duration * 0.5).set_delay(exit_duration * 0.5)
	_exit.chain().tween_callback(func() -> void: exit_transition_finished.emit())


func _apply_background_mode() -> void:
	var builtin: bool = background_mode == "builtin_room"
	_scene3d.visible = builtin
	_room.process_mode = Node.PROCESS_MODE_INHERIT if builtin else Node.PROCESS_MODE_DISABLED
	# Over the live game the vignette is lighter so the real place reads through.
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"strength", 0.75 if builtin else 0.55)


func _apply_reduce_motion() -> void:
	if reduce_motion and _intro != null:
		_intro.kill()
	_room.reduce_motion = reduce_motion
	_logo.reduce_motion = reduce_motion
	for icon in _icons:
		icon.reduce_motion = reduce_motion
		icon.pop = 1.0
	if reduce_motion and not _exiting:
		_start_button.scale = Vector2.ONE
		_center.position = Vector2.ZERO
		_center.modulate.a = 1.0
		_logo.scale = Vector2.ONE
		(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", -1.0)


func _play_intro() -> void:
	# Logo drops in with a bounce, tiles pop one by one.
	_center.modulate.a = 0.0
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(0.7, 0.7)
	for icon in _icons:
		icon.pop = 0.0
	_intro = create_tween()
	_intro.tween_property(_center, "modulate:a", 1.0, 0.35)
	_intro.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _icons.size():
		_intro.parallel().tween_property(_icons[i], "pop", 1.0, 0.45).set_delay(0.25 + i * 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_button_resized() -> void:
	_start_button.pivot_offset = _start_button.size * 0.5
	(_shine.material as ShaderMaterial).set_shader_parameter(&"rect_size", _start_button.size)
	_fit_slogan_to_button()


## The slogan is as wide as the start button.
func _fit_slogan_to_button() -> void:
	var font: Font = _slogan.get_theme_font(&"font")
	var base_size: int = 40
	var width: float = font.get_string_size(_slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
	if width <= 0.0 or _start_button.size.x <= 0.0:
		return
	var fitted: int = int(floor(base_size * _start_button.size.x / width))
	_slogan.add_theme_font_size_override(&"font_size", clampi(fitted, 18, 64))
