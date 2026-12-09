extends CharacterBody3D
## Walks from a street point to the meeting door, then waits.

signal reached_door
signal sat_down
## The walk to the chair stopped moving. The listener should offer another route.
signal route_blocked
## The walk out of the building finished. The body is about to free itself.
signal departed

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Interactable := preload("res://game/core/interaction/world_interactable.gd")
const SPEED := 1.25
const ARRIVE := 0.55
## Close enough to the apron that a door frame or a post does not hold them forever.
const CLOSE_ENOUGH := 1.6

var _avatar: Node3D
var _route := PackedVector3Array()
var _cursor := 1
var _reached := false
var _stuck := 0.0
var _announce_arrival := false
var _door: Node
var _doorway := Vector3.ZERO
var _opens_door := false
var _has_seat := false
var _seated := false
var _gave_up_seat := false
var _leaving := false
var _seat := Transform3D.IDENTITY
var _approach := Vector3.ZERO
var _stride := 0.0


func walk_to(
	look: Dictionary,
	route: PackedVector3Array,
	client_id: StringName,
	display_name: String,
	contract_id: StringName,
) -> void:
	collision_layer = 1
	collision_mask = 1
	safe_margin = 0.01
	var shape := CapsuleShape3D.new()
	shape.radius = 0.22
	shape.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.85
	add_child(collision)
	_avatar = Avatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	_avatar.build(Avatar.normalize(look))
	_avatar.play_loop(&"Caminar")
	set_meta(&"character_id", client_id)
	set_meta(&"contract_id", contract_id)
	var talk := Interactable.new() as WorldInteractable
	talk.interactable_id = &"client_visit"
	talk.interaction_kind = &"meeting"
	talk.prompt_text = "Reunirte con %s" % display_name
	talk.set_meta(&"character_id", client_id)
	talk.set_meta(&"contract_id", contract_id)
	var reach := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 0.9
	reach.shape = capsule
	reach.position.y = 1.15
	talk.add_child(reach)
	add_child(talk)
	_route = route
	if _route.is_empty():
		return
	global_position = _route[0]
	_cursor = 1 if _route.size() > 1 else 0
	if _cursor < _route.size():
		_face(_route[_cursor] - global_position)
	_plant()


## Opens the entrance once she is close, so the leaf is aside before she reaches the frame.
func expect_door(door: Node, doorway: Vector3) -> void:
	_door = door
	_doorway = doorway
	_opens_door = door != null


func has_reached() -> bool:
	return _reached


func is_seated() -> bool:
	return _seated


func seat_origin() -> Vector3:
	return _seat.origin


func is_heading_to_seat() -> bool:
	return _has_seat and not _seated


func gave_up_seat() -> bool:
	return _gave_up_seat


func is_leaving() -> bool:
	return _leaving


## Stands up, if seated, and walks [param points]. The body frees itself at the end.
func leave(points: PackedVector3Array) -> void:
	_leaving = true
	_has_seat = false
	_seated = false
	_gave_up_seat = false
	_reached = false
	_stuck = 0.0
	collision_layer = 1
	collision_mask = 1
	_route = PackedVector3Array()
	_route.append(global_position)
	for point: Vector3 in points:
		if not point.is_finite():
			continue
		var flat := point - _route[_route.size() - 1]
		flat.y = 0.0
		if flat.length() < 0.2:
			continue
		_route.append(point)
	_cursor = 1
	if _avatar != null:
		_avatar.play_loop(&"Caminar")
	if _route.size() < 2:
		_finish(global_position)


func approach_point() -> Vector3:
	return _approach


## Leaves the entrance and walks to a chair. [param points] stay off the table.
func continue_to_seat(points: PackedVector3Array, seat: Transform3D) -> void:
	_seat = seat
	_approach = points[points.size() - 1] if not points.is_empty() else seat.origin
	_has_seat = true
	_seated = false
	_gave_up_seat = false
	_reached = false
	_stuck = 0.0
	_route = PackedVector3Array()
	_route.append(global_position)
	_route.append_array(points)
	_cursor = 1
	collision_layer = 1
	collision_mask = 1
	if _avatar != null:
		_avatar.play_loop(&"Caminar")


## Stops looking for the chair and waits where she is.
func abandon_seat() -> void:
	_has_seat = false
	_gave_up_seat = true
	_reached = true
	_stuck = 0.0
	if _avatar != null:
		_avatar.play_loop(&"Reposo")


func get_speed() -> float:
	return SPEED


## Drops the client on the route where a normal walk would be after [param distance]
## metres. Used once, when they first appear, so time spent off-screen is already
## walked. It never runs again while they are on screen.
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
			var travel := minf(left, segment)
			if segment > 0.001:
				global_position = from + flat * (travel / segment)
			else:
				global_position = to
			_cursor = index
			_face(flat)
			if last and left >= segment - ARRIVE:
				_reached = true
				global_position = to
				_cursor = _route.size()
				if _avatar != null:
					_avatar.play_loop(&"Reposo")
				_announce_arrival = true
			_plant()
			return
		left -= segment
		from = to


func announce_if_arrived() -> void:
	if not _announce_arrival:
		return
	_announce_arrival = false
	reached_door.emit()


func remaining_distance() -> float:
	if _reached or _cursor >= _route.size():
		return 0.0
	var total := 0.0
	var from := global_position
	for index in range(_cursor, _route.size()):
		var to := _route[index]
		var flat := to - from
		flat.y = 0.0
		total += flat.length()
		from = to
	return total


func advance(delta: float) -> void:
	if _seated:
		_hold_sit_pose()
		return
	if _opens_door and _door != null and is_instance_valid(_door):
		var gap := _doorway - global_position
		gap.y = 0.0
		if gap.length() <= 4.5:
			_door.call(&"open_for_staff")
	if _reached or _cursor >= _route.size():
		if not _reached and _cursor >= _route.size():
			_finish(_route[_route.size() - 1] if not _route.is_empty() else global_position)
		return
	var target := _route[_cursor]
	var motion := target - global_position
	motion.y = 0.0
	var distance := motion.length()
	if distance <= ARRIVE:
		_cursor += 1
		_stuck = 0.0
		if _cursor >= _route.size():
			_finish(target)
		return
	var step := minf(SPEED * delta, distance)
	var direction := motion / distance
	_face(direction, delta)
	var before := global_position
	var hit := move_and_collide(direction * step)
	if hit != null:
		var normal := hit.get_normal()
		normal.y = 0.0
		if normal.length_squared() > 0.0001:
			var slide := hit.get_remainder().slide(normal.normalized())
			slide.y = 0.0
			move_and_collide(slide)
		_stuck += delta
	elif global_position.distance_squared_to(before) < 0.0004:
		_stuck += delta
		# Step toward the grass, not the curb, so passing someone does not drop her off the andén.
		var away := Vector3(signf(global_position.x), 0.0, 0.0)
		if absf(direction.x) >= absf(direction.z):
			away = Vector3(0.0, 0.0, signf(global_position.z))
		if away.length_squared() < 0.01:
			away = Vector3(-direction.z, 0.0, direction.x)
		if move_and_collide(away * step) != null:
			move_and_collide(-away * step * 0.5)
	elif _leaving:
		var before_gap := target - before
		before_gap.y = 0.0
		var after_gap := target - global_position
		after_gap.y = 0.0
		if before_gap.length() - after_gap.length() < 0.02:
			_stuck += delta
		else:
			_stuck = 0.0
	else:
		_stuck = 0.0
	_plant()
	_stride += step
	if _avatar != null and not _seated:
		_avatar.position.y = sin(_stride * 7.0) * 0.018
	var left_now := target - global_position
	left_now.y = 0.0
	if left_now.length() <= ARRIVE:
		_cursor += 1
		_stuck = 0.0
		if _cursor >= _route.size():
			_finish(target)
		return
	if _leaving and _stuck > 1.6:
		_stuck = 0.0
		_cursor += 1
		if _cursor >= _route.size():
			_finish(global_position)
		return
	if _has_seat and _stuck > 0.7:
		var seat_gap := _seat.origin - global_position
		seat_gap.y = 0.0
		if seat_gap.length() <= 0.9:
			_sit()
			return
		_stuck = 0.0
		route_blocked.emit()
		return
	var goal := _route[_route.size() - 1] - global_position
	goal.y = 0.0
	if not _has_seat and _stuck > 1.0 and goal.length() <= CLOSE_ENOUGH:
		_finish(global_position)


func _physics_process(delta: float) -> void:
	advance(delta)


func _finish(at: Vector3) -> void:
	if _leaving:
		_reached = true
		_leaving = false
		departed.emit()
		queue_free()
		return
	if _has_seat:
		_sit()
		return
	_reached = true
	_face(at - global_position)
	global_position = at
	_plant()
	if _avatar != null:
		_avatar.play_loop(&"Reposo")
	reached_door.emit()


func _sit() -> void:
	_has_seat = false
	_reached = true
	if _nearest_cushion() == null:
		_seated = false
		if _avatar != null:
			_avatar.position.y = 0.0
			_avatar.play_loop(&"Reposo")
		return
	_seated = true
	# Keep the body on the interaction ray. Mask 0 so the chair does not shove them.
	collision_layer = 1
	collision_mask = 0
	var facing := -_seat.basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.0001:
		facing = Vector3.FORWARD
	# The seat point is on the cushion, against the backrest. The mannequin's
	# torso needs to sit forward of that point.
	global_position = _seat.origin + facing.normalized() * 0.22
	# The seat faces the player's camera (-Z). The mannequin's face is +Z, so the
	# same yaw looks into the backrest.
	rotation.y = _seat.basis.get_euler().y + PI
	_play_sit()
	sat_down.emit()


func _play_sit() -> void:
	if _avatar == null:
		return
	var player := _avatar.find_children("*", "AnimationPlayer", true, false)
	if player.is_empty():
		_avatar.play_loop(&"Reposo")
		return
	var animation := player[0] as AnimationPlayer
	if animation == null or not animation.has_animation(&"Sentarse"):
		_avatar.play_loop(&"Reposo")
		return
	var clip := animation.get_animation(&"Sentarse")
	clip.loop_mode = Animation.LOOP_NONE
	if not animation.animation_finished.is_connected(_hold_sit):
		animation.animation_finished.connect(_hold_sit)
	animation.play(&"Sentarse", 0.15)
	if _avatar != null:
		_avatar.position.y = 0.0


func _hold_sit(_clip_name: StringName) -> void:
	_hold_sit_pose()


func _hold_sit_pose() -> void:
	if _avatar == null:
		return
	var player := _avatar.find_children("*", "AnimationPlayer", true, false)
	if player.is_empty():
		return
	var animation := player[0] as AnimationPlayer
	if animation == null or not animation.has_animation(&"Sentarse"):
		return
	if animation.current_animation == &"Sentarse" and not animation.is_playing():
		return
	var clip := animation.get_animation(&"Sentarse")
	if animation.current_animation == &"Sentarse" and animation.is_playing() \
			and animation.current_animation_position < clip.length * 0.9:
		return
	# A non-looping clip finishes inside seek() when the time is near the end.
	clip.loop_mode = Animation.LOOP_LINEAR
	if animation.current_animation != &"Sentarse":
		animation.play(&"Sentarse")
	animation.seek(clip.length * 0.92, true)
	animation.pause()
	animation.advance(0.0)
	_drop_onto_cushion()


func _nearest_cushion() -> MeshInstance3D:
	var best: MeshInstance3D = null
	var best_gap := 1.4
	for node: Node in get_tree().root.find_children("Asiento acolchado", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null:
			continue
		var gap := mesh.global_position.distance_to(_seat.origin)
		if gap < best_gap:
			best = mesh
			best_gap = gap
	return best


func _drop_onto_cushion() -> void:
	var cushion := _nearest_cushion()
	if cushion == null or _avatar == null:
		return
	var skel := _avatar.find_children("*", "Skeleton3D", true, false)
	if skel.is_empty():
		return
	var skeleton := skel[0] as Skeleton3D
	var bone := skeleton.find_bone("pelvis")
	if bone < 0:
		return
	var bounds := cushion.get_aabb()
	var top: Vector3 = cushion.to_global(Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z))
	var hip: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	# The joint sits inside the hips. Matching it to the cloth plants the thighs.
	_avatar.global_position.y += top.y + 0.10 - hip.y


## Keeps her feet on the andén instead of sinking into its collision.
func _plant() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 2.0,
		global_position + Vector3.DOWN * 4.0,
		collision_mask,
	)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var normal := hit.normal as Vector3
	var floor_at := hit.position as Vector3
	var floor_y := floor_at.y
	if normal.y < 0.6 or floor_y < 0.0 or floor_y > 0.6:
		return
	global_position.y = floor_y + 0.02


func _face(direction: Vector3, delta := -1.0) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	var yaw := atan2(direction.x, direction.z)
	rotation.y = yaw if delta < 0.0 else lerp_angle(rotation.y, yaw, minf(1.0, delta * 6.0))
