extends SceneTree
## An NPC with attention turns its head toward a nearby player, holds at the
## limit when the player is behind, and eases back to neutral out of range.
##
##   godot --headless --path . -s res://game/world/characters/mannequins/tests/test_npc_head_look.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Attention := preload("res://game/world/characters/npc_attention.gd")
const SETTLE := 1.5
const YAW_LIMIT := deg_to_rad(70.0)

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(Avatar.normalize({"sex": "female"}))
	avatar.play_loop(&"Reposo")
	var player := Marker3D.new()
	root.add_child(player)
	var attention := Attention.new()
	attention.look_target = player
	avatar.add_child(attention)
	var skeleton := avatar.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var look := skeleton.get_node_or_null(^"HeadLook") as SkeletonModifier3D
	_check(look != null, "attention adds a head-look modifier to the skeleton")
	if look == null:
		_finish()
		return
	var head := skeleton.find_bone("head")

	player.global_position = Vector3(1.0, 1.5, 2.0)
	await create_timer(SETTLE).timeout
	var angles: Vector2 = attention.head_angles()
	_check(absf(angles.x - atan2(1.0, 2.0)) < 0.06, "within range the head yaws toward the player (%.2f)" % angles.x)
	# Modifier output only exists between the modification pass and the next
	# animation step, so read the posed head right after the pass.
	var posed := []
	look.modification_processed.connect(func() -> void:
		posed.append(skeleton.global_basis * skeleton.get_bone_global_pose(head).basis.z), CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	var facing: Vector3 = posed[0] if not posed.is_empty() else Vector3.ZERO
	_check(facing.x > 0.25, "the posed head bone faces the player's side (%s)" % facing)
	_check(is_zero_approx(avatar.rotation.y), "the body does not turn for a head look")

	player.global_position = Vector3(0.3, 1.5, -2.0)
	await create_timer(SETTLE).timeout
	angles = attention.head_angles()
	_check(absf(angles.x - YAW_LIMIT) < 0.02, "behind the body the head holds at the limit (%.2f)" % angles.x)

	player.global_position = Vector3(0.0, 1.5, 10.0)
	await create_timer(SETTLE * 2.0).timeout
	angles = attention.head_angles()
	_check(angles.is_zero_approx(), "out of range the head returns to neutral (%s)" % angles)
	_finish()


func _finish() -> void:
	if _failures == 0:
		print("PASS test_npc_head_look: look-at in range, clamped behind, neutral out of range.")
		quit(0)
		return
	push_error("FAIL test_npc_head_look: %d checks failed" % _failures)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_npc_head_look: %s" % message)
