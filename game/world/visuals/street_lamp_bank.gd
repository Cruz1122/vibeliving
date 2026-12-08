extends Node3D
## Soft downward light for every street lamp on the roundabout.
##
## The imported posts (`Poste de alumbrado` / `Difusor de luminaria`) are only
## meshes. This node hangs a warm SpotLight under each diffuser, a glowing bulb
## material, and an additive pool on the pavement so the light reads as a soft
## disc on the ground. Energy follows the day/night cycle: full after dusk,
## off at noon.

const BULB_PREFIX := "Difusor de luminaria"
const POLE_PREFIX := "Poste de alumbrado"
const POOL_SHADER: Shader = preload("res://game/world/visuals/street_lamp_pool.gdshader")

const LAMP_COLOR := Color(1.0, 0.74, 0.40)
const BULB_OFF := Color(0.22, 0.21, 0.20)
const BULB_ON := Color(1.0, 0.90, 0.62)
const SPOT_ENERGY := 3.4
const POOL_ENERGY := 0.38
const POOL_DIAMETER := 18.0
const SPOT_RANGE := 14.0
const SPOT_ANGLE := 62.0
const GROUND_LIFT := 0.05
## One taller post on the roundabout island. The beam stays narrow so it lights
## the grass under the head and does not flood the ring.
const CENTER_SCALE := 2.0
const CENTER_ENERGY := 4.2
const CENTER_RANGE := 13.0
const CENTER_ANGLE := 32.0
const CENTER_POOL_DIAMETER := 11.0
const CENTER_GROUND_Y := 0.38
const CENTER_POOL_Y := 0.42
## Extra posts, in metres from the roundabout centre. The eight imported lamps
## only line one curb of each approach. These fill the opposite sidewalk, the
## start of the north hill (before the road works) and the open grass of the
## four lots, clear of the building footprints.
const SURROUNDING_SITES: Array[Vector2] = [
	Vector2(-6.5, -21.0), Vector2(-6.5, -29.0),
	Vector2(6.5, 21.0), Vector2(6.5, 29.0),
	Vector2(21.0, -6.5), Vector2(29.0, -6.5),
	Vector2(-21.0, 6.5), Vector2(-29.0, 6.5),
	Vector2(6.5, -41.0), Vector2(-6.5, -41.0),
	Vector2(-34.0, 16.0), Vector2(-14.0, 30.0), Vector2(-14.0, 12.0),
	Vector2(-36.0, -26.0), Vector2(-10.0, -11.0),
	Vector2(32.0, -28.0), Vector2(14.0, -30.0), Vector2(14.0, -12.0),
	Vector2(34.0, 14.0), Vector2(32.0, 28.0), Vector2(14.0, 12.0),
]

var _spots: Array[SpotLight3D] = []
var _pool_material: ShaderMaterial
var _bulb_material: StandardMaterial3D


func build(roundabout: Node3D) -> void:
	_spots.clear()
	_bulb_material = StandardMaterial3D.new()
	_bulb_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulb_material.albedo_color = BULB_ON
	_pool_material = ShaderMaterial.new()
	_pool_material.shader = POOL_SHADER
	_pool_material.set_shader_parameter(&"pool_color", LAMP_COLOR)
	_pool_material.set_shader_parameter(&"pool_energy", POOL_ENERGY)
	var pool_mesh := PlaneMesh.new()
	pool_mesh.orientation = PlaneMesh.FACE_Y
	pool_mesh.size = Vector2(POOL_DIAMETER, POOL_DIAMETER)
	_spawn_surrounding(roundabout)
	_spawn_center(roundabout)
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		var diffuser := mesh as MeshInstance3D
		if diffuser == null or not String(diffuser.name).begins_with(BULB_PREFIX):
			continue
		diffuser.material_override = _bulb_material
		diffuser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bulb := diffuser.global_transform * diffuser.get_aabb()
		var origin := bulb.get_center()
		_add_spot(origin)
		_add_pool(pool_mesh, origin, _ground_y(roundabout, origin))
	_apply_weight(1.0)


func _process(_delta: float) -> void:
	var cycle := get_node_or_null(^"../VisualProfile/DayNightCycle") as DayNightCycle
	if cycle == null:
		return
	_apply_weight(_night_weight(cycle.get_time_of_day()))


func apply_hour(hour: float) -> void:
	_apply_weight(_night_weight(hour))


func surrounding_count() -> int:
	return SURROUNDING_SITES.size()


func _spawn_surrounding(roundabout: Node3D) -> void:
	var pole := _find_exact(roundabout, "Poste de alumbrado")
	var arm := _find_exact(roundabout, "Brazo de luminaria")
	var bulb := _find_exact(roundabout, "Difusor de luminaria")
	if pole == null or arm == null or bulb == null:
		return
	var pole_box := pole.global_transform * pole.get_aabb()
	var bulb_box := bulb.global_transform * bulb.get_aabb()
	var src_base := Vector3(pole_box.get_center().x, pole_box.position.y, pole_box.get_center().z)
	var src_arm := bulb_box.get_center() - src_base
	src_arm.y = 0.0
	if src_arm.length_squared() < 0.01:
		src_arm = Vector3.LEFT
	else:
		src_arm = src_arm.normalized()
	var site_count := SURROUNDING_SITES.size()
	for index in site_count:
		var site: Vector2 = SURROUNDING_SITES[index]
		var ground_y := _site_height(site.x, site.y)
		var base := Vector3(site.x, ground_y, site.y)
		var toward := _arm_toward(site)
		var angle := src_arm.signed_angle_to(toward, Vector3.UP)
		var turn := Basis(Vector3.UP, angle)
		_stamp(roundabout, pole, src_base, turn, base, 1.0, "Poste de alumbrado copia %d" % index)
		_stamp(roundabout, arm, src_base, turn, base, 1.0, "Brazo de luminaria copia %d" % index)
		_stamp(roundabout, bulb, src_base, turn, base, 1.0, "Difusor de luminaria copia %d" % index)


func _spawn_center(roundabout: Node3D) -> void:
	var pole := _find_exact(roundabout, "Poste de alumbrado")
	var arm := _find_exact(roundabout, "Brazo de luminaria")
	var bulb := _find_exact(roundabout, "Difusor de luminaria")
	if pole == null or arm == null or bulb == null:
		return
	var pole_box := pole.global_transform * pole.get_aabb()
	var src_base := Vector3(pole_box.get_center().x, pole_box.position.y, pole_box.get_center().z)
	var base := Vector3(0.0, CENTER_GROUND_Y, 0.0)
	var turn := Basis(Vector3.UP, _src_arm_angle(pole, bulb, Vector3(0.0, 0.0, -1.0)))
	_stamp(roundabout, pole, src_base, turn, base, CENTER_SCALE, "Farola central poste")
	_stamp(roundabout, arm, src_base, turn, base, CENTER_SCALE, "Farola central brazo")
	var head := _stamp(roundabout, bulb, src_base, turn, base, CENTER_SCALE, "Farola central difusor")
	head.material_override = _bulb_material
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lit := head.global_transform * head.get_aabb()
	var spot := _add_spot(lit.get_center(), CENTER_ENERGY, CENTER_RANGE, CENTER_ANGLE)
	spot.name = "CenterLampSpot"
	spot.spot_attenuation = 1.35
	spot.spot_angle_attenuation = 2.2
	var plaza := PlaneMesh.new()
	plaza.orientation = PlaneMesh.FACE_Y
	plaza.size = Vector2(CENTER_POOL_DIAMETER, CENTER_POOL_DIAMETER)
	_add_pool(plaza, lit.get_center(), CENTER_POOL_Y)


func _src_arm_angle(pole: MeshInstance3D, bulb: MeshInstance3D, toward: Vector3) -> float:
	var pole_box := pole.global_transform * pole.get_aabb()
	var bulb_box := bulb.global_transform * bulb.get_aabb()
	var src_base := Vector3(pole_box.get_center().x, pole_box.position.y, pole_box.get_center().z)
	var src_arm := bulb_box.get_center() - src_base
	src_arm.y = 0.0
	if src_arm.length_squared() < 0.01:
		src_arm = Vector3.LEFT
	else:
		src_arm = src_arm.normalized()
	return src_arm.signed_angle_to(toward, Vector3.UP)


func _stamp(
	roundabout: Node3D,
	src: MeshInstance3D,
	src_base: Vector3,
	turn: Basis,
	base: Vector3,
	scale: float,
	label: String,
) -> MeshInstance3D:
	var copy := src.duplicate() as MeshInstance3D
	var src_global: Transform3D = src.global_transform
	var scaled := Basis.from_scale(Vector3.ONE * scale)
	copy.name = label
	roundabout.add_child(copy)
	copy.global_transform = Transform3D(
		turn * scaled * src_global.basis,
		turn * scaled * (src_global.origin - src_base) + base,
	)
	return copy


func _find_exact(root: Node, node_name: String) -> MeshInstance3D:
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name) == node_name:
			return mesh as MeshInstance3D
	return null


func _arm_toward(site: Vector2) -> Vector3:
	if absf(site.x) < 10.0:
		return Vector3(-signf(site.x), 0.0, 0.0)
	if absf(site.y) < 10.0:
		return Vector3(0.0, 0.0, -signf(site.y))
	return Vector3(-site.x, 0.0, -site.y).normalized()


## Flat curb and lots sit near y=0.20. The north sidewalk leaves that plane at
## z=-37 and climbs about 0.176 m per metre, measured on the imported mesh.
func _site_height(x: float, z: float) -> float:
	if absf(x) < 8.0 and z < -37.0:
		return 0.21 + (-37.0 - z) * 0.176
	return 0.20


func _add_spot(
	origin: Vector3,
	energy: float = SPOT_ENERGY,
	light_range: float = SPOT_RANGE,
	angle: float = SPOT_ANGLE,
) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.name = "StreetLampSpot"
	add_child(spot)
	spot.global_position = origin + Vector3(0.0, -0.12, 0.0)
	# SpotLight shines along -Z. look_at aims -Z at the target.
	spot.look_at(spot.global_position + Vector3.DOWN, Vector3.RIGHT)
	spot.light_color = LAMP_COLOR
	spot.light_energy = energy
	spot.light_specular = 0.15
	spot.shadow_enabled = false
	spot.spot_range = light_range
	spot.spot_angle = angle
	spot.spot_attenuation = 0.85 if energy > SPOT_ENERGY else 1.05
	spot.spot_angle_attenuation = 0.3 if energy > SPOT_ENERGY else 0.4
	spot.set_meta(&"base_energy", energy)
	_spots.append(spot)
	return spot


func _add_pool(mesh: PlaneMesh, origin: Vector3, ground_y: float) -> void:
	var pool := MeshInstance3D.new()
	pool.name = "StreetLampPool"
	pool.mesh = mesh
	pool.material_override = _pool_material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(pool)
	pool.global_position = Vector3(origin.x, ground_y + GROUND_LIFT, origin.z)


func _ground_y(roundabout: Node3D, at: Vector3) -> float:
	var ground_y := 0.2
	var best_distance := 6.0
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		var pole := mesh as MeshInstance3D
		if pole == null or not String(pole.name).begins_with(POLE_PREFIX):
			continue
		var box := pole.global_transform * pole.get_aabb()
		var distance := Vector2(box.get_center().x - at.x, box.get_center().z - at.z).length()
		if distance < best_distance:
			best_distance = distance
			ground_y = box.position.y
	return ground_y


func _apply_weight(night: float) -> void:
	var weight := clampf(night, 0.0, 1.0)
	for spot in _spots:
		if not is_instance_valid(spot):
			continue
		var base_energy := float(spot.get_meta(&"base_energy", SPOT_ENERGY))
		spot.light_energy = base_energy * weight
		spot.visible = weight > 0.02
	if _pool_material != null:
		_pool_material.set_shader_parameter(&"pool_energy", POOL_ENERGY * weight)
	if _bulb_material != null:
		_bulb_material.albedo_color = BULB_OFF.lerp(BULB_ON, weight)


func _night_weight(hour: float) -> float:
	var wrapped := fposmod(hour, 24.0)
	if wrapped >= 20.0 or wrapped <= 4.0:
		return 1.0
	if wrapped < 6.0:
		return 1.0 - smoothstep(4.0, 6.0, wrapped)
	if wrapped > 18.0:
		return smoothstep(18.0, 20.0, wrapped)
	return 0.0
