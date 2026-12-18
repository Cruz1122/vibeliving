extends CharacterBody3D

const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")

signal reached_door
signal sat_down
signal route_blocked
signal exit_blocked
signal departed

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FaceMoodWander := preload("res://game/world/characters/mannequins/face_mood_wander.gd")
const SPEED := 1.25
const ARRIVE := 0.10
const SIT := &"Sentarse"

var _avatar: Node3D
var _animation: AnimationPlayer
var _current_clip: StringName = &""
var _skeleton: Skeleton3D
var _pelvis_bone := -1
var _chair_cushion: MeshInstance3D
var _route := PackedVector3Array()
var _cursor := 0
var _reached := false
var _stuck := 0.0
var _blocked_direction := 0.0
var _door: Node3D
var _doorway: Vector3
var _chair: Node3D
var _seat: Transform3D
var _approach: Vector3
var _inside_steps := PackedVector3Array()
var _interior_exit_count := 0
var _stand_from: Vector3
var _seat_at: Vector3
var _seat_facing: Vector3
var _seat_time := 0.0
var _seat_duration := 0.65
var _sitting := false
var _seated := false
var _standing := false
var _leaving := false
var _gave_up_seat := false


func walk_to(
	look: Dictionary,
	route: PackedVector3Array,
	client_id: StringName,
	contract_id: StringName,
) -> void:
	collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	collision_mask = CollisionLayers.STATIC_WORLD
	safe_margin = 0.008
	var shape := CapsuleShape3D.new()
	shape.radius = 0.20
	shape.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.85
	add_child(collision)
	_avatar = Avatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	_avatar.build(Avatar.normalize(look))
	var moods := FaceMoodWander.new()
	moods.name = "Moods"
	_avatar.add_child(moods)
	_animation = _avatar.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeletons := _avatar.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		_pelvis_bone = _skeleton.find_bone("pelvis")
	_play_loop(&"Caminar")
	set_meta(&"character_id", client_id)
	set_meta(&"contract_id", contract_id)
	var talk := WorldInteractable.new()
	talk.interactable_id = &"client_visit"
	talk.interaction_kind = &"meeting"
	talk.prompt_text = "Va camino a la reunión"
	talk.collision_mask = 0
	talk.monitoring = false
	talk.set_meta(&"character_id", client_id)
	talk.set_meta(&"contract_id", contract_id)
	add_child(talk)
	_route = route
	global_position = route[0]
	_cursor = 1
	_face(route[1] - global_position, 1.0)
	_plant()


## Places the visitor where a normal walk would be after [param distance] metres.
## Used once when the visitor appears after leaving before the player wakes.
func place_along(distance: float) -> void:
	if _reached or _route.size() < 2:
		return
	var left := maxf(distance, 0.0)
	var from := _route[0]
	for index in range(1, _route.size()):
		var to := _route[index]
		var flat := to - from
		flat.y = 0.0
		var segment := flat.length()
		var last := index == _route.size() - 1
		if left < segment or last:
			# Stop short of the last point so the normal walk finishes the route and
			# still emits reached_door or starts sitting.
			var travel := minf(left, maxf(segment - 4.0 * ARRIVE, 0.0)) if last else left
			if segment > 0.001:
				global_position = from + flat * (travel / segment)
			_cursor = index
			_face(flat, 1.0)
			_plant()
			return
		left -= segment
		from = to


func expect_door(door: Node3D, doorway: Vector3) -> void:
	_door = door
	_doorway = doorway


func has_reached() -> bool:
	return _reached


func is_seated() -> bool:
	return _seated


func is_heading_to_seat() -> bool:
	return is_instance_valid(_chair) and not _seated


func reserves(chair: Node3D) -> bool:
	return is_instance_valid(_chair) and _chair == chair


func get_chair() -> Node3D:
	return _chair


func gave_up_seat() -> bool:
	return _gave_up_seat


func is_leaving() -> bool:
	return _leaving


func approach_point() -> Vector3:
	return _approach


func continue_to_seat(points: PackedVector3Array, seat: Transform3D, chair: Node3D) -> void:
	if _inside_steps.is_empty():
		_inside_steps.append(global_position)
	_chair = chair
	_chair_cushion = _chair.find_child("Asiento acolchado*", true, false) as MeshInstance3D if is_instance_valid(_chair) else null
	_seat = seat
	_approach = points[-1]
	_reached = false
	_gave_up_seat = false
	_set_route(points)


func abandon_seat() -> void:
	_chair = null
	_chair_cushion = null
	_gave_up_seat = true
	_reached = true
	# Waiting on foot with no seat: the standing phone pose (as in the ending).
	_play_loop(&"CelularParado" if _animation != null and _animation.has_animation(&"CelularParado") else &"Reposo")


func leave(points: PackedVector3Array) -> void:
	_leaving = true
	_reached = false
	var out := _inside_steps.duplicate()
	out.reverse()
	_interior_exit_count = out.size()
	out.append_array(points)
	_set_route(out)
	if _seated or _sitting:
		_standing = true
		_sitting = false
		_seated = false
		if _animation.has_animation(SIT):
			var clip := _animation.get_animation(SIT)
			_current_clip = SIT
			_animation.play_backwards(SIT)
			_animation.seek(clip.length * _seat_time / _seat_duration, true)
	else:
		_chair = null
		_chair_cushion = null


func exit_anchor() -> Vector3:
	return _inside_steps[0] if not _inside_steps.is_empty() else global_position


func reroute_inside_exit(points: PackedVector3Array) -> void:
	if points.is_empty():
		return
	var out := points.duplicate()
	out.append_array(_route.slice(_interior_exit_count))
	_interior_exit_count = points.size()
	_set_route(out)


func _set_route(points: PackedVector3Array) -> void:
	_route = points
	_cursor = 0
	_stuck = 0.0
	_blocked_direction = 0.0
	if not _seated and not _sitting:
		_play_loop(&"Caminar")


func get_speed() -> float:
	return SPEED


func remaining_distance() -> float:
	var total := 0.0
	var previous := global_position
	for index in range(_cursor, _route.size()):
		total += Vector2(previous.x, previous.z).distance_to(Vector2(_route[index].x, _route[index].z))
		previous = _route[index]
	return total


func advance(delta: float) -> void:
	if _sitting or _standing:
		_update_seat(delta)
		return
	if _seated or _reached:
		return
	if is_instance_valid(_door) and (_doorway - global_position).slide(Vector3.UP).length() < 1.7:
		if not _door.call(&"open_for_staff"):
			_play_loop(&"Reposo")
			return
	while _cursor < _route.size():
		var waypoint := _route[_cursor]
		var motion := (waypoint - global_position).slide(Vector3.UP)
		if motion.length() > ARRIVE:
			_walk(motion, delta)
			return
		if is_heading_to_seat() and not _leaving:
			_inside_steps.append(global_position)
		_cursor += 1
	if _leaving:
		_reached = true
		departed.emit()
		queue_free()
	elif is_heading_to_seat():
		_begin_sit()
	else:
		_reached = true
		_play_loop(&"Reposo")
		reached_door.emit()


func _walk(motion: Vector3, delta: float) -> void:
	var direction := motion.normalized()
	var step := minf(SPEED * delta, motion.length())
	_face(direction, delta)
	var before := global_position
	var hit := move_and_collide(direction * step)
	if hit != null and hit.get_normal().y >= 0.6:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	elif hit != null and _step_up(hit, direction):
		move_and_collide(hit.get_remainder())
	elif hit != null:
		var normal := hit.get_normal().slide(Vector3.UP).normalized()
		var side := normal.cross(Vector3.UP)
		if side.length_squared() > 0.0:
			if _blocked_direction == 0.0:
				_blocked_direction = -1.0 if side.dot(direction) < -0.01 else 1.0
			move_and_collide(side * _blocked_direction * minf(step, hit.get_remainder().length()))
	_plant()
	var progress := motion.length() - (before + motion - global_position).slide(Vector3.UP).length()
	_stuck = 0.0 if progress >= step * 0.4 else _stuck + delta
	if progress >= step * 0.4:
		_blocked_direction = 0.0
	if _stuck > 1.2 and is_heading_to_seat() and not _leaving:
		_stuck = 0.0
		route_blocked.emit()
		return
	if _stuck > 1.2 and _leaving and _cursor < _interior_exit_count:
		_stuck = 0.0
		exit_blocked.emit()
		return
	_play_loop(&"Caminar" if before.distance_squared_to(global_position) > 0.00001 else &"Reposo")


func _step_up(hit: KinematicCollision3D, direction: Vector3) -> bool:
	var edge := hit.get_position() + direction * 0.045
	var probe := Vector3(edge.x, global_position.y + 0.28, edge.z)
	var query := PhysicsRayQueryParameters3D.create(probe, probe - Vector3.UP * 0.28, 1, [get_rid()])
	var floor_at := get_world_3d().direct_space_state.intersect_ray(query)
	if floor_at.is_empty() or Vector3(floor_at.normal).y < 0.6:
		return false
	var rise := Vector3(floor_at.position).y + 0.015 - global_position.y
	var lift := Vector3.UP * rise
	if rise <= 0.01 or test_move(global_transform, lift) \
			or test_move(global_transform.translated(lift), hit.get_remainder()):
		return false
	global_position += lift
	return true


func _physics_process(delta: float) -> void:
	advance(delta)


func _begin_sit() -> void:
	_stand_from = global_position
	_seat_facing = -_seat.basis.z
	_seat_at = _seat.origin + _seat_facing * 0.20
	_seat_at.y = global_position.y
	_sitting = true
	_seat_time = 0.0
	collision_mask = 0
	if _animation.has_animation(SIT):
		var clip := _animation.get_animation(SIT)
		clip.loop_mode = Animation.LOOP_NONE
		_seat_duration = maxf(0.45, clip.length)
		_current_clip = SIT
		_animation.play(SIT, 0.12)


func _update_seat(delta: float) -> void:
	_seat_time = move_toward(_seat_time, 0.0 if _standing else _seat_duration, delta)
	var progress := _seat_time / _seat_duration
	global_position = _stand_from.lerp(_seat_at, smoothstep(0.0, 0.85, progress))
	_face(_seat_facing, delta)
	_anchor_hips(smoothstep(0.25, 0.90, progress))
	if _sitting and _seat_time >= _seat_duration:
		_sitting = false
		_seated = true
		_reached = true
		if _animation.has_animation(SIT):
			_current_clip = SIT
			_animation.play(SIT)
			_animation.seek(_animation.get_animation(SIT).length - 0.01, true)
			_animation.pause()
		_anchor_hips(1.0)
		sat_down.emit()
	elif _standing and _seat_time <= 0.0:
		_standing = false
		_chair = null
		_chair_cushion = null
		collision_mask = CollisionLayers.STATIC_WORLD
		_avatar.position.y = 0.0
		_play_loop(&"Caminar")


func _anchor_hips(weight: float) -> void:
	if not is_instance_valid(_chair) or not _animation.has_animation(SIT):
		return
	if not is_instance_valid(_skeleton) or _pelvis_bone < 0:
		return
	var cushion_height := _seat.origin.y + 0.46
	if is_instance_valid(_chair_cushion):
		var bounds := _chair_cushion.get_aabb()
		cushion_height = _chair_cushion.to_global(
			Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)
		).y
	var hip := _skeleton.to_global(_skeleton.get_bone_global_pose(_pelvis_bone).origin)
	_avatar.position.y = (cushion_height + 0.10 - hip.y + _avatar.position.y) * weight


## Follow ramps and steps without planting on a desk, chair or the floor above.
func _plant() -> void:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.24, global_position - Vector3.UP * 0.35, 1, [get_rid()]
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and Vector3(hit.normal).y >= 0.6:
		global_position.y = Vector3(hit.position).y + 0.015


func _play_loop(clip: StringName) -> void:
	if _current_clip == clip and _animation != null and _animation.current_animation == clip \
			and _animation.is_playing():
		return
	_current_clip = clip
	_avatar.play_loop(clip)


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 7.0))
