extends SceneTree
## Male hair rests on the head: the side part floated like a crown up to 8 cm
## off the scalp and 10 cm over the crown. Fitting must not tear the cap either:
## per-column settling ripped holes in the side part, mullet and flat top, so a
## fitted triangle may neither turn over nor stretch far past its source.
## Female styles keep their volume (ponytail, buns) and are not checked here.
## Every cap, male or female, lays its open edge on the skull: standing its
## clearance off the scalp, the edge read as a lip lifted off the head.
## Long hair down the back stays behind the top: it sank up to 6 cm into the
## blouse and its ends looked hacked off. The double buns sit down on the hair
## (they floated above it): seating them again moves nothing.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_hair_fit.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

## The cap's underside: in half of the directions over the head, the innermost
## hair point sits at most this far off the scalp (the raw side part: 6.5 cm;
## the flat top keeps its intended volume at about 4.6 cm).
const MAX_UNDERSIDE_GAP := 0.05
## Highest hair point over the crown of the head.
const MAX_OVER_CROWN := Avatar.HAIR_TOP + 0.002
## A fitted hair edge grows at most this much over its source edge.
const MAX_STRETCH := 1.8
## Slivers under this area (m²) cannot be seen even when they turn over.
## Farthest the cap's edge on the skull may stand off the scalp (it stood at 4 to
## 12 mm; the buns rest their rim on the hair below at about 3 mm).
const MAX_RIM_GAP := 0.003
const SLIVER_AREA := 1e-6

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
		_check_untorn(hair)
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
		var underside: Dictionary = {}
		for vertex: Vector3 in piece.mesh.get_faces():
			var point := to_body * vertex
			top = maxf(top, point.y)
			if point.y > crown - 0.10:
				var radial := (point - center).normalized()
				var hit := scalp.intersect_ray(center + radial, -radial)
				if not hit.is_empty():
					var gap := (point - (hit["position"] as Vector3)).dot(radial)
					var key := Vector2i(roundi(rad_to_deg(atan2(radial.x, radial.z)) / 15.0), roundi(rad_to_deg(asin(radial.y)) / 15.0))
					underside[key] = minf(underside.get(key, INF), gap)
		var gaps: Array = underside.values()
		gaps.sort()
		_check(not gaps.is_empty(), "hair %d covers the scalp" % hair)
		if not gaps.is_empty():
			var median: float = gaps[gaps.size() / 2]
			_check(median <= MAX_UNDERSIDE_GAP, "hair %d rests on the scalp (median underside %.1f cm)" % [hair, median * 100.0])
		_check(top - crown <= MAX_OVER_CROWN, "hair %d stays low over the crown (+%.1f cm)" % [hair, (top - crown) * 100.0])
		avatar.free()
	for sex: String in ["male", "female"]:
		for hair: int in Avatar.options(sex, "hair"):
			if hair != 0:
				_check_rim(sex, hair)
				if sex == "female":
					_check_back(hair)
	_check_buns()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_hair_fit")
	quit(0)


## Compare the fitted cap with its source triangle by triangle, in rest space.
func _check_untorn(hair: int) -> void:
	var path := Avatar.wardrobe_path("male", "hair", hair)
	var source := (load(path) as PackedScene).instantiate()
	var raw := (source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	source.free()
	var look := Avatar.normalize({"sex": "male"})
	look["hair"] = hair
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(look)
	var fitted := ((avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D).mesh
	var before := raw.get_faces()
	var after := fitted.get_faces()
	_check(before.size() == after.size(), "hair %d keeps its triangles" % hair)
	var flipped := 0
	var stretched := 0
	for i in range(0, mini(before.size(), after.size()), 3):
		var normal_before := (before[i + 1] - before[i]).cross(before[i + 2] - before[i])
		var normal_after := (after[i + 1] - after[i]).cross(after[i + 2] - after[i])
		if normal_before.length() * 0.5 > SLIVER_AREA and normal_before.dot(normal_after) <= 0.0:
			flipped += 1
		for k in 3:
			var edge_before := before[i + k].distance_to(before[i + (k + 1) % 3])
			var edge_after := after[i + k].distance_to(after[i + (k + 1) % 3])
			if edge_after > maxf(edge_before * MAX_STRETCH, edge_before + 0.004):
				stretched += 1
	_check(flipped == 0, "hair %d: %d triangles flip when fitted" % [hair, flipped])
	_check(stretched == 0, "hair %d: %d edges tear when fitted" % [hair, stretched])
	avatar.free()


## The open edge of the cap, where it lies on the skull, hugs the scalp.
func _check_rim(sex: String, hair: int) -> void:
	var look := Avatar.normalize({"sex": sex})
	look["hair"] = hair
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(look)
	var body := avatar.get("_body") as MeshInstance3D
	var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
	var scalp: TriangleMesh = avatar.call("_scalp", crown, Avatar.hair_hides_ears(sex, hair))
	var center := Vector3(0.0, crown - 0.13, -0.008)
	var piece := (avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D
	var to_body := body.global_transform.affine_inverse() * piece.global_transform
	var faces := piece.mesh.get_faces()
	var edges: Dictionary = {}
	for i in range(0, faces.size(), 3):
		for k in 3:
			var a := Vector3i((faces[i + k] * 10000.0).round())
			var b := Vector3i((faces[i + (k + 1) % 3] * 10000.0).round())
			var edge := [a, b] if a < b else [b, a]
			edges[edge] = int(edges.get(edge, 0)) + 1
	var widest := 0.0
	for edge: Array in edges:
		if edges[edge] != 1:
			continue
		for end: Vector3i in edge:
			var point := to_body * (Vector3(end) / 10000.0)
			if point.y <= crown - Avatar.RIM_BELOW_CROWN:
				continue
			var radial := (point - center).normalized()
			var hit := scalp.intersect_ray(center + radial, -radial)
			if not hit.is_empty():
				widest = maxf(widest, (point - (hit["position"] as Vector3)).dot(radial))
	_check(widest <= MAX_RIM_GAP, "%s hair %d: the cap's edge lies on the scalp (%.1f mm)" % [sex, hair, widest * 1000.0])
	avatar.free()


## Hair hanging behind the middle of the back keeps room for the top between it
## and the skin (the sides curl around the shoulders as modelled).
func _check_back(hair: int) -> void:
	var look := Avatar.normalize({"sex": "female"})
	look["hair"] = hair
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(look)
	var body := avatar.get("_body") as MeshInstance3D
	var source := avatar.get("_body_mesh") as ArrayMesh
	var torso := source.generate_triangle_mesh()
	var crown := source.get_aabb().end.y
	var piece := (avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D
	var to_body := body.global_transform.affine_inverse() * piece.global_transform
	var tight := 0
	for vertex: Vector3 in piece.mesh.get_faces():
		var point := to_body * vertex
		if point.y > crown - 0.30 or point.z > 0.0 or absf(point.x) > Avatar.BACK_SPAN.x:
			continue
		var hit := torso.intersect_ray(Vector3(point.x, point.y, -0.6), Vector3.BACK)
		if not hit.is_empty() and (hit["position"] as Vector3).z - point.z < Avatar.BACK_CLEARANCE * 0.5:
			tight += 1
	_check(tight == 0, "female hair %d: %d points hang inside the top" % [hair, tight])
	avatar.free()


func _check_buns() -> void:
	var look := Avatar.normalize({"sex": "female"})
	look["hair"] = 5
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(look)
	var body := avatar.get("_body") as MeshInstance3D
	var piece := (avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D
	var to_body := body.global_transform.affine_inverse() * piece.global_transform
	var seated := piece.mesh as ArrayMesh
	var again: ArrayMesh = Avatar._seat_buns(seated, to_body)
	var moved := 0.0
	for surface in seated.get_surface_count():
		var before: PackedVector3Array = seated.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var after: PackedVector3Array = again.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for i in before.size():
			moved = maxf(moved, before[i].distance_to(after[i]))
	_check(moved < 0.001, "the buns rest on the hair (seating again moves them %.1f mm)" % (moved * 1000.0))
	avatar.free()
