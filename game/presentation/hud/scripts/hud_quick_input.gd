extends Node
## Reads the quick access actions: 1-5 select a slot, quick_prev/quick_next (L1/R1)
## step, and quick_wheel_up/down scroll. CTL-005, OQ-45.

## Slot index (0 = first) asked for with a number key.
signal index_requested(index: int)
## -1 = previous slot, 1 = next slot (wheel or L1/R1).
signal step_requested(step: int)

const QUICK_ACTIONS: Array[StringName] = [&"quick_1", &"quick_2", &"quick_3", &"quick_4", &"quick_5"]
const SLOT_KEYS: int = 5

## The wheel goes from the last slot to the first. # PROVISIONAL (R5: wheel wrap)
@export var wheel_wraps: bool = true
@export var enabled: bool = true


func _unhandled_input(event: InputEvent) -> void:
	var surface := get_parent() as CanvasItem
	if not enabled or surface == null or not surface.is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"quick_next") or event.is_action_pressed(&"quick_wheel_down"):
		_step(1)
		return
	if event.is_action_pressed(&"quick_prev") or event.is_action_pressed(&"quick_wheel_up"):
		_step(-1)
		return
	if event is InputEventKey:
		_read_key(event)


func _read_key(event: InputEventKey) -> void:
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	for i in SLOT_KEYS:
		if event.is_action_pressed(QUICK_ACTIONS[i]):
			get_viewport().set_input_as_handled()
			index_requested.emit(i)
			return


func _step(step: int) -> void:
	get_viewport().set_input_as_handled()
	step_requested.emit(step)
