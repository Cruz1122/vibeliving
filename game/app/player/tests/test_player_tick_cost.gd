extends SceneTree
## The player controller does its per-tick work once and only when needed (T-225 /
## A04-005, A04-008): one ray query per tick, the collider's children scanned once per
## new collider, and the step-up probe only after a wall collision.
## Run: godot --headless --path . -s res://game/app/player/tests/test_player_tick_cost.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_ray_and_collider_cache()
	await _test_replaced_child_is_not_stale()
	await _test_step_up_only_on_walls()
	if _failures.is_empty():
		print("[test_player_tick_cost] PASS: ray, collider scan and step-up work once, on demand.")
		quit(0)
		return
	for failure in _failures:
		print("[test_player_tick_cost] FAIL: %s" % failure)
	quit(1)


func _box(parent: Node, node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


func _stage() -> Dictionary:
	var stage := Node3D.new()
	root.add_child(stage)
	_box(stage, "Floor", Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0))
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FpsController
	stage.add_child(player)
	return {"stage": stage, "player": player}


func _test_ray_and_collider_cache() -> void:
	var env := _stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var ray: RayCast3D = player.get_node("Head/Camera3D/InteractionRay")
	_check(not ray.enabled, "the ray only updates when the controller asks (one query per tick)")

	# A static body with the interactable as a child: finding it means scanning the children.
	var furniture := _box(stage, "Furniture", Vector3(0.0, 1.0, -1.8), Vector3(0.8, 2.0, 0.4))
	var target := WorldInteractable.new()
	target.interactable_id = &"scan_target"
	target.prompt_text = "Usar"
	furniture.add_child(target)
	var focused: Array[int] = [0]
	player.interactable_focused.connect(func(_id: StringName, _kind: StringName, _prompt: String) -> void:
		focused[0] += 1)
	await physics_frame
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == target, "the interactable behind the body is focused")
	var scans: int = player._collider_scans
	for index in 20:
		await physics_frame
	_check(player._collider_scans == scans, "the same collider is not scanned again (%d scans)" % player._collider_scans)
	_check(focused[0] == 1, "focus is announced once")

	target.prompt_text = "Cambiado"
	await physics_frame
	await physics_frame
	_check(focused[0] == 2, "a changed prompt is still announced through the cache")

	target.free()
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == null, "a freed target clears the focus")

	var late := WorldInteractable.new()
	late.interactable_id = &"late_target"
	late.prompt_text = "Tarde"
	furniture.add_child(late)
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == late, "an interactable added to the same body is found")
	stage.free()


## A child removed without being freed and replaced keeps the child count and the old
## node stays valid, so the cache must also check that the target still hangs under the body.
func _test_replaced_child_is_not_stale() -> void:
	var env := _stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	var furniture := _box(stage, "Furniture", Vector3(0.0, 1.0, -1.8), Vector3(0.8, 2.0, 0.4))
	var old_target := WorldInteractable.new()
	old_target.interactable_id = &"old_target"
	old_target.prompt_text = "Viejo"
	furniture.add_child(old_target)
	await physics_frame
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == old_target, "the first target is focused")
	furniture.remove_child(old_target)
	var new_target := WorldInteractable.new()
	new_target.interactable_id = &"new_target"
	new_target.prompt_text = "Nuevo"
	furniture.add_child(new_target)
	await physics_frame
	await physics_frame
	_check(player.get_focused_interactable() == new_target,
		"a replacement child with the same child count replaces the removed target")
	old_target.free()
	stage.free()
	await physics_frame


func _test_step_up_only_on_walls() -> void:
	var env := _stage()
	var stage: Node3D = env["stage"]
	var player: FpsController = env["player"]
	_box(stage, "Step", Vector3(0.0, 0.125, -4.0), Vector3(6.0, 0.25, 1.0))
	await physics_frame
	await physics_frame
	for index in 6:
		await physics_frame
	Input.action_press(&"move_forward")
	var probes_before := int(player._step_up_probes)
	for index in 20:
		await physics_frame
	_check(int(player._step_up_probes) == probes_before and player.global_position.z < -0.5,
		"walking on open floor never probes for a step (%d probes)" % int(player._step_up_probes))
	var top := 0.0
	for index in 90:
		await physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release(&"move_forward")
	_check(int(player._step_up_probes) > probes_before, "the probe runs once a wall blocks the way")
	_check(top > 0.2, "the player still climbs a 0.25 m step (top %.3f)" % top)
	stage.free()

	var wall_env := _stage()
	var wall_stage: Node3D = wall_env["stage"]
	var wall_player: FpsController = wall_env["player"]
	_box(wall_stage, "Wall", Vector3(0.0, 0.3, -4.0), Vector3(6.0, 0.6, 1.0))
	for index in 8:
		await physics_frame
	Input.action_press(&"move_forward")
	for index in 110:
		await physics_frame
	Input.action_release(&"move_forward")
	_check(wall_player.global_position.y < 0.05, "a 0.6 m wall still blocks (y %.3f)" % wall_player.global_position.y)
	wall_stage.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
