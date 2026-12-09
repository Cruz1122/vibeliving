extends SceneTree
## Captures the title, pause and options menus at exact
## 1920x1080 and 1280x720 sizes, independent of the desktop window size. Needs a
## real rendering driver (no --headless) because the title has a 3D SubViewport.
## Run:
##   godot --path . -s res://game/presentation/menus/tests/capture_menu_ui.gd \
##     -- --out-dir=/tmp/vibeliving-menu-ui

const TITLE := preload("res://game/presentation/menus/title_menu.tscn")
const PAUSE := preload("res://game/presentation/menus/pause_menu.tscn")
const DEFAULT_OUT := "/tmp/vibeliving-menu-ui"
const InputBindingsStub = preload("res://game/presentation/menus/scripts/input_bindings_stub.gd")

var _out_dir: String = DEFAULT_OUT
var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out-dir="):
			_out_dir = argument.trim_prefix("--out-dir=")
	var error := DirAccess.make_dir_recursive_absolute(_out_dir)
	if error != OK and error != ERR_ALREADY_EXISTS:
		printerr("capture: cannot create %s (error %d)" % [_out_dir, error])
		quit(1)
		return

	var stage: Array = await _stage(1920, 1080)
	var title: Control = TITLE.instantiate()
	stage[1].add_child(title)
	InputBindingsStub.feed(title)  # R1 fills the remap table in the game; do it here too.
	await create_timer(1.2).timeout
	await _snap(stage[0], "01-start-1080.png")

	title.set_save_status(&"READY")
	await _settle(4)
	title.get_node("%ContinueButton").grab_focus()
	await _snap(stage[0], "02-entries-1080.png")

	title.get_node("%OptionsButton").grab_focus()
	await _snap(stage[0], "03-options-entry-1080.png")

	title.get_node("%OptionsButton").pressed.emit()
	await _settle(8)
	await _snap(stage[0], "04-options-screen-1080.png")
	var options: Control = title.get_node("OptionsMenu")
	for page: StringName in [&"sound", &"controls", &"graphics", &"accessibility"]:
		options.open_page(page)
		# The blades slide in one after another; wait for the cascade to settle so the
		# evidence shows the final layout, not a half-faded page.
		await create_timer(0.8).timeout
		await _snap(stage[0], "options-%s-1080.png" % page)
	await _free_stage(stage)

	var pause_stage: Array = await _stage(1920, 1080)
	_add_fake_game(pause_stage[1])
	var pause: Control = PAUSE.instantiate()
	pause_stage[1].add_child(pause)
	InputBindingsStub.feed(pause)
	await _settle(24)
	await _snap(pause_stage[0], "05-pause-1080.png")

	pause.show_options()
	await create_timer(0.6).timeout
	await _snap(pause_stage[0], "06-pause-options-1080.png")
	await _free_stage(pause_stage)

	var small_entries: Array = await _stage(1280, 720)
	var small_title: Control = TITLE.instantiate()
	small_entries[1].add_child(small_title)
	await _settle(30)
	small_title.set_save_status(&"READY")
	await _settle(6)
	small_title.get_node("%OptionsButton").grab_focus()
	await _snap(small_entries[0], "07-entries-720.png")
	await _free_stage(small_entries)

	var small_pause_stage: Array = await _stage(1280, 720)
	_add_fake_game(small_pause_stage[1])
	var small_pause: Control = PAUSE.instantiate()
	small_pause_stage[1].add_child(small_pause)
	await _settle(24)
	await _snap(small_pause_stage[0], "08-pause-720.png")
	await _free_stage(small_pause_stage)

	var small_start: Array = await _stage(1280, 720)
	var start_title: Control = TITLE.instantiate()
	small_start[1].add_child(start_title)
	await create_timer(1.2).timeout
	await _snap(small_start[0], "09-start-720.png")
	await _free_stage(small_start)

	quit(1 if _failed else 0)


## Render at the requested output size with the same logical canvas as the game.
## Both capture sizes match the aspect ratio configured in project.godot.
func _stage(width: int, height: int) -> Array:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(width, height)
	var canvas_size := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")),
	)
	viewport.size_2d_override = canvas_size
	viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var holder := Control.new()
	holder.size = Vector2(canvas_size)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(holder)
	await process_frame
	await process_frame
	return [viewport, holder]


func _free_stage(stage: Array) -> void:
	(stage[0] as Node).queue_free()
	await process_frame
	await process_frame


## Muted blocks behind the pause menu so the blurred backdrop reads as a game.
func _add_fake_game(holder: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.14)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	for i in 4:
		var block := ColorRect.new()
		block.color = Color(0.14 + i * 0.02, 0.17 + i * 0.02, 0.21 + i * 0.02)
		block.position = Vector2(120 + i * 380, 140 + (i % 2) * 220)
		block.size = Vector2(300, 260)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(block)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _snap(viewport: SubViewport, file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var texture := viewport.get_texture()
	if texture == null:
		printerr("capture: no viewport texture")
		_failed = true
		return
	var image := texture.get_image()
	var path := _out_dir.path_join(file_name)
	var error := image.save_png(path)
	if error != OK:
		printerr("capture: cannot save %s (error %d)" % [path, error])
		_failed = true
		return
	print("capture: %s (%dx%d)" % [path, image.get_width(), image.get_height()])
