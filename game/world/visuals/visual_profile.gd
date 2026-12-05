extends Node3D
## Mounts the shared VibeLiving look: sky, ambient light, tonemap/grade, grade
## overlay and the shadow-casting sun.
##
## The profile is deliberately a singleton: a scene may instance it more than once
## (for example a world scene that already carries it plus a wrapper scene that
## also adds it), and only the first instance may stay in the tree. A duplicate
## would register a second WorldEnvironment and a second DirectionalLight3D,
## doubling the sun and splitting the shadow atlas.

const GROUP: StringName = &"vibeliving_visual_profile"


func _ready() -> void:
	if _has_live_duplicate():
		queue_free()


func _has_live_duplicate() -> bool:
	for node in get_tree().get_nodes_in_group(GROUP):
		if node != self and is_instance_valid(node):
			return true
	return false
