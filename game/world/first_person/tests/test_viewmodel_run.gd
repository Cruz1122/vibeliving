extends SceneTree
## First-person run animation: smooth loop seam, no per-frame snap, and a mount
## spring that eases in and out instead of jumping when the run toggles.
## Run: godot --headless --path . -s res://game/world/first_person/tests/test_viewmodel_run.gd

const PREVIEW_PATH := "res://game/world/first_person/preview.tscn"
const MAX_POSITION_STEP := 0.02
const MAX_ROTATION_STEP := 0.05
const MAX_MOUNT_STEP := 0.002
const FRAME := 1.0 / 60.0
## Read-only mirrors of the viewmodel tuning: the test fails if the clip
## generation changes without updating this contract.
const EXPECTED_RUN_LENGTH := 0.58
const EXPECTED_RUN_SEGMENTS := 12

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var demo := (load(PREVIEW_PATH) as PackedScene).instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	var viewmodel := demo.get_node("PlayerCamera/FirstPersonViewmodel")
	var mount := viewmodel.get_node("Display/Viewport/ModelMount") as Node3D
	var animation := (mount.get_child(0) as Node3D).find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := animation.get_animation(&"locomotion/run")
	_check(clip != null, "the hands build a locomotion/run clip")
	if clip == null:
		_finish()
		return
	_check(clip.loop_mode == Animation.LOOP_LINEAR, "the run clip loops linearly")
	_check(is_equal_approx(clip.length, EXPECTED_RUN_LENGTH),
		"the run clip length is %.2f s" % clip.length)
	_check(clip.get_track_count() == 4, "both wrists keep position and rotation tracks")
	var keys := clip.track_get_key_count(0)
	_check(keys == EXPECTED_RUN_SEGMENTS + 1,
		"the run clip has %d smooth keys" % keys)

	var max_position_step := 0.0
	var max_rotation_step := 0.0
	for track in clip.get_track_count():
		var type := clip.track_get_type(track)
		if type == Animation.TYPE_POSITION_3D:
			var seam := clip.position_track_interpolate(track, 0.0).distance_to(
				clip.position_track_interpolate(track, clip.length))
			_check(seam < 0.0001, "position track %d closes at the loop seam (%.6f)" % [track, seam])
			var previous := clip.position_track_interpolate(track, 0.0)
			for sample in range(1, 121):
				var current := clip.position_track_interpolate(track, clip.length * sample / 120.0)
				max_position_step = maxf(max_position_step, previous.distance_to(current))
				previous = current
		elif type == Animation.TYPE_ROTATION_3D:
			var seam := absf(clip.rotation_track_interpolate(track, 0.0).angle_to(
				clip.rotation_track_interpolate(track, clip.length)))
			_check(seam < 0.0001, "rotation track %d closes at the loop seam (%.6f)" % [track, seam])
			var previous := clip.rotation_track_interpolate(track, 0.0)
			for sample in range(1, 121):
				var current := clip.rotation_track_interpolate(track, clip.length * sample / 120.0)
				max_rotation_step = maxf(max_rotation_step, absf(previous.angle_to(current)))
				previous = current
	_check(max_position_step < MAX_POSITION_STEP,
		"no position snap at 120 Hz sampling (max %.5f m)" % max_position_step)
	_check(max_rotation_step < MAX_ROTATION_STEP,
		"no rotation snap at 120 Hz sampling (max %.4f rad)" % max_rotation_step)

	# Drive the run manually so the SceneTree cannot double-advance the blend.
	animation.advance(animation.get_animation(&"equip").length + 0.03)
	await process_frame
	_check(animation.current_animation == &"idle", "the equip pose hands over to idle")
	viewmodel.set_process(false)
	viewmodel.set_running(true)
	var previous := mount.position
	var max_mount_step := 0.0
	for index in 90:
		viewmodel._process(FRAME)
		var current := mount.position
		max_mount_step = maxf(max_mount_step, previous.distance_to(current))
		previous = current
	_check(viewmodel._animation.current_animation == &"locomotion/run",
		"running switches the hands to locomotion/run")
	_check(max_mount_step < MAX_MOUNT_STEP,
		"the run mount eases with no single-frame snap (max %.6f m)" % max_mount_step)
	_check(max_mount_step > 0.0001, "the running mount actually bobs (max %.6f m)" % max_mount_step)
	_check(mount.position.is_finite(), "the run mount stays finite")

	viewmodel.set_running(false)
	for index in 90:
		viewmodel._process(FRAME)
	_check(viewmodel._animation.current_animation == &"idle",
		"stopping returns the hands to idle")
	_check(mount.position.length() < 0.0005,
		"the mount settles back to rest (%.6f m)" % mount.position.length())

	demo.free()
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("[test_viewmodel_run] PASS: run clip seam, smooth sampling and mount spring.")
		quit(0)
		return
	for failure in _failures:
		print("[test_viewmodel_run] FAIL: %s" % failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
