extends SceneTree
## Run FOV: exactly 1.10x the configured FOV after the lerp settles, smooth on
## the first frame, and back to base when the run ends.
## Run: godot --headless --path . -s res://game/app/player/tests/test_run_fov.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"
const VIEWMODEL_PATH := "res://game/world/first_person/viewmodel.tscn"
const BASE_FOV := 80.0
const SETTLE_STEPS := 180

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FpsController
	root.add_child(player)
	await process_frame
	player.set_process(false)

	player.set_field_of_view(BASE_FOV)
	_check(is_equal_approx(player.get_configured_field_of_view(), BASE_FOV),
		"the configured FOV is stored (%.2f)" % player.get_configured_field_of_view())
	_check(is_equal_approx(player.get_field_of_view(), BASE_FOV),
		"a stopped run applies the base FOV at once")

	player.set_run_fov_active(true)
	player._update_fov(1.0 / 60.0)
	var first := player.get_field_of_view()
	_check(first > BASE_FOV and first < BASE_FOV * 1.10,
		"the first run frame lerps, not snaps (%.3f)" % first)
	_check(first < BASE_FOV + 4.0,
		"the first frame moves less than a quarter of the boost (%.3f)" % (first - BASE_FOV))

	for index in SETTLE_STEPS:
		player._update_fov(1.0 / 60.0)
	var run_fov := player.get_field_of_view()
	_check(is_equal_approx(run_fov, BASE_FOV * 1.10),
		"the settled run FOV is 1.10x base (%.6f vs %.6f)" % [run_fov, BASE_FOV * 1.10])
	_check(is_equal_approx(run_fov, player._target_field_of_view()),
		"the run FOV equals the explicit target")

	player.set_run_fov_active(false)
	player._update_fov(1.0 / 60.0)
	var back := player.get_field_of_view()
	_check(back < run_fov and back > BASE_FOV, "the run release lerps back (%.3f)" % back)
	for index in SETTLE_STEPS:
		player._update_fov(1.0 / 60.0)
	_check(is_equal_approx(player.get_field_of_view(), BASE_FOV),
		"the stopped FOV settles exactly on the base")

	# Changing the options while running keeps the 1.10 relation.
	player.set_run_fov_active(true)
	player.set_field_of_view(60.0)
	for index in SETTLE_STEPS:
		player._update_fov(1.0 / 60.0)
	_check(is_equal_approx(player.get_field_of_view(), 60.0 * 1.10),
		"the multiplier follows a new options value (%.3f)" % player.get_field_of_view())

	# The session resets the run state when a menu opens: the options slider must
	# preview the new base FOV immediately, not the old 1.10x value.
	player.set_field_of_view(70.0)
	_check(not is_equal_approx(player.get_field_of_view(), 70.0),
		"a running options change waits for the lerp")
	player.set_run_fov_active(false)
	player.set_field_of_view(70.0)
	_check(is_equal_approx(player.get_field_of_view(), 70.0),
		"a pause reset applies the configured FOV at once (%.2f)" % player.get_field_of_view())

	# The slider is horizontal degrees: the camera keeps the width, so "90" is 90 across.
	_check(player.get_node("Head/Camera3D").keep_aspect == Camera3D.KEEP_WIDTH,
		"the player camera keeps the horizontal FOV")

	# The multiplier is a constant contract, not a magic configurable default.
	_check(is_equal_approx(FpsController.RUN_FOV_MULTIPLIER, 1.10),
		"the run multiplier is 1.10")

	# A viewmodel FOV change reaches the held materials from the cache, not by walking the model.
	var viewmodel := (load(VIEWMODEL_PATH) as PackedScene).instantiate()
	player.get_node("Head/Camera3D").add_child(viewmodel)
	await process_frame
	var walks: int = viewmodel.get_projection_walks()
	var display: Camera3D = viewmodel.get_display_camera()
	for index in 30:
		display.fov = 49.5 + 0.2 * (index + 1)
		await process_frame
	_check(viewmodel.get_projection_walks() == walks,
		"a 30-frame FOV ramp walks the held model's subtree 0 times (%d)" % (viewmodel.get_projection_walks() - walks))
	var cached: Array = viewmodel.get_projected_materials()
	_check(not cached.is_empty(), "the projected materials are cached on equip")
	var in_sync := not cached.is_empty()
	for material: Material in cached:
		var base := material as BaseMaterial3D
		if base != null and not is_equal_approx(base.fov_override, display.fov):
			in_sync = false
	_check(in_sync, "every cached material follows the new FOV (%.1f)" % display.fov)
	viewmodel.free()

	player.free()
	if _failures.is_empty():
		print("[test_run_fov] PASS: run FOV lerps to exactly 1.10x and back.")
		quit(0)
		return
	for failure in _failures:
		print("[test_run_fov] FAIL: %s" % failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
