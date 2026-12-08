extends Control
## Item wheel (user, 7/12): holding a quick slot key (or the pad's wheel button) opens
## a GTA-style ring with every variant the player owns of that slot (vapers, phones).
## The options are the adjacent glass segments of one band (hud_ring_band.gd, the same
## ribbon as the pause ring; no disc behind), each showing the slot's icon or spinning
## 3D model (a quick slot cell with its own figure hidden). The one pointed at is
## brighter, pops outward with a small spring and is named in the centre.
## The view only shows what it receives and reports what is pointed at: the composer
## opens it, feeds the pointing direction (mouse or stick) and reads the choice when
## the key is released. Internal to hud.tscn; the HUD root is the public API.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const RingBand = preload("res://game/presentation/hud/scripts/hud_ring_band.gd")
const SlotScene: PackedScene = preload("res://game/presentation/hud/scenes/hud_quick_slot.tscn")
## Middle of the band and its thickness.
const RADIUS: float = 190.0
const BAND: float = 124.0
## Spring of the pop (as in menu_ring.gd).
const SPRING_K: float = 320.0
const SPRING_DAMP: float = 24.0
## The pointer must leave the centre this far (0-1) before it picks an option.
const DEADZONE: float = 0.3
## The options fill their segment a little more than the quick bar cells: the models and
## icons were small and thin inside the 124 px band (user visual pass).
const CONTENT_SCALE: float = 1.2

var _options: Array = []
var _cells: Array[Control] = []
var _hovered: int = -1
var _caption: Label
var _hint: Label
var _open_t: float = 0.0
var _hot: PackedFloat32Array = PackedFloat32Array()
var _speed: PackedFloat32Array = PackedFloat32Array()
## Pop and open animations off: the pointed segment is lit at once.
var reduce_motion: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_caption.theme_type_variation = &"BoldLabel"
	_caption.add_theme_font_size_override(&"font_size", 30)
	_caption.add_theme_color_override(&"font_color", Palette.TEXT)
	_caption.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	# No disc behind the text any more: a thin outline (the HUD's 4 px limit) keeps it
	# readable on any scene.
	_caption.add_theme_constant_override(&"outline_size", 4)
	add_child(_caption)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_hint.add_theme_font_size_override(&"font_size", 18)
	_hint.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_hint.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_hint.add_theme_constant_override(&"outline_size", 4)
	_hint.text = "Suelta para sacarlo"
	add_child(_hint)
	resized.connect(_layout)


## Opens the ring. [param options]: dictionaries with id, label and model (a Mesh or
## PackedScene, or null for an icon); [param icon_kind] is the slot's drawn icon.
func open(options: Array, current: StringName, icon_kind: int) -> void:
	close()
	_options = options
	for option: Dictionary in options:
		var cell: Control = SlotScene.instantiate()
		cell.icon_kind = icon_kind
		cell.display_name = option.get("label", "")
		add_child(cell)
		cell.set_content_scale(CONTENT_SCALE)
		cell.get_node("Number").visible = false  # no key number inside the wheel
		cell.get_node("Name").visible = false  # the centre names the one pointed at
		# The segment is the figure: hide the cell's own glass, keep its icon or model.
		cell.get_shape_node().self_modulate.a = 0.0
		if option.get("model") != null:
			cell.set_preview(option["model"])
		_cells.append(cell)
	_hovered = maxi(_index_of(current), 0)
	_open_t = 1.0 if reduce_motion else 0.0
	_hot.resize(_cells.size())
	_speed.resize(_cells.size())
	for i in _cells.size():
		_hot[i] = 1.0 if i == _hovered and reduce_motion else 0.0
		_speed[i] = 0.0
	visible = true
	_layout()
	_refresh()


func close() -> StringName:
	var chosen: StringName = get_hovered_id()
	for cell in _cells:
		cell.queue_free()
	_cells.clear()
	_options = []
	_hot.clear()
	_speed.clear()
	_hovered = -1
	visible = false
	return chosen


func is_open() -> bool:
	return visible


## Points from the centre: [param direction] with length 0-1 (mouse or stick).
func point(direction: Vector2) -> void:
	if _cells.is_empty() or direction.length() < DEADZONE:
		return
	var index: int = RingBand.segment_at(direction, _cells.size(), -PI * 0.5)
	if index != _hovered:
		_hovered = index
		_refresh()


func get_hovered_id() -> StringName:
	return StringName(_options[_hovered].get("id", "")) if _hovered >= 0 and _hovered < _options.size() else &""


func get_option_count() -> int:
	return _cells.size()


## How lit option [param index] is: 1 = pointed (bright, popped out), 0 = idle (tests).
func get_segment_hot(index: int) -> float:
	return _hot[index] if index >= 0 and index < _hot.size() else 0.0


func _index_of(id: StringName) -> int:
	for i in _options.size():
		if StringName(_options[i].get("id", "")) == id:
			return i
	return -1


func _process(delta: float) -> void:
	if not visible:
		return
	if reduce_motion:
		_open_t = 1.0
		for i in _hot.size():
			_hot[i] = 1.0 if i == _hovered else 0.0
	else:
		var dt: float = minf(delta, 1.0 / 30.0)
		_open_t = minf(_open_t + delta / 0.18, 1.0)
		for i in _hot.size():
			_speed[i] += ((1.0 if i == _hovered else 0.0) - _hot[i]) * SPRING_K * dt - _speed[i] * SPRING_DAMP * dt
			_hot[i] = clampf(_hot[i] + _speed[i] * dt, -0.1, 1.25)
	queue_redraw()
	_layout()


func _band() -> Vector2:
	var grow: float = ease(_open_t, 0.4)
	return Vector2(RADIUS - BAND * 0.5, RADIUS + BAND * 0.5) * grow


func _layout() -> void:
	var center: Vector2 = size * 0.5
	var band: Vector2 = _band()
	for i in _cells.size():
		var cell: Control = _cells[i]
		var at: Vector2 = RingBand.segment_center(center, band.x, band.y, RingBand.mid_angle(i, _cells.size(), -PI * 0.5), _hot[i] if i < _hot.size() else 0.0)
		var cell_size: Vector2 = cell.get_combined_minimum_size()
		cell.size = cell_size
		# Centre the cell's figure (not the whole cell, which has a name row below) on
		# the segment.
		var shape: Control = cell.get_shape_node()
		cell.position = at - shape.position - shape.size * 0.5
	# Name and hint as one tight block in the hole of the band.
	var caption_h: float = _caption.get_theme_font(&"font").get_height(30)
	var hint_h: float = _hint.get_theme_font(&"font").get_height(18)
	var top: float = center.y - (caption_h + hint_h - 4.0) * 0.5
	_caption.size = Vector2(240, caption_h)
	_caption.position = Vector2(center.x - 120, top)
	_hint.size = Vector2(240, hint_h)
	_hint.position = Vector2(center.x - 120, top + caption_h - 4.0)


func _refresh() -> void:
	for i in _cells.size():
		_cells[i].set_selected(i == _hovered)
	_caption.text = _options[_hovered].get("label", "") if _hovered >= 0 else ""


func _draw() -> void:
	if not visible or _cells.is_empty():
		return
	var center: Vector2 = size * 0.5
	var band: Vector2 = _band()
	var count: int = _cells.size()
	# Idle segments first, so the popped one (and its glow) is drawn over its neighbours.
	var order: Array = range(count)
	order.sort_custom(func(a: int, b: int) -> bool: return _hot[a] < _hot[b])
	for i: int in order:
		var tint: Color = _cells[i].get_tint() if _cells[i].has_method(&"get_tint") else Palette.TEXT
		RingBand.draw_segment(self, center, band.x, band.y, RingBand.mid_angle(i, count, -PI * 0.5), TAU / count, tint, _hot[i])
