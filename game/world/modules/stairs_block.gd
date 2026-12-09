@tool
extends StaticBody3D
## Straight flight of stairs from the node origin (bottom step, front edge) up to
## [member rise] at local z = -[member run].
##
## The first-person controller has no step-up, so the collision is one smooth
## wedge under the steps; keep rise / run well under tan(45 degrees). The visible
## steps are decoration drawn over that slope.

@export var width: float = 1.4:
	set(value):
		width = value
		_rebuild()
@export var rise: float = 3.2:
	set(value):
		rise = value
		_rebuild()
@export var run: float = 5.6:
	set(value):
		run = value
		_rebuild()
@export_range(2, 40) var step_count: int = 16:
	set(value):
		step_count = value
		_rebuild()
## Shared kit material from res://game/world/materials/.
@export var material: Material:
	set(value):
		material = value
		_rebuild()

var _steps: MeshInstance3D
var _collision: CollisionShape3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _steps == null:
		_steps = MeshInstance3D.new()
		add_child(_steps, false, INTERNAL_MODE_FRONT)
		_collision = CollisionShape3D.new()
		add_child(_collision, false, INTERNAL_MODE_FRONT)
	_steps.mesh = _build_steps_mesh()
	var half_width := width * 0.5
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-half_width, 0.0, 0.0),
		Vector3(half_width, 0.0, 0.0),
		Vector3(-half_width, 0.0, -run),
		Vector3(half_width, 0.0, -run),
		Vector3(-half_width, rise, -run),
		Vector3(half_width, rise, -run),
	])
	_collision.shape = wedge


func _build_steps_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step_rise := rise / step_count
	var step_run := run / step_count
	for index in step_count:
		var step := BoxMesh.new()
		var height := step_rise * (index + 1)
		step.size = Vector3(width, height, step_run)
		var center := Vector3(0.0, height * 0.5, -step_run * (index + 0.5))
		surface.append_from(step, 0, Transform3D(Basis.IDENTITY, center))
	var mesh := surface.commit()
	mesh.surface_set_material(0, material)
	return mesh
