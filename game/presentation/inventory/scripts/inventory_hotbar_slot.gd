extends Button
## One slot of the inventory hotbar, mirroring the HUD quick access: the same figure as
## the HUD slot with the same key (diamond, hexagon, circle, triangle, pentagon), the
## assigned item turning inside it, the key as a badge on its edge and the item name
## below. It accepts items dragged from the grid; a click assigns the selected item and a
## right click clears the slot (both through the inventory's request signal). The slot
## holding the selected item, a hovered slot and a drop target get the light outline.
## Internal to inventory.tscn.

signal item_dropped(item_id: StringName)
signal clear_requested

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ItemPreview = preload("res://game/presentation/inventory/scripts/item_preview.gd")
const InventorySlot = preload("res://game/presentation/inventory/scripts/inventory_slot.gd")

const SIZE := Vector2(116, 132)
const SHAPE_SIDE: float = 84.0
const SHAPE_TOP: float = 6.0
const NAME_TOP: float = 98.0
const EMPTY_TEXT: String = "Vacío"

var index: int = 0
var _item: Dictionary = {}
var _drop_hover: bool = false
var _marked: bool = false
var _shape: QuickShape
var _preview: ItemPreview
var _icon: Control
var _key: Label
var _name: Label


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	_shape = QuickShape.new()
	_shape.name = "Shape"
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.fill_color = Palette.HUD_PANEL
	add_child(_shape)
	_preview = ItemPreview.new()
	_preview.name = "Preview"
	_preview.resolution = 80
	_shape.add_child(_preview)
	_icon = HudIcon.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.add_child(_icon)
	_name = Label.new()
	_name.name = "Name"
	_name.theme_type_variation = &"BoldLabel"
	_name.add_theme_font_size_override(&"font_size", UiTokens.CAPTION + 2)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	_key = Label.new()
	_key.name = "Key"
	_key.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	_key.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := StyleBoxFlat.new()
	badge.bg_color = Palette.TRACK
	badge.border_color = Palette.PANEL_BORDER
	badge.set_border_width_all(UiTokens.BORDER_THIN)
	badge.set_corner_radius_all(64)
	badge.content_margin_left = UiTokens.SPACE_2
	badge.content_margin_right = UiTokens.SPACE_2
	badge.anti_aliasing = true
	_key.add_theme_stylebox_override(&"normal", badge)
	add_child(_key)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override(&"focus", FocusRing.ring(UiTokens.RADIUS_M))
	mouse_entered.connect(_refresh)
	mouse_exited.connect(_refresh)
	resized.connect(_layout)


## Key (0-based) and figure of the slot.
func setup(slot_index: int, kind: int) -> void:
	index = slot_index
	_shape.kind = kind
	_key.text = str(slot_index + 1)
	_refresh()


## Shows the assigned [param item] (normalized, see inventory.gd) or an empty slot.
func set_item(item: Dictionary) -> void:
	_item = item
	_refresh()


## Marks the slot that holds the selected item with the light outline.
func set_marked(marked: bool) -> void:
	_marked = marked
	_refresh()


func is_marked() -> bool:
	return _marked


func get_item_id() -> StringName:
	return _item.get("id", &"")


func get_name_text() -> String:
	return _name.text


func get_shape_kind() -> int:
	return _shape.kind


func get_preview() -> ItemPreview:
	return _preview


func set_reduce_motion(on: bool) -> void:
	_preview.reduce_motion = on


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT:
		clear_requested.emit()
		accept_event()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and (data as Dictionary).has(InventorySlot.DRAG_KEY)
	if ok != _drop_hover:
		_drop_hover = ok
		_refresh()
	return ok


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_drop_hover = false
	_refresh()
	item_dropped.emit((data as Dictionary)[InventorySlot.DRAG_KEY])


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drop_hover:
		_drop_hover = false
		_refresh()


func _refresh() -> void:
	var empty: bool = _item.is_empty()
	_preview.set_model(_item.get("model", null))
	_preview.visible = _preview.has_model()
	var icon_kind: int = _item.get("icon_kind", -1)
	_icon.visible = not empty and not _preview.has_model() and icon_kind >= 0
	if _icon.visible:
		_icon.kind = icon_kind
	_name.text = EMPTY_TEXT if empty else String(_item.get("display_name", ""))
	_name.add_theme_color_override(&"font_color", Palette.TEXT_MUTED if empty else Palette.TEXT)
	var hot: bool = _marked or _drop_hover or (is_hovered() and not disabled)
	_shape.border_color = Palette.TEXT_MUTED if hot else Palette.PANEL_BORDER
	_shape.border_width = UiTokens.BORDER
	_layout()


func _layout() -> void:
	_shape.size = Vector2.ONE * SHAPE_SIDE
	_shape.position = Vector2((size.x - SHAPE_SIDE) * 0.5, SHAPE_TOP)
	var content: Rect2 = _shape.get_content_rect()
	for node: Control in [_preview, _icon]:
		node.position = content.position
		node.size = content.size
	_name.position = Vector2(0.0, NAME_TOP)
	_name.size = Vector2(size.x, _name.get_combined_minimum_size().y)
	var key_size: Vector2 = _key.get_combined_minimum_size()
	key_size.x = maxf(key_size.x, key_size.y)
	_key.size = key_size
	var edge: Vector2 = _shape.position + _shape.get_edge_point(Vector2(-1, -1))
	_key.position = (edge - key_size * 0.5).round()
