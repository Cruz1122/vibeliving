extends SceneTree
## Client visits (T-127): a present visitor walks out at 13:00 and at day change
## instead of vanishing, a missed appointment is announced, a missing world never
## crashes, and every route point lies on walkable ground.
## Run: godot --headless --path . -s res://game/app/session/tests/test_client_visits.gd

const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const STREET := preload("res://game/world/environment/freelancer_street.tscn")
const ClientVisits := preload("res://game/app/session/client_visits.gd")
const DAY := 2

var _failures := 0
var _missed: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := MAP.instantiate()
	root.add_child(world)
	await physics_frame
	await physics_frame
	_null_world_is_safe()
	_paced_visitor_leaves_at_closing_time(world)
	_unpaced_visitor_leaves_only_if_it_saw_the_window(world)
	await _visitor_route_reaches_door_passage(world)
	await _late_visitor_placed_past_the_route_still_arrives(world)
	_present_visitor_walks_out_at_day_change(world)
	_missed_appointment_is_announced()
	await _routes_lie_on_walkable_ground(world, &"startup")
	await _routes_lie_on_walkable_ground(world, &"enterprise")
	world.queue_free()
	var street := STREET.instantiate()
	root.add_child(street)
	await physics_frame
	await physics_frame
	await _routes_lie_on_walkable_ground(street, &"home")
	street.queue_free()
	if _failures == 0:
		print("PASS test_client_visits")
	quit(1 if _failures > 0 else 0)


func _visits(place: StringName = &"startup") -> ClientVisits:
	var visits := ClientVisits.new()
	var profile := ClientProfileData.new()
	profile.id = &"client_visit_test"
	profile.display_name = "Marta"
	profile.base_model_id = &"feminine"
	visits.visit_missed.connect(func(project: StringName, client: String) -> void:
		_missed.append([project, client]))
	visits.schedule(DAY, &"project_visit_test", profile, place)
	return visits


func _null_world_is_safe() -> void:
	var visits := _visits()
	_check(not visits.spawn(null), "spawning without a world fails instead of crashing")
	_check(visits.tick(null, DAY, 10.0) == "", "ticking without a world does nothing")
	_check(visits.exit_goals(null, Vector3.ZERO).is_empty(), "no world, no exit route")
	visits.on_day(DAY + 1, null)
	_check(not visits.is_scheduled(), "a day change without a world just clears the visit")


func _paced_visitor_leaves_at_closing_time(world: Node) -> void:
	var visits := _visits()
	_check(visits.spawn(world, true), "a paced visitor walks in")
	_check(visits.tick(world, DAY, 12.9) == "", "the visitor stays while the window is open")
	_check(visits.tick(world, DAY, 13.0) == "leave", "the window closing asks the visitor to leave")
	_check(visits.begin_exit(visits.exit_goals(world, visits.visitor.exit_anchor())), "the exit begins")
	_check(visits.visitor.is_leaving(), "the visitor walks out")
	_check(visits.tick(world, DAY, 13.5) == "", "a leaving visitor is not asked twice")
	visits.clear()


func _unpaced_visitor_leaves_only_if_it_saw_the_window(world: Node) -> void:
	var early := _visits()
	early.spawn(world, false)
	_check(early.tick(world, DAY, 10.0) == "", "an appointment visitor waits inside the window")
	_check(early.tick(world, DAY, 13.0) == "leave", "an appointment visitor also leaves at closing time")
	early.clear()
	var late := _visits()
	late.spawn(world, false)
	_check(late.tick(world, DAY, 14.0) == "", "a visitor who arrives after closing is not sent off at once")
	late.clear()


func _visitor_route_reaches_door_passage(world: Node) -> void:
	var building := world.get_node_or_null(^"StartupOffice") as Node3D
	_check(building != null, "the startup building is present for a visitor route")
	if building == null:
		return
	var door := building.find_child("EntranceDoor", true, false) as Node3D
	_check(door != null, "the startup visitor route has an entrance door")
	if door == null:
		return
	var passage: Area3D
	for area: Area3D in door.find_children("*", "Area3D", true, false):
		if area.is_in_group(&"door_passage"):
			passage = area
			break
	_check(passage != null, "the startup door marks its passage for visitor routing")
	if passage == null:
		return
	var shape: CollisionShape3D
	for child: Node in passage.get_children():
		shape = child as CollisionShape3D
		if shape != null:
			break
	_check(shape != null, "the startup door passage has a collision shape")
	if shape == null:
		return
	var visits := _visits(&"startup")
	var route := visits._planned_route(world)
	_check(route.size() >= 2, "a startup visitor has an entrance route")
	if route.size() < 2:
		return
	var outward := building.global_basis.z
	outward.y = 0.0
	outward = outward.normalized()
	var outside := shape.global_position + outward * 1.7
	var inside := shape.global_position - outward * 0.75
	outside.y = 0.23
	inside.y = 0.23
	_check(route[route.size() - 2].distance_to(outside) < 0.05,
		"the visitor route approaches the startup door from outside")
	_check(route[route.size() - 1].distance_to(inside) < 0.05,
		"the visitor route carries the client through the startup door passage")
	var visitor_visit := _visits(&"startup")
	_check(visitor_visit.spawn(world, true, route.slice(route.size() - 2)),
		"a visitor starts the final approach to the startup door")
	if is_instance_valid(visitor_visit.visitor):
		var visitor := visitor_visit.visitor
		# GDScript lambdas capture locals by value: a bare bool set in the
		# callback never reaches this scope, so the flag lives in an Array.
		var reached_door := [false]
		visitor.reached_door.connect(func() -> void: reached_door[0] = true)
		for _frame in 600:
			if reached_door[0]:
				break
			await physics_frame
		_check(reached_door[0], "the visiting client reaches the inside of the startup doorway")
	visitor_visit.clear()


func _present_visitor_walks_out_at_day_change(world: Node) -> void:
	var visits := _visits()
	visits.spawn(world, true)
	var visitor: Node3D = visits.visitor
	visits.on_day(DAY + 1, world)
	_check(is_instance_valid(visitor) and visitor == visits.visitor and visitor.is_leaving(),
		"a visitor present at day change walks out instead of vanishing")
	_check(visits.is_scheduled(), "the schedule stays until the visitor is gone")
	visits.on_day(DAY + 2, world)
	_check(not visits.is_scheduled() and visits.visitor == null, "a second day change frees a visitor who never got out")


func _missed_appointment_is_announced() -> void:
	_missed.clear()
	var visits := _visits()
	visits.report_missed(&"project_visit_test", "Marta")
	_check(_missed == [[&"project_visit_test", "Marta"]], "a missed visit emits visit_missed with the client name")


## Straight down from each point there is ground within knee height.
func _routes_lie_on_walkable_ground(world: Node, place: StringName) -> void:
	var visits := _visits(place)
	var points := PackedVector3Array()
	points.append_array(visits._planned_route(world))
	if points.is_empty():
		_check(false, "%s has a visitor route" % place)
		return
	points.append_array(visits.exit_goals(world, points[points.size() - 1]))
	var space := root.world_3d.direct_space_state
	for point: Vector3 in points:
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.6, point + Vector3.DOWN * 0.6)
		query.collision_mask = 1
		_check(not space.intersect_ray(query).is_empty(), "%s route point %s lies on ground" % [place, point])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)


## A client that should have left long before the player woke is placed along its
## route, but never past the end: the walk still finishes and announces the door.
func _late_visitor_placed_past_the_route_still_arrives(world: Node) -> void:
	var visits := _visits(&"startup")
	_check(visits.spawn(world, true, PackedVector3Array(), 10000.0),
		"a late visitor spawns placed along its route")
	if is_instance_valid(visits.visitor):
		var visitor := visits.visitor
		_check(not visitor.has_reached(), "placing a late visitor never skips the arrival")
		var reached_door := [false]
		visitor.reached_door.connect(func() -> void: reached_door[0] = true)
		for _frame in 240:
			if reached_door[0]:
				break
			await physics_frame
		_check(reached_door[0], "a late visitor placed at the end of its route still reaches the door")
	visits.clear()
