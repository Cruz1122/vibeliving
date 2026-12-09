extends Node3D
## Advances the RGB phase for one prepared laptop and recolours its materials.
## Tier-2 uses StandardMaterial3D emission; the Behemoth emblem uses a
## ShaderMaterial driven by its `tint` uniform. Freed materials are dropped.

var _materials: Array[Material] = []
var _phase := 0.0


func setup(materials: Array[Material], offset: float) -> void:
	_materials = materials
	_phase = offset


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.28, 1.0)
	var color := Color.from_hsv(_phase, 0.85, 1.0)
	for index in range(_materials.size() - 1, -1, -1):
		var material := _materials[index]
		if not is_instance_valid(material):
			_materials.remove_at(index)
			continue
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter(&"tint", color)
		elif material is StandardMaterial3D:
			(material as StandardMaterial3D).emission = color
