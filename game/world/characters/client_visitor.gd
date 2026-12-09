extends CharacterBody3D
## Walks from a street point to the meeting door, then waits.

signal reached_door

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
	if _opens_door and _door != null and is_instance_valid(_door):
		var gap := _doorway - global_position
		gap.y = 0.0
		if gap.length() <= 2.6:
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
	_face(direction)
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
	else:
		_stuck = 0.0
	_plant()
	var left_now := target - global_position
	left_now.y = 0.0
	if left_now.length() <= ARRIVE:
		_cursor += 1
		_stuck = 0.0
		if _cursor >= _route.size():
			_finish(target)
		return
	var goal := _route[_route.size() - 1] - global_position
	goal.y = 0.0
	if _stuck > 1.0 and goal.length() <= CLOSE_ENOUGH:
		_finish(global_position)


func _physics_process(delta: float) -> void:
	advance(delta)


func _finish(at: Vector3) -> void:
	_reached = true
	_face(at - global_position)
	global_position = at
	_plant()
	if _avatar != null:
		_avatar.play_loop(&"Reposo")
	reached_door.emit()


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


func _face(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	rotation.y = atan2(direction.x, direction.z)
