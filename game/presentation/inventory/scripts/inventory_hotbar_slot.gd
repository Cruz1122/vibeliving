extends Button
## One slot of the inventory hotbar, in the exact format of the HUD quick access (team,
## 12/12): the same glass figure (hud_quick_shape.gd) chosen by the distance to the
## marked slot (circle, heptagon, hexagon, pentagon, rhombus; it morphs), tinted with
## the colour of the item (hud_item_tint.gd), turning very slowly, the assigned item
## turning inside it, the key as a keycap on its edge and the item name below. The slot
## holding the selected item is the marked one: it grows to 120 % like the HUD
## selection. It accepts items dragged from the grid; a click assigns the selected item
## and a right click clears the slot (both through the inventory's request signal). A
## hovered slot and a drop target get the strong rim.
## Internal to inventory.tscn.

signal item_dropped(item_id: StringName)
signal clear_requested

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ItemPreview = preload("res://game/presentation/inventory/scripts/item_preview.gd")
const InventorySlot = preload("res://game/presentation/inventory/scripts/inventory_slot.gd")
const ItemTint = preload("res://game/presentation/hud/scripts/hud_item_tint.gd")
const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const ShapeRing = preload("res://game/presentation/inventory/scripts/inventory_shape_ring.gd")

const SIZE := Vector2(124, 146)
const SHAPE_SIDE: float = 88.0
const SHAPE_TOP: float = 12.0
const NAME_TOP: float = 114.0
const MARKED_SCALE: float = 1.2
const GROW_TIME: float = 0.16
const BADGE_RADIUS: float = 0.86
## Item tints read softer here than in the HUD and the grid (share of the saturation kept).
const TINT_SATURATION: float = 0.6
const EMPTY_TEXT: String = "Vacío"

var index: int = 0
var _item: Dictionary = {}
var _drop_hover: bool = false
var _marked: bool = false
var _shape: QuickShape
var _ring: Control
var _preview: ItemPreview
var _icon: Control
var _key: Control
var _name: Label
var _grow: float = 1.0
## Entrance pop (inventory opening, an item arriving): multiplies the figure's scale.
## A slot sits in a container, which resets the slot's own scale, so the pop lives here.
var _pop_factor: float = 1.0
var _pop_tween: Tween
var _grow_tween: Tween = null


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	_shape = QuickShape.new()
	_shape.name = "Shape"
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_name.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	_name.add_theme_constant_override(&"outline_size", 6)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	_key = KeyCap.make("1", 16)
	_key.name = "Key"
	add_child(_key)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The focus ring follows the glass figure (inventory_shape_ring.gd).
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_ring = ShapeRing.new()
	_ring.outline = func() -> PackedVector2Array: return _shape.get_transform() * _shape.get_outline()
	add_child(_ring)
	mouse_entered.connect(_refresh)
	mouse_exited.connect(_refresh)
	resized.connect(_layout)


## Key (0-based) and figure of the slot.
func setup(slot_index: int, kind: int) -> void:
	index = slot_index
	_shape.set_kind(kind, false)
	_shape.spin_direction = 1.0 if slot_index % 2 == 0 else -1.0
	_key.glyph = str(slot_index + 1)
	_refresh()


## Figure by distance to the marked slot (the inventory sets it; it morphs).
func set_shape_kind(kind: int, animate: bool = true) -> void:
	_shape.set_kind(kind, animate and not _preview.reduce_motion)


## Shows the assigned [param item] (normalized, see inventory.gd) or an empty slot.
func set_item(item: Dictionary) -> void:
	_item = item
	_refresh()


## Marks the slot that holds the selected item with the light outline.
func set_marked(marked: bool) -> void:
	if marked == _marked:
		return
	_marked = marked
	var target: float = MARKED_SCALE if marked else 1.0
	if _grow_tween != null:
		_grow_tween.kill()
		_grow_tween = null
	if not is_inside_tree() or _preview.reduce_motion:
		_grow = target
	else:
		_grow_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_grow_tween.tween_method(func(v: float) -> void:
			_grow = v
			_layout(), _grow, target, GROW_TIME)
	_refresh()


func is_marked() -> bool:
	return _marked


func get_item_id() -> StringName:
	return _item.get("id", &"")


func get_name_text() -> String:
	return _name.text


func get_shape_kind() -> int:
	return _shape.kind


## Tint of the glass figure (tests).
func get_tint() -> Color:
	return _shape.tint


func get_shape_scale() -> float:
	return _grow


## The keycap of the slot's key (tests).
func get_key_cap() -> Control:
	return _key


## The focus ring drawn along the figure (tests).
func get_focus_ring() -> Control:
	return _ring


func get_preview() -> ItemPreview:
	return _preview


func set_reduce_motion(on: bool) -> void:
	_preview.reduce_motion = on
	_shape.reduce_motion = on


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
	_shape.selected = hot
	var tint: Color = ItemTint.NEUTRAL if empty else ItemTint.resolve(_item.get("color", Color(0, 0, 0, 0)), _item.get("model", null), icon_kind)
	if not empty:
		tint.s *= TINT_SATURATION
	_shape.tint = tint
	_shape.border_width = UiTokens.BORDER
	_layout()


func _layout() -> void:
	_shape.size = Vector2.ONE * SHAPE_SIDE
	_shape.position = Vector2((size.x - SHAPE_SIDE) * 0.5, SHAPE_TOP)
	_shape.pivot_offset = _shape.size * 0.5
	_shape.scale = Vector2.ONE * _grow * _pop_factor
	var content: Rect2 = _shape.get_content_rect()
	for node: Control in [_preview, _icon]:
		node.position = content.position
		node.size = content.size
	_name.position = Vector2(0.0, NAME_TOP)
	_name.size = Vector2(size.x, _name.get_combined_minimum_size().y)
	var key_size: Vector2 = _key.get_combined_minimum_size()
	key_size.x = maxf(key_size.x, key_size.y)
	_key.size = key_size
	var pivot: Vector2 = _shape.pivot_offset
	var edge: Vector2 = _shape.position + pivot + Vector2(-1, -1).normalized() * SHAPE_SIDE * 0.5 * BADGE_RADIUS * _grow * _pop_factor
	_key.position = (edge - key_size * 0.5).round()


## Pops the figure in from [param from] after [param delay] with a soft overshoot;
## [param fade] also fades the slot in. Skipped with reduce motion.
func pop_in(from: float, time: float, delay: float = 0.0, fade: bool = false) -> void:
	if _pop_tween != null:
		_pop_tween.kill()
	if _preview.reduce_motion or not is_inside_tree():
		_pop_factor = 1.0
		modulate.a = 1.0
		_layout()
		return
	_pop_factor = from
	_layout()
	if fade:
		modulate.a = 0.0
	_pop_tween = create_tween().set_parallel()
	_pop_tween.tween_method(func(v: float) -> void:
		_pop_factor = v
		_layout(), from, 1.0, time).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if fade:
		_pop_tween.tween_property(self, "modulate:a", 1.0, time * 0.6).from(0.0).set_delay(delay)


## True while the entrance pop plays (tests).
func is_popping() -> bool:
	return _pop_tween != null and _pop_tween.is_running()
