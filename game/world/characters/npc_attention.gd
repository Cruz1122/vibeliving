extends Node
## Turns the parent from the resting pose toward the player, then back.
##
## The yaw eases in and out. Walking stays frozen until the return finishes.
## Outside conversations, the head alone follows a player who comes close.

const TURN_SECONDS := 0.45

## What the head looks at. When null, the viewport's current camera: the player.
var look_target: Node3D

var _rest_yaw := 0.0
var _held := false
var _turning := false
var _tween: Tween
var _head_look: HeadLook


func _ready() -> void:
	var host := get_parent() as Node3D
	var skeletons := host.find_children("*", "Skeleton3D", true, false) if host != null else []
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone("head") < 0:
		return
	_head_look = HeadLook.new()
	_head_look.name = "HeadLook"
	_head_look.attention = self
	skeleton.add_child(_head_look)


## Current head turn in radians: x = yaw toward the body's +X, y = pitch up.
func head_angles() -> Vector2:
	return Vector2.ZERO if _head_look == null else Vector2(_head_look.yaw, _head_look.pitch)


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


## Turns the neck and head toward a player within RADIUS, after the animation, so
## it layers over any clip. Past the yaw limit the head holds at the limit; with
## the player almost straight behind it keeps the side it chose, so it does not
## swing across.
class HeadLook extends SkeletonModifier3D:
	const RADIUS := 3.0
	const YAW_LIMIT := deg_to_rad(70.0)
	const PITCH_LIMIT := deg_to_rad(25.0)
	const BEHIND := deg_to_rad(150.0)
	## Exponential approach rate, per second, toward the goal angles.
	const TURN_RATE := 5.0
	## Share of the turn taken by the neck; the head takes the rest.
	const NECK_SHARE := 0.35
	## Rough head height above the host's origin, for the cheap range check.
	const HEAD_HEIGHT := 1.5

	var attention: Node
	var yaw := 0.0
	var pitch := 0.0
	var _head := -1

	func _process_modification_with_delta(delta: float) -> void:
		var skeleton := get_skeleton()
		var body := attention.get_parent() as Node3D if is_instance_valid(attention) else null
		if skeleton == null or body == null:
			return
		var eye := _eye()
		# Cheap test first, before any bone or basis work: far NPCs already at neutral stop here.
		var near := eye.is_finite() \
			and eye.distance_squared_to(body.global_position + Vector3.UP * HEAD_HEIGHT) < RADIUS * RADIUS
		if not near and yaw == 0.0 and pitch == 0.0:
			return
		if _head < 0:
			_head = skeleton.find_bone("head")
		var head := _head
		var frame := body.global_transform.orthonormalized()
		var head_pose := skeleton.get_bone_global_pose(head)
		var goal := Vector2.ZERO
		if near:
			goal = _goal(frame.basis.inverse() * (eye - skeleton.global_transform * head_pose.origin))
		var weight := 1.0 - exp(-TURN_RATE * delta)
		yaw = lerpf(yaw, goal.x, weight)
		pitch = lerpf(pitch, goal.y, weight)
		if goal.is_zero_approx() and absf(yaw) < 0.001 and absf(pitch) < 0.001:
			yaw = 0.0
			pitch = 0.0
			return
		_apply(skeleton, head, frame.basis, head_pose)

	func _eye() -> Vector3:
		var node: Node3D = attention.get("look_target")
		if node == null and is_inside_tree():
			node = get_viewport().get_camera_3d()
		return node.global_position if is_instance_valid(node) else Vector3.INF

	func _goal(local: Vector3) -> Vector2:
		var raw_yaw := atan2(local.x, local.z)
		if absf(raw_yaw) > BEHIND and not is_zero_approx(yaw):
			raw_yaw = signf(yaw) * PI
		var raw_pitch := atan2(local.y, Vector2(local.x, local.z).length())
		return Vector2(clampf(raw_yaw, -YAW_LIMIT, YAW_LIMIT), clampf(raw_pitch, -PITCH_LIMIT, PITCH_LIMIT))

	## Rotates the neck by its share and the head by the rest, about the body's
	## up and right axes, on top of the animated pose.
	func _apply(skeleton: Skeleton3D, head: int, body_basis: Basis, head_pose: Transform3D) -> void:
		var to_skeleton := skeleton.global_basis.orthonormalized().inverse() * body_basis
		var turn := Quaternion(to_skeleton * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
			* to_skeleton.inverse())
		var head_global := head_pose.basis.get_rotation_quaternion()
		var head_parent := skeleton.get_bone_parent(head)
		var parent_global := skeleton.get_bone_global_pose(head_parent).basis.get_rotation_quaternion() \
			if head_parent >= 0 else Quaternion.IDENTITY
		var neck := skeleton.find_bone("neck")
		if neck >= 0 and head_parent == neck:
			var neck_parent := skeleton.get_bone_parent(neck)
			var above := skeleton.get_bone_global_pose(neck_parent).basis.get_rotation_quaternion() \
				if neck_parent >= 0 else Quaternion.IDENTITY
			parent_global = Quaternion.IDENTITY.slerp(turn, NECK_SHARE) * parent_global
			skeleton.set_bone_pose_rotation(neck, above.inverse() * parent_global)
		skeleton.set_bone_pose_rotation(head, parent_global.inverse() * turn * head_global)
