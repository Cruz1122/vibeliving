extends SceneTree
## Regression test for z-fighting at the D2 and Ntronix checkouts (playtest map).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_store_register_overlap.gd
##
## The cash register GLB authors "Plataforma de la caja" and "Zona de empaque"
## with their top faces on the same plane, so the counter top flickered where
## they overlap. The map separates those parts at load time; this test proves
## that no two visible register surfaces face the same way on the same plane,
## that each store spawns exactly one register, and that the Ntronix register
## rests on the display case glass instead of floating over the frame rail.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
## Faces closer than this along their normal are treated as coplanar. Each
## separation applied by the map stays above it even at the Ntronix register's
## ~0.15 scale.
const COPLANAR := 0.0001
const MIN_OVERLAP_AREA := 1e-6
const GLASS_GAP_MIN := 0.0003
const GLASS_GAP_MAX := 0.003

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	# _ready() assembles synchronously; inspect the source meshes before the
	# deferred static batch merges them.
	var d2 := map.get_node(^"D2/d2/Interior") as Node3D
	var ntronix := map.get_node(^"Ntronix/ntronix/Interior") as Node3D
	var d2_registers := _registers(d2)
	var nt_registers := _registers(ntronix)
	_check(d2_registers.size() == 1, "D2 spawns exactly one cash register (got %d)" % d2_registers.size())
	_check(nt_registers.size() == 1, "Ntronix spawns exactly one cash register (got %d)" % nt_registers.size())
	for register in d2_registers + nt_registers:
		var fights := _coplanar_pairs(register)
		_check(fights.is_empty(), "%s has no coplanar same-facing surfaces: %s"
			% [register.get_path(), ", ".join(fights)])
	if nt_registers.size() == 1:
		_check_rests_on_glass(nt_registers[0])
	map.queue_free()
	await process_frame
	if _failures.is_empty():
		print("[test_store_register_overlap] PASS: registers are unique, seated and free of coplanar faces.")
		quit(0)
		return
	for failure in _failures:
		print("[test_store_register_overlap] FAIL: %s" % failure)
	quit(1)


func _registers(interior: Node3D) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in interior.find_children("cash_register*", "Node3D", true, false):
		found.append(node as Node3D)
	return found


func _check_rests_on_glass(register: Node3D) -> void:
	var case := register.get_parent() as Node3D
	var glass := case.find_child("Cubierta cristal", true, false) as MeshInstance3D
	_check(glass != null, "the Ntronix display case keeps its glass top")
	if glass == null:
		return
	var glass_top := (glass.global_transform * glass.get_aabb()).end.y
	var base := INF
	for mesh: MeshInstance3D in register.find_children("*", "MeshInstance3D", true, false):
		base = minf(base, (mesh.global_transform * mesh.get_aabb()).position.y)
	var gap := base - glass_top
	_check(gap >= GLASS_GAP_MIN and gap <= GLASS_GAP_MAX,
		"the Ntronix register rests just above the glass (gap %.4f m)" % gap)


## Pairs of visible triangles from different register parts that share a plane,
## face the same way and overlap: the depth buffer cannot order them.
func _coplanar_pairs(register: Node3D) -> Array[String]:
	var tris: Array[Dictionary] = []
	for mesh: MeshInstance3D in register.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.visible:
			continue
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := mesh.global_transform * faces[i]
			var b := mesh.global_transform * faces[i + 1]
			var c := mesh.global_transform * faces[i + 2]
			var normal := (b - a).cross(c - a)
			if normal.length() < 1e-9:
				continue
			normal = normal.normalized()
			tris.append({"part": String(mesh.name), "points": [a, b, c], "normal": normal,
				"d": normal.dot(a)})
	var pairs: Array[String] = []
	for i in tris.size():
		var first: Dictionary = tris[i]
		for j in range(i + 1, tris.size()):
			var second: Dictionary = tris[j]
			if first.part == second.part:
				continue
			if (first.normal as Vector3).dot(second.normal) < 0.999:
				continue
			if absf(float(first.d) - float(second.d)) > COPLANAR:
				continue
			if _overlap_area(first, second) < MIN_OVERLAP_AREA:
				continue
			var label := "%s/%s" % [first.part, second.part]
			if label not in pairs:
				pairs.append(label)
	return pairs


func _overlap_area(first: Dictionary, second: Dictionary) -> float:
	var normal: Vector3 = first.normal
	var u := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := normal.cross(u)
	var polygon_a := PackedVector2Array()
	var polygon_b := PackedVector2Array()
	for k in 3:
		var p: Vector3 = first.points[k]
		var q: Vector3 = second.points[k]
		polygon_a.append(Vector2(u.dot(p), v.dot(p)))
		polygon_b.append(Vector2(u.dot(q), v.dot(q)))
	var area := 0.0
	for clipped in Geometry2D.intersect_polygons(polygon_a, polygon_b):
		var twice := 0.0
		for k in clipped.size():
			twice += clipped[k].cross(clipped[(k + 1) % clipped.size()])
		area += absf(twice) * 0.5
	return area


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
