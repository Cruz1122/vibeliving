extends Node3D
## The tienda de barrio (WLD-015, OQ-42, GDD-D4): a small open-front street stand on the
## south-east lawn. It is plain geometry (counter, three walls, roof, sign) so it needs no
## imported model. The playtest map adds the interaction targets and the papas on display;
## this node only owns the building. Local -Z is the open front where the customer stands.

const WALL_COLOR := Color(0.86, 0.80, 0.66)
const COUNTER_COLOR := Color(0.45, 0.30, 0.18)
const ROOF_COLOR := Color(0.55, 0.20, 0.17)
const SIGN_COLOR := Color(0.95, 0.78, 0.25)
const SIGN_TEXT := "TIENDA DE BARRIO"
## Plan-view size of the whole stand (metres), roof overhang included.
const FOOTPRINT_SIZE := Vector2(3.2, 2.6)
const WIDTH := 2.8
const DEPTH := 1.8
const HEIGHT := 2.4
const COUNTER_HEIGHT := 1.0

## Collision body of the counter; the map hangs the shop target on it.
var counter: StaticBody3D
## Top of the counter, local coordinates: where the product on display sits.
var counter_top := Vector3(0.0, COUNTER_HEIGHT, -DEPTH * 0.28)


func _init() -> void:
	name = "TiendaDeBarrio"


func _ready() -> void:
	counter = _box("Mostrador", Vector3(WIDTH * 0.86, COUNTER_HEIGHT, 0.6), Vector3(0.0, COUNTER_HEIGHT * 0.5, -DEPTH * 0.28), COUNTER_COLOR)
	_box("Muro posterior", Vector3(WIDTH, HEIGHT, 0.12), Vector3(0.0, HEIGHT * 0.5, DEPTH * 0.5), WALL_COLOR)
	for side: float in [-1.0, 1.0]:
		_box("Muro lateral", Vector3(0.12, HEIGHT, DEPTH), Vector3(side * (WIDTH * 0.5 - 0.06), HEIGHT * 0.5, 0.0), WALL_COLOR)
	_box("Techo", Vector3(FOOTPRINT_SIZE.x, 0.12, FOOTPRINT_SIZE.y), Vector3(0.0, HEIGHT + 0.06, -0.1), ROOF_COLOR)
	_box("Rótulo", Vector3(WIDTH - 0.3, 0.42, 0.08), Vector3(0.0, HEIGHT - 0.28, -DEPTH * 0.5 - 0.04), SIGN_COLOR, false)
	var label := Label3D.new()
	label.name = "Letrero"
	label.text = SIGN_TEXT
	label.font_size = 64
	label.pixel_size = 0.0045
	label.outline_size = 8
	label.modulate = Color(0.12, 0.09, 0.07)
	label.outline_modulate = SIGN_COLOR
	label.position = Vector3(0.0, HEIGHT - 0.28, -DEPTH * 0.5 - 0.09)
	label.rotation.y = PI
	add_child(label)


func _box(box_name: String, size: Vector3, at: Vector3, color: Color, solid := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = at
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material_override = material
	body.add_child(mesh)
	if solid:
		var shape := CollisionShape3D.new()
		var hitbox := BoxShape3D.new()
		hitbox.size = size
		shape.shape = hitbox
		body.add_child(shape)
	add_child(body)
	return body
