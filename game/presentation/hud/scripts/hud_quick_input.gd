extends Node
## Reads the wheel and the keys 1 to 4 for the quick access (CTL-005, OQ-45).
## PROVISIONAL (R1: input actions). project.godot has no action for this yet, so the raw
## events live in this one node. Replace it once the actions exist, or turn it off with
## Hud.set_quick_access_input_enabled(false) and send the selection from outside.

## Slot index (0 = first) asked for with a number key.
signal index_requested(index: int)
## -1 = previous slot, 1 = next slot (wheel).
signal step_requested(step: int)

const FIRST_KEY: Key = KEY_1
const SLOT_KEYS: int = 4

## The wheel goes from the last slot to the first. # PROVISIONAL (R5: wheel wrap)
@export var wheel_wraps: bool = true
@export var enabled: bool = true


func _unhandled_input(event: InputEvent) -> void:
	var surface := get_parent() as CanvasItem
	if not enabled or surface == null or not surface.is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		_read_key(event)
	elif event is InputEventMouseButton:
		_read_wheel(event)


func _read_key(event: InputEventKey) -> void:
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	# Physical key, so the slots stay on the number row in every keyboard layout.
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var index: int = key - FIRST_KEY
	if index < 0 or index >= SLOT_KEYS:
		return
	get_viewport().set_input_as_handled()
	index_requested.emit(index)


func _read_wheel(event: InputEventMouseButton) -> void:
	var step: int = 0
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step = 1
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
		step = -1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	step_requested.emit(step)
