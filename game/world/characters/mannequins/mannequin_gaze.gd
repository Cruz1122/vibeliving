extends SkeletonModifier3D
## Turns a mannequin NPC's neck and head toward the player when the player is
## close, then eases back to neutral.
##
## A skeleton modifier runs after the animation, so it layers over any clip, and
## the head stays a skinned mesh (plus the face's BoneAttachment3D), which the
## static mesh batcher never merges.
##
## Past the yaw limit the head holds at the limit, like a person who turns their
## head as far as it goes before turning the body. When the player is almost
## straight behind, the head keeps the side it already chose, so it does not
## swing across.

## Players within this many metres of the head are looked at.
const RADIUS := 3.0
## Head limits relative to the body: about +-70 degrees yaw, +-25 degrees pitch.
const YAW_LIMIT := deg_to_rad(70.0)
const PITCH_LIMIT := deg_to_rad(25.0)
## Raw yaw beyond which the player counts as behind (see the class note).
const BEHIND := deg_to_rad(150.0)
## Exponential approach rate, per second, toward the goal angles.
const TURN_RATE := 5.0
## Share of the turn taken by the neck; the head takes the rest.
const NECK_SHARE := 0.35
## Rough height of the head above the avatar's feet, for the cheap range check.
const HEAD_HEIGHT := 1.5

## What to look at. When null, the current camera of the viewport: the player.
var target: Node3D
## The avatar root. Its +Z is the body's forward and +Y its up.
var body: Node3D

var _head := -1
var _neck := -1
var _yaw := 0.0
var _pitch := 0.0


func setup(avatar: Node3D, skeleton: Skeleton3D) -> bool:
	body = avatar
	_head = skeleton.find_bone("head")
	_neck = skeleton.find_bone("neck")
	return _head >= 0


## Current turn in radians: x = yaw, positive toward the body's +X; y = pitch,
## positive up.
func gaze_angles() -> Vector2:
	return Vector2(_yaw, _pitch)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _head < 0 or not is_instance_valid(body):
		return
	var goal := Vector2.ZERO
	var eye := _target_position()
	var frame := body.global_transform.orthonormalized()
	# Cheap test first: far NPCs that already rest at neutral do no bone work.
	var near := eye.is_finite() \
		and eye.distance_squared_to(frame.origin + frame.basis.y * HEAD_HEIGHT) < RADIUS * RADIUS
	if not near and is_zero_approx(_yaw) and is_zero_approx(_pitch):
		return
	var head_pose := skeleton.get_bone_global_pose(_head)
	if near:
		var head_at := skeleton.global_transform * head_pose.origin
		var local := frame.basis.inverse() * (eye - head_at)
		goal = _goal(local)
	var weight := 1.0 - exp(-TURN_RATE * delta)
	_yaw = lerpf(_yaw, goal.x, weight)
	_pitch = lerpf(_pitch, goal.y, weight)
	if goal.is_zero_approx() and absf(_yaw) < 0.001 and absf(_pitch) < 0.001:
		_yaw = 0.0
		_pitch = 0.0
		return
	_apply(skeleton, frame.basis, head_pose)


func _target_position() -> Vector3:
	var node := target
	if node == null and is_inside_tree():
		node = get_viewport().get_camera_3d()
	return node.global_position if is_instance_valid(node) else Vector3.INF


func _goal(local: Vector3) -> Vector2:
	var raw_yaw := atan2(local.x, local.z)
	if absf(raw_yaw) > BEHIND and not is_zero_approx(_yaw):
		raw_yaw = signf(_yaw) * PI
	var pitch := atan2(local.y, Vector2(local.x, local.z).length())
	return Vector2(clampf(raw_yaw, -YAW_LIMIT, YAW_LIMIT), clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT))


## Rotates the neck by its share and the head by the rest, about the body's up
## and right axes, on top of the animated pose.
func _apply(skeleton: Skeleton3D, body_basis: Basis, head_pose: Transform3D) -> void:
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse() * body_basis
	var turn := Quaternion(to_skeleton * Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
		* to_skeleton.inverse())
	var head_global := head_pose.basis.get_rotation_quaternion()
	var head_parent := skeleton.get_bone_parent(_head)
	var parent_global := skeleton.get_bone_global_pose(head_parent).basis.get_rotation_quaternion() \
		if head_parent >= 0 else Quaternion.IDENTITY
	if _neck >= 0 and head_parent == _neck:
		var neck_parent := skeleton.get_bone_parent(_neck)
		var above := skeleton.get_bone_global_pose(neck_parent).basis.get_rotation_quaternion() \
			if neck_parent >= 0 else Quaternion.IDENTITY
		parent_global = Quaternion.IDENTITY.slerp(turn, NECK_SHARE) * parent_global
		skeleton.set_bone_pose_rotation(_neck, above.inverse() * parent_global)
	skeleton.set_bone_pose_rotation(_head, parent_global.inverse() * turn * head_global)
