extends SceneTree
## T-526: a street client whose building cannot be routed must not be replanned on
## every frame of the 09:00-17:00 window. `tick` runs per frame; the retry waits for
## the next game hour and starts again once a route exists.
## Run: godot --headless --path . -s res://game/app/session/tests/test_street_client_route_backoff.gd

const ClientVisits := preload("res://game/app/session/client_visits.gd")
const DAY := 3

var _failures := 0


class CountingVisits:
	extends ClientVisits
	var route_requests := 0

	func _street_stand_route(world: Node) -> PackedVector3Array:
		route_requests += 1
		return super._street_stand_route(world)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var visits := CountingVisits.new()
	var profile := ClientProfileData.new()
	profile.id = &"client_backoff_test"
	profile.display_name = "Sofia"
	profile.base_model_id = &"feminine"
	visits.schedule_street(DAY, profile, &"home", 9, 17)

	for frame: int in 600:
		visits.tick_street(world, DAY, 9.0 + float(frame) * 0.001)
	_check(visits.route_requests == 1, "600 frames in one hour plan the unroutable street once, got %d" % visits.route_requests)
	visits.tick_street(world, DAY, 10.0)
	_check(visits.route_requests == 2, "the next game hour retries once, got %d" % visits.route_requests)
	visits.tick_street(world, DAY, 10.2)
	_check(visits.route_requests == 2, "and backs off again, got %d" % visits.route_requests)

	# Once the street can be routed the client spawns at the next retry.
	var ground := Node3D.new()
	ground.name = "Ground"
	var sidewalk := Node3D.new()
	sidewalk.name = "SidewalkSouth"
	ground.add_child(sidewalk)
	world.add_child(ground)
	var house := Node3D.new()
	house.name = "House"
	house.position = Vector3(4.0, 0.0, 12.0)
	world.add_child(house)
	var status := visits.tick_street(world, DAY, 11.0)
	_check(status == "walking" and is_instance_valid(visits.visitor), "a routable street spawns the client at the next hour, got '%s'" % status)

	visits.clear()
	world.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS test_street_client_route_backoff")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_street_client_route_backoff: %s" % message)
