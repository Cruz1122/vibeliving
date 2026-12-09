extends SceneTree
## Road closures at every road end: faces render front-side, each closure blocks the carriageway
## with collision and stands on the asphalt, and each one has its own Spanish sign.

const RoadWorksScript := preload("res://game/world/environment/road_works.gd")
const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const ARMS: Array[StringName] = [&"south", &"east", &"west"]
## Carriageway plus both sidewalks.
## Narrowest blockage: the three barricades (3 x 3.4 m, 11 m edge to edge) that close the east bridge.
const MIN_BLOCK_WIDTH := 11.0
const GROUND_TOLERANCE := 0.06

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var works := RoadWorksScript.new() as Node3D
	get_root().add_child(works)
	await process_frame
	var arrays := (works.call("get_mesh") as ArrayMesh).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var back_facing := 0
	for index in range(0, vertices.size(), 3):
		# Godot draws clockwise triangles as front faces.
		var winding := (vertices[index + 2] - vertices[index]).cross(vertices[index + 1] - vertices[index])
		if winding.dot(normals[index]) <= 0.0:
			back_facing += 1
	_assert(vertices.size() > 0 and back_facing == 0, "every road-works triangle faces outward (%d back-facing)" % back_facing)

	var shape := works.get_node("RoadWorksCollision").get_child(0) as CollisionShape3D
	var width := (shape.shape as BoxShape3D).size.x
	_assert(width >= RoadWorks.ROAD_HALF_WIDTH * 2.0, "the barricade collision spans the carriageway (%.2f m)" % width)
	_assert(absf(shape.global_position.z - RoadWorks.BARRICADE_Z) < 0.5, "the barricade stands at the road's dead end")
	_assert(absf(RoadWorks.road_height(RoadWorks.ROAD_END_Z) - 5.92) < 0.2,
		"the road grade matches the measured road end height")

	works.free()
	await _check_arm_closures()
	if _failures.is_empty():
		print("OK: every road end is closed by its own grounded, solid, signed closure.")
		quit(0)
	else:
		print("FAIL: road works checks failed:")
		for failure in _failures:
			print(" - ", failure)
		quit(1)


func _check_arm_closures() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	for _frame in 6:
		await physics_frame
	var space := map.get_world_3d().direct_space_state
	var works := map.get_node("RoadWorks") as Node3D
	var vertices := ((works.call("get_mesh") as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]) as PackedVector3Array
	var texts := {}
	for index in range(1, 4):
		var sign_label := works.get_node_or_null("RoadClosureSign%d" % index) as Label3D
		_assert(sign_label != null and sign_label.text.length() > 8, "closure sign %d exists with text" % index)
		if sign_label != null:
			texts[sign_label.text] = true
	_assert(texts.size() == 3, "each closure has a different sign (%d distinct)" % texts.size())
	for arm in ARMS:
		var outward: Vector3 = RoadWorksScript.ARM_OUTWARD[arm]
		var lateral := outward.cross(Vector3.UP)
		var body := works.get_node_or_null("RoadClosureCollision_%s" % arm) as StaticBody3D
		_assert(body != null, "%s road end has a closure body" % arm)
		if body == null:
			continue
		var shape := body.get_node("Shape") as CollisionShape3D
		_assert((shape.shape as BoxShape3D).size.x >= MIN_BLOCK_WIDTH, "%s closure spans the visible blockage" % arm)
		var along := shape.global_position.dot(outward)
		_assert(along > RoadWorksScript.ARM_END - 12.0 and along < RoadWorksScript.ARM_END, "%s closure stands on the road (%.1f m)" % [arm, along])
		for offset in [-4.5, 0.0, 4.5]:
			var from: Vector3 = outward * (RoadWorksScript.ARM_END - 16.0) + lateral * offset + Vector3.UP
			var to: Vector3 = from + outward * 20.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
			_assert(not hit.is_empty() and hit["collider"] == body, "%s closure blocks a walk at lateral %.1f" % [arm, offset])
		var lowest := INF
		for vertex in vertices:
			var local := vertex - outward * RoadWorksScript.ARM_END
			if local.dot(outward) > -14.0 and local.dot(outward) < 1.0 and absf(local.dot(lateral)) < 9.5:
				lowest = minf(lowest, vertex.y)
		_assert(lowest > -0.1 and lowest < 0.05, "%s closure rests on the asphalt (lowest vertex %.3f m)" % [arm, lowest])
		for offset in [-4.0, 0.0, 4.0]:
			var point: Vector3 = outward * (RoadWorksScript.ARM_END - 4.0) + lateral * offset
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 20.0, point + Vector3.DOWN * 5.0)
			query.exclude = [body.get_rid()]
			var ground := space.intersect_ray(query)
			_assert(not ground.is_empty() and absf(ground["position"].y) < GROUND_TOLERANCE, "%s road surface under the closure is flush at %.1f" % [arm, offset])
	_assert_truck_sign_and_lamp(works, space)
	map.free()


## The broken-truck board stands on the sidewalk, in front of the west lamps.
func _assert_truck_sign_and_lamp(works: Node3D, space: PhysicsDirectSpaceState3D) -> void:
	var sign := works.get_node_or_null("RoadClosureSign3") as Label3D
	_assert(sign != null and sign.text.begins_with("SE DAÑÓ"), "the broken-truck sign is posted")
	if sign == null:
		return
	var ahead := sign.global_transform.basis.z
	var through := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		sign.global_position + ahead * 1.2,
		sign.global_position - ahead * 1.2,
	))
	_assert(not through.is_empty() and String((through["collider"] as Node).name).begins_with("RoadClosureSign3"), "the broken-truck sign has collision")
	# The sidewalk lamp just toward the roundabout from that board.
	var lamp := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(-23.2, 1.2, 6.15),
		Vector3(-19.0, 1.2, 6.15),
	))
	_assert(not lamp.is_empty(), "the lamp in front of the broken-truck sign has collision")


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
