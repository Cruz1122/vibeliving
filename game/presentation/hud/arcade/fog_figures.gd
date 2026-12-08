extends RefCounted
## The low-poly figures of Paso de Niebla: the woman, the child and the shadows.
##
## The psychosis hallucinations (`psychosis_hallucinations.gd`) use the shadow as
## their ghost. It mirrors the shadow the fog cartridge (`waste_fog_game.gd`)
## builds for itself; keep the two looking alike.
## Every mesh gets its own material, so a caller can fade one figure without
## touching another. Builders return unparented nodes.

const WOMAN_HEIGHT := 1.0
const CHILD_HEIGHT := 0.71


static func woman() -> Node3D:
	return person(WOMAN_HEIGHT, Color("5c9a97"), Color("332344"))


static func child() -> Node3D:
	return person(CHILD_HEIGHT, Color("e4ac62"), Color("644650"))


## A walking person. Its legs, coat and head hang from a child named "Body", which
## the fog cartridge bobs while the person walks.
static func person(height: float, coat: Color, hair: Color) -> Node3D:
	var person_node := Node3D.new()
	person_node.scale = Vector3.ONE * height
	var body := Node3D.new()
	body.name = "Body"
	person_node.add_child(body)
	for side in [-1.0, 1.0]:
		box(body, Vector3(0.14, 0.45, 0.18), Vector3(side * 0.10, 0.23, 0), Color("303641"))
		box(body, Vector3(0.12, 0.46, 0.14), Vector3(side * 0.23, 0.69, 0), coat.darkened(0.07))
	box(body, Vector3(0.38, 0.55, 0.26), Vector3(0, 0.7, 0), coat)
	sphere(body, Vector3(0.31, 0.32, 0.29), Vector3(0, 1.12, 0), Color("cf9e81"))
	sphere(body, Vector3(0.33, 0.31, 0.31), Vector3(0, 1.19, 0.041), hair)
	if height > 0.9:
		sphere(body, Vector3(0.14, 0.21, 0.12), Vector3(0, 1.22, 0.19), hair)
	return person_node


## A hunched shadow with two pale glowing eyes on its +Z side.
static func shadow() -> Node3D:
	var shadow_node := Node3D.new()
	sphere(shadow_node, Vector3(0.78, 1.38, 0.64), Vector3(0, 0.85, 0), Color("1c2234"))
	sphere(shadow_node, Vector3(0.53, 0.48, 0.49), Vector3(0, 1.53, 0), Color("151b2d"))
	for side in [-1.0, 1.0]:
		sphere(shadow_node, Vector3(0.085, 0.068, 0.055), Vector3(side * 0.105, 1.55, 0.22), Color("acbbda"), true)
		sphere(shadow_node, Vector3(0.39, 0.62, 0.58), Vector3(side * 0.27, 0.37, 0), Color(0.12, 0.15, 0.23, 0.36))
	return shadow_node


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(parent, mesh, Vector3.ONE, at, color, glow)


static func sphere(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 9
	mesh.rings = 5
	return _shape(parent, mesh, size, at, color, glow)


static func _shape(parent: Node3D, mesh: Mesh, size: Vector3, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	node.material_override = mat
	parent.add_child(node)
	return node
