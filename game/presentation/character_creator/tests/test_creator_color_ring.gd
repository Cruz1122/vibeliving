extends SceneTree
## The current hair color opens a glass ring with every color (options' ring style):
## it selects the chosen color, a segment picks and closes, Escape or a click outside
## closes without changing. It is the only color button, and the caption beside it
## ("Toca para ver los colores") opens the ring too.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_color_ring.gd

const CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var creator: Control = CREATOR.instantiate()
	root.add_child(creator)
	creator.size = Vector2(1600, 900)
	await process_frame
	creator.set_step(1, false)
	creator.select_hair_color(2)
	await process_frame

	var ring: Container = creator.get_color_ring()
	var options: Array = creator.get_hair_color_options()
	_check(ring != null and not creator.is_color_ring_open(), "the ring starts closed")
	_check(ring.get_buttons().size() == options.size(), "one segment per hair color")

	_check(creator.find_child("ColorPrev", true, false) == null and creator.find_child("ColorNext", true, false) == null,
		"no step arrows beside the color: the one button opens them all")

	creator.get_node("%ColorCurrent").pressed.emit()
	await process_frame
	await process_frame
	_check(creator.is_color_ring_open(), "the current color opens the ring")
	_check(ring.get_buttons()[2].has_focus(), "the ring points at the chosen color")
	_check(ring.get_caption() == String(options[2]["name"]), "the middle names it: %s" % ring.get_caption())
	var rect := Rect2(ring.position, ring.size).grow(ring.get_pop_reach())
	_check(Rect2(Vector2.ZERO, creator.size).encloses(rect), "the ring fits on screen: %s" % rect)
	_check(absf(rect.get_center().x - creator.size.x * 0.5) < 1.0, "the ring opens in the middle: %s" % rect)
	var back: Control = creator.get_node("%BackButton")
	var back_rect := Rect2(back.get_global_position() - creator.get_global_position(), back.size)
	_check(not rect.intersects(back_rect), "the ring clears the back button: %s vs %s" % [rect, back_rect])
	var ball: Control = creator.find_child("ColorBall", true, false)
	_check(ball != null and ball.visible, "the current color flies to the ring's middle")

	ring.get_buttons()[5].pressed.emit()
	_check(creator.get_hair_color_index() == 5 and not creator.is_color_ring_open(), "a segment picks its color and closes")
	_check(creator.get_look().get("hair_color") == options[5]["color"], "the look takes the picked color")

	creator.open_color_ring()
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	creator._unhandled_input(cancel)
	_check(not creator.is_color_ring_open() and creator.get_step() == 1, "Escape closes the ring and stays on the hair step")
	_check(creator.get_hair_color_index() == 5, "closing keeps the color")

	creator.open_color_ring()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	creator.get_node("ColorRingLayer").gui_input.emit(click)
	_check(not creator.is_color_ring_open(), "a click outside closes the ring")

	creator.get_color_hint().gui_input.emit(click)
	_check(creator.is_color_ring_open(), "clicking the caption opens the ring too")
	creator.close_color_ring()

	creator.set_reduce_motion(true)
	_check(ring.reduce_motion, "reduce motion reaches the ring")

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_color_ring")
	quit(0)
