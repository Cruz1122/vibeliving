extends SceneTree
## The world camera must keep enough depth precision to avoid z-fighting on the
## street without clipping the playable map.
## Run: godot --headless --path . -s res://game/app/player/tests/test_depth_range.gd

const PLAYER_PATH := "res://game/app/player/fps_controller.tscn"
const MIN_NEAR := 0.08
const MAX_NEAR := 0.2
const MIN_FAR := 100.0
const MAX_FAR := 300.0

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(player)
	await process_frame
	var camera := player.get_node_or_null(^"Head/Camera3D") as Camera3D
	_check(camera != null, "the player has a world Camera3D")
	if camera != null:
		_check(camera.near >= MIN_NEAR - 0.0001 and camera.near <= MAX_NEAR,
			"the near plane stays in %.2f-%.2f m (%.3f)" % [MIN_NEAR, MAX_NEAR, camera.near])
		_check(camera.far >= MIN_FAR and camera.far <= MAX_FAR,
			"the far plane stays in %.0f-%.0f m (%.1f)" % [MIN_FAR, MAX_FAR, camera.far])
		_check(camera.near < camera.far, "the near plane is in front of the far plane")
	player.free()
	if _failures.is_empty():
		print("[test_depth_range] PASS: the world camera keeps a bounded depth range.")
		quit(0)
		return
	for failure in _failures:
		print("[test_depth_range] FAIL: %s" % failure)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
