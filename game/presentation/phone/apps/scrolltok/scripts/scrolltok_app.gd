extends Control
## ScrollTok: the distraction feed (GCD). A vertical feed of local clips: small animated
## low-poly 3D scenes rendered pixelated on purpose (scrolltok_clip_view.gd, #188), under
## the feed's own overlay (tabs, side column, caption). The feed goes through every clip
## in a shuffled order and never shows the same clip twice in a row.
## Stopped: a dimmed clip and a big "Empezar a scrollear" button that asks to start.
## Running (only after the domain calls set_active(true)): clips auto-advance, the
## wheel / arrow keys / drag go to the next one. There is no stop button: leaving
## the app (Atrás / Inicio / Cerrar) is what stops it, handled by the phone.
## No effects here: dopamine and resistance are R2's. The phone forwards the
## signals as scrolltok_start_requested / scrolltok_stop_requested (contract #12).

## The player wants to start scrolling.
signal start_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const ClipView = preload("res://game/presentation/phone/apps/scrolltok/scripts/scrolltok_clip_view.gd")
const PINK := Color(1.0, 0.247, 0.51)
## The local clips: caption, author, two gradient colors, the 3D scene id ("glyph", see
## scrolltok_clip_view.gd) and the counters of the side column (likes, comments, saves,
## shares), already formatted.
## Original satirical filler, not final content. # PROVISIONAL (R5: ScrollTok content)
const CLIPS: Array[Dictionary] = [
	{"caption": "POV: le pides a la IA que arregle un bug y crea tres", "author": "@vibecoder_404", "a": Color(1.0, 0.435, 0.682), "b": Color(0.961, 0.635, 0.039), "glyph": &"bug", "likes": "1,2 M", "comments": "8.431", "saves": "96 k", "shares": "41 k"},
	{"caption": "Tutorial: centrar un div (parte 47)", "author": "@css_sufrido", "a": Color(0.184, 0.502, 0.929), "b": Color(0.247, 0.816, 1.0), "glyph": &"div", "likes": "88 k", "comments": "2.107", "saves": "31 k", "shares": "5.290"},
	{"caption": "Mi gato revisa mis pull requests", "author": "@michi_dev", "a": Color(0.635, 0.349, 0.969), "b": Color(1.0, 0.435, 0.682), "glyph": &"cat", "likes": "3,4 M", "comments": "27 k", "saves": "210 k", "shares": "118 k"},
	{"caption": "Un día de vibecoder: 9 h de prompts, 0 líneas", "author": "@prompt_bro", "a": Color(0.298, 0.765, 0.353), "b": Color(0.247, 0.816, 1.0), "glyph": &"laptop", "likes": "420 k", "comments": "5.966", "saves": "44 k", "shares": "19 k"},
	{"caption": "Si tu app no tiene IA, ¿es una app?", "author": "@startup_guru", "a": Color(1.0, 0.776, 0.161), "b": Color(0.941, 0.227, 0.227), "glyph": &"rocket", "likes": "12 k", "comments": "3.012", "saves": "870", "shares": "1.404"},
	{"caption": "ASMR: teclado mecánico a las 3 a. m.", "author": "@insomnio_fm", "a": Color(0.24, 0.18, 0.62), "b": Color(0.635, 0.349, 0.969), "glyph": &"keys", "likes": "640 k", "comments": "4.388", "saves": "152 k", "shares": "23 k"},
]
## Order of the counters in the side column, top to bottom (under the avatar).
const SIDE_ACTIONS: Array[StringName] = [&"likes", &"comments", &"saves", &"shares"]

## Seconds each clip plays before the feed moves on by itself. # PROVISIONAL (R5)
@export var clip_seconds: float = 5.0
## Seconds of the slide between clips.
@export var slide_time: float = 0.25
## Turns off the slide, the progress animation and the clip animation.
@export var reduce_motion: bool = false
## Seed of the shuffled clip order; 0 = a new order every session. # PROVISIONAL (R5)
@export var shuffle_seed: int = 0

var _active: bool = false
var _start_pending: bool = false
var _index: int = 0
var _clip_time: float = 0.0
var _slide: float = 0.0   # 1 -> 0 while the new clip slides up
var _drag_from: float = -1.0
var _disc_angle: float = 0.0   # the music disc spins while the feed runs

var _order: Array[int] = []   # clips still to show in this round of the shuffle
var _rng := RandomNumberGenerator.new()
var _backdrop: ColorRect
var _clips: ClipView
var _card: Control
var _progress: ProgressBar
var _start: Button


func _ready() -> void:
	clip_contents = true
	if shuffle_seed != 0:
		_rng.seed = shuffle_seed
	else:
		_rng.randomize()
	# Behind the clip: the previous clip's color while the new one slides up.
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_clips = ClipView.new()
	_clips.name = "Clip3D"
	_clips.reduce_motion = reduce_motion
	_clips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clips)
	_show_clip()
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
	# Thin bar on the bottom edge, as in the real feed.
	_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_progress.offset_left = 0
	_progress.offset_right = 0
	_progress.offset_top = -4
	_progress.offset_bottom = 0
	_progress.custom_minimum_size = Vector2(0, 4)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.25)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.WHITE
	_progress.add_theme_stylebox_override(&"background", bg)
	_progress.add_theme_stylebox_override(&"fill", fill)
	add_child(_progress)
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
	if is_node_ready():
		_refresh()


func is_feed_running() -> bool:
	return _active


func get_clip_index() -> int:
	return _index


## Scene id of the current clip (`&"bug"`, `&"div"`, ...).
func get_clip_id() -> StringName:
	return CLIPS[_index]["glyph"]


func get_clip_count() -> int:
	return CLIPS.size()


## Counters shown in the side column for the current clip (display text only).
func get_clip_counters() -> Dictionary:
	var counters: Dictionary = {}
	for key in SIDE_ACTIONS:
		counters[key] = CLIPS[_index][key]
	return counters


## Goes to the next clip (only while running).
func next_clip() -> void:
	if not _active:
		return
	_backdrop.color = CLIPS[_index]["b"]
	_index = _next_index()
	_clip_time = 0.0
	_slide = 0.0 if reduce_motion else 1.0
	_show_clip()
	_refresh()


## Shuffle bag: every clip once per round, in a random order, and the first of a new
## round is never the clip just shown.
func _next_index() -> int:
	if _order.is_empty():
		for k in CLIPS.size():
			if k != _index:
				_order.append(k)
		_shuffle(_order)
		_order.append(_index)   # the current clip comes back last, never right away
		if _order.size() > 2:
			# Move the current clip to a random place that is not the first one.
			var spot: int = _rng.randi_range(1, _order.size() - 1)
			_order.insert(spot, _order.pop_back())
	return _order.pop_front()


func _shuffle(values: Array[int]) -> void:
	for k in range(values.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, k)
		var swap: int = values[k]
		values[k] = values[j]
		values[j] = swap


func _show_clip() -> void:
	var clip: Dictionary = CLIPS[_index]
	_clips.show_clip(clip["glyph"], clip["a"], clip["b"])


func _process(delta: float) -> void:
	if not _active:
		return
	if _slide > 0.0:
		_slide = maxf(_slide - delta / maxf(slide_time, 0.01), 0.0)
		_place_clip()
		_card.queue_redraw()
	if not reduce_motion:
		_disc_angle = fmod(_disc_angle + delta * TAU / 4.0, TAU)   # one turn every 4 s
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


func _place_clip() -> void:
	var offset: float = _slide * size.y
	_clips.offset_top = offset
	_clips.offset_bottom = offset


func _refresh() -> void:
	_clips.set_playing(_active)
	_place_clip()
	_start.visible = not _active
	_start.disabled = _start_pending
	_start.text = "Cargando…" if _start_pending else "Empezar a scrollear"
	_progress.visible = _active
	_progress.value = 0.0 if reduce_motion else clampf(_clip_time / maxf(clip_seconds, 0.1), 0.0, 1.0)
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
	_draw_tabs(r)
	if not _active:
		_card.draw_rect(r, Color(0.05, 0.04, 0.08, 0.55))


## "Siguiendo | Para ti" at the top, fixed while the clips slide under it.
func _draw_tabs(r: Rect2) -> void:
	var font_size := 20
	var regular: Font = get_theme_font(&"font", &"Label")
	var bold: Font = get_theme_font(&"font", &"BoldLabel")
	var w_follow: float = regular.get_string_size("Siguiendo", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var w_for_you: float = bold.get_string_size("Para ti", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gap := 18.0
	var x0: float = (r.size.x - (w_follow + gap + w_for_you)) * 0.5
	var baseline := 46.0
	_text(Vector2(x0, baseline), "Siguiendo", font_size, HORIZONTAL_ALIGNMENT_LEFT, false, -1.0, Color(0.84, 0.82, 0.88), 4)
	var x1: float = x0 + w_follow + gap
	_text(Vector2(x1, baseline), "Para ti", font_size, HORIZONTAL_ALIGNMENT_LEFT, true, -1.0, Color.WHITE, 4)
	var underline := Rect2(Vector2(x1 + w_for_you * 0.5 - 14.0, baseline + 8.0), Vector2(28, 4))
	_card.draw_rect(underline.grow(2.0), Palette.OUTLINE)
	_card.draw_rect(underline, Color.WHITE)


func _draw_clip(clip: Dictionary, r: Rect2, dy: float) -> void:
	# The picture itself is the 3D clip under this overlay (Clip3D).
	# Side column, anchored to the bottom like the real feed: avatar, like, comments,
	# save, share and the spinning sound disc. Icons are white with dark outlines.
	var x: float = r.size.x - 38.0
	var disc_y: float = dy + r.size.y - 50.0
	var step := 78.0
	_draw_disc(Vector2(x, disc_y), clip)
	for k in SIDE_ACTIONS.size():
		var key: StringName = SIDE_ACTIONS[SIDE_ACTIONS.size() - 1 - k]   # bottom-up
		var icon := Vector2(x, disc_y - step * (k + 1) - 8.0)
		match key:
			&"likes":
				_heart(icon + Vector2(0, -2), 20.0, Color.WHITE)
			&"comments":
				_comment_icon(icon, 17.0)
			&"saves":
				_bookmark_icon(icon, 16.0)
			&"shares":
				_share_icon(icon, 18.0)
		_text(icon + Vector2(0, 44), clip[key], 16, HORIZONTAL_ALIGNMENT_CENTER, true, -1.0, Color.WHITE, 4)
	_draw_avatar(Vector2(x, disc_y - step * (SIDE_ACTIONS.size() + 1) - 18.0), clip)
	# Author, caption and the sound line, bottom left.
	var bottom_y: float = dy + r.size.y
	var text_width: float = r.size.x - 104.0
	_text(Vector2(16, bottom_y - 112), clip["author"], 22, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(Vector2(16, bottom_y - 80), clip["caption"], 19, HORIZONTAL_ALIGNMENT_LEFT, false, text_width)
	_note_icon(Vector2(24, bottom_y - 28), 9.0)
	_text(Vector2(38, bottom_y - 22), "sonido original · %s" % clip["author"], 17, HORIZONTAL_ALIGNMENT_LEFT, false, -1.0, Color.WHITE, 4)


func _draw_avatar(c: Vector2, clip: Dictionary) -> void:
	var radius := 24.0
	_card.draw_circle(c, radius + 6.0, Palette.OUTLINE)
	_card.draw_circle(c, radius + 3.0, Color.WHITE)
	_card.draw_circle(c, radius, (clip["a"] as Color).darkened(0.15))
	var author: String = clip["author"]
	var initial: String = author.substr(1, 1).to_upper()
	_text(c + Vector2(0, 9), initial, 26, HORIZONTAL_ALIGNMENT_CENTER, true, -1.0, Color.WHITE, 4)
	# Red "+" badge (follow) on the lower edge.
	var b := c + Vector2(0, radius + 2.0)
	_card.draw_circle(b, 12.0, Palette.OUTLINE)
	_card.draw_circle(b, 9.5, PINK)
	_card.draw_rect(Rect2(b - Vector2(5, 1.5), Vector2(10, 3)), Color.WHITE)
	_card.draw_rect(Rect2(b - Vector2(1.5, 5), Vector2(3, 10)), Color.WHITE)


func _comment_icon(c: Vector2, s: float) -> void:
	var bubble := PackedVector2Array()
	for k in 28:
		var a: float = TAU * k / 28.0
		bubble.append(c + Vector2(cos(a) * s * 1.1, sin(a) * s * 0.95))
	var tail := PackedVector2Array([c + Vector2(-s * 0.7, s * 0.45), c + Vector2(-s * 0.1, s * 0.85), c + Vector2(-s * 0.95, s * 1.25)])
	var merged: Array[PackedVector2Array] = Geometry2D.merge_polygons(bubble, tail)
	_outlined_polygon(merged[0] if merged.size() > 0 else bubble, Color.WHITE)
	for k in 3:
		_card.draw_circle(c + Vector2((k - 1) * s * 0.5, 0), s * 0.15, Palette.OUTLINE)


func _bookmark_icon(c: Vector2, s: float) -> void:
	_outlined_polygon(PackedVector2Array([
		c + Vector2(-s * 0.7, -s), c + Vector2(s * 0.7, -s), c + Vector2(s * 0.7, s),
		c + Vector2(0, s * 0.45), c + Vector2(-s * 0.7, s)]), Color.WHITE)


func _share_icon(c: Vector2, s: float) -> void:
	# Curved arrow pointing right (head on the right, tail curling down-left).
	_outlined_polygon(PackedVector2Array([
		c + Vector2(s, -s * 0.15), c + Vector2(s * 0.1, s * 0.5), c + Vector2(s * 0.1, s * 0.14),
		c + Vector2(-s * 0.35, s * 0.2), c + Vector2(-s * 0.9, s * 0.7), c + Vector2(-s * 0.75, s * 0.02),
		c + Vector2(-s * 0.35, -s * 0.36), c + Vector2(s * 0.1, -s * 0.42), c + Vector2(s * 0.1, -s * 0.8)]), Color.WHITE)


func _note_icon(c: Vector2, s: float) -> void:
	for pass_i in 2:
		var grow: float = 2.5 if pass_i == 0 else 0.0
		var color: Color = Palette.OUTLINE if pass_i == 0 else Color.WHITE
		_card.draw_circle(c + Vector2(-s * 0.35, s * 0.55), s * 0.42 + grow, color)
		_card.draw_rect(Rect2(c + Vector2(-grow, -s * 0.9 - grow), Vector2(s * 0.22 + grow * 2.0, s * 1.5 + grow * 2.0)), color)
		_card.draw_rect(Rect2(c + Vector2(-grow, -s * 0.9 - grow), Vector2(s * 0.75 + grow * 2.0, s * 0.3 + grow * 2.0)), color)


## The sound disc, spinning while the feed runs.
func _draw_disc(c: Vector2, clip: Dictionary) -> void:
	_card.draw_circle(c, 24.0, Palette.OUTLINE)
	_card.draw_circle(c, 21.0, Color(0.13, 0.13, 0.16))
	for radius in [17.0, 13.0]:
		_card.draw_arc(c, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 1.5, true)
	_card.draw_arc(c, 17.0, _disc_angle, _disc_angle + 1.1, 12, Color(1, 1, 1, 0.45), 3.0, true)
	_card.draw_circle(c, 8.0, clip["a"])
	_card.draw_circle(c, 2.5, Palette.OUTLINE)


func _outlined_polygon(points: PackedVector2Array, fill: Color, outline: float = 4.0) -> void:
	for grown in Geometry2D.offset_polygon(points, outline, Geometry2D.JOIN_ROUND):
		_card.draw_colored_polygon(grown, Palette.OUTLINE)
	_card.draw_colored_polygon(points, fill)


func _text(pos: Vector2, value: String, font_size: int, align: HorizontalAlignment, bold: bool = false, width: float = -1.0, color: Color = Color.WHITE, outline: int = 6) -> void:
	var font: Font = get_theme_font(&"font", &"BoldLabel" if bold else &"Label")
	var w: float = width
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = 120.0
		p.x -= 60.0
	var outline_color := Color(Palette.OUTLINE, color.a)
	if width > 0.0:
		_card.draw_multiline_string_outline(font, p, value, align, w, font_size, 2, outline, outline_color)
		_card.draw_multiline_string(font, p, value, align, w, font_size, 2, color)
	else:
		_card.draw_string_outline(font, p, value, align, w, font_size, outline, outline_color)
		_card.draw_string(font, p, value, align, w, font_size, color)


## One polygon (classic heart curve), so a white fill shows no seams.
func _heart(c: Vector2, s: float, fill: Color = PINK) -> void:
	var k: float = s / 17.0
	var points := PackedVector2Array()
	for i in 40:
		var t: float = TAU * i / 40.0
		var x: float = 16.0 * pow(sin(t), 3)
		var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(c + Vector2(x, y + 2.5) * k)
	_outlined_polygon(points, fill)
