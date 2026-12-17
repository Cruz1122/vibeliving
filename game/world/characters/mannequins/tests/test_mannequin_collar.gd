extends SceneTree
## The hoodie's neckline is drawn in to the neck, and the neck inside it stays
## drawn on every build: the neckline's height was set on the garment only when
## its mesh was first fitted, so an avatar rebuilt from the cache (every change
## in the creator) hid the neck inside the neckline and left dark gaps there.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_collar.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var drawn: Array[int] = []
	for build in 2:
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.build(Avatar.normalize({"sex": "male"}))
		var top := (avatar.get("_equipped") as Dictionary)["top"] as MeshInstance3D
		_check(String(top.get_meta(&"source_path", "")).contains("hoodie"), "the male default top is the hoodie")
		_check(top.has_meta(&"collar_y"), "build %d: the hoodie knows its neckline's height" % build)
		var body := avatar.get("_body") as MeshInstance3D
		drawn.append((body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
		avatar.free()
	_check(drawn[0] == drawn[1], "a rebuilt avatar draws the same neck (%d vs %d indices)" % [drawn[0], drawn[1]])
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_collar")
	quit(0)
