extends SceneTree
## The blouse is worn without its painted chest pocket: the flat print wrapped
## round the bust onto the side seam and read as a stray mark.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_blouse.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(Avatar.normalize({"sex": "female", "top": 2}))
	var piece := avatar._equipped.get("top") as MeshInstance3D
	_check(piece != null, "the blouse is equipped")
	if piece != null:
		var material := piece.get_surface_override_material(0) as BaseMaterial3D
		_check(material != null and material.albedo_texture != null, "the blouse keeps its texture")
		if material != null and material.albedo_texture != null:
			var image := material.albedo_texture.get_image()
			if image.is_compressed():
				image.decompress()
			var size := Vector2(image.get_size())
			var fabric := image.get_pixelv(Vector2i(Vector2(614, 563) / Vector2(2048, 1024) * size))
			# Points on the pocket's painted outline (2048x1024 source pixels).
			for pixel: Vector2 in [Vector2(592.5, 384), Vector2(650, 384), Vector2(621, 306), Vector2(621, 462.5)]:
				var point := pixel / Vector2(2048, 1024)
				var color := image.get_pixelv(Vector2i(point * size))
				_check(color.is_equal_approx(fabric), "no pocket line at %s (%s)" % [point, color])
	avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_blouse")
	quit(0)
