extends Control
## Per-game cabinet menu and credits for the WasteStation (#188, R4).
##
## The catalog selects a cartridge; this screen shows that cartridge's own main
## menu (title, Jugar, Créditos, Volver) and its satirical credits. Play only
## requests the session: the domain answers with `set_session_active(true)` on the
## screen. Structure, palette, typography, frame and button geometry change per
## cabinet; it is deliberately not one template with swapped colors.
##
## Signals go up; the screen wires them. Public methods are introspective so the
## headless tests can prove the flow without pixels.

signal play_pressed()
signal credits_pressed()
signal back_pressed()
signal credits_back_pressed()

const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const Art = preload("res://game/presentation/hud/arcade/arcade_art.gd")
const DESIGN := Vector2(1280, 720)
## Side flourishes of the Pulso Verde title band. A full-width sine used to cut
## through "PULSO VERDE" at both 720p and 540p; the wave now stays off the title.
const PULSE_WAVE_Y := 116.0
const PULSE_WAVE_SIDE := 216.0
const PULSE_WAVE_HEIGHT := 18.0
## Credits typography, in design pixels (x1.5 at 1920x1080): body >= 30 px and
## footer >= 24 px on a full-HD TV.
const CREDITS_BODY_SIZE: Array[int] = [21, 24, 20, 20, 25]
const CREDITS_FOOTER_SIZE: Array[int] = [16, 22, 16, 16, 22]
const CREDITS_LINE_SPACING := 6
const CREDITS_PARAGRAPH_SPACING := 14
## Opaque credits panels: the text color tests measure contrast against these.
const CREDITS_PANELS: Array[Color] = [
	Color(1.0, 0.945, 0.808),
	Color(0.024, 0.067, 0.043),
	Color(0.035, 0.051, 0.16),
	Color(0.035, 0.055, 0.058),
	Color(0.043, 0.027, 0.063),
]

var title_label: Label
var kicker_label: Label
var tagline_label: Label
var credits_title: Label
var credits_body: Label
var credits_footer: Label
var play_button: Button
var credits_button: Button
var back_button: Button
var credits_back_button: Button

var _cartridge: int = 0
var _credits_shown: bool = false
var _play_pending: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_build()
	set_cartridge(0)
	show_menu()


func _build() -> void:
	title_label = _label("MenuTitle", HORIZONTAL_ALIGNMENT_LEFT)
	kicker_label = _label("MenuKicker", HORIZONTAL_ALIGNMENT_LEFT)
	tagline_label = _label("MenuTagline", HORIZONTAL_ALIGNMENT_LEFT)
	tagline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits_title = _label("CreditsTitle", HORIZONTAL_ALIGNMENT_LEFT)
	credits_body = _label("CreditsBody", HORIZONTAL_ALIGNMENT_LEFT)
	credits_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits_footer = _label("CreditsFooter", HORIZONTAL_ALIGNMENT_LEFT)
	play_button = _button("Play", "Jugar")
	credits_button = _button("Credits", "Créditos")
	back_button = _button("Back", "Volver")
	credits_back_button = _button("CreditsBack", "Volver al menú")
	play_button.pressed.connect(func() -> void: _emit_play())
	credits_button.pressed.connect(func() -> void: _emit_credits())
	back_button.pressed.connect(func() -> void: back_pressed.emit())
	credits_back_button.pressed.connect(func() -> void: credits_back_pressed.emit())
	# Explicit focus chain keeps keyboard routing deterministic on the physical TV.
	play_button.focus_neighbor_top = NodePath("../Back")
	play_button.focus_neighbor_bottom = NodePath("../Credits")
	play_button.focus_neighbor_left = NodePath("../Back")
	play_button.focus_neighbor_right = NodePath("../Credits")
	credits_button.focus_neighbor_top = NodePath("../Play")
	credits_button.focus_neighbor_bottom = NodePath("../Back")
	credits_button.focus_neighbor_left = NodePath("../Play")
	credits_button.focus_neighbor_right = NodePath("../Back")
	back_button.focus_neighbor_top = NodePath("../Credits")
	back_button.focus_neighbor_bottom = NodePath("../Play")
	back_button.focus_neighbor_left = NodePath("../Credits")
	back_button.focus_neighbor_right = NodePath("../Play")


func _label(node_name: String, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(button)
	return button


# --- Public API -------------------------------------------------------------------

func set_cartridge(index: int) -> void:
	_cartridge = clampi(index, 0, Cabinet.count() - 1)
	var data := Cabinet.style(_cartridge)
	title_label.text = Cabinet.styled_title(_cartridge)
	kicker_label.text = Cabinet.kicker(_cartridge).to_upper()
	tagline_label.text = Cabinet.tagline(_cartridge)
	credits_title.text = "Créditos · %s" % Cabinet.styled_title(_cartridge)
	credits_body.text = Cabinet.credits_text(_cartridge)
	credits_footer.text = "WasteStation · cabina %02d · %s" % [_cartridge + 1, Cabinet.kicker(_cartridge)]
	_apply_skin(data)
	_layout()
	queue_redraw()


func get_cartridge() -> int:
	return _cartridge


func show_menu() -> void:
	_credits_shown = false
	_apply_visibility()
	queue_redraw()
	if is_visible_in_tree() and not _play_pending:
		play_button.grab_focus.call_deferred()


func show_credits() -> void:
	_credits_shown = true
	_apply_visibility()
	queue_redraw()
	if is_visible_in_tree():
		credits_back_button.grab_focus.call_deferred()


func is_showing_credits() -> bool:
	return _credits_shown


func set_play_pending(pending: bool) -> void:
	_play_pending = pending
	play_button.text = "Cargando…" if pending else "Jugar"
	play_button.disabled = pending
	back_button.disabled = pending
	credits_button.disabled = pending
	if _credits_shown and not pending:
		credits_back_button.grab_focus.call_deferred()


func is_play_pending() -> bool:
	return _play_pending


func get_frame_id() -> StringName:
	return Cabinet.style(_cartridge).frame


func get_layout_id() -> StringName:
	return Cabinet.style(_cartridge).layout


func get_credits_lines() -> PackedStringArray:
	return Cabinet.credits(_cartridge)


## Opaque fill behind the credits text of the current cabinet.
func get_credits_panel_color() -> Color:
	return CREDITS_PANELS[_cartridge]


func get_credits_text_color() -> Color:
	var data := Cabinet.style(_cartridge)
	return data.ink if _cartridge == 0 else data.text


func get_credits_footer_color() -> Color:
	var data := Cabinet.style(_cartridge)
	return Color(0.42, 0.22, 0.12) if _cartridge == 0 else data.muted


## Bounding boxes (local screen space) of the decorative horizontal bands that
## must never cross the visible title glyphs. Tests use it for the Pulso Verde
## wave that used to strike through its own title.
func get_decor_bands() -> Array[Rect2]:
	var bands: Array[Rect2] = []
	if _cartridge != 1:
		return bands
	var s := get_design_scale()
	var origin := get_design_offset()
	bands.append(Rect2(origin + Vector2(0, PULSE_WAVE_Y - PULSE_WAVE_HEIGHT * 0.5) * s,
		Vector2(PULSE_WAVE_SIDE, PULSE_WAVE_HEIGHT) * s))
	bands.append(Rect2(origin + Vector2(DESIGN.x - PULSE_WAVE_SIDE, PULSE_WAVE_Y - PULSE_WAVE_HEIGHT * 0.5) * s,
		Vector2(PULSE_WAVE_SIDE, PULSE_WAVE_HEIGHT) * s))
	bands.append(Rect2(origin + Vector2(0, 683) * s, Vector2(DESIGN.x, 14) * s))
	return bands


## Rect actually covered by the title glyphs (not the label frame), in local
## screen space.
func get_title_text_rect() -> Rect2:
	var font := title_label.get_theme_font(&"font")
	var font_size := title_label.get_theme_font_size(&"font_size")
	if font == null or title_label.text.is_empty():
		return Rect2()
	var text_size := font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var x := title_label.position.x
	match title_label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (title_label.size.x - text_size.x) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += title_label.size.x - text_size.x
	var y := title_label.position.y + (title_label.size.y - text_size.y) * 0.5
	return Rect2(Vector2(x, y), text_size)


## Keyboard routing. The screen calls it first for menu events; GUI buttons keep
## their own mouse and focus behavior.
func navigate(event: InputEvent) -> bool:
	if _credits_shown:
		if event.is_action_pressed(&"ui_accept"):
			credits_back_pressed.emit()
			return true
		return false
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left"):
		_move_focus(-1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right"):
		_move_focus(1)
	elif event.is_action_pressed(&"ui_accept"):
		_activate_focused()
	else:
		return false
	return true


func _move_focus(step: int) -> void:
	var ring: Array[Button] = [play_button, credits_button, back_button]
	var current := ring.find(get_viewport().gui_get_focus_owner() as Button)
	if current < 0:
		current = 0
	var next := posmod(current + step, ring.size())
	ring[next].grab_focus()


func _activate_focused() -> void:
	var owner := get_viewport().gui_get_focus_owner()
	if owner == credits_button:
		_emit_credits()
	elif owner == back_button:
		back_pressed.emit()
	else:
		_emit_play()


func _emit_play() -> void:
	if _play_pending:
		return
	play_pressed.emit()


func _emit_credits() -> void:
	if _play_pending:
		return
	credits_pressed.emit()


func _apply_visibility() -> void:
	for control: Control in [title_label, kicker_label, tagline_label, play_button, credits_button, back_button]:
		control.visible = not _credits_shown
	for control: Control in [credits_title, credits_body, credits_footer, credits_back_button]:
		control.visible = _credits_shown


# --- Skin -------------------------------------------------------------------------

func _apply_skin(data: Dictionary) -> void:
	Cabinet.style_label(title_label, _cartridge, int(data.title_size), &"title", data.text)
	Cabinet.style_label(kicker_label, _cartridge, int(data.body_size), &"body", data.accent)
	Cabinet.style_label(tagline_label, _cartridge, maxi(int(data.body_size) - 3, 14), &"body", data.muted)
	# Credits: the title keeps the cabinet's display recipe; body and footer use
	# the plain `reading` recipe, opaque colors and no outline on an opaque panel.
	# The Taco ticket used to paint ink text with an ink outline and a faux-bold:
	# the glyphs merged into an unreadable smudge.
	var title_color: Color = data.text if _cartridge == 0 else data.accent
	Cabinet.style_label(credits_title, _cartridge, int(data.title_size) * 3 / 5, &"title", title_color)
	Cabinet.style_label(credits_body, _cartridge, CREDITS_BODY_SIZE[_cartridge], &"reading", get_credits_text_color())
	Cabinet.style_label(credits_footer, _cartridge, CREDITS_FOOTER_SIZE[_cartridge], &"reading",
		get_credits_footer_color())
	for label: Label in [credits_body, credits_footer]:
		label.add_theme_constant_override(&"outline_size", 0)
	credits_body.add_theme_constant_override(&"line_spacing", CREDITS_LINE_SPACING)
	credits_body.add_theme_constant_override(&"paragraph_spacing", CREDITS_PARAGRAPH_SPACING)
	credits_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	credits_title.add_theme_constant_override(&"outline_size", 6 if _cartridge == 0 else 0)
	credits_title.horizontal_alignment = _credits_alignment()
	# Body paragraphs read left-aligned everywhere: centered and right-aligned
	# multi-line text left one-word orphans ("mismo.", "3D.").
	credits_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	credits_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _cartridge == 1 else HORIZONTAL_ALIGNMENT_LEFT
	title_label.horizontal_alignment = _title_alignment()
	kicker_label.horizontal_alignment = _title_alignment()
	tagline_label.horizontal_alignment = _title_alignment()
	tagline_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	title_label.rotation = -0.055 if _cartridge == 0 else 0.0
	title_label.pivot_offset = Vector2(0, 20)
	for button: Button in [play_button, credits_button, back_button, credits_back_button]:
		_style_button(button, data)
	play_button.add_theme_font_override(&"font", Cabinet.font(_cartridge, &"title"))
	credits_button.add_theme_font_override(&"font", Cabinet.font(_cartridge, &"body"))
	back_button.add_theme_font_override(&"font", Cabinet.font(_cartridge, &"body"))
	credits_back_button.add_theme_font_override(&"font", Cabinet.font(_cartridge, &"body"))


func _style_button(button: Button, data: Dictionary) -> void:
	var primary := button == play_button or button == credits_back_button
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		match _cartridge:
			0:
				box.bg_color = data.accent if primary else data.panel
				if state == &"hover":
					box.bg_color = data.accent.lightened(0.12) if primary else data.bg2
				elif state == &"pressed":
					box.bg_color = data.accent.darkened(0.12) if primary else data.bg
				elif state == &"disabled":
					box.bg_color.a *= 0.55
				box.border_color = data.ink
				box.set_border_width_all(4)
				box.set_corner_radius_all(10)
				box.shadow_color = Color(data.ink, 0.7)
				box.shadow_size = 0
				box.content_margin_left = 22
				box.content_margin_right = 22
			1:
				box.bg_color = data.accent if primary else Color(data.panel, 0.82)
				if state == &"hover":
					box.bg_color = data.accent.lightened(0.12) if primary else Color(data.accent, 0.18)
				elif state == &"pressed":
					box.bg_color = data.accent.darkened(0.12) if primary else Color(data.accent, 0.28)
				elif state == &"disabled":
					box.bg_color = Color(data.panel, 0.45) if not primary else Color(data.accent, 0.45)
				box.border_color = data.accent
				box.set_border_width_all(2)
				box.skew = Vector2(0.16, 0)
				box.content_margin_left = 18
				box.content_margin_right = 18
			2:
				box.bg_color = Color(data.accent, 0.12) if primary else Color(data.panel, 0.72)
				if state == &"hover":
					box.bg_color = Color(data.accent2, 0.20)
				elif state == &"pressed":
					box.bg_color = Color(data.accent2, 0.30)
				elif state == &"disabled":
					box.bg_color.a *= 0.5
				box.border_color = data.accent2 if primary else Color(data.accent, 0.55)
				box.set_border_width_all(2)
				box.set_corner_radius_all(34)
				box.content_margin_left = 26
				box.content_margin_right = 26
			3:
				# A visible outline marks every option as a button: the fog
				# page used to draw Créditos/Volver as bare text.
				box.draw_center = true
				box.bg_color = Color(data.accent, 0.10) if primary else Color(data.panel, 0.42)
				if state == &"hover":
					box.bg_color = Color(data.accent2, 0.18)
				elif state == &"pressed":
					box.bg_color = Color(data.accent2, 0.28)
				elif state == &"disabled":
					box.bg_color.a *= 0.5
				box.border_color = data.accent2 if primary else Color(data.muted, 0.75)
				box.set_border_width_all(1)
				box.border_width_left = 3 if primary else 0
				box.border_width_bottom = 2 if primary else 1
				box.content_margin_left = 12
				box.content_margin_right = 12
				box.content_margin_top = 8
				box.content_margin_bottom = 8
			_:
				# Corporate hell: square hazard buttons, no rounding, no skew.
				box.bg_color = data.accent2 if primary else Color(data.panel, 0.92)
				if state == &"hover":
					box.bg_color = data.accent if primary else Color(data.accent2, 0.24)
				elif state == &"pressed":
					box.bg_color = data.accent2.darkened(0.22) if primary else Color(data.accent2, 0.34)
				elif state == &"disabled":
					box.bg_color = Color(data.panel, 0.55) if not primary else Color(data.accent2, 0.5)
				box.border_color = data.accent
				box.set_border_width_all(2)
				box.content_margin_left = 16
				box.content_margin_right = 16
				box.content_margin_top = 6
				box.content_margin_bottom = 6
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = data.accent2
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(10 if _cartridge == 0 else (34 if _cartridge == 2 else 0))
	focus.skew = Vector2(0.16, 0) if _cartridge == 1 else Vector2.ZERO
	button.add_theme_stylebox_override(&"focus", focus)
	var font_color: Color = data.ink if _cartridge == 0 and primary else data.text
	if _cartridge == 1 and primary:
		font_color = data.ink
	if _cartridge == 3 and primary:
		font_color = data.accent2
	if _cartridge == 2 and primary:
		font_color = data.accent
	if _cartridge == 4:
		font_color = data.ink if primary else data.text
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		button.add_theme_color_override(color_name, font_color)
	button.add_theme_font_size_override(&"font_size", int(data.body_size) + (4 if primary else 0))


func _title_alignment() -> HorizontalAlignment:
	match _cartridge:
		1:
			return HORIZONTAL_ALIGNMENT_CENTER
		2:
			return HORIZONTAL_ALIGNMENT_RIGHT
		_:
			return HORIZONTAL_ALIGNMENT_LEFT


func _credits_alignment() -> HorizontalAlignment:
	match _cartridge:
		1:
			return HORIZONTAL_ALIGNMENT_CENTER
		2:
			return HORIZONTAL_ALIGNMENT_RIGHT
		_:
			return HORIZONTAL_ALIGNMENT_LEFT


# --- Layout -----------------------------------------------------------------------

func get_design_scale() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return minf(size.x / DESIGN.x, size.y / DESIGN.y)


func get_design_offset() -> Vector2:
	return (size - DESIGN * get_design_scale()) * 0.5


func _layout() -> void:
	var data := Cabinet.style(_cartridge)
	var s := get_design_scale()
	if s <= 0.0:
		return
	title_label.add_theme_font_size_override(&"font_size", maxi(int(float(data.title_size) * s), 12))
	kicker_label.add_theme_font_size_override(&"font_size", maxi(int(float(data.body_size) * s), 10))
	tagline_label.add_theme_font_size_override(&"font_size", maxi(int(float(data.body_size - 3) * s), 10))
	credits_title.add_theme_font_size_override(&"font_size", maxi(int(float(data.title_size) * 0.6 * s), 12))
	credits_body.add_theme_font_size_override(&"font_size", maxi(int(float(CREDITS_BODY_SIZE[_cartridge]) * s), 10))
	credits_footer.add_theme_font_size_override(&"font_size", maxi(int(float(CREDITS_FOOTER_SIZE[_cartridge]) * s), 9))
	credits_body.add_theme_constant_override(&"line_spacing", maxi(int(float(CREDITS_LINE_SPACING) * s), 2))
	credits_body.add_theme_constant_override(&"paragraph_spacing", maxi(int(float(CREDITS_PARAGRAPH_SPACING) * s), 4))
	for button: Button in [play_button, credits_button, back_button, credits_back_button]:
		var boost := 4 if button == play_button else 0
		button.add_theme_font_size_override(&"font_size", maxi(int(float(data.body_size + boost) * s), 10))
	match _cartridge:
		0:
			_place(title_label, Rect2(66, 122, 690, 180), s)
			_place(kicker_label, Rect2(76, 296, 620, 40), s)
			_place(play_button, Rect2(76, 360, 372, 72), s)
			_place(credits_button, Rect2(76, 452, 372, 66), s)
			_place(back_button, Rect2(76, 538, 372, 62), s)
			_place(tagline_label, Rect2(76, 624, 620, 66), s)
			_place(credits_title, Rect2(244, 146, 792, 70), s)
			_place(credits_body, Rect2(248, 246, 784, 220), s)
			_place(credits_footer, Rect2(248, 510, 500, 40), s)
			_place(credits_back_button, Rect2(776, 498, 260, 62), s)
		1:
			_place(kicker_label, Rect2(290, 56, 700, 38), s)
			_place(title_label, Rect2(220, 92, 840, 110), s)
			_place(play_button, Rect2(396, 250, 488, 76), s)
			_place(credits_button, Rect2(396, 346, 488, 68), s)
			_place(back_button, Rect2(396, 434, 488, 62), s)
			_place(tagline_label, Rect2(320, 580, 640, 44), s)
			_place(credits_title, Rect2(290, 160, 700, 64), s)
			_place(credits_body, Rect2(300, 250, 680, 216), s)
			_place(credits_footer, Rect2(290, 472, 700, 32), s)
			_place(credits_back_button, Rect2(440, 520, 400, 56), s)
		2:
			_place(kicker_label, Rect2(540, 118, 660, 36), s)
			_place(title_label, Rect2(430, 150, 800, 130), s)
			_place(play_button, Rect2(742, 330, 458, 70), s)
			_place(credits_button, Rect2(742, 418, 458, 64), s)
			_place(back_button, Rect2(742, 500, 458, 58), s)
			_place(tagline_label, Rect2(600, 578, 600, 50), s)
			_place(credits_title, Rect2(370, 160, 720, 64), s)
			_place(credits_body, Rect2(372, 252, 716, 240), s)
			_place(credits_footer, Rect2(372, 506, 380, 34), s)
			_place(credits_back_button, Rect2(780, 494, 310, 58), s)
		3:
			_place(title_label, Rect2(230, 108, 820, 100), s)
			_place(kicker_label, Rect2(232, 208, 620, 36), s)
			_place(tagline_label, Rect2(232, 254, 620, 56), s)
			_place(play_button, Rect2(226, 556, 250, 64), s)
			_place(credits_button, Rect2(496, 556, 250, 64), s)
			_place(back_button, Rect2(766, 556, 250, 64), s)
			_place(credits_title, Rect2(240, 150, 800, 64), s)
			_place(credits_body, Rect2(240, 244, 800, 190), s)
			_place(credits_footer, Rect2(240, 448, 800, 34), s)
			_place(credits_back_button, Rect2(240, 500, 320, 58), s)
		4:
			_place(title_label, Rect2(96, 128, 900, 92), s)
			_place(kicker_label, Rect2(100, 222, 760, 34), s)
			_place(tagline_label, Rect2(100, 270, 660, 52), s)
			_place(play_button, Rect2(96, 470, 300, 64), s)
			_place(credits_button, Rect2(420, 470, 300, 64), s)
			_place(back_button, Rect2(744, 470, 300, 64), s)
			_place(credits_title, Rect2(168, 166, 860, 64), s)
			_place(credits_body, Rect2(172, 260, 920, 180), s)
			_place(credits_footer, Rect2(172, 480, 560, 34), s)
			_place(credits_back_button, Rect2(780, 468, 300, 60), s)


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
	draw_rect(Rect2(Vector2.ZERO, size), data.bg)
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
	if _credits_shown:
		_draw_credits_frame(data)


func _draw_taco(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	draw_rect(vis, data.bg)
	draw_rect(Rect2(vis.position.x, vis.position.y, 810 - vis.position.x, vis.size.y), data.panel)
	draw_colored_polygon(PackedVector2Array([Vector2(742, 0), Vector2(910, 0), Vector2(760, 720), Vector2(600, 720)]), data.bg2)
	# Sunburst behind the title.
	var center := Vector2(300, 250)
	for i in 18:
		var a0 := TAU * float(i) / 18.0
		var a1 := a0 + TAU / 36.0
		draw_colored_polygon(PackedVector2Array([center, center + Vector2(cos(a0), sin(a0)) * 270.0,
			center + Vector2(cos(a1), sin(a1)) * 270.0]), Color(data.accent, 0.10 if i % 2 == 0 else 0.045))
	# Paper grain and a marquee rule.
	for i in 14:
		var y := 340.0 + float(i) * 24.0
		draw_line(Vector2(42, y), Vector2(700, y + 6.0), Color(data.text, 0.035), 1.0)
	draw_rect(Rect2(56, 104, 690, 236), Color(data.bg, 0.22))
	draw_rect(Rect2(56, 104, 690, 236), Color(data.accent, 0.55), false, 2.0)
	draw_rect(Rect2(64, 112, 674, 220), Color(data.ink, 0.18), false, 1.0)
	# Scalloped awning, full-bleed on wide and tall screens.
	for i in range(floori(vis.position.x / 64.0) - 1, ceili(vis.end.x / 64.0) + 1):
		var color: Color = data.accent if posmod(i, 2) == 0 else data.accent2
		draw_rect(Rect2(i * 64, vis.position.y, 64, 24 - vis.position.y), color)
		draw_circle(Vector2(i * 64 + 32, 24), 32.0, color, true, -1.0, true)
	draw_line(Vector2(vis.position.x, 56), Vector2(vis.end.x, 56), data.ink, 3.0)
	# Chili lights.
	draw_polyline(PackedVector2Array([Vector2(600, 56), Vector2(700, 96), Vector2(800, 70), Vector2(920, 106),
		Vector2(1040, 78), Vector2(1160, 112), Vector2(1280, 86)]), Color(data.ink, 0.7), 2.0, true)
	for i in 6:
		var x := 680.0 + float(i) * 96.0
		var y := 84.0 + sin(float(i) * 1.7) * 18.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 8, y + 18), Vector2(x + 2, y + 24),
			Vector2(x - 6, y + 8)]), data.accent2 if i % 2 == 0 else data.accent)
	# Road and the cabinet mural.
	for i in 8:
		draw_rect(Rect2(620 + i * 86, 672, 42, 8), Color(data.text, 0.24))
	Art.draw_parts(self, Cabinet.icon_parts(0), Vector2(818, 246), 2.05)


func _draw_pulse(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	draw_rect(vis, data.bg)
	# Perspective grid.
	for i in 17:
		var x := float(i) * 80.0
		draw_line(Vector2(640, 330), Vector2(x, 720), Color(data.accent, 0.10), 1.0)
	for i in 8:
		var y := 380.0 + float(i) * 46.0
		draw_line(Vector2(0, y), Vector2(1280, y), Color(data.accent, 0.07), 1.0)
	# Pulse rings behind the card.
	for i in 3:
		var radius := 250.0 + float(i) * 62.0
		draw_arc(Vector2(640, 340), radius, -PI * 0.92, PI * 0.92, 64, Color(data.accent, 0.10 - float(i) * 0.02), 2.0, true)
	# Header and corner brackets.
	draw_rect(Rect2(vis.position.x, vis.position.y, vis.size.x, 96 - vis.position.y), Color(data.panel, 0.72))
	draw_line(Vector2(vis.position.x, 96), Vector2(vis.end.x, 96), data.accent, 2.0)
	draw_line(Vector2(vis.position.x, 100), Vector2(vis.end.x, 100), Color(data.accent, 0.28), 1.0)
	_bracket(Vector2(40, 126), Vector2(1, 1), data.accent)
	_bracket(Vector2(1240, 126), Vector2(-1, 1), data.accent)
	_bracket(Vector2(40, 650), Vector2(1, -1), data.accent)
	_bracket(Vector2(1240, 650), Vector2(-1, -1), data.accent)
	draw_rect(Rect2(352, 214, 576, 356), Color(data.panel, 0.55))
	draw_rect(Rect2(352, 214, 576, 356), Color(data.accent, 0.55), false, 1.0)
	# Waveform flourishes at the sides of the title band. A full-width top wave
	# read as a strikethrough across "PULSO VERDE" on both supported TV sizes.
	for side in [-1.0, 1.0]:
		var wave := PackedVector2Array()
		var start := 0.0 if side < 0.0 else DESIGN.x - PULSE_WAVE_SIDE
		for i in 19:
			var x := start + float(i) * PULSE_WAVE_SIDE / 18.0
			wave.append(Vector2(x, PULSE_WAVE_Y + sin(float(i) * 0.7) * 9.0))
		draw_polyline(wave, Color(data.accent, 0.45), 2.0, true)
	var wave_bottom := PackedVector2Array()
	for i in range(floori(vis.position.x / 20.0), ceili(vis.end.x / 20.0) + 1):
		var x := float(i) * 20.0
		wave_bottom.append(Vector2(x, 690.0 + sin(float(i) * 0.55 + 1.2) * 7.0))
	draw_polyline(wave_bottom, Color(data.accent, 0.28), 2.0, true)
	# Scanlines.
	for i in range(floori(vis.position.y / 16.0), ceili(vis.end.y / 16.0)):
		draw_line(Vector2(vis.position.x, float(i) * 16.0), Vector2(vis.end.x, float(i) * 16.0), Color(0.0, 0.0, 0.0, 0.08), 1.0)
	# The arena mural stays left of the button card (it used to slide under it).
	Art.draw_parts(self, Cabinet.icon_parts(1), Vector2(36, 400), 1.5)
	# A different decoration on the right: a hex cluster and a vertical pulse trace.
	for i in 3:
		draw_colored_polygon(_hexagon(Vector2(1082 + i * 34, 430 + (i % 2) * 28), 16.0 + float(i) * 4.0),
			Color(data.accent, 0.16 + float(i) * 0.08))
	for i in 12:
		var y := 350.0 + float(i) * 24.0
		draw_line(Vector2(1000, y), Vector2(1000 + (18 if i % 3 == 0 else 8), y), Color(data.accent, 0.35), 2.0)


func _draw_orbit(data: Dictionary) -> void:
	Art.vertical_gradient(self, _visible_design_rect(), data.bg, data.bg2.darkened(0.25), 28)
	# Starfield, deterministic so tests and screenshots are stable.
	for i in 54:
		var x := fmod(float(i) * 173.0 + 19.0, 1280.0)
		var y := fmod(float(i) * 97.0 + 41.0, 720.0)
		var radius := 1.0 + float(i % 3) * 0.6
		draw_circle(Vector2(x, y), radius, Color(data.text, 0.35 + float(i % 4) * 0.12), true, -1.0, true)
	for i in 5:
		var center := Vector2(180.0 + float(i) * 230.0, 120.0 + float(i % 2) * 420.0)
		draw_colored_polygon(Art.star_points(center, 5.0 + float(i % 3) * 2.0, 4), Color(data.text, 0.55))
	# Planet and orbital arcs.
	draw_circle(Vector2(250, 540), 150.0, Color(data.bg2, 0.85), true, -1.0, true)
	draw_arc(Vector2(250, 540), 150.0, -2.7, -0.7, 48, Color(data.accent, 0.35), 2.0, true)
	draw_polyline(Art.ellipse_points(Vector2(250, 540), 220, 52), Color(data.accent, 0.35), 2.0, true)
	draw_polyline(Art.ellipse_points(Vector2(940, 330), 330, 90), Color(data.accent2, 0.22), 1.0, true)
	# Portal at the top left, away from the right-aligned title.
	draw_arc(Vector2(238, 124), 70.0, 0.0, TAU, 64, Color(data.accent2, 0.38), 2.0, true)
	draw_arc(Vector2(238, 124), 84.0, 0.0, TAU, 64, Color(data.accent, 0.26), 1.0, true)
	draw_circle(Vector2(238, 124), 58.0, Color(data.accent2, 0.04), true, -1.0, true)
	# Edge ticks and the mural.
	for i in 13:
		var y := 80.0 + float(i) * 46.0
		draw_line(Vector2(24, y), Vector2(24 + (8 if i % 2 == 0 else 4), y), Color(data.accent, 0.35), 1.0)
		draw_line(Vector2(1256, y), Vector2(1256 - (8 if i % 2 == 0 else 4), y), Color(data.accent, 0.35), 1.0)
	Art.draw_parts(self, Cabinet.icon_parts(2), Vector2(96, 268), 2.4)


func _draw_fog(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	Art.vertical_gradient(self, vis, data.bg2.darkened(0.55), data.bg, 30)
	# Moon.
	draw_circle(Vector2(1080, 128), 54.0, Color(data.text, 0.82), true, -1.0, true)
	draw_circle(Vector2(1102, 116), 50.0, data.bg2.darkened(0.62), true, -1.0, true)
	draw_circle(Vector2(1080, 128), 78.0, Color(data.text, 0.05), true, -1.0, true)
	# Fog bands.
	Art.horizontal_band(self, Rect2(vis.position.x, 84, vis.size.x, 120), Color(data.muted, 0.09), 18)
	Art.horizontal_band(self, Rect2(vis.position.x, 300, vis.size.x, 110), Color(data.muted, 0.07), 18)
	Art.horizontal_band(self, Rect2(vis.position.x, 520, vis.size.x, 160), Color(data.muted, 0.10), 20)
	# Trees and path.
	for x in [72.0, 150.0, 1140.0, 1216.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 10, 720), Vector2(x - 5, 300),
			Vector2(x + 5, 300), Vector2(x + 10, 720)]), Color(data.ink, 0.82))
		draw_line(Vector2(x, 380), Vector2(x - 46, 320), Color(data.ink, 0.7), 4.0)
		draw_line(Vector2(x, 430), Vector2(x + 52, 356), Color(data.ink, 0.7), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(300, 720), Vector2(980, 720), Vector2(690, 470), Vector2(590, 470)]),
		Color(0.157, 0.204, 0.192, 0.55))
	for i in 9:
		draw_dashed_line(Vector2(640, 700.0 - float(i) * 25.0), Vector2(640, 630.0 - float(i) * 25.0),
			Color(data.text, 0.18), 2.0, 8.0, true, true)
	# Lantern.
	draw_line(Vector2(1030, 660), Vector2(1030, 500), Color(data.ink, 0.9), 6.0)
	draw_line(Vector2(1030, 506), Vector2(1060, 506), Color(data.ink, 0.9), 5.0)
	draw_rect(Rect2(1052, 506, 18, 24), data.accent2)
	draw_circle(Vector2(1061, 518), 58.0, Color(data.accent2, 0.07), true, -1.0, true)
	draw_circle(Vector2(1061, 518), 30.0, Color(data.accent2, 0.12), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(1048, 532), Vector2(1074, 532), Vector2(1120, 660), Vector2(1000, 660)]),
		Color(data.accent2, 0.055))
	# Text column rule and the mural.
	draw_line(Vector2(196, 150), Vector2(196, 600), Color(data.muted, 0.45), 1.0)
	# The mural walks below the big moon; its own small moon (first three parts)
	# is skipped, it used to draw a second crescent on top of this one.
	var mural := Cabinet.icon_parts(3)
	Art.draw_parts(self, mural.slice(3), Vector2(800, 236), 1.55)


## Corporate hell: a hazard-taped control room with a horned CRT poster.
func _draw_doom(data: Dictionary) -> void:
	var vis := _visible_design_rect()
	draw_rect(vis, data.bg)
	# Vertical rusty girders and a red floor glow.
	for i in 9:
		var x := 30.0 + float(i) * 150.0
		draw_rect(Rect2(x, 0, 10, 720), Color(data.bg2, 0.85))
		draw_line(Vector2(x, 0), Vector2(x - 24, 720), Color(data.accent2, 0.06), 2.0)
	draw_circle(Vector2(640, 760), 520.0, Color(data.accent2, 0.10), true, -1.0, true)
	draw_circle(Vector2(640, 780), 380.0, Color(data.accent2, 0.08), true, -1.0, true)
	# Hazard tapes on the top and bottom edges.
	var top := vis.position.y
	var bottom := vis.end.y
	for i in range(floori(vis.position.x / 52.0) - 1, ceili(vis.end.x / 52.0) + 1):
		var color: Color = data.accent if posmod(i, 2) == 0 else data.ink
		draw_colored_polygon(PackedVector2Array([
			Vector2(float(i) * 52.0, top), Vector2(float(i) * 52.0 + 30.0, top),
			Vector2(float(i) * 52.0 + 20.0, top + 16.0), Vector2(float(i) * 52.0 - 10.0, top + 16.0),
		]), color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(float(i) * 52.0, bottom - 16.0), Vector2(float(i) * 52.0 + 30.0, bottom - 16.0),
			Vector2(float(i) * 52.0 + 20.0, bottom), Vector2(float(i) * 52.0 - 10.0, bottom),
		]), color)
	# Scanlines and a CRT glow behind the poster.
	for i in range(floori(vis.position.y / 12.0), ceili(vis.end.y / 12.0)):
		draw_line(Vector2(vis.position.x, float(i) * 12.0), Vector2(vis.end.x, float(i) * 12.0), Color(0.0, 0.0, 0.0, 0.055), 1.0)
	draw_circle(Vector2(928, 232), 210.0, Color(data.accent2, 0.05), true, -1.0, true)
	draw_circle(Vector2(928, 232), 150.0, Color(data.accent, 0.05), true, -1.0, true)
	# A contract slab behind the title with a blood seal.
	draw_rect(Rect2(60, 96, 980, 340), Color(data.panel, 0.86))
	draw_rect(Rect2(60, 96, 980, 340), Color(data.accent, 0.4), false, 1.0)
	draw_rect(Rect2(60, 96, 8, 340), data.accent2)
	for i in 6:
		draw_line(Vector2(96, 330.0 + float(i) * 22.0), Vector2(760, 330.0 + float(i) * 22.0),
			Color(data.text, 0.05), 1.0)
	# Focus lines around the CRT and its "FIN DE CONTRATO" stamp.
	var icon_origin := Vector2(812, 138)
	for i in 4:
		draw_arc(icon_origin + Vector2(88, 90), 120.0 + float(i) * 26.0, -1.1, 1.1,
			32, Color(data.accent2, 0.18 - float(i) * 0.03), 1.0, true)
	Art.draw_parts(self, Cabinet.icon_parts(4), icon_origin, 1.85)
	# The stamp sits under the CRT stand (the icon used to paint over it) and
	# speaks the cabinet's own pixel font.
	draw_rect(Rect2(804, 376, 220, 36), Color(data.accent2, 0.9))
	draw_rect(Rect2(804, 376, 220, 36), data.accent, false, 1.0)
	draw_string(Cabinet.font(4, &"body"), Vector2(804, 402), "FIN DE CONTRATO", HORIZONTAL_ALIGNMENT_CENTER, 220, 22, data.text)
	# Radioactive coffee cup and the exit line, clear of the tagline.
	draw_rect(Rect2(100, 368, 22, 28), Color(data.text, 0.16))
	draw_arc(Vector2(122, 380), 10.0, -PI * 0.5, PI * 0.5, 12, Color(data.text, 0.2), 2.0, true)
	draw_line(Vector2(100, 398), Vector2(144, 398), Color(data.accent2, 0.35), 1.0)


func _draw_credits_frame(data: Dictionary) -> void:
	# Dim the menu art first: the title box, the contract slab and the murals
	# used to show through and around the credits panel.
	var vis := _visible_design_rect()
	draw_rect(vis, Color(data.bg, 0.78))
	var panel: Color = CREDITS_PANELS[_cartridge]
	match _cartridge:
		0:
			# Street-food menu ticket: red header with the title, cream paper.
			var frame := Rect2(212, 126, 856, 472)
			draw_rect(Rect2(frame.position + Vector2(10, 10), frame.size), Color(data.ink, 0.6))
			draw_rect(frame, panel)
			draw_rect(Rect2(frame.position, Vector2(frame.size.x, 96)), data.accent2)
			for i in 35:
				draw_circle(Vector2(frame.position.x + 12 + i * 24.0, frame.position.y), 7.0,
					panel if i % 2 == 0 else data.accent, true, -1.0, true)
			draw_line(Vector2(frame.position.x, frame.position.y + 96), Vector2(frame.end.x, frame.position.y + 96),
				data.ink, 3.0)
			draw_rect(frame.grow(-10), Color(data.accent2, 0.45), false, 2.0)
			# Hand-drawn price-board rule between the lines and the footer.
			draw_dashed_line(Vector2(248, 482), Vector2(1032, 482), Color(data.ink, 0.35), 2.0, 10.0, true, true)
		1:
			var frame := Rect2(256, 136, 768, 456)
			draw_rect(frame, panel)
			draw_rect(frame, data.accent, false, 2.0)
			draw_rect(frame.grow(-6), Color(data.accent, 0.25), false, 1.0)
			_bracket(frame.position + Vector2(16, 16), Vector2(1, 1), data.accent)
			_bracket(Vector2(frame.end.x - 16, frame.position.y + 16), Vector2(-1, 1), data.accent)
			_bracket(Vector2(frame.position.x + 16, frame.end.y - 16), Vector2(1, -1), data.accent)
			_bracket(frame.end - Vector2(16, 16), Vector2(-1, -1), data.accent)
			draw_line(Vector2(296, 234), Vector2(984, 234), Color(data.accent, 0.6), 2.0)
			draw_line(Vector2(296, 510), Vector2(984, 510), Color(data.accent, 0.25), 1.0)
			for i in 4:
				draw_rect(Rect2(296 + i * 22, 240, 14, 5), Color(data.accent, 0.8 if i < 3 else 0.3))
		2:
			var frame := Rect2(340, 140, 780, 440)
			var style := StyleBoxFlat.new()
			style.bg_color = panel
			style.border_color = Color(data.accent, 0.7)
			style.set_border_width_all(2)
			style.set_corner_radius_all(28)
			draw_style_box(style, frame)
			draw_arc(frame.position + Vector2(28, 28), 54.0, PI, PI * 1.5, 24, Color(data.accent2, 0.7), 2.0, true)
			draw_arc(frame.end - Vector2(28, 28), 54.0, 0.0, PI * 0.5, 24, Color(data.accent, 0.6), 2.0, true)
			draw_line(Vector2(372, 236), Vector2(1088, 236), Color(data.accent, 0.45), 1.0)
			draw_line(Vector2(372, 238), Vector2(700, 238), Color(data.accent2, 0.5), 1.0)
			for i in 6:
				draw_colored_polygon(Art.star_points(Vector2(380 + i * 140.0, 566 - (i % 2) * 5.0), 3.0, 4),
					Color(data.text, 0.4))
		3:
			var frame := Rect2(196, 132, 888, 456)
			draw_rect(frame, panel)
			Art.horizontal_band(self, Rect2(frame.position.x, frame.position.y, frame.size.x, 96), Color(data.muted, 0.10), 16)
			draw_rect(frame, Color(data.muted, 0.4), false, 1.0)
			draw_line(frame.position, Vector2(frame.position.x, frame.end.y), data.accent2, 3.0)
			draw_line(Vector2(240, 228), Vector2(1040, 228), Color(data.muted, 0.35), 1.0)
			# Lantern hanging in the panel corner.
			draw_circle(Vector2(1040, 178), 30.0, Color(data.accent2, 0.10), true, -1.0, true)
			draw_circle(Vector2(1040, 178), 16.0, Color(data.accent2, 0.18), true, -1.0, true)
			draw_rect(Rect2(1034, 170, 12, 16), Color(data.accent2, 0.9))
			draw_line(Vector2(1040, 133), Vector2(1040, 170), Color(data.muted, 0.6), 2.0)
		_:
			# CRT bezel: dark glass, hazard tape, scanlines and a red seal.
			var frame := Rect2(130, 140, 1020, 420)
			draw_rect(Rect2(frame.position - Vector2(8, 8), frame.size + Vector2(16, 16)), Color(data.ink, 0.8))
			draw_rect(frame, panel)
			draw_rect(frame, data.accent, false, 2.0)
			for i in 25:
				var x := frame.position.x + float(i) * 42.0
				var color: Color = data.accent if i % 2 == 0 else data.ink
				draw_colored_polygon(PackedVector2Array([
					Vector2(x, frame.position.y), Vector2(minf(x + 26.0, frame.end.x), frame.position.y),
					Vector2(minf(x + 16.0, frame.end.x), frame.position.y + 14), Vector2(maxf(x - 10.0, frame.position.x), frame.position.y + 14),
				]), color)
			for i in 25:
				draw_line(Vector2(frame.position.x + 8, 162.0 + float(i) * 16.0), Vector2(frame.end.x - 8, 150.0 + float(i) * 16.0),
					Color(1, 1, 1, 0.02), 1.0)
			draw_rect(Rect2(frame.position.x, frame.position.y + 14, 8, frame.size.y - 14), data.accent2)
			draw_line(Vector2(172, 242), Vector2(1108, 242), Color(data.accent2, 0.6), 2.0)
			draw_line(Vector2(172, 456), Vector2(1108, 456), Color(data.accent, 0.18), 1.0)
			# Blood seal beside the title, clear of the button.
			draw_circle(Vector2(1092, 198), 18.0, Color(data.accent2, 0.9), true, -1.0, true)
			draw_circle(Vector2(1092, 198), 28.0, Color(data.accent2, 0.18), true, -1.0, true)


## The screen area in design coordinates, letterbox included: full-bleed art
## (backgrounds, awnings, tapes) uses it on 2520x1080 and 1920x1200.
func _visible_design_rect() -> Rect2:
	var s := get_design_scale()
	if s <= 0.0:
		return Rect2(Vector2.ZERO, DESIGN)
	return Rect2(-get_design_offset() / s, size / s)


func _bracket(corner: Vector2, direction: Vector2, color: Color) -> void:
	draw_line(corner, corner + Vector2(26 * direction.x, 0), color, 2.0)
	draw_line(corner, corner + Vector2(0, 26 * direction.y), color, 2.0)


func _hexagon(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		var angle := PI / 6.0 + TAU * float(i) / 6.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
