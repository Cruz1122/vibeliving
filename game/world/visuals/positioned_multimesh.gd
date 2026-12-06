extends MultiMeshInstance3D
## Fills a MultiMesh with instance transforms taken from world-space positions.
##
## Used for the flat contact blobs under the street lamps and for their additive
## halos. Both are batches of small quads, so each set costs one draw call. The
## mesh and material live in the scene that owns the positions.

@export var positions := PackedVector3Array()


func _ready() -> void:
	if multimesh == null:
		return
	var count := mini(positions.size(), multimesh.instance_count)
	for index in count:
		multimesh.set_instance_transform(index, Transform3D(Basis(), positions[index]))
