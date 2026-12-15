extends RefCounted
## Pushes a shader parameter only when its value changed. HUD overlays recompute the same
## values every frame while idle; skipping equal values keeps the renderer from re-uploading
## an unchanged material (T-202, A12-004). Internal to hud.tscn.


static func set_if_changed(material: ShaderMaterial, param: StringName, value: Variant) -> void:
	if material.get_shader_parameter(param) == value:
		return
	material.set_shader_parameter(param, value)
