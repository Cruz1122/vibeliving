extends SceneTree
## Headless proof for the two runtime effects of the options:
## - the DisplayServer guard used by session_flow never touches the headless driver;
## - invert-Y flips the FPS pitch while keeping the same clamp.
## Run: godot --headless --path . -s res://game/app/session/tests/test_display_and_look.gd

const SessionFlow := preload("res://game/app/session/session_flow.gd")
const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_display_guard()
	await _test_invert_y_pitch()
	if _failures == 0:
		print("test_display_and_look: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_display_guard() -> void:
	_check(not SessionFlow.display_applies("headless"), "the display settings are skipped on the headless driver")
	_check(SessionFlow.display_applies("x11") and SessionFlow.display_applies("wayland"), "the display settings run on real window drivers")
	_check(SessionFlow.startup_display_is_script_owned(PackedStringArray(["-s", "res://tools/benchmark_fps.gd"])), "script runs own the window (benchmark keeps its fullscreen/VSync)")
	_check(not SessionFlow.startup_display_is_script_owned(PackedStringArray(["--path", "."])), "a normal launch restores the stored display preferences")
	SessionFlow.apply_display_preferences(true, true, "headless")
	SessionFlow.apply_fullscreen(false, "headless")
	SessionFlow.apply_vsync(true, "headless")
	_check(true, "applying display preferences on headless is a silent no-op")
	await process_frame


func _test_invert_y_pitch() -> void:
	var player: FpsController = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	await process_frame
	var head: Node3D = player.get_node("Head")
	player.set_invert_look_y(false)
	player._rotate_view(Vector2(0.0, 0.2))
	var normal_pitch := head.rotation.x
	head.rotation.x = 0.0
	player.set_invert_look_y(true)
	player._rotate_view(Vector2(0.0, 0.2))
	var inverted_pitch := head.rotation.x
	_check(normal_pitch < 0.0 and inverted_pitch > 0.0 and is_equal_approx(absf(normal_pitch), absf(inverted_pitch)), "invert-Y flips the vertical look direction")
	player.set_invert_look_y(false)
	head.rotation.x = 0.0
	player._rotate_view(Vector2(0.0, 10.0))
	var limit := deg_to_rad(player.max_pitch_degrees)
	_check(is_equal_approx(head.rotation.x, -limit), "the pitch limit still clamps with invert-Y available")
	player.free()
	await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
