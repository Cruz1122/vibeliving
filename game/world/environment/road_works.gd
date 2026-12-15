class_name RoadWorks
extends Node3D
## Closes the dead end of every playground road with a stylised, slightly absurd reason.
## North: a work zone (cones, barricades, gravel, "road under construction" sign). The flat
## south, east and west arms each get their own: a landslide with a fallen pine, a bridge with
## a missing chunk, and a broken-down moving truck spilling crates.
## Everything is one vertex-coloured mesh plus one label per sign: one draw call for the
## geometry, and one static collision body per closure.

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
const ROCK_DARK := Color(0.42, 0.35, 0.27)
const ROCK_LIGHT := Color(0.68, 0.56, 0.42)
const CONCRETE := Color(0.68, 0.68, 0.66)
const PIT_RIM := Color(0.20, 0.17, 0.15)
const PIT_VOID := Color(0.03, 0.03, 0.035)
const LOG_BARK := Color(0.30, 0.16, 0.07)
const PINE_DARK := Color(0.04, 0.20, 0.06)
const PINE_LIGHT := Color(0.14, 0.39, 0.10)
const BEAM_YELLOW := Color(0.92, 0.66, 0.08)
const TRUCK_WHITE := Color(0.93, 0.93, 0.89)
const TRUCK_BLUE := Color(0.16, 0.34, 0.68)
const TRUCK_CAB := Color(0.78, 0.14, 0.11)
const GLASS := Color(0.14, 0.20, 0.27)
const SMOKE := Color(0.62, 0.62, 0.64)
const CRATE_WOOD := Color(0.62, 0.45, 0.25)

## The flat arms end 34.5 m from the roundabout centre. Each closure lives in a frame whose
## origin is the centre of that road end and whose -Z axis points out of the playable street,
## so local +Z runs back along the carriageway toward the roundabout.
const ARM_END := 34.5
const ARM_OUTWARD := {
	&"south": Vector3(0.0, 0.0, 1.0),
	&"east": Vector3(1.0, 0.0, 0.0),
	&"west": Vector3(-1.0, 0.0, 0.0),
}
## Half-width covered by a closure's collision: carriageway plus both sidewalks and a margin.
const CLOSURE_REACH := 8.0
const CLOSURE_HEIGHT := 2.2
const ROCK_SINK := 0.05
## Taller than wide-and-short so the four-line joke keeps the text size of the other boards.
const SIGN_BOARD := Vector2(2.2, 1.3)

const CONE_SITES := [
	Vector2(-4.6, -55.2), Vector2(-3.0, -55.6), Vector2(-1.4, -55.9), Vector2(0.2, -56.0),
	Vector2(1.8, -55.9), Vector2(3.4, -55.6), Vector2(4.9, -55.2),
	Vector2(-5.2, -50.5), Vector2(5.2, -50.5), Vector2(-5.2, -46.0), Vector2(5.2, -46.0),
]
const BARRICADE_XS := [-3.8, 0.0, 3.8]
const BARRICADE_Z := -57.4
const BARRICADE_WIDTH := 3.4
## Edge to edge of the three barricades standing side by side.
const BARRICADE_SPAN := 11.0
const SIGN_SITE := Vector2(6.3, -53.0)
const GRAVEL_SITE := Vector3(-1.5, 5.6, -61.0)

var _mesh: ArrayMesh
var _rng := RandomNumberGenerator.new()
var _signs: Array[Dictionary] = []


func _ready() -> void:
	var visual := MeshInstance3D.new()
	visual.name = "RoadWorksVisual"
	visual.mesh = get_mesh()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	visual.material_override = material
	add_child(visual)
	_add_sign_labels()
	_add_barricade_collision()
	for arm: StringName in ARM_OUTWARD:
		_add_closure_collision(arm)


## Frame of the closure at the end of a flat arm; see [constant ARM_END].
static func arm_frame(arm: StringName) -> Transform3D:
	var outward: Vector3 = ARM_OUTWARD[arm]
	return Transform3D(Basis.looking_at(outward, Vector3.UP), outward * ARM_END)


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
	_rng.seed = 20261211
	_signs.clear()
	for site: Vector2 in CONE_SITES:
		_append_cone(surface, _on_road(site.x, site.y))
	for x: float in BARRICADE_XS:
		_append_barricade(surface, _on_road(x, BARRICADE_Z))
	_append_sign(surface, _on_road(SIGN_SITE.x, SIGN_SITE.y), "VÍA EN\nCONSTRUCCIÓN\n(ENTREGA:\nALGÚN DÍA)", SIGN_BOARD)
	_append_gravel(surface, Transform3D(Basis.IDENTITY, GRAVEL_SITE))
	_append_landslide(surface, arm_frame(&"south"))
	_append_broken_bridge(surface, arm_frame(&"east"))
	_append_broken_truck(surface, arm_frame(&"west"))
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
	for side: float in [-1.0, 1.0]:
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


## Posts a board facing +Z of [param at] and records its text for [method _add_sign_labels].
func _append_sign(surface: SurfaceTool, at: Transform3D, text: String, board: Vector2) -> void:
	var center_y := 1.5 + board.y * 0.5
	_append_box(surface, at, Vector3(0.0, (center_y + board.y * 0.5 + 0.1) * 0.5, 0.0),
		Vector3(0.10, center_y + board.y * 0.5 + 0.1, 0.10), STEEL)
	_append_box(surface, at, Vector3(0.0, center_y, 0.06), Vector3(board.x, board.y, 0.05), SIGN_YELLOW)
	_append_box(surface, at, Vector3(0.0, center_y, 0.03), Vector3(board.x + 0.12, board.y + 0.12, 0.03), RUBBER)
	_signs.append({
		"frame": at * Transform3D(Basis.IDENTITY, Vector3(0.0, center_y, 0.095)),
		"text": text,
		"board": board,
		"solid": true,
	})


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
	surface: SurfaceTool, at: Transform3D, y0: float, y1: float, r0: float, r1: float, color: Color, sides: int = 10
) -> void:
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


func _add_sign_labels() -> void:
	for index in _signs.size():
		var spec: Dictionary = _signs[index]
		var label := _make_label(spec["text"], spec["board"], spec.get("color", RUBBER))
		label.name = "RoadWorksSign" if index == 0 else "RoadClosureSign%d" % index
		label.transform = spec["frame"]
		add_child(label)
		if spec.get("solid", false):
			_add_sign_solid(label, spec["board"])


## The board and its post are only painted into the shared mesh. A matching body
## stops a walker from passing through the sign.
func _add_sign_solid(label: Label3D, board: Vector2) -> void:
	var body := StaticBody3D.new()
	body.name = "%sSolid" % label.name
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = label.transform
	var center_y := 1.5 + board.y * 0.5
	var board_collision := CollisionShape3D.new()
	var board_box := BoxShape3D.new()
	board_box.size = Vector3(board.x, board.y, 0.08)
	board_collision.shape = board_box
	# The lettering sits just in front of the yellow board.
	board_collision.position = Vector3(0.0, 0.0, -0.035)
	body.add_child(board_collision)
	var post_height := center_y + board.y * 0.5 + 0.1
	var post_collision := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = 0.06
	post.height = post_height
	post_collision.shape = post
	post_collision.position = Vector3(0.0, post_height * 0.5 - center_y, -0.095)
	body.add_child(post_collision)
	add_child(body)


## Sizes the text so the longest line fills about 90% of [param board] and all lines fit its height.
func _make_label(text: String, board: Vector2, color: Color = RUBBER) -> Label3D:
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.outline_size = 0
	label.font_size = 64
	label.line_spacing = -6.0
	label.double_sided = false
	label.pixel_size = minf(board.x * 0.9 / (float(longest) * 35.2), board.y * 0.82 / (float(lines.size()) * 58.0))
	return label


func _add_barricade_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "RoadWorksCollision"
	var shape := BoxShape3D.new()
	# Curb to curb: the slats stop 0.25 m short of each curb, a gap too narrow to walk through.
	shape.size = Vector3(ROAD_HALF_WIDTH * 2.0, 1.2, 0.7)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = _on_road(0.0, BARRICADE_Z) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	body.add_child(collision)
	add_child(body)


func _add_closure_collision(arm: StringName) -> void:
	var body := StaticBody3D.new()
	body.name = "RoadClosureCollision_%s" % arm
	# Each box hugs the visible blockage, so nothing invisible stands in front of the pit or
	# beside the truck: south is the rock pile, east the three barricades, west the truck.
	var half_width := CLOSURE_REACH
	var height := CLOSURE_HEIGHT
	var depth := 6.4
	var center_z := 3.6
	match arm:
		&"east":
			half_width = BARRICADE_SPAN * 0.5
			height = 1.2
			depth = 0.7
			center_z = 3.0
		&"west":
			depth = 3.0
			center_z = 3.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(half_width * 2.0, height, depth)
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	collision.transform = arm_frame(arm) * Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, center_z))
	body.add_child(collision)
	add_child(body)


# --- South: landslide -----------------------------------------------------------------------


func _append_landslide(surface: SurfaceTool, at: Transform3D) -> void:
	for row in 4:
		var z := 1.8 + float(row) * 1.1
		for column in 9:
			var x := -7.2 + float(column) * 1.8 + _rng.randf_range(-0.35, 0.35)
			var heap := 1.0 - minf(absf(x) / 11.0, 0.6)
			var color := ROCK_DARK.lerp(ROCK_LIGHT, _rng.randf())
			_append_rock(surface, at, Vector3(x, 0.0, z + _rng.randf_range(-0.25, 0.25)),
				_rng.randf_range(1.0, 1.5), _rng.randf_range(1.2, 2.5) * heap + 0.4, _rng.randf() * TAU, color)
	# The pine came down with the hill: root ball on the left, crown resting on the right.
	var root := Vector3(-6.4, 1.2, 5.9)
	var tip := Vector3(4.6, 2.65, 1.1)
	_append_log(surface, at, root, tip, 0.5, 0.2, 8, LOG_BARK)
	_append_octahedron(surface, at, root + Vector3(-0.1, -0.15, 0.1), Vector3(0.95, 0.75, 0.9), LOG_BARK.darkened(0.25), LOG_BARK)
	for crown in [Vector3(2.8, 2.45, 1.7), Vector3(4.1, 2.75, 1.0), Vector3(5.4, 2.4, 0.5)]:
		_append_octahedron(surface, at, crown, Vector3(1.15, 0.8, 1.05), PINE_DARK, PINE_LIGHT)
	_append_sign(surface, at * Transform3D(Basis.IDENTITY, Vector3(-6.4, 0.0, 8.5)),
		"DERRUMBE\nEL CERRO SE CANSÓ", Vector2(3.0, 1.1))
	for x in [-5.0, 5.0]:
		_append_cone(surface, at * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 7.4)))


# --- East: bridge with a missing chunk ------------------------------------------------------


func _append_broken_bridge(surface: SurfaceTool, at: Transform3D) -> void:
	var half := ROAD_HALF_WIDTH
	# The void sits 3-5 cm above the asphalt: enough to avoid z-fighting, flat enough to read as a hole.
	_append_box(surface, at, Vector3(0.0, 0.015, 7.2), Vector3(half * 2.0, 0.03, 5.4), PIT_RIM)
	_append_box(surface, at, Vector3(0.0, 0.03, 7.2), Vector3(half * 2.0 - 1.1, 0.02, 4.2), PIT_VOID)
	for z in [4.4, 10.0]:
		for index in 6:
			var x := -half + 0.9 + float(index) * ((half * 2.0 - 1.8) / 5.0) + _rng.randf_range(-0.2, 0.2)
			_append_rock(surface, at, Vector3(x, 0.03, z + _rng.randf_range(-0.15, 0.15)),
				_rng.randf_range(0.35, 0.55), _rng.randf_range(0.12, 0.28), _rng.randf() * TAU, CONCRETE.darkened(_rng.randf() * 0.2))
	# Two girders cantilever from the near side and stop short of the far one.
	for x in [-2.4, 2.4]:
		_append_box(surface, at, Vector3(x, 0.45, 6.2), Vector3(0.08, 0.5, 5.2), BEAM_YELLOW)
		_append_box(surface, at, Vector3(x, 0.72, 6.2), Vector3(0.42, 0.08, 5.2), BEAM_YELLOW)
		_append_box(surface, at, Vector3(x, 0.20, 6.2), Vector3(0.42, 0.08, 5.2), BEAM_YELLOW)
	for x in [-5.1, 1.7, 3.3]:
		_append_box(surface, at, Vector3(x, 0.11, 8.9), Vector3(0.7, 0.07, 1.3), CRATE_WOOD)
	for x in BARRICADE_XS:
		_append_barricade(surface, at * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 3.0)))
	for x in [-5.0, 5.0]:
		_append_cone(surface, at * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 11.2)))
		_append_cone(surface, at * Transform3D(Basis.IDENTITY, Vector3(x * 0.55, 0.0, 12.6)))
	_append_sign(surface, at * Transform3D(Basis.IDENTITY, Vector3(6.4, 0.0, 13.5)),
		"PUENTE EN CONSTRUCCIÓN\n(FALTAN 11 METROS)", Vector2(3.4, 1.1))


# --- West: broken-down moving truck ---------------------------------------------------------


func _append_broken_truck(surface: SurfaceTool, at: Transform3D) -> void:
	var z := 3.2
	_append_box(surface, at, Vector3(0.2, 0.78, z), Vector3(8.4, 0.28, 2.4), RUBBER)
	var cargo_center := Vector3(1.5, 2.15, z)
	_append_box(surface, at, cargo_center, Vector3(5.4, 2.5, 2.5), TRUCK_WHITE)
	for side: float in [-1.0, 1.0]:
		_append_box(surface, at, Vector3(1.5, 1.55, z + side * 1.27), Vector3(5.4, 0.42, 0.05), TRUCK_BLUE)
	_append_box(surface, at, Vector3(-2.2, 1.78, z), Vector3(1.8, 1.7, 2.4), TRUCK_CAB)
	_append_box(surface, at, Vector3(-2.2, 2.12, z), Vector3(1.84, 0.6, 2.0), GLASS)
	_append_box(surface, at, Vector3(-4.0, 1.18, z), Vector3(0.9, 0.8, 1.7), STEEL.darkened(0.45))
	# Hood propped open at 65 degrees on the cab's front edge.
	var hinge := Vector3(-3.1, 1.6, z)
	_append_box(surface, at * Transform3D(Basis(Vector3.BACK, deg_to_rad(-65.0)), hinge),
		Vector3(-0.6, 0.0, 0.0), Vector3(1.2, 0.12, 2.3), TRUCK_CAB.darkened(0.1))
	for puff in [[Vector3(-3.9, 2.4, z), 0.5], [Vector3(-4.1, 3.2, z + 0.2), 0.7], [Vector3(-3.8, 4.2, z - 0.1), 0.95]]:
		var radius: float = puff[1]
		_append_octahedron(surface, at, puff[0], Vector3(radius, radius * 0.8, radius), SMOKE, SMOKE.lightened(0.18))
	for wheel_x in [-2.2, 1.0, 3.2]:
		for side: float in [-1.0, 1.0]:
			var wheel_z: float = z + side * 1.2
			_append_log(surface, at, Vector3(wheel_x, 0.5, wheel_z - 0.22), Vector3(wheel_x, 0.5, wheel_z + 0.22), 0.5, 0.5, 10, RUBBER)
			_append_log(surface, at, Vector3(wheel_x, 0.5, wheel_z - 0.24), Vector3(wheel_x, 0.5, wheel_z + 0.24), 0.2, 0.2, 8, STEEL)
	for side: float in [-1.0, 1.0]:
		for column in 3:
			var x: float = side * (5.2 + float(column) * 0.95)
			for row in 2:
				for level in 3 - column:
					_append_crate(surface, at, Vector3(x, float(level) * 0.9, 2.6 + float(row) * 1.15),
						0.9, _rng.randf_range(-0.2, 0.2))
	for spill in [Vector3(-1.4, 0.0, 6.0), Vector3(0.1, 0.0, 6.9), Vector3(1.9, 0.0, 5.9)]:
		_append_crate(surface, at, spill, 0.8, _rng.randf_range(-0.6, 0.6))
	_append_frustum(surface, at * Transform3D(Basis.IDENTITY, Vector3(-3.6, 0.0, 8.2)), 0.0, 0.5, 0.34, 0.05, RED, 3)
	_append_sign(surface, at * Transform3D(Basis.IDENTITY, Vector3(-6.3, 0.0, 9.0)),
		"SE DAÑÓ EL CAMIÓN\nVOLVEMOS EN 5 MIN*\n*AÑOS", Vector2(3.1, 1.4))
	_signs.append({
		"frame": at * Transform3D(Basis.IDENTITY, Vector3(1.5, 2.25, z + 1.3)),
		"text": "MUDANZAS\nSIEMPRE EN CAMINO",
		"board": Vector2(4.6, 1.1),
		"color": TRUCK_BLUE.darkened(0.25),
	})


# --- Shared primitives for the arm closures -------------------------------------------------


func _append_crate(surface: SurfaceTool, at: Transform3D, base: Vector3, size: float, yaw: float) -> void:
	var local := at * Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0.0, size * 0.5, 0.0))
	_append_box(surface, local, Vector3.ZERO, Vector3.ONE * size, CRATE_WOOD.darkened(_rng.randf() * 0.18))
	_append_box(surface, local, Vector3.ZERO, Vector3(size * 1.03, size * 0.16, size * 1.03), CRATE_WOOD.darkened(0.32))


## Low-poly boulder: a hexagonal footprint, a rotated mid ring and an apex, sunk [constant ROCK_SINK] into the ground.
func _append_rock(
	surface: SurfaceTool, at: Transform3D, base: Vector3, radius: float, height: float, yaw: float, color: Color
) -> void:
	var sides := 6
	var bottom: Array[Vector3] = []
	var middle: Array[Vector3] = []
	for index in sides:
		var angle := yaw + TAU * float(index) / float(sides)
		var foot := radius * _rng.randf_range(0.82, 1.08)
		bottom.append(base + Vector3(cos(angle) * foot, -ROCK_SINK, sin(angle) * foot))
		var mid_angle := angle + PI / float(sides)
		var waist := radius * _rng.randf_range(0.55, 0.82)
		middle.append(base + Vector3(cos(mid_angle) * waist, height * _rng.randf_range(0.5, 0.68), sin(mid_angle) * waist))
	var apex := base + Vector3(_rng.randf_range(-0.2, 0.2) * radius, height, _rng.randf_range(-0.2, 0.2) * radius)
	var inside := base + Vector3(0.0, height * 0.35, 0.0)
	for index in sides:
		var next := (index + 1) % sides
		_append_triangle(surface, at, bottom[index], bottom[next], middle[index], color, inside)
		_append_triangle(surface, at, bottom[next], middle[next], middle[index], color.darkened(0.08), inside)
		_append_triangle(surface, at, middle[index], middle[next], apex, color.lightened(0.1), inside)


## Tapered prism between two points (logs, wheels, hubs).
func _append_log(
	surface: SurfaceTool, at: Transform3D, start: Vector3, finish: Vector3, r0: float, r1: float, sides: int, color: Color
) -> void:
	var axis := (finish - start).normalized()
	var tangent := axis.cross(Vector3.UP)
	if tangent.length_squared() < 0.001:
		tangent = axis.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := axis.cross(tangent).normalized()
	var inside := (start + finish) * 0.5
	for side in sides:
		var angle_a := TAU * float(side) / float(sides)
		var angle_b := TAU * float(side + 1) / float(sides)
		var radial_a := tangent * cos(angle_a) + bitangent * sin(angle_a)
		var radial_b := tangent * cos(angle_b) + bitangent * sin(angle_b)
		var shade := color.lightened(0.06 * float(side % 2))
		var a0 := start + radial_a * r0
		var b0 := start + radial_b * r0
		var a1 := finish + radial_a * r1
		var b1 := finish + radial_b * r1
		_append_triangle(surface, at, a0, b0, b1, shade, inside)
		_append_triangle(surface, at, a0, b1, a1, shade, inside)
		_append_triangle(surface, at, start, a0, b0, color, inside)
		_append_triangle(surface, at, finish, a1, b1, color, inside)


func _append_octahedron(
	surface: SurfaceTool, at: Transform3D, center: Vector3, size: Vector3, color_a: Color, color_b: Color
) -> void:
	var top := center + Vector3(0.0, size.y, 0.0)
	var bottom := center - Vector3(0.0, size.y, 0.0)
	var ring := [
		center + Vector3(size.x, 0.0, 0.0), center + Vector3(0.0, 0.0, size.z),
		center + Vector3(-size.x, 0.0, 0.0), center + Vector3(0.0, 0.0, -size.z),
	]
	for side in 4:
		var next := (side + 1) % 4
		var color := color_a if side % 2 == 0 else color_b
		_append_triangle(surface, at, top, ring[side], ring[next], color, center)
		_append_triangle(surface, at, bottom, ring[next], ring[side], color.lightened(0.08), center)
