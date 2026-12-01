extends PanelContainer
## One quick access slot: key number, icon, name and, for consumables, the units left.
## The selected slot is taller, has a thick border and a marker on top, so it reads
## without color. Internal to hud_quick_access.tscn.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const SIZE := Vector2(140, 132)
const SELECTED_LIFT: float = 14.0
const MARKER := Vector2(34, 18)
const CORNER: int = 14
const PADDING: float = 8.0
const BORDER: int = 2
const SELECTED_BORDER: int = 5
const EMPTY_ALPHA: float = 0.45

@export var slot_id: StringName = &""
@export var display_name: String = ""
@export var icon_kind: HudIcon.Kind = HudIcon.Kind.PHONE
## Consumables show how many units are left.
@export var consumable: bool = false

var _number: int = 0
var _count: int = 0
var _selected: bool = false

@onready var _number_label: Label = $List/Top/Number
@onready var _count_label: Label = $List/Top/Count
@onready var _icon: Control = $List/Icon
@onready var _name_label: Label = $List/Name


func _ready() -> void:
	_icon.kind = icon_kind
	_name_label.text = display_name
	_refresh()


func set_number(number: int) -> void:
	_number = number
	_refresh()


func set_count(count: int) -> void:
	_count = maxi(count, 0)
	_refresh()


func get_count() -> int:
	return _count


func set_selected(selected: bool) -> void:
	_selected = selected
	_refresh()


func is_selected() -> bool:
	return _selected


func is_marker_visible() -> bool:
	return _selected


func get_number_text() -> String:
	return _number_label.text


func get_name_text() -> String:
	return _name_label.text


func get_count_text() -> String:
	return _count_label.text


func _refresh() -> void:
	if not is_node_ready():
		return
	_number_label.text = str(_number)
	_count_label.text = "x%d" % _count if consumable else ""
	_icon.modulate.a = EMPTY_ALPHA if consumable and _count == 0 else 1.0
	custom_minimum_size = SIZE + (Vector2(0.0, SELECTED_LIFT) if _selected else Vector2.ZERO)
	add_theme_stylebox_override(&"panel", _make_panel())
	queue_redraw()


func _make_panel() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Palette.PANEL if _selected else Palette.HUD_PANEL
	panel.border_color = Palette.BRAND_YELLOW if _selected else Palette.PANEL_BORDER
	panel.set_border_width_all(SELECTED_BORDER if _selected else BORDER)
	panel.set_corner_radius_all(CORNER)
	panel.set_content_margin_all(PADDING)
	return panel


func _draw() -> void:
	if not _selected:
		return
	# Marker pointing at the slot; it stays in the space the bar reserves on top.
	var tip := Vector2(size.x * 0.5, -4.0)
	var points := PackedVector2Array([
		tip + Vector2(-MARKER.x * 0.5, -MARKER.y), tip + Vector2(MARKER.x * 0.5, -MARKER.y), tip,
	])
	draw_colored_polygon(points, Palette.BRAND_YELLOW)
	points.append(points[0])
	draw_polyline(points, Palette.OUTLINE, 3.0, true)
