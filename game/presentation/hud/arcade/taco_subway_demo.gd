extends Control
## Standalone demo for Taco Express (the self-contained Taco Runner overhaul).
## It owns only presentation: a SubViewport with the 3D runner, a code-drawn
## menu/HUD/credits overlay, keyboard and swipe input, and a capture mode used by
## game/presentation/hud/tests/capture_taco_subway.gd. The shared WasteStation
## screen/catalog are intentionally not touched.

const Runner := preload("res://game/presentation/hud/arcade/taco_subway_runner.gd")
const VIEW_SIZE := Vector2i(1280, 720)

const INK := Color("0e0b17")
const PANEL := Color("151021")
const PANEL_EDGE := Color("3b3157")
const PANEL_SOFT := Color("1d1730")
const TEXT := Color("f5f1ff")
const MUTED := Color("b9b0d0")
const GOLD := Color("ffc629")
const TORTILLA := Color("f2ad53")
const GREEN := Color("4cc35a")
const CYAN := Color("22d3ee")
const RED := Color("f04e6a")
const SHIELD := Color("6fffe0")

var capture_mode: bool = false
var menu_open: bool = true
var credits_open: bool = false

var _runner: Node3D
var _camera: Camera3D
var _viewport: SubViewport
var _overlay: Control
var _font: Font
var _meta: Dictionary = {}
var _autopilot: bool = false
var _autopilot_action: float = 0.0
var _touch_active: bool = false
var _touch_start: Vector2 = Vector2.ZERO
var _hud_redraw: float = 0.0


class Overlay extends Control:
	var demo


	func _draw() -> void:
		if demo != null:
			demo._draw_overlay(self)


func _ready() -> void:
	name = "TacoSubwayDemo"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_font = ThemeDB.fallback_font
	_build_view()
	_meta = _runner.get_menu_data()
	_build_overlay()
	_autopilot = OS.get_cmdline_user_args().has("--autoplay")
	if _autopilot:
		start_game()
	refresh()


func _build_view() -> void:
	var container := SubViewportContainer.new()
	container.name = "View3D"
	container.stretch = true
	container.stretch_shrink = 2
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.name = "TacoViewport"
	_viewport.size = VIEW_SIZE
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6a90b0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d8070")
	env.ambient_light_energy = 0.28
	env.fog_enabled = true
	env.fog_light_color = Color("a89880")
	env.fog_density = 0.012
	env.fog_sky_affect = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	_camera = Camera3D.new()
	_camera.name = "TacoCamera"
	_camera.fov = 62.0
	_camera.near = 0.05
	_camera.far = 140.0
	_camera.current = true
	_viewport.add_child(_camera)
	_runner = Runner.new()
	_runner.name = "TacoRunner"
	_viewport.add_child(_runner)
	_runner.start(_camera)
	_runner.stop()


func _build_overlay() -> void:
	_overlay = Overlay.new()
	_overlay.name = "Overlay"
	_overlay.demo = self
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)


func _process(delta: float) -> void:
	if capture_mode or not is_visible_in_tree():
		return
	if _autopilot and _runner.get_phase() == Runner.PHASE_RUNNING:
		_autopilot_decide(delta)
	_runner.step(delta, Vector2.ZERO)
	_hud_redraw += delta
	if _hud_redraw >= 1.0 / 30.0 or _runner.get_phase() != Runner.PHASE_RUNNING:
		_hud_redraw = 0.0
		_overlay.queue_redraw()


# --- Public demo helpers (capture/test) -------------------------------------------


func set_capture_mode(enabled: bool) -> void:
	capture_mode = enabled
	if enabled:
		_autopilot = false


func advance(seconds: float) -> void:
	var remaining := maxf(seconds, 0.0)
	while remaining > 0.0:
		var dt := minf(1.0 / 60.0, remaining)
		_runner.step(dt, Vector2.ZERO)
		remaining -= dt
	_overlay.queue_redraw()


## Capture/demo helper: runs the same autopilot the benchmark uses, so a long
## staged run keeps moving through traffic without a human at the keys.
func advance_autopilot(seconds: float) -> void:
	var remaining := maxf(seconds, 0.0)
	while remaining > 0.0:
		var dt := minf(1.0 / 60.0, remaining)
		if _runner.get_phase() == Runner.PHASE_RUNNING:
			_autopilot_decide(dt)
		_runner.step(dt, Vector2.ZERO)
		remaining -= dt
	_overlay.queue_redraw()


func start_game() -> void:
	menu_open = false
	credits_open = false
	_runner.start(_camera)
	refresh()


func show_menu() -> void:
	menu_open = true
	credits_open = false
	_runner.stop()
	refresh()


func show_credits() -> void:
	credits_open = true
	refresh()


func close_credits() -> void:
	show_menu()


func refresh() -> void:
	_overlay.queue_redraw()


func get_runner() -> Node3D:
	return _runner


func get_camera() -> Camera3D:
	return _camera


# --- Input ------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if credits_open:
		if _key_pressed(event, KEY_C) or _key_pressed(event, KEY_ESCAPE) or _key_pressed(event, KEY_ENTER):
			get_viewport().set_input_as_handled()
			close_credits()
		return
	if menu_open:
		if _key_pressed(event, KEY_ENTER) or _key_pressed(event, KEY_SPACE) or _key_pressed(event, KEY_KP_ENTER):
			get_viewport().set_input_as_handled()
			start_game()
		elif _key_pressed(event, KEY_C):
			get_viewport().set_input_as_handled()
			show_credits()
		elif _key_pressed(event, KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			get_tree().quit()
		return
	if _runner.is_game_over():
		if _key_pressed(event, KEY_R) or _key_pressed(event, KEY_ENTER) or _key_pressed(event, KEY_SPACE):
			get_viewport().set_input_as_handled()
			_runner.restart()
			refresh()
		elif _key_pressed(event, KEY_C):
			get_viewport().set_input_as_handled()
			show_credits()
		elif _key_pressed(event, KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			show_menu()
		return
	if _key_pressed(event, KEY_A) or _key_pressed(event, KEY_LEFT):
		get_viewport().set_input_as_handled()
		_runner.change_lane(-1)
	elif _key_pressed(event, KEY_D) or _key_pressed(event, KEY_RIGHT):
		get_viewport().set_input_as_handled()
		_runner.change_lane(1)
	elif _key_pressed(event, KEY_SPACE) or _key_pressed(event, KEY_UP) or _key_pressed(event, KEY_W):
		get_viewport().set_input_as_handled()
		_runner.jump()
	elif _key_pressed(event, KEY_S) or _key_pressed(event, KEY_DOWN):
		get_viewport().set_input_as_handled()
		_runner.slide()
	elif _key_pressed(event, KEY_R):
		get_viewport().set_input_as_handled()
		_runner.restart()
	elif _key_pressed(event, KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		show_menu()


func _input(event: InputEvent) -> void:
	if capture_mode or credits_open or menu_open or _runner.is_game_over():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_active = true
			_touch_start = event.position
		elif _touch_active:
			_touch_active = false
			_apply_swipe(event.position - _touch_start)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_active = true
			_touch_start = event.position
		elif _touch_active:
			_touch_active = false
			_apply_swipe(event.position - _touch_start)


func _key_pressed(event: InputEvent, keycode: Key) -> bool:
	if not event is InputEventKey:
		return false
	var key := event as InputEventKey
	return key.pressed and not key.echo and (key.physical_keycode == keycode or key.keycode == keycode)


func _apply_swipe(delta: Vector2) -> void:
	if delta.length() < 45.0:
		if menu_open:
			start_game()
		elif _runner.is_game_over():
			_runner.restart()
			refresh()
		return
	if absf(delta.x) > absf(delta.y):
		_runner.change_lane(1 if delta.x > 0.0 else -1)
	elif delta.y < 0.0:
		_runner.jump()
	else:
		_runner.slide()


func _gui_input(event: InputEvent) -> void:
	if credits_open:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			close_credits()
		return
	if menu_open and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		start_game()
	elif _runner.is_game_over() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_runner.restart()
		refresh()


# --- Autopilot (capture/benchmark keeps the scene alive) ---------------------------


func _autopilot_decide(delta: float) -> void:
	_autopilot_action = maxf(_autopilot_action - delta, 0.0)
	if _autopilot_action > 0.0:
		return
	var lane: int = _runner.get_lane()
	var trigger := maxf(4.8, _runner.get_speed() * 0.3)
	var closest := -1
	var closest_z := -1000.0
	for index in _runner.get_obstacle_count():
		if not _runner.is_obstacle_active(index):
			continue
		var z: float = _runner.get_obstacle_z(index)
		if z <= -trigger or z >= 0.4:
			continue
		if _runner.get_obstacle_lane(index) != lane:
			continue
		if z > closest_z:
			closest_z = z
			closest = index
	if closest < 0:
		return
	match _runner.get_obstacle_kind(closest):
		Runner.KIND_LOW:
			_runner.jump()
			_autopilot_action = 0.25
		Runner.KIND_HIGH:
			_runner.slide()
			_autopilot_action = 0.25
		_:
			_autopilot_change(lane)


func _autopilot_change(lane: int) -> void:
	var first := lane - 1
	var second := lane + 1
	if first < 0:
		first = lane + 1
	if second > 2:
		second = lane - 1
	if _lane_clear(first):
		_runner.change_lane(first - lane)
		_autopilot_action = 0.3
	elif _lane_clear(second):
		_runner.change_lane(second - lane)
		_autopilot_action = 0.3


func _lane_clear(lane: int) -> bool:
	for index in _runner.get_obstacle_count():
		if not _runner.is_obstacle_active(index):
			continue
		if _runner.get_obstacle_lane(index) != lane:
			continue
		var z: float = _runner.get_obstacle_z(index)
		if z > -22.0 and z < 3.0:
			return false
	return true


# --- Code-drawn overlay -----------------------------------------------------------


func _draw_overlay(canvas: CanvasItem) -> void:
	var zoom := minf(canvas.size.x / 1280.0, canvas.size.y / 720.0)
	if zoom <= 0.0:
		return
	canvas.draw_set_transform((canvas.size - Vector2(1280.0, 720.0) * zoom) * 0.5, 0.0, Vector2.ONE * zoom)
	if menu_open:
		_draw_menu(canvas)
	else:
		_draw_hud(canvas)
	if credits_open:
		_draw_credits(canvas)
	_reset_transform(canvas)


func _reset_transform(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_menu(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.02, 0.015, 0.04, 0.24))
	_draw_top_chrome(canvas, "WASTE STATION · CARTUCHO 05")
	canvas.draw_rect(Rect2(48.0, 48.0, 548.0, 640.0), Color(0.045, 0.035, 0.075, 0.92))
	canvas.draw_rect(Rect2(48.0, 48.0, 548.0, 640.0), PANEL_EDGE, false, 2.0)
	canvas.draw_rect(Rect2(96.0, 74.0, 74.0, 4.0), GOLD)
	_text(canvas, Vector2(96.0, 112.0), "VIBELIVING · LÍNEA 3", 20.0, CYAN)
	_draw_taco_icon(canvas, Vector2(158.0, 190.0), 0.9)
	_text_shadow(canvas, Vector2(96.0, 330.0), "TACO", 78.0, TEXT, 440.0)
	_text_shadow(canvas, Vector2(96.0, 402.0), "EXPRESS", 78.0, GOLD, 440.0)
	canvas.draw_rect(Rect2(96.0, 424.0, 84.0, 3.0), GOLD)
	_text(canvas, Vector2(96.0, 466.0), str(_meta["tagline"]), 22.0, MUTED, 470.0)
	_draw_macro_button(canvas, Rect2(96.0, 500.0, 342.0, 62.0), "ENTER · EMPEZAR", GREEN)
	_text(canvas, Vector2(458.0, 541.0), "C · CRÉDITOS", 18.0, MUTED)
	for index in 3:
		var rect := Rect2(96.0 + index * 150.0, 594.0, 138.0, 56.0)
		canvas.draw_rect(rect, PANEL_SOFT)
		canvas.draw_rect(rect, PANEL_EDGE, false, 1.0)
		var keys := ["A / D", "ESPACIO", "S / ↓"]
		var labels := ["CARRIL", "SALTAR", "DESLIZAR"]
		_text(canvas, rect.position + Vector2(12.0, 24.0), keys[index], 17.0, GOLD)
		_text(canvas, rect.position + Vector2(12.0, 45.0), labels[index], 14.0, MUTED)
	_draw_clock(canvas, Vector2(1034.0, 190.0), 66.0)
	_text(canvas, Vector2(934.0, 298.0), "07:58", 46.0, TEXT, 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(canvas, Vector2(934.0, 326.0), "LLEGAS TARDE", 16.0, RED, 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(canvas, Vector2(96.0, 675.0), str(_meta["controls"]) + " · ESC salir", 16.0, MUTED, 500.0)


func _draw_hud(canvas: CanvasItem) -> void:
	_draw_top_chrome(canvas, "TACO EXPRESS · LÍNEA 3")
	canvas.draw_rect(Rect2(40.0, 88.0, 452.0, 92.0), Color(0.045, 0.035, 0.075, 0.84))
	canvas.draw_rect(Rect2(40.0, 88.0, 452.0, 92.0), PANEL_EDGE, false, 1.0)
	_text(canvas, Vector2(60.0, 112.0), "DISTANCIA", 15.0, CYAN)
	_text(canvas, Vector2(60.0, 157.0), "%04d m" % _runner.get_distance_m(), 38.0, TEXT)
	_text(canvas, Vector2(250.0, 112.0), "MONEDAS", 15.0, GOLD)
	_text(canvas, Vector2(250.0, 150.0), "%02d" % _runner.get_coins(), 30.0, TEXT)
	_text(canvas, Vector2(340.0, 112.0), "PUNTOS", 15.0, MUTED)
	_text(canvas, Vector2(340.0, 150.0), "%05d" % _runner.get_score(), 26.0, TEXT)
	canvas.draw_rect(Rect2(846.0, 88.0, 394.0, 92.0), Color(0.045, 0.035, 0.075, 0.84))
	canvas.draw_rect(Rect2(846.0, 88.0, 394.0, 92.0), PANEL_EDGE, false, 1.0)
	_text(canvas, Vector2(866.0, 112.0), "MEJOR", 15.0, MUTED)
	_text(canvas, Vector2(866.0, 144.0), "%05d" % _runner.get_best(), 26.0, TEXT)
	_text(canvas, Vector2(1002.0, 112.0), "VELOCIDAD", 15.0, CYAN)
	var speed_ratio := clampf((_runner.get_speed() - 15.0) / 15.0, 0.0, 1.0)
	canvas.draw_rect(Rect2(1002.0, 126.0, 214.0, 8.0), PANEL_SOFT)
	canvas.draw_rect(Rect2(1002.0, 126.0, 214.0 * speed_ratio, 8.0), CYAN)
	_text(canvas, Vector2(1002.0, 160.0), "%d km/h" % int(_runner.get_speed() * 3.6), 20.0, TEXT)
	if _runner.get_combo() > 1:
		_draw_pill(canvas, Vector2(40.0, 196.0), "x%d COMBO" % _runner.get_combo(), GOLD, INK)
	if _runner.has_shield():
		_draw_pill(canvas, Vector2(40.0, 238.0), "ESCUDO SINDICAL", SHIELD, INK)
	elif _runner.get_near_misses() > 0:
		_text(canvas, Vector2(40.0, 232.0), "ROZONES %d" % _runner.get_near_misses(), 16.0, MUTED)
	var event_text: String = _runner.get_last_event()
	if not event_text.is_empty():
		_text_shadow(canvas, Vector2(438.0, 264.0), event_text, 34.0, GOLD, 404.0, HORIZONTAL_ALIGNMENT_CENTER)
	if _runner.get_phase() == Runner.PHASE_COUNTDOWN:
		_draw_countdown(canvas, ceili(_runner.get_countdown()))
	elif _runner.get_go_timer() > 0.0:
		_text_shadow(canvas, Vector2(438.0, 368.0), "¡YA!", 94.0, GREEN, 404.0, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_controls_strip(canvas)
	if _runner.is_game_over():
		_draw_game_over(canvas)


func _draw_countdown(canvas: CanvasItem, number: int) -> void:
	var center := Vector2(640.0, 214.0)
	canvas.draw_circle(center, 78.0, Color(0.04, 0.03, 0.07, 0.72))
	canvas.draw_arc(center, 78.0, 0.0, TAU, 48, GOLD, 6.0, true)
	canvas.draw_arc(center, 92.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(1.0 - _runner.get_countdown() / 3.0, 0.0, 1.0),
		48, CYAN, 3.0, true)
	_text_shadow(canvas, Vector2(558.0, 250.0), str(number), 108.0, TEXT, 164.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(canvas, Vector2(438.0, 128.0), "ENCUENTRA TU CARRIL", 17.0, MUTED, 404.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_controls_strip(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(0.0, 660.0, 1280.0, 60.0), Color(0.035, 0.026, 0.06, 0.88))
	_text(canvas, Vector2(40.0, 696.0), str(_meta["controls"]) + " · R reiniciar", 19.0, MUTED, 900.0)
	_text(canvas, Vector2(1040.0, 696.0), "A/D · ESPACIO · S", 19.0, GOLD, 200.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_game_over(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.02, 0.01, 0.03, 0.46))
	var panel := Rect2(340.0, 190.0, 600.0, 330.0)
	canvas.draw_rect(panel, Color(0.05, 0.038, 0.075, 0.97))
	canvas.draw_rect(panel, RED, false, 2.0)
	canvas.draw_rect(Rect2(372.0, 214.0, 56.0, 5.0), RED)
	_text(canvas, Vector2(372.0, 270.0), "CHOQUE CON RRHH", 40.0, TEXT)
	_text(canvas, Vector2(372.0, 306.0), str(_runner.result), 21.0, MUTED, 536.0)
	_text(canvas, Vector2(372.0, 362.0), "%d m" % _runner.get_distance_m(), 34.0, GOLD)
	_text(canvas, Vector2(500.0, 362.0), "%d monedas" % _runner.get_coins(), 22.0, MUTED)
	_text(canvas, Vector2(660.0, 362.0), "%d puntos" % _runner.get_score(), 22.0, MUTED)
	_draw_macro_button(canvas, Rect2(372.0, 400.0, 280.0, 56.0), "R · REINTENTAR", GREEN)
	_text(canvas, Vector2(668.0, 436.0), "ESC · MENÚ", 17.0, MUTED)
	_text(canvas, Vector2(786.0, 436.0), "C · CRÉDITOS", 17.0, MUTED)
	_text(canvas, Vector2(372.0, 492.0), "Mejor: %05d" % _runner.get_best(), 17.0, MUTED)


func _draw_credits(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.02, 0.012, 0.035, 0.72))
	var panel := Rect2(190.0, 70.0, 900.0, 580.0)
	canvas.draw_rect(panel, Color(0.045, 0.035, 0.075, 0.98))
	canvas.draw_rect(panel, GOLD, false, 2.0)
	canvas.draw_rect(Rect2(226.0, 96.0, 72.0, 4.0), GOLD)
	_text(canvas, Vector2(226.0, 152.0), "CRÉDITOS", 48.0, TEXT)
	_text(canvas, Vector2(226.0, 184.0), "TACO EXPRESS · CARTUCHO 05", 18.0, CYAN)
	_draw_taco_icon(canvas, Vector2(980.0, 166.0), 0.62)
	var credits: Array = _meta["credits"] as Array
	for index in credits.size():
		var color := TEXT if index == 0 else MUTED
		_text(canvas, Vector2(226.0, 246.0 + index * 42.0), str(credits[index]), 21.0 if index > 0 else 25.0, color, 760.0)
	canvas.draw_rect(Rect2(226.0, 528.0, 760.0, 1.0), PANEL_EDGE)
	_text(canvas, Vector2(226.0, 564.0), "Pulsa C o Esc para volver al menú.", 18.0, MUTED)
	_draw_macro_button(canvas, Rect2(226.0, 586.0, 240.0, 46.0), "C · VOLVER", GREEN)


func _draw_top_chrome(canvas: CanvasItem, label: String) -> void:
	_text(canvas, Vector2(44.0, 40.0), label, 16.0, MUTED)
	canvas.draw_rect(Rect2(0.0, 64.0, 1280.0, 1.0), Color(0.35, 0.28, 0.5, 0.55))
	_text(canvas, Vector2(1120.0, 40.0), "WasteStation", 17.0, TEXT)
	canvas.draw_circle(Vector2(1104.0, 34.0), 5.0, GREEN)


func _draw_macro_button(canvas: CanvasItem, rect: Rect2, label: String, color: Color) -> void:
	canvas.draw_rect(rect, color.darkened(0.12))
	canvas.draw_rect(rect, color.lightened(0.2), false, 2.0)
	_text(canvas, rect.position + Vector2(18.0, rect.size.y * 0.64), label, 22.0, INK, rect.size.x - 36.0)


func _draw_pill(canvas: CanvasItem, position: Vector2, label: String, color: Color, text_color: Color) -> void:
	var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 26.0
	var rect := Rect2(position.x, position.y, width, 34.0)
	canvas.draw_rect(rect, color.darkened(0.22))
	canvas.draw_rect(rect, color, false, 1.0)
	_text(canvas, position + Vector2(13.0, 24.0), label, 18.0, text_color)


func _draw_clock(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_circle(center, radius + 10.0, Color(0.04, 0.03, 0.07, 0.65))
	canvas.draw_arc(center, radius, 0.0, TAU, 48, CYAN, 4.0, true)
	for index in 12:
		var angle := float(index) / 12.0 * TAU
		var inner := center + Vector2(cos(angle), sin(angle)) * (radius - 14.0)
		var outer := center + Vector2(cos(angle), sin(angle)) * radius
		canvas.draw_line(inner, outer, MUTED, 2.0, true)
	var hour_angle := -PI * 0.5 + (7.0 + 58.0 / 60.0) / 12.0 * TAU
	var minute_angle := -PI * 0.5 + 58.0 / 60.0 * TAU
	canvas.draw_line(center, center + Vector2(cos(hour_angle), sin(hour_angle)) * (radius * 0.5), TEXT, 5.0, true)
	canvas.draw_line(center, center + Vector2(cos(minute_angle), sin(minute_angle)) * (radius * 0.72), GOLD, 3.0, true)
	canvas.draw_circle(center, 5.0, TEXT)


func _draw_taco_icon(canvas: CanvasItem, center: Vector2, scale: float) -> void:
	# Speed streaks.
	for index in 3:
		var y := center.y - 22.0 + index * 22.0
		canvas.draw_line(center + Vector2(-148.0, y) * scale, center + Vector2(-104.0, y) * scale,
			Color(0.44, 1.0, 0.88, 0.55), 3.0, true)
	# Filled tortilla U, filling, face and legs.
	var body := PackedVector2Array([
		center + Vector2(-58.0, 42.0) * scale,
		center + Vector2(-62.0, -4.0) * scale,
		center + Vector2(-48.0, -34.0) * scale,
		center + Vector2(-26.0, -50.0) * scale,
		center + Vector2(0.0, -56.0) * scale,
		center + Vector2(26.0, -50.0) * scale,
		center + Vector2(48.0, -34.0) * scale,
		center + Vector2(62.0, -4.0) * scale,
		center + Vector2(58.0, 42.0) * scale,
	])
	canvas.draw_colored_polygon(body, TORTILLA)
	var rim := PackedVector2Array([
		center + Vector2(-58.0, 42.0) * scale,
		center + Vector2(-62.0, -4.0) * scale,
		center + Vector2(-48.0, -34.0) * scale,
		center + Vector2(-26.0, -50.0) * scale,
		center + Vector2(0.0, -56.0) * scale,
		center + Vector2(26.0, -50.0) * scale,
		center + Vector2(48.0, -34.0) * scale,
		center + Vector2(62.0, -4.0) * scale,
		center + Vector2(58.0, 42.0) * scale,
	])
	canvas.draw_polyline(rim, Color("c97a2b"), 5.0 * scale, true)
	canvas.draw_circle(center + Vector2(-22.0, -34.0) * scale, 8.0 * scale, GREEN)
	canvas.draw_circle(center + Vector2(0.0, -40.0) * scale, 7.0 * scale, Color("e0453f"))
	canvas.draw_circle(center + Vector2(22.0, -34.0) * scale, 8.0 * scale, GOLD)
	canvas.draw_circle(center + Vector2(-18.0, 2.0) * scale, 6.5 * scale, INK)
	canvas.draw_circle(center + Vector2(18.0, 2.0) * scale, 6.5 * scale, INK)
	canvas.draw_arc(center + Vector2(0.0, 12.0) * scale, 18.0 * scale, 0.15, PI - 0.15, 16, INK, 3.0 * scale, true)
	canvas.draw_rect(Rect2(center + Vector2(-42.0, 14.0) * scale, Vector2(16.0, 20.0) * scale), Color("f7f2e8"))
	for side in [-1.0, 1.0]:
		canvas.draw_line(center + Vector2(side * 24.0, 42.0) * scale, center + Vector2(side * 34.0, 74.0) * scale,
			Color("272240"), 8.0 * scale, true)
		canvas.draw_line(center + Vector2(side * 34.0, 74.0) * scale, center + Vector2(side * 52.0, 74.0) * scale,
			INK, 7.0 * scale, true)


func _text(canvas: CanvasItem, position: Vector2, text: String, size: float, color: Color,
		width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(_font, position, text, align, width, int(size), color)


func _text_shadow(canvas: CanvasItem, position: Vector2, text: String, size: float, color: Color,
		width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(_font, position + Vector2(3.0, 4.0), text, align, width, int(size), Color(0.02, 0.01, 0.04, 0.75))
	canvas.draw_string(_font, position, text, align, width, int(size), color)
