extends SceneTree
## Headless state-machine test for OfficeWorker (T-147: A02-013, A02-014, A02-015).
##
## - A worker whose desk route stays blocked after the daily stops retrying after
##   MAX_ROUTE_RETRIES attempts and snaps to its desk seat.
## - A worker who never arrived (AWAY or WAITING) stays hidden when dismissed or sent off shift.
## - A worker whose avatar lacks its AnimationPlayer, Skeleton3D or bones stays AWAY and
##   reports one warning.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_worker.gd

const WorkerScript: GDScript = preload("res://game/app/session/office_worker.gd")
## Manual _process steps; long enough to finish a walk metre or a sit clip.
const STEP := 0.5
const MAX_STEPS := 80


## An avatar with no rig at all, as a broken or renamed character model would load.
class EmptyRigWorker extends "res://game/app/session/office_worker.gd":
	func _build_avatar(_look: Dictionary) -> Node3D:
		var empty := Node3D.new()
		add_child(empty)
		return empty


## Counts errors and warnings that name the office worker.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("OfficeWorker"):
			count += 1

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures := 0
var _world: Node3D


func _initialize() -> void:
	await process_frame
	_world = Node3D.new()
	_world.set_script(_stub_world_script())
	root.add_child(_world)
	await _test_blocked_return_snaps_to_seat()
	_test_hidden_worker_stays_away()
	_test_empty_rig_stays_away()
	if _failures == 0:
		print("PASS test_office_worker")
	else:
		printerr("FAIL test_office_worker: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_blocked_return_snaps_to_seat() -> void:
	var desk := _prop(Vector3(0.0, 0.0, -0.8))
	var chair := _prop(Vector3.ZERO)
	var worker := _worker(WorkerScript, desk, chair)
	worker.update_shift(true, false, true)
	_run_until(worker, func() -> bool: return worker.get("_state") == 3, "the worker reaches its desk seat")
	var desk_seat: Vector3 = worker.global_position
	var table := _prop(Vector3(4.0, 0.0, -0.8))
	var daily_chair := _prop(Vector3(4.0, 0.0, 0.0))
	_check(worker.join_daily(table, daily_chair), "the worker walks to the daily table")
	_run_until(worker, worker.is_seated_at_daily, "the worker sits at the daily table")

	_world.set(&"blocked", true)
	var calls_before: int = _world.get(&"walk_calls")
	worker.return_from_daily()
	for step in MAX_STEPS:
		worker._process(STEP)
	var attempts := (int(_world.get(&"walk_calls")) - calls_before) / 4
	var cap := int(WorkerScript.get_script_constant_map().get(&"MAX_ROUTE_RETRIES", 5))
	_check(attempts == cap, "a blocked desk route is tried %d times, not forever (tried %d)" % [cap, attempts])
	_check(worker.get("_state") == 3 and not worker.is_seated_at_daily(),
		"the worker ends seated at its desk, not at the daily table")
	_check(worker.global_position.distance_to(desk_seat) < 0.05,
		"the worker snaps to its desk seat (at %s, seat %s)" % [worker.global_position, desk_seat])
	_world.set(&"blocked", false)
	worker.get_parent().free()


func _test_hidden_worker_stays_away() -> void:
	var worker := _worker(WorkerScript, _prop(Vector3(0.0, 0.0, -0.8)), _prop(Vector3.ZERO))
	worker.dismiss()
	_check(not worker.visible, "dismissing an AWAY worker does not show it at its chair")
	_run(worker, 4)
	_check(not worker.visible and worker.get("_state") == 0, "dismissing an AWAY worker keeps it hidden")

	_world.set(&"no_route", true)
	worker.update_shift(true, false, true)
	_check(worker.get("_state") == 6, "a worker without an entrance route waits")
	worker.update_shift(false, false, true)
	_run(worker, 1)
	_check(not worker.visible, "a WAITING worker going off shift does not appear")
	_run(worker, 8)
	_check(not worker.visible and worker.get("_state") == 0, "a WAITING worker going off shift stays hidden")

	worker.update_shift(true, false, true)
	worker.dismiss()
	_check(not worker.visible, "dismissing a WAITING worker does not show it")
	_run(worker, 8)
	_check(not worker.visible and worker.get("_state") == 0, "dismissing a WAITING worker keeps it hidden")
	_world.set(&"no_route", false)
	worker.get_parent().free()


func _test_empty_rig_stays_away() -> void:
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	var worker := _worker(EmptyRigWorker, _prop(Vector3(0.0, 0.0, -0.8)), _prop(Vector3.ZERO))
	worker.update_shift(true, false, true)
	_run(worker, 6)
	worker.update_shift(false, false, false)
	worker.update_shift(true, false, true)
	worker.return_from_daily()
	_run(worker, 6)
	OS.remove_logger(counter)
	_check(worker.get("_state") == 0 and not worker.visible, "a worker without a rig stays AWAY and hidden")
	_check(counter.count == 1, "a broken rig is reported once (got %d)" % counter.count)
	worker.get_parent().free()


func _worker(script: GDScript, desk: Node3D, chair: Node3D) -> Node3D:
	var marker := Node3D.new()
	marker.set_meta(&"employee", "employee_0")
	_world.add_child(marker)
	var worker: Node3D = script.new()
	worker.name = "SeatedEmployee"
	marker.add_child(worker)
	worker.set_process(false)
	var computer := Node3D.new()
	desk.add_child(computer)
	var look := preload("res://game/world/characters/mannequins/mannequin_avatar.gd").normalize({"sex": "male"})
	worker.setup(_world, desk, chair, computer, &"startup_f0_front", look, null)
	return worker


func _prop(at: Vector3) -> Node3D:
	var prop := Node3D.new()
	_world.add_child(prop)
	prop.global_position = at
	return prop


func _run(worker: Node3D, steps: int) -> void:
	for step in steps:
		worker._process(STEP)


func _run_until(worker: Node3D, done: Callable, label: String) -> void:
	for step in MAX_STEPS:
		if done.call():
			return
		worker._process(STEP)
	_check(done.call(), label)


## A flat office: routes are straight lines unless [code]blocked[/code] or [code]no_route[/code].
func _stub_world_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node3D

var blocked := false
var no_route := false
var walk_calls := 0


func meeting_walk(_office: StringName, _start: Vector3, goal: Vector3, _skip: RID) -> PackedVector3Array:
	walk_calls += 1
	return PackedVector3Array() if blocked else PackedVector3Array([goal])


func office_staff_route(_room: StringName, chair_root: Vector3, forward: Vector3) -> PackedVector3Array:
	if no_route:
		return PackedVector3Array()
	return PackedVector3Array([chair_root, chair_root - forward * 1.0])


func staff_passage_doors(_position: Vector3, _room: StringName) -> bool:
	return false


func _bounds(_node: Node3D) -> AABB:
	return AABB(Vector3(-0.5, 0.0, -0.3), Vector3(1.0, 0.75, 0.6))
"""
	script.reload()
	return script


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
