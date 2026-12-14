extends Node3D

signal confirmed(item: int, pose: Transform3D, wall_mounted: bool)

const REACH := 8.0
const CLEARANCE := 0.025
## Overlaps read per clearance check; characters among them are skipped.
const MAX_CLEARANCE_HITS := 32
const GREEN := Color(0.21, 0.93, 0.48, 0.57)
const RED := Color(1.0, 0.24, 0.26, 0.57)
const WALL_DECOR: Array[StringName] = [
	&"decoracion_cuadro", &"decoracion_poster_aserrador",
	&"decoracion_poster_token", &"decoracion_poster_saltman",
]
## Small enough to rest on another furniture surface instead of requiring the
## floor. Screens and the console deliberately join the list: they are meant to
## sit on the mueble de TV, a desk or a display table.
const SURFACE_ITEMS: Array[StringName] = [
	&"decoracion_lampara", &"decoracion_planta", &"decoracion_escultura",
	&"televisor", &"monitor", &"wastestation", &"computer_basic_laptop", &"computer_desktop",
	&"computer_workstation", &"computer_high_end_tower",
]
const SCREEN_PRODUCTS: Array[StringName] = [&"televisor", &"monitor"]
const SCREEN_STAND_PREFIXES: Array[String] = ["ScreenStand", "Base del soporte", "Cuello del soporte"]

var item := 0
var valid := false
var inside_furnishing_area := false
var preview: Node3D
var _map: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _material := StandardMaterial3D.new()
var _box := BoxShape3D.new()
var _bounds: AABB
var _wall_bounds: AABB
var _active_bounds: AABB
var _angle := 0.0
var _confirm := false
var _on_wall := false
var _wall_capable := false
var _wall_mode := false
var _small_decoration := false


func setup(map: Node3D, player: CharacterBody3D, camera: Camera3D) -> void:
	_map = map
	_player = player
	_camera = camera
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.roughness = 0.85
	_material.emission_enabled = true
	_material.emission_energy_multiplier = 0.45
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	set_physics_process(false)


func start(unit: int, product: StringName) -> void:
	cancel()
	item = unit
	_on_wall = product in WALL_DECOR
	_wall_capable = product in SCREEN_PRODUCTS
	_wall_mode = false
	_small_decoration = product in SURFACE_ITEMS
	_angle = snappedf(_player.global_rotation.y, PI * 0.5)
	# Visual only: no collision bodies while the preview follows the aim.
	preview = _map.make_furniture(self, product, Vector3.ZERO, true)
	preview.hide()
	_bounds = _map._bounds(preview)
	_wall_bounds = _map.bounds_excluding(preview, SCREEN_STAND_PREFIXES) if _wall_capable else _bounds
	if not _wall_bounds.has_volume():
		_wall_bounds = _bounds
	_active_bounds = _bounds
	_box.size = _bounds.size.max(Vector3.ONE * 0.018)
	for mesh: MeshInstance3D in preview.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_physics_process(true)


## Turns the preview by quarter turns: +1 counter-clockwise (left), -1 clockwise.
func rotate_preview(direction: int = 1) -> void:
	_angle += PI * 0.5 * signi(direction)


func request_confirmation() -> void:
	_confirm = true


func cancel() -> void:
	if is_instance_valid(preview):
		remove_child(preview)
		preview.queue_free()
		preview = null
	item = 0
	valid = false
	inside_furnishing_area = false
	_confirm = false
	_wall_mode = false
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var start := _camera.global_position
	var end := start - _camera.global_basis.z * REACH
	var hit := _ray(start, end)
	preview.show()
	if hit.is_empty():
		_wall_mode = false
		if _wall_capable:
			_map.set_screen_mounted(preview, false)
		preview.global_position = end - Vector3.UP * _active_bounds.get_center().y
		valid = false
		inside_furnishing_area = false
		_confirm = false
		_set_preview_color(RED)
		return
	var point: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	_wall_mode = _on_wall or (_wall_capable and absf(normal.y) < 0.2)
	var active := _wall_bounds if _wall_mode else _bounds
	_active_bounds = active
	_box.size = active.size.max(Vector3.ONE * 0.018)
	if _wall_capable:
		_map.set_screen_mounted(preview, _wall_mode)
	if _wall_mode:
		var horizontal := Vector3(normal.x, 0, normal.z).normalized()
		if not horizontal.is_zero_approx():
			preview.global_rotation.y = atan2(horizontal.x, horizontal.z)
		# Keep the back face off the wall instead of the model origin: the
		# preview shape otherwise intersects the wall and can never turn green.
		preview.global_position = point + horizontal * (CLEARANCE - active.position.z) \
			- Vector3.UP * active.get_center().y
		valid = absf(normal.y) < 0.2 and _has_support(-horizontal, active)
	else:
		preview.global_rotation.y = _angle
		preview.global_position = point + Vector3.UP * CLEARANCE
		valid = normal.y > 0.95 and _has_support(Vector3.DOWN, active)
	inside_furnishing_area = _map.encloses_furniture(preview.global_transform, active)
	valid = valid and inside_furnishing_area and _is_clear(active)
	_set_preview_color(GREEN if valid else RED)
	if _confirm and valid:
		confirmed.emit(item, preview.global_transform, _wall_mode)
	_confirm = false


## Whether the current preview would mount flat on a vertical wall.
func is_wall_mounted() -> bool:
	return _wall_mode


func _set_preview_color(color: Color) -> void:
	_material.albedo_color = color
	_material.emission = color


## Probes sit around the model's AABB centre: a model whose origin is not its centre
## would otherwise sample floor beside its real footprint.
func _has_support(direction: Vector3, bounds: AABB) -> bool:
	var plane := Vector2(bounds.size.x, bounds.size.y if _wall_mode else bounds.size.z) * 0.45
	var centre := bounds.get_center()
	for x in [-plane.x, plane.x]:
		for edge in [-plane.y, plane.y]:
			var local := Vector3(centre.x + x, centre.y + edge, 0) if _wall_mode \
				else Vector3(centre.x + x, 0, centre.z + edge)
			var corner := preview.to_global(local)
			var hit := _ray(corner, corner + direction * 0.09)
			if hit.is_empty() or Vector3(hit.normal).dot(-direction) < 0.95:
				return false
			if not _small_decoration and hit.collider.has_meta(&"furniture_surface"):
				return false
	return true


## Characters never block a spot: the player's own capsule reaches a preview aimed near
## their feet, and visitors walk away. CharacterBody3D is the player, clients and pedestrians.
func _is_clear(bounds: AABB) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _box
	query.transform = Transform3D(preview.global_basis, preview.to_global(bounds.get_center()))
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(query, MAX_CLEARANCE_HITS):
		if not hit.collider is CharacterBody3D:
			return false
	query.collision_mask = preload("res://game/world/environment/model_playtest_door.gd").PLACEMENT_LAYER
	query.collide_with_bodies = false
	query.collide_with_areas = true
	return space.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)
