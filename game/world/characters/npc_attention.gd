extends Node
## Turns the parent from the resting pose toward the player, then back.
##
## The yaw eases in and out. Walking stays frozen until the return finishes.

const TURN_SECONDS := 0.45

var _rest_yaw := 0.0
var _held := false
var _turning := false
var _tween: Tween


func is_holding() -> bool:
	return _held or _turning


func hold_for_conversation(focus: Vector3) -> void:
	var host := get_parent() as Node3D
	if host == null:
		return
	if not _held:
		_rest_yaw = host.rotation.y
	_held = true
	_turning = true
	_play(host, &"Reposo")
	_tween_yaw(host, _yaw_toward(host, focus), false)


func release_conversation() -> void:
	if not _held:
		return
	_held = false
	var host := get_parent() as Node3D
	if host == null:
		_turning = false
		return
	_turning = true
	_tween_yaw(host, _rest_yaw, true)


func _tween_yaw(host: Node3D, target: float, clear_when_done: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var delta := wrapf(target - host.rotation.y, -PI, PI)
	_tween = host.create_tween()
	_tween.tween_property(host, "rotation:y", host.rotation.y + delta, TURN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if clear_when_done:
		_tween.finished.connect(_finish_return, CONNECT_ONE_SHOT)
	else:
		_tween.finished.connect(_finish_face, CONNECT_ONE_SHOT)


func _finish_face() -> void:
	if _held:
		_turning = false


func _finish_return() -> void:
	if not _held:
		_turning = false


func _yaw_toward(host: Node3D, focus: Vector3) -> float:
	var flat := focus - host.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0004:
		return host.rotation.y
	var parent := host.get_parent() as Node3D
	var local_dir := flat if parent == null else parent.global_transform.basis.inverse() * flat
	return atan2(local_dir.x, local_dir.z)


func _play(host: Node, clip: StringName) -> void:
	if host.has_method(&"play_loop"):
		host.call(&"play_loop", clip)
		return
	for child in host.get_children():
		if child.has_method(&"play_loop"):
			child.call(&"play_loop", clip)
			return
