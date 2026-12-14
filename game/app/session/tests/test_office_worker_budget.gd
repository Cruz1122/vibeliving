extends SceneTree
## A seated office worker does no repeated scans and pauses its pose out of view
## (T-217: A02-006).
##
## - After sitting, the desk top and keyboard heights are cached: 60 frames cost no
##   desk-bounds scan, and the hands still move. Turning the desk or moving the keyboard
##   refreshes it once.
## - The per-frame "did the desk move" check allocates nothing (a source guard: it used to
##   build an Array[Vector3] on every call, which no call count can show).
## - A seated worker that the player cannot see (far away or behind the camera) keeps
##   its pose and its clip until it is in view again.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_worker_budget.gd

const WorkerScript: GDScript = preload("res://game/app/session/office_worker.gd")
const STEP := 0.5
const MAX_STEPS := 80
const FRAME := 1.0 / 60.0
const SEATED := 3

var _failures := 0
var _world: Node3D
var _camera: Camera3D


func _initialize() -> void:
	await process_frame
	_world = Node3D.new()
	_world.set_script(_stub_world_script())
	root.add_child(_world)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.current = true
	await _test_seated_worker_does_not_rescan()
	await _test_geometry_follows_desk_rotation_and_keyboard()
	_test_geometry_check_builds_no_array()
	await _test_unseen_worker_pauses_pose()
	await _test_walking_worker_steers_five_times_per_second()
	await _test_blocked_worker_looks_again_at_once()
	if _failures == 0:
		print("PASS test_office_worker_budget")
	else:
		printerr("FAIL test_office_worker_budget: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_seated_worker_does_not_rescan() -> void:
	var worker := _seat_worker(true)
	_watch_from(Vector3(0.0, 1.6, 2.5))
	var before := _hand_position(worker)
	_world.set(&"bounds_calls", 0)
	var moved := false
	for frame in 60:
		worker._process(FRAME)
		moved = moved or not _hand_position(worker).is_equal_approx(before)
	_check(int(_world.get(&"bounds_calls")) == 0,
		"a seated worker scans the desk bounds 0 times in 60 frames (got %d)" % int(_world.get(&"bounds_calls")))
	_check(moved, "a seated worker in view still moves its hands")
	worker.update_shift(true, true, true)  # Distracted: the phone path used to scan the desk too.
	_world.set(&"bounds_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"bounds_calls")) == 0,
		"a distracted seated worker scans the desk bounds 0 times in 60 frames (got %d)" % int(_world.get(&"bounds_calls")))
	var desk: Node3D = worker.get("_desk")
	desk.global_position += Vector3(0.0, 0.1, 0.0)
	_world.set(&"bounds_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"bounds_calls")) == 1,
		"moving the desk refreshes the cached geometry once (got %d scans)" % int(_world.get(&"bounds_calls")))
	worker.get_parent().free()


func _test_geometry_follows_desk_rotation_and_keyboard() -> void:
	var worker := _seat_worker(true, true)
	var keyboard: Node3D = worker.get("_keyboard")
	_check(keyboard != null, "the worker found the keyboard of its computer")
	_watch_from(Vector3(0.0, 1.6, 2.5))
	for frame in 10:
		worker._process(FRAME)
	_world.set(&"bounds_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"bounds_calls")) == 0,
		"with a keyboard, an untouched desk is not rescanned (got %d)" % int(_world.get(&"bounds_calls")))
	keyboard.global_position += Vector3(0.05, 0.0, 0.0)
	_world.set(&"bounds_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"bounds_calls")) == 1,
		"moving the keyboard refreshes the cached geometry once (got %d)" % int(_world.get(&"bounds_calls")))
	var desk: Node3D = worker.get("_desk")
	desk.global_rotation.y += 0.3
	_world.set(&"bounds_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"bounds_calls")) == 1,
		"turning the desk refreshes the cached geometry once (got %d)" % int(_world.get(&"bounds_calls")))
	worker.get_parent().free()


## The per-frame check must not allocate: it used to build an Array[Vector3] key on every
## call (twice per typing worker per frame). Allocation has no counter in GDScript, so
## the guard reads the code of the functions that run every frame.
func _test_geometry_check_builds_no_array() -> void:
	var source: String = FileAccess.get_file_as_string("res://game/app/session/office_worker.gd")
	for function_name in ["_refresh_typing_geometry", "_typing_geometry_moved"]:
		var body := _function_body(source, function_name)
		_check(not body.is_empty(), "found %s in office_worker.gd" % function_name)
		for forbidden in ["[", "Array", "append", "PackedVector3Array", "duplicate"]:
			_check(not body.contains(forbidden),
				"%s allocates nothing per call (found '%s')" % [function_name, forbidden])


func _function_body(source: String, function_name: String) -> String:
	var start := source.find("\nfunc %s(" % function_name)
	if start < 0:
		return ""
	var end := source.find("\nfunc ", start + 1)
	return source.substr(start, (end if end >= 0 else source.length()) - start)


func _test_unseen_worker_pauses_pose() -> void:
	var worker := _seat_worker(true)
	_watch_from(Vector3(0.0, 1.6, 2.5))
	for frame in 30:
		worker._process(FRAME)
	_watch_from(Vector3(0.0, 1.6, 80.0))  # Far from the worker.
	for frame in 30:  # Past the 0.25 s check interval.
		worker._process(FRAME)
	var pose := _hand_position(worker)
	var clip_time := _clip_time(worker)
	for frame in 60:
		worker._process(FRAME)
	_check(_hand_position(worker).is_equal_approx(pose), "a seated worker far from the camera keeps its pose")
	_check(is_equal_approx(_clip_time(worker), clip_time), "a seated worker far from the camera does not advance its clip")
	_camera.global_position = worker.global_position + Vector3(0.0, 1.6, 2.5)
	_camera.look_at(worker.global_position + Vector3(0.0, 1.0, 0.0))
	for frame in 60:
		worker._process(FRAME)
	_check(not _hand_position(worker).is_equal_approx(pose), "the worker types again once it is in view")
	# Behind the camera counts as unseen too.
	_camera.global_position = worker.global_position + Vector3(0.0, 1.6, 2.5)
	_camera.look_at(worker.global_position + Vector3(0.0, 1.6, 10.0))
	for frame in 30:
		worker._process(FRAME)
	pose = _hand_position(worker)
	for frame in 60:
		worker._process(FRAME)
	_check(_hand_position(worker).is_equal_approx(pose), "a seated worker behind the camera keeps its pose")
	# Out of view the pose sleeps, but the state the session reads does not: a distracted
	# worker behind the camera holds its phone, so walking up from behind still startles it
	# and the office video still plays.
	worker.update_shift(true, true, true)
	for frame in 5:
		worker._process(FRAME)
	_check(worker.is_showing_phone(), "an unseen worker that gets distracted shows its phone")
	worker.update_shift(true, false, true)
	for frame in 5:
		worker._process(FRAME)
	_check(not worker.is_showing_phone(), "an unseen worker back at work puts its phone away")
	worker.get_parent().free()


func _test_walking_worker_steers_five_times_per_second() -> void:
	var worker := _new_worker()
	_watch_from(Vector3(0.0, 1.6, 80.0))  # Far from the entrance: the worker does not wait for the player to look away.
	worker.update_shift(true, false, true)
	_world.set(&"steer_calls", 0)
	_world.set(&"door_calls", 0)
	var walked := 0
	for frame in 120:  # Two seconds at 60 fps.
		worker._process(FRAME)
		if worker.get("_state") == 1:  # ARRIVING
			walked += 1
	var steer_calls := int(_world.get(&"steer_calls"))
	var door_calls := int(_world.get(&"door_calls"))
	_check(walked >= 100, "the worker walks for most of the two seconds (%d frames)" % walked)
	# 5 per second plus the first look at each of the 2 waypoints.
	_check(steer_calls >= 1 and steer_calls <= 5 * 2 + 3, "steer_walk runs at most 5 times per second, not every frame (%d calls in %d walking frames)" % [steer_calls, walked])
	_check(door_calls >= 1 and door_calls <= 5 * 2 + 3, "the door check runs at most 5 times per second (%d calls)" % door_calls)
	worker.get_parent().free()


## While a door blocks the way the worker asks the world again on every frame, so it
## neither keeps waiting on a stale "blocked" answer nor walks into a door that closed
## during the 0.2 s between two looks. A new path forgets the steering of the last one.
func _test_blocked_worker_looks_again_at_once() -> void:
	var worker := _new_worker()
	_watch_from(Vector3(0.0, 1.6, 80.0))
	worker.update_shift(true, false, true)
	for frame in 20:
		worker._process(FRAME)
	_check(worker.get("_state") == 1, "the worker is walking in")
	_check(worker.get("_steer_for") != Vector3.INF, "the worker has looked at its waypoint")
	worker.call("_start_walk", true)
	_check(worker.get("_steer_for") == Vector3.INF and is_zero_approx(worker.get("_steer_timer")),
		"starting a path forgets the steering of the previous one")
	worker._process(FRAME)
	_world.set(&"door_closed", true)
	for frame in 15:  # The next scheduled look (within 0.2 s) finds the door shut.
		worker._process(FRAME)
	_world.set(&"door_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	var held := worker.global_position
	var checks_while_blocked := int(_world.get(&"door_calls"))
	_check(checks_while_blocked >= 58, "a blocked worker checks the door on every frame (%d checks in 60 frames)" % checks_while_blocked)
	for frame in 10:
		worker._process(FRAME)
	_check(worker.global_position.is_equal_approx(held), "a blocked worker does not move")
	_world.set(&"door_closed", false)
	worker._process(FRAME)
	_check(not worker.global_position.is_equal_approx(held), "the worker walks on the frame after the door opens")
	_world.set(&"door_calls", 0)
	for frame in 60:
		worker._process(FRAME)
	_check(int(_world.get(&"door_calls")) <= 5 + 2, "once free it is back to at most 5 door checks per second (%d)" % int(_world.get(&"door_calls")))
	worker.get_parent().free()


## A worker already sitting at its desk, typing.
func _seat_worker(working: bool, with_keyboard := false) -> Node3D:
	var worker := _new_worker(with_keyboard)
	worker.update_shift(true, false, working)
	_watch_from(Vector3(0.0, 1.6, 2.5))
	for step in MAX_STEPS:
		if worker.get("_state") == SEATED:
			break
		worker._process(STEP)
	_check(worker.get("_state") == SEATED, "the worker reaches its desk seat")
	return worker


func _new_worker(with_keyboard := false) -> Node3D:
	var desk := _prop(Vector3(0.0, 0.0, -0.8))
	var chair := _prop(Vector3.ZERO)
	var marker := Node3D.new()
	marker.set_meta(&"employee", "employee_0")
	_world.add_child(marker)
	var worker: Node3D = WorkerScript.new()
	worker.name = "SeatedEmployee"
	marker.add_child(worker)
	worker.set_process(false)
	var computer := Node3D.new()
	desk.add_child(computer)
	if with_keyboard:
		var keyboard := MeshInstance3D.new()
		keyboard.name = "Teclado"
		keyboard.mesh = BoxMesh.new()
		computer.add_child(keyboard)
	var look := preload("res://game/world/characters/mannequins/mannequin_avatar.gd").normalize({"sex": "male"})
	worker.setup(_world, desk, chair, computer, &"startup_f0_front", look, null)
	return worker


func _watch_from(at: Vector3) -> void:
	_camera.global_position = at
	_camera.look_at(Vector3(0.0, 1.0, 0.0))


func _hand_position(worker: Node3D) -> Vector3:
	var rig: Skeleton3D = worker.get("_rig")
	return rig.get_bone_global_pose(rig.find_bone("hand.R")).origin


func _clip_time(worker: Node3D) -> float:
	var animation: AnimationPlayer = worker.get("_animation")
	return animation.current_animation_position


func _prop(at: Vector3) -> Node3D:
	var prop := Node3D.new()
	_world.add_child(prop)
	prop.global_position = at
	return prop


func _stub_world_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node3D

var bounds_calls := 0
var steer_calls := 0
var door_calls := 0
var door_closed := false


func meeting_walk(_office: StringName, _start: Vector3, goal: Vector3, _skip: RID) -> PackedVector3Array:
	return PackedVector3Array([goal])


func office_staff_route(_room: StringName, chair_root: Vector3, forward: Vector3) -> PackedVector3Array:
	return PackedVector3Array([chair_root, chair_root - forward * 6.0])


func steer_walk(_from: Vector3, to: Vector3) -> Vector3:
	steer_calls += 1
	return to


func staff_passage_doors(_position: Vector3, _room: StringName) -> bool:
	door_calls += 1
	return door_closed


func _bounds(_node: Node3D) -> AABB:
	bounds_calls += 1
	return AABB(Vector3(-0.5, 0.0, -0.3), Vector3(1.0, 0.75, 0.6))
"""
	script.reload()
	return script


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
