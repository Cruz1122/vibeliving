extends SceneTree
## Client visits route cache and animation guard (T-219): repeated ticks before
## departure reuse the cached route and EntranceDoor without rescanning, doors
## changing invalidates the cache, and a walking visitor does not restart the
## same animation clip every physics tick.
## Run: godot --headless --path . -s res://game/app/session/tests/test_client_visits_route_cache.gd

const ClientVisits := preload("res://game/app/session/client_visits.gd")
const ClientVisitor := preload("res://game/world/characters/client_visitor.gd")
const DAY := 2

var _failures := 0


class CountingVisits:
	extends ClientVisits
	var entrance_door_calls := 0
	var planned_route_calls := 0

	func _entrance_door(source: Node) -> Node3D:
		entrance_door_calls += 1
		return super._entrance_door(source)

	func _planned_route(world: Node) -> PackedVector3Array:
		planned_route_calls += 1
		return super._planned_route(world)


class SpyAvatar:
	extends Node3D
	var target: Node3D
	var play_loop_calls := 0
	var last_clip: StringName = &""

	func play_loop(clip: StringName, speed: float = 1.0) -> void:
		play_loop_calls += 1
		last_clip = clip
		target.play_loop(clip, speed)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _route_and_door_cached_across_ticks()
	await _route_recomputes_when_door_changes()
	await _late_door_and_late_passage_are_picked_up()
	await _visitor_does_not_restart_same_clip_every_tick()
	if _failures == 0:
		print("PASS test_client_visits_route_cache")
	quit(1 if _failures > 0 else 0)


func _make_world() -> Dictionary:
	var world := Node3D.new()
	world.name = "RouteCacheWorld"
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)

	var building := Node3D.new()
	building.name = "StartupOffice"
	building.position = Vector3(12.0, 0.0, 14.0)
	world.add_child(building)

	var door := _make_door(Vector3(0.0, 0.0, -4.0))
	building.add_child(door)
	root.add_child(world)
	return {"world": world, "building": building, "door": door}


func _make_door(pos: Vector3) -> Node3D:
	var door := Node3D.new()
	door.name = "EntranceDoor"
	door.position = pos
	var area := Area3D.new()
	area.add_to_group(&"door_passage")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	area.add_child(shape)
	door.add_child(area)
	return door


func _make_visits() -> CountingVisits:
	var visits := CountingVisits.new()
	var profile := ClientProfileData.new()
	profile.id = &"client_cache_test"
	profile.display_name = "Sofia"
	profile.base_model_id = &"feminine"
	visits.schedule(DAY, &"project_cache_test", profile, &"startup")
	return visits


func _route_and_door_cached_across_ticks() -> void:
	var fixture := _make_world()
	var world: Node3D = fixture["world"]
	await physics_frame
	var visits := _make_visits()
	for step in 12:
		var status := visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + float(step) * 0.01)
		_check(status == "", "early tick %d does not spawn before departure" % step)
	_check(
		visits.entrance_door_calls == 1,
		"repeated ticks before departure scan EntranceDoor once (got %d)" % visits.entrance_door_calls,
	)
	_check(
		visits.planned_route_calls == 1,
		"repeated ticks before departure compute the route once (got %d)" % visits.planned_route_calls,
	)
	visits.clear()
	world.queue_free()
	await physics_frame


func _route_recomputes_when_door_changes() -> void:
	var fixture := _make_world()
	var world: Node3D = fixture["world"]
	var building: Node3D = fixture["building"]
	var door: Node3D = fixture["door"]
	await physics_frame
	var visits := _make_visits()
	visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + 0.02)
	_check(visits.planned_route_calls == 1, "initial tick computes route once")
	door.position.x += 2.0
	visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + 0.04)
	_check(
		visits.planned_route_calls == 2,
		"moving EntranceDoor recomputes the cached route (got %d)" % visits.planned_route_calls,
	)
	var before_replace_scans := visits.entrance_door_calls
	building.remove_child(door)
	door.queue_free()
	var replacement := _make_door(Vector3(-1.5, 0.0, -4.0))
	building.add_child(replacement)
	await physics_frame
	visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + 0.06)
	_check(
		visits.entrance_door_calls == before_replace_scans + 1,
		"replacing EntranceDoor rescans once (got %d -> %d)" % [before_replace_scans, visits.entrance_door_calls],
	)
	_check(
		visits.planned_route_calls == 3,
		"replacing EntranceDoor recomputes the cached route (got %d)" % visits.planned_route_calls,
	)
	visits.clear()
	world.queue_free()
	await physics_frame


## P-47 review: a door that appears after the first tick, or whose passage area is built
## later (#403), must reach the cached route instead of leaving the fallback for good.
func _late_door_and_late_passage_are_picked_up() -> void:
	var fixture := _make_world()
	var world: Node3D = fixture["world"]
	var building: Node3D = fixture["building"]
	var door: Node3D = fixture["door"]
	building.remove_child(door)
	await physics_frame
	var visits := _make_visits()
	visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + 0.02)
	_check(visits._cached_entrance_door(building) == null, "no door yet")
	building.add_child(door)
	visits.tick(world, DAY, float(GameClock.WAKE_HOUR) + 0.04)
	_check(visits._route_cache_door == door, "a door added after the first tick is picked up by the route")
	visits.clear()
	world.queue_free()
	await physics_frame
	# The passage area arrives a tick after the door.
	var late := _make_world()
	var late_world: Node3D = late["world"]
	var late_door: Node3D = late["door"]
	var area: Node = late_door.get_child(0)
	late_door.remove_child(area)
	await physics_frame
	var late_visits := _make_visits()
	late_visits.tick(late_world, DAY, float(GameClock.WAKE_HOUR) + 0.02)
	var fallback_calls := late_visits.planned_route_calls
	late_door.add_child(area)
	await physics_frame
	late_visits.tick(late_world, DAY, float(GameClock.WAKE_HOUR) + 0.04)
	_check(late_visits.planned_route_calls == fallback_calls + 1, "a passage area built later replans the route (got %d -> %d)" % [fallback_calls, late_visits.planned_route_calls])
	late_visits.tick(late_world, DAY, float(GameClock.WAKE_HOUR) + 0.06)
	_check(late_visits.planned_route_calls == fallback_calls + 1, "once the passage exists the route is cached again (got %d)" % late_visits.planned_route_calls)
	late_visits.clear()
	late_world.queue_free()
	await physics_frame


func _visitor_does_not_restart_same_clip_every_tick() -> void:
	var fixture := _make_world()
	var world: Node3D = fixture["world"]
	await physics_frame
	var visitor := ClientVisitor.new()
	world.add_child(visitor)
	var route := PackedVector3Array([
		Vector3(0.0, 0.05, 0.0),
		Vector3(2.0, 0.05, 0.0),
	])
	visitor.walk_to(
		{"sex": "female", "hair": 2, "top": 2, "bottom": 3, "skin": 2},
		route,
		&"client_anim_test",
		&"project_anim_test",
	)
	var spy := SpyAvatar.new()
	spy.target = visitor._avatar
	visitor._avatar = spy
	for _tick in 10:
		visitor.advance(0.05)
	_check(
		spy.play_loop_calls == 0,
		"walking with the same clip does not restart play_loop every tick (got %d)" % spy.play_loop_calls,
	)
	# Walk until arrival and confirm transition to Reposo calls play_loop once.
	for _tick in 60:
		if visitor.has_reached():
			break
		visitor.advance(0.05)
	_check(visitor.has_reached(), "visitor reaches the end of the short route")
	_check(
		spy.play_loop_calls == 1 and spy.last_clip == &"Reposo",
		"arriving switches animation to Reposo once (calls=%d clip=%s)" % [spy.play_loop_calls, spy.last_clip],
	)
	spy.free()
	world.queue_free()
	await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
