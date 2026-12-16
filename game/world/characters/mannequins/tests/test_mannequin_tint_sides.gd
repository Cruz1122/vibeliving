extends SceneTree
## A tinted garment or hair keeps the double-sided faces of its source material.
## The wardrobe GLBs are double-sided, and a back-face-culled tint opened holes in
## the hair (the inside of long hair vanished next to the face).
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_tint_sides.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var tint := Color(0.22, 0.58, 0.88)
	for sex: String in ["male", "female"]:
		for hair: int in Avatar.options(sex, "hair"):
			if hair == 0:
				continue
			var look := Avatar.normalize({"sex": sex, "hair": hair})
			look["hair_color"] = tint
			look["top_color"] = tint
			look["bottom_color"] = tint
			var avatar := Avatar.new()
			root.add_child(avatar)
			avatar.build(look)
			for slot: String in ["hair", "top", "bottom"]:
				var piece := avatar._equipped.get(slot) as MeshInstance3D
				_check(piece != null, "%s %d: %s is equipped" % [sex, hair, slot])
				if piece == null:
					continue
				var material := piece.material_override as BaseMaterial3D
				_check(material != null and material.albedo_color.is_equal_approx(tint),
					"%s %d: %s wears its tint" % [sex, hair, slot])
				if material != null:
					_check(material.cull_mode == BaseMaterial3D.CULL_DISABLED,
						"%s %d: tinted %s stays double-sided (cull_mode %d)" % [sex, hair, slot, material.cull_mode])
			avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_tint_sides")
	quit(0)
