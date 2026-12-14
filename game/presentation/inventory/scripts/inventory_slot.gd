extends Button
## One slot of the inventory grid, in the look of the HUD quick access and balance: a
## glass hexagon (hud_quick_shape.gd, the same drawing code) tinted with the colour of
## the item (hud_item_tint.gd), the item inside as a small turning 3D model (or its drawn
## icon), and the units as the HUD count chip on the lower right edge ("×4") when there
## is more than one. An empty slot keeps a faint neutral glass. The selected slot grows
## to SELECTED_SCALE and its rim and glass get stronger, like the HUD selection; keyboard
## and gamepad focus use the theme's single ring. Items can be dragged to the hotbar.
## Internal to inventory.tscn.

signal drag_started(item_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ItemTint = preload("res://game/presentation/hud/scripts/hud_item_tint.gd")
const ItemPreview = preload("res://game/presentation/inventory/scripts/item_preview.gd")
const ShapeRing = preload("res://game/presentation/inventory/scripts/inventory_shape_ring.gd")

const SIDE: float = 112.0
## The figure leaves room around it for the selection growth.
const SHAPE_SHARE: float = 0.84
const SELECTED_SCALE: float = 1.12
## Hovering an unselected item lifts it a little.
const HOVER_SCALE: float = 1.06
const GROW_TIME: float = 0.28
## The count chip pops when the count changes.
const COUNT_POP_FROM: float = 1.5
const COUNT_POP_TIME: float = 0.3
const RADIUS: int = UiTokens.RADIUS_M
const EMPTY_ALPHA: float = 0.4
## The count chip sits on the circle around the figure, lower right, like the HUD.
const COUNT_DIRECTION := Vector2(1.0, 1.0)
const BADGE_RADIUS: float = 0.86
const OUTLINE_SIZE: int = 6
## Drag payload key, shared with the hotbar slots.
const DRAG_KEY: String = "inventory_item"

var _item: Dictionary = {}
## True between _get_drag_data and the engine starting the drag. Godot only accepts a drag
## preview once the drag is active, which is after _get_drag_data has returned.
var _drag_pending: bool = false
var _selected: bool = false
var _shape: QuickShape
var _ring: Control
var _grow: float = 1.0
## Entrance pop (inventory opening, an item arriving): multiplies the figure's scale.
## A slot sits in a container, which resets the slot's own scale, so the pop lives here.
var _pop_factor: float = 1.0
var _pop_tween: Tween
var _grow_tween: Tween = null
var _preview: ItemPreview
var _icon: Control
var _letter: Label
var _count: Label


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIDE
	focus_mode = Control.FOCUS_ALL
	toggle_mode = false
	clip_contents = false
	_shape = QuickShape.new()
	_shape.name = "Shape"
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.border_width = UiTokens.BORDER
	add_child(_shape)
	_preview = ItemPreview.new()
	_preview.name = "Preview"
	_shape.add_child(_preview)
	_icon = HudIcon.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.add_child(_icon)
	_letter = Label.new()
	_letter.name = "Letter"
	_letter.theme_type_variation = &"BoldLabel"
	_letter.add_theme_font_size_override(&"font_size", UiTokens.TITLE)
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	_letter.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.add_child(_letter)
	_count = Label.new()
	_count.name = "Count"
	_count.theme_type_variation = &"BoldLabel"
	_count.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	_count.add_theme_stylebox_override(&"normal", _make_badge())
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The focus ring follows the hexagon (inventory_shape_ring.gd), not the square box.
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_ring = ShapeRing.new()
	_ring.outline = shape_outline
	add_child(_ring)
	mouse_entered.connect(_on_hover_changed)
	mouse_exited.connect(_on_hover_changed)
	resized.connect(_layout)
	_refresh()


## Shows [param item] (a normalized item of inventory.gd) or an empty slot with {}.
func set_item(item: Dictionary) -> void:
	var before: int = _item.get("count", 0) if _item.get("id", &"") == item.get("id", &"") else -1
	_item = item
	_refresh()
	if before >= 0 and before != int(item.get("count", 0)) and _count.visible:
		_pop_count()


func get_item() -> Dictionary:
	return _item


func get_item_id() -> StringName:
	return _item.get("id", &"")


func is_empty() -> bool:
	return _item.is_empty()


func set_selected(selected: bool) -> void:
	if selected == _selected:
		return
	_selected = selected
	_grow_to(_target_scale())
	_refresh()


func _target_scale() -> float:
	if _selected:
		return SELECTED_SCALE
	return HOVER_SCALE if is_hovered() and not is_empty() else 1.0


## Grows the glass figure to [param target] with a soft overshoot.
func _grow_to(target: float) -> void:
	if _grow_tween != null:
		_grow_tween.kill()
		_grow_tween = null
	if not is_inside_tree() or _preview.reduce_motion:
		_grow = target
	else:
		_grow_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_grow_tween.tween_method(func(v: float) -> void:
			_grow = v
			_layout(), _grow, target, GROW_TIME)


func _on_hover_changed() -> void:
	_grow_to(_target_scale())
	_refresh()


func _pop_count() -> void:
	if _preview.reduce_motion or not is_inside_tree():
		return
	_count.pivot_offset = _count.size * 0.5
	_count.scale = Vector2.ONE * COUNT_POP_FROM
	_count.create_tween().tween_property(_count, "scale", Vector2.ONE, COUNT_POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_selected() -> bool:
	return _selected


func get_count_text() -> String:
	return _count.text


func get_preview() -> ItemPreview:
	return _preview


## Outline of the glass figure in this slot's coordinates (scale and turn included).
func shape_outline() -> PackedVector2Array:
	return _shape.get_transform() * _shape.get_outline()


## The focus ring drawn along the figure (tests).
func get_focus_ring() -> Control:
	return _ring


## The glass figure (tests): tint, selected rim and scale.
func get_shape() -> Control:
	return _shape


func get_shape_scale() -> float:
	return _grow


func set_reduce_motion(on: bool) -> void:
	_preview.reduce_motion = on
	_shape.reduce_motion = on


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and _drag_pending:
		_drag_pending = false
		set_drag_preview(_make_drag_ghost())
	elif what == NOTIFICATION_DRAG_END:
		_drag_pending = false


func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_empty():
		return null
	_drag_pending = true
	drag_started.emit(get_item_id())
	return {DRAG_KEY: get_item_id()}


## What follows the pointer while dragging: the turning model, or the item name.
func _make_drag_ghost() -> Control:
	if _preview.texture != null:
		var ghost := TextureRect.new()
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.size = Vector2.ONE * SIDE * 0.8
		ghost.position = -ghost.size * 0.5
		ghost.texture = _preview.texture
		ghost.modulate.a = 0.85
		return ghost
	var tag := Label.new()
	tag.text = _item.get("display_name", "")
	tag.theme_type_variation = &"BoldLabel"
	return tag


func _refresh() -> void:
	var empty: bool = is_empty()
	var model: Resource = _item.get("model", null)
	var icon_kind: int = _item.get("icon_kind", -1)
	_preview.set_model(model, icon_kind == HudIcon.Kind.PAPAS)
	_preview.visible = _preview.has_model()
	_icon.visible = not empty and not _preview.has_model() and icon_kind >= 0
	if _icon.visible:
		_icon.kind = icon_kind
	_letter.visible = not empty and not _preview.has_model() and icon_kind < 0
	_letter.text = String(_item.get("display_name", "?")).left(1).to_upper()
	var amount: int = _item.get("count", 0)
	_count.text = "×%d" % amount if amount > 1 else ""
	_count.visible = not _count.text.is_empty()
	focus_mode = Control.FOCUS_ALL
	tooltip_text = ""
	_shape.tint = ItemTint.NEUTRAL if empty else ItemTint.resolve(_item.get("color", Color(0, 0, 0, 0)), model, icon_kind)
	_shape.selected = _selected or (is_hovered() and not empty)
	_shape.modulate.a = EMPTY_ALPHA if empty else 1.0
	_layout()


func _layout() -> void:
	var side: float = minf(size.x, size.y) * SHAPE_SHARE
	_shape.size = Vector2.ONE * side
	_shape.position = (size - _shape.size) * 0.5
	_shape.pivot_offset = _shape.size * 0.5
	_shape.scale = Vector2.ONE * _grow * _pop_factor
	var content: Rect2 = _shape.get_content_rect()
	for node: Control in [_preview, _icon, _letter]:
		node.position = content.position
		node.size = content.size
	var count_size: Vector2 = _count.get_combined_minimum_size()
	count_size.x = maxf(count_size.x, count_size.y)
	_count.size = count_size
	var edge: Vector2 = size * 0.5 + COUNT_DIRECTION.normalized() * side * 0.5 * BADGE_RADIUS * _grow * _pop_factor
	_count.position = (edge - count_size * 0.5).round()


## The HUD count chip: dark pill with a thin rim.
func _make_badge() -> StyleBoxFlat:
	var badge := StyleBoxFlat.new()
	badge.bg_color = Palette.TRACK
	badge.border_color = Palette.PANEL_BORDER
	badge.set_border_width_all(UiTokens.BORDER_THIN)
	badge.set_corner_radius_all(64)
	badge.content_margin_left = UiTokens.SPACE_2
	badge.content_margin_right = UiTokens.SPACE_2
	badge.content_margin_top = 1
	badge.content_margin_bottom = 1
	badge.anti_aliasing = true
	return badge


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
