extends Container
## Options page layout (user, 7/12 redesign: "no round pieces, a layout of its own"):
## every setting sits on a glass "blade", a long figure with one pointed end, and the
## blades hang off a zigzag spine of small glass rhombi down the left side. Odd blades
## are pushed right by INDENT, so the column reads as a zipper instead of a flat list.
## The children are taken in groups of [member group_size], one group per blade, and
## stay direct children (the options tests reach them by name):
##   - stacked (sliders): caption | value on top, the slider across the blade below.
##   - row (remap): the first child takes the free width, the rest keep their minimum.
##   - group_size 1: the child fills the blade.
## The blade holding the focus lights up and its rivet morphs from a rhombus into a
## hexagon (the quick access figures, hud_quick_shape.gd). play_entrance() slides the
## blades in one after another. Neither animation moves the layout: the entrance only
## offsets the children and fades them, and the minimum size never depends on it.

const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Depth of the pointed end, and the room left for the spine.
const TIP: float = 20.0
const SPINE: float = 18.0
## Odd blades start this much further right (the zigzag of the spine).
const INDENT: float = 16.0
const PAD_TIP: float = 14.0
const PAD_END: float = 18.0
const CUT: float = 10.0
const STACK_GAP: float = 2.0
const ROW_GAP: float = 12.0
const RIVET: float = 7.0
const ENTRANCE_TIME: float = 0.3
const ENTRANCE_STEP: float = 0.05
const ENTRANCE_SLIDE: float = 36.0
const HEAT_SPEED: float = 14.0

## Children per blade.
@export var group_size: int = 1
## Groups of three: caption and value on one line, the slider under them.
@export var stacked: bool = false
## Colour of the blades (the category of the page).
@export var tint: Color = Palette.TEXT_MUTED:
	set(value):
		tint = value
		queue_redraw()
## Every blade is at least this wide, so the lists of one page line up.
@export var blade_width: float = 0.0
@export var gap: float = 8.0
## Position of the first blade in the page's zigzag, when a page has several lists.
@export var first_index: int = 0
## Off: every blade starts at the same x (tables whose columns must line up).
@export var zigzag: bool = true
@export var pad_top: float = 8.0
@export var pad_bottom: float = 10.0

var reduce_motion: bool = false

var _heat: PackedFloat32Array = PackedFloat32Array()
var _reveal: PackedFloat32Array = PackedFloat32Array()
var _entrance_time: float = -1.0
var _entrance_first: int = 0
var _rects: Array[Rect2] = []
var _base_x: Dictionary = {}  # child -> laid-out x, before the entrance offset


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	set_process(false)


## Left and right room around the content of a blade (headers of a table line up with it).
static func content_margins() -> Vector2:
	return Vector2(SPINE + TIP + PAD_TIP, PAD_END + INDENT)


## Number of blades (one per complete group of children).
func get_blade_count() -> int:
	return get_child_count() / maxi(group_size, 1)


## Blade [param index] in local coordinates, without the entrance offset.
func get_blade_rect(index: int) -> Rect2:
	return _rects[index] if index >= 0 and index < _rects.size() else Rect2()


## 0 (resting) to 1 (holds the focus) for blade [param index].
func get_heat(index: int) -> float:
	return _heat[index] if index >= 0 and index < _heat.size() else 0.0


## True while the blades are still sliding in.
func is_entering() -> bool:
	return _entrance_time >= 0.0


## Slides the blades in one after another; the list waits [member first_index] steps,
## so several lists of one page enter as a single cascade.
func play_entrance() -> void:
	_ensure_arrays()
	if reduce_motion or not is_inside_tree():
		finish_entrance()
		return
	_entrance_first = first_index
	_entrance_time = 0.0
	_reveal.fill(0.0)
	_apply_reveal()
	set_process(true)


## Puts every blade at its final place at once.
func finish_entrance() -> void:
	_ensure_arrays()
	_entrance_time = -1.0
	_reveal.fill(1.0)
	_apply_reveal()


func _get_minimum_size() -> Vector2:
	var width: float = 0.0
	var height: float = 0.0
	var count: int = get_blade_count()
	for i in count:
		var content: Vector2 = _content_minimum(i)
		width = maxf(width, maxf(content.x + TIP + PAD_TIP + PAD_END, blade_width))
		height += content.y + pad_top + pad_bottom
	if count > 0:
		height += gap * (count - 1)
		width += SPINE + INDENT
	return Vector2(width, height)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_ensure_arrays()
		_layout_rects()
		_place_children()
		_apply_reveal()
		_link_focus()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		finish_entrance()


func _process(delta: float) -> void:
	var busy: bool = false
	if _entrance_time >= 0.0:
		_entrance_time += delta
		var done: bool = true
		for i in _reveal.size():
			var t: float = clampf((_entrance_time - (i + _entrance_first) * ENTRANCE_STEP) / ENTRANCE_TIME, 0.0, 1.0)
			_reveal[i] = t
			done = done and t >= 1.0
		if done:
			_entrance_time = -1.0
		else:
			busy = true
		_apply_reveal()
	var focus_blade: int = _focused_blade()
	for i in _heat.size():
		var target: float = 1.0 if i == focus_blade else 0.0
		if reduce_motion:
			_heat[i] = target
		elif _heat[i] != target:
			var next: float = lerpf(_heat[i], target, minf(1.0, delta * HEAT_SPEED))
			_heat[i] = target if absf(next - target) < 0.01 else next
			busy = true
	queue_redraw()
	if not busy:
		set_process(false)


func _draw() -> void:
	if _rects.is_empty() or size.x < 4.0:
		return
	# The spine: a thin zigzag joining the rivets at the tips of the blades.
	var spine := PackedVector2Array()
	for i in _rects.size():
		spine.append(_tip(i))
	if spine.size() >= 2:
		draw_polyline(spine, Color(tint.lightened(0.2), 0.35), 2.0, true)
	for i in _rects.size():
		_draw_blade(i)


func _draw_blade(i: int) -> void:
	var heat: float = _heat[i] if i < _heat.size() else 0.0
	var reveal: float = _eased(i)
	var outline: PackedVector2Array = _blade_outline(i)
	if outline.size() < 3 or Geometry2D.triangulate_polygon(outline).is_empty():
		return
	var alpha: float = reveal
	draw_colored_polygon(outline, Color(Palette.HUD_PANEL.lerp(tint.darkened(0.6), 0.25), 0.55 * alpha))
	draw_colored_polygon(outline, Color(tint, (0.07 + 0.1 * heat) * alpha))
	# Soft sheen over the upper half, as on the HUD glass.
	var rect: Rect2 = _shifted_rect(i)
	var sheen := Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45))
	for part in Geometry2D.intersect_polygons(outline, _rect_points(sheen)):
		if part.size() >= 3:
			draw_colored_polygon(part, Color(1, 1, 1, 0.035 * alpha))
	var closed := outline.duplicate()
	closed.append(outline[0])
	if heat > 0.01:
		draw_polyline(closed, Color(tint.lightened(0.3), 0.25 * heat * alpha), 6.0, true)
	var rim := Color(tint.lightened(0.3 + 0.2 * heat), (0.32 + 0.6 * heat) * alpha)
	draw_polyline(closed, rim, 2.0, true)
	_draw_rivet(i, heat, alpha)


## The small glass figure at the tip: a rhombus at rest, a hexagon when focused.
func _draw_rivet(i: int, heat: float, alpha: float) -> void:
	var center: Vector2 = _tip(i)
	var from: PackedFloat32Array = QuickShape.radii_of(QuickShape.Kind.RHOMBUS)
	var to: PackedFloat32Array = QuickShape.radii_of(QuickShape.Kind.HEXAGON)
	var radius: float = RIVET * (1.0 + 0.45 * heat)
	var points := PackedVector2Array()
	var samples: int = from.size()
	for k in range(0, samples, 4):
		var angle: float = TAU * k / samples
		points.append(center + Vector2.from_angle(angle) * lerpf(from[k], to[k], heat) * radius)
	draw_colored_polygon(points, Color(tint.lerp(Palette.TEXT, 0.25 * heat), (0.55 + 0.4 * heat) * alpha))
	points.append(points[0])
	draw_polyline(points, Color(Palette.TEXT, (0.5 + 0.5 * heat) * alpha), 1.5, true)


func _blade_outline(i: int) -> PackedVector2Array:
	var r: Rect2 = _shifted_rect(i)
	if r.size.x < TIP * 2.0 or r.size.y < 8.0:
		return PackedVector2Array()
	var x0: float = r.position.x
	var x1: float = r.end.x
	var y0: float = r.position.y
	var y1: float = r.end.y
	var cut: float = minf(CUT, r.size.y * 0.3)
	return PackedVector2Array([
		Vector2(x0, y0 + r.size.y * 0.5), Vector2(x0 + TIP, y0), Vector2(x1 - cut, y0),
		Vector2(x1, y0 + cut), Vector2(x1, y1 - cut), Vector2(x1 - cut, y1), Vector2(x0 + TIP, y1),
	])


func _tip(i: int) -> Vector2:
	var r: Rect2 = _shifted_rect(i)
	return Vector2(r.position.x, r.get_center().y)


func _rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _ensure_arrays() -> void:
	var count: int = get_blade_count()
	if _heat.size() != count:
		_heat.resize(count)
		_heat.fill(0.0)
	if _reveal.size() != count:
		_reveal.resize(count)
		_reveal.fill(1.0)


func _eased(i: int) -> float:
	var t: float = _reveal[i] if i < _reveal.size() else 1.0
	return ease(t, 0.4)


func _shifted_rect(i: int) -> Rect2:
	var r: Rect2 = _rects[i]
	r.position.x -= (1.0 - _eased(i)) * ENTRANCE_SLIDE
	return r


func _layout_rects() -> void:
	_rects.clear()
	var y: float = 0.0
	for i in get_blade_count():
		var content: Vector2 = _content_minimum(i)
		var h: float = content.y + pad_top + pad_bottom
		var x: float = SPINE + (INDENT if zigzag and (i + first_index) % 2 == 1 else 0.0)
		_rects.append(Rect2(x, y, size.x - SPINE - INDENT, h))
		y += h + gap


func _place_children() -> void:
	if _rects.size() != get_blade_count():
		return
	_base_x.clear()
	for i in _rects.size():
		var blade: Rect2 = _rects[i]
		var inner := Rect2(blade.position + Vector2(TIP + PAD_TIP, pad_top),
			blade.size - Vector2(TIP + PAD_TIP + PAD_END, pad_top + pad_bottom))
		var group: Array[Control] = _group(i)
		if stacked and group.size() >= 3:
			var caption: Control = group[0]
			var slider: Control = group[1]
			var value: Control = group[2]
			var top: float = maxf(caption.get_combined_minimum_size().y, value.get_combined_minimum_size().y)
			var value_w: float = value.get_combined_minimum_size().x
			fit_child_in_rect(caption, Rect2(inner.position, Vector2(inner.size.x - value_w, top)))
			fit_child_in_rect(value, Rect2(Vector2(inner.end.x - value_w, inner.position.y), Vector2(value_w, top)))
			var slider_h: float = slider.get_combined_minimum_size().y
			fit_child_in_rect(slider, Rect2(Vector2(inner.position.x, inner.position.y + top + STACK_GAP), Vector2(inner.size.x, slider_h)))
		elif group.size() == 1:
			fit_child_in_rect(group[0], inner)
		else:
			var fixed: float = 0.0
			for k in range(1, group.size()):
				fixed += group[k].get_combined_minimum_size().x + ROW_GAP
			var x: float = inner.position.x
			for k in group.size():
				var w: float = inner.size.x - fixed if k == 0 else group[k].get_combined_minimum_size().x
				var h: float = group[k].get_combined_minimum_size().y
				fit_child_in_rect(group[k], Rect2(Vector2(x, inner.position.y + (inner.size.y - h) * 0.5), Vector2(w, h)))
				x += w + ROW_GAP
		for child in group:
			_base_x[child] = child.position.x


## The entrance only slides and fades the laid-out children: fitting them again every
## frame would reset their scale (the focus pop of the buttons).
func _apply_reveal() -> void:
	if _rects.size() != get_blade_count():
		return
	for i in _rects.size():
		var offset: float = (1.0 - _eased(i)) * ENTRANCE_SLIDE
		for child in _group(i):
			if _base_x.has(child):
				child.position.x = _base_x[child] - offset
			child.modulate.a = _eased(i)
	queue_redraw()


## Down and up walk the blades in order (sliders keep left and right for their value);
## from a row of buttons the nearest one in the next blade is chosen.
func _link_focus() -> void:
	var blades: Array = []
	for i in _rects.size():
		var focusable: Array[Control] = []
		for child in _group(i):
			if child.focus_mode == Control.FOCUS_ALL and child.visible:
				focusable.append(child)
			for inner: Node in child.find_children("*", "Control", true, false):
				var control := inner as Control
				if control.focus_mode == Control.FOCUS_ALL and control.visible:
					focusable.append(control)
		blades.append(focusable)
	for i in blades.size():
		for control: Control in blades[i]:
			if i + 1 < blades.size() and not (blades[i + 1] as Array).is_empty():
				control.focus_neighbor_bottom = control.get_path_to(_nearest(control, blades[i + 1]))
			if i > 0 and not (blades[i - 1] as Array).is_empty():
				control.focus_neighbor_top = control.get_path_to(_nearest(control, blades[i - 1]))


func _nearest(from: Control, candidates: Array) -> Control:
	var best: Control = candidates[0]
	var best_d: float = INF
	var x: float = from.global_position.x + from.size.x * 0.5
	for candidate: Control in candidates:
		var d: float = absf(candidate.global_position.x + candidate.size.x * 0.5 - x)
		if d < best_d:
			best_d = d
			best = candidate
	return best


func _group(i: int) -> Array[Control]:
	var out: Array[Control] = []
	var n: int = maxi(group_size, 1)
	for k in n:
		var child := get_child(i * n + k) as Control
		if child != null:
			out.append(child)
	return out


func _content_minimum(i: int) -> Vector2:
	var group: Array[Control] = _group(i)
	if stacked and group.size() >= 3:
		var caption: Vector2 = group[0].get_combined_minimum_size()
		var slider: Vector2 = group[1].get_combined_minimum_size()
		var value: Vector2 = group[2].get_combined_minimum_size()
		return Vector2(maxf(caption.x + ROW_GAP + value.x, slider.x), maxf(caption.y, value.y) + STACK_GAP + slider.y)
	var out := Vector2.ZERO
	for child in group:
		var m: Vector2 = child.get_combined_minimum_size()
		out.x += m.x
		out.y = maxf(out.y, m.y)
	out.x += ROW_GAP * maxi(group.size() - 1, 0)
	return out


func _focused_blade() -> int:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused == null or not is_ancestor_of(focused):
		return -1
	for i in _rects.size():
		for child in _group(i):
			if child == focused or child.is_ancestor_of(focused):
				return i
	return -1


func _on_focus_changed(_control: Control) -> void:
	if is_visible_in_tree():
		set_process(true)


## Glass scroll bar for a scroll of blades: a thin dark track and a tinted grabber with
## straight cut corners (no round pills).
static func style_scroll(scroll: ScrollContainer, bar_tint: Color) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.07, 0.05, 0.12, 0.6)
	track.set_corner_radius_all(4)
	track.corner_detail = 1
	track.content_margin_left = 5.0
	track.content_margin_right = 5.0
	bar.add_theme_stylebox_override(&"scroll", track)
	bar.add_theme_stylebox_override(&"scroll_focus", track)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		var lit: float = 0.0 if state == &"grabber" else 0.2
		grab.bg_color = Color(bar_tint.lightened(lit), 0.75)
		grab.border_color = Color(bar_tint.lightened(0.4 + lit), 0.9)
		grab.set_border_width_all(1)
		grab.set_corner_radius_all(5)
		grab.corner_detail = 1
		bar.add_theme_stylebox_override(state, grab)
