@tool
extends StaticBody3D
## Reusable box module of the world kit: walls, floors, ceilings, facades, and
## blocky props. It draws one box centered on the node origin and, when
## [member solid] is true, adds the matching collision so nothing walks through.
##
## The mesh and shape are internal children: they are rebuilt from the exported
## values, never saved into the scene, and invisible to get_children(). Any child
## a caller adds (for example the app's WorldInteractable) is the only regular child.

@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value
		_rebuild()
## Shared kit material from res://game/world/materials/.
@export var material: Material:
	set(value):
		material = value
		_rebuild()
## False makes the block decoration only: no collision, rays pass through.
@export var solid: bool = true:
	set(value):
		solid = value
		_rebuild()
## Large ground/road slabs can skip the shadow pass: self-shadow acne on a
## flat, low-sun receiver is visible as a diagonal grain. Receivers still keep
## the shadows cast by trees and buildings.
@export var cast_shadow: bool = true:
	set(value):
		cast_shadow = value
		_rebuild()

var _mesh_instance: MeshInstance3D
var _collision: CollisionShape3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	# Exported setters run while the scene loads, before the node can own children.
	if not is_node_ready():
		return
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance, false, INTERNAL_MODE_FRONT)
		_collision = CollisionShape3D.new()
		add_child(_collision, false, INTERNAL_MODE_FRONT)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	_mesh_instance.mesh = mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := BoxShape3D.new()
	shape.size = size
	_collision.shape = shape
	_collision.disabled = not solid
