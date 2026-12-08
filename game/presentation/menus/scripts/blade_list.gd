extends Container
## Options page layout (7/12 redesign, plain revision 8/12): the settings of a page in
## one column with one content grid, so every caption, track, value column and
## selector of a page lines up exactly. The team asked for the settings without the
## old blades; with [member cells] each row instead sits in the same quiet glass cell
## (and padding) as the on/off rows, so a page has one row style.
## The children are taken in groups of [member group_size], one group per row, and
## stay direct children (the options tests reach them by name):
##   - stacked (sliders): caption | value on top, the slider across the row below.
##   - row (remap): the first child takes the free width, the rest keep their minimum.
##   - group_size 1: the child fills the row.
## play_entrance() slides the rows in one after another. It never moves the layout:
## the entrance only offsets the children and fades them, and the minimum size never
## depends on it.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const STACK_GAP: float = 4.0
const ROW_GAP: float = 12.0
const ENTRANCE_TIME: float = 0.3
const ENTRANCE_STEP: float = 0.05
const ENTRANCE_SLIDE: float = 22.0
## Horizontal room inside a row cell; matches the on/off rows' title inset.
const CELL_PAD_X: float = 18.0
const CELL_RADIUS: int = 10

## Children per blade.
@export var group_size: int = 1
## Groups of three: caption and value on one line, the slider under them.
@export var stacked: bool = false
## Every row is at least this wide, so the lists of one page line up.
@export var blade_width: float = 0.0
@export var gap: float = 8.0
## Position of the first blade in the page's cascade, when a page has several lists.
@export var first_index: int = 0
## Draws a quiet glass cell behind every row (the slider rows), padded like the
## on/off rows, which are buttons that draw their own cell.
@export var cells: bool = false:
	set(value):
		cells = value
		update_minimum_size()
		queue_sort()
@export var pad_top: float = 10.0
@export var pad_bottom: float = 12.0
## Gap between the children of a row blade (two settings side by side).
@export var row_gap: float = ROW_GAP

var reduce_motion: bool = false

var _reveal: PackedFloat32Array = PackedFloat32Array()
var _entrance_time: float = -1.0
var _entrance_first: int = 0
var _rects: Array[Rect2] = []
var _base_x: Dictionary = {}  # child -> laid-out x, before the entrance offset


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(false)


## Left and right room around the content of a row (headers of a table line up with
## it). Rows have no container any more, so the content starts at the edge.
static func content_margins() -> Vector2:
	return Vector2.ZERO


## Number of blades (one per complete group of children).
func get_blade_count() -> int:
	return get_child_count() / maxi(group_size, 1)


## Blade [param index] in local coordinates, without the entrance offset.
func get_blade_rect(index: int) -> Rect2:
	return _rects[index] if index >= 0 and index < _rects.size() else Rect2()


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
		width = maxf(width, maxf(content.x + _pad_x() * 2.0, blade_width))
		height += content.y + pad_top + pad_bottom
	if count > 0:
		height += gap * (count - 1)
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
	if not busy:
		set_process(false)


func _draw() -> void:
	if not cells or _rects.size() != get_blade_count():
		return
	for i in _rects.size():
		var alpha: float = _eased(i)
		if alpha <= 0.01:
			continue
		var rect: Rect2 = _rects[i]
		rect.position.x -= (1.0 - alpha) * ENTRANCE_SLIDE
		draw_style_box(_cell_box(alpha), rect)


## Same quiet cell as juicy_button's neutral rows: faint fill, thin muted rim.
func _cell_box(alpha: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.045 * alpha)
	box.border_color = Color(Palette.TEXT_MUTED, 0.22 * alpha)
	box.set_border_width_all(1)
	box.set_corner_radius_all(CELL_RADIUS)
	box.corner_detail = 16
	box.anti_aliasing = true
	return box


func _pad_x() -> float:
	return CELL_PAD_X if cells else 0.0


func _ensure_arrays() -> void:
	var count: int = get_blade_count()
	if _reveal.size() != count:
		_reveal.resize(count)
		_reveal.fill(1.0)


func _eased(i: int) -> float:
	var t: float = _reveal[i] if i < _reveal.size() else 1.0
	return ease(t, 0.4)


func _layout_rects() -> void:
	_rects.clear()
	var y: float = 0.0
	for i in get_blade_count():
		var content: Vector2 = _content_minimum(i)
		var h: float = content.y + pad_top + pad_bottom
		_rects.append(Rect2(0.0, y, size.x, h))
		y += h + gap


func _place_children() -> void:
	if _rects.size() != get_blade_count():
		return
	_base_x.clear()
	for i in _rects.size():
		var blade: Rect2 = _rects[i]
		var inner := Rect2(blade.position + Vector2(_pad_x(), pad_top), blade.size - Vector2(_pad_x() * 2.0, pad_top + pad_bottom))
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
				fixed += group[k].get_combined_minimum_size().x + row_gap
			var x: float = inner.position.x
			# A row where every child asks to expand splits the width evenly (two
			# settings rows side by side); otherwise the first child takes the rest.
			var even: bool = not group.is_empty()
			for control in group:
				even = even and (control.size_flags_horizontal & Control.SIZE_EXPAND) != 0
			var even_w: float = (inner.size.x - row_gap * maxi(group.size() - 1, 0)) / maxf(group.size(), 1.0)
			for k in group.size():
				var w: float = even_w if even else (inner.size.x - fixed if k == 0 else group[k].get_combined_minimum_size().x)
				var h: float = group[k].get_combined_minimum_size().y
				fit_child_in_rect(group[k], Rect2(Vector2(x, inner.position.y + (inner.size.y - h) * 0.5), Vector2(w, h)))
				x += w + row_gap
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
	if cells:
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
	out.x += row_gap * maxi(group.size() - 1, 0)
	return out


## Glass scroll bar for a scroll of blades: a quiet dark rail in the gutter and a
## neutral light grabber with cut corners, no arrow buttons. Chrome stays grey so the
## category tint and the green keep meaning something; [param bar_tint] only warms the
## rail border a little on the page it belongs to.
static func style_scroll(scroll: ScrollContainer, bar_tint: Color) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(8, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.055, 0.043, 0.09, 0.4)
	track.set_border_width_all(1)
	track.border_color = Color(bar_tint, 0.1)
	track.set_corner_radius_all(4)
	bar.add_theme_stylebox_override(&"scroll", track)
	bar.add_theme_stylebox_override(&"scroll_focus", track)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		var lit: float = 0.0 if state == &"grabber" else 0.5
		grab.bg_color = Color(Palette.TEXT_MUTED, 0.32 + 0.18 * lit)
		grab.border_color = Color(Palette.TEXT_MUTED, 0.18)
		grab.set_border_width_all(1)
		grab.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(state, grab)
	# No arrow buttons: a 1x1 transparent texture replaces both icons.
	var empty := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for icon_name: StringName in [&"increment", &"increment_highlight", &"increment_pressed", &"decrement", &"decrement_highlight", &"decrement_pressed"]:
		bar.add_theme_icon_override(icon_name, empty)
