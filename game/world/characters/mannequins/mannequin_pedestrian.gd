extends Node3D
## Walks back and forth on a clear sidewalk, using the same look as the creator.

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const SPEED := 1.25
const TURN_PAUSE := 0.55

var _avatar: Node3D
var _route: PackedVector3Array
var _target := 1
var _turn_left := 0.0


func begin(look: Dictionary, start: Vector3, end: Vector3) -> void:
	_route = PackedVector3Array([start, end])
	position = start
	rotation.y = _heading(end - start)
	_avatar = Avatar.new()
	add_child(_avatar)
	_avatar.build(Avatar.normalize(look))
	_avatar.enable_gaze()
	_avatar.play_loop(&"Caminar")


func _physics_process(delta: float) -> void:
	if _route.is_empty():
		return
	var destination := _route[_target]
	rotation.y = rotate_toward(rotation.y, _heading(destination - position), 6.0 * delta)
	if _turn_left > 0.0:
		_turn_left -= delta
		if _turn_left <= 0.0:
			_avatar.play_loop(&"Caminar")
		return
	position = position.move_toward(destination, SPEED * delta)
	if position.is_equal_approx(destination):
		_target = 1 - _target
		_turn_left = TURN_PAUSE
		_avatar.play_loop(&"Reposo")


func _heading(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)
