extends Control
## Item wheel (user, 7/12): holding a quick slot key (or the pad's wheel button) opens
## a GTA-style ring with every variant the player owns of that slot (vapers, phones).
## Each option is a quick slot cell (same morphing shape, same spinning 3D model) on a
## translucent dark disc; the one pointed at is selected and named in the centre.
## The view only shows what it receives and reports what is pointed at: the composer
## opens it, feeds the pointing direction (mouse or stick) and reads the choice when
## the key is released. Internal to hud.tscn; the HUD root is the public API.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const SlotScene: PackedScene = preload("res://game/presentation/hud/scenes/hud_quick_slot.tscn")
const RADIUS: float = 190.0
const DISC_RADIUS: float = 300.0
## The pointer must leave the centre this far (0-1) before it picks an option.
const DEADZONE: float = 0.3

var _options: Array = []
var _cells: Array[Control] = []
var _hovered: int = -1
var _caption: Label
var _hint: Label
var _open_t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.theme_type_variation = &"BoldLabel"
	_caption.add_theme_font_size_override(&"font_size", 30)
	_caption.add_theme_color_override(&"font_color", Palette.TEXT)
	_caption.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_caption.add_theme_constant_override(&"outline_size", 0)
	add_child(_caption)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override(&"font_size", 18)
	_hint.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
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
		cell.get_node("Number").visible = false  # no key number inside the wheel
		cell.get_node("Name").visible = false  # the centre names the one pointed at
		if option.get("model") != null:
			cell.set_preview(option["model"])
		_cells.append(cell)
	_hovered = maxi(_index_of(current), 0)
	_open_t = 0.0
	visible = true
	_layout()
	_refresh()


func close() -> StringName:
	var chosen: StringName = get_hovered_id()
	for cell in _cells:
		cell.queue_free()
	_cells.clear()
	_options = []
	_hovered = -1
	visible = false
	return chosen


func is_open() -> bool:
	return visible


## Points from the centre: [param direction] with length 0-1 (mouse or stick).
func point(direction: Vector2) -> void:
	if _cells.is_empty() or direction.length() < DEADZONE:
		return
	var step: float = TAU / _cells.size()
	var angle: float = fposmod(direction.angle() + PI * 0.5 + step * 0.5, TAU)
	var index: int = int(angle / step) % _cells.size()
	if index != _hovered:
		_hovered = index
		_refresh()


func get_hovered_id() -> StringName:
	return StringName(_options[_hovered].get("id", "")) if _hovered >= 0 and _hovered < _options.size() else &""


func get_option_count() -> int:
	return _cells.size()


func _index_of(id: StringName) -> int:
	for i in _options.size():
		if StringName(_options[i].get("id", "")) == id:
			return i
	return -1


func _process(delta: float) -> void:
	if not visible:
		return
	_open_t = minf(_open_t + delta / 0.18, 1.0)
	queue_redraw()
	_layout()


func _layout() -> void:
	var center: Vector2 = size * 0.5
	var grow: float = ease(_open_t, 0.4)
	for i in _cells.size():
		var cell: Control = _cells[i]
		var a: float = -PI * 0.5 + TAU * i / _cells.size()
		var cell_size: Vector2 = cell.get_combined_minimum_size()
		cell.size = cell_size
		cell.position = center + Vector2.from_angle(a) * RADIUS * grow - cell_size * 0.5
	_caption.size = Vector2(320, 60)
	_caption.position = center - _caption.size * 0.5 - Vector2(0, 14)
	_hint.size = Vector2(320, 30)
	_hint.position = center - _hint.size * 0.5 + Vector2(0, 26)


func _refresh() -> void:
	for i in _cells.size():
		_cells[i].set_selected(i == _hovered)
	_caption.text = _options[_hovered].get("label", "") if _hovered >= 0 else ""


func _draw() -> void:
	if not visible:
		return
	var center: Vector2 = size * 0.5
	var r: float = DISC_RADIUS * ease(_open_t, 0.4)
	draw_circle(center, r, Color(Palette.TRACK, 0.62), true, -1.0, true)
	draw_arc(center, r, 0.0, TAU, 96, Color(Palette.TEXT, 0.18), 2.0, true)
	draw_circle(center, 110.0 * ease(_open_t, 0.4), Color(Palette.TRACK, 0.75), true, -1.0, true)
	if _hovered >= 0 and not _cells.is_empty():
		# A soft wedge toward the option pointed at.
		var step: float = TAU / _cells.size()
		var a: float = -PI * 0.5 + step * _hovered
		var tint: Color = _cells[_hovered].get_tint() if _cells[_hovered].has_method(&"get_tint") else Palette.TEXT
		var points := PackedVector2Array([center])
		for k in 17:
			points.append(center + Vector2.from_angle(a - step * 0.5 + step * k / 16.0) * r)
		draw_colored_polygon(points, Color(tint, 0.16))
