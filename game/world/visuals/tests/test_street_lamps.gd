extends SceneTree
## Headless checks for the roundabout street lamps.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_street_lamps.gd

const ROUNDABOUT: PackedScene = preload("res://game/world/environment/playtest_assets/roundabout.glb")
const BankScript: GDScript = preload("res://game/world/visuals/street_lamp_bank.gd")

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
	var pools := bank.find_children("*", "MeshInstance3D", false, false)
	var street := 8 + int(bank.call(&"surrounding_count"))
	var expected := street + 1
	_assert(spots.size() == expected, "every luminaire, including the centre plaza lamp, gets a spotlight")
	_assert(pools.size() == expected, "every luminaire gets a ground pool")
	var plaza := _spot_near(spots, Vector2.ZERO, 3.0)
	_assert(plaza != null and plaza.global_position.y > 8.0, "the centre lamp is taller than the street posts")
	_assert(plaza != null and plaza.spot_angle <= 40.0, "the centre lamp stays focused")
	_assert(plaza != null and plaza.spot_range <= 16.0, "the centre lamp does not flood the ring")
	_assert(_has_spot_near(spots, Vector2(-6.5, -21.0)), "the opposite north sidewalk has a lamp")
	_assert(_has_spot_near(spots, Vector2(6.5, -41.0)), "the north hill has a lamp")
	var hill := _spot_near(spots, Vector2(6.5, -41.0))
	_assert(hill != null and hill.global_position.y > 5.8, "the hill lamp sits on the slope, not the flat curb")
	_assert(_has_spot_near(spots, Vector2(-34.0, 16.0)), "the southwest lot has a lamp")
	for node in spots:
		var spot := node as SpotLight3D
		if spot == null:
			_assert(false, "spotlight node is a SpotLight3D")
			continue
		var direction := -spot.global_transform.basis.z
		_assert(direction.dot(Vector3.DOWN) > 0.95, "the spotlight aims down from the bulb")
		_assert(spot.light_energy > 1.0, "the lamp is lit at night by default")
		_assert(not spot.shadow_enabled, "the pool stays soft, without a hard shadow")
		if spot.name == "CenterLampSpot":
			continue
		_assert(spot.spot_angle >= 50.0, "the street cones stay wide enough to cover the pavement")
	bank.call(&"apply_hour", 12.0)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy < 0.05, "street lamps stay off at noon")
	bank.call(&"apply_hour", 23.0)
	for node in spots:
		var spot := node as SpotLight3D
		_assert(spot != null and spot.light_energy > 1.0, "street lamps turn back on after dusk")
	var bulbs := 0
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with("Difusor de luminaria") and mesh.material_override != null:
			bulbs += 1
	_assert(bulbs == street, "each street diffuser wears the glowing bulb material")
	var plaza_head := roundabout.find_child("Farola central difusor", true, false) as MeshInstance3D
	_assert(plaza_head != null and plaza_head.material_override != null, "the centre lamp head glows")
	if _failures.is_empty():
		print("OK: street lamps and the surrounding copies throw a downward pool.")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: ", failure)
	quit(1)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _has_spot_near(spots: Array[Node], site: Vector2) -> bool:
	return _spot_near(spots, site) != null


func _spot_near(spots: Array[Node], site: Vector2, radius: float = 1.5) -> SpotLight3D:
	for node in spots:
		var spot := node as SpotLight3D
		if spot == null:
			continue
		var offset := Vector2(spot.global_position.x - site.x, spot.global_position.z - site.y)
		if offset.length() < radius:
			return spot
	return null
