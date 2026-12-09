extends Control
## Standalone demo scene for the fifth cartridge ("Infernal Resources").
## Run: godot --path . res://game/presentation/hud/arcade/waste_doom_demo.tscn
## It owns a TV-like SubViewport, the camera, the demo menu/credits overlay and
## keyboard input. The cartridge itself is self-contained and can be embedded by
## the shared WasteStation screen with a tiny adapter.

const DoomGame := preload("res://game/presentation/hud/arcade/waste_doom_game.gd")
const MenuLayer := preload("res://game/presentation/hud/arcade/waste_doom_menu.gd")

var _viewport: SubViewport
var _camera: Camera3D
var _game: Node3D
var _menu: Control
var _debug: Label
var _playing := false
var _stats_timer := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_view()
	_build_overlay()
	_apply_preview()
	grab_focus()


func _process(delta: float) -> void:
	_stats_timer += delta
	if _stats_timer >= 0.4:
		_stats_timer = 0.0
		_update_debug()
	if not _playing:
		return
	var ended: bool = _game.is_game_over() or _game.is_victory()
	var direction := Vector2.ZERO
	if not ended:
		direction = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
		if Input.is_physical_key_pressed(KEY_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_game.shoot()
	_game.step(delta, direction)


## Look follows the mouse with no button held. `_input` runs before the GUI,
## so a click is not required to keep receiving motion.
func _input(event: InputEvent) -> void:
	if not _playing or _game.is_game_over() or _game.is_victory() or _game.is_credits_visible():
		return
	if event is InputEventMouseMotion:
		_game.look(event.relative.x * 0.0026, -event.relative.y * 0.0022)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _playing:
		_menu_input(event)
		return
	var ended: bool = _game.is_game_over() or _game.is_victory() or _game.is_credits_visible()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not ended:
		_game.use()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	match key:
		KEY_ESCAPE:
			_return_to_menu()
		KEY_R:
			_game.show_credits(false)
			_game.restart()
		KEY_SPACE:
			_game.jump()
		KEY_E:
			_game.use()
		KEY_1:
			_game.set_weapon(0)
		KEY_2:
			_game.set_weapon(1)
		KEY_Q:
			_game.cycle_weapon()
		KEY_C:
			if _game.is_victory() or _game.is_game_over():
				_game.show_credits(not _game.is_credits_visible())
		KEY_ENTER, KEY_KP_ENTER:
			if _game.is_victory():
				_game.show_credits(not _game.is_credits_visible())
		_:
			return
	get_viewport().set_input_as_handled()


func _menu_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_C:
		_menu.mode = "menu" if _menu.mode == "credits" else "credits"
		get_viewport().set_input_as_handled()
		return
	if key == KEY_ESCAPE:
		get_tree().quit()
		return
	if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
		if _menu.mode == "credits":
			_menu.mode = "menu"
		else:
			_begin_game()
		get_viewport().set_input_as_handled()


func _begin_game() -> void:
	_game.start(_camera)
	_playing = true
	_menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	grab_focus()


func _return_to_menu() -> void:
	_game.stop()
	_game.show()   # keep the level as the menu diorama; stop() hides it for the shared TV
	_playing = false
	_menu.mode = "menu"
	_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_apply_preview()
	grab_focus()


func _apply_preview() -> void:
	_camera.position = Vector3(-7.1, 2.35, 4.9)
	_camera.look_at(Vector3(-0.8, 1.0, -2.4))
	_camera.fov = 70.0


func _build_view() -> void:
	var container := SubViewportContainer.new()
	container.name = "TV"
	container.stretch = true
	container.stretch_shrink = 1
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.name = "WasteViewport"
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("160d18")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c99578")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("3a1d24")
	env.fog_density = 0.012
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.near = 0.05
	_camera.far = 85.0
	_camera.current = true
	_viewport.add_child(_camera)
	_game = DoomGame.new()
	_game.name = "InfernalResources"
	_viewport.add_child(_game)


func _build_overlay() -> void:
	_menu = MenuLayer.new()
	_menu.name = "Menu"
	_menu.game = _game
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	_debug = Label.new()
	_debug.name = "Bench"
	_debug.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_debug.offset_left = 330.0
	_debug.offset_top = 7.0
	_debug.offset_right = -330.0
	_debug.offset_bottom = 27.0
	_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_debug.add_theme_font_size_override(&"font_size", 12)
	_debug.add_theme_color_override(&"font_color", Color(0.88, 0.82, 0.72, 0.9))
	_debug.add_theme_color_override(&"font_outline_color", Color(0.04, 0.02, 0.05, 0.9))
	_debug.add_theme_constant_override(&"outline_size", 4)
	_debug.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_debug)


func _update_debug() -> void:
	if _debug == null:
		return
	var viewport_size := _viewport.size
	_debug.text = "DRAW %d TV · %dx%d · 60 FPS target" % [
		get_tv_draw_calls(), viewport_size.x, viewport_size.y,
	]


# --- Small public surface for screenshots / smoke tests ----------------------------

func get_game() -> Node3D:
	return _game


func get_camera() -> Camera3D:
	return _camera


func begin_game() -> void:
	_begin_game()


func is_playing() -> bool:
	return _playing


func get_tv_draw_calls() -> int:
	var rid: RID = _viewport.get_viewport_rid()
	var total := 0
	for type in [
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
	]:
		total += int(RenderingServer.viewport_get_render_info(
			rid, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	return total
