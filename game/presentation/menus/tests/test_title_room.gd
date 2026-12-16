extends SceneTree
## Headless tests for the 3D room behind the title.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_title_room.gd

const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_camera_not_interpolated()
	if _failures == 0:
		print("test_title_room: all checks passed")
	quit(0 if _failures == 0 else 1)


## The camera drifts every frame in _process: with the project's physics
## interpolation on it would warn "Interpolated Camera3D triggered from outside
## physics process", so the room opts out whatever mounts it.
func _test_camera_not_interpolated() -> void:
	_check(ProjectSettings.get_setting("physics/common/physics_interpolation", false), "the project keeps physics interpolation on (the case this guards)")
	var title: Control = (load(TITLE_PATH) as PackedScene).instantiate()
	root.add_child(title)
	await process_frame
	var room: Node3D = title.get_node("Scene3D/Viewport/TitleRoom")
	var cameras: Array[Node] = room.find_children("*", "Camera3D", true, false)
	_check(cameras.size() == 1, "the room has its camera")
	for camera: Node in cameras:
		_check(not (camera as Camera3D).is_physics_interpolated(), "the room camera is not physics-interpolated")
	title.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
