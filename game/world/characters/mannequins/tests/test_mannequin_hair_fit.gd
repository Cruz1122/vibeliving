extends SceneTree
## Male hair rests on the head: the side part floated like a crown up to 8 cm
## off the scalp and 4 cm over the crown. Female styles keep their volume
## (ponytail, buns) and are not checked here.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_hair_fit.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

## Nine in ten hair points of the cap stay this close to the scalp.
const MAX_P90_GAP := 0.04
## Highest hair point over the crown of the head.
const MAX_OVER_CROWN := 0.025

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for hair: int in Avatar.options("male", "hair"):
		if hair == 0:
			continue
		var look := Avatar.normalize({"sex": "male"})
		look["hair"] = hair
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.build(look)
		var body := avatar.get("_body") as MeshInstance3D
		var source := avatar.get("_body_mesh") as ArrayMesh
		var scalp := source.generate_triangle_mesh()
		var crown := source.get_aabb().end.y
		var center := Vector3(0.0, crown - 0.13, -0.008)
		var piece := (avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D
		var to_body := body.global_transform.affine_inverse() * piece.global_transform
		var top := -INF
		var gaps: Array[float] = []
		for vertex: Vector3 in piece.mesh.get_faces():
			var point := to_body * vertex
			top = maxf(top, point.y)
			if point.y > crown - 0.10:
				var radial := (point - center).normalized()
				var hit := scalp.intersect_ray(center + radial, -radial)
				if not hit.is_empty():
					gaps.append((point - (hit["position"] as Vector3)).dot(radial))
		gaps.sort()
		_check(not gaps.is_empty(), "hair %d covers the scalp" % hair)
		if not gaps.is_empty():
			var p90 := gaps[int(gaps.size() * 0.9)]
			_check(p90 <= MAX_P90_GAP, "hair %d rests on the scalp (p90 %.1f cm)" % [hair, p90 * 100.0])
		_check(top - crown <= MAX_OVER_CROWN, "hair %d stays low over the crown (+%.1f cm)" % [hair, (top - crown) * 100.0])
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_hair_fit")
	quit(0)
