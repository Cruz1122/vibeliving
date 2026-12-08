extends Container
## Ring menu (concept B, user and team, 7/12): a round see-through disc with the
## menu's own Buttons (its children) on a circle around it, each over a glass figure of the quick access
## (hud/scripts/hud_quick_shape.gd). The figure follows the distance to the selected
## button like the quick slots: circle, heptagon, hexagon, pentagon, rhombus, and it
## morphs when the selection moves. The selected figure grows. The middle of the ring
## names the selected entry and what it does. Selection = focus, so keyboard, mouse
## (hover) and gamepad (D-pad or stick, ✕ to accept) work as with any Button. Right
## and down go forward, left and up go back, around the ring.
## Usage: put the Buttons inside (JuicyButton with glass = true), fill [member tints]
## and [member details] in the same order.

const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Radius of the circle the figures sit on (x = y keeps it a circle).
@export var radius: Vector2 = Vector2(190, 190)
## Radius of the translucent disc behind (0 = no disc).
@export var disc_radius: float = 285.0
## Down/up also walk the ring (pause). Off: down and up are left to the layout, so a
## button under the ring (the options' Volver) can be reached.
@export var vertical_wrap: bool = true
## Side of a figure, and the growth of the selected one.
@export var shape_side: float = 190.0
@export var selected_grow: float = 1.12
## Angle of the first entry (degrees, 0 = right, clockwise); the rest follow evenly.
@export var start_angle: float = -90.0
## Glass tint of each entry, in order.
@export var tints: Array[Color] = []
## Line under the name in the middle of the ring, per entry.
@export var details: PackedStringArray = PackedStringArray()
## Icon drawn inside each figure, in order: play, gear, pad, exit, sound, display,
## access. The button's own text is hidden (it names the entry outside the ring).
@export var icons: PackedStringArray = PackedStringArray()
## Font size of the names outside the ring.
@export var label_size: int = 28
## Font sizes of the middle caption.
@export var caption_size: int = 34
@export var detail_size: int = 20

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		for shape in _shapes:
			shape.reduce_motion = value

var _shapes: Array = []
var _selected: int = 0
var _caption: Label
var _detail: Label
var _icons: Array[Control] = []
var _labels: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var buttons := get_buttons()
	for i in buttons.size():
		var shape: Control = QuickShape.new()
		shape.name = "Shape%d" % i
		shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shape.tint = tints[i] if i < tints.size() else Palette.TEXT_MUTED
		shape.spin_direction = 1.0 if i % 2 == 0 else -1.0
		add_child(shape)
		move_child(shape, i)
		_shapes.append(shape)
		var button: Button = buttons[i]
		button.focus_entered.connect(_select.bind(i))
		# The figure is the button: its text stays (for screen readers and tests) but is
		# drawn outside the ring by a label; the icon goes inside the figure.
		for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color", &"font_outline_color"]:
			button.add_theme_color_override(state, Color(0, 0, 0, 0))
		button.custom_minimum_size = Vector2.ONE * shape_side * 0.82
		button.add_theme_font_size_override(&"font_size", 18)
		var focus := button.get_theme_stylebox(&"focus").duplicate() as StyleBoxFlat
		if focus != null:
			focus.set_corner_radius_all(999)
			button.add_theme_stylebox_override(&"focus", focus)
		var icon := Control.new()
		icon.name = "Icon%d" % i
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.draw.connect(_draw_icon.bind(icon, i))
		add_child(icon)
		_icons.append(icon)
		var label := Label.new()
		label.name = "Name%d" % i
		label.text = button.text
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", label_size)
		label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
		label.add_theme_constant_override(&"outline_size", 6)
		add_child(label)
		_labels.append(label)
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
	_detail = _make_label("Detail", detail_size, Palette.TEXT_MUTED)
	_select(0, false)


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


## Figure kind (hud_quick_shape.gd Kind) of entry [param index] (tests).
func get_shape_kind(index: int) -> int:
	return _shapes[index].kind


## Text in the middle of the ring (tests).
func get_caption() -> String:
	return _caption.text


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if label_name == "Caption":
		label.theme_type_variation = &"BoldLabel"
	add_child(label)
	return label


func _select(index: int, animate: bool = true) -> void:
	_selected = index
	var count: int = _shapes.size()
	for i in count:
		var d: int = absi(i - index)
		d = mini(d, count - d)
		_shapes[i].set_kind(mini(d, 4) as QuickShape.Kind, animate and not reduce_motion)
		_shapes[i].selected = d == 0
		if i < _labels.size():
			_labels[i].add_theme_color_override(&"font_color", Palette.TEXT if d == 0 else Palette.TEXT_MUTED)
			_labels[i].theme_type_variation = &"BoldLabel" if d == 0 else &""
			_icons[i].queue_redraw()
	var buttons := get_buttons()
	if index < buttons.size():
		_caption.text = buttons[index].text
		_detail.text = details[index] if index < details.size() else ""
		var tint: Color = tints[index] if index < tints.size() else Palette.TEXT
		_caption.add_theme_color_override(&"font_color", Palette.TEXT)
		_caption.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
		_caption.add_theme_constant_override(&"outline_size", 8)
	queue_sort()


## Aim with the left stick or the mouse (like the item wheel): the entry in that
## direction takes the focus. The mouse only aims while it is over the disc.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _shapes.is_empty():
		return
	var aim := Vector2.ZERO
	if event is InputEventJoypadMotion:
		var device: int = event.device
		aim = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if aim.length() < 0.5:
			return
	elif event is InputEventMouseMotion:
		aim = get_local_mouse_position() - size * 0.5
		if aim.length() < radius.x * 0.45 or aim.length() > disc_radius:
			return
	else:
		return
	var best: int = 0
	var best_dot: float = -2.0
	for i in get_buttons().size():
		var d: float = _offset(i).normalized().dot(aim.normalized())
		if d > best_dot:
			best_dot = d
			best = i
	var target: Button = get_buttons()[best]
	if not target.has_focus():
		target.grab_focus()


## Simple flat icons, light on the selected figure and muted on the rest.
func _draw_icon(icon: Control, index: int) -> void:
	if index >= icons.size():
		return
	var c: Vector2 = icon.size * 0.5
	var r: float = icon.size.x * 0.24
	var col: Color = Palette.TEXT if index == _selected else Palette.TEXT_MUTED
	var dark := Color(Palette.OUTLINE, 0.9)
	match icons[index]:
		"play":
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.7), c + Vector2(r * 0.8, 0), c + Vector2(-r * 0.55, r * 0.7)]), col)
		"gear":
			for k in 8:
				var a: float = k * TAU / 8.0
				icon.draw_circle(c + Vector2.from_angle(a) * r * 0.8, r * 0.22, col, true, -1.0, true)
			icon.draw_circle(c, r * 0.72, col, true, -1.0, true)
			icon.draw_circle(c, r * 0.28, dark, true, -1.0, true)
		"pad":
			var body := Rect2(c - Vector2(r * 0.95, r * 0.5), Vector2(r * 1.9, r * 1.05))
			var box := StyleBoxFlat.new()
			box.bg_color = col
			box.set_corner_radius_all(int(r * 0.45))
			icon.draw_style_box(box, body)
			icon.draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.08), Vector2(r * 0.46, r * 0.16)), dark)
			icon.draw_rect(Rect2(c + Vector2(-r * 0.53, -r * 0.23), Vector2(r * 0.16, r * 0.46)), dark)
			icon.draw_circle(c + Vector2(r * 0.42, -r * 0.08), r * 0.13, dark, true, -1.0, true)
			icon.draw_circle(c + Vector2(r * 0.62, r * 0.12), r * 0.13, dark, true, -1.0, true)
		"exit":
			icon.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(-r * 0.8, r * 0.8), c + Vector2(0, r * 0.8)]), col, r * 0.18, true)
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.14), c + Vector2(r * 0.35, -r * 0.14), c + Vector2(r * 0.35, -r * 0.42), c + Vector2(r * 0.9, 0), c + Vector2(r * 0.35, r * 0.42), c + Vector2(r * 0.35, r * 0.14), c + Vector2(-r * 0.25, r * 0.14)]), col)
		"save":
			icon.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.8), Vector2(r * 1.6, r * 1.6)), col)
			icon.draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.8), Vector2(r * 0.8, r * 0.55)), dark)
			icon.draw_rect(Rect2(c + Vector2(r * 0.12, -r * 0.7), Vector2(r * 0.2, r * 0.35)), col)
		"home":
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.95, -r * 0.05), c + Vector2(r * 0.65, -r * 0.05), c + Vector2(r * 0.65, r * 0.8), c + Vector2(-r * 0.65, r * 0.8), c + Vector2(-r * 0.65, -r * 0.05), c + Vector2(-r * 0.95, -r * 0.05)]), col)
			icon.draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.55)), dark)
		"sound":
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.4, -r * 0.3), c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.1, r * 0.8), c + Vector2(-r * 0.4, r * 0.3), c + Vector2(-r * 0.85, r * 0.3)]), col)
			for k: float in [0.45, 0.8]:
				icon.draw_arc(c + Vector2(r * 0.15, 0), r * k, -0.9, 0.9, 10, col, r * 0.14, true)
		"display":
			var screen := StyleBoxFlat.new()
			screen.bg_color = col
			screen.set_corner_radius_all(int(r * 0.15))
			icon.draw_style_box(screen, Rect2(c - Vector2(r * 0.95, r * 0.7), Vector2(r * 1.9, r * 1.2)))
			icon.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.56), Vector2(r * 1.6, r * 0.92)), dark)
			icon.draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.6), Vector2(r * 0.8, r * 0.16)), col)
		"access":
			icon.draw_circle(c + Vector2(0, -r * 0.62), r * 0.2, col, true, -1.0, true)
			icon.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.25), c + Vector2(r * 0.75, -r * 0.25)]), col, r * 0.18, true)
			icon.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.25), c + Vector2(0, r * 0.2)]), col, r * 0.2, true)
			icon.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, r * 0.85), c + Vector2(0, r * 0.2), c + Vector2(r * 0.45, r * 0.85)]), col, r * 0.18, true)


func _draw() -> void:
	if disc_radius <= 0.0:
		return
	var center: Vector2 = size * 0.5
	draw_circle(center, disc_radius, Color(Palette.HUD_PANEL, 0.62), true, -1.0, true)
	draw_arc(center, disc_radius, 0.0, TAU, 96, Color(Palette.TEXT, 0.18), 2.0, true)
	draw_arc(center, radius.x, 0.0, TAU, 96, Color(Palette.TEXT, 0.07), 2.0, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_layout()


func _get_minimum_size() -> Vector2:
	var reach: Vector2 = _offset(0).abs()
	for i in get_buttons().size():
		reach = reach.max(_offset(i).abs())
	# Small on purpose: the disc and the names may reach past it, so the ring never
	# grows the panel it sits in.
	return reach * 2.0 + Vector2.ONE * shape_side


func _offset(index: int) -> Vector2:
	var count: int = maxi(get_buttons().size(), 1)
	var a: float = deg_to_rad(start_angle + 360.0 * index / count)
	return Vector2(cos(a) * radius.x, sin(a) * radius.y)


func _layout() -> void:
	queue_redraw()
	var center: Vector2 = size * 0.5
	var buttons := get_buttons()
	for i in buttons.size():
		var p: Vector2 = center + _offset(i)
		var side: float = shape_side * (selected_grow if i == _selected else 1.0)
		if i < _shapes.size():
			fit_child_in_rect(_shapes[i], Rect2(p - Vector2.ONE * side * 0.5, Vector2.ONE * side))
		var button_size: Vector2 = Vector2.ONE * side * 0.82
		fit_child_in_rect(buttons[i], Rect2(p - button_size * 0.5, button_size))
		if i < _icons.size():
			fit_child_in_rect(_icons[i], Rect2(p - Vector2.ONE * side * 0.5, Vector2.ONE * side))
			var dir: Vector2 = _offset(i).normalized()
			var label_size_px: Vector2 = Vector2(260, label_size * 1.6)
			var at: Vector2 = center + dir * (radius.x + shape_side * 0.5 + label_size * 1.2)
			if absf(dir.x) > 0.3:
				at.x += dir.x * label_size_px.x * 0.35
			fit_child_in_rect(_labels[i], Rect2(at - label_size_px * 0.5, label_size_px))
	if _caption == null:
		return
	var free_width: float = maxf(radius.x * 2.0 - shape_side * 1.05, 200.0)
	var caption_height: float = caption_size * 1.5
	fit_child_in_rect(_caption, Rect2(center - Vector2(free_width * 0.5, caption_height), Vector2(free_width, caption_height)))
	fit_child_in_rect(_detail, Rect2(center - Vector2(free_width * 0.5, 0), Vector2(free_width, detail_size * 4.5)))
