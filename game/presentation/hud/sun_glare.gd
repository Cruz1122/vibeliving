class_name SunGlare
extends CanvasLayer
## Screen-space sun glare (#immersion). Shows a lens flash when the camera looks
## near the sun, fades with the view angle, and disappears when a wall/roof or an
## interior blocks the sun.
##
## The node owns no clock: the session (or a test) calls [method update_sun]
## every frame with the live sun direction and energy. Occlusion uses one
## physics ray at [constant OCCLUSION_INTERVAL], never one per frame, and the
## visible strength is smoothed so a toggle cannot pop.

const DEFAULT_MAX_ANGLE_DEGREES := 42.0
const DEFAULT_FULL_ANGLE_DEGREES := 3.0
const ANGLE_LIMIT_EPSILON := 0.0001
const OCCLUSION_INTERVAL := 0.12
const OCCLUSION_DISTANCE := 140.0
const WORLD_COLLISION_MASK := 1
const FADE_RATE := 10.0
const STRENGTH_EPSILON := 0.002
const MIN_SUN_ENERGY := 0.02
const FULL_SUN_ENERGY := 0.35

@export_range(0.0, 90.0, 0.5) var max_angle_degrees := DEFAULT_MAX_ANGLE_DEGREES
@export_range(0.0, 45.0, 0.5) var full_angle_degrees := DEFAULT_FULL_ANGLE_DEGREES

@onready var _glow: ColorRect = $Glow
@onready var _material: ShaderMaterial = _glow.material as ShaderMaterial

var _strength := 0.0
var _target := 0.0
var _sun_direction := Vector3.UP
var _sun_energy := 0.0
var _sun_color := Color.WHITE
var _occlusion_clock := 0.0
var _occluded := false
var _indoor := false
var _profile: Node = null
var _profile_environment: Environment = null
var _profile_sun: DirectionalLight3D = null


## Reads the sun from the shared visual profile's sky shader (the same values
## that draw the visible disk) and updates the glare. A missing profile fades
## the glare out instead of failing.
func update_from_profile(camera: Camera3D, profile: Node, indoors: bool, delta: float, immediate: bool = false) -> void:
	if not is_instance_valid(profile):
		update_sun(camera, Vector3.UP, Color.WHITE, 0.0, indoors, delta, immediate)
		return
	if _profile != profile or not is_instance_valid(_profile):
		_profile = profile
		var world_environment := profile.find_child("WorldEnvironment", true, false) as WorldEnvironment
		_profile_environment = world_environment.environment if world_environment != null else null
		_profile_sun = profile.find_child("Sun", true, false) as DirectionalLight3D
	# The sky shader uniforms are the same values that draw the visible disk; the
	# directional light is the fallback if the sky changes or is missing.
	var fallback_direction := Vector3.UP
	var fallback_energy := 0.0
	if _profile_sun != null and _profile_sun.visible:
		fallback_direction = _profile_sun.global_basis.z
		fallback_energy = _profile_sun.light_energy
	var sky := _profile_environment.sky if _profile_environment != null else null
	var sky_material: ShaderMaterial = null
	if sky != null:
		sky_material = sky.sky_material as ShaderMaterial
	if sky_material == null:
		update_sun(camera, fallback_direction, Color.WHITE, fallback_energy, indoors, delta, immediate)
		return
	var direction: Variant = sky_material.get_shader_parameter(&"sun_direction")
	var color: Variant = sky_material.get_shader_parameter(&"sun_color")
	var energy: Variant = sky_material.get_shader_parameter(&"sun_energy")
	update_sun(
		camera,
		direction if direction is Vector3 else fallback_direction,
		color if color is Color else Color.WHITE,
		float(energy) if energy != null else fallback_energy,
		indoors,
		delta,
		immediate)


## Updates angle fade, sun energy, interior gate and wall occlusion.
## [param immediate] skips the smoothing (tests and teleports).
func update_sun(
		camera: Camera3D,
		direction: Vector3,
		color: Color,
		energy: float,
		indoors: bool,
		delta: float,
		immediate: bool = false) -> void:
	if not is_node_ready():
		return
	_sun_direction = direction.normalized() if direction.length_squared() > ANGLE_LIMIT_EPSILON else Vector3.UP
	_sun_color = color
	_sun_energy = maxf(energy, 0.0)
	_indoor = indoors
	_target = 0.0
	if is_instance_valid(camera) and not indoors:
		_target = _angle_fade(camera) * smoothstep(MIN_SUN_ENERGY, FULL_SUN_ENERGY, _sun_energy)
		if _target > 0.0:
			_update_occlusion(camera, delta)
			if _occluded:
				_target = 0.0
	var viewport_size := camera.get_viewport().get_visible_rect().size if is_instance_valid(camera) else Vector2.ZERO
	if is_instance_valid(camera) and viewport_size.x > 0.0 and viewport_size.y > 0.0:
		var world_point := camera.global_position + _sun_direction * 100.0
		# unproject_position mirrors points behind the camera; never write that
		# mirrored position or a fast turn would leave a flash on the far side.
		if not camera.is_position_behind(world_point):
			_material.set_shader_parameter(&"sun_uv", camera.unproject_position(world_point) / viewport_size)
		_material.set_shader_parameter(&"aspect", viewport_size.x / viewport_size.y)
	_material.set_shader_parameter(&"glare_color", _sun_color)
	if immediate:
		_strength = _target
	else:
		_strength = lerpf(_strength, _target, 1.0 - exp(-FADE_RATE * maxf(delta, 0.0)))
		if absf(_strength - _target) < STRENGTH_EPSILON:
			_strength = _target
	_material.set_shader_parameter(&"intensity", _strength)
	_glow.visible = _strength > STRENGTH_EPSILON


## Visible strength in [0, 1] after smoothing.
func get_strength() -> float:
	return _strength


## Drops the flash at once. The session calls it when leaving the world view, so
## a paused menu never keeps a stale sun flash on screen.
func reset() -> void:
	_strength = 0.0
	_target = 0.0
	_occluded = false
	_occlusion_clock = 0.0
	if is_node_ready():
		_material.set_shader_parameter(&"intensity", 0.0)
		_glow.visible = false


func get_target_strength() -> float:
	return _target


## True when the last occlusion query hit a wall, roof or prop.
func is_occluded() -> bool:
	return _occluded


## True when the session reported the player inside a building.
func is_indoor() -> bool:
	return _indoor


func _angle_fade(camera: Camera3D) -> float:
	var forward := -camera.global_basis.z
	var facing := forward.dot(_sun_direction)
	var inner := cos(deg_to_rad(clampf(full_angle_degrees, 0.0, max_angle_degrees)))
	var outer := cos(deg_to_rad(clampf(max_angle_degrees, full_angle_degrees, 90.0)))
	if inner <= outer:
		return 1.0 if facing >= inner else 0.0
	return smoothstep(outer, inner, facing)


func _update_occlusion(camera: Camera3D, delta: float) -> void:
	_occlusion_clock -= delta
	if _occlusion_clock > 0.0:
		return
	_occlusion_clock = OCCLUSION_INTERVAL
	var world := camera.get_world_3d()
	if world == null:
		_occluded = false
		return
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(
		from,
		from + _sun_direction * OCCLUSION_DISTANCE,
		WORLD_COLLISION_MASK)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.hit_from_inside = false
	query.exclude = _camera_ancestor_rids(camera)
	_occluded = not world.direct_space_state.intersect_ray(query).is_empty()


## The player capsule is in front of/around the camera; exclude it or the ray
## would always stop on the player itself.
func _camera_ancestor_rids(camera: Camera3D) -> Array[RID]:
	var rids: Array[RID] = []
	var node: Node = camera
	while node != null:
		if node is CollisionObject3D:
			rids.append((node as CollisionObject3D).get_rid())
		node = node.get_parent()
	return rids
