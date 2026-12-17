extends RefCounted
## The mannequins' sneakers, built in place of the imported pair. Its two shoes were
## different meshes and its rubber met the canvas in a jagged line of grey teeth:
## both feet now wear one low-poly shoe, mirrored, with a level sole, a rounded toe
## and laces over the instep. The imported pair gives the materials (canvas first,
## rubber second), where each foot stands and the bone each one follows.

## Cross-sections from the heel to the toe: distance from the back of the imported
## heel, half-width at the top of the sole, height of the upper's top.
const STATIONS: Array[Vector3] = [
	Vector3(-0.003, 0.024, 0.117),
	Vector3(0.005, 0.040, 0.121),
	Vector3(0.021, 0.051, 0.125),
	Vector3(0.047, 0.058, 0.125),
	Vector3(0.077, 0.064, 0.125),
	Vector3(0.107, 0.069, 0.125),
	Vector3(0.122, 0.070, 0.114),
	Vector3(0.142, 0.070, 0.106),
	Vector3(0.162, 0.067, 0.101),
	Vector3(0.182, 0.061, 0.095),
	Vector3(0.200, 0.052, 0.080),
	Vector3(0.213, 0.040, 0.064),
	Vector3(0.223, 0.022, 0.048),
]
const SOLE_TOP := 0.024
## The profile's edge across the top, between its two highest corners.
const TOP_EDGE := 5
const TOP_HALF := 0.38
const SOLE_BOTTOM := -0.004
## The lacing runs along the flat top between these stations.
const LACES_FROM := 6
const LACES_TO := 9
## Where the canvas print is plain, and its lacing (u across the foot, v along it).
const CANVAS_UV := Vector2(0.08, 0.92)
const RUBBER_UV := Vector2(0.5, 0.5)
const LACES_U := Vector2(0.30, 0.70)
const LACES_V := Vector2(0.57, 0.26)


## A pair of sneakers in [param imported]'s space, skinned to the same bones.
static func build(imported: Mesh) -> ArrayMesh:
	var feet := _feet(imported)
	var canvas := SurfaceTool.new()
	var rubber := SurfaceTool.new()
	for tool: SurfaceTool in [canvas, rubber]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for foot: Dictionary in feet:
		_shoe(foot, canvas, rubber)
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in [canvas, rubber]:
		# Indexed like the imported meshes: the body's cover test reads the indices.
		tool.index()
		tool.commit(mesh)
	mesh.surface_set_material(0, imported.surface_get_material(0))
	mesh.surface_set_material(1, imported.surface_get_material(imported.get_surface_count() - 1))
	return mesh


## Each foot of the imported pair: the side (1 left, -1 right), the bone its
## vertices follow, and the pair's shared measures, the same for both feet.
static func _feet(imported: Mesh) -> Array[Dictionary]:
	var arrays := imported.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var per_bone := bones.size() / vertices.size()
	var low := {1: Vector3.INF, -1: Vector3.INF}
	var high := {1: -Vector3.INF, -1: -Vector3.INF}
	var bone := {1: 0, -1: 0}
	for i in vertices.size():
		var side := 1 if vertices[i].x > 0.0 else -1
		low[side] = (low[side] as Vector3).min(vertices[i])
		high[side] = (high[side] as Vector3).max(vertices[i])
		bone[side] = bones[i * per_bone]
	var left_x := (low[1] as Vector3).x + (high[1] as Vector3).x
	var right_x := (low[-1] as Vector3).x + (high[-1] as Vector3).x
	var center := (left_x - right_x) / 4.0
	var heel := minf((low[1] as Vector3).z, (low[-1] as Vector3).z)
	var feet: Array[Dictionary] = []
	for side: int in [1, -1]:
		feet.append({"side": side, "bone": bone[side], "x": center * side, "heel": heel})
	return feet


## The trousers end at HEM_Y in a tube around each ankle (HEM_CENTER from the foot's
## centre, HEM_RADII across and along). Above it the shoe stood out of the tube and
## the hem looked bitten: there the shoe is drawn into the tube, easing in from
## HEM_EASE below the hem.
const HEM_Y := 0.106
const HEM_EASE := 0.02
const HEM_CENTER_Z := 0.012
const HEM_RADII := Vector2(0.056, 0.074)
static func _under_hem(point: Vector3, foot: Dictionary) -> Vector3:
	var reach := smoothstep(HEM_Y - HEM_EASE, HEM_Y, point.y)
	if reach <= 0.0:
		return point
	var offset := Vector2(point.x - float(foot["x"]), point.z - HEM_CENTER_Z)
	var size := Vector2(offset.x / HEM_RADII.x, offset.y / HEM_RADII.y).length()
	if size <= 1.0:
		return point
	var inside := offset / size
	offset = offset.lerp(inside, reach)
	return Vector3(float(foot["x"]) + offset.x, point.y, HEM_CENTER_Z + offset.y)


## One shoe: each cross-section is a ring around the foot, the rings are joined
## along the foot and the two end rings are closed.
static func _shoe(foot: Dictionary, canvas: SurfaceTool, rubber: SurfaceTool) -> void:
	var rings: Array[PackedVector3Array] = []
	for station in STATIONS:
		var ring := PackedVector3Array()
		for corner in _profile(station.y, station.z):
			ring.append(_under_hem(Vector3(foot["x"] + corner.x * foot["side"], corner.y, foot["heel"] + station.x), foot))
		rings.append(ring)
	var count := rings[0].size()
	var side := float(foot["side"])
	for s in rings.size() - 1:
		for i in count:
			var j := (i + 1) % count
			var quad := [rings[s][i], rings[s][j], rings[s + 1][j], rings[s + 1][i]]
			# The profile runs clockwise on the left foot, the other way on the right.
			var outward := (rings[s + 1][i] - rings[s][i]).cross(rings[s][j] - rings[s][i]) * side
			var laces := s >= LACES_FROM and s < LACES_TO and i == TOP_EDGE
			_quad(quad, outward, _rubber_edge(i), laces, foot, canvas, rubber)
	for end: int in [0, rings.size() - 1]:
		var outward := Vector3.BACK if end > 0 else Vector3.FORWARD
		for row in count / 2 - 1:
			var quad := [rings[end][row], rings[end][row + 1], rings[end][count - 2 - row], rings[end][count - 1 - row]]
			_quad(quad, outward, row < 2, false, foot, canvas, rubber)


## Corners of a cross-section of half-width [param width] and top [param top],
## clockwise seen from the heel on the left foot: the rubber's base, its top edge and
## its lip, then up the canvas, over the top and down the other side.
static func _profile(width: float, top: float) -> PackedVector2Array:
	var rise := top - SOLE_TOP
	var half := PackedVector2Array([
		Vector2(0.92, SOLE_BOTTOM), Vector2(1.0, SOLE_TOP), Vector2(0.94, SOLE_TOP + 0.003),
		Vector2(0.95, SOLE_TOP + 0.45 * rise), Vector2(0.80, SOLE_TOP + 0.85 * rise), Vector2(TOP_HALF, top),
	])
	var corners := PackedVector2Array()
	for corner in half:
		corners.append(Vector2(-corner.x * width, corner.y))
	for k in range(half.size() - 1, -1, -1):
		corners.append(Vector2(half[k].x * width, half[k].y))
	return corners


## Whether the band from profile corner [param i] to the next one is rubber: the
## base, the sole's sides and its lip.
static func _rubber_edge(i: int) -> bool:
	return i <= 1 or i >= 9


static func _quad(quad: Array, outward: Vector3, is_rubber: bool, laces: bool, foot: Dictionary, canvas: SurfaceTool, rubber: SurfaceTool) -> void:
	var tool := rubber if is_rubber else canvas
	for triangle in [[quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]]:
		var a: Vector3 = triangle[0]
		var b: Vector3 = triangle[1]
		var c: Vector3 = triangle[2]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-12:
			continue
		normal = normal.normalized()
		# Outward, away from the inside of the shoe; Godot draws the side whose
		# corners run clockwise.
		if normal.dot(outward) < 0.0:
			normal = -normal
		var corners := [a, c, b] if (b - a).cross(c - a).dot(normal) > 0.0 else [a, b, c]
		for corner: Vector3 in corners:
			tool.set_normal(normal)
			tool.set_uv(_uv(corner, is_rubber, laces, foot))
			tool.set_bones(PackedInt32Array([foot["bone"], 0, 0, 0]))
			tool.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
			tool.add_vertex(corner)


static func _uv(corner: Vector3, is_rubber: bool, laces: bool, foot: Dictionary) -> Vector2:
	if is_rubber:
		return RUBBER_UV
	if not laces:
		return CANVAS_UV
	var from: Vector3 = STATIONS[LACES_FROM]
	var to: Vector3 = STATIONS[LACES_TO]
	var along := inverse_lerp(foot["heel"] + from.x, foot["heel"] + to.x, corner.z)
	var width := lerpf(from.y, to.y, clampf(along, 0.0, 1.0)) * TOP_HALF
	var across := inverse_lerp(-width, width, corner.x - float(foot["x"]))
	return Vector2(lerpf(LACES_U.x, LACES_U.y, across), lerpf(LACES_V.x, LACES_V.y, along))
