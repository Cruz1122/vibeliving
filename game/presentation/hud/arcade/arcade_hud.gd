extends Control
## In-game HUD chrome for the five WasteStation cartridges (#188, R4).
##
## The game state still lives in the 3D games; this Control only paints each
## cabinet's own frame and places Title, Status, Score, Hint and Exit differently.
## Positions, alignment, typography and frame geometry change per cartridge, so the
## five sessions do not look like one template.
##
## Node names are part of the screen's public tree: tests and the screen look for
## Title, Status, Score, Hint and Exit.

signal exit_pressed()

const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const Art = preload("res://game/presentation/hud/arcade/arcade_art.gd")
const DESIGN := Vector2(1280, 720)

var title_label: Label
var status_label: Label
var score_label: Label
var hint_label: Label
var exit_button: Button

var _cartridge: int = 0
# Design font sizes for the current cabinet. _fit_labels() shrinks a label from
# its design size when the live text would not fit its frame (960x540 TV mode).
var _title_base: int = 0
var _status_base: int = 0
var _score_base: int = 0
var _hint_base: int = 0
var _exit_base: int = 0
var _fit_rects: Dictionary = {}
var _fit_scale: float = 1.0
var _plate_box := StyleBoxFlat.new()
var _fit_count: int = 0
var _plate_redraw_count: int = 0
var _layout_dirty: bool = true
var _fitted_title: String = ""
var _fitted_status: String = ""
var _fitted_score: String = ""
var _fitted_hint: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	title_label = _label("Title", HORIZONTAL_ALIGNMENT_LEFT)
	status_label = _label("Status", HORIZONTAL_ALIGNMENT_LEFT)
	score_label = _label("Score", HORIZONTAL_ALIGNMENT_RIGHT)
	hint_label = _label("Hint", HORIZONTAL_ALIGNMENT_CENTER)
	exit_button = _button()
	exit_button.pressed.connect(func() -> void: exit_pressed.emit())
	set_cartridge(0)


func _label(node_name: String, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _button() -> Button:
	var button := Button.new()
	button.name = "Exit"
	button.text = "Salir"
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(button)
	return button


# --- Public API -------------------------------------------------------------------

func set_cartridge(index: int) -> void:
	_cartridge = clampi(index, 0, Cabinet.count() - 1)
	title_label.text = Cabinet.styled_title(_cartridge)
	_apply_skin()
	_layout()
	queue_redraw()


func set_texts(title: String, status: String, score: String, hint: String) -> void:
	var title_changed := _layout_dirty or title != _fitted_title or title_label.text != title
	var status_changed := _layout_dirty or status != _fitted_status or status_label.text != status
	var score_changed := _layout_dirty or score != _fitted_score or score_label.text != score
	var hint_changed := _layout_dirty or hint != _fitted_hint or hint_label.text != hint
	if not (title_changed or status_changed or score_changed or hint_changed):
		return
	if title_changed:
		title_label.text = title
		_fitted_title = title
		_fit_label(title_label, _title_base, _intended_width(&"title", title_label))
	if status_changed:
		status_label.text = status
		_fitted_status = status
		_fit_label(status_label, _status_base, _intended_width(&"status", status_label))
	if score_changed:
		score_label.text = score
		_fitted_score = score
		_fit_label(score_label, _score_base, _intended_width(&"score", score_label))
	if hint_changed:
		hint_label.text = hint
		_fitted_hint = hint
		var hint_lines := 2.0 if _cartridge == 4 else 1.0
		_fit_label(hint_label, _hint_base, _intended_width(&"hint", hint_label) * hint_lines * 0.94)
	_layout_dirty = false
	if (_cartridge == 2 or _cartridge == 3) and (score_changed or hint_changed):
		_plate_redraw_count += 1
		queue_redraw()   # the readability plates follow the live text width


func get_fit_count() -> int:
	return _fit_count


func get_plate_redraw_count() -> int:
	return _plate_redraw_count


func get_cartridge() -> int:
	return _cartridge


func get_layout_id() -> StringName:
	return Cabinet.style(_cartridge).hud_layout


func get_frame_id() -> StringName:
	return Cabinet.style(_cartridge).frame


func _apply_skin() -> void:
	_layout_dirty = true
	var data := Cabinet.style(_cartridge)
	Cabinet.style_label(title_label, _cartridge, int(data.title_size), &"title", data.text)
	Cabinet.style_label(status_label, _cartridge, maxi(int(data.body_size) - 2, 12), &"body", data.accent)
	var score_size := int(data.body_size) + (-4 if _cartridge == 3 else (-3 if _cartridge == 2 else 8))
	Cabinet.style_label(score_label, _cartridge, maxi(score_size, 14), &"score", data.accent2)
	Cabinet.style_label(hint_label, _cartridge, maxi(int(data.body_size) - 2, 12), &"body", data.muted)
	var primary_color: Color = data.text
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _cartridge == 4 else TextServer.AUTOWRAP_OFF
	hint_label.add_theme_constant_override(&"line_spacing", 0 if _cartridge == 4 else hint_label.get_theme_constant(&"line_spacing"))
	match _cartridge:
		0:
			status_label.add_theme_color_override(&"font_color", data.muted)
			score_label.add_theme_color_override(&"font_color", data.ink)
			# Ink on the cream ticket: an ink outline merged the glyphs.
			score_label.add_theme_constant_override(&"outline_size", 0)
			hint_label.add_theme_color_override(&"font_color", data.text)
			primary_color = data.ink
		1:
			title_label.add_theme_color_override(&"font_color", data.accent)
			score_label.add_theme_color_override(&"font_color", data.accent2)
		2:
			title_label.add_theme_color_override(&"font_color", data.text)
			score_label.add_theme_color_override(&"font_color", data.accent)
			primary_color = data.accent
		3:
			title_label.add_theme_color_override(&"font_color", data.text)
			status_label.add_theme_color_override(&"font_color", data.muted)
			hint_label.add_theme_color_override(&"font_color", data.muted)
		_:
			title_label.add_theme_color_override(&"font_color", data.accent)
			status_label.add_theme_color_override(&"font_color", data.muted)
			# Amber, not red: the red hint was ~4:1 on the black box and tiny.
			hint_label.add_theme_color_override(&"font_color", data.accent)
			primary_color = data.text
	var hover: Color = data.accent2
	var base: Color = data.panel
	var border: Color = data.accent
	var radius := 0
	var draw_center := true
	match _cartridge:
		0:
			base = data.text
			border = data.accent2
			hover = data.accent
			radius = 18
		1:
			base = Color(data.accent, 0.10)
			hover = Color(data.accent, 0.25)
		2:
			base = Color(data.panel, 0.55)
			hover = Color(data.accent2, 0.25)
			radius = 20
		3:
			base = Color(data.panel, 0.0)
			hover = Color(data.muted, 0.12)
			border = data.muted
			draw_center = false
		_:
			# Corporate hell: opaque red seal, square, hazard border.
			base = data.accent2
			hover = data.accent
			border = data.accent
			radius = 0
	for state in [&"normal", &"hover", &"pressed"]:
		var box := StyleBoxFlat.new()
		box.draw_center = draw_center if state == &"normal" else true
		box.bg_color = base if state == &"normal" else hover
		box.border_color = border
		box.set_border_width_all(0)
		if _cartridge == 0:
			box.set_border_width_all(2)
		elif _cartridge == 3:
			box.border_width_bottom = 1
		else:
			box.set_border_width_all(1)
		box.set_corner_radius_all(radius)
		box.skew = Vector2(0.16, 0) if _cartridge == 1 else Vector2.ZERO
		box.content_margin_left = 14
		box.content_margin_right = 14
		exit_button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = data.accent2
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(radius)
	exit_button.add_theme_stylebox_override(&"focus", focus)
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		exit_button.add_theme_color_override(color_name, primary_color if _cartridge != 3 else data.accent2)
	exit_button.add_theme_font_override(&"font", Cabinet.font(_cartridge, &"body"))
	exit_button.add_theme_font_size_override(&"font_size", maxi(int(data.body_size) - 4, 10))


func get_design_scale() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return minf(size.x / DESIGN.x, size.y / DESIGN.y)


func get_design_offset() -> Vector2:
	return (size - DESIGN * get_design_scale()) * 0.5


func _layout() -> void:
	_layout_dirty = true
	var data := Cabinet.style(_cartridge)
	var s := get_design_scale()
	if s <= 0.0:
		return
	_title_base = maxi(int(float(data.title_size) * s), 12)
	_status_base = maxi(int(float(data.body_size - 2) * s), 10)
	_score_base = maxi(int(float(data.body_size + (-4 if _cartridge == 3 else (-3 if _cartridge == 2 else 8))) * s), 12)
	_hint_base = maxi(int(float(data.body_size - (5 if _cartridge == 3 else 2)) * s), 10)
	if _cartridge == 1:
		_hint_base = maxi(int(float(data.body_size) * s), 10)   # Jersey: small x-height
	if _cartridge == 4:
		_hint_base = maxi(int(21.0 * s), 10)   # Jersey has a small x-height
	_exit_base = maxi(int(float(data.body_size - 4) * s), 9)
	_fit_rects = _design_rects()
	_fit_scale = s
	# Apply the scaled design sizes before placing. Otherwise the first placement
	# uses the unscaled sizes left by _apply_skin(), grows every control to the
	# larger minimum, and only a later resize gets it back: the title then sat on
	# the status line and Órbita's Exit pill left the 960x540 frame.
	_apply_scaled_sizes()
	_place_controls(_fit_rects, s)
	_fit_labels()
	# Second placement with the fitted sizes: a long status no longer keeps the
	# label at the width its design-size minimum forced on the first pass.
	_place_controls(_fit_rects, s)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _cartridge >= 2 else HORIZONTAL_ALIGNMENT_LEFT
	# Órbita and Niebla centre their title: the kicker under it follows, it used
	# to hang off the title's left edge.
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _cartridge == 2 or _cartridge == 3 \
		else HORIZONTAL_ALIGNMENT_LEFT
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _cartridge == 3 else HORIZONTAL_ALIGNMENT_CENTER
	if _cartridge == 2:
		hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _apply_scaled_sizes() -> void:
	title_label.add_theme_font_size_override(&"font_size", _title_base)
	status_label.add_theme_font_size_override(&"font_size", _status_base)
	score_label.add_theme_font_size_override(&"font_size", _score_base)
	hint_label.add_theme_font_size_override(&"font_size", _hint_base)
	exit_button.add_theme_font_size_override(&"font_size", _exit_base)


## Design-space frames, one per cabinet. The Fog title's glyphs reach below its
## 38 px frame, so its status band sits at y=96 instead of y=66 to keep both
## lines readable.
func _design_rects() -> Dictionary:
	match _cartridge:
		0:
			return {
				&"title": Rect2(48, 42, 540, 62),
				# Below the title's descenders ("Express" used to sit on it).
				&"status": Rect2(54, 112, 560, 32),
				# Inside the ticket border with breathing room on the right.
				&"score": Rect2(752, 30, 444, 60),
				&"hint": Rect2(220, 646, 840, 44),
				&"exit": Rect2(1156, 642, 72, 46),
			}
		1:
			return {
				&"title": Rect2(34, 22, 600, 58),
				&"status": Rect2(36, 86, 320, 34),
				# The live wave line is long: it owns the top strip to the Exit button.
				&"score": Rect2(360, 86, 860, 34),
				&"hint": Rect2(34, 660, 940, 36),
				&"exit": Rect2(1152, 24, 92, 44),
			}
		2:
			return {
				&"title": Rect2(340, 22, 600, 46),
				# A clear gap under the wide-tracked title (they used to touch).
				&"status": Rect2(340, 80, 600, 28),
				&"score": Rect2(240, 120, 1000, 36),
				# Bottom-right corner, clear of the score line in the top strip.
				&"hint": Rect2(540, 652, 700, 34),
				&"exit": Rect2(1178, 24, 66, 40),
			}
		3:
			return {
				&"title": Rect2(392, 24, 496, 38),
				&"status": Rect2(392, 96, 496, 28),
				&"score": Rect2(752, 650, 488, 34),
				&"hint": Rect2(48, 652, 680, 32),
				&"exit": Rect2(1158, 22, 84, 38),
			}
		_:
			# The Doom HUD lives inside the viewport and owns the top-left room
			# readout, the top-right counters and the whole bottom bar. The generic
			# chrome sits in the empty top-centre band, between those columns.
			return {
				&"title": Rect2(392, 0, 560, 58),
				&"status": Rect2(392, 62, 430, 20),
				&"score": Rect2(392, 62, 430, 20),
				# Two lines: on one line the 82-character control list shrank to ~16 px.
				&"hint": Rect2(392, 58, 552, 48),
				# Below the hazard tape (it used to cover the button's top edge).
				&"exit": Rect2(1020, 16, 100, 32),
			}


func _place_controls(rects: Dictionary, s: float) -> void:
	_place(title_label, rects[&"title"], s)
	_place(status_label, rects[&"status"], s)
	_place(score_label, rects[&"score"], s)
	_place(hint_label, rects[&"hint"], s)
	_place(exit_button, rects[&"exit"], s)


## Restores every scaled design size and shrinks the labels whose live text would
## be clipped. Widths are the intended design frames, not the possibly grown
## Control.size, so a long status cannot keep a label oversized.
func _fit_labels() -> void:
	_fitted_title = title_label.text
	_fitted_status = status_label.text
	_fitted_score = score_label.text
	_fitted_hint = hint_label.text
	_fit_label(title_label, _title_base, _intended_width(&"title", title_label))
	_fit_label(status_label, _status_base, _intended_width(&"status", status_label))
	_fit_label(score_label, _score_base, _intended_width(&"score", score_label))
	# The Doom hint wraps on two lines inside its box.
	var hint_lines := 2.0 if _cartridge == 4 else 1.0
	_fit_label(hint_label, _hint_base, _intended_width(&"hint", hint_label) * hint_lines * 0.94)
	# "Salir" is short. Let the button keep the intrinsic width its stylebox
	# needs; the screen-edge test guards that it stays inside the TV.
	_fit_label(exit_button, _exit_base, exit_button.size.x)
	_layout_dirty = false


func _intended_width(key: StringName, control: Control) -> float:
	if _fit_rects.has(key) and _fit_scale > 0.0:
		return (_fit_rects[key] as Rect2).size.x * _fit_scale
	return control.size.x


func _fit_label(label: Control, max_size: int, available_width: float) -> void:
	if max_size <= 0:
		return
	_fit_count += 1
	var text := str(label.get("text"))
	if text.is_empty():
		if label.get_theme_font_size(&"font_size") != max_size:
			label.add_theme_font_size_override(&"font_size", max_size)
		return
	var font := label.get_theme_font(&"font")
	if font == null or available_width <= 1.0:
		return
	var fitted := max_size
	while fitted > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fitted).x > available_width:
		fitted -= 1
	if label.get_theme_font_size(&"font_size") != fitted:
		label.add_theme_font_size_override(&"font_size", fitted)


func _place(control: Control, rect: Rect2, s: float) -> void:
	var origin := get_design_offset()
	if control is Label:
		# Clear the old minimum before shrinking: a wider previous cabinet must not
		# keep the label at its old size (that is how titles got clipped).
		(control as Label).custom_minimum_size = Vector2.ZERO
	control.position = origin + rect.position * s
	control.size = rect.size * s
	if control is Label:
		(control as Label).custom_minimum_size = rect.size * s


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	var data := Cabinet.style(_cartridge)
	var s := get_design_scale()
	if s <= 0.0:
		return
	draw_set_transform(get_design_offset(), 0, Vector2(s, s))
	match _cartridge:
		0:
			_draw_taco(data)
		1:
			_draw_pulse(data)
		2:
			_draw_orbit(data)
		3:
			_draw_fog(data)
		_:
			_draw_doom(data)
	if _cartridge == 2 or _cartridge == 3:
		# Readability plates: the score and hint lines sat straight on bright 3D
		# platforms / the lit fog road.
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var plate: Color = Color(data.ink, 0.72) if _cartridge == 2 else Color(data.ink, 0.78)
		for label: Label in [score_label, hint_label]:
			_draw_plate(label, plate, data, s)


func _draw_plate(label: Label, color: Color, data: Dictionary, s: float) -> void:
	if not label.visible or label.text.is_empty():
		return
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	if font == null:
		return
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := label.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (label.size.x - width) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += label.size.x - width
	var pad := Vector2(14.0, 4.0) * s
	var rect := Rect2(Vector2(x, label.position.y) - pad, Vector2(width, label.size.y) + pad * 2.0)
	_plate_box.bg_color = color
	_plate_box.set_corner_radius_all(int(rect.size.y * 0.5) if _cartridge == 2 else 2)
	_plate_box.set_border_width_all(0)
	if _cartridge == 2:
		_plate_box.border_color = Color(data.accent, 0.35)
		_plate_box.set_border_width_all(1)
	else:
		_plate_box.border_color = Color(data.accent2, 0.5)
		_plate_box.border_width_bottom = 1
	draw_style_box(_plate_box, rect)


func _visible_design_rect() -> Rect2:
	var s := get_design_scale()
	if s <= 0.0:
		return Rect2(Vector2.ZERO, DESIGN)
	return Rect2(-get_design_offset() / s, size / s)


func _draw_taco(data: Dictionary) -> void:
	# Awning at the top, checker band at the bottom and a paper ticket for the score.
	var vis := _visible_design_rect()
	for i in range(floori(vis.position.x / 64.0) - 1, ceili(vis.end.x / 64.0) + 1):
		var color: Color = data.accent if posmod(i, 2) == 0 else data.accent2
		draw_rect(Rect2(i * 64, vis.position.y, 64, 14 - vis.position.y), color)
		draw_circle(Vector2(i * 64 + 32, 14), 20.0, color, true, -1.0, true)
	draw_line(Vector2(vis.position.x, 36), Vector2(vis.end.x, 36), Color(data.ink, 0.35), 2.0)
	draw_rect(Rect2(732, 20, 500, 88), Color(data.ink, 0.35))
	draw_rect(Rect2(726, 14, 500, 88), Color(1.0, 0.945, 0.808, 0.96))
	draw_rect(Rect2(732, 20, 488, 76), Color(data.accent2, 0.7), false, 2.0)
	for i in 7:
		draw_circle(Vector2(882 + i * 58, 20), 5.0, data.accent2, true, -1.0, true)
	draw_line(Vector2(742, 92), Vector2(1214, 92), Color(data.ink, 0.2), 1.0)
	for i in 18:
		draw_line(Vector2(28, 380.0 + float(i) * 12.0), Vector2(250, 384.0 + float(i) * 12.0),
			Color(data.text, 0.05), 1.0)
	draw_rect(Rect2(vis.position.x, 686, vis.size.x, vis.end.y - 686), Color(data.ink, 0.55))
	for row in 2:
		for col in range(floori(vis.position.x / 58.0) - 1, ceili(vis.end.x / 58.0) + 1):
			if posmod(row + col, 2) == 0:
				draw_rect(Rect2(col * 58, 690 + row * 16, 58, 16), Color(data.text, 0.24))
	draw_rect(Rect2(212, 638, 856, 50), Color(data.bg, 0.72))
	draw_rect(Rect2(212, 638, 856, 50), Color(data.accent, 0.35), false, 1.0)
	# Chili pepper seal.
	draw_circle(Vector2(58, 180), 24.0, Color(data.accent2, 0.9), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(50, 168), Vector2(62, 160), Vector2(70, 170),
		Vector2(62, 192), Vector2(54, 180)]), data.ink)
	draw_line(Vector2(64, 160), Vector2(70, 152), data.accent, 3.0)


func _draw_pulse(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	draw_rect(Rect2(vis.position.x, vis.position.y, vis.size.x, 132 - vis.position.y), Color(data.panel, 0.72))
	draw_line(Vector2(vis.position.x, 132), Vector2(vis.end.x, 132), data.accent, 2.0)
	draw_line(Vector2(vis.position.x, 136), Vector2(vis.end.x, 136), Color(data.accent, 0.25), 1.0)
	_bracket(Vector2(16, 150), Vector2(1, 1), data.accent)
	_bracket(Vector2(1264, 150), Vector2(-1, 1), data.accent)
	_bracket(Vector2(16, 652), Vector2(1, -1), data.accent)
	_bracket(Vector2(1264, 652), Vector2(-1, -1), data.accent)
	var wave := PackedVector2Array()
	for i in 64:
		wave.append(Vector2(float(i) * 20.0, 116.0 + sin(float(i) * 0.8) * 7.0))
	draw_polyline(wave, Color(data.accent, 0.35), 1.0, true)
	for i in 45:
		draw_line(Vector2(0, float(i) * 16.0), Vector2(1280, float(i) * 16.0), Color(0.0, 0.0, 0.0, 0.10), 1.0)
	for i in 4:
		draw_rect(Rect2(20 + i * 24, 676, 16, 8), Color(data.accent, 0.8 if i < 3 else 0.3))
	draw_line(Vector2(0, 700), Vector2(1280, 700), Color(data.accent, 0.35), 1.0)
	draw_arc(Vector2(900, 300), 210.0, -0.5, 1.6, 40, Color(data.accent, 0.05), 2.0, true)


func _draw_orbit(data: Dictionary) -> void:
	for i in 24:
		var x := fmod(float(i) * 241.0 + 33.0, 1280.0)
		var y := fmod(float(i) * 131.0 + 57.0, 720.0)
		draw_circle(Vector2(x, y), 1.0 + float(i % 3) * 0.5, Color(data.text, 0.32), true, -1.0, true)
	draw_arc(Vector2(640, -190), 300.0, 0.35, PI - 0.35, 64, Color(data.accent, 0.22), 1.0, true)
	draw_arc(Vector2(640, -230), 360.0, 0.5, PI - 0.5, 64, Color(data.accent2, 0.14), 1.0, true)
	for i in 13:
		var y := 150.0 + float(i) * 34.0
		draw_line(Vector2(14, y), Vector2(14 + (6 if i % 2 == 0 else 3), y), Color(data.accent, 0.3), 1.0)
		draw_line(Vector2(1266, y), Vector2(1266 - (6 if i % 2 == 0 else 3), y), Color(data.accent, 0.3), 1.0)
	draw_line(Vector2(596, 700), Vector2(684, 700), Color(data.accent, 0.35), 1.0)
	draw_arc(Vector2(96, 670), 54.0, -0.4, 2.2, 32, Color(data.accent, 0.18), 1.0, true)


func _draw_fog(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	Art.horizontal_band(self, Rect2(vis.position.x, vis.position.y, vis.size.x, 90 - vis.position.y), Color(data.muted, 0.10), 14)
	Art.horizontal_band(self, Rect2(vis.position.x, 630, vis.size.x, vis.end.y - 630), Color(data.muted, 0.10), 14)
	for i in 12:
		var shade := Color(data.ink, 0.10 + float(i) * 0.018)
		draw_rect(Rect2(0, float(i) * 60, 26, 64), shade)
		draw_rect(Rect2(1254, float(i) * 60, 26, 64), shade)
	for x in [38.0, 92.0, 1192.0, 1244.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 8, 720), Vector2(x - 4, 380), Vector2(x + 4, 380), Vector2(x + 8, 720)]),
			Color(data.ink, 0.55))
		draw_line(Vector2(x, 460), Vector2(x - 24, 410), Color(data.ink, 0.45), 3.0)
	draw_circle(Vector2(1136, 96), 40.0, Color(data.accent2, 0.06), true, -1.0, true)
	draw_circle(Vector2(1136, 96), 20.0, Color(data.accent2, 0.10), true, -1.0, true)
	draw_circle(Vector2(1136, 96), 6.0, Color(data.accent2, 0.5), true, -1.0, true)
	draw_line(Vector2(0, 700), Vector2(1280, 700), Color(data.muted, 0.18), 1.0)
	for i in 8:
		draw_dashed_line(Vector2(620.0 - float(i) * 10.0, 700), Vector2(620.0 - float(i) * 10.0, 662.0),
			Color(data.text, 0.12), 1.0, 6.0, true, true)


## Corporate hell chrome: a thin hazard rule and scanner ticks around the
## diegetic Doom HUD, never a second status bar.
func _draw_doom(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	for i in range(floori(vis.position.x / 54.0) - 1, ceili(vis.end.x / 54.0) + 1):
		var color: Color = data.accent if posmod(i, 2) == 0 else data.ink
		draw_colored_polygon(PackedVector2Array([
			Vector2(float(i) * 54.0, vis.position.y), Vector2(float(i) * 54.0 + 30.0, vis.position.y),
			Vector2(float(i) * 54.0 + 22.0, vis.position.y + 10.0), Vector2(float(i) * 54.0 - 8.0, vis.position.y + 10.0),
		]), color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(float(i) * 54.0, vis.end.y - 10.0), Vector2(float(i) * 54.0 + 30.0, vis.end.y - 10.0),
			Vector2(float(i) * 54.0 + 22.0, vis.end.y), Vector2(float(i) * 54.0 - 8.0, vis.end.y),
		]), color)
	draw_rect(Rect2(384, 0, 568, 110), Color(data.ink, 0.8))
	draw_rect(Rect2(384, 0, 568, 110), Color(data.accent2, 0.55), false, 1.0)
	for i in 5:
		draw_rect(Rect2(48 + i * 18, 690, 10, 4), Color(data.accent, 0.7))
		draw_rect(Rect2(1222 - i * 18, 690, 10, 4), Color(data.accent2, 0.7))
	for i in 9:
		draw_line(Vector2(18, 90.0 + float(i) * 64.0), Vector2(28, 90.0 + float(i) * 64.0),
			Color(data.accent, 0.25), 1.0)
		draw_line(Vector2(1252, 90.0 + float(i) * 64.0), Vector2(1262, 90.0 + float(i) * 64.0),
			Color(data.accent, 0.25), 1.0)


func _bracket(corner: Vector2, direction: Vector2, color: Color) -> void:
	draw_line(corner, corner + Vector2(26 * direction.x, 0), color, 2.0)
	draw_line(corner, corner + Vector2(0, 26 * direction.y), color, 2.0)
