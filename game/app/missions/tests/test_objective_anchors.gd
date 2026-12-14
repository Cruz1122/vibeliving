extends SceneTree
## Objective anchors (T-305, TUT-001): a mission task names an interactable and
## the resolver finds its world position once per task change.
##
## Run with:
##   godot --headless --path . -s res://game/app/missions/tests/test_objective_anchors.gd

const ANCHORS_PATH := "res://game/app/missions/objective_anchors.gd"


class FakeWorld:
	extends Node
	var calls := 0
	var points: Array[Dictionary] = []

	func interaction_points() -> Array[Dictionary]:
		calls += 1
		return points


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script: GDScript = load(ANCHORS_PATH) if ResourceLoader.exists(ANCHORS_PATH) else null
	_check(script != null, "objective_anchors.gd exists")
	_test_task_field()
	if script != null:
		_test_resolves_nearest_once(script)
		_test_aliases(script)
		_test_unknown_anchor_hides_and_warns_once(script)
		await _test_projection(script)
	if _failures == 0:
		print("PASS test_objective_anchors")
	else:
		printerr("FAIL test_objective_anchors: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_task_field() -> void:
	var task := MissionTaskData.new()
	_check("target_anchor" in task and task.get("target_anchor") == &"", "a task has no anchor by default")
	task.set("target_anchor", &"bed")
	_check(task.get("target_anchor") == &"bed", "a task can name an anchor id")


func _test_resolves_nearest_once(script: GDScript) -> void:
	var world := FakeWorld.new()
	world.points.assign([
		{"at": Vector3(50, 0, 0), "id": &"shop_d2"},
		{"at": Vector3(-4, 0, 3), "id": &"bed"},
		{"at": Vector3(10, 0, 0), "id": &"shop_d2"},
	])
	var anchors: RefCounted = script.new()
	anchors.configure(world)
	_check(anchors.select(&"shop_d2", Vector3.ZERO), "a known id resolves")
	_check(anchors.has_target() and anchors.get_target_position() == Vector3(10, 0, 0),
		"the nearest matching point to the player wins")
	for i in 5:
		anchors.has_target()
		anchors.get_target_position()
	_check(world.calls == 1, "reading the target does not scan the world again (%d scans)" % world.calls)
	var task := MissionTaskData.new()
	task.set("target_anchor", &"bed")
	_check(anchors.select_task(task, Vector3.ZERO) and anchors.get_target_position() == Vector3(-4, 0, 3),
		"select_task resolves the task's anchor")
	_check(world.calls == 2, "a task change scans once")
	_check(not anchors.select_task(MissionTaskData.new(), Vector3.ZERO) and not anchors.has_target(),
		"a task without an anchor clears the target")
	_check(world.calls == 2, "a task without an anchor does not scan")
	anchors.select(&"bed", Vector3.ZERO)
	anchors.clear()
	_check(not anchors.has_target() and anchors.get_anchor_id() == &"", "clear hides the target")
	world.free()


func _test_aliases(script: GDScript) -> void:
	var world := FakeWorld.new()
	world.points.assign([
		{"at": Vector3(1, 0, 1), "id": &"daily_table"},
		{"at": Vector3(2, 0, 2), "id": &"office_pay_box"},
	])
	var anchors: RefCounted = script.new()
	anchors.configure(world)
	_check(anchors.select(&"meeting_table", Vector3.ZERO) and anchors.get_target_position() == Vector3(1, 0, 1),
		"meeting_table points at the office meeting table")
	_check(anchors.select(&"pay_box", Vector3.ZERO) and anchors.get_target_position() == Vector3(2, 0, 2),
		"pay_box points at a Caja de nómina")
	world.free()


func _test_unknown_anchor_hides_and_warns_once(script: GDScript) -> void:
	var world := FakeWorld.new()
	world.points.assign([{"at": Vector3.ONE, "id": &"bed"}])
	var anchors: RefCounted = script.new()
	anchors.configure(world)
	anchors.select(&"bed", Vector3.ZERO)
	_check(not anchors.select(&"door_startup", Vector3.ZERO) and not anchors.has_target(),
		"an anchor missing from the world hides the target")
	anchors.select(&"door_startup", Vector3.ZERO)
	var warned: Variant = anchors.get("_warned")
	_check(warned is Dictionary and (warned as Dictionary).size() == 1, "an unresolved anchor warns once")
	var lonely: RefCounted = script.new()
	_check(not lonely.select(&"bed", Vector3.ZERO) and not lonely.has_target(), "no world means no target")
	world.free()


func _test_projection(script: GDScript) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	await process_frame
	var size := root.get_visible_rect().size
	var ahead: Dictionary = script.project(camera, Vector3(0, 0, -10))
	_check(bool(ahead.get("on_screen", false)), "a point ahead is on screen")
	_check((ahead.get("position", Vector2.ZERO) as Vector2).distance_to(size / 2.0) < 1.0,
		"a point straight ahead projects to the centre")
	_check(is_equal_approx(float(ahead.get("distance", 0.0)), 10.0), "the distance is in metres")
	var right: Dictionary = script.project(camera, Vector3(1000, 0, -1))
	_check(not bool(right.get("on_screen", true)) and (right.get("position", Vector2.ZERO) as Vector2).x > size.x,
		"a point far to the right is off screen on the right")
	var behind: Dictionary = script.project(camera, Vector3(-2, 0, 10))
	_check(not bool(behind.get("on_screen", true)), "a point behind the camera is off screen")
	_check((behind.get("position", Vector2.ZERO) as Vector2).x < size.x / 2.0,
		"a point behind and to the left points to the left edge")
	camera.free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_objective_anchors: %s" % message)
