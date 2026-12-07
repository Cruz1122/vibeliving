extends SceneTree
## Road works at the north road's dead end: faces render front-side and the barricade line
## spans the whole carriageway.

const RoadWorksScript := preload("res://game/world/environment/road_works.gd")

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
	if _failures.is_empty():
		print("OK: road works face outward and close the north road's dead end.")
		quit(0)
	else:
		print("FAIL: road works checks failed:")
		for failure in _failures:
			print(" - ", failure)
		quit(1)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
