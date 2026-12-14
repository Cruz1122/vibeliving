extends PanelContainer
## Notice at the top center when an unexpected event starts or ends (CON-026, OQ-13,
## #189): icon, title, line and the domain's detail. It goes away by itself after a few
## seconds; the HUD keeps a chip under the clock while the event lasts. Display only.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Icon accents: muted light while the event lasts, the action green when it ends. The
## border is always the panel border (shared palette of 2/12: no orange, no yellow).
const START_COLOR := Palette.TEXT_MUTED
const END_COLOR := Palette.BUTTON
const WIDTH: float = 660.0

var _kind: StringName = &""
var _ending: bool = false
var _icon: Control
var _title: Label
var _body: Label
var _detail: Label
var _style: StyleBoxFlat
var _tween: Tween
var _showing: bool = false
var _queue: Array[Dictionary] = []
var _queue_max: int = 6


func _ready() -> void:
	if _icon == null:
		_build()
	hide()


## Shows the notice for [param seconds]. [param ending] uses the "it is over" look.
## [param fade] seconds of fade in and out (0 = none). While another notice is on screen
## the new one waits and shows after it, in arrival order (A12-010); [param queue_max]
## waiting notices at most, the oldest dropped first. A notice equal to the one showing
## or waiting only refreshes its text. An [param urgent] notice jumps the queue and is
## never the one dropped (the 03:00 cue).
func show_notice(kind: StringName, title: String, body: String, detail: String, ending: bool, seconds: float, fade: float, queue_max: int = 6, urgent: bool = false) -> void:
	if _icon == null:
		_build()
	_queue_max = maxi(queue_max, 1)
	var entry: Dictionary = {"kind": kind, "title": title, "body": body, "detail": detail, "ending": ending, "seconds": seconds, "fade": fade, "urgent": urgent}
	if _showing:
		if _kind == kind and _ending == ending:
			_set_texts(entry)
			return
		for waiting: Dictionary in _queue:
			if waiting["kind"] == kind and waiting["ending"] == ending:
				waiting.merge(entry, true)
				return
		if urgent:
			_queue.push_front(entry)
		else:
			_queue.append(entry)
		while _queue.size() > _queue_max:
			_drop_oldest()
		return
	_show_entry(entry)


func _drop_oldest() -> void:
	for i in _queue.size():
		if not _queue[i]["urgent"]:
			_queue.remove_at(i)
			return
	_queue.pop_front()


## Notices waiting behind the one on screen (tests).
func get_queued_count() -> int:
	return _queue.size()


func _show_entry(entry: Dictionary) -> void:
	_kind = entry["kind"]
	_ending = entry["ending"]
	_set_texts(entry)
	_icon.queue_redraw()
	show()
	if _tween != null:
		_tween.kill()
	modulate.a = 1.0
	if not is_inside_tree():
		return
	var fade: float = entry["fade"]
	_showing = true
	_tween = create_tween()
	if fade > 0.0:
		modulate.a = 0.0
		_tween.tween_property(self, ^"modulate:a", 1.0, fade)
	_tween.tween_interval(entry["seconds"])
	if fade > 0.0:
		_tween.tween_property(self, ^"modulate:a", 0.0, fade)
	_tween.tween_callback(_finish)


func _set_texts(entry: Dictionary) -> void:
	_title.text = entry["title"]
	_body.text = entry["body"]
	_detail.text = entry["detail"]
	_detail.visible = not String(entry["detail"]).is_empty()


func _finish() -> void:
	_showing = false
	hide()
	if not _queue.is_empty():
		_show_entry(_queue.pop_front())


## Hides the notice now and forgets the waiting ones.
func dismiss() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_showing = false
	_queue.clear()
	hide()


func get_text() -> String:
	if _title == null:
		return ""
	var lines := PackedStringArray([_title.text, _body.text])
	if not _detail.text.is_empty():
		lines.append(_detail.text)
	return "\n".join(lines)


func get_kind() -> StringName:
	return _kind


func is_ending() -> bool:
	return _ending


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(Palette.PANEL, 0.94)
	_style.set_border_width_all(2)
	_style.border_color = Palette.PANEL_BORDER
	_style.set_corner_radius_all(UiTokens.RADIUS_L)
	_style.content_margin_left = UiTokens.SPACE_5
	_style.content_margin_right = UiTokens.SPACE_5
	_style.content_margin_top = UiTokens.SPACE_4
	_style.content_margin_bottom = UiTokens.SPACE_4
	add_theme_stylebox_override(&"panel", _style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	add_child(row)
	_icon = Control.new()
	_icon.name = "Icon"
	_icon.custom_minimum_size = Vector2(64, 64)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(func() -> void: draw_event_icon(_icon, _kind, Rect2(Vector2.ZERO, _icon.size), END_COLOR if _ending else START_COLOR))
	row.add_child(_icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	row.add_child(texts)
	_title = _label("Title", 30, Palette.TEXT, true)
	texts.add_child(_title)
	_body = _label("Body", 24, Palette.TEXT_MUTED, false)
	texts.add_child(_body)
	_detail = _label("Detail", 24, Palette.TEXT, true)
	texts.add_child(_detail)


func _label(node_name: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Icon of each event, drawn in code (PROVISIONAL, R5: final icons). Each one has its
## own silhouette, so it reads without color: a chip with a cross (AI outage), an empty
## chair outline with a person missing (absence), a sheet with a pencil (requirements),
## and broken signal arcs (connectivity). Unknown kinds get an exclamation mark.
static func draw_event_icon(canvas: CanvasItem, kind: StringName, rect: Rect2, accent: Color) -> void:
	var s: float = minf(rect.size.x, rect.size.y)
	var o: Vector2 = rect.position + (rect.size - Vector2(s, s)) * 0.5
	var ink: Color = Palette.TEXT
	var w: float = maxf(2.0, s * 0.07)
	match kind:
		&"ai_outage":
			var chip := Rect2(o + Vector2(0.22, 0.22) * s, Vector2(0.56, 0.56) * s)
			for i in 3:
				var t: float = 0.32 + i * 0.18
				canvas.draw_line(o + Vector2(t, 0.08) * s, o + Vector2(t, 0.22) * s, ink, w)
				canvas.draw_line(o + Vector2(t, 0.78) * s, o + Vector2(t, 0.92) * s, ink, w)
				canvas.draw_line(o + Vector2(0.08, t) * s, o + Vector2(0.22, t) * s, ink, w)
				canvas.draw_line(o + Vector2(0.78, t) * s, o + Vector2(0.92, t) * s, ink, w)
			canvas.draw_rect(chip, accent)
			canvas.draw_rect(chip, ink, false, w)
			canvas.draw_line(o + Vector2(0.36, 0.36) * s, o + Vector2(0.64, 0.64) * s, Palette.OUTLINE, w * 1.4)
			canvas.draw_line(o + Vector2(0.64, 0.36) * s, o + Vector2(0.36, 0.64) * s, Palette.OUTLINE, w * 1.4)
		&"employee_absence":
			# A dashed person outline: someone who is not there.
			var head: Vector2 = o + Vector2(0.5, 0.3) * s
			for i in 8:
				var a: float = i * TAU / 8.0
				canvas.draw_arc(head, s * 0.16, a, a + TAU / 16.0, 4, ink, w)
			var body := PackedVector2Array([o + Vector2(0.2, 0.9) * s, o + Vector2(0.26, 0.6) * s, o + Vector2(0.74, 0.6) * s, o + Vector2(0.8, 0.9) * s])
			for i in body.size() - 1:
				canvas.draw_dashed_line(body[i], body[i + 1], ink, w, s * 0.08)
			canvas.draw_circle(o + Vector2(0.78, 0.26) * s, s * 0.15, accent)
			canvas.draw_string(ThemeDB.fallback_font, o + Vector2(0.72, 0.34) * s, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.26), Palette.OUTLINE)
		&"requirements_change":
			var sheet := Rect2(o + Vector2(0.18, 0.08) * s, Vector2(0.5, 0.74) * s)
			canvas.draw_rect(sheet, ink)
			for i in 3:
				canvas.draw_line(o + Vector2(0.26, 0.24 + i * 0.14) * s, o + Vector2(0.6, 0.24 + i * 0.14) * s, Color(0.55, 0.53, 0.62), w)
			var pencil := PackedVector2Array([o + Vector2(0.86, 0.38) * s, o + Vector2(0.94, 0.46) * s, o + Vector2(0.56, 0.86) * s, o + Vector2(0.46, 0.9) * s, o + Vector2(0.48, 0.78) * s])
			canvas.draw_colored_polygon(pencil, accent)
			var closed := PackedVector2Array(pencil)
			closed.append(pencil[0])
			canvas.draw_polyline(closed, Palette.OUTLINE, maxf(1.5, w * 0.7))
		&"connectivity":
			var base: Vector2 = o + Vector2(0.5, 0.82) * s
			canvas.draw_circle(base, s * 0.07, ink)
			for i in 3:
				var r: float = s * (0.22 + i * 0.18)
				canvas.draw_arc(base, r, -PI * 0.78, -PI * 0.22, 16, ink, w)
			canvas.draw_line(o + Vector2(0.14, 0.14) * s, o + Vector2(0.86, 0.86) * s, Palette.OUTLINE, w * 2.2)
			canvas.draw_line(o + Vector2(0.14, 0.14) * s, o + Vector2(0.86, 0.86) * s, accent, w * 1.2)
		_:
			canvas.draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.42, accent)
			canvas.draw_line(o + Vector2(0.5, 0.24) * s, o + Vector2(0.5, 0.6) * s, Palette.OUTLINE, w * 1.6)
			canvas.draw_circle(o + Vector2(0.5, 0.74) * s, w, Palette.OUTLINE)
