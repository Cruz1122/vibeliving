extends Node3D

signal confirmed(item: int, pose: Transform3D, wall_mounted: bool)
## A confirmation on a red preview: [param reason] is one of the REASON_* values.
signal rejected(reason: StringName)

const REACH := 8.0
## Why the preview is red; [constant REASON_NONE] while it is green. A wrong surface comes
## first, then the room, the support probes and the clearance box.
const REASON_NONE := &""
const REASON_OUTSIDE := &"outside"
const REASON_WALL := &"wall"
const REASON_FLOOR := &"floor"
const REASON_COLLISION := &"collision"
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
## A chair preview near one of these tables turns to face it. Mirrors the meeting rule's
## chairs and tables (game/app/session/meeting_furniture.gd).
const CHAIRS: Array[StringName] = [&"silla", &"silla_gaming"]
const TABLES: Array[StringName] = [&"mesa_reuniones", &"escritorio"]
## Horizontal gap from a table's footprint within which a chair faces it (the meeting
## rule's CHAIR_REACH), and the floor-height difference that still counts as the same floor.
const FACE_TABLE_REACH := 1.5
const FACE_TABLE_FLOOR_TOLERANCE := 0.40
## Radius of the search around the preview: the reach plus half the longest table.
const FACE_TABLE_SEARCH := 3.5
const SCREEN_STAND_PREFIXES: Array[String] = ["ScreenStand", "Base del soporte", "Cuello del soporte"]

var item := 0
var valid := false
var inside_furnishing_area := false
var reason := REASON_NONE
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
## Quarter turns the player added with rotate_preview, on top of the automatic yaw.
var _turns := 0
var _faces_table := false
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
	_faces_table = product in CHAIRS
	_angle = snappedf(_player.global_rotation.y, PI * 0.5)
	_turns = 0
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
	_turns += signi(direction)


func request_confirmation() -> void:
	_confirm = true


func cancel() -> void:
	if is_instance_valid(preview):
		remove_child(preview)
		preview.queue_free()
		preview = null
	item = 0
	valid = false
	reason = REASON_NONE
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
		inside_furnishing_area = false
		_settle(REASON_WALL if _on_wall else REASON_FLOOR)
		return
	var point: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	_wall_mode = _on_wall or (_wall_capable and absf(normal.y) < 0.2)
	var surface_ok := false
	var supported := false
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
		surface_ok = absf(normal.y) < 0.2
		supported = surface_ok and _has_support(-horizontal, active)
	else:
		preview.global_rotation.y = _floor_yaw(point)
		preview.global_position = point + Vector3.UP * CLEARANCE
		surface_ok = normal.y > 0.95
		supported = surface_ok and _has_support(Vector3.DOWN, active)
	inside_furnishing_area = _map.encloses_furniture(preview.global_transform, active)
	# Aiming at the wrong kind of surface (a ceiling, a wall for a chair) says so before
	# the room check, which such a preview also fails.
	if not surface_ok:
		_settle(REASON_WALL if _wall_mode else REASON_FLOOR)
	elif not inside_furnishing_area:
		_settle(REASON_OUTSIDE)
	elif not supported:
		_settle(REASON_WALL if _wall_mode else REASON_FLOOR)
	elif not _is_clear(active):
		_settle(REASON_COLLISION)
	else:
		_settle(REASON_NONE)


## Publishes this frame's verdict and answers a pending confirmation.
func _settle(verdict: StringName) -> void:
	reason = verdict
	valid = verdict == REASON_NONE
	_set_preview_color(GREEN if valid else RED)
	if _confirm:
		if valid:
			confirmed.emit(item, preview.global_transform, _wall_mode)
		else:
			rejected.emit(reason)
	_confirm = false


## The player's view yaw, or for a chair near a table the quarter turn that faces it;
## the player's own quarter turns apply on top of either.
func _floor_yaw(point: Vector3) -> float:
	var base := _angle
	if _faces_table:
		var toward := _nearest_table_direction(point)
		if not toward.is_zero_approx():
			# Chair models face their local +Z (the seat looks out of the backrest's front).
			base = snappedf(atan2(toward.x, toward.z), PI * 0.5)
	return base + PI * 0.5 * _turns


## Flat direction from [param point] to the closest edge of the nearest table on the
## same floor within [constant FACE_TABLE_REACH]; zero when there is none.
func _nearest_table_direction(point: Vector3) -> Vector3:
	var sphere := SphereShape3D.new()
	sphere.radius = FACE_TABLE_SEARCH
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, point)
	query.collision_mask = 1
	var best_gap := FACE_TABLE_REACH
	var best := Vector3.ZERO
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 32):
		var body := hit.collider as Node
		if body == null or StringName(body.get_meta(&"furniture_surface", &"")) not in TABLES:
			continue
		for child: Node in body.get_children():
			var box := child as CollisionShape3D
			if box == null or not box.shape is BoxShape3D:
				continue
			var half: Vector3 = (box.shape as BoxShape3D).size * 0.5
			var local := box.global_transform.affine_inverse() * point
			if absf(local.y + half.y) > FACE_TABLE_FLOOR_TOLERANCE:
				continue
			var edge := box.global_transform * Vector3(
				clampf(local.x, -half.x, half.x), local.y, clampf(local.z, -half.z, half.z))
			var toward := (edge - point).slide(Vector3.UP)
			var gap := toward.length()
			if gap > 0.001 and gap < best_gap:
				best_gap = gap
				best = toward
	return best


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
