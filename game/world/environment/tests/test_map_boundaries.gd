extends SceneTree
## Regression test for the map boundary (WLD-004, T-513, A25-005).
##
## Every exit of the street (the north, south, east and west road ends) must stop the player with a
## solid barrier and show a humorous Spanish message the player can read while approaching. The
## message needs a setup line and a punchline line, and the four messages differ.
##
## Run with:
##   godot --headless --path . -s res://game/world/environment/tests/test_map_boundaries.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const RoadWorksScript := preload("res://game/world/environment/road_works.gd")

## The north exit is the end of the climbing road; the flat arms end at RoadWorks.ARM_END.
const NORTH_EXIT := Vector3(0.0, 0.0, RoadWorks.ROAD_END_Z)
## A message counts as "near" an exit within this horizontal distance of the road end. The east
## bridge board stands 13.5 m back from the barricades so a player sees it before the bridge.
const MESSAGE_REACH := 16.0
## Setup plus punchline: a bare notice such as "VÍA EN CONSTRUCCIÓN" is not a joke.
const MIN_MESSAGE_LINES := 2
const MIN_MESSAGE_LETTERS := 24
const PROBE_LATERALS: Array[float] = [-4.5, 0.0, 4.5]
const PROBE_LENGTH := 22.0
const SETTLE_FRAMES := 6
const EXIT_SUCCESS_CODE := 0
const EXIT_FAILURE_CODE := 1

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	for _frame in SETTLE_FRAMES:
		await physics_frame
	var works := map.get_node_or_null("RoadWorks") as Node3D
	_check(works != null, "the world mounts the road closures that close the perimeter")
	if works != null:
		var messages := {}
		for exit_id: StringName in _exits():
			_check_exit(map, works, exit_id, messages)
		_check(messages.size() == _exits().size(), "each exit has its own message (%d distinct)" % messages.size())
		_check_sign_text_sizes(works)
	map.free()
	if _failures.is_empty():
		print("PASS test_map_boundaries")
		quit(EXIT_SUCCESS_CODE)
	else:
		printerr("FAIL test_map_boundaries: %d failure(s)" % _failures.size())
		for failure in _failures:
			printerr(" - ", failure)
		quit(EXIT_FAILURE_CODE)


func _exits() -> Array[StringName]:
	return [&"north", &"south", &"east", &"west"]


## Where the exit's road ends and which way leads out of the playable street.
func _exit_frame(exit_id: StringName) -> Dictionary:
	if exit_id == &"north":
		return {"point": NORTH_EXIT, "outward": Vector3(0.0, 0.0, -1.0)}
	var outward: Vector3 = RoadWorksScript.ARM_OUTWARD[exit_id]
	return {"point": outward * RoadWorksScript.ARM_END, "outward": outward}


func _check_exit(map: Node3D, works: Node3D, exit_id: StringName, messages: Dictionary) -> void:
	var frame := _exit_frame(exit_id)
	var point: Vector3 = frame["point"]
	var outward: Vector3 = frame["outward"]
	_check_barrier(map, works, exit_id, point, outward)
	var label := _readable_message(works, point, outward)
	_check(label != null, "%s exit has a message within %.0f m that faces a player walking out" % [exit_id, MESSAGE_REACH])
	if label == null:
		return
	messages[label.text] = true
	var lines := label.text.split("\n")
	_check(lines.size() >= MIN_MESSAGE_LINES,
		"%s message has a setup and a punchline line (got '%s')" % [exit_id, label.text.replace("\n", " / ")])
	_check(label.text.replace("\n", "").length() >= MIN_MESSAGE_LETTERS,
		"%s message is more than a bare notice (got '%s')" % [exit_id, label.text.replace("\n", " / ")])


## The joke must not shrink the north board's text: its auto-fitted size stays within 10 % of the
## smallest closure board (a 20-character line used to cut it to about 60 % of the others).
func _check_sign_text_sizes(works: Node3D) -> void:
	var north := works.get_node_or_null("RoadWorksSign") as Label3D
	_check(north != null, "the north construction board exists")
	if north == null:
		return
	var smallest_other := INF
	for index in range(1, 4):
		var other := works.get_node_or_null("RoadClosureSign%d" % index) as Label3D
		if other != null:
			smallest_other = minf(smallest_other, other.pixel_size)
	_check(smallest_other < INF, "the closure boards exist to compare against")
	_check(north.pixel_size >= smallest_other * 0.9,
		"the north board text is not smaller than the other boards (%.5f vs %.5f)" % [north.pixel_size, smallest_other])


## A walker heading out at three lateral offsets across the carriageway hits a solid closure.
func _check_barrier(map: Node3D, works: Node3D, exit_id: StringName, point: Vector3, outward: Vector3) -> void:
	var space := map.get_world_3d().direct_space_state
	var lateral := outward.cross(Vector3.UP)
	for offset in PROBE_LATERALS:
		var from := point - outward * PROBE_LENGTH + lateral * offset
		var to := point + outward * 4.0 + lateral * offset
		# The north road climbs, so the probe follows the carriageway grade at knee height.
		from.y = _road_height(exit_id, from) + 0.6
		to.y = _road_height(exit_id, to) + 0.6
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		var stopped := not hit.is_empty() and works.is_ancestor_of(hit["collider"] as Node)
		_check(stopped, "%s exit blocks a walker at lateral %.1f" % [exit_id, offset])


func _road_height(exit_id: StringName, at: Vector3) -> float:
	return RoadWorksScript.road_height(at.z) if exit_id == &"north" else 0.0


func _readable_message(works: Node3D, point: Vector3, outward: Vector3) -> Label3D:
	var best: Label3D = null
	var best_distance := INF
	for label: Label3D in works.find_children("*", "Label3D", true, false):
		var offset := label.global_position - point
		offset.y = 0.0
		var facing_player := label.global_transform.basis.z.dot(outward) < 0.0
		if offset.length() <= MESSAGE_REACH and facing_player and offset.length() < best_distance:
			best = label
			best_distance = offset.length()
	return best


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
