class_name RoadWorks
extends Node3D
## Closes the dead end of the playground's north access road with a stylised work zone:
## traffic cones, striped barricades, a gravel mound and a "road under construction" sign.
## Everything is one vertex-coloured mesh plus one label, so it costs two draw calls.

## The north road climbs at a constant grade from (z -38, y 0.18) to its end at (z -58.5).
## Measured by raycasting the roundabout model; update both if the road model changes.
const ROAD_START := Vector2(-38.0, 0.18)
const ROAD_GRADE := 0.287
const ROAD_END_Z := -58.5
const ROAD_HALF_WIDTH := 5.75

const ORANGE := Color(0.98, 0.42, 0.06)
const WHITE := Color(0.96, 0.96, 0.92)
const RUBBER := Color(0.10, 0.10, 0.11)
const RED := Color(0.86, 0.12, 0.10)
const STEEL := Color(0.46, 0.48, 0.52)
const SIGN_YELLOW := Color(1.0, 0.78, 0.10)
const GRAVEL_DARK := Color(0.42, 0.36, 0.30)
const GRAVEL_LIGHT := Color(0.62, 0.55, 0.46)

const CONE_SITES := [
	Vector2(-4.6, -55.2), Vector2(-3.0, -55.6), Vector2(-1.4, -55.9), Vector2(0.2, -56.0),
	Vector2(1.8, -55.9), Vector2(3.4, -55.6), Vector2(4.9, -55.2),
	Vector2(-5.2, -50.5), Vector2(5.2, -50.5), Vector2(-5.2, -46.0), Vector2(5.2, -46.0),
]
const BARRICADE_XS := [-3.8, 0.0, 3.8]
const BARRICADE_Z := -57.4
const BARRICADE_WIDTH := 3.4
const SIGN_SITE := Vector2(6.3, -53.0)
const GRAVEL_SITE := Vector3(-1.5, 5.6, -61.0)

var _mesh: ArrayMesh


func _ready() -> void:
	var visual := MeshInstance3D.new()
	visual.name = "RoadWorksVisual"
	visual.mesh = get_mesh()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	visual.material_override = material
	add_child(visual)
	_add_sign_label()
	_add_barricade_collision()


## Height of the road surface at [param z], valid between the road start and its end.
static func road_height(z: float) -> float:
	return ROAD_START.y + (ROAD_START.x - z) * ROAD_GRADE


func get_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _build_mesh()
	return _mesh


func _build_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for site: Vector2 in CONE_SITES:
		_append_cone(surface, _on_road(site.x, site.y))
	for x: float in BARRICADE_XS:
		_append_barricade(surface, _on_road(x, BARRICADE_Z))
	_append_sign_post(surface, _on_road(SIGN_SITE.x, SIGN_SITE.y))
	_append_gravel(surface, Transform3D(Basis.IDENTITY, GRAVEL_SITE))
	var mesh := surface.commit() as ArrayMesh
	mesh.resource_name = "road_works"
	return mesh


## Transform standing on the road at (x, z), pitched to the road grade.
func _on_road(x: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, atan(ROAD_GRADE)), Vector3(x, road_height(z), z))


func _append_cone(surface: SurfaceTool, at: Transform3D) -> void:
	_append_box(surface, at, Vector3(0.0, 0.03, 0.0), Vector3(0.56, 0.06, 0.56), RUBBER)
	_append_frustum(surface, at, 0.06, 0.30, 0.25, 0.20, ORANGE)
	_append_frustum(surface, at, 0.30, 0.46, 0.20, 0.165, WHITE)
	_append_frustum(surface, at, 0.46, 0.75, 0.165, 0.04, ORANGE)


func _append_barricade(surface: SurfaceTool, at: Transform3D) -> void:
	var half := BARRICADE_WIDTH * 0.5
	for side in [-1.0, 1.0]:
		var x: float = side * (half - 0.25)
		_append_box(surface, at, Vector3(x, 0.55, 0.22), Vector3(0.09, 1.12, 0.09), STEEL)
		_append_box(surface, at, Vector3(x, 0.55, -0.22), Vector3(0.09, 1.12, 0.09), STEEL)
		_append_box(surface, at, Vector3(x, 0.04, 0.0), Vector3(0.14, 0.08, 0.62), RUBBER)
	var stripes := 7
	var stripe_width := BARRICADE_WIDTH / float(stripes)
	for board_y in [0.92, 0.52]:
		for index in stripes:
			var x := -half + stripe_width * (float(index) + 0.5)
			var color := RED if index % 2 == 0 else WHITE
			_append_box(surface, at, Vector3(x, board_y, 0.0), Vector3(stripe_width, 0.24, 0.05), color)


func _append_sign_post(surface: SurfaceTool, at: Transform3D) -> void:
	_append_box(surface, at, Vector3(0.0, 1.05, 0.0), Vector3(0.10, 2.1, 0.10), STEEL)
	_append_box(surface, at, Vector3(0.0, 1.85, 0.06), Vector3(2.2, 0.9, 0.05), SIGN_YELLOW)
	_append_box(surface, at, Vector3(0.0, 1.85, 0.03), Vector3(2.32, 1.02, 0.03), RUBBER)


func _append_gravel(surface: SurfaceTool, at: Transform3D) -> void:
	var sides := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var radii := PackedFloat32Array()
	for side in sides:
		radii.append(rng.randf_range(2.1, 2.8))
	var apex := Vector3(0.3, 1.6, -0.2)
	for side in sides:
		var next := (side + 1) % sides
		var angle_a := TAU * float(side) / float(sides)
		var angle_b := TAU * float(next) / float(sides)
		var a := Vector3(cos(angle_a) * radii[side], 0.0, sin(angle_a) * radii[side])
		var b := Vector3(cos(angle_b) * radii[next], 0.0, sin(angle_b) * radii[next])
		var mid_a := a * 0.55 + Vector3(0.0, 0.95, 0.0)
		var mid_b := b * 0.55 + Vector3(0.0, 0.95, 0.0)
		var color := GRAVEL_DARK.lerp(GRAVEL_LIGHT, rng.randf())
		_append_triangle(surface, at, a, b, mid_b, color, Vector3.ZERO)
		_append_triangle(surface, at, a, mid_b, mid_a, color.darkened(0.06), Vector3.ZERO)
		_append_triangle(surface, at, mid_a, mid_b, apex, color.lightened(0.08), Vector3.ZERO)


func _append_frustum(
	surface: SurfaceTool, at: Transform3D, y0: float, y1: float, r0: float, r1: float, color: Color
) -> void:
	var sides := 10
	for side in sides:
		var angle_a := TAU * float(side) / float(sides)
		var angle_b := TAU * float(side + 1) / float(sides)
		var dir_a := Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b := Vector3(cos(angle_b), 0.0, sin(angle_b))
		var a := dir_a * r0 + Vector3(0.0, y0, 0.0)
		var b := dir_b * r0 + Vector3(0.0, y0, 0.0)
		var c := dir_b * r1 + Vector3(0.0, y1, 0.0)
		var d := dir_a * r1 + Vector3(0.0, y1, 0.0)
		var shade := color.darkened(0.08 * float(side % 2))
		_append_triangle(surface, at, a, b, c, shade, Vector3(0.0, y0, 0.0))
		_append_triangle(surface, at, a, c, d, shade, Vector3(0.0, y0, 0.0))


func _append_box(surface: SurfaceTool, at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	for face in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		var a: Vector3 = center + corners[face[0]]
		var b: Vector3 = center + corners[face[1]]
		var c: Vector3 = center + corners[face[2]]
		var d: Vector3 = center + corners[face[3]]
		_append_triangle(surface, at, a, b, c, color, center)
		_append_triangle(surface, at, a, c, d, color, center)


## Emits one flat-shaded triangle facing away from [param inside] (local space).
func _append_triangle(
	surface: SurfaceTool, at: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3
) -> void:
	var normal := (b - a).cross(c - a)
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		var swapped := b
		b = c
		c = swapped
	var world_a := at * a
	var world_b := at * b
	var world_c := at * c
	var world_normal := (world_b - world_a).cross(world_c - world_a).normalized()
	# Godot treats clockwise triangles as front faces; emit against the outward normal.
	for point in [world_a, world_c, world_b]:
		surface.set_color(color)
		surface.set_normal(world_normal)
		surface.add_vertex(point)


func _add_sign_label() -> void:
	var label := Label3D.new()
	label.name = "RoadWorksSign"
	label.text = "VÍA EN\nCONSTRUCCIÓN"
	label.modulate = RUBBER
	label.outline_size = 0
	label.font_size = 64
	label.pixel_size = 0.0045
	label.line_spacing = -6.0
	label.double_sided = false
	label.transform = _on_road(SIGN_SITE.x, SIGN_SITE.y) * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.85, 0.095))
	add_child(label)


func _add_barricade_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "RoadWorksCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(ROAD_HALF_WIDTH * 2.0 + 1.4, 1.2, 0.7)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = _on_road(0.0, BARRICADE_Z) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	body.add_child(collision)
	add_child(body)
