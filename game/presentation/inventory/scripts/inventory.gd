extends Control
## Inventory screen in the style of Minecraft / Roblox (request of the user, 7/12): a grid
## of chunky square slots with each owned item turning as a small 3D model, a details
## pane, a hotbar that mirrors the four HUD quick access slots, and the actions
## "Colocar en el mundo" / "Guardar en inventario". It only shows what it receives and
## emits intents; R1 owns the inventory, the hotbar and the placing.
## Keys (team, 12/12), each shown as a keycap (theme/scripts/key_cap.gd): F (or RT on
## gamepad) "Colocar en el mundo", G "Guardar en inventario", Tab or Esc "Cerrar", 1-4
## assign the selected item to a hotbar slot. The hotbar has the exact format of the HUD
## quick access (figure by distance to the slot holding the selected item, item tint, slow
## turn). Public API: docs/contracts/presentation_inventory.md.

## The player asked to put [param item_id] on hotbar slot [param slot] (0-3, key 1-4) by
## dragging it, by pressing 1-4 with it selected or by clicking the slot. &"" clears the
## slot (right click). The view does not change its hotbar: R1 answers with set_hotbar.
signal hotbar_assign_requested(slot: int, item_id: StringName)
## "Colocar en el mundo" for the selected item (button, F or RT on gamepad).
signal place_requested(item_id: StringName)
## "Guardar en inventario" for the selected item (an item placed in the world; button or
## the G key).
signal store_requested(item_id: StringName)
## "Cerrar" button, the Tab key or ui_cancel (Esc).
signal close_requested

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const ItemPreview = preload("res://game/presentation/inventory/scripts/item_preview.gd")
const InventorySlot = preload("res://game/presentation/inventory/scripts/inventory_slot.gd")
const HotbarSlot = preload("res://game/presentation/inventory/scripts/inventory_hotbar_slot.gd")
const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const GlassButton = preload("res://game/presentation/inventory/scripts/inventory_glass_button.gd")
const ItemTint = preload("res://game/presentation/hud/scripts/hud_item_tint.gd")

## Default hotbar length; set_hotbar_size changes it before the screen enters the tree.
const HOTBAR_SIZE: int = 4
const QUICK_ACTIONS: Array[StringName] = [&"quick_1", &"quick_2", &"quick_3", &"quick_4"]
const COLUMNS: int = 6
## Rows always shown; more items add rows and the grid scrolls.
const MIN_ROWS: int = 4
const GAP: int = 10
const DETAILS_WIDTH: float = 440.0
## The big model sits in a glass heptagon (not a box) that is this much larger.
const BIG_SHAPE: float = 220.0
const BIG_SHAPE_KIND: int = QuickShape.Kind.HEPTAGON
## Each action has its own glass figure and tint.
const STORE_TINT := Palette.SLEEP
## The description keeps three lines of room, so the screen never changes size.
const DESCRIPTION_LINES: int = 3
const DESCRIPTION_LINE_HEIGHT: float = 30.0
## Glass look (HUD quick access and balance): a light dim, translucent plates.
const DIM_ALPHA: float = 0.35
const PANEL_ALPHA: float = 0.8
const RIM_ALPHA: float = 0.35
const OUTLINE_SIZE: int = 6
## Motion (team, 7/12: "anima todo eso"). Opening: the dim fades in, the panel pops from
## OPEN_SCALE with a soft overshoot, the grid slots and then the hotbar figures pop in one
## after another. Selecting: the big glass pops and the texts fade in. A hotbar slot that
## receives an item pops. reduce_motion skips all of it.
const OPEN_SCALE: float = 0.9
const OPEN_TIME: float = 0.34
const FADE_TIME: float = 0.2
const SLOT_POP_FROM: float = 0.45
const SLOT_POP_TIME: float = 0.3
const SLOT_STAGGER: float = 0.012
const HOTBAR_DELAY: float = 0.14
const HOTBAR_STAGGER: float = 0.06
const DETAIL_POP_FROM: float = 0.78
const DETAIL_POP_TIME: float = 0.36
const HOTBAR_POP_FROM: float = 1.3
const TITLE: String = "Inventario"
const CLOSE_TEXT: String = "Cerrar"
const PLACE_TEXT: String = "Colocar en el mundo"
const STORE_TEXT: String = "Guardar en inventario"
const HOTBAR_TITLE: String = "Acceso rápido"
const EMPTY_NAME: String = "Ranura vacía"
const EMPTY_DESCRIPTION: String = "Elige un objeto para ver sus detalles."
const NO_ITEMS: String = "No tienes objetos."
const ASSIGN_EMPTY_STATUS: String = "Elige un objeto para asignarlo al acceso rápido."
const NONE: StringName = &""

var show_store_action := true

var _items: Array[Dictionary] = []
var _hotbar_size: int = HOTBAR_SIZE
var _hotbar_ids: Array[StringName] = []
var _selected: StringName = NONE
var _hovered: InventorySlot = null
var _reduce_motion: bool = false

var _grid: GridContainer
var _scroll: ScrollContainer
var _slots: Array[InventorySlot] = []
var _hotbar: Array[HotbarSlot] = []
var _big_preview: ItemPreview
var _big_shape: QuickShape
var _detail_name: Label
var _detail_count: Label
var _detail_description: Label
var _place_button: Button
var _store_button: Button
var _close_button: Button
var _tip: PanelContainer
var _tip_target: InventorySlot = null
var _dim: ColorRect
var _panel: PanelContainer
## The panel's parent, scaled for the opening (a container would reset the panel's scale).
var _center: Control
var _big_holder: Control
var _shown_id: StringName = &"__none__"
var _open_tween: Tween
var _detail_tween: Tween
var _tip_label: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_hotbar_ids.resize(_hotbar_size)
	_hotbar_ids.fill(NONE)


func _ready() -> void:
	_build()
	KeyCap.attach(_close_button, ["Tab", "Esc"])
	KeyCap.attach(_place_button, ["F"])
	KeyCap.attach(_store_button, ["G"])
	_rebuild_grid()
	_refresh_hotbar()
	_refresh_details()
	visibility_changed.connect(_focus_selected_deferred)
	visibility_changed.connect(_on_visibility_changed)
	_focus_selected_deferred()
	_on_visibility_changed()


# --- Public API ---------------------------------------------------------------------

## Items owned, in display order. Each Dictionary: id (StringName, required),
## display_name (String), description (String), count (int), placeable (bool), placed
## (bool, the item is out in the world), model (a Mesh or a PackedScene with a Node3D
## root, or null: the slot then draws nothing and only the name shows, as the slot
## tooltip and in the detail panel; there are no 2D icons or letters), stand_flat (bool,
## stands a flat model upright, like the chips), icon_kind (optional hud_icon.gd Kind, only
## a tint hint when there is no model) and color (optional Color that tints its hotbar
## figure; by default it comes from the model's main material). Entries without id, or
## repeating one, are skipped with a warning. The selection is kept while its item is still there.
func set_items(items: Array) -> void:
	var had_items: bool = not _items.is_empty()
	_items.clear()
	var seen: Dictionary = {}
	for raw: Variant in items:
		if not raw is Dictionary:
			push_warning("Inventory.set_items: an entry is not a Dictionary; skipped.")
			continue
		var item: Dictionary = _normalize(raw)
		if item.id == NONE:
			push_warning("Inventory.set_items: an item without id was skipped.")
			continue
		if seen.has(item.id):
			push_warning("Inventory.set_items: repeated id '%s' skipped." % item.id)
			continue
		seen[item.id] = true
		_items.append(item)
	if _items.is_empty():
		_selected = NONE
	elif (not had_items or _selected != NONE) and _find(_selected).is_empty():
		_selected = _items[0].id
	if is_node_ready():
		_rebuild_grid()
		_refresh_hotbar()
		_refresh_details()


## Number of hotbar slots, mirroring the HUD quick access (1-4). Only before the screen
## enters the tree: the hotbar is built on _ready.
func set_hotbar_size(count: int) -> void:
	if is_node_ready():
		push_warning("Inventory.set_hotbar_size: the hotbar is already built; ignored.")
		return
	_hotbar_size = clampi(count, 1, QUICK_ACTIONS.size())
	_hotbar_ids.resize(_hotbar_size)
	_hotbar_ids.fill(NONE)


## Shows [param text] in the details pane until the next refresh (for example, why an
## item could not be stored).
func show_status(text: String) -> void:
	if is_node_ready():
		_detail_description.text = text


## Item ids on the hotbar slots, in key order; &"" (or a missing entry) is an empty
## slot. Ids that are not among the items show as empty.
func set_hotbar(ids: Array) -> void:
	for i in _hotbar_size:
		_hotbar_ids[i] = StringName(ids[i]) if i < ids.size() and ids[i] != null else NONE
	if is_node_ready():
		_refresh_hotbar()


func get_hotbar() -> Array[StringName]:
	return _hotbar_ids.duplicate()


func get_item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for item in _items:
		ids.append(item.id)
	return ids


## Selects [param item_id] (or nothing with &""); unknown ids are ignored.
func select_item(item_id: StringName) -> void:
	if item_id != NONE and _find(item_id).is_empty():
		push_warning("Inventory.select_item: unknown item '%s'." % item_id)
		return
	_selected = item_id
	if is_node_ready():
		_refresh_selection()


func get_selected_item() -> StringName:
	return _selected


## Stops the turning models (the reduce_motion option).
func set_reduce_motion(on: bool) -> void:
	_reduce_motion = on
	if not is_node_ready():
		return
	_big_preview.reduce_motion = on
	_big_shape.reduce_motion = on
	for slot in _slots:
		slot.set_reduce_motion(on)
	for slot in _hotbar:
		slot.set_reduce_motion(on)
	for button: Button in [_place_button, _store_button, _close_button]:
		button.reduce_motion = on


## True while the opening animation plays (tests).
func is_opening() -> bool:
	return _open_tween != null and _open_tween.is_running()


## Grid slot [param index] (tests).
func get_slot(index: int) -> InventorySlot:
	return _slots[index] if index >= 0 and index < _slots.size() else null


func get_slot_count() -> int:
	return _slots.size()


## Hotbar slot [param index], 0-4 (tests).
func get_hotbar_slot(index: int) -> HotbarSlot:
	return _hotbar[index] if index >= 0 and index < _hotbar.size() else null


func get_detail_name() -> String:
	return _detail_name.text


func get_detail_count_text() -> String:
	return _detail_count.text


func get_detail_description() -> String:
	return _detail_description.text


func get_detail_preview() -> ItemPreview:
	return _big_preview


func is_place_enabled() -> bool:
	return not _place_button.disabled


func is_store_enabled() -> bool:
	return not _store_button.disabled


## Text of the floating name tip, or "" while it is hidden (tests).
func get_tip_text() -> String:
	return _tip_label.text if _tip.visible else ""


# --- Input -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"use_item") and not event.is_echo():
		# A hotbar slot keeps its own right click (clear the slot).
		if _over_hotbar_slot():
			return
		if is_place_enabled():
			place_requested.emit(_selected)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"inventory") or event.is_action_pressed(&"ui_cancel"):
		close_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"inventory_store") and not event.is_echo():
		if is_store_enabled():
			store_requested.emit(_selected)
		get_viewport().set_input_as_handled()
		return
	for i in _hotbar_size:
		if event.is_action_pressed(QUICK_ACTIONS[i]):
			_assign(i, _selected)
			get_viewport().set_input_as_handled()
			return


## Whether the pointer is over a hotbar slot (it owns right click to clear).
func _over_hotbar_slot() -> bool:
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null:
		if control.get_script() == HotbarSlot:
			return true
		control = control.get_parent_control()
	return false


# --- Building ----------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	_dim = dim
	dim.name = "Dim"
	dim.color = Color(Palette.OUTLINE, DIM_ALPHA)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	_center = center
	center.name = "Center"
	center.resized.connect(func() -> void: center.pivot_offset = center.size * 0.5)
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	_panel = panel
	panel.name = "Panel"
	panel.add_theme_stylebox_override(&"panel", _glass_style(Palette.PANEL, PANEL_ALPHA, UiTokens.SPACE_6))
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	header.name = "Header"
	layout.add_child(header)
	var title := Label.new()
	title.name = "Title"
	title.text = TITLE
	title.theme_type_variation = &"TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outline(title)
	header.add_child(title)
	_close_button = _glass_button("CloseButton", CLOSE_TEXT, GlassButton.Figure.OCTAGON, QuickShape.NEUTRAL)
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close_requested.emit)
	header.add_child(_close_button)

	var body := HBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override(&"separation", UiTokens.SPACE_5)
	layout.add_child(body)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(
		COLUMNS * InventorySlot.SIDE + (COLUMNS - 1) * GAP + UiTokens.SPACE_2,
		MIN_ROWS * InventorySlot.SIDE + (MIN_ROWS - 1) * GAP + UiTokens.SPACE_2)
	body.add_child(_scroll)
	var grid_margin := MarginContainer.new()
	grid_margin.name = "GridMargin"
	UiTokens.margin(grid_margin, UiTokens.SPACE_1)
	_scroll.add_child(grid_margin)
	_grid = GridContainer.new()
	_grid.name = "Grid"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", GAP)
	_grid.add_theme_constant_override(&"v_separation", GAP)
	grid_margin.add_child(_grid)
	body.add_child(_build_details())

	var line := HSeparator.new()
	line.name = "Line"
	line.add_theme_stylebox_override(&"separator", _line_style())
	layout.add_child(line)
	var hotbar_header := HBoxContainer.new()
	hotbar_header.name = "HotbarHeader"
	hotbar_header.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	layout.add_child(hotbar_header)
	var hotbar_title := Label.new()
	hotbar_title.name = "HotbarTitle"
	hotbar_title.text = HOTBAR_TITLE
	hotbar_title.theme_type_variation = &"BoldLabel"
	_outline(hotbar_title)
	hotbar_header.add_child(hotbar_title)
	var hotbar_row := HBoxContainer.new()
	hotbar_row.name = "Hotbar"
	hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_row.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	layout.add_child(hotbar_row)
	for i in _hotbar_size:
		var slot := HotbarSlot.new()
		slot.name = "HotbarSlot%d" % (i + 1)
		slot.setup(i, QuickShape.kind_for_distance(-1))
		slot.set_reduce_motion(_reduce_motion)
		slot.pressed.connect(func() -> void: _assign(i, _selected))
		slot.item_dropped.connect(func(item_id: StringName) -> void: _assign(i, item_id))
		slot.clear_requested.connect(func() -> void: hotbar_assign_requested.emit(i, NONE))
		hotbar_row.add_child(slot)
		_hotbar.append(slot)

	_tip = PanelContainer.new()
	_tip.name = "NameTip"
	_tip.top_level = true
	_tip.visible = false
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_theme_stylebox_override(&"panel", UiTokens.chip_style(Palette.TRACK))
	_tip_label = Label.new()
	_tip_label.name = "Label"
	_tip_label.theme_type_variation = &"BoldLabel"
	_tip_label.add_theme_font_size_override(&"font_size", UiTokens.CAPTION + 2)
	_tip.add_child(_tip_label)
	add_child(_tip)


func _build_details() -> Control:
	var details := PanelContainer.new()
	details.name = "Details"
	details.custom_minimum_size = Vector2(DETAILS_WIDTH, 0.0)
	var open := StyleBoxEmpty.new()
	open.set_content_margin_all(UiTokens.SPACE_3)
	details.add_theme_stylebox_override(&"panel", open)
	var list := VBoxContainer.new()
	list.name = "List"
	list.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	details.add_child(list)
	_big_shape = QuickShape.new()
	_big_shape.name = "BigShape"
	# The holder sits in the list; the shape inside it keeps the scale of its pop.
	_big_holder = Control.new()
	_big_holder.name = "BigHolder"
	_big_holder.custom_minimum_size = Vector2.ONE * BIG_SHAPE
	_big_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_big_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(_big_holder)
	_big_shape.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big_shape.resized.connect(func() -> void: _big_shape.pivot_offset = _big_shape.size * 0.5)
	_big_shape.border_width = UiTokens.BORDER
	_big_shape.selected = true
	_big_shape.set_kind(BIG_SHAPE_KIND, false)
	_big_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_shape.resized.connect(_layout_big_preview)
	_big_holder.add_child(_big_shape)
	_big_preview = ItemPreview.new()
	_big_preview.name = "BigPreview"
	_big_preview.resolution = 192
	_big_preview.spinning = true  # The one preview that turns: the selected item.
	_big_shape.add_child(_big_preview)
	_detail_name = Label.new()
	_detail_name.name = "Name"
	_detail_name.theme_type_variation = &"SubtitleLabel"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(_detail_name)
	list.add_child(_detail_name)
	_detail_count = Label.new()
	_detail_count.name = "Count"
	_detail_count.theme_type_variation = &"MutedLabel"
	_detail_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(_detail_count)
	list.add_child(_detail_count)
	_detail_description = Label.new()
	_detail_description.name = "Description"
	_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_description.add_theme_font_size_override(&"font_size", UiTokens.CAPTION + 2)
	_detail_description.max_lines_visible = DESCRIPTION_LINES
	_detail_description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_description.custom_minimum_size = Vector2(0.0, DESCRIPTION_LINE_HEIGHT * DESCRIPTION_LINES)
	list.add_child(_detail_description)
	_place_button = _glass_button("PlaceButton", PLACE_TEXT, GlassButton.Figure.CHEVRON, Palette.BUTTON)
	_place_button.pressed.connect(func() -> void:
		if _selected != NONE:
			place_requested.emit(_selected))
	list.add_child(_place_button)
	_store_button = _glass_button("StoreButton", STORE_TEXT, GlassButton.Figure.OCTAGON, STORE_TINT)
	_store_button.pressed.connect(func() -> void:
		if _selected != NONE:
			store_requested.emit(_selected))
	list.add_child(_store_button)
	_store_button.visible = show_store_action
	return details


## A glass action button (inventory_glass_button.gd) with its own figure and tint.
func _glass_button(node_name: String, text: String, figure: int, tint: Color) -> Button:
	var button := GlassButton.new()
	button.name = node_name
	button.text = text
	button.figure = figure
	button.tint = tint
	return button


## Keeps the big model inside the content square of its glass figure.
func _layout_big_preview() -> void:
	var content: Rect2 = _big_shape.get_content_rect()
	_big_preview.position = content.position
	_big_preview.size = content.size


## Translucent glass plate with the faint light rim of the HUD figures, so the world
## still reads behind the screen.
func _glass_style(fill: Color, alpha: float, padding: int) -> StyleBoxFlat:
	var box := UiTokens.box(Color(fill, alpha), UiTokens.RADIUS_L, padding, padding)
	box.set_border_width_all(UiTokens.BORDER)
	box.border_color = Color(Palette.TEXT_MUTED, RIM_ALPHA)
	box.anti_aliasing = true
	return box


## Labels without a plate behind them get the dark outline of the HUD balance.
func _outline(label: Label) -> void:
	label.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)


func _line_style() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = Palette.PANEL_BORDER
	line.thickness = UiTokens.BORDER_THIN
	return line


# --- Refresh -----------------------------------------------------------------------

func _rebuild_grid() -> void:
	var wanted: int = maxi(MIN_ROWS * COLUMNS, ceili(_items.size() / float(COLUMNS)) * COLUMNS)
	while _slots.size() < wanted:
		var slot := InventorySlot.new()
		slot.name = "Slot%d" % (_slots.size() + 1)
		slot.set_reduce_motion(_reduce_motion)
		slot.focus_entered.connect(_on_slot_focused.bind(slot))
		slot.focus_exited.connect(_refresh_tip)
		slot.pressed.connect(_on_slot_pressed.bind(slot))
		slot.mouse_entered.connect(_on_slot_hovered.bind(slot, true))
		slot.mouse_exited.connect(_on_slot_hovered.bind(slot, false))
		_grid.add_child(slot)
		_slots.append(slot)
	while _slots.size() > wanted:
		var extra: InventorySlot = _slots.pop_back()
		_grid.remove_child(extra)
		extra.queue_free()
	for i in _slots.size():
		_slots[i].set_item(_items[i] if i < _items.size() else {})
	_refresh_selection()


func _refresh_selection() -> void:
	for slot in _slots:
		slot.set_selected(_selected != NONE and slot.get_item_id() == _selected)
	for slot in _hotbar:
		slot.set_marked(_selected != NONE and slot.get_item_id() == _selected)
	_refresh_hotbar_shapes()
	_refresh_details()
	_refresh_tip()


func _refresh_details() -> void:
	var item: Dictionary = _find(_selected)
	if item.is_empty():
		_big_preview.set_model(null)
		_big_shape.tint = QuickShape.NEUTRAL
		_detail_name.text = EMPTY_NAME if not _items.is_empty() else NO_ITEMS
		_detail_count.text = ""
		_detail_description.text = EMPTY_DESCRIPTION if not _items.is_empty() else ""
		_place_button.disabled = true
		_store_button.disabled = true
		return
	if item.id != _shown_id:
		_shown_id = item.id
		_pop_details()
	_big_preview.set_model(item.model, bool(item.get("stand_flat", false)) or item.get("icon_kind", -1) == HudIcon.Kind.PAPAS)
	_big_preview.reduce_motion = _reduce_motion
	_big_shape.tint = ItemTint.resolve(item.get("color", Color(0, 0, 0, 0)), item.model, item.get("icon_kind", -1))
	_detail_name.text = item.display_name
	_detail_count.text = "Cantidad: ×%d" % item.count if item.count > 0 else ""
	_detail_description.text = item.description
	_place_button.disabled = not (item.placeable and item.count > 0)
	_store_button.disabled = not show_store_action or not item.placed


func _refresh_hotbar() -> void:
	for i in _hotbar.size():
		var before: StringName = _hotbar[i].get_item_id()
		_hotbar[i].set_item(_find(_hotbar_ids[i]))
		var now: StringName = _hotbar[i].get_item_id()
		if now != before and now != NONE:
			_hotbar[i].pop_in(HOTBAR_POP_FROM, DETAIL_POP_TIME)
		_hotbar[i].set_marked(_selected != NONE and _hotbar_ids[i] == _selected)
	_refresh_hotbar_shapes()


## Figures by distance to the marked slot, as in the HUD quick access. An empty slot
## keeps the neutral hexagon: the distance figures belong to the slots that hold an item.
func _refresh_hotbar_shapes() -> void:
	var marked: int = -1
	for i in _hotbar.size():
		if _hotbar[i].is_marked():
			marked = i
	var kinds: Array[int] = QuickShape.kinds_for_selection(marked, _hotbar.size())
	for i in _hotbar.size():
		var kind: int = QuickShape.Kind.HEXAGON if _hotbar[i].get_item_id() == NONE else kinds[i]
		_hotbar[i].set_shape_kind(kind, is_inside_tree())


## The name tip floats above the hovered slot, or above the focused one.
func _refresh_tip() -> void:
	if _tip == null:
		return
	var target: InventorySlot = _hovered
	if target == null:
		for slot in _slots:
			if slot.has_focus():
				target = slot
	if target == null or target.is_empty() or not target.is_visible_in_tree():
		_tip_target = null
		_tip.visible = false
		return
	_tip_target = target
	_tip_label.text = target.get_item().display_name
	_tip.reset_size()
	_tip.visible = true
	_place_tip.call_deferred(target)


func _notification(what: int) -> void:
	# A hidden control still gets _process every frame, and READY turns it back on:
	# only run it while it can be seen.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	# The name is a top-level plate: it does not inherit the opening scale of the panel,
	# so it follows its slot again every frame while the screen opens or resizes.
	if _tip_target != null and _tip.visible and is_visible_in_tree():
		_place_tip(_tip_target)


func _place_tip(target: InventorySlot) -> void:
	if not is_instance_valid(target) or not _tip.visible:
		return
	_tip.reset_size()
	var rect: Rect2 = target.get_global_rect()
	# The name is a floating plate over the dim, above the panel: every row gets the same
	# anchor, so the tip never covers the grid, the title or the details pane.
	var pos := Vector2(rect.get_center().x - _tip.size.x * 0.5, _panel.get_global_rect().position.y - _tip.size.y - UiTokens.SPACE_2)
	var screen: Rect2 = get_viewport_rect()
	pos.x = clampf(pos.x, screen.position.x, screen.end.x - _tip.size.x)
	pos.y = maxf(pos.y, screen.position.y)
	_tip.global_position = pos.round()


func _on_slot_focused(slot: InventorySlot) -> void:
	_selected = slot.get_item_id()
	_refresh_selection()


func _on_slot_pressed(slot: InventorySlot) -> void:
	_selected = slot.get_item_id()
	_refresh_selection()


func _on_slot_hovered(slot: InventorySlot, inside: bool) -> void:
	if inside:
		_hovered = slot
	elif _hovered == slot:
		_hovered = null
	_refresh_tip()


func _assign(slot: int, item_id: StringName) -> void:
	if item_id == NONE or _find(item_id).is_empty():
		show_status(ASSIGN_EMPTY_STATUS)
		return
	hotbar_assign_requested.emit(slot, item_id)


func _focus_selected_deferred() -> void:
	_focus_selected.call_deferred()


func _focus_selected() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _slots.is_empty():
		return
	var target: InventorySlot = _slots[0]
	for slot in _slots:
		if _selected != NONE and slot.get_item_id() == _selected:
			target = slot
	if is_instance_valid(target) and target.is_visible_in_tree():
		target.grab_focus()


func _find(item_id: StringName) -> Dictionary:
	if item_id == NONE:
		return {}
	for item in _items:
		if item.id == item_id:
			return item
	return {}


static func _normalize(raw: Dictionary) -> Dictionary:
	var model: Resource = raw.get("model", null) as Resource
	if model != null and not ItemPreview.is_valid_model(model):
		push_warning("Inventory.set_items: the model of '%s' is not a Mesh or a 3D scene; skipped." % raw.get("id", ""))
		model = null
	var item_id := StringName(str(raw.get("id", "")))
	return {
		"id": item_id,
		"display_name": str(raw.get("display_name", item_id)),
		"description": str(raw.get("description", "")),
		"count": maxi(int(raw.get("count", 0)), 0),
		"placeable": bool(raw.get("placeable", false)),
		"placed": bool(raw.get("placed", false)),
		"model": model,
		"icon_kind": int(raw.get("icon_kind", -1)),
		"stand_flat": bool(raw.get("stand_flat", false)),
		"color": raw.get("color", Color(0, 0, 0, 0)) if raw.get("color") is Color else Color(0, 0, 0, 0),
	}


# --- Motion ------------------------------------------------------------------------

func _on_visibility_changed() -> void:
	if visible and is_inside_tree():
		_play_open()


func _play_open() -> void:
	if _open_tween != null:
		_open_tween.kill()
	if _reduce_motion:
		_center.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		_dim.modulate.a = 1.0
		return
	_dim.modulate.a = 0.0
	_panel.modulate.a = 0.0
	_center.scale = Vector2.ONE * OPEN_SCALE
	var shown: int = mini(_slots.size(), MIN_ROWS * COLUMNS)
	for i in shown:
		_slots[i].modulate.a = 0.0
	for slot in _hotbar:
		slot.modulate.a = 0.0
	# The containers place the slots on the next frame; the pops scale around their
	# centers, so they start once the layout exists.
	_open_tween = create_tween()
	_open_tween.tween_interval(0.0)
	_open_tween.tween_callback(_play_open_steps)


func _play_open_steps() -> void:
	if not visible:
		return
	_open_tween = create_tween().set_parallel()
	# Explicit starts: a container resets its children's scale when it lays them out.
	_open_tween.tween_property(_dim, "modulate:a", 1.0, FADE_TIME).from(0.0)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, FADE_TIME).from(0.0)
	_open_tween.tween_property(_center, "scale", Vector2.ONE, OPEN_TIME).from(Vector2.ONE * OPEN_SCALE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var shown: int = mini(_slots.size(), MIN_ROWS * COLUMNS)
	for i in shown:
		_slots[i].pop_in(SLOT_POP_FROM, SLOT_POP_TIME, i * SLOT_STAGGER, true)
	for i in _hotbar.size():
		_hotbar[i].pop_in(SLOT_POP_FROM, SLOT_POP_TIME, HOTBAR_DELAY + i * HOTBAR_STAGGER, true)


## Scales [param node] from [param from] to 1 with an overshoot after [param delay];
## [param fade] also fades it in.
func _pop(node: Control, from: float, time: float, delay: float, fade: bool = false) -> void:
	if _reduce_motion or not is_inside_tree():
		node.scale = Vector2.ONE
		node.modulate.a = 1.0
		return
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * from
	if fade:
		node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2.ONE, time).from(Vector2.ONE * from).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if fade:
		tween.tween_property(node, "modulate:a", 1.0, time * 0.6).from(0.0).set_delay(delay)


## The big glass pops and the texts fade in when the selection changes.
func _pop_details() -> void:
	if _reduce_motion or not is_inside_tree():
		return
	_pop(_big_shape, DETAIL_POP_FROM, DETAIL_POP_TIME, 0.0)
	if _detail_tween != null:
		_detail_tween.kill()
	_detail_tween = create_tween().set_parallel()
	var labels: Array[Control] = [_detail_name, _detail_count, _detail_description]
	for i in labels.size():
		labels[i].modulate.a = 0.0
		_detail_tween.tween_property(labels[i], "modulate:a", 1.0, FADE_TIME).set_delay(0.04 * i)
