extends Control
## Stopify: the music player (GCD: five songs). Shows the track list it receives and
## the playback state; every button only asks (play / pause). There is NO audio in
## the phone: R1 plays the song when R5 clears the AI-music licence (#16 / #25).
## The phone forwards the signals as stopify_play_requested / stopify_pause_requested
## and feeds it with set_tracks / set_playback (contract #12).

## The player pressed play on a track.
signal play_requested(track_index: int)
## The player pressed pause.
signal pause_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const GREEN := Color(0.298, 0.765, 0.353)   # 4CC35A, the Stopify icon
const ROW_HEIGHT := float(UiTokens.SPACE_6 * 2 + UiTokens.SPACE_3)
## Header height shared with the other phone apps (#178).
const HEADER_H := UiTokens.SPACE_6 * 3
const NOW_H := UiTokens.SPACE_6 * 3 + UiTokens.SPACE_3   # "Now playing" bar

## Turns off the equalizer animation.
@export var reduce_motion: bool = false

var _titles: PackedStringArray = []
var _current: int = -1
var _playing: bool = false
var _pending: bool = false
var _time: float = 0.0

var _list: VBoxContainer
var _rows: Array[Button] = []
var _now_title: Label
var _now_state: Label
var _main: Button
var _eq: Control


func _ready() -> void:
	_build()
	_rebuild()


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Song titles, in order. The GCD defines five; any count is shown.
func set_tracks(titles: PackedStringArray) -> void:
	_titles = titles.duplicate()
	if is_node_ready():
		_rebuild()


## Current track (-1 = none) and whether it is playing.
func set_playback(track_index: int, playing: bool) -> void:
	_current = track_index
	_playing = playing and track_index >= 0
	_pending = false
	if is_node_ready():
		_rebuild()


func get_row(index: int) -> Button:
	return _rows[index] if index >= 0 and index < _rows.size() else null


func get_main_button() -> Button:
	return _main


func is_playing_shown() -> bool:
	return _playing


func _process(delta: float) -> void:
	if _playing and not reduce_motion:
		_time += delta
		_eq.queue_redraw()


func _build() -> void:
	var header := PanelContainer.new()
	header.name = "Header"
	var header_box := StyleBoxFlat.new()
	header_box.bg_color = Color(0.09, 0.09, 0.12)
	header_box.border_width_bottom = UiTokens.SPACE_1
	header_box.border_color = GREEN
	header_box.content_margin_left = UiTokens.SPACE_4
	header_box.content_margin_right = UiTokens.SPACE_4
	header.add_theme_stylebox_override(&"panel", header_box)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.custom_minimum_size = Vector2(0, HEADER_H)
	add_child(header)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	header.add_child(titles)
	var title := Label.new()
	title.theme_type_variation = &"BoldLabel"
	title.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	title.text = "Stopify"
	titles.add_child(title)
	var subtitle := Label.new()
	subtitle.theme_type_variation = &"MutedLabel"
	subtitle.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	subtitle.text = "Para concentrarte (o no)"
	titles.add_child(subtitle)

	var scroll := ScrollContainer.new()
	scroll.name = "ListScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = HEADER_H
	scroll.offset_bottom = -(NOW_H + UiTokens.SPACE_3 * 2)
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_4)
	scroll.add_child(margin)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	margin.add_child(_list)

	var now := PanelContainer.new()
	now.name = "NowPlaying"
	var now_box := StyleBoxFlat.new()
	now_box.bg_color = Color(0.106, 0.106, 0.141, 0.97)
	now_box.set_border_width_all(UiTokens.BORDER)
	now_box.border_color = Palette.OUTLINE
	now_box.set_corner_radius_all(UiTokens.RADIUS_L)
	now_box.content_margin_left = UiTokens.SPACE_4
	now_box.content_margin_right = UiTokens.SPACE_3
	now.add_theme_stylebox_override(&"panel", now_box)
	now.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	now.offset_left = UiTokens.SPACE_4
	now.offset_right = -UiTokens.SPACE_4
	now.offset_top = -(NOW_H + UiTokens.SPACE_3)
	now.offset_bottom = -UiTokens.SPACE_3
	add_child(now)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	now.add_child(row)
	_eq = Control.new()
	_eq.name = "Equalizer"
	_eq.custom_minimum_size = Vector2(56, 56)
	_eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_eq.draw.connect(_draw_eq)
	row.add_child(_eq)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	row.add_child(texts)
	_now_title = Label.new()
	_now_title.theme_type_variation = &"BoldLabel"
	_now_title.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_now_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_now_title)
	_now_state = Label.new()
	_now_state.theme_type_variation = &"MutedLabel"
	_now_state.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	_now_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_now_state.tooltip_text = "Sin audio hasta que R5 apruebe la licencia de la música (#25)."
	_now_state.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.add_child(_now_state)
	_main = Button.new()
	_main.name = "MainButton"
	_main.custom_minimum_size = Vector2(76, 76)
	_main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_main.text = ""
	_main.draw.connect(_draw_main_glyph)
	_main.pressed.connect(_on_main_pressed)
	_style_round(_main, GREEN, 38)
	row.add_child(_main)


func _rebuild() -> void:
	if _current >= _titles.size():
		_current = -1
		_playing = false
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	if _titles.is_empty():
		var empty := Label.new()
		empty.name = "Empty"
		empty.theme_type_variation = &"MutedLabel"
		empty.add_theme_font_size_override(&"font_size", UiTokens.BODY)
		empty.text = "No hay canciones todavía."
		_list.add_child(empty)
	for i in _titles.size():
		_list.add_child(_track_row(i))
	var has_track: bool = _current >= 0
	_now_title.text = _titles[_current] if has_track else "Elige una canción"
	if _pending:
		_now_state.text = "Un momento…"
	elif _playing:
		_now_state.text = "Sonando · sin audio"
	elif has_track:
		_now_state.text = "En pausa"
	else:
		_now_state.text = "%d canciones" % _titles.size()
	_main.disabled = _titles.is_empty() or _pending
	_main.tooltip_text = "Pausar" if _playing else "Reproducir"
	_main.queue_redraw()
	_eq.queue_redraw()


func _track_row(i: int) -> Button:
	var current: bool = i == _current
	var row := Button.new()
	row.name = "Track%d" % i
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.tooltip_text = _titles[i]
	row.disabled = _pending
	var fill := Color(GREEN, 0.22) if current else Color(1, 1, 1, 0.05)
	for state in [&"normal", &"disabled"]:
		row.add_theme_stylebox_override(state, _row_box(fill, current))
	row.add_theme_stylebox_override(&"hover", _row_box(Color(1, 1, 1, 0.12), current))
	row.add_theme_stylebox_override(&"pressed", _row_box(Color(1, 1, 1, 0.18), current))
	row.add_theme_stylebox_override(&"focus", FocusRing.ring(UiTokens.RADIUS_L))
	row.pressed.connect(_on_row_pressed.bind(i))
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = UiTokens.SPACE_4
	hbox.offset_right = -UiTokens.SPACE_4
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	var number := Label.new()
	number.custom_minimum_size = Vector2(28, 0)
	number.theme_type_variation = &"BoldLabel"
	number.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	number.add_theme_color_override(&"font_color", GREEN if current else Palette.TEXT_MUTED)
	number.text = str(i + 1)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(number)
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"BoldLabel" if current else &""
	title.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	title.add_theme_color_override(&"font_color", GREEN.lightened(0.3) if current else Palette.TEXT)
	title.text = _titles[i]
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(title)
	var state_label := Label.new()
	state_label.name = "State"
	state_label.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	state_label.add_theme_color_override(&"font_color", GREEN)
	state_label.text = ("Sonando" if _playing else "Pausa") if current else ""
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(state_label)
	_rows.append(row)
	return row


func _on_row_pressed(i: int) -> void:
	if _pending:
		return
	if i == _current and _playing:
		_request_pause()
	else:
		_request_play(i)


func _on_main_pressed() -> void:
	if _pending or _titles.is_empty():
		return
	if _playing:
		_request_pause()
	else:
		_request_play(maxi(_current, 0))


func _request_play(i: int) -> void:
	_pending = true
	_rebuild()
	play_requested.emit(i)


func _request_pause() -> void:
	_pending = true
	_rebuild()
	pause_requested.emit()


func _draw_main_glyph() -> void:
	var c: Vector2 = _main.size * 0.5
	var ink := Palette.OUTLINE
	if _playing:
		_main.draw_rect(Rect2(c + Vector2(-13, -16), Vector2(9, 32)), ink)
		_main.draw_rect(Rect2(c + Vector2(4, -16), Vector2(9, 32)), ink)
	else:
		_main.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -17), c + Vector2(17, 0), c + Vector2(-9, 17)]), ink)


func _draw_eq() -> void:
	var s: Vector2 = _eq.size
	_eq.draw_circle(s * 0.5, s.x * 0.5, Palette.OUTLINE)
	var base: Array[float] = [0.35, 0.65, 0.45, 0.8, 0.3]
	for i in base.size():
		var h: float = base[i]
		if _playing and not reduce_motion:
			h = 0.25 + 0.6 * absf(sin(_time * (3.0 + i * 1.3) + i))
		elif not _playing:
			h = 0.15
		var bar_h: float = s.y * 0.55 * h
		var x: float = s.x * 0.5 + (i - 2) * 8.0 - 3.0
		_eq.draw_rect(Rect2(x, s.y * 0.78 - bar_h, 6.0, bar_h), GREEN)


func _row_box(fill: Color, current: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(UiTokens.RADIUS_L)
	box.set_border_width_all(3 if current else 2)
	box.border_color = GREEN if current else Palette.PANEL_BORDER
	return box


func _style_round(button: Button, color: Color, radius: int) -> void:
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color.lightened(0.12) if state == &"hover" else (color.darkened(0.15) if state == &"pressed" else color)
		if state == &"disabled":
			box.bg_color = color.darkened(0.45)
		box.set_corner_radius_all(radius)
		box.set_border_width_all(UiTokens.BORDER)
		box.border_color = Palette.OUTLINE
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override(&"focus", FocusRing.ring(radius))
