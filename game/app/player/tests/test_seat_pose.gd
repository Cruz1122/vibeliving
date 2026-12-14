extends SceneTree
## Regression test for seated swivel look turns and collision-safe stand_up / wake_up
## placement (T-149 / A04-016, A04-017).
## Run: godot --headless --path . -s res://game/app/player/tests/test_seat_pose.gd

const PLAYER_SCENE: PackedScene = preload("res://game/app/player/fps_controller.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_swivel_follows_look_and_turn_while_seated()
	await _test_stand_up_places_player_in_front_of_seat()
	await _test_stand_up_avoids_furniture_at_sit_and_stand_poses()
	await _test_wake_up_avoids_furniture_and_bed()

	if _failures == 0:
		print("[test_seat_pose] PASS: swivel follows turns and stand_up/wake_up land clear.")
	quit(0 if _failures == 0 else 1)


func _make_stage() -> Dictionary:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(_make_static_box("Floor", Vector3(0.0, -0.5, 0.0), Vector3(30.0, 1.0, 30.0)))
	var player := PLAYER_SCENE.instantiate() as FpsController
	player.input_enabled = false
	stage.add_child(player)
	return {"stage": stage, "player": player}


func _make_static_box(node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _is_clear(player: FpsController) -> bool:
	var probe := player.global_transform.translated(Vector3.UP * 0.05)
	return not player.test_move(probe, Vector3.ZERO, null, player.safe_margin, true)


func _test_swivel_follows_look_and_turn_while_seated() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var chair := Node3D.new()
	var swivel := Node3D.new()
	chair.add_child(swivel)
	stage.add_child(chair)
	await physics_frame

	player.sit_at(Transform3D(Basis.IDENTITY, Vector3.ZERO), 1.15, swivel, chair)
	var body_before := player.rotation.y
	var swivel_before := swivel.rotation.y

	# Tweened turn_to_world toward +X (-90 deg yaw).
	player.turn_to_world(Vector3(3.0, 1.15, 0.0), 0.12)
	await create_timer(0.22).timeout
	var body_delta := angle_difference(body_before, player.rotation.y)
	var swivel_delta := angle_difference(swivel_before, swivel.rotation.y)
	_check(absf(body_delta) > 1.0, "turn_to_world rotates the seated body toward the target")
	_check(
		absf(angle_difference(body_delta, swivel_delta)) < 0.05,
		"swivel yaw follows turn_to_world while seated (body=%.2f, swivel=%.2f)" % [body_delta, swivel_delta]
	)

	# Immediate look_at_world toward -X (+90 deg yaw from origin).
	body_before = player.rotation.y
	swivel_before = swivel.rotation.y
	player.look_at_world(Vector3(-3.0, 1.15, 0.0))
	body_delta = angle_difference(body_before, player.rotation.y)
	swivel_delta = angle_difference(swivel_before, swivel.rotation.y)
	_check(
		absf(angle_difference(body_delta, swivel_delta)) < 0.05,
		"swivel yaw follows look_at_world while seated (body=%.2f, swivel=%.2f)" % [body_delta, swivel_delta]
	)

	# After standing up, turning no longer rotates the chair swivel, and stand_up emitted the stand cue intent.
	var stand_events: Array[Array] = []
	player.interaction_triggered.connect(func(id: StringName, kind: StringName, target: Node) -> void:
		stand_events.append([id, kind, target])
	)
	player.stand_up()
	_check(
		stand_events.size() == 1 and stand_events[0][0] == &"stand" and stand_events[0][1] == &"stand" and stand_events[0][2] == chair,
		"stand_up emits interaction_triggered(&\"stand\", &\"stand\", chair) once (got %s)" % [stand_events]
	)
	player.stand_up()
	_check(stand_events.size() == 1, "calling stand_up while already standing does not emit again")
	var swivel_after_stand := swivel.rotation.y
	player.look_at_world(Vector3(0.0, 1.6, 3.0))
	_check(
		is_equal_approx(swivel.rotation.y, swivel_after_stand),
		"standing up disconnects the swivel from subsequent look_at_world calls"
	)

	stage.free()
	await physics_frame


func _test_stand_up_places_player_in_front_of_seat() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	player.global_position = Vector3(0.0, 0.0, 2.4)
	await physics_frame

	# Seat at origin facing -Z.
	var seat_pose := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	player.sit_at(seat_pose)
	await physics_frame

	player.stand_up()
	await physics_frame
	_check(
		player.global_position.distance_to(Vector3(0.0, 0.0, -0.65)) < 0.5,
		"stand_up places the player in front of the seat instead of teleporting back 2.4 m (got %s)" % [player.global_position]
	)
	_check(_is_clear(player), "stand_up spot in front of the seat is collision-free")
	stage.free()
	await physics_frame


func _test_stand_up_avoids_furniture_at_sit_and_stand_poses() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var start_pos := Vector3(0.0, 0.0, 1.6)
	player.global_position = start_pos
	await physics_frame

	var seat_pose := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	player.sit_at(seat_pose)
	# Place furniture at the seat, directly in front of the seat, AND at the old stand pose.
	stage.add_child(_make_static_box("SeatChair", Vector3(0.0, 0.45, 0.0), Vector3(0.55, 0.9, 0.55)))
	stage.add_child(_make_static_box("FrontDesk", Vector3(0.0, 0.45, -0.85), Vector3(1.2, 0.9, 0.8)))
	stage.add_child(_make_static_box("PlacedAtStand", Vector3(start_pos.x, 0.6, start_pos.z), Vector3(1.0, 1.2, 1.0)))
	await physics_frame
	await physics_frame

	player.stand_up()
	_check(
		_is_clear(player),
		"stand_up immediately lands clear of furniture at the sit pose, front desk, and old stand pose (landed at %s)" % [player.global_position]
	)
	await physics_frame
	_check(
		_is_clear(player),
		"stand_up remains clear after a physics step (landed at %s)" % [player.global_position]
	)
	stage.free()
	await physics_frame


func _test_wake_up_avoids_furniture_and_bed() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var start_pos := Vector3(1.3, 0.0, 0.0)
	player.global_position = start_pos
	await physics_frame

	# Bed body at origin (1.0 wide along X, 2.0 long along Z), pillow near +Z facing -Z.
	stage.add_child(_make_static_box("BedBody", Vector3(0.0, 0.35, 0.0), Vector3(1.0, 0.7, 2.0)))
	var sleep_pose := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 0.6))
	player.lie_on_bed(sleep_pose, 0.14)
	# Block the original stand_pose after lying down, and put a room wall on the -X side of the bed.
	stage.add_child(_make_static_box("BlockedStand", Vector3(start_pos.x, 0.6, start_pos.z), Vector3(1.0, 1.2, 1.0)))
	stage.add_child(_make_static_box("LeftWall", Vector3(-0.7, 1.5, 0.0), Vector3(0.2, 3.0, 4.0)))
	await physics_frame
	await physics_frame

	player.wake_up()
	_check(
		_is_clear(player),
		"wake_up immediately lands clear of both the bed and blocking furniture (landed at %s)" % [player.global_position]
	)
	_check(player.global_position.x > -0.6, "wake_up does not cross through the bedroom wall (x=%.2f)" % player.global_position.x)
	await physics_frame
	_check(
		_is_clear(player),
		"wake_up remains clear after a physics step (landed at %s)" % [player.global_position]
	)
	_check(absf(player.global_position.y) < 0.05, "wake_up lands on the floor height, not on top of the pillow")
	stage.free()
	await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL ", message)
