extends CharacterBody3D
## Walks back and forth on a clear sidewalk, using the same look as the creator.
##
## A lamp post or another solid body stops the capsule, and the person steps
## aside instead of passing through it. Talking freezes the route and turns
## the body toward the player.

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Interactable := preload("res://game/core/interaction/world_interactable.gd")
const Attention := preload("res://game/world/characters/npc_attention.gd")
const SPEED := 1.25
const TURN_PAUSE := 0.55
const CAPSULE_RADIUS := 0.22
const CAPSULE_HEIGHT := 1.7
const ARRIVE := 0.08

var _avatar: Node3D
var _route: PackedVector3Array
var _target := 1
var _turn_left := 0.0


func begin(
	look: Dictionary,
	start: Vector3,
	end: Vector3,
	character_id: StringName = &"",
	display_name: String = "",
) -> void:
	_route = PackedVector3Array([start, end])
	position = start
	rotation.y = _heading(end - start)
	collision_layer = 1
	collision_mask = 1
	safe_margin = 0.01
	var shape := CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = CAPSULE_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = CAPSULE_HEIGHT * 0.5
	add_child(collision)
	_avatar = Avatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	_avatar.build(Avatar.normalize(look))
	_avatar.enable_gaze()
	_avatar.play_loop(&"Caminar")
	if character_id.is_empty():
		return
	set_meta(&"character_id", character_id)
	var talk := Interactable.new() as WorldInteractable
	talk.interactable_id = &"npc_talk"
	talk.interaction_kind = &"dialogue"
	talk.prompt_text = "Hablar con %s" % display_name
	talk.set_meta(&"character_id", character_id)
	add_child(talk)
	var attention := Attention.new()
	attention.name = "Attention"
	add_child(attention)


func hold_for_conversation(focus: Vector3) -> void:
	var attention := get_node_or_null(^"Attention")
	if attention != null:
		attention.call(&"hold_for_conversation", focus)


func release_conversation() -> void:
	var attention := get_node_or_null(^"Attention")
	if attention != null:
		attention.call(&"release_conversation")


func _in_conversation() -> bool:
	var attention := get_node_or_null(^"Attention")
	return attention != null and bool(attention.call(&"is_holding"))


func _physics_process(delta: float) -> void:
	if _route.is_empty() or _in_conversation():
		return
	var destination := _route[_target]
	if _turn_left > 0.0:
		_turn_left -= delta
		rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
		if _turn_left <= 0.0 and _avatar != null:
			_avatar.play_loop(&"Caminar")
		return
	rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
	_step(destination, delta)
	var origin := _route[1 - _target]
	var route := destination - origin
	route.y = 0.0
	var span := route.length()
	var along := 0.0
	if span > 0.001:
		var walked := global_position - origin
		walked.y = 0.0
		along = clampf(walked.dot(route / span) / span, 0.0, 1.0)
	global_position.y = lerpf(origin.y, destination.y, along)
	var remaining := destination - global_position
	remaining.y = 0.0
	if remaining.length() <= ARRIVE:
		_target = 1 - _target
		_turn_left = TURN_PAUSE
		if _avatar != null:
			_avatar.play_loop(&"Reposo")


func _step(destination: Vector3, delta: float) -> void:
	var motion := destination - global_position
	motion.y = 0.0
	var distance := motion.length()
	if distance < 0.001:
		return
	var step := minf(SPEED * delta, distance)
	motion = motion / distance * step
	var hit := move_and_collide(motion)
	if hit != null:
		var normal := hit.get_normal()
		normal.y = 0.0
		var slide := Vector3.ZERO
		if normal.length_squared() > 0.0001:
			slide = hit.get_remainder().slide(normal.normalized())
			slide.y = 0.0
		if slide.length() < step * 0.25:
			var side := Vector3(-motion.z, 0.0, motion.x).normalized() * step
			if move_and_collide(side) != null:
				move_and_collide(-side * 0.5)
		elif slide.length_squared() > 0.000001:
			move_and_collide(slide)


func _heading(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)
