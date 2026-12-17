extends SceneTree
## In the creator the mouse and the keys share one selection, as in the menus:
## hovering a button takes the focus, and moving on with the keys leaves the
## hovered button unlit (both used to glow at once). Hovering the current hair
## colour swells its dot and sends a ripple out, so the hover is felt.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_hover_focus.gd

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
	await process_frame
	creator.set_step(1, false)
	await process_frame
	var hair_prev := creator.get_node("%HairPrev") as Button
	var hair_next := creator.get_node("%HairNext") as Button
	var color := creator.get_node("%ColorCurrent") as Button
	var start := creator.get_node("%StartButton") as Button

	hair_next.mouse_entered.emit()
	_check(hair_next.has_focus(), "hovering an arrow selects it")
	var lit := hair_next.get_theme_stylebox(&"normal")
	_check(lit is StyleBoxFlat, "the selected arrow shows its fill")
	hair_prev.grab_focus()
	_check(hair_next.get_theme_stylebox(&"normal") is StyleBoxEmpty
		and hair_next.get_theme_stylebox(&"hover") is StyleBoxEmpty,
		"moving on with the keys leaves the hovered arrow unlit")

	start.mouse_entered.emit()
	_check(start.has_focus(), "hovering a glass button selects it")
	var motion := start.get_node(^"Motion")
	_check(motion != null and motion.is_hot(), "the hovered glass button lifts")
	color.grab_focus()
	_check(not motion.is_hot(), "moving on with the keys lowers the glass button left under the mouse")
	_check(not (start.get_shape().selected as bool), "and it stops glowing")

	start.grab_focus()
	await create_timer(0.4).timeout
	_check(is_zero_approx(color.get_swatch_grow()), "the colour dot rests while unselected")
	color.mouse_entered.emit()
	await create_timer(0.4).timeout
	_check(color.get_swatch_grow() > 0.9, "hovering the colour swells its dot: %.2f" % color.get_swatch_grow())
	start.grab_focus()
	await create_timer(0.4).timeout
	_check(color.get_swatch_grow() < 0.1, "leaving it settles the dot back: %.2f" % color.get_swatch_grow())

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_hover_focus")
	quit(0)
