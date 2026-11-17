extends Control
## Title screen (GCD mockup, with life): a living low-poly bedroom rendered in 3D
## behind the UI, the curved animated "VibeLiving" logo with floating tool tiles,
## the green "Haz click para comenzar" button with a pulse and a shine, and the
## slogan. Emits intents only; R1 decides what "start" does.
## Public API: game/presentation/menus/README.md.

## The player wants to start: start button, a click anywhere, or ui_accept / ui_confirm.
signal start_requested()

## Turns off every movement on the title (3D camera drift, logo wave and shine,
## floating tiles, button pulse and shine, intro animation, mouse parallax).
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

var _time: float = 0.0
var _intro: Tween

@onready var _start_button: Button = %StartButton
@onready var _room: Node3D = %TitleRoom
@onready var _logo: Control = %Logo
@onready var _center: Control = $Center
@onready var _shine: ColorRect = %ButtonShine
@onready var _icons: Array[Node] = $Center/Stack/Icons.get_children()


func _ready() -> void:
	_start_button.pressed.connect(_request_start)
	_start_button.resized.connect(_on_button_resized)
	_on_button_resized()
	_apply_reduce_motion()
	_start_button.grab_focus.call_deferred()
	if not reduce_motion:
		_play_intro()


func _process(delta: float) -> void:
	if reduce_motion:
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
		var mouse: Vector2 = (get_local_mouse_position() - half) / half
		_room.set_parallax(mouse)
		_center.position = _center.position.lerp(-mouse.clamp(Vector2(-1, -1), Vector2(1, 1)) * parallax_pixels, clampf(delta * 3.0, 0.0, 1.0))


## Turns the decorative motion on or off (for R1, from the options intent).
func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled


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
	start_requested.emit()


func _apply_reduce_motion() -> void:
	if reduce_motion and _intro != null:
		_intro.kill()
	_room.reduce_motion = reduce_motion
	_logo.reduce_motion = reduce_motion
	for icon in _icons:
		icon.reduce_motion = reduce_motion
		icon.pop = 1.0
	if reduce_motion:
		_start_button.scale = Vector2.ONE
		_center.position = Vector2.ZERO
		_center.modulate.a = 1.0
		_logo.scale = Vector2.ONE
		(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", -1.0)


func _play_intro() -> void:
	# Logo drops in with a bounce, tiles pop one by one, then the button rises.
	_center.modulate.a = 0.0
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(0.7, 0.7)
	for icon in _icons:
		icon.pop = 0.0
	_intro = create_tween()
	var tween := _intro
	tween.tween_property(_center, "modulate:a", 1.0, 0.35)
	tween.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _icons.size():
		tween.parallel().tween_property(_icons[i], "pop", 1.0, 0.45).set_delay(0.25 + i * 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_button_resized() -> void:
	_start_button.pivot_offset = _start_button.size * 0.5
	(_shine.material as ShaderMaterial).set_shader_parameter(&"rect_size", _start_button.size)
