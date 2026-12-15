extends SceneTree
## Gamepad look scales with the pad sensitivity, runs on frame time, and the
## hold/toggle option turns run and the interact hold into toggles (T-320 /
## A31-011, A31-015).
## Run: godot --headless --path . -s res://game/app/player/tests/test_pad_look.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FpsController
	root.add_child(player)
	await process_frame
	# Only the explicit calls below move the view; no frame of the real loop.
	player.set_process(false)
	player.set_physics_process(false)
	player.set_input_enabled(true)

	_test_sensitivity_scales_the_turn(player)
	_test_response_curve(player)
	_test_frame_delta_independence(player)
	_test_physics_tick_does_not_look(player)
	_test_look_is_gated(player)
	_test_run_toggle(player)
	_test_interact_hold_toggle(player)

	player.free()
	if _failures.is_empty():
		print("[test_pad_look] PASS: pad look scales and the hold/toggle option works.")
		quit(0)
		return
	for failure in _failures:
		print("[test_pad_look] FAIL: %s" % failure)
	quit(1)


func _turn_for(player: FpsController, strength: float, delta: float) -> float:
	player.rotation = Vector3.ZERO
	Input.action_press(&"look_right", strength)
	player._apply_pad_look(delta)
	Input.action_release(&"look_right")
	return absf(player.rotation.y)


func _test_sensitivity_scales_the_turn(player: FpsController) -> void:
	player.set_pad_sensitivity(1.0)
	var base := _turn_for(player, 1.0, 0.1)
	_check(is_equal_approx(base, player.key_look_speed * 0.1),
		"full tilt at sensitivity 1.0 turns key_look_speed * delta (%.4f)" % base)
	player.set_pad_sensitivity(2.0)
	var doubled := _turn_for(player, 1.0, 0.1)
	_check(is_equal_approx(doubled, base * 2.0), "sensitivity 2.0 doubles the turn (%.4f)" % doubled)
	player.set_pad_sensitivity(0.5)
	_check(is_equal_approx(_turn_for(player, 1.0, 0.1), base * 0.5), "sensitivity 0.5 halves the turn")
	player.set_pad_sensitivity(99.0)
	_check(is_equal_approx(player.get_pad_sensitivity(), FpsController.MAX_PAD_SENSITIVITY),
		"an absurd sensitivity is clamped (%.2f)" % player.get_pad_sensitivity())
	player.set_pad_sensitivity(1.0)


func _test_response_curve(player: FpsController) -> void:
	var full := _turn_for(player, 1.0, 0.1)
	var half := _turn_for(player, 0.6, 0.1)
	_check(half > 0.0 and half < full * 0.6,
		"a partial tilt turns less than linearly (%.4f of %.4f)" % [half, full])


func _test_frame_delta_independence(player: FpsController) -> void:
	var once := _turn_for(player, 1.0, 0.1)
	player.rotation = Vector3.ZERO
	Input.action_press(&"look_right", 1.0)
	player._apply_pad_look(0.05)
	player._apply_pad_look(0.05)
	Input.action_release(&"look_right")
	_check(is_equal_approx(absf(player.rotation.y), once),
		"two 0.05 s frames turn the same as one 0.1 s frame")


func _test_physics_tick_does_not_look(player: FpsController) -> void:
	player.rotation = Vector3.ZERO
	Input.action_press(&"look_right", 1.0)
	player._physics_process(0.1)
	Input.action_release(&"look_right")
	_check(is_zero_approx(player.rotation.y), "the physics tick no longer integrates the stick")


func _test_look_is_gated(player: FpsController) -> void:
	player.set_input_enabled(false)
	_check(is_zero_approx(_turn_for(player, 1.0, 0.1)), "disabled input ignores the stick")
	player.set_input_enabled(true)
	player._sleeping = true
	_check(is_zero_approx(_turn_for(player, 1.0, 0.1)), "lying in bed ignores the stick")
	player._sleeping = false


func _action(action: StringName, pressed: bool) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event


func _test_run_toggle(player: FpsController) -> void:
	player.set_hold_toggle(false)
	player._unhandled_input(_action(&"run", true))
	_check(not player._wants_to_run(), "hold mode: a run event without the key held does not run")

	player.set_hold_toggle(true)
	player._unhandled_input(_action(&"run", true))
	_check(player._wants_to_run(), "toggle mode: the first press starts running")
	player._unhandled_input(_action(&"run", false))
	_check(player._wants_to_run(), "toggle mode: releasing the key keeps running")
	player._unhandled_input(_action(&"run", true))
	_check(not player._wants_to_run(), "toggle mode: the second press stops running")

	player._unhandled_input(_action(&"run", true))
	player.set_hold_toggle(false)
	_check(not player._wants_to_run(), "leaving toggle mode clears the latched run")
	player.set_hold_toggle(true)
	player._unhandled_input(_action(&"run", true))
	player.set_input_enabled(false)
	player.set_input_enabled(true)
	_check(not player._wants_to_run(), "disabling input clears the latched run")
	player.set_hold_toggle(false)


func _test_interact_hold_toggle(player: FpsController) -> void:
	var target := WorldInteractable.new()
	target.interactable_id = &"hold_target"
	target.set_meta(&"hold_seconds", 1.0)
	root.add_child(target)
	player._focused = target
	player._focused_id = target.interactable_id
	player._has_focus = true

	player.set_hold_toggle(false)
	player._unhandled_input(_action(&"interact", true))
	_check(player.is_holding(), "hold mode: pressing interact starts the hold")
	player._unhandled_input(_action(&"interact", false))
	_check(not player.is_holding(), "hold mode: releasing interact ends the hold")

	player.set_hold_toggle(true)
	player._unhandled_input(_action(&"interact", true))
	_check(player.is_holding(), "toggle mode: the first press starts the hold")
	player._unhandled_input(_action(&"interact", false))
	_check(player.is_holding(), "toggle mode: releasing the key keeps the hold going")
	player._unhandled_input(_action(&"interact", true))
	_check(not player.is_holding(), "toggle mode: the second press ends the hold")

	player._unhandled_input(_action(&"interact", true))
	var completed: Array[bool] = [false]
	player.hold_completed.connect(func(_id: StringName, _kind: StringName, _target: Node) -> void:
		completed[0] = true)
	player._advance_hold(2.0)
	_check(completed[0] and not player.is_holding(), "toggle mode: the hold still completes by itself")
	player.set_hold_toggle(false)
	player._focused = null
	player._has_focus = false
	target.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
