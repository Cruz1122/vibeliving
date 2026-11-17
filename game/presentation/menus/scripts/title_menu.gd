extends Control
## Title screen (GCD mockup): logo, green "Haz click para comenzar" button and the
## slogan. Emits intents only; R1 decides what "start" does.
## Public API: game/presentation/menus/README.md.

## The player wants to start: start button, a click anywhere, or ui_accept / ui_confirm.
signal start_requested()

## Turns off the start button pulse.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready() and reduce_motion:
			_start_button.scale = Vector2.ONE
## Seconds per pulse of the start button. # PROVISIONAL (R5: title animation)
@export var pulse_period: float = 1.8
## Extra scale at the top of the pulse. # PROVISIONAL (R5: title animation)
@export var pulse_amount: float = 0.035

var _time: float = 0.0

@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_start_button.pressed.connect(_request_start)
	_start_button.resized.connect(_center_pivot)
	_center_pivot()
	_start_button.grab_focus.call_deferred()


func _process(delta: float) -> void:
	if reduce_motion or pulse_period <= 0.0:
		return
	_time = fmod(_time + delta, pulse_period)
	var s: float = 1.0 + pulse_amount * (0.5 + 0.5 * sin(_time / pulse_period * TAU))
	_start_button.scale = Vector2(s, s)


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


func _center_pivot() -> void:
	_start_button.pivot_offset = _start_button.size * 0.5
