extends SceneTree
## The new-game creator asks before the story starts, as a friendly titled question
## (name, hair and face stay; the wardrobe changes clothes later), then glides its camera to the exit view,
## fades to black and plays the painted title card before it confirms the look.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_start_story.gd

const CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	await _test_question()
	await _test_way_out(false)
	await _test_way_out(true)
	await _test_skip()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_start_story")
	quit(0)


func _make(reduce_motion := false) -> Control:
	var creator: Control = CREATOR.instantiate()
	root.add_child(creator)
	creator.set_reduce_motion(reduce_motion)
	creator.set_confirm_exit(true)
	creator.set_step(1, false)
	await process_frame
	return creator


func _test_question() -> void:
	var creator := await _make()
	var got: Array = []
	creator.look_confirmed.connect(func(look: Dictionary) -> void: got.append(look))
	var panel: Control = creator.get_start_confirm()
	_check(panel != null and not panel.visible, "the start question waits hidden")
	creator.get_node("%StartButton").pressed.emit()
	_check(got.is_empty() and panel.visible, "Empezar asks before the story starts")
	var text := String(panel.get_text())
	_check(text.contains("armario") and text.contains("Ntronix"), "the question points to the wardrobe: %s" % text)
	_check(String((panel.get_node("%CancelButton") as Button).text) == "Seguir editando", "the safe answer keeps editing")
	_check(panel.get_title() == "¿Empezamos con este personaje?" and not text.contains("Empezamos"), "the question is the title, in place of ¿Seguro? (%s)" % panel.get_title())
	var header := panel.get_node("%Header") as Control
	_check(header.custom_minimum_size.x <= 840.0, "the long title fits over the message (%.0f px)" % header.custom_minimum_size.x)
	_check(not panel.is_accept_danger(), "Empezar is a friendly answer, not the danger one")
	panel.get_node("%CancelButton").pressed.emit()
	_check(got.is_empty() and not panel.visible and not creator.is_leaving(), "Seguir editando stays in the creator")
	creator.set_step(0, false)
	creator.next_step()
	_check(not panel.visible and creator.get_step() == 1, "Siguiente on the name step still just moves on")
	creator.free()
	# The exit question keeps its own answer text.
	var other := await _make()
	other.set_step(0, false)
	other.get_node("%BackButton").pressed.emit()
	var exit: Control = other.get_exit_confirm()
	_check(String((exit.get_node("%CancelButton") as Button).text) == "Cancelar", "the exit question still offers Cancelar")
	_check(exit.get_title() == "¿Seguro?" and exit.is_accept_danger(), "the exit question keeps ¿Seguro? and its danger answer")
	other.free()


func _test_way_out(reduce_motion: bool) -> void:
	var creator := await _make(reduce_motion)
	var got: Array = []
	creator.look_confirmed.connect(func(look: Dictionary) -> void: got.append(look))
	var backs := [0]
	creator.back_requested.connect(func() -> void: backs[0] += 1)
	var camera := creator.get_node("%PreviewViewport/Camera") as Camera3D
	var start := camera.global_position
	var target := start + Vector3(0.8, -0.4, -2.0)
	creator.set_exit_view(target, target + Vector3(0, 0, -1))
	creator.get_node("%StartButton").pressed.emit()
	creator.get_start_confirm().get_node("%AcceptButton").pressed.emit()
	_check(creator.is_leaving() and got.is_empty(), "accepting starts the way out, not the story")
	creator.get_node("%BackButton").pressed.emit()
	_check(backs[0] == 0 and not creator.get_exit_confirm().visible, "the creator ignores input on its way out")
	var card_seen := false
	var card_text := ""
	var waited := 0.0
	var halfway := Vector3.INF
	while got.is_empty() and waited < 6.0:
		await create_timer(0.1).timeout
		waited += 0.1
		if halfway == Vector3.INF and waited >= 0.6:
			halfway = camera.global_position
		var card: Control = creator.get_title_card()
		if card != null and is_instance_valid(card):
			card_seen = true
			card_text = String(card.text)
	var label := "reduce motion" if reduce_motion else "full motion"
	_check(got.size() == 1, "%s: the look is confirmed after the way out" % label)
	_check(card_seen and card_text.contains("meses antes"), "%s: the title card plays (%s)" % [label, card_text])
	if reduce_motion:
		_check(halfway.is_equal_approx(start), "reduce motion keeps the camera still")
	else:
		_check(halfway.distance_to(target) < start.distance_to(target) - 0.2, "the camera glides toward the exit view")
		_check(camera.global_position.distance_to(target) < 0.01, "the camera ends at the exit view")
	_check(waited < 5.0, "%s: the way out stays short (%.1f s)" % [label, waited])
	creator.free()


func _test_skip() -> void:
	var creator := await _make()
	var got: Array = []
	creator.look_confirmed.connect(func(look: Dictionary) -> void: got.append(look))
	creator.get_node("%StartButton").pressed.emit()
	creator.get_start_confirm().get_node("%AcceptButton").pressed.emit()
	var waited := 0.0
	while creator.get_title_card() == null and waited < 3.0:
		await create_timer(0.05).timeout
		waited += 0.05
	await create_timer(0.3).timeout
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await process_frame
	await process_frame
	_check(got.size() == 1, "a key skips the title card and starts the story")
	creator.free()
