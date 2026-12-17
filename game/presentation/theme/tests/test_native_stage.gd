extends SceneTree
## A 3D stage is drawn with one pixel per real window pixel at any size (720p, 1080p,
## 1440p, 4K, ultrawide) and still covers its whole area.
## Run: godot --headless --path . -s res://game/presentation/theme/tests/test_native_stage.gd

const NativeStage := preload("res://game/presentation/theme/scripts/native_stage.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160), Vector2i(3440, 1440)]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	# A window of its own: the root one ignores its size in headless runs.
	root.gui_embed_subwindows = true
	var window := Window.new()
	window.content_scale_size = Vector2i(1920, 1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.size = SIZES[0]
	root.add_child(window)
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(screen)
	var stage := NativeStage.new()
	stage.stretch = true
	var viewport := SubViewport.new()
	stage.add_child(viewport)
	screen.add_child(stage)
	for size in SIZES:
		window.size = size
		await process_frame
		await process_frame
		_check((viewport.size - size).length() <= 2.0, "%s window: the stage draws %s" % [size, viewport.size])
		_check((stage.size * stage.scale).is_equal_approx(screen.size), "%s window: the stage covers %s of %s" % [size, stage.size * stage.scale, screen.size])
	window.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_native_stage")
	quit(0)
