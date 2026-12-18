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

	# The colour ring: passing over a colour wears it, and leaving the ring keeps it.
	creator.select_hair_color(0)
	creator.open_color_ring()
	var colors: Array = creator.get_color_ring().get_buttons()
	await process_frame
	colors[5].mouse_entered.emit()
	_check(creator.get_hair_color_index() == 0, "while the ring opens, a colour under a still mouse changes nothing")
	await create_timer(1.2).timeout
	colors[3].mouse_entered.emit()
	_check(creator.get_hair_color_index() == 3 and creator.is_color_ring_open(), "hovering a colour wears it and the ring stays open")
	colors[4].grab_focus()
	_check(creator.get_hair_color_index() == 4, "reaching a colour with the keys wears it too")
	creator.close_color_ring()
	_check(creator.get_hair_color_index() == 4, "leaving the ring without a click keeps the last colour")
	await create_timer(0.6).timeout

	# The skin tones work the same way.
	creator.set_step(0, false)
	await process_frame
	creator.select_skin(1)
	creator.open_skin_list()
	var tones: Array = creator.get_skin_options()
	tones[4].focus_entered.emit()
	_check(creator.get_skin_tone() == 1, "while the tones come in nothing changes")
	await create_timer(1.2).timeout
	tones[2].mouse_entered.emit()
	_check(creator.get_skin_tone() == 3 and creator.is_skin_list_open(), "hovering a tone wears it and the list stays open")
	tones[3].grab_focus()
	_check(creator.get_skin_tone() == 4, "reaching a tone with the keys wears it too")
	creator.close_skin_list(false)
	_check(creator.get_skin_tone() == 4, "leaving the list without a click keeps the last tone")

	# The sex starts the look over, so only a click picks it.
	creator.set_step(0, false)
	await process_frame
	var sex: String = creator.get_look()["sex"]
	(creator.get_node("%FemaleButton" if sex == "male" else "%MaleButton") as Button).mouse_entered.emit()
	_check(creator.get_look()["sex"] == sex, "hovering the other sex does not change the character")

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_hover_focus")
	quit(0)
