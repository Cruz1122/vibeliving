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

## The switch starts at 18:00. The one-minute fade keeps the cut from popping on
## screen; full brightness lands at 18:01.
const LAMP_ON_HOUR := 18.0
const LAMP_FADE_HOURS := 1.0 / 60.0
const DAWN_START_HOUR := 4.0
const DAWN_END_HOUR := 6.0

const LAMP_COLOR := Color(1.0, 0.74, 0.40)
const BULB_OFF := Color(0.22, 0.21, 0.20)
const BULB_ON := Color(1.0, 0.90, 0.62)
const SPOT_ENERGY := 3.4
const POOL_ENERGY := 0.38
const POOL_DIAMETER := 18.0
const SPOT_RANGE := 10.0
const SPOT_ANGLE := 62.0
const MAX_VISIBLE_SPOTS := 6
const SPOT_SWAP_HYSTERESIS := 2.0
const SPOT_BUDGET_INTERVAL := 0.25
const GROUND_LIFT := 0.05
## One taller straight post on the roundabout island. The bulb sits on the tip,
## and the beam covers the island grass.
const CENTER_SCALE := 2.0
const CENTER_ENERGY := 8.5
const CENTER_RANGE := 12.0
const CENTER_ANGLE := 40.0
const CENTER_POOL_DIAMETER := 15.0
const CENTER_POOL_ENERGY := 0.9
const CENTER_GROUND_Y := 0.38
const CENTER_POOL_Y := 0.42
## Near the street edge of the sidewalk, inset from the curb. The curb is at 5.75
## and the grass lots start at 7.0, so 6.15 is on the pavement, close to that
## edge and clear of the lawn.
const SIDEWALK_OFFSET := 6.15
const SIDEWALK_Y := 0.20
## First post on each approach. 13 m sat in the roundabout mouth, in front of the
## yield line (15.5 m). 16.5 m is the sidewalk beside the crosswalk.
const NEAR_ALONG := 16.5
## Extra posts, in metres from the roundabout centre. The eight imported lamps
## line one sidewalk of each approach once they are seated off the carriageway.
## These fill the opposite sidewalk and the gaps along each curb. Nothing stands
## on the grass lots or on the north hillside.
const SURROUNDING_SITES: Array[Vector2] = [
	Vector2(-SIDEWALK_OFFSET, -21.0), Vector2(-SIDEWALK_OFFSET, -29.0),
	Vector2(SIDEWALK_OFFSET, 21.0),
	Vector2(21.0, -SIDEWALK_OFFSET), Vector2(29.0, -SIDEWALK_OFFSET),
	Vector2(-21.0, SIDEWALK_OFFSET), Vector2(-29.0, SIDEWALK_OFFSET),
	Vector2(-SIDEWALK_OFFSET, -NEAR_ALONG), Vector2(SIDEWALK_OFFSET, -NEAR_ALONG),
	Vector2(-SIDEWALK_OFFSET, NEAR_ALONG), Vector2(SIDEWALK_OFFSET, NEAR_ALONG),
	Vector2(-NEAR_ALONG, -SIDEWALK_OFFSET), Vector2(-NEAR_ALONG, SIDEWALK_OFFSET),
	Vector2(NEAR_ALONG, -SIDEWALK_OFFSET), Vector2(NEAR_ALONG, SIDEWALK_OFFSET),
	Vector2(-34.0, -SIDEWALK_OFFSET), Vector2(34.0, SIDEWALK_OFFSET),
	# Two posts on each sidewalk curve. The curb arc is radius 15.10 and the
	# grass starts at 16.60, so 15.50 sits near that curb without standing on it.
	Vector2(8.44, -13.00), Vector2(13.00, -8.44),
	Vector2(13.00, 8.44), Vector2(8.44, 13.00),
	Vector2(-8.44, 13.00), Vector2(-13.00, 8.44),
	Vector2(-13.00, -8.44), Vector2(-8.44, -13.00),
]

const WEIGHT_EPSILON := 0.002

var _spots: Array[SpotLight3D] = []
var _active_spots: Array[SpotLight3D] = []
var _pool_transforms: Array[Transform3D] = []
var _center_pool_transform := Transform3D.IDENTITY
var _center_pool_mesh: PlaneMesh
var _pool_material: ShaderMaterial
var _center_pool_material: ShaderMaterial
var _bulb_material: StandardMaterial3D
var _cycle: DayNightCycle
var _spot_budget_elapsed := 0.0
var _current_night_weight := 1.0
var _last_applied_weight := -1.0
var _state_write_count := 0


func build(roundabout: Node3D) -> void:
	_spots.clear()
	_active_spots.clear()
	_pool_transforms.clear()
	_center_pool_transform = Transform3D.IDENTITY
	_center_pool_mesh = null
	_spot_budget_elapsed = 0.0
	_last_applied_weight = -1.0
	_state_write_count = 0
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
	_seat_imported_posts(roundabout)
	_spawn_surrounding(roundabout)
	_spawn_center(roundabout)
	_collide_posts(roundabout)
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
	_add_pool_instances(pool_mesh, _pool_transforms, _pool_material, "StreetLampPools")
	var center_transforms: Array[Transform3D] = [_center_pool_transform]
	_add_pool_instances(_center_pool_mesh, center_transforms, _center_pool_material, "CenterLampPool")
	_apply_weight(1.0)
	_refresh_spot_budget()


func _process(delta: float) -> void:
	_spot_budget_elapsed += delta
	if _spot_budget_elapsed >= SPOT_BUDGET_INTERVAL:
		_spot_budget_elapsed = 0.0
		_refresh_spot_budget()
	if not is_instance_valid(_cycle):
		_cycle = _find_cycle()
	if _cycle == null:
		return
	_apply_weight(night_weight(_cycle.get_time_of_day()))


## The profile can be a child of the map (standalone scene) or a sibling of the
## map (main.tscn mounts it once for the whole app); the group finds both.
func _find_cycle() -> DayNightCycle:
	var direct := get_node_or_null(^"../VisualProfile/DayNightCycle") as DayNightCycle
	if direct != null:
		return direct
	var profile := get_tree().get_first_node_in_group(&"vibeliving_visual_profile")
	return profile.get_node_or_null(^"DayNightCycle") as DayNightCycle if profile != null else null


func apply_hour(hour: float) -> void:
	_apply_weight(night_weight(hour))


func surrounding_count() -> int:
	return SURROUNDING_SITES.size()


## The imported posts stand on the carriageway, about 1.5 m inside the curb.
## Slide each post, arm and diffuser out to the sidewalk centreline.
func _seat_imported_posts(roundabout: Node3D) -> void:
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if not label.begins_with(POLE_PREFIX) or label.contains("copia") or label.contains("central"):
			continue
		var pole := mesh as MeshInstance3D
		var box := pole.global_transform * pole.get_aabb()
		var suffix := label.trim_prefix(POLE_PREFIX)
		if _is_south_end(box.get_center()):
			_drop_luminaire(roundabout, suffix)
			continue
		var seated := _sidewalk_seat(box.get_center().x, box.get_center().z)
		var delta := Vector3(seated.x - box.get_center().x, seated.y - box.position.y, seated.z - box.get_center().z)
		for part_name in [POLE_PREFIX + suffix, "Brazo de luminaria" + suffix, BULB_PREFIX + suffix]:
			var part := _find_exact(roundabout, part_name)
			if part == null:
				continue
			part.global_position += delta


## The south road ends in the landslide. The outer post on each sidewalk stands
## in that rock pile, beside the cone, so both of that pair go.
func _is_south_end(at: Vector3) -> bool:
	return at.z > 26.0 and absf(at.z) > absf(at.x)


func _drop_luminaire(roundabout: Node3D, suffix: String) -> void:
	for part_name in [POLE_PREFIX + suffix, "Brazo de luminaria" + suffix, BULB_PREFIX + suffix]:
		var part := _find_exact(roundabout, part_name)
		if part != null:
			part.free()


func _sidewalk_seat(x: float, z: float) -> Vector3:
	if absf(x) <= absf(z):
		return Vector3(signf(x) * SIDEWALK_OFFSET, SIDEWALK_Y, z)
	return Vector3(x, SIDEWALK_Y, signf(z) * SIDEWALK_OFFSET)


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
	var bulb := _find_exact(roundabout, "Difusor de luminaria")
	if pole == null or bulb == null:
		return
	var pole_box := pole.global_transform * pole.get_aabb()
	var src_base := Vector3(pole_box.get_center().x, pole_box.position.y, pole_box.get_center().z)
	var base := Vector3(0.0, CENTER_GROUND_Y, 0.0)
	var post := _stamp(roundabout, pole, src_base, Basis.IDENTITY, base, CENTER_SCALE, "Farola central poste")
	var head := _stamp(roundabout, bulb, src_base, Basis.IDENTITY, base, CENTER_SCALE, "Farola central difusor")
	_seat_head_on_post(post, head)
	head.material_override = _bulb_material
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lit := head.global_transform * head.get_aabb()
	var spot := _add_spot(lit.get_center(), CENTER_ENERGY, CENTER_RANGE, CENTER_ANGLE)
	spot.name = "CenterLampSpot"
	spot.spot_attenuation = 0.55
	spot.spot_angle_attenuation = 0.45
	_center_pool_mesh = PlaneMesh.new()
	_center_pool_mesh.orientation = PlaneMesh.FACE_Y
	_center_pool_mesh.size = Vector2(CENTER_POOL_DIAMETER, CENTER_POOL_DIAMETER)
	_center_pool_material = _pool_material.duplicate() as ShaderMaterial
	_center_pool_transform = global_transform.affine_inverse() * Transform3D(Basis.IDENTITY,
		Vector3(lit.get_center().x, CENTER_POOL_Y + GROUND_LIFT, lit.get_center().z))


## The posts are meshes. A thin capsule on each shaft stops a walker from
## passing through the pole. The arm and the bulb stay overhead, without a body.
const POST_RADIUS := 0.11


func _collide_posts(roundabout: Node3D) -> void:
	for mesh in roundabout.find_children("*", "MeshInstance3D", true, false):
		var pole := mesh as MeshInstance3D
		if pole == null:
			continue
		var label := String(pole.name)
		if not label.begins_with(POLE_PREFIX) and label != "Farola central poste":
			continue
		var box: AABB = pole.global_transform * pole.get_aabb()
		var height := maxf(box.size.y, POST_RADIUS * 2.0 + 0.05)
		# The shaft's own thickness, and never thinner than the pavement posts.
		var radius := maxf(POST_RADIUS, minf(box.size.x, box.size.z) * 0.5)
		if label == "Farola central poste":
			radius = maxf(radius, POST_RADIUS * 2.0)
		var body := StaticBody3D.new()
		body.name = "PoleSolid"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CapsuleShape3D.new()
		shape.radius = radius
		shape.height = height
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = height * 0.5
		body.add_child(collision)
		# Keep the body on this scripted node. Static batching frees the pole
		# mesh, and a collider parented to that mesh disappears with it.
		add_child(body)
		body.global_position = Vector3(box.get_center().x, box.position.y, box.get_center().z)


## The imported head hangs off the side arm. On the island post it sits centered
## on the tip, so the lamp reads as a straight I.
func _seat_head_on_post(post: MeshInstance3D, head: MeshInstance3D) -> void:
	var post_box: AABB = post.global_transform * post.get_aabb()
	var head_box: AABB = head.global_transform * head.get_aabb()
	var target := Vector3(
		post_box.get_center().x,
		post_box.end.y + head_box.size.y * 0.5 - 0.04,
		post_box.get_center().z,
	)
	head.global_position += target - head_box.get_center()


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
	if absf(site.x) > 8.0 and absf(site.y) > 8.0:
		return Vector3(-site.x, 0.0, -site.y).normalized()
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
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 20.0
	spot.distance_fade_length = 8.0
	spot.spot_angle = angle
	spot.spot_attenuation = 0.85 if energy > SPOT_ENERGY else 1.05
	spot.spot_angle_attenuation = 0.3 if energy > SPOT_ENERGY else 0.4
	spot.set_meta(&"base_energy", energy)
	_spots.append(spot)
	return spot


func _add_pool(_mesh: PlaneMesh, origin: Vector3, ground_y: float) -> void:
	_pool_transforms.append(global_transform.affine_inverse() * Transform3D(Basis.IDENTITY,
		Vector3(origin.x, ground_y + GROUND_LIFT, origin.z)))


func _add_pool_instances(
	mesh: PlaneMesh,
	transforms: Array[Transform3D],
	material: ShaderMaterial,
	node_name: String,
) -> void:
	if mesh == null or transforms.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for index in transforms.size():
		instances.set_instance_transform(index, transforms[index])
	var pool := MultiMeshInstance3D.new()
	pool.name = node_name
	pool.multimesh = instances
	pool.material_override = material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(pool)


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


## Count of render-state write batches applied to spots, pools and bulb material (tests).
func get_state_write_count() -> int:
	return _state_write_count


func _apply_weight(night: float) -> void:
	var weight := clampf(night, 0.0, 1.0)
	if _last_applied_weight >= 0.0 and absf(weight - _last_applied_weight) < WEIGHT_EPSILON:
		return
	_last_applied_weight = weight
	_current_night_weight = weight
	_state_write_count += 1
	for spot in _spots:
		if not is_instance_valid(spot):
			continue
		var base_energy := float(spot.get_meta(&"base_energy", SPOT_ENERGY))
		spot.light_energy = base_energy * _current_night_weight
		var desired := _current_night_weight > 0.02 and _active_spots.has(spot)
		if spot.visible != desired:
			spot.visible = desired
	if _pool_material != null:
		_pool_material.set_shader_parameter(&"pool_energy", POOL_ENERGY * _current_night_weight)
	if _center_pool_material != null:
		_center_pool_material.set_shader_parameter(&"pool_energy", CENTER_POOL_ENERGY * _current_night_weight)
	if _bulb_material != null:
		_bulb_material.albedo_color = BULB_OFF.lerp(BULB_ON, _current_night_weight)


func _refresh_spot_budget() -> void:
	var viewer := _resolve_light_viewer()
	if viewer == null:
		var retained: Array[SpotLight3D] = []
		for spot in _active_spots:
			if is_instance_valid(spot) and _spots.has(spot) and not retained.has(spot):
				retained.append(spot)
		for spot in _spots:
			if retained.size() >= mini(MAX_VISIBLE_SPOTS, _spots.size()):
				break
			if is_instance_valid(spot) and not retained.has(spot):
				retained.append(spot)
		_active_spots = retained
	else:
		var viewer_position := viewer.global_position
		var nearest: Array[SpotLight3D] = _spots.duplicate()
		nearest.sort_custom(func(a: SpotLight3D, b: SpotLight3D) -> bool:
			return a.global_position.distance_squared_to(viewer_position) \
				< b.global_position.distance_squared_to(viewer_position)
		)
		var selected: Array[SpotLight3D] = []
		for spot in _active_spots:
			if is_instance_valid(spot) and _spots.has(spot) and not selected.has(spot):
				selected.append(spot)
		for challenger in nearest:
			if selected.has(challenger):
				continue
			if selected.size() < MAX_VISIBLE_SPOTS:
				selected.append(challenger)
				continue
			var farthest := selected[0]
			for active in selected:
				if active.global_position.distance_to(viewer_position) \
						> farthest.global_position.distance_to(viewer_position):
					farthest = active
			if challenger.global_position.distance_to(viewer_position) + SPOT_SWAP_HYSTERESIS \
					< farthest.global_position.distance_to(viewer_position):
				selected.erase(farthest)
				selected.append(challenger)
			else:
				break
		_active_spots = selected
	for spot in _spots:
		if is_instance_valid(spot):
			var desired := _current_night_weight > 0.02 and _active_spots.has(spot)
			if spot.visible != desired:
				spot.visible = desired


func _resolve_light_viewer() -> Node3D:
	var viewport := get_viewport()
	if viewport != null:
		var camera := viewport.get_camera_3d()
		if is_instance_valid(camera) and camera.is_inside_tree():
			return camera
	var tree := get_tree()
	if tree != null:
		var player := tree.get_first_node_in_group(&"player") as Node3D
		if is_instance_valid(player) and player.is_inside_tree():
			return player
	return null


## Night weight of [param hour] in [0, 1]: 0 by day, fading in at 18:00, fading out at dawn.
## Shared with NightEmissive so the street lamps and the shop windows switch together.
static func night_weight(hour: float) -> float:
	var wrapped := fposmod(hour, 24.0)
	if wrapped >= LAMP_ON_HOUR + LAMP_FADE_HOURS or wrapped <= DAWN_START_HOUR:
		return 1.0
	if wrapped < DAWN_END_HOUR:
		return 1.0 - smoothstep(DAWN_START_HOUR, DAWN_END_HOUR, wrapped)
	if wrapped > LAMP_ON_HOUR:
		return smoothstep(LAMP_ON_HOUR, LAMP_ON_HOUR + LAMP_FADE_HOURS, wrapped)
	return 0.0
