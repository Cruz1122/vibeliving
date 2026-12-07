extends SceneTree
## Headless ground-integrity test for the roundabout playtest map.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_world_ground.gd
##
## Mountains must be solid and closed, the access road must sit on the ground
## (no gap, no coplanar faces), trees must stand on the surface, and nothing may
## let the player reach the void under the map.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

const PLAY_MIN := Vector2(-62.0, -88.0)
const PLAY_MAX := Vector2(62.0, 62.0)
const SAMPLE_STEP := 2.0
const RAY_TOP := 60.0
const RAY_BOTTOM := -30.0
## Anything lower than this under the playable area means the ray fell through to the void.
const MIN_GROUND_Y := -0.5
const TREE_MAX_FLOAT := 0.06
const TREE_MAX_SINK := 0.5
## The terrain tucks under the road by ROAD_CLEARANCE; allow slack but forbid a visible gap.
const ROAD_GAP_MAX := 0.12
const ROAD_GAP_MIN := 0.0
const SIDEWALK_GAP_MAX := 0.2

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	# _ready has run; the deferred static batching has not, so named meshes still exist.
	var hill := _find(map, "Ladera") as MeshInstance3D
	var roads: Array[TriangleMesh] = []
	for mesh: MeshInstance3D in map.find_children("Salida norte · *", "MeshInstance3D", true, false):
		if not String(mesh.name).contains("Eje") and not String(mesh.name).contains("bordillo"):
			roads.append(mesh.mesh.generate_triangle_mesh())
	var trees := _collect_trunks(map)
	_check(hill != null, "the north hillside mesh exists")
	if hill != null:
		_check_mountain_collision(hill)
		_check_mountain_surface(hill)
		_check_road_gap(hill, roads)
	for _frame in 4:
		await physics_frame
	var space := map.get_world_3d().direct_space_state
	_check_no_holes(space)
	_check_trees(space, trees)
	_check_walls(space)
	if _failures.is_empty():
		print("[test_world_ground] PASS: mountains are solid and closed, roads and trees sit on the ground, the rim is walled.")
		quit(0)
		return
	for failure in _failures:
		print("[test_world_ground] FAIL: %s" % failure)
	quit(1)


func _find(root: Node, prefix: String) -> Node:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).begins_with(prefix):
			return node
	return null


func _collect_trunks(map: Node3D) -> Array[AABB]:
	var found: Array[AABB] = []
	for mesh: MeshInstance3D in map.find_children("Tronco*", "MeshInstance3D", true, false):
		found.append(mesh.global_transform * mesh.mesh.get_aabb())
	return found


func _check_mountain_collision(hill: MeshInstance3D) -> void:
	var shapes := hill.find_children("*", "CollisionShape3D", true, false)
	_check(not shapes.is_empty() and (shapes[0] as CollisionShape3D).shape is ConcavePolygonShape3D,
			"the north hillside has trimesh collision")


func _check_mountain_surface(hill: MeshInstance3D) -> void:
	var arrays := hill.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var up := 0
	var steep := 0
	var total := indices.size() / 3
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var face := (vertices[indices[i + 2]] - a).cross(vertices[indices[i + 1]] - a).normalized()
		if face.y > 0.1:
			up += 1
			if face.y < cos(deg_to_rad(50.0)):
				steep += 1
	var top_faces := 0
	for normal in normals:
		if normal.y > 0.3:
			top_faces += 1
	_check(top_faces > 0, "the hillside has smooth normals")
	_check(up > total * 0.5, "the hillside surface faces up (%d of %d triangles)" % [up, total])
	_check(float(steep) / maxf(up, 1.0) < 0.05, "the hillside is walkable-smooth: %d steep of %d upward triangles" % [steep, up])
	_check(vertices.size() > 400 and arrays[Mesh.ARRAY_INDEX] != null, "the hillside is a shared-vertex mesh, not flat-shaded facets")
	var floor_y := INF
	for vertex in vertices:
		floor_y = minf(floor_y, vertex.y)
	_check(floor_y < -5.0, "the hillside edges drop into a skirt instead of ending open (lowest y %.1f)" % floor_y)


func _check_road_gap(hill: MeshInstance3D, roads: Array[TriangleMesh]) -> void:
	var ground := hill.mesh.generate_triangle_mesh()
	_check(not roads.is_empty(), "the north access road mesh exists")
	var checked := 0
	for z in [-40.0, -44.0, -48.0, -52.0, -56.0]:
		for x in [-6.5, -5.0, -2.0, 0.0, 2.0, 5.0, 6.5]:
			var road := _top(roads, Vector2(x, z))
			var land := ground.intersect_ray(Vector3(x, 100.0, z), Vector3.DOWN)
			if road == -INF or land.is_empty():
				continue
			checked += 1
			var gap: float = road - land["position"].y
			# The sidewalk's outer edge is flush; its underside may slope away, hidden by the surface.
			var allowed := SIDEWALK_GAP_MAX if absf(x) > 6.0 else ROAD_GAP_MAX
			_check(gap >= ROAD_GAP_MIN and gap <= allowed,
					"the road at (%.1f, %.0f) sits %.3f m above the hillside (want %.2f..%.2f)" % [x, z, gap, ROAD_GAP_MIN, allowed])
	_check(checked >= 30, "enough road samples were checked (%d)" % checked)


func _top(meshes: Array[TriangleMesh], point: Vector2) -> float:
	var best := -INF
	for triangles in meshes:
		var hit := triangles.intersect_ray(Vector3(point.x, 100.0, point.y), Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, hit["position"].y)
	return best


func _check_no_holes(space: PhysicsDirectSpaceState3D) -> void:
	var holes := 0
	var first := ""
	var x := PLAY_MIN.x
	while x <= PLAY_MAX.x:
		var z := PLAY_MIN.y + 0.5
		while z <= PLAY_MAX.y - 0.5:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, RAY_TOP, z), Vector3(x, RAY_BOTTOM, z)))
			if hit.is_empty() or hit["position"].y < MIN_GROUND_Y:
				holes += 1
				if first == "":
					first = "(%.0f, %.0f)" % [x, z]
			z += SAMPLE_STEP
		x += SAMPLE_STEP
	_check(holes == 0, "%d downward rays found no ground over the playable area (first at %s)" % [holes, first])


func _check_trees(space: PhysicsDirectSpaceState3D, trunks: Array[AABB]) -> void:
	_check(trunks.size() >= 60, "the map still has its trees (%d trunks)" % trunks.size())
	var bad := 0
	var worst := ""
	for box in trunks:
		var center := box.get_center()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(center.x, RAY_TOP, center.z), Vector3(center.x, RAY_BOTTOM, center.z)))
		if hit.is_empty():
			bad += 1
			worst = "no ground at (%.1f, %.1f)" % [center.x, center.z]
			continue
		var float_height: float = box.position.y - hit["position"].y
		if float_height > TREE_MAX_FLOAT or float_height < -TREE_MAX_SINK:
			bad += 1
			worst = "trunk at (%.1f, %.1f) is %.2f m from the ground" % [center.x, center.z, float_height]
	_check(bad == 0, "%d trees are floating or buried; last: %s" % [bad, worst])


func _check_walls(space: PhysicsDirectSpaceState3D) -> void:
	var probes := {
		"west of the hill": [Vector3(0, 30, -60), Vector3(-80, 30, -60)],
		"east of the hill": [Vector3(0, 30, -60), Vector3(80, 30, -60)],
		"north of the hill": [Vector3(0, 30, -60), Vector3(0, 30, -120)],
		"west of the street": [Vector3(0, 1, 0), Vector3(-80, 1, 0)],
		"east of the street": [Vector3(0, 1, 0), Vector3(80, 1, 0)],
		"south of the street": [Vector3(0, 1, 0), Vector3(0, 1, 80)],
	}
	for label in probes:
		var pair: Array = probes[label]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0], pair[1]))
		_check(not hit.is_empty(), "a wall stops the player %s" % label)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
