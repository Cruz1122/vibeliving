extends SceneTree
## Headless ground-integrity test for the roundabout playtest map.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_world_ground.gd
##
## Mountains must be solid and closed, the access road must sit on the ground
## (no gap, no coplanar faces), trees must stand on the surface, hillsides must
## meet the canyon rim without a gap or a step, and the rim must bound the player.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

const PLAY_MIN := Vector2(-63.3, -89.6)
const PLAY_MAX := Vector2(63.5, 61.9)
## Hillside edges must land on the canyon meadow within this height.
const RIM_STEP_MAX := 0.1
const SAMPLE_STEP := 2.0
const RAY_TOP := 60.0
const RAY_BOTTOM := -30.0
## Anything lower than this under the playable area means the ray fell through to the void.
const MIN_GROUND_Y := -1.4
const TREE_MAX_FLOAT := 0.06
const TREE_MAX_SINK := 0.5
## The terrain tucks under the road by ROAD_CLEARANCE; allow slack but forbid a visible gap.
const ROAD_GAP_MAX := 0.12
const ROAD_GAP_MIN := 0.0
const SIDEWALK_GAP_MAX := 0.2
## Across a terrain seam the two edges must meet; slope over 4 mm stays well under this.
const SEAM_STEP_MAX := 0.01
## How far either side of a seam it is sampled.
const SEAM_PROBE := 0.002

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
	var canyon := map.get_node_or_null("CanyonRim") as CanyonRim
	var trees: PackedVector3Array = canyon.get_hill_tree_sites() if canyon != null else PackedVector3Array()
	_check(canyon != null, "the canyon rim exists")
	_check(hill != null, "the north hillside mesh exists")
	if hill != null:
		_check_mountain_collision(hill)
		_check_mountain_surface(hill)
		_check_road_gap(hill, roads)
	_check_hill_seam(map, hill)
	for _frame in 4:
		await physics_frame
	var space := map.get_world_3d().direct_space_state
	var slab := (map.get_node("PlaytestGround") as StaticBody3D).get_rid()
	_check_no_holes(space, slab)
	_check_rim_seam(space, slab, canyon)
	var trunks: Array[RID] = []
	var trunk_body := canyon.get_node_or_null(^"HillTreeCollision") as StaticBody3D if canyon != null else null
	if trunk_body != null:
		trunks.append(trunk_body.get_rid())
	_check_trees(space, trees, trunks)
	_check_rim_bounds(space)
	if _failures.is_empty():
		print("[test_world_ground] PASS: mountains are solid and closed, roads and trees sit on the ground, hills meet the canyon rim, the rim bounds the player.")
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


## The side terrains start where the north hillside ends (z = -36) and end where the southern
## terrain starts (z = 35). The surfaces are open there, so any height difference across a seam
## is a slit onto the void under the map.
func _check_hill_seam(map: Node3D, hill: MeshInstance3D) -> void:
	var sides: Array[TriangleMesh] = []
	for mesh: MeshInstance3D in map.find_children("Terreno*", "MeshInstance3D", true, false):
		if String(mesh.name) != "Terreno de acceso sur":
			sides.append(mesh.mesh.generate_triangle_mesh())
	_check(sides.size() == 2, "both side terrains exist")
	if hill == null or sides.size() != 2:
		return
	var north: Array[TriangleMesh] = [hill.mesh.generate_triangle_mesh()]
	_check_seam(north, sides, hill.mesh.get_aabb().end.z, "hillside / side terrain")
	var south_terrain := _find(map, "Terreno de acceso sur") as MeshInstance3D
	_check(south_terrain != null, "the southern terrain exists")
	if south_terrain != null:
		_check_seam(sides, [south_terrain.mesh.generate_triangle_mesh()], south_terrain.mesh.get_aabb().position.z,
				"side terrain / southern terrain")


## Walks a seam along x at `seam_z`, comparing the surface just north of it with the one just south.
## Only samples both surfaces cover count, so the core between the side terrains is skipped.
func _check_seam(north: Array[TriangleMesh], south: Array[TriangleMesh], seam_z: float, label: String) -> void:
	var bad := 0
	var checked := 0
	var worst := ""
	var x := -63.0
	while x <= 63.0:
		var outside := _top(north, Vector2(x, seam_z - SEAM_PROBE))
		var inside := _top(south, Vector2(x, seam_z + SEAM_PROBE))
		if outside != -INF and inside != -INF:
			checked += 1
			if absf(outside - inside) > SEAM_STEP_MAX:
				bad += 1
				worst = "x %.1f: %.3f north, %.3f south" % [x, outside, inside]
		x += 0.5
	_check(checked >= 60, "enough %s seam samples were checked (%d)" % [label, checked])
	_check(bad == 0, "%d points on the %s seam leave a step; last: %s" % [bad, label, worst])


func _top(meshes: Array[TriangleMesh], point: Vector2) -> float:
	var best := -INF
	for triangles in meshes:
		var hit := triangles.intersect_ray(Vector3(point.x, 100.0, point.y), Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, hit["position"].y)
	return best


## `slab` is the invisible safety floor: it must not be what the player sees or stands on.
func _check_no_holes(space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var holes := 0
	var first := ""
	var x := PLAY_MIN.x
	while x <= PLAY_MAX.x:
		var z := PLAY_MIN.y + 0.5
		while z <= PLAY_MAX.y - 0.5:
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, RAY_TOP, z), Vector3(x, RAY_BOTTOM, z))
			query.exclude = [slab]
			var hit := space.intersect_ray(query)
			if hit.is_empty() or hit["position"].y < MIN_GROUND_Y:
				holes += 1
				if first == "":
					first = "(%.0f, %.0f)" % [x, z]
			z += SAMPLE_STEP
		x += SAMPLE_STEP
	_check(holes == 0, "%d downward rays found no ground over the playable area (first at %s)" % [holes, first])


## Walks the outer edge of every hillside: it must land on the canyon meadow, relief included, with no gap.
func _check_rim_seam(space: PhysicsDirectSpaceState3D, slab: RID, canyon: CanyonRim) -> void:
	var rim_min := CanyonRim.CENTER - CanyonRim.CONTENT_HALF_SIZE
	var rim_max := CanyonRim.CENTER + CanyonRim.CONTENT_HALF_SIZE
	var bad := 0
	var worst := ""
	var t := 0.0
	while t <= 1.0:
		# Each hillside edge point is paired with the meadow point just across the seam.
		var edge: Array[Array] = [
			[Vector2(rim_min.x + 0.05, lerpf(rim_min.y, 35.0, t)), Vector2(rim_min.x - 0.05, lerpf(rim_min.y, 35.0, t))],
			[Vector2(rim_max.x - 0.05, lerpf(rim_min.y, 35.0, t)), Vector2(rim_max.x + 0.05, lerpf(rim_min.y, 35.0, t))],
			[Vector2(lerpf(rim_min.x, rim_max.x, t), rim_min.y + 0.05), Vector2(lerpf(rim_min.x, rim_max.x, t), rim_min.y - 0.05)],
		]
		for pair in edge:
			var point: Vector2 = pair[0]
			var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, RAY_TOP, point.y), Vector3(point.x, RAY_BOTTOM, point.y))
			query.exclude = [slab]
			var hit := space.intersect_ray(query)
			var across := canyon.sample_surface_height(pair[1])
			if hit.is_empty() or is_nan(across) or absf(hit["position"].y - across) > RIM_STEP_MAX:
				bad += 1
				worst = "(%.1f, %.1f) -> %s, meadow %.2f" % [point.x, point.y, str(hit.get("position", "no ground")), across]
		t += 0.02
	_check(bad == 0, "%d rim-edge samples are not flush with the meadow; last: %s" % [bad, worst])


## [param trunks] holds the tree colliders themselves, which stand on the sites being measured.
func _check_trees(space: PhysicsDirectSpaceState3D, sites: PackedVector3Array, trunks: Array[RID]) -> void:
	_check(sites.size() >= 50, "the hillside still has its trees (%d sites)" % sites.size())
	var bad := 0
	var worst := ""
	for site in sites:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(site.x, RAY_TOP, site.z), Vector3(site.x, RAY_BOTTOM, site.z), 0xFFFFFFFF, trunks))
		if hit.is_empty():
			bad += 1
			worst = "no ground at (%.1f, %.1f)" % [site.x, site.z]
			continue
		# The canyon forest plants the trunk 0.03 m above the site.
		var float_height: float = site.y + 0.03 - hit["position"].y
		if float_height > TREE_MAX_FLOAT or float_height < -TREE_MAX_SINK:
			bad += 1
			worst = "tree at (%.1f, %.1f) is %.2f m from the ground" % [site.x, site.z, float_height]
	_check(bad == 0, "%d trees are floating or buried; last: %s" % [bad, worst])


## The canyon rim is the only boundary: a player on the ground must meet it in every direction.
func _check_rim_bounds(space: PhysicsDirectSpaceState3D) -> void:
	var probes := {
		"west of the hill": [Vector3(0, 8, -60), Vector3(-300, 8, -60)],
		"east of the hill": [Vector3(0, 8, -60), Vector3(300, 8, -60)],
		"north of the hill": [Vector3(0, 8, -60), Vector3(0, 8, -300)],
		"west of the street": [Vector3(0, 1, 0), Vector3(-300, 1, 0)],
		"east of the street": [Vector3(0, 1, 0), Vector3(300, 1, 0)],
		"south of the street": [Vector3(0, 1, 0), Vector3(0, 1, 300)],
	}
	for label in probes:
		var pair: Array = probes[label]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0], pair[1]))
		_check(not hit.is_empty(), "the canyon rim stops the player %s" % label)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
