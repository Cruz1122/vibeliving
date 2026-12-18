extends SceneTree
## Headless checks for the roundabout street lamps.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_street_lamps.gd

const ROUNDABOUT: PackedScene = preload("res://game/world/environment/playtest_assets/roundabout.glb")
const BankScript: GDScript = preload("res://game/world/visuals/street_lamp_bank.gd")
const PROFILE: PackedScene = preload("res://game/world/visuals/vibeliving_visual_profile.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var roundabout := ROUNDABOUT.instantiate() as Node3D
	holder.add_child(roundabout)
	var bank := BankScript.new() as Node3D
	holder.add_child(bank)
	bank.call(&"build", roundabout)
	await process_frame
	var spots := bank.find_children("*", "SpotLight3D", false, false)
	var pools := bank.find_children("*", "MultiMeshInstance3D", false, false)
	var street := 7 + int(bank.call(&"surrounding_count"))
	var expected := street + 1
	_assert(spots.size() == expected, "every luminaire, including the centre plaza lamp, gets a spotlight")
	_assert(pools.size() == 2, "street and centre pools each use one draw instance")
	var pool_instances := 0
	for node in pools:
		var pool := node as MultiMeshInstance3D
		pool_instances += pool.multimesh.instance_count if pool != null and pool.multimesh != null else 0
	_assert(pool_instances == expected, "every luminaire keeps its ground pool transform")
	var plaza := _spot_near(spots, Vector2.ZERO, 3.0)
	_assert(plaza != null and plaza.global_position.y > 8.0, "the centre lamp is taller than the street posts")
	_assert(plaza != null and plaza.light_energy >= 8.0, "the centre lamp lights the island more strongly")
	_assert(plaza != null and plaza.spot_angle <= 42.0, "the centre lamp stays on the island")
	_assert(plaza != null and plaza.spot_range <= 14.0, "the centre lamp does not flood the ring")
	_assert(roundabout.find_child("Farola central brazo", true, false) == null, "the centre lamp has no side arm")
	_assert_center_bulb_on_tip(roundabout)
	_assert(_has_spot_near(spots, Vector2(-6.15, -21.0)), "the opposite north sidewalk has a lamp")
	_assert(_has_spot_near(spots, Vector2(-6.15, -16.5)), "the lamp in front of the circle sits back at the crosswalk")
	_assert(not _has_spot_near(spots, Vector2(-6.5, -13.0), 1.2), "no lamp stays in the roundabout mouth")
	_assert(not _has_spot_near(spots, Vector2(6.5, -41.0), 4.0), "the north hillside has no lamp")
	_assert(not _has_spot_near(spots, Vector2(-34.0, 16.0), 4.0), "the southwest lawn has no lamp")
	_assert(not _has_post_near(roundabout, Vector2(6.15, 29.0)), "the south landslide sidewalk has no lamp")
	_assert(not _has_post_near(roundabout, Vector2(-6.15, 29.0)), "the opposite south sidewalk has no lamp either")
	_assert(_has_post_near(roundabout, Vector2(8.44, -13.00)), "the northeast curve has a lamp")
	_assert(_has_post_near(roundabout, Vector2(13.00, -8.44)), "the northeast curve has its second lamp")
	_assert_posts_on_sidewalk(roundabout)
	for node in spots:
		var spot := node as SpotLight3D
		if spot == null:
			_assert(false, "spotlight node is a SpotLight3D")
			continue
		var direction := -spot.global_transform.basis.z
		_assert(direction.dot(Vector3.DOWN) > 0.95, "the spotlight aims down from the bulb")
		_assert(spot.light_energy > 1.0, "the lamp is lit at night by default")
		_assert(not spot.shadow_enabled, "the pool stays soft, without a hard shadow")
		_assert(spot.spot_range <= 12.0, "street light ranges stay local")
		_assert(spot.distance_fade_enabled and spot.distance_fade_length > 0.0,
			"street spotlights fade with distance")
		if spot.name == "CenterLampSpot":
			continue
		_assert(spot.spot_angle >= 50.0, "the street cones stay wide enough to cover the pavement")
	bank.call(&"apply_hour", 12.0)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy < 0.05, "street lamps stay off at noon")
	bank.call(&"apply_hour", 18.0)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy < 0.05, "street lamps start the 18:00 switch from off")
	bank.call(&"apply_hour", 18.0083)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy > 0.5, "street lamps are half lit 30 s after 18:00")
	bank.call(&"apply_hour", 18.02)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy > 1.0, "street lamps finish the switch at 18:01")
	bank.call(&"apply_hour", 23.0)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy > 1.0, "street lamps turn back on after dusk")
	# main.tscn mounts the profile beside the map, not under it: the bank must
	# find it through the profile group and follow its hour.
	var profile := PROFILE.instantiate()
	root.add_child(profile)
	var cycle := profile.get_node_or_null(^"DayNightCycle") as DayNightCycle
	_assert(cycle != null, "the standalone profile carries its day/night cycle")
	if cycle != null:
		cycle.set_time_of_day(12.0)
		await process_frame
		for node in spots:
			var spot := node as SpotLight3D
			_assert(spot != null and spot.light_energy < 0.05,
				"the bank follows a profile mounted outside the map at noon")
	profile.free()
	var bulbs := 0
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with("Difusor de luminaria") and mesh.material_override != null:
			bulbs += 1
	_assert(bulbs == street, "each street diffuser wears the glowing bulb material")
	_assert_posts_block(roundabout, bank, expected)
	var plaza_head := roundabout.find_child("Farola central difusor", true, false) as MeshInstance3D
	_assert(plaza_head != null and plaza_head.material_override != null, "the centre lamp head glows")
	_assert_no_redundant_writes(bank)
	await _assert_street_lamp_lights_cache()
	if _failures.is_empty():
		print("OK: street lamps and the surrounding copies throw a downward pool.")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: ", failure)
	quit(1)


func _assert_no_redundant_writes(bank: Node3D) -> void:
	bank.call(&"apply_hour", 12.0)
	var day_writes := int(bank.call(&"get_state_write_count"))
	bank.call(&"apply_hour", 12.0)
	bank.call(&"apply_hour", 13.5)
	_assert(int(bank.call(&"get_state_write_count")) == day_writes,
		"street_lamp_bank skips writes while daytime weight stays 0")
	bank.call(&"apply_hour", 23.0)
	var night_writes := int(bank.call(&"get_state_write_count"))
	_assert(night_writes == day_writes + 1,
		"street_lamp_bank writes once when transitioning from day to night")
	bank.call(&"apply_hour", 23.0)
	bank.call(&"apply_hour", 2.0)
	_assert(int(bank.call(&"get_state_write_count")) == night_writes,
		"street_lamp_bank skips writes while nighttime weight stays 1")
	bank.call(&"apply_hour", 18.0083)
	_assert(int(bank.call(&"get_state_write_count")) == night_writes + 1,
		"street_lamp_bank writes during dusk fade transition")


func _assert_street_lamp_lights_cache() -> void:
	var lights_script: GDScript = load("res://game/world/visuals/street_lamp_lights.gd")
	var parent := Node3D.new()
	root.add_child(parent)
	var lights := lights_script.new() as Node3D
	lights.set("positions", PackedVector3Array([Vector3(0.0, 4.0, 0.0), Vector3(8.0, 4.0, 0.0)]))
	parent.add_child(lights)
	await process_frame
	var spawned := lights.find_children("*", "OmniLight3D", false, false)
	_assert(spawned.size() == 2, "each blockout lamp gets one local OmniLight")
	for node in spawned:
		var omni := node as OmniLight3D
		_assert(omni.omni_range <= 5.5, "blockout lamp ranges stay local")
		_assert(not omni.shadow_enabled, "blockout lamps stay shadowless")
		_assert(omni.distance_fade_enabled and omni.distance_fade_length > 0.0,
			"blockout lamps fade with distance")
	lights.call(&"apply_hour", 12.0)
	var day_writes := int(lights.call(&"get_state_write_count"))
	lights.call(&"apply_hour", 12.0)
	lights.call(&"apply_hour", 14.0)
	_assert(int(lights.call(&"get_state_write_count")) == day_writes,
		"street_lamp_lights skips writes while daytime weight stays 0")
	lights.call(&"apply_hour", 22.0)
	var night_writes := int(lights.call(&"get_state_write_count"))
	_assert(night_writes == day_writes + 1,
		"street_lamp_lights writes once when transitioning from day to night")
	lights.call(&"apply_hour", 22.0)
	lights.call(&"apply_hour", 23.5)
	_assert(int(lights.call(&"get_state_write_count")) == night_writes,
		"street_lamp_lights skips writes while nighttime weight stays 1")
	parent.free()


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _assert_posts_block(roundabout: Node3D, bank: Node, expected: int) -> void:
	var solids := bank.find_children("*", "StaticBody3D", true, false)
	_assert(solids.size() == expected, "every post, including the centre lamp, has a shaft collider")
	var space := root.get_world_3d().direct_space_state
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if not label.begins_with("Poste de alumbrado") and label != "Farola central poste":
			continue
		var box: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
		var params := PhysicsShapeQueryParameters3D.new()
		var probe := SphereShape3D.new()
		probe.radius = 0.05
		params.shape = probe
		params.transform = Transform3D(Basis.IDENTITY, box.get_center())
		params.collide_with_areas = false
		params.collide_with_bodies = true
		params.collision_mask = 1
		_assert(not space.intersect_shape(params, 1).is_empty(), "%s has a solid shaft" % label)


func _assert_center_bulb_on_tip(roundabout: Node3D) -> void:
	var post := roundabout.find_child("Farola central poste", true, false) as MeshInstance3D
	var head := roundabout.find_child("Farola central difusor", true, false) as MeshInstance3D
	if post == null or head == null:
		_assert(false, "the centre post and bulb exist")
		return
	var post_box: AABB = post.global_transform * post.get_aabb()
	var head_box: AABB = head.global_transform * head.get_aabb()
	var post_center := post_box.get_center()
	var head_center := head_box.get_center()
	_assert(
		absf(head_center.x - post_center.x) < 0.15 and absf(head_center.z - post_center.z) < 0.15,
		"the centre bulb sits on the post axis",
	)
	_assert(head_box.position.y >= post_box.end.y - 0.08, "the centre bulb sits on top of the post")


func _assert_posts_on_sidewalk(roundabout: Node3D) -> void:
	for mesh in roundabout.find_children("Poste de alumbrado*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.contains("central"):
			continue
		var box: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
		var center := box.get_center()
		var cross := minf(absf(center.x), absf(center.z))
		var along := maxf(absf(center.x), absf(center.z))
		var radius := Vector2(center.x, center.z).length()
		var on_curve := cross > 8.0 and radius > 15.2 and radius < 15.8
		if not on_curve:
			_assert(cross > 5.95 and cross < 6.45, "%s stands near the curb, inset from the edge and off the grass (cross=%.2f)" % [label, cross])
			_assert(along > 15.5 and along < 35.0, "%s stays behind the roundabout mouth (along=%.2f)" % [label, along])
		_assert(box.position.y > 0.15 and box.position.y < 0.35, "%s sits on the pavement (y=%.2f)" % [label, box.position.y])
	var curves := [0, 0, 0, 0]
	for mesh in roundabout.find_children("Poste de alumbrado*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
		var center := box.get_center()
		var radius := Vector2(center.x, center.z).length()
		if minf(absf(center.x), absf(center.z)) < 8.0 or radius < 15.2 or radius > 15.8:
			continue
		var quadrant := (0 if center.x > 0.0 else 1) + (0 if center.z > 0.0 else 2)
		curves[quadrant] += 1
	for quadrant in curves.size():
		_assert(curves[quadrant] == 2, "curve %d has two lamps (got %d)" % [quadrant, curves[quadrant]])


func _has_post_near(roundabout: Node3D, site: Vector2) -> bool:
	for mesh in roundabout.find_children("Poste de alumbrado*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
		var offset := Vector2(box.get_center().x - site.x, box.get_center().z - site.y)
		if offset.length() < 2.0:
			return true
	return false


func _has_spot_near(spots: Array[Node], site: Vector2, radius: float = 1.5) -> bool:
	return _spot_near(spots, site, radius) != null


func _spot_near(spots: Array[Node], site: Vector2, radius: float = 1.5) -> SpotLight3D:
	for node in spots:
		var spot := node as SpotLight3D
		if spot == null:
			continue
		var offset := Vector2(spot.global_position.x - site.x, spot.global_position.z - site.y)
		if offset.length() < radius:
			return spot
	return null
