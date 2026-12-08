extends Container
## Ring menu (concept B, user and team, 7/12; ribbon redesign): the menu's own Buttons
## (its children) become the adjacent segments of one glass band, like a weapon wheel
## (hud/scripts/hud_ring_band.gd draws it; there is no disc behind). Each segment keeps
## its tint and icon; the pointed one is brighter, glows and pops outward with a small
## spring (instant with reduce_motion). The middle of the ring names the pointed entry
## and what it does. Selection = focus, so keyboard, mouse (hover anywhere on the
## band) and gamepad (D-pad or stick, ✕ to accept) work as with any Button. Right and
## down go forward, left and up go back, around the ring.
## The Buttons stay in the tree (screen readers, focus, tests) but draw nothing: the
## ring draws their segment, and a JuicyButton takes its segment as its click area.
## Usage: put the Buttons inside (JuicyButton with glass = true), fill [member tints],
## [member details] and [member icons] in the same order.

const RingBand = preload("res://game/presentation/hud/scripts/hud_ring_band.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Radius of the middle of the band (x is used; kept a Vector2 for older scenes).
@export var radius: Vector2 = Vector2(190, 190)
## Unused since the ribbon redesign (no disc is drawn); kept so scenes and scripts that
## still set it keep loading.
@export var disc_radius: float = 285.0
## Down/up also walk the ring (pause). Off: down and up are left to the layout, so a
## button under the ring (the options' Volver) can be reached.
@export var vertical_wrap: bool = true
## Thickness of the band, capped at MAX_BAND_SHARE of [member radius] so the middle
## keeps room for the name and the detail.
@export var shape_side: float = 190.0
## Angle of the first entry (degrees, 0 = right, clockwise); the rest follow evenly.
@export var start_angle: float = -90.0
## Glass tint of each entry, in order.
@export var tints: Array[Color] = []
## Line under the name in the middle of the ring, per entry.
@export var details: PackedStringArray = PackedStringArray()
## Icon drawn inside each segment, in order: play, gear, pad, save, home, exit, sound,
## display, access. The button's own text is shown in the middle when it is pointed.
@export var icons: PackedStringArray = PackedStringArray()
## Unused since the ribbon redesign (no names around the ring); kept for older scenes.
@export var label_size: int = 28
## Font sizes of the middle caption (they can change at runtime).
@export var caption_size: int = 34:
	set(value):
		caption_size = value
		if _caption != null:
			_caption.add_theme_font_size_override(&"font_size", value)
			queue_sort()
@export var detail_size: int = 20:
	set(value):
		detail_size = value
		if _detail != null:
			_detail.add_theme_font_size_override(&"font_size", value)
			queue_sort()

## Spring of the pop: stiffness and damping (a little overshoot).
const SPRING_K: float = 320.0
const SPRING_DAMP: float = 24.0
## Hot amount of the pointed segment while it is held down (a small squash).
const PRESSED_HOT: float = 0.55
## Pixels between the caption and the detail line (negative: the fonts' own padding is
## already a gap).
const TEXT_GAP: float = -4.0
## Thickest band, as a share of the radius.
const MAX_BAND_SHARE: float = 0.52
## Smallest caption font size when a long name is shrunk to fit the middle.
const MIN_CAPTION_SIZE: int = 14
## Room above the caption for its outline (the labels clip).
const CAPTION_PAD: float = 10.0

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value:
			_snap()

var _selected: int = 0
var _pressed: int = -1
var _caption: Label
var _detail: Label
var _hot: PackedFloat32Array = PackedFloat32Array()
var _speed: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var buttons := get_buttons()
	_hot.resize(buttons.size())
	_speed.resize(buttons.size())
	for i in buttons.size():
		var button: Button = buttons[i]
		button.focus_entered.connect(_select.bind(i))
		button.button_down.connect(_set_pressed.bind(i))
		button.button_up.connect(_set_pressed.bind(-1))
		# The segment is the button: the ring draws it, so the button itself (box, focus
		# ring, light sweep) stays invisible and does not scale.
		button.modulate.a = 0.0
		if "hot_scale" in button:
			button.hot_scale = 1.0
			button.press_scale = 1.0
		var next: Button = buttons[(i + 1) % buttons.size()]
		var prev: Button = buttons[(i - 1 + buttons.size()) % buttons.size()]
		button.focus_neighbor_right = button.get_path_to(next)
		if vertical_wrap:
			button.focus_neighbor_bottom = button.get_path_to(next)
		button.focus_neighbor_left = button.get_path_to(prev)
		if vertical_wrap:
			button.focus_neighbor_top = button.get_path_to(prev)
		if vertical_wrap or i < buttons.size() - 1:
			button.focus_next = button.get_path_to(next)
		if vertical_wrap or i > 0:
			button.focus_previous = button.get_path_to(prev)
	_caption = _make_label("Caption", caption_size, Palette.TEXT)
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_caption.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_caption.add_theme_constant_override(&"outline_size", 8)
	_detail = _make_label("Detail", detail_size, Palette.TEXT_MUTED)
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_select(0)
	_snap()


## The Buttons of the ring, in order.
func get_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for child in get_children():
		if child is Button:
			list.append(child)
	return list


## Index of the selected entry.
func get_selected() -> int:
	return _selected


## How lit segment [param index] is: 1 = pointed (bright, popped out), 0 = idle (tests).
func get_segment_hot(index: int) -> float:
	return _hot[index] if index >= 0 and index < _hot.size() else 0.0


## Text in the middle of the ring (tests).
func get_caption() -> String:
	return _caption.text


## Inner and outer radius of the band, without the pop.
func get_band() -> Vector2:
	var half: float = _thickness() * 0.5
	return Vector2(maxf(radius.x - half, 0.0), radius.x + half)


func _thickness() -> float:
	return minf(shape_side, radius.x * MAX_BAND_SHARE)


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping label's minimum height follows its last width and only updates a frame
	# later; clipping drops that minimum, and _layout measures the real height itself.
	label.clip_text = true
	label.size_flags_vertical = Control.SIZE_FILL  # Label defaults to shrink-center
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if label_name == "Caption":
		label.theme_type_variation = &"BoldLabel"
	add_child(label)
	return label


func _select(index: int) -> void:
	_selected = index
	var buttons := get_buttons()
	if index < buttons.size():
		_caption.text = buttons[index].text
		_detail.text = details[index] if index < details.size() else ""
	if reduce_motion:
		_snap()
	queue_sort()


func _set_pressed(index: int) -> void:
	_pressed = index
	if reduce_motion:
		_snap()


func _target(index: int) -> float:
	if index != _selected:
		return 0.0
	return PRESSED_HOT if index == _pressed and not reduce_motion else 1.0


func _snap() -> void:
	for i in _hot.size():
		_hot[i] = _target(i)
		_speed[i] = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if reduce_motion or not is_visible_in_tree():
		return
	var dt: float = minf(delta, 1.0 / 30.0)
	var moving: bool = false
	for i in _hot.size():
		var gap: float = _target(i) - _hot[i]
		if absf(gap) < 0.001 and absf(_speed[i]) < 0.01:
			continue
		_speed[i] += (gap * SPRING_K - _speed[i] * SPRING_DAMP) * dt
		_hot[i] = clampf(_hot[i] + _speed[i] * dt, -0.1, 1.25)
		moving = true
	if moving:
		queue_redraw()


## Aim with the left stick or the mouse (like the item wheel): the entry in that
## direction takes the focus. The mouse only aims while it is over the band.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _hot.is_empty():
		return
	var aim := Vector2.ZERO
	if event is InputEventJoypadMotion:
		var device: int = event.device
		aim = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if aim.length() < 0.5:
			return
	elif event is InputEventMouseMotion:
		aim = (make_input_local(event) as InputEventMouseMotion).position - size * 0.5
		var band: Vector2 = get_band()
		if aim.length() < band.x or aim.length() > band.y + _thickness() * (RingBand.POP_SHIFT + RingBand.POP_GROW) + 8.0:
			return
	else:
		return
	var buttons := get_buttons()
	var target: Button = buttons[RingBand.segment_at(aim, buttons.size(), deg_to_rad(start_angle))]
	if not target.has_focus():
		target.grab_focus()


func _draw() -> void:
	var buttons := get_buttons()
	var count: int = buttons.size()
	if count == 0:
		return
	var center: Vector2 = size * 0.5
	var band: Vector2 = get_band()
	var span: float = TAU / count
	# Idle segments first, so a popped one (and its glow) is drawn over its neighbours.
	var order: Array = range(count)
	order.sort_custom(func(a: int, b: int) -> bool: return _hot[a] < _hot[b])
	for i: int in order:
		var angle: float = RingBand.mid_angle(i, count, deg_to_rad(start_angle))
		var hot: float = _hot[i]
		var tint: Color = tints[i] if i < tints.size() else Palette.TEXT_MUTED
		RingBand.draw_segment(self, center, band.x, band.y, angle, span, tint, hot)
		var at: Vector2 = RingBand.segment_center(center, band.x, band.y, angle, hot)
		var icon_r: float = _thickness() * 0.2 * (1.0 + 0.1 * clampf(hot, 0.0, 1.0))
		var col: Color = Palette.TEXT_MUTED.lerp(Palette.TEXT, clampf(hot, 0.0, 1.0))
		_draw_icon(at, icon_r, col, i)


## Simple flat icons centred on [param c], of radius about [param r].
func _draw_icon(c: Vector2, r: float, col: Color, index: int) -> void:
	if index >= icons.size():
		return
	var dark := Color(Palette.OUTLINE, 0.9)
	match icons[index]:
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.7), c + Vector2(r * 0.8, 0), c + Vector2(-r * 0.55, r * 0.7)]), col)
		"gear":
			for k in 8:
				var a: float = k * TAU / 8.0
				draw_circle(c + Vector2.from_angle(a) * r * 0.8, r * 0.22, col, true, -1.0, true)
			draw_circle(c, r * 0.72, col, true, -1.0, true)
			draw_circle(c, r * 0.28, dark, true, -1.0, true)
		"pad":
			var body := Rect2(c - Vector2(r * 0.95, r * 0.5), Vector2(r * 1.9, r * 1.05))
			var box := StyleBoxFlat.new()
			box.bg_color = col
			box.set_corner_radius_all(int(r * 0.45))
			draw_style_box(box, body)
			draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.08), Vector2(r * 0.46, r * 0.16)), dark)
			draw_rect(Rect2(c + Vector2(-r * 0.53, -r * 0.23), Vector2(r * 0.16, r * 0.46)), dark)
			draw_circle(c + Vector2(r * 0.42, -r * 0.08), r * 0.13, dark, true, -1.0, true)
			draw_circle(c + Vector2(r * 0.62, r * 0.12), r * 0.13, dark, true, -1.0, true)
		"exit":
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(-r * 0.8, r * 0.8), c + Vector2(0, r * 0.8)]), col, r * 0.18, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.14), c + Vector2(r * 0.35, -r * 0.14), c + Vector2(r * 0.35, -r * 0.42), c + Vector2(r * 0.9, 0), c + Vector2(r * 0.35, r * 0.42), c + Vector2(r * 0.35, r * 0.14), c + Vector2(-r * 0.25, r * 0.14)]), col)
		"save":
			draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.8), Vector2(r * 1.6, r * 1.6)), col)
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.8), Vector2(r * 0.8, r * 0.55)), dark)
			draw_rect(Rect2(c + Vector2(r * 0.12, -r * 0.7), Vector2(r * 0.2, r * 0.35)), col)
		"home":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.95, -r * 0.05), c + Vector2(r * 0.65, -r * 0.05), c + Vector2(r * 0.65, r * 0.8), c + Vector2(-r * 0.65, r * 0.8), c + Vector2(-r * 0.65, -r * 0.05), c + Vector2(-r * 0.95, -r * 0.05)]), col)
			draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.55)), dark)
		"sound":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.4, -r * 0.3), c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.1, r * 0.8), c + Vector2(-r * 0.4, r * 0.3), c + Vector2(-r * 0.85, r * 0.3)]), col)
			for k: float in [0.45, 0.8]:
				draw_arc(c + Vector2(r * 0.15, 0), r * k, -0.9, 0.9, 10, col, r * 0.14, true)
		"display":
			var screen := StyleBoxFlat.new()
			screen.bg_color = col
			screen.set_corner_radius_all(int(r * 0.15))
			draw_style_box(screen, Rect2(c - Vector2(r * 0.95, r * 0.7), Vector2(r * 1.9, r * 1.2)))
			draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.56), Vector2(r * 1.6, r * 0.92)), dark)
			draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.6), Vector2(r * 0.8, r * 0.16)), col)
		"access":
			draw_circle(c + Vector2(0, -r * 0.62), r * 0.2, col, true, -1.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.25), c + Vector2(r * 0.75, -r * 0.25)]), col, r * 0.18, true)
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.25), c + Vector2(0, r * 0.2)]), col, r * 0.2, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, r * 0.85), c + Vector2(0, r * 0.2), c + Vector2(r * 0.45, r * 0.85)]), col, r * 0.18, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_layout()


func _get_minimum_size() -> Vector2:
	# The band without the pop: the pop may reach past it, so the ring never grows the
	# panel it sits in.
	return Vector2.ONE * get_band().y * 2.0


func _layout() -> void:
	queue_redraw()
	var center: Vector2 = size * 0.5
	var band: Vector2 = get_band()
	var buttons := get_buttons()
	var count: int = buttons.size()
	var side: float = _thickness() * 0.8
	for i in count:
		var angle: float = RingBand.mid_angle(i, count, deg_to_rad(start_angle))
		var p: Vector2 = RingBand.segment_center(center, band.x, band.y, angle, 0.0)
		var rect := Rect2(p - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		fit_child_in_rect(buttons[i], rect)
		# The whole segment is the click area (the rect only marks its middle).
		if "hit_polygon" in buttons[i]:
			var hit: PackedVector2Array = RingBand.outline(center, band.x, band.y, angle, TAU / count)
			for k in hit.size():
				hit[k] -= rect.position
			buttons[i].hit_polygon = hit
	if _caption == null:
		return
	# Caption and detail as one tight block, centred in the hole of the band.
	var width: float = maxf(band.x * 2.0 * 0.82, 120.0)
	# A long name shrinks to fit on one line instead of breaking mid-word.
	var font: Font = _caption.get_theme_font(&"font")
	var fit_size: int = caption_size
	while fit_size > MIN_CAPTION_SIZE and font.get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit_size).x > width - 8.0:
		fit_size -= 1
	_caption.add_theme_font_size_override(&"font_size", fit_size)
	var caption_h: float = _text_height(_caption, width)
	var detail_h: float = _text_height(_detail, width) if not _detail.text.is_empty() else 0.0
	var gap: float = TEXT_GAP if detail_h > 0.0 else 0.0
	var top: float = center.y - (caption_h + gap + detail_h) * 0.5
	fit_child_in_rect(_caption, Rect2(center.x - width * 0.5, top - CAPTION_PAD, width, caption_h + CAPTION_PAD))
	fit_child_in_rect(_detail, Rect2(center.x - width * 0.5, top + caption_h + gap, width, maxf(detail_h, 1.0)))


## Height of [param label]'s text wrapped at [param width], as the Label itself wraps it.
func _text_height(label: Label, width: float) -> float:
	label.size = Vector2(width, label.size.y)
	var lines: int = maxi(label.get_line_count(), 1)
	return label.get_line_height() * lines + label.get_theme_constant(&"line_spacing") * (lines - 1)
