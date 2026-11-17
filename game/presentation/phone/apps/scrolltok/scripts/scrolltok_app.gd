extends Control
## ScrollTok: the distraction feed (GCD). A vertical feed of drawn placeholder clips.
## Stopped: a dimmed clip and a big "Empezar a scrollear" button that asks to start.
## Running (only after the domain calls set_active(true)): clips auto-advance, the
## wheel / arrow keys / drag go to the next one and "Parar" asks to stop.
## No effects here: dopamine and resistance are R2's. The phone forwards the
## signals as scrolltok_start_requested / scrolltok_stop_requested (contract #12).

## The player wants to start scrolling.
signal start_requested()
## The player wants to stop scrolling (button). Leaving the app is handled by the phone.
signal stop_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CYAN := Color(0.247, 0.816, 1.0)
const PINK := Color(1.0, 0.247, 0.51)
## Placeholder clips: caption, author, two gradient colors, glyph, likes.
## Original satirical filler, not final content. # PROVISIONAL (R5: ScrollTok content)
const CLIPS: Array[Dictionary] = [
	{"caption": "POV: le pides a la IA que arregle un bug y crea tres", "author": "@vibecoder_404", "a": Color(1.0, 0.435, 0.682), "b": Color(0.961, 0.635, 0.039), "glyph": &"bug", "likes": "1,2 M"},
	{"caption": "Tutorial: centrar un div (parte 47)", "author": "@css_sufrido", "a": Color(0.184, 0.502, 0.929), "b": Color(0.247, 0.816, 1.0), "glyph": &"div", "likes": "88 k"},
	{"caption": "Mi gato revisa mis pull requests", "author": "@michi_dev", "a": Color(0.635, 0.349, 0.969), "b": Color(1.0, 0.435, 0.682), "glyph": &"cat", "likes": "3,4 M"},
	{"caption": "Un día de vibecoder: 9 h de prompts, 0 líneas", "author": "@prompt_bro", "a": Color(0.298, 0.765, 0.353), "b": Color(0.247, 0.816, 1.0), "glyph": &"laptop", "likes": "420 k"},
	{"caption": "Si tu app no tiene IA, ¿es una app?", "author": "@startup_guru", "a": Color(1.0, 0.776, 0.161), "b": Color(0.941, 0.227, 0.227), "glyph": &"rocket", "likes": "12 k"},
	{"caption": "ASMR: teclado mecánico a las 3 a. m.", "author": "@insomnio_fm", "a": Color(0.24, 0.18, 0.62), "b": Color(0.635, 0.349, 0.969), "glyph": &"keys", "likes": "640 k"},
]

## Seconds each clip plays before the feed moves on by itself. # PROVISIONAL (R5)
@export var clip_seconds: float = 5.0
## Seconds of the slide between clips.
@export var slide_time: float = 0.25
## Turns off the slide and the progress animation.
@export var reduce_motion: bool = false

var _active: bool = false
var _start_pending: bool = false
var _stop_pending: bool = false
var _index: int = 0
var _watched: int = 0
var _clip_time: float = 0.0
var _slide: float = 0.0   # 1 -> 0 while the new clip slides up
var _drag_from: float = -1.0

var _card: Control
var _progress: ProgressBar
var _start: Button
var _stop: Button
var _counter: Label


func _ready() -> void:
	clip_contents = true
	_card = Control.new()
	_card.name = "Card"
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	_progress = ProgressBar.new()
	_progress.name = "ClipProgress"
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_progress.offset_left = 16
	_progress.offset_right = -16
	_progress.offset_top = 10
	_progress.offset_bottom = 16
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.25)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.WHITE
	fill.set_corner_radius_all(3)
	_progress.add_theme_stylebox_override(&"background", bg)
	_progress.add_theme_stylebox_override(&"fill", fill)
	add_child(_progress)
	_counter = Label.new()
	_counter.name = "Counter"
	_counter.theme_type_variation = &"BoldLabel"
	_counter.add_theme_font_size_override(&"font_size", 20)
	_counter.add_theme_constant_override(&"outline_size", 6)
	_counter.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_counter.position = Vector2(18, 26)
	add_child(_counter)
	_stop = _make_button("StopButton", "Parar", Color(0.106, 0.106, 0.141, 0.85), Palette.TEXT)
	_stop.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_stop.offset_left = -128
	_stop.offset_top = 26
	_stop.offset_right = -16
	_stop.offset_bottom = 78
	_stop.pressed.connect(_on_stop_pressed)
	add_child(_stop)
	_start = _make_button("StartButton", "Empezar a scrollear", Palette.BRAND_YELLOW, Palette.OUTLINE)
	_start.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_start.custom_minimum_size = Vector2(320, 76)
	_start.offset_left = -160
	_start.offset_right = 160
	_start.offset_top = -38
	_start.offset_bottom = 38
	_start.pressed.connect(_on_start_pressed)
	add_child(_start)
	_refresh()


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Shows the feed running (true) or stopped (false), as the domain says.
func set_active(active: bool) -> void:
	if active and not _active:
		_clip_time = 0.0
	_active = active
	_start_pending = false
	_stop_pending = false
	if is_node_ready():
		_refresh()


func is_feed_running() -> bool:
	return _active


func get_clip_index() -> int:
	return _index


## Goes to the next clip (only while running).
func next_clip() -> void:
	if not _active:
		return
	_index = (_index + 1) % CLIPS.size()
	_watched += 1
	_clip_time = 0.0
	_slide = 0.0 if reduce_motion else 1.0
	_refresh()


func _process(delta: float) -> void:
	if not _active:
		return
	if _slide > 0.0:
		_slide = maxf(_slide - delta / maxf(slide_time, 0.01), 0.0)
		_card.queue_redraw()
	_clip_time += delta
	if not reduce_motion:
		_progress.value = clampf(_clip_time / maxf(clip_seconds, 0.1), 0.0, 1.0)
	if clip_seconds > 0.0 and _clip_time >= clip_seconds:
		next_clip()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		next_clip()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_from = event.position.y
		elif _drag_from >= 0.0:
			if _drag_from - event.position.y > 60.0:
				next_clip()  # Swipe up.
			_drag_from = -1.0
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if _active and is_visible_in_tree() and event.is_action_pressed(&"ui_down"):
		next_clip()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	if _active or _start_pending:
		return
	_start_pending = true
	_refresh()
	start_requested.emit()


func _on_stop_pressed() -> void:
	if not _active or _stop_pending:
		return
	_stop_pending = true
	_refresh()
	stop_requested.emit()


func _refresh() -> void:
	_start.visible = not _active
	_start.disabled = _start_pending
	_start.text = "Cargando…" if _start_pending else "Empezar a scrollear"
	_stop.visible = _active
	_stop.disabled = _stop_pending
	_progress.visible = _active
	_progress.value = 0.0 if reduce_motion else clampf(_clip_time / maxf(clip_seconds, 0.1), 0.0, 1.0)
	_counter.visible = _active
	_counter.text = "Llevas %d" % _watched if _watched > 0 else "Para ti"
	focus_mode = Control.FOCUS_ALL if _active else Control.FOCUS_NONE
	if not _active and is_visible_in_tree():
		_focus_start.call_deferred()
	_card.queue_redraw()


func _focus_start() -> void:
	if is_instance_valid(_start) and _start.is_visible_in_tree():
		_start.grab_focus()


func _make_button(node_name: String, label: String, bg: Color, fg: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = bg.lightened(0.12) if state == &"hover" else (bg.darkened(0.15) if state == &"pressed" else bg)
		if state == &"disabled":
			box.bg_color.a *= 0.6
		box.set_corner_radius_all(18)
		box.set_border_width_all(4)
		box.border_color = Palette.OUTLINE
		box.content_margin_left = 16
		box.content_margin_right = 16
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(20)
	focus.set_border_width_all(4)
	focus.border_color = Color.WHITE
	focus.expand_margin_left = 4
	focus.expand_margin_right = 4
	focus.expand_margin_top = 4
	focus.expand_margin_bottom = 4
	button.add_theme_stylebox_override(&"focus", focus)
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		button.add_theme_color_override(color_name, fg)
	button.add_theme_font_size_override(&"font_size", 26)
	return button


# --- Clip drawing -------------------------------------------------------------

func _draw_card() -> void:
	var r := Rect2(Vector2.ZERO, _card.size)
	var offset: float = _slide * r.size.y
	if offset > 0.0:
		var previous: int = (_index - 1 + CLIPS.size()) % CLIPS.size()
		_draw_clip(CLIPS[previous], r, offset - r.size.y)
	_draw_clip(CLIPS[_index], r, offset)
	if not _active:
		_card.draw_rect(r, Color(0.05, 0.04, 0.08, 0.55))


func _draw_clip(clip: Dictionary, r: Rect2, dy: float) -> void:
	var top: Color = clip["a"]
	var bottom: Color = clip["b"]
	var pts := PackedVector2Array([Vector2(0, dy), Vector2(r.size.x, dy), Vector2(r.size.x, dy + r.size.y), Vector2(0, dy + r.size.y)])
	_card.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))
	var c := Vector2(r.size.x * 0.5, dy + r.size.y * 0.4)
	var s: float = minf(r.size.x, r.size.y) * 0.5
	_draw_glyph(clip["glyph"], c, s)
	# Side actions (heart and comments), with dark outlines.
	var x: float = r.size.x - 44.0
	var y: float = dy + r.size.y * 0.58
	_heart(Vector2(x, y), 22.0)
	_text(Vector2(x, y + 44), clip["likes"], 18, HORIZONTAL_ALIGNMENT_CENTER)
	_card.draw_circle(Vector2(x, y + 92), 22.0, Palette.OUTLINE)
	_card.draw_circle(Vector2(x, y + 92), 18.0, Color.WHITE)
	for k in 3:
		_card.draw_circle(Vector2(x - 8 + k * 8, y + 92), 3.0, Palette.OUTLINE)
	# Caption.
	var bottom_y: float = dy + r.size.y - 26.0
	_text(Vector2(20, bottom_y - 58), clip["author"], 22, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(Vector2(20, bottom_y - 26), clip["caption"], 20, HORIZONTAL_ALIGNMENT_LEFT, false, r.size.x - 96)


func _text(pos: Vector2, value: String, font_size: int, align: HorizontalAlignment, bold: bool = false, width: float = -1.0) -> void:
	var font: Font = get_theme_font(&"font", &"BoldLabel" if bold else &"Label")
	var w: float = width
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = 120.0
		p.x -= 60.0
	if width > 0.0:
		_card.draw_multiline_string_outline(font, p, value, align, w, font_size, 2, 6, Palette.OUTLINE)
		_card.draw_multiline_string(font, p, value, align, w, font_size, 2, Color.WHITE)
	else:
		_card.draw_string_outline(font, p, value, align, w, font_size, 6, Palette.OUTLINE)
		_card.draw_string(font, p, value, align, w, font_size, Color.WHITE)


func _heart(c: Vector2, s: float) -> void:
	for pass_i in 2:
		var grow: float = 4.0 if pass_i == 0 else 0.0
		var color: Color = Palette.OUTLINE if pass_i == 0 else PINK
		_card.draw_circle(c + Vector2(-s * 0.45, -s * 0.2), s * 0.5 + grow, color)
		_card.draw_circle(c + Vector2(s * 0.45, -s * 0.2), s * 0.5 + grow, color)
		_card.draw_colored_polygon(PackedVector2Array([
			c + Vector2(-s * 0.95 - grow, -s * 0.05), c + Vector2(s * 0.95 + grow, -s * 0.05), c + Vector2(0, s * 0.95 + grow)]), color)


func _outlined_rect(rect: Rect2, fill: Color, outline: float = 6.0) -> void:
	_card.draw_rect(rect.grow(outline), Palette.OUTLINE)
	_card.draw_rect(rect, fill)


func _outlined_circle(c: Vector2, radius: float, fill: Color, outline: float = 6.0) -> void:
	_card.draw_circle(c, radius + outline, Palette.OUTLINE)
	_card.draw_circle(c, radius, fill)


func _draw_glyph(glyph: StringName, c: Vector2, s: float) -> void:
	match glyph:
		&"bug":
			for k in 3:
				var y: float = c.y - s * 0.2 + k * s * 0.2
				_card.draw_line(Vector2(c.x - s * 0.55, y - s * 0.08), Vector2(c.x + s * 0.55, y + s * 0.08), Palette.OUTLINE, 10.0)
			_outlined_circle(c + Vector2(0, s * 0.05), s * 0.36, Palette.STRESS_CRITICAL)
			_outlined_circle(c + Vector2(0, -s * 0.38), s * 0.18, Palette.OUTLINE, 0.0)
			_card.draw_line(c + Vector2(0, -s * 0.25), c + Vector2(0, s * 0.4), Palette.OUTLINE, 6.0)
			_card.draw_circle(c + Vector2(-s * 0.07, -s * 0.42), s * 0.05, Color.WHITE)
			_card.draw_circle(c + Vector2(s * 0.07, -s * 0.42), s * 0.05, Color.WHITE)
		&"div":
			_outlined_rect(Rect2(c - Vector2(s * 0.6, s * 0.45), Vector2(s * 1.2, s * 0.9)), Color(1, 1, 1, 0.92))
			_outlined_rect(Rect2(c + Vector2(-s * 0.05, -s * 0.15), Vector2(s * 0.4, s * 0.3)), Palette.BRAND_YELLOW, 4.0)
			_text(c + Vector2(-s * 0.55, -s * 0.22), "</div>", 26, HORIZONTAL_ALIGNMENT_LEFT, true)
		&"cat":
			for side in [-1.0, 1.0]:
				_card.draw_colored_polygon(PackedVector2Array([c + Vector2(side * s * 0.5, -s * 0.15), c + Vector2(side * s * 0.42, -s * 0.62), c + Vector2(side * s * 0.12, -s * 0.36)]), Palette.OUTLINE)
				_card.draw_colored_polygon(PackedVector2Array([c + Vector2(side * s * 0.42, -s * 0.18), c + Vector2(side * s * 0.38, -s * 0.5), c + Vector2(side * s * 0.18, -s * 0.34)]), Color(0.98, 0.62, 0.3))
			_outlined_circle(c, s * 0.48, Color(0.98, 0.62, 0.3))
			for side in [-1.0, 1.0]:
				_card.draw_circle(c + Vector2(side * s * 0.18, -s * 0.05), s * 0.08, Palette.OUTLINE)
				_card.draw_circle(c + Vector2(side * s * 0.15, -s * 0.08), s * 0.025, Color.WHITE)
			_card.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.06, s * 0.1), c + Vector2(s * 0.06, s * 0.1), c + Vector2(0, s * 0.17)]), PINK)
			# Tiny glasses: the cat is a senior reviewer.
			for side in [-1.0, 1.0]:
				_card.draw_arc(c + Vector2(side * s * 0.18, -s * 0.05), s * 0.14, 0, TAU, 24, Palette.OUTLINE, 4.0)
		&"laptop":
			_outlined_rect(Rect2(c - Vector2(s * 0.5, s * 0.42), Vector2(s, s * 0.62)), Color(0.106, 0.106, 0.141))
			for k in 4:
				_card.draw_rect(Rect2(c + Vector2(-s * 0.4, -s * 0.32 + k * s * 0.12), Vector2(s * (0.3 + 0.12 * (k % 3)), s * 0.05)), [Palette.BUTTON, CYAN, Palette.BRAND_YELLOW, PINK][k])
			_outlined_rect(Rect2(c + Vector2(-s * 0.65, s * 0.24), Vector2(s * 1.3, s * 0.12)), Color(0.79, 0.79, 0.83))
		&"rocket":
			_card.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.16, s * 0.3), c + Vector2(s * 0.16, s * 0.3), c + Vector2(0, s * 0.65)]), Palette.BRAND_YELLOW)
			var body := PackedVector2Array([c + Vector2(0, -s * 0.6), c + Vector2(s * 0.24, -s * 0.2), c + Vector2(s * 0.24, s * 0.32), c + Vector2(-s * 0.24, s * 0.32), c + Vector2(-s * 0.24, -s * 0.2)])
			var outline := PackedVector2Array(body)
			outline.append(body[0])
			_card.draw_colored_polygon(body, Color.WHITE)
			_card.draw_polyline(outline, Palette.OUTLINE, 7.0)
			_outlined_circle(c + Vector2(0, -s * 0.1), s * 0.1, CYAN, 5.0)
			_text(c + Vector2(-s * 0.2, s * 0.22), "IA", 22, HORIZONTAL_ALIGNMENT_LEFT, true)
		&"keys":
			for row in 3:
				for col in 5:
					var key := Rect2(c + Vector2(-s * 0.62 + col * s * 0.25, -s * 0.3 + row * s * 0.25), Vector2(s * 0.2, s * 0.2))
					_outlined_rect(key, Color(0.93, 0.93, 1.0) if (row + col) % 4 else Palette.BRAND_YELLOW, 4.0)
