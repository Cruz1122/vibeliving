extends SceneTree
## Regression test for FpsController interaction raycast resolution, per-target reach,
## and tracked ray exceptions (T-119 / A04-003, A04-015, A01-017, A04-007, A04-012).
## Run: godot --headless --path . -s res://game/app/player/tests/test_interaction_ray.gd

const PLAYER_SCENE: PackedScene = preload("res://game/app/player/fps_controller.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_documented_defaults()
	await _test_static_box_in_front_of_interactable()
	await _test_disabled_interactable_in_front()
	await _test_recast_bound_of_three()
	await _test_per_target_reach()
	await _test_clear_interaction_exceptions()
	await _test_sit_preserves_interaction_distance()

	if _failures == 0:
		print("[test_interaction_ray] PASS: re-casts, per-target reach, and exception tracking work.")
	quit(0 if _failures == 0 else 1)


func _make_stage() -> Dictionary:
	var stage := Node3D.new()
	root.add_child(stage)
	var floor_body := _make_static_box("Floor", Vector3(0.0, -0.5, 0.0), Vector3(30.0, 1.0, 30.0))
	stage.add_child(floor_body)
	var player := PLAYER_SCENE.instantiate() as FpsController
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


func _make_interactable(
	node_name: String,
	pos: Vector3,
	id: StringName,
	kind: StringName = &"default",
	size: Vector3 = Vector3(0.6, 0.6, 0.6),
) -> WorldInteractable:
	var target := WorldInteractable.new()
	target.name = node_name
	target.position = pos
	target.interactable_id = id
	target.interaction_kind = kind
	target.prompt_text = String(id)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	target.add_child(shape)
	return target


func _test_documented_defaults() -> void:
	var env := _make_stage()
	var player: FpsController = env["player"]
	await physics_frame
	_check(is_equal_approx(player.mouse_sensitivity, 0.001), "default mouse_sensitivity matches contract (0.001)")
	_check(is_equal_approx(player.move_speed, 4.5), "default move_speed matches contract (4.5)")
	_check(is_equal_approx(player.run_speed, 7.0), "default run_speed matches contract (7.0)")
	_check(is_equal_approx(player.jump_speed, 3.7), "default jump_speed matches contract (3.7)")
	_check(is_equal_approx(player.interaction_distance, 2.5), "default interaction_distance matches contract (2.5)")
	env["stage"].free()
	await physics_frame


func _test_static_box_in_front_of_interactable() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	stage.add_child(_make_static_box("Blocker", Vector3(0.0, 1.6, -1.0), Vector3(0.6, 0.6, 0.2)))
	var target := _make_interactable("Target", Vector3(0.0, 1.6, -1.8), &"behind_box")
	stage.add_child(target)
	await physics_frame
	await physics_frame
	var focused := player.get_focused_interactable()
	_check(focused == target, "static box in front of an interactable still focuses the interactable")
	stage.free()
	await physics_frame


func _test_disabled_interactable_in_front() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var disabled := _make_interactable("Disabled", Vector3(0.0, 1.6, -1.0), &"disabled_front", &"default", Vector3(0.6, 0.6, 0.2))
	disabled.interaction_enabled = false
	stage.add_child(disabled)
	var target := _make_interactable("Enabled", Vector3(0.0, 1.6, -1.8), &"enabled_back")
	stage.add_child(target)
	await physics_frame
	await physics_frame
	var focused := player.get_focused_interactable()
	_check(focused == target, "disabled interactable in front focuses the enabled interactable behind it")
	stage.free()
	await physics_frame


func _test_recast_bound_of_three() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	stage.add_child(_make_static_box("Block1", Vector3(0.0, 1.6, -0.7), Vector3(0.6, 0.6, 0.1)))
	stage.add_child(_make_static_box("Block2", Vector3(0.0, 1.6, -1.0), Vector3(0.6, 0.6, 0.1)))
	var disabled := _make_interactable("Block3", Vector3(0.0, 1.6, -1.3), &"disabled_three", &"default", Vector3(0.6, 0.6, 0.1))
	disabled.interaction_enabled = false
	stage.add_child(disabled)
	var target := _make_interactable("Target", Vector3(0.0, 1.6, -2.0), &"after_three")
	stage.add_child(target)
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == target, "three non-interactable/disabled blockers still reach the target")

	# Adding a fourth blocker exceeds N=3 re-casts.
	stage.add_child(_make_static_box("Block4", Vector3(0.0, 1.6, -1.6), Vector3(0.6, 0.6, 0.1)))
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == null, "a fourth blocker stops at the N=3 re-cast bound")
	stage.free()
	await physics_frame


func _test_per_target_reach() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var ray: RayCast3D = player.get_node(^"Head/Camera3D/InteractionRay")

	# Meeting table at 7.0 m (-Z) with interaction_max_distance = 8.0 m -> reachable.
	var table := _make_interactable("MeetingTable", Vector3(0.0, 1.6, -7.2), &"daily_table", &"meeting", Vector3(0.8, 0.8, 0.4))
	table.set_meta(&"interaction_max_distance", 8.0)
	stage.add_child(table)

	# Door at 7.0 m (+X) without interaction_max_distance -> NOT reachable.
	var door := _make_interactable("Door", Vector3(7.2, 1.6, 0.0), &"door", &"portal", Vector3(0.4, 1.2, 0.8))
	stage.add_child(door)

	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == table, "table with interaction_max_distance meta is reachable at 7 m")
	_check(
		ray.target_position.is_equal_approx(Vector3.FORWARD * player.interaction_distance),
		"ray target_position stays at interaction_distance after extended probe"
	)

	player.rotation.y = -PI * 0.5
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == null, "door at 7 m without extended reach meta is not focused")
	stage.free()
	await physics_frame


func _test_clear_interaction_exceptions() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]

	var front := _make_interactable("Front", Vector3(0.0, 1.6, -1.2), &"front_target", &"default", Vector3(0.6, 0.6, 0.2))
	var back := _make_interactable("Back", Vector3(0.0, 1.6, -2.0), &"back_target", &"default", Vector3(0.6, 0.6, 0.2))
	var disposable := _make_static_box("Disposable", Vector3(5.0, 1.6, 0.0), Vector3(0.4, 0.4, 0.4))
	stage.add_child(front)
	stage.add_child(back)
	stage.add_child(disposable)

	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == front, "front interactable is focused before ignoring")

	player.ignore_interaction(front, true)
	player.ignore_interaction(disposable, true)
	disposable.free()
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == back, "ignored front interactable is skipped to focus the back target")

	_check(player.has_method(&"clear_interaction_exceptions"), "controller exposes clear_interaction_exceptions()")
	if player.has_method(&"clear_interaction_exceptions"):
		player.call(&"clear_interaction_exceptions")
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == front, "clear_interaction_exceptions() restores hits on previously ignored colliders")
	if player.has_method(&"get_interaction_exception_count"):
		_check(int(player.call(&"get_interaction_exception_count")) == 0, "clear_interaction_exceptions() empties the tracked set")
	stage.free()
	await physics_frame


func _test_sit_preserves_interaction_distance() -> void:
	var env := _make_stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	await physics_frame
	var before := player.interaction_distance
	player.sit_at(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)))
	_check(is_equal_approx(player.interaction_distance, before), "sit_at does not globally inflate interaction_distance")
	player.stand_up()
	_check(is_equal_approx(player.interaction_distance, before), "stand_up preserves interaction_distance")
	stage.free()
	await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL ", message)
