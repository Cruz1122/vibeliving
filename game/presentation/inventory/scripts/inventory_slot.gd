extends Button
## One chunky square slot of the inventory grid (Minecraft / Roblox feel): a dark box with
## a heavier bottom edge, the item centered as a small turning 3D model (or its drawn
## icon), and a count badge in the bottom right corner ("×4") when there is more than one.
## An empty slot keeps its box, dimmer. The selected slot gets the light outline of the
## HUD (TEXT_MUTED, 2 px); keyboard and gamepad focus use the theme's single ring.
## Items can be dragged to the hotbar. Internal to inventory.tscn.

signal drag_started(item_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const ItemPreview = preload("res://game/presentation/inventory/scripts/item_preview.gd")

const SIDE: float = 112.0
const RADIUS: int = UiTokens.RADIUS_M
const BEVEL: int = 5
const EMPTY_ALPHA: float = 0.55
const CONTENT_SHARE: float = 0.78
## Drag payload key, shared with the hotbar slots.
const DRAG_KEY: String = "inventory_item"

var _item: Dictionary = {}
var _selected: bool = false
var _preview: ItemPreview
var _icon: Control
var _letter: Label
var _count: Label


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIDE
	focus_mode = Control.FOCUS_ALL
	toggle_mode = false
	clip_contents = false
	_preview = ItemPreview.new()
	_preview.name = "Preview"
	add_child(_preview)
	_icon = HudIcon.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_letter = Label.new()
	_letter.name = "Letter"
	_letter.theme_type_variation = &"BoldLabel"
	_letter.add_theme_font_size_override(&"font_size", UiTokens.TITLE)
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letter)
	_count = Label.new()
	_count.name = "Count"
	_count.theme_type_variation = &"BoldLabel"
	_count.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_count.add_theme_constant_override(&"outline_size", 6)
	_count.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	add_theme_stylebox_override(&"focus", FocusRing.ring(RADIUS))
	resized.connect(_layout)
	_refresh()


## Shows [param item] (a normalized item of inventory.gd) or an empty slot with {}.
func set_item(item: Dictionary) -> void:
	_item = item
	_refresh()


func get_item() -> Dictionary:
	return _item


func get_item_id() -> StringName:
	return _item.get("id", &"")


func is_empty() -> bool:
	return _item.is_empty()


func set_selected(selected: bool) -> void:
	_selected = selected
	_refresh()


func is_selected() -> bool:
	return _selected


func get_count_text() -> String:
	return _count.text


func get_preview() -> ItemPreview:
	return _preview


func set_reduce_motion(on: bool) -> void:
	_preview.reduce_motion = on


func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_empty():
		return null
	if get_viewport() != null and get_viewport().gui_is_dragging():
		set_drag_preview(_make_drag_ghost())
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
	_preview.set_model(model)
	var icon_kind: int = _item.get("icon_kind", -1)
	_preview.visible = _preview.has_model()
	_icon.visible = not empty and not _preview.has_model() and icon_kind >= 0
	if _icon.visible:
		_icon.kind = icon_kind
	_letter.visible = not empty and not _preview.has_model() and icon_kind < 0
	_letter.text = String(_item.get("display_name", "?")).left(1).to_upper()
	var amount: int = _item.get("count", 0)
	_count.text = "×%d" % amount if amount > 1 else ""
	focus_mode = Control.FOCUS_ALL
	tooltip_text = ""
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, _make_box(state))
	_layout()


func _layout() -> void:
	var side: float = minf(size.x, size.y) * CONTENT_SHARE
	var content := Rect2((size - Vector2.ONE * side) * 0.5 - Vector2(0.0, BEVEL * 0.5), Vector2.ONE * side)
	for node: Control in [_preview, _icon, _letter]:
		node.position = content.position
		node.size = content.size
	var count_size: Vector2 = _count.get_combined_minimum_size()
	_count.size = count_size
	_count.position = size - count_size - Vector2(UiTokens.SPACE_2, BEVEL + UiTokens.SPACE_1 * 0.5)


## Chunky box: PANEL fill, a PANEL_BORDER rim with a heavier bottom edge (the Minecraft
## bevel), lighter on hover, the light outline when selected.
func _make_box(state: StringName) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.PANEL if not is_empty() else Color(Palette.TRACK, EMPTY_ALPHA)
	if state == &"hover" or state == &"hover_pressed":
		box.bg_color = Palette.PANEL_BORDER.lerp(Palette.PANEL, 0.35)
	box.set_corner_radius_all(RADIUS)
	box.set_border_width_all(UiTokens.BORDER)
	box.border_width_bottom = BEVEL
	box.border_color = Palette.TEXT_MUTED if _selected else Palette.PANEL_BORDER
	if is_empty() and not _selected:
		box.border_color = Color(Palette.PANEL_BORDER, 0.7)
	box.anti_aliasing = true
	return box
