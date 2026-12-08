extends Node3D
## The supermarket's upright display cooler, with two glass doors and generic drinks.

const WIDTH := 1.78
const HEIGHT := 2.16
const DEPTH := 0.78


func _ready() -> void:
	var shell := _paint(Color("263645"))
	var trim := _paint(Color("627786"))
	var liner := _paint(Color("d2e2e9"))
	var shelf := _paint(Color("adbeca"))
	var glass := _paint(Color(0.63, 0.81, 0.91, 0.12))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.24
	var light := _paint(Color("d4f2ff"))
	light.emission_enabled = true
	light.emission = light.albedo_color
	light.emission_energy_multiplier = 0.75
	# The static batcher leaves a scripted node's own meshes alone, so the fixed
	# shell lives in a plain child it can merge.
	var cabinet := Node3D.new()
	cabinet.name = "Cabinet"
	add_child(cabinet)
	_box(cabinet, "CasingBack", Vector3(WIDTH, HEIGHT, 0.07), Vector3(0, HEIGHT * 0.5, -0.355), shell)
	for side: float in [-1.0, 1.0]:
		_box(cabinet, "CasingSide", Vector3(0.065, HEIGHT, DEPTH), Vector3(side * 0.8575, HEIGHT * 0.5, 0), shell)
		_box(cabinet, "InteriorLight", Vector3(0.018, 1.73, 0.018), Vector3(side * 0.815, 1.11, 0.29), light)
	_box(cabinet, "Interior", Vector3(1.64, 1.84, 0.018), Vector3(0, 1.11, -0.31), liner)
	_box(cabinet, "Compressor", Vector3(WIDTH - 0.13, 0.20, DEPTH - 0.07), Vector3(0, 0.10, 0.035), shell)
	_box(cabinet, "TopRail", Vector3(WIDTH - 0.13, 0.14, DEPTH - 0.07), Vector3(0, 2.09, 0.035), shell)
	for slot in range(-9, 10):
		_box(cabinet, "Vent", Vector3(0.044, 0.061, 0.008), Vector3(slot * 0.075, 0.09, 0.393), trim)
	for side: float in [-1.0, 1.0]:
		var door := Node3D.new()
		door.name = "LeftDoor" if side < 0.0 else "RightDoor"
		door.position.x = side * 0.414
		add_child(door)
		_box(door, "Glass", Vector3(0.77, 1.75, 0.018), Vector3(0, 1.11, 0.38), glass)
		for x: float in [-0.396, 0.396]:
			_box(door, "DoorStile", Vector3(0.025, 1.82, 0.034), Vector3(x, 1.11, 0.38), trim)
		for y: float in [0.216, 2.004]:
			_box(door, "DoorRail", Vector3(0.77, 0.038, 0.035), Vector3(0, y, 0.38), trim)
		_box(door, "Handle", Vector3(0.026, 0.26, 0.043), Vector3(-side * 0.346, 1.11, 0.425), liner)
	_stock(cabinet, shelf)
	var body := StaticBody3D.new()
	body.name = "CoolerCollision"
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH, HEIGHT, DEPTH)
	hitbox.shape = shape
	hitbox.position.y = HEIGHT * 0.5
	body.add_child(hitbox)
	add_child(body)


func _stock(cabinet: Node3D, shelf: Material) -> void:
	var caps := _paint(Color("e8edf1"))
	var colors := [Color("de8541"), Color("74b53d"), Color("467cac"), Color("ad596b"), Color("d4bf59")]
	var bodies: Array[Material] = []
	var labels: Array[Material] = []
	for color: Color in colors:
		bodies.append(_paint(color))
		labels.append(_paint(color.lightened(0.38)))
	var drinks := Node3D.new()
	drinks.name = "Drinks"
	add_child(drinks)
	for row in 4:
		var y := 0.27 + 0.425 * row
		_box(cabinet, "Shelf", Vector3(1.62, 0.025, 0.61), Vector3(0, y, 0), shelf)
		_box(cabinet, "ShelfEdge", Vector3(1.62, 0.033, 0.022), Vector3(0, y + 0.005, 0.31), shelf)
		for column in 12:
			var x := -0.735 + 0.133 * column
			var style := (column / 2 + row * 2) % colors.size()
			var bottle := (column / 3 + row) % 2 == 0
			var at := Vector3(x, y + 0.015, 0.17)
			var body := bodies[style]
			var band := labels[style]
			if bottle:
				_cylinder(drinks, "Bottle", 0.048, 0.048, 0.19, at + Vector3.UP * 0.095, body)
				_cylinder(drinks, "Shoulder", 0.022, 0.048, 0.045, at + Vector3.UP * 0.2125, body)
				_cylinder(drinks, "BottleCap", 0.023, 0.023, 0.018, at + Vector3.UP * 0.244, caps)
				_cylinder(drinks, "BottleLabel", 0.049, 0.049, 0.077, at + Vector3.UP * 0.115, band)
			else:
				_cylinder(drinks, "Can", 0.043, 0.043, 0.147, at + Vector3.UP * 0.074, body)
				_cylinder(drinks, "CanRim", 0.044, 0.044, 0.009, at + Vector3.UP * 0.15, caps)
				_cylinder(drinks, "CanLabel", 0.044, 0.044, 0.046, at + Vector3.UP * 0.075, band)


func _paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.52
	return material


func _box(parent: Node3D, id: String, size: Vector3, at: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_part(parent, id, box, at, material)


func _cylinder(parent: Node3D, id: String, top: float, bottom: float,
		height: float, at: Vector3, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 0
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	_part(parent, id, cylinder, at, material)


func _part(parent: Node3D, id: String, geometry: Mesh, at: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = geometry
	part.material_override = material
	part.position = at
	parent.add_child(part, true)
