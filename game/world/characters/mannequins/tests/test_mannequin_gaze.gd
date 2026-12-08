extends SceneTree
## NPC mannequins turn their head toward a nearby player, hold at the neck
## limit when the player is behind, and ease back to neutral out of range.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_gaze.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Gaze := preload("res://game/world/characters/mannequins/mannequin_gaze.gd")
const SETTLE := 1.5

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
	var gaze := avatar.enable_gaze(player)
	_check(gaze != null, "the mannequin gets a gaze modifier")
	if gaze == null:
		_finish()
		return
	var skeleton := gaze.get_skeleton()
	var head := skeleton.find_bone("head")

	player.global_position = Vector3(1.0, 1.5, 2.0)
	await create_timer(SETTLE).timeout
	var angles: Vector2 = gaze.gaze_angles()
	_check(absf(angles.x - atan2(1.0, 2.0)) < 0.06, "within range the head yaws toward the player (%.2f)" % angles.x)
	# Modifier output only exists between the modification pass and the next
	# animation step, so read the posed head right after the pass.
	var posed := []
	gaze.modification_processed.connect(func() -> void:
		posed.append(skeleton.global_basis * skeleton.get_bone_global_pose(head).basis.z), CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	var facing: Vector3 = posed[0] if not posed.is_empty() else Vector3.ZERO
	_check(facing.x > 0.25, "the posed head bone itself faces the player's side (%s)" % facing)

	player.global_position = Vector3(0.3, 1.5, -2.0)
	await create_timer(SETTLE).timeout
	angles = gaze.gaze_angles()
	_check(absf(angles.x - Gaze.YAW_LIMIT) < 0.02, "behind the body the head holds at the limit (%.2f)" % angles.x)

	player.global_position = Vector3(0.0, 4.0, 1.0)
	await create_timer(SETTLE).timeout
	angles = gaze.gaze_angles()
	_check(absf(angles.y - Gaze.PITCH_LIMIT) < 0.02, "pitch stops at the limit (%.2f)" % angles.y)

	player.global_position = Vector3(0.0, 1.5, 10.0)
	await create_timer(SETTLE * 2.0).timeout
	angles = gaze.gaze_angles()
	_check(angles.is_zero_approx(), "out of range the head returns to neutral (%s)" % angles)
	_finish()


func _finish() -> void:
	if _failures == 0:
		print("PASS test_mannequin_gaze: look-at in range, clamped behind, neutral out of range.")
		quit(0)
		return
	push_error("FAIL test_mannequin_gaze: %d checks failed" % _failures)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_mannequin_gaze: %s" % message)
