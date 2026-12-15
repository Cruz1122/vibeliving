extends SceneTree
## Movement feel (T-423 / A04-010): a jump that clears a 0.6-0.8 m apex, 0.1 s of
## coyote time and jump buffer, and air movement that keeps the takeoff speed with
## reduced control.
## Run: godot --headless --path . -s res://game/app/player/tests/test_jump_feel.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"
const TICK := 1.0 / 60.0

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_timers()
	await _test_apex_and_air_movement()
	if _failures.is_empty():
		print("[test_jump_feel] PASS: jump apex, coyote time, buffer and air control.")
		quit(0)
		return
	for failure in _failures:
		print("[test_jump_feel] FAIL: %s" % failure)
	quit(1)


func _make_player() -> FpsController:
	var stage := Node3D.new()
	root.add_child(stage)
	var floor_body := StaticBody3D.new()
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.add_child(shape)
	stage.add_child(floor_body)
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FpsController
	stage.add_child(player)
	return player


func _test_timers() -> void:
	var player := FpsController.new()
	_check(is_equal_approx(FpsController.COYOTE_SECONDS, 0.1), "coyote time is 0.1 s")
	_check(is_equal_approx(FpsController.JUMP_BUFFER_SECONDS, 0.1), "jump buffer is 0.1 s")
	_check(is_equal_approx(player.jump_speed, 3.7), "the contract jump speed is 3.7 m/s")

	_check(player._consume_jump(TICK, true, true), "pressing jump on the ground jumps")
	_check(not player._consume_jump(TICK, true, false), "no press, no jump")

	# Left the floor 0.08 s ago: still a jump. 0.12 s ago: too late.
	player.free()
	player = FpsController.new()
	player._consume_jump(TICK, true, false)
	for index in 4:
		player._consume_jump(0.02, false, false)
	_check(player._consume_jump(0.0, false, true), "a press 0.08 s after leaving the floor jumps (coyote)")
	_check(not player._consume_jump(TICK, false, true), "the coyote jump cannot be repeated in the air")
	player.free()
	player = FpsController.new()
	player._consume_jump(TICK, true, false)
	for index in 6:
		player._consume_jump(0.02, false, false)
	_check(not player._consume_jump(0.0, false, true), "a press 0.12 s after leaving the floor does not jump")

	# Pressed 0.08 s before landing: the jump fires on landing. 0.12 s before: it does not.
	player.free()
	player = FpsController.new()
	player._consume_jump(0.0, false, true)
	for index in 3:
		player._consume_jump(0.02, false, false)
	_check(player._consume_jump(0.02, true, false), "a press 0.08 s before landing jumps on landing (buffer)")
	player.free()
	player = FpsController.new()
	player._consume_jump(0.0, false, true)
	for index in 6:
		player._consume_jump(0.02, false, false)
	_check(not player._consume_jump(0.0, true, false), "a press 0.12 s before landing is forgotten")
	player.free()


## The real physics loop drives the player: move_and_slide integrates with the engine's own
## tick, and a press made right after `physics_frame` is "just pressed" for that tick.
func _ticks(count: int = 1) -> void:
	for index in count:
		await physics_frame


func _horizontal_speed(player: FpsController) -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _land(player: FpsController) -> void:
	for index in 150:
		if player.is_on_floor():
			return
		await physics_frame


func _test_apex_and_air_movement() -> void:
	var player := _make_player()
	await _ticks(10)
	_check(player.is_on_floor(), "the test player stands on the floor")

	var start_y := player.global_position.y
	Input.action_press(&"jump")
	await _ticks()
	Input.action_release(&"jump")
	var apex := 0.0
	for index in 90:
		await _ticks()
		apex = maxf(apex, player.global_position.y - start_y)
	_check(apex >= 0.6 and apex <= 0.8, "a standing jump peaks between 0.6 and 0.8 m (%.3f)" % apex)
	await _land(player)
	_check(player.is_on_floor(), "the player lands again")

	# Takeoff speed is kept: releasing run in the air does not slow the jump down.
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _ticks(40)
	var ground_speed := _horizontal_speed(player)
	_check(ground_speed > player.run_speed - 0.1, "running on the ground reaches run speed (%.2f)" % ground_speed)
	Input.action_press(&"jump")
	await _ticks()
	Input.action_release(&"jump")
	for index in 5:
		if player.velocity.y > 0.0:
			break
		await _ticks()
	_check(player.velocity.y > 0.0, "the jump started while run was held")
	Input.action_release(&"run")
	await _ticks(8)
	_check(not player.is_on_floor() and _horizontal_speed(player) > player.run_speed - 0.5,
		"the run speed chosen at takeoff is kept in the air (%.2f)" % _horizontal_speed(player))

	# Air control is reduced: reversing the stick does not turn the jump around at once.
	Input.action_release(&"move_forward")
	Input.action_press(&"move_backward")
	await _ticks(4)
	_check(player.velocity.z < -3.0, "reversing in the air only bends the path (vz %.2f)" % player.velocity.z)
	Input.action_release(&"move_backward")
	await _land(player)
	_check(player.is_on_floor(), "the player lands after the air test")

	# Walking off a ledge keeps the walking speed even if run is pressed afterwards.
	Input.action_press(&"move_forward")
	await _ticks(20)
	player.global_position += Vector3.UP * 3.0
	await _ticks(2)
	Input.action_press(&"run")
	await _ticks(4)
	_check(not player.is_on_floor() and _horizontal_speed(player) < player.move_speed + 0.2,
		"pressing run after leaving a ledge does not speed the player up (%.2f)" % _horizontal_speed(player))
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	player.get_parent().free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
