extends SceneTree
## First-person motion is interpolated between physics ticks without lagging the
## look, and every teleport resets it so no frame smears from the old position
## (T-321 / A33-009, A04-009).
## Run: godot --headless --path . -s res://game/app/player/tests/test_physics_interpolation_resets.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"
const VIEWMODEL_PATH := "res://game/world/first_person/viewmodel.tscn"
const FAR := Vector3(40.0, 0.0, -25.0)

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)),
		"physics interpolation is enabled in the project")
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FpsController
	root.add_child(player)
	await process_frame
	player.set_process(false)
	player.set_physics_process(false)
	_check(player.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"the player chain opts out of engine interpolation so look stays zero-latency")

	_test_interpolates_between_ticks(player)
	_test_teleports_do_not_smear(player)
	_test_stepping_does_not_double_count(player)
	await _test_viewmodel_follows_the_camera(player)

	player.free()
	if _failures.is_empty():
		print("[test_physics_interpolation_resets] PASS: view motion is interpolated and teleports reset it.")
		quit(0)
		return
	for failure in _failures:
		print("[test_physics_interpolation_resets] FAIL: %s" % failure)
	quit(1)


func _eye(player: FpsController) -> Vector3:
	return player.get_node("Head/Camera3D").global_position


func _body_eye(player: FpsController) -> Vector3:
	return player.global_position + Vector3.UP * player._head.position.y


func _test_interpolates_between_ticks(player: FpsController) -> void:
	player.reset_pose(Transform3D.IDENTITY)
	player._tick_from = Vector3.ZERO
	player.global_position = Vector3(1.0, 0.0, 0.0)
	player._tick_to = player.global_position
	var rest_y: float = player._head.position.y
	player._apply_view_smoothing(0.0)
	_check(is_equal_approx(_eye(player).x, 0.0), "fraction 0 shows the start of the tick (%.3f)" % _eye(player).x)
	player._apply_view_smoothing(0.5)
	_check(is_equal_approx(_eye(player).x, 0.5), "fraction 0.5 shows the middle (%.3f)" % _eye(player).x)
	player._apply_view_smoothing(1.0)
	_check(is_equal_approx(_eye(player).x, 1.0), "fraction 1 shows the end of the tick")
	_check(is_equal_approx(player._head.position.y - player._view_offset.y, rest_y),
		"the offset never leaks into the logical eye height")

	# A turn between ticks reaches the view at once: only the position is delayed.
	player._tick_from = Vector3.ZERO
	player._apply_view_smoothing(0.5)
	player.rotate_y(0.7)
	_check(is_equal_approx(player.get_node("Head/Camera3D").global_rotation.y, player.global_rotation.y),
		"yaw is never interpolated")
	player.rotation = Vector3.ZERO


func _test_teleports_do_not_smear(player: FpsController) -> void:
	var pose := Transform3D(Basis.IDENTITY, FAR)
	player.reset_pose(Transform3D.IDENTITY)
	player._tick_from = Vector3.ZERO
	player._tick_to = Vector3.ZERO
	player.reset_pose(pose)
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "reset_pose starts at the new spot")

	# Callers that place the camera by hand snap first: no offset stays on the head.
	player._tick_from = player.global_position - Vector3(0.1, 0.0, 0.0)
	player._tick_to = player.global_position
	player._apply_view_smoothing(0.0)
	_check(player._view_offset.length() > 0.05, "the head carries an offset between ticks")
	player.snap_view_smoothing()
	_check(player._view_offset == Vector3.ZERO and _eye(player).distance_to(_body_eye(player)) < 0.001,
		"snap_view_smoothing clears the offset and the tick record")

	player.sit_at(Transform3D(Basis.IDENTITY, Vector3(-8.0, 0.0, 3.0)))
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "sit_at does not smear")
	player.stand_up()
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "stand_up does not smear")

	# Moves made outside the physics tick (a session teleport, the bed tween) snap too.
	player._tick_from = player.global_position
	player._tick_to = player.global_position
	player.global_position = FAR + Vector3(5.0, 0.0, 5.0)
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "an external teleport does not smear")

	player.lie_on_bed(Transform3D(Basis.IDENTITY, Vector3(2.0, 0.0, 2.0)))
	player.global_position = Vector3(2.0, 0.0, 2.0)
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "lying down does not smear")
	player.wake_up()
	player._apply_view_smoothing(0.3)
	_check(_eye(player).distance_to(_body_eye(player)) < 0.001, "wake_up does not smear")


func _test_stepping_does_not_double_count(player: FpsController) -> void:
	player.reset_pose(Transform3D.IDENTITY)
	player._tick_from = Vector3.ZERO
	player.global_position = Vector3(0.0, 0.3, 0.0)
	player._tick_to = player.global_position
	player._note_step_tick(true)
	player._apply_view_smoothing(0.0)
	_check(is_zero_approx(player._view_offset.y),
		"a stair step is left to the step-camera easing (%.3f)" % player._view_offset.y)


func _test_viewmodel_follows_the_camera(player: FpsController) -> void:
	var viewmodel := (load(VIEWMODEL_PATH) as PackedScene).instantiate()
	player.get_node("Head/Camera3D").add_child(viewmodel)
	await process_frame
	var rig := viewmodel.get_node("Rig") as Node3D
	_check(rig.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"the viewmodel rig follows the already smooth camera, not the engine interpolation")
	viewmodel.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
