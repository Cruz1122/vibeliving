extends SceneTree
## Headless test for the inventory screen (Minecraft / Roblox style, request of 7/12):
## items, empty slots, 3D previews, details, actions (buttons and keys F / G), hotbar
## requests (drag, keys 1-4, click, right click), the hotbar in the HUD quick access
## format (figures by distance, item tint, keycaps), name tip, keyboard focus and the
## playground wiring
## (docs/contracts/presentation_inventory.md).
## Run: godot --headless --path . -s res://game/presentation/inventory/tests/test_inventory.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const K = QuickShape.Kind
const InventoryScene: PackedScene = preload("res://game/presentation/inventory/inventory.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/inventory/inventory_playground.tscn")

var _failures: int = 0


func _initialize() -> void:
	await _test_items_and_grid()
	await _test_details_and_actions()
	await _test_hotbar_requests()
	await _test_close_and_keys()
	await _test_hotbar_size_and_status()
	await _test_motion()
	await _test_focus_and_tip()
	await _test_tip_rows()
	await _test_item_without_model_keeps_its_name()
	await _test_previews()
	await _test_many_items_and_layout()
	await _test_playground()
	if _failures == 0:
		print("PASS test_inventory")
	quit(1 if _failures > 0 else 0)


func _items() -> Array[Dictionary]:
	return [
		{"id": &"phone", "display_name": "Celular", "description": "Tu celular.", "count": 1, "placeable": false, "model": BoxMesh.new(), "icon_kind": 2},
		{"id": &"waste_station", "display_name": "WasteStation", "description": "Consola.", "count": 1, "placeable": true, "model": null, "icon_kind": -1},
		{"id": &"papas", "display_name": "Papas", "description": "Bolsa de papas.", "count": 4, "placeable": false, "model": null, "icon_kind": 4},
		{"id": &"laptop", "display_name": "Portátil básico", "description": "Portátil.", "count": 0, "placeable": true, "placed": true, "model": CylinderMesh.new(), "icon_kind": -1},
	]


func _test_items_and_grid() -> void:
	var inv: Control = await _make()
	_check(inv.get_slot_count() == 24, "a 6x4 grid of slots, empty ones included (%d)" % inv.get_slot_count())
	_check(inv.get_item_ids().is_empty() and inv.get_slot(0).is_empty(), "no items until they are received")
	_check(inv.get_detail_name() == "No tienes objetos." and not inv.is_place_enabled() and not inv.is_store_enabled(), "empty inventory: nothing to act on")
	inv.set_items(_items())
	_check(inv.get_item_ids() == [&"phone", &"waste_station", &"papas", &"laptop"], "items in the order received")
	_check(inv.get_slot(0).get_item_id() == &"phone" and inv.get_slot(4).is_empty(), "items fill the first slots, the rest stay empty")
	_check(inv.get_slot(2).get_count_text() == "×4", "count badge ×4 (%s)" % inv.get_slot(2).get_count_text())
	_check(inv.get_slot(0).get_count_text() == "", "a single unit shows no badge")
	_check(inv.get_selected_item() == &"phone", "the first item is selected")
	_check(inv.get_slot(0).is_selected() and not inv.get_slot(1).is_selected(), "only the selected slot is marked")
	_check(inv.get_slot(0).size.is_equal_approx(inv.get_slot(23).size) and is_equal_approx(inv.get_slot(0).size.x, inv.get_slot(0).size.y), "square slots of one size")
	_check(inv.get_slot(0).get_theme_stylebox(&"focus") is StyleBoxEmpty, "slots draw no box ring")
	inv.get_slot(0).grab_focus()
	var ring: Control = inv.get_slot(0).get_focus_ring()
	var ring_points: PackedVector2Array = ring.get_ring()
	var figure: PackedVector2Array = inv.get_slot(0).shape_outline()
	_check(ring.is_shown() and not inv.get_slot(1).get_focus_ring().is_shown(), "only the focused slot draws its ring")
	_check(ring_points.size() >= 6 and Geometry2D.clip_polygons(figure, ring_points).is_empty(),
		"the focus ring follows the hexagon, just outside it")
	var picked: Control = inv.get_slot(0).get_shape()
	var plain: Control = inv.get_slot(1).get_shape()
	_check(picked.selected and not plain.selected,
		"the selection is the strong glass, like the HUD selection")
	_check(inv.get_slot(0).get_theme_stylebox(&"normal") is StyleBoxEmpty, "slots draw no box, only the glass figure")
	_check(not inv.get_slot(2).get_shape().tint.is_equal_approx(QuickShape.NEUTRAL)
		and inv.get_slot(10).get_shape().tint.is_equal_approx(QuickShape.NEUTRAL),
		"an item tints its glass; an empty slot stays neutral")

	var bad: Array = []
	bad.append_array(_items())
	bad.append({"display_name": "Sin id"})
	bad.append({"id": &"papas", "display_name": "Repetida"})
	bad.append("not a dictionary")
	bad.append({"id": &"bad_model", "model": GradientTexture1D.new()})
	inv.set_items(bad)
	_check(inv.get_item_ids() == [&"phone", &"waste_station", &"papas", &"laptop", &"bad_model"], "entries without id, repeated or not dictionaries are skipped")
	_check(not inv.get_slot(4).get_preview().has_model() and _has_no_2d_art(inv.get_slot(4)), "an invalid model is ignored without falling back to a 2D icon")
	_check(inv.get_slot(4).tooltip_text == "bad_model", "an invalid model still leaves the item named in its tooltip")
	inv.select_item(&"papas")
	inv.set_items(_items())
	_check(inv.get_selected_item() == &"papas", "the selection is kept while its item is there")
	var fewer: Array = []
	fewer.append_array(_items().slice(0, 2))
	inv.set_items(fewer)
	_check(inv.get_selected_item() == &"phone", "the selection moves to the first item when its item leaves")
	inv.select_item(&"sandwich")
	_check(inv.get_selected_item() == &"phone", "an unknown id is ignored")
	inv.free()


func _test_details_and_actions() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	var places: Array[StringName] = []
	var stores: Array[StringName] = []
	inv.place_requested.connect(func(id: StringName) -> void: places.append(id))
	inv.store_requested.connect(func(id: StringName) -> void: stores.append(id))
	inv.select_item(&"papas")
	_check(inv.get_detail_name() == "Papas" and inv.get_detail_count_text() == "Cantidad: ×4" and inv.get_detail_description() == "Bolsa de papas.", "details show name, count and description")
	_check(not inv.is_place_enabled() and not inv.is_store_enabled(), "a consumable can be neither placed nor stored")
	inv.select_item(&"waste_station")
	_check(inv.is_place_enabled() and not inv.is_store_enabled(), "a placeable item in the inventory can be placed")
	inv.get_node("Center/Panel/Layout/Body/Details/List/PlaceButton").pressed.emit()
	_check(places == [&"waste_station"], "Colocar en el mundo emits place_requested")
	inv.select_item(&"laptop")
	_check(not inv.is_place_enabled() and inv.is_store_enabled(), "an item out in the world can only be stored")
	inv.get_node("Center/Panel/Layout/Body/Details/List/StoreButton").pressed.emit()
	_check(stores == [&"laptop"], "Guardar en inventario emits store_requested")
	var both: Array[Dictionary] = _items()
	both[3]["count"] = 2
	inv.set_items(both)
	inv.select_item(&"laptop")
	_check(inv.is_place_enabled() and inv.is_store_enabled(), "with units in the inventory and one placed, both actions apply")
	inv.select_item(&"")
	_check(inv.get_detail_name() == "Ranura vacía" and not inv.is_place_enabled(), "nothing selected: empty details")
	var size_before: Vector2 = inv.get_node("Center/Panel").size
	inv.select_item(&"waste_station")
	await process_frame
	inv.set_items([{"id": &"long", "display_name": "Objeto", "description": "Una descripción muy larga ".repeat(20), "count": 1}])
	await process_frame
	await process_frame
	_check(inv.get_node("Center/Panel").size.is_equal_approx(size_before), "a long description does not resize the screen (%s vs %s)" % [inv.get_node("Center/Panel").size, size_before])
	inv.free()


func _test_hotbar_requests() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	var requests: Array = []
	inv.hotbar_assign_requested.connect(func(slot: int, id: StringName) -> void: requests.append([slot, id]))
	var kinds: Array[int] = []
	for i in 4:
		kinds.append(inv.get_hotbar_slot(i).get_shape_kind())
	_check(kinds == [K.HEXAGON, K.HEXAGON, K.HEXAGON, K.HEXAGON], "no marked slot: neutral hexagons, as in the HUD (%s)" % [kinds])
	inv.set_hotbar([&"phone", &"", &"papas"])
	kinds.clear()
	for i in 4:
		kinds.append(inv.get_hotbar_slot(i).get_shape_kind())
	_check(kinds == [K.CIRCLE, K.HEXAGON, K.HEXAGON, K.HEXAGON], "the marked slot takes the distance figure; empty slots keep the neutral hexagon (%s)" % [kinds])
	inv.set_hotbar([&"phone", &"waste_station", &"papas", &"laptop"])
	kinds.clear()
	for i in 4:
		kinds.append(inv.get_hotbar_slot(i).get_shape_kind())
	_check(kinds == [K.CIRCLE, K.HEPTAGON, K.HEXAGON, K.PENTAGON], "filled slots follow the distance to the marked slot, as in the HUD (%s)" % [kinds])
	inv.set_hotbar([&"phone", &"", &"papas"])
	await create_timer(0.3).timeout
	_check(is_equal_approx(inv.get_hotbar_slot(0).get_shape_scale(), 1.2), "the marked slot grows to 120 %% like the HUD selection (%.2f)" % inv.get_hotbar_slot(0).get_shape_scale())
	_check(inv.get_hotbar_slot(1).get_tint().is_equal_approx(QuickShape.NEUTRAL), "an empty slot has the neutral glass")
	_check(inv.get_hotbar_slot(2).get_tint().s > 0.3, "an item tints its glass (%s)" % inv.get_hotbar_slot(2).get_tint())
	for i in 4:
		_check(inv.get_hotbar_slot(i).get_key_cap().get_glyph() == str(i + 1), "hotbar slot %d shows its keycap" % (i + 1))
	inv.select_item(&"papas")
	_check(inv.get_hotbar_slot(2).get_shape_kind() == K.CIRCLE and inv.get_hotbar_slot(0).get_shape_kind() == K.HEXAGON, "the figures follow the marked slot")
	inv.select_item(&"phone")
	_check(inv.get_hotbar() == [&"phone", &"", &"papas", &""], "missing hotbar entries are empty")
	_check(inv.get_hotbar_slot(0).get_name_text() == "Celular" and inv.get_hotbar_slot(1).get_name_text() == "Vacío", "hotbar shows names, Vacío when empty")
	_check(inv.get_hotbar_slot(0).get_preview().has_model(), "the hotbar shows the item model")
	_check(inv.get_hotbar_slot(0).is_marked() and not inv.get_hotbar_slot(2).is_marked(), "the hotbar slot with the selected item is marked")
	inv.set_hotbar([&"ghost"])
	_check(inv.get_hotbar_slot(0).get_item_id() == &"", "an id that is not an item shows as empty")

	var data: Variant = inv.get_slot(2)._get_drag_data(Vector2.ZERO)
	_check(data is Dictionary and data.get("inventory_item") == &"papas", "dragging a slot carries its item")
	_check(inv.get_slot(5)._get_drag_data(Vector2.ZERO) == null, "an empty slot cannot be dragged")
	var target: Control = inv.get_hotbar_slot(3)
	_check(target._can_drop_data(Vector2.ZERO, data) and not target._can_drop_data(Vector2.ZERO, {"other": 1}), "the hotbar accepts inventory items only")
	target._drop_data(Vector2.ZERO, data)
	_check(requests.back() == [3, &"papas"], "dropping on slot 4 asks for it (%s)" % [requests.back()])
	_check(inv.get_hotbar()[3] == &"", "the view does not change its hotbar by itself")

	inv.select_item(&"waste_station")
	inv.get_hotbar_slot(1).pressed.emit()
	_check(requests.back() == [1, &"waste_station"], "clicking a hotbar slot assigns the selected item")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	inv.get_hotbar_slot(2)._gui_input(right)
	_check(requests.back() == [2, &""], "right click asks to clear the slot")
	inv.select_item(&"")
	var before: int = requests.size()
	inv.get_hotbar_slot(3).pressed.emit()
	_check(requests.size() == before, "clicking with nothing selected asks nothing")
	_check(inv.get_detail_description().contains("Elige un objeto") and inv.get_detail_description().contains("asignar"),
		"clicking a hotbar slot with nothing selected explains how to assign (got '%s')" % inv.get_detail_description())
	inv.set_items(_items())
	_check(inv.get_selected_item() == &"", "refreshing items keeps an explicit empty selection")

	# Real mouse drag shows a drag preview ghost following the cursor (A18-013 / Req 3).
	inv.set_reduce_motion(true)
	await process_frame
	var drag_slot: Control = inv.get_slot(2)
	var start_pos: Vector2 = drag_slot.get_global_rect().get_center()
	# The ghost is what set_drag_preview received: papas has no model, so it is a name tag.
	# Godot hangs it off the inventory's root control, outside the slot grid, as a top-level
	# node that follows the pointer (the hover name tip is a plain, non-top-level label).
	var ghosts: Array[Label] = []
	var on_added := func(node: Node) -> void:
		if node is Label and (node as Label).text == "Papas" and node.get_parent() == inv:
			ghosts.append(node)
	node_added.connect(on_added)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start_pos
	press.global_position = start_pos
	root.push_input(press, true)
	await process_frame
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = start_pos + Vector2(30, 0)
	drag.global_position = start_pos + Vector2(30, 0)
	drag.relative = Vector2(30, 0)
	root.push_input(drag, true)
	await process_frame
	_check(root.gui_is_dragging(), "dragging an occupied inventory slot starts a drag")
	var previews := ghosts.filter(func(g: Label) -> bool: return is_instance_valid(g) and g.top_level)
	_check(previews.size() == 1,
		"dragging an occupied inventory slot sets a drag preview with the item name (labels: %d, previews: %d)" % [ghosts.size(), previews.size()])
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = start_pos + Vector2(30, 0)
	release.global_position = start_pos + Vector2(30, 0)
	root.push_input(release, true)
	await process_frame
	node_added.disconnect(on_added)
	inv.free()


func _test_close_and_keys() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	var closes: Array[int] = [0]
	var requests: Array = []
	inv.close_requested.connect(func() -> void: closes[0] += 1)
	inv.hotbar_assign_requested.connect(func(slot: int, id: StringName) -> void: requests.append([slot, id]))
	inv.select_item(&"papas")
	_key(KEY_3)
	_check(requests == [[2, &"papas"]], "key 3 assigns the selected item to slot 3 (%s)" % [requests])
	_key(KEY_6)
	_check(requests.size() == 1, "key 6 is not a hotbar key")
	_key(KEY_TAB)
	_check(closes[0] == 1, "Tab asks to close")
	_key(KEY_ESCAPE)
	_check(closes[0] == 2, "Esc (ui_cancel) asks to close")
	inv.get_node("Center/Panel/Layout/Header/CloseButton").pressed.emit()
	_check(closes[0] == 3, "Cerrar asks to close")
	var close: Button = inv.get_node("Center/Panel/Layout/Header/CloseButton")
	_check(close.text == "Cerrar" and inv.get_node("Center/Panel/Layout/Header/Title").text == "Inventario", "title and close texts")
	var close_outline: PackedVector2Array = close.call(&"get_outline")
	_check(close_outline.size() == 8, "Cerrar uses the octagon figure, like the straight cut corners (%d points)" % close_outline.size())
	_check(_glyphs(close) == ["Tab", "Esc"], "Cerrar shows the Tab and Esc keycaps (%s)" % [_glyphs(close)])
	_check(_glyphs(inv.get_node("Center/Panel/Layout/Body/Details/List/PlaceButton")) == ["F"], "Colocar en el mundo shows the F keycap")
	_check(_glyphs(inv.get_node("Center/Panel/Layout/Body/Details/List/StoreButton")) == ["G"], "Guardar en inventario shows the G keycap")
	_check(not inv.has_node("Center/Panel/Layout/HotbarHeader/HotbarHint"), "the hotbar has no drag hint text")
	var places: Array[StringName] = []
	var stores: Array[StringName] = []
	inv.place_requested.connect(func(id: StringName) -> void: places.append(id))
	inv.store_requested.connect(func(id: StringName) -> void: stores.append(id))
	inv.select_item(&"waste_station")
	_key(KEY_F)
	_key(KEY_G)
	_check(places == [&"waste_station"] and stores.is_empty(), "F places the selected item; G does nothing when it cannot be stored")
	inv.select_item(&"laptop")
	_key(KEY_G)
	_key(KEY_F)
	_check(stores == [&"laptop"] and places.size() == 1, "G stores an item out in the world; F does nothing when it cannot be placed")
	inv.visible = false
	_key(KEY_TAB)
	_key(KEY_1)
	_check(closes[0] == 3 and requests.size() == 1, "a hidden inventory ignores keys")
	inv.free()


func _glyphs(node: Node) -> Array[String]:
	var glyphs: Array[String] = []
	for child in node.find_children("*", "Control", true, false):
		if child.has_method(&"get_glyph"):
			glyphs.append(child.get_glyph())
	return glyphs


## True when the floating name covers any slot of the grid.
func _tip_hits_slot(inv: Control) -> bool:
	var tip: Rect2 = (inv.get_node("NameTip") as Control).get_global_rect()
	for i in inv.get_slot_count():
		if tip.intersects(inv.get_slot(i).get_global_rect()):
			return true
	return false


func _test_focus_and_tip() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	await process_frame
	await process_frame
	_check(inv.get_slot(0).has_focus(), "the selected slot takes the focus when shown")
	_check(inv.get_tip_text() == "Celular", "the focused item shows its name (%s)" % inv.get_tip_text())
	_check(not _tip_hits_slot(inv), "the name tip never covers a grid slot (focused top row)")
	var right_neighbor: Control = inv.get_slot(0).find_valid_focus_neighbor(SIDE_RIGHT)
	_check(right_neighbor == inv.get_slot(1), "focus moves right through the grid")
	var down_neighbor: Control = inv.get_slot(0).find_valid_focus_neighbor(SIDE_BOTTOM)
	_check(down_neighbor == inv.get_slot(6), "focus moves down through the grid")
	inv.get_slot(2).grab_focus()
	_check(inv.get_selected_item() == &"papas" and inv.get_detail_name() == "Papas", "focus selects (keyboard and gamepad)")
	inv.get_slot(9).grab_focus()
	_check(inv.get_selected_item() == &"" and inv.get_tip_text() == "", "an empty slot selects nothing and shows no name")
	inv.get_slot(1).mouse_entered.emit()
	_check(inv.get_tip_text() == "WasteStation", "hovering shows the name")
	var hovered: Control = null
	for i in inv.get_slot_count():
		if inv.get_slot(i).is_empty():
			continue
		hovered = inv.get_slot(i)
		hovered.mouse_entered.emit()
		await process_frame
		await process_frame
		_check(inv.get_tip_text() == hovered.get_item().display_name, "slot %d shows its name on hover (%s)" % [i, inv.get_tip_text()])
		_check(not _tip_hits_slot(inv), "the name tip never covers a grid slot (hovered slot %d)" % i)
	await create_timer(0.5).timeout
	_check(not _tip_hits_slot(inv), "the name tip stays clear of the grid once the screen settles")
	var tip: Control = inv.get_node("NameTip")
	_check(not tip.get_global_rect().intersects(inv.get_node("Center/Panel/Layout/Header/Title").get_global_rect()), "the tip never covers the title")
	hovered.mouse_exited.emit()
	_check(inv.get_tip_text() == "", "leaving the slot hides the name")
	for button: Button in inv.find_children("*", "Button", true, false):
		var box: StyleBox = button.get_theme_stylebox(&"focus")
		_check(box is StyleBoxEmpty and button.has_method(&"get_focus_ring"), "%s draws the ring along its figure" % button.name)
	var place: Button = inv.get_node("Center/Panel/Layout/Body/Details/List/PlaceButton")
	place.disabled = false
	place.grab_focus()
	var place_ring: PackedVector2Array = place.get_focus_ring().get_ring()
	_check(place.get_focus_ring().is_shown() and Geometry2D.clip_polygons(place.get_outline(), place_ring).is_empty(),
		"the chevron button's ring follows the chevron")
	inv.free()


## The floating name never covers the grid, whatever the row.
func _test_tip_rows() -> void:
	var inv: Control = await _make()
	var items: Array[Dictionary] = []
	for i in 8:
		items.append({"id": StringName("item_%d" % i), "display_name": "Objeto %d" % i, "count": 1})
	inv.set_items(items)
	await process_frame
	await create_timer(0.4).timeout
	for i in 8:
		inv.get_slot(i).mouse_entered.emit()
		await process_frame
		await process_frame
		_check(inv.get_tip_text() == "Objeto %d" % i, "slot %d shows its name on hover (%s)" % [i, inv.get_tip_text()])
		_check(not _tip_hits_slot(inv), "the name tip never covers a grid slot (row %d)" % (i / 6 + 1))
	inv.free()


## The grid draws no 2D art: the icon and letter nodes are not created at all.
func _has_no_2d_art(slot: Control) -> bool:
	return not slot.has_node("Shape/Icon") and not slot.has_node("Shape/Letter")


## An item without a 3D model is an empty glass, but it keeps its name: as the slot
## tooltip (accessibility, the grid shows no name) and in the detail panel.
func _test_item_without_model_keeps_its_name() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	await process_frame
	var station: Control = inv.get_slot(1)
	_check(station.get_item_id() == &"waste_station" and not station.get_preview().has_model(), "the fixture item has no model")
	_check(station.tooltip_text == "WasteStation", "an item without model names itself in its tooltip (%s)" % station.tooltip_text)
	_check(inv.get_slot(2).tooltip_text == "Papas", "every item without model has its name as tooltip")
	_check(inv.get_slot(23).tooltip_text.is_empty(), "an empty slot has no tooltip")
	inv.select_item(&"waste_station")
	await process_frame
	_check(inv.get_detail_name() == "WasteStation" and inv.get_detail_description() == "Consola.", "the detail panel names an item without model (%s)" % inv.get_detail_name())
	_check(not inv.get_detail_preview().has_model(), "the detail panel draws no model for it")
	inv.free()


func _test_previews() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	await process_frame
	var viewports: Array[Node] = inv.find_children("*", "SubViewport", true, false)
	# phone + laptop in the grid, phone in the details pane.
	_check(viewports.size() == 3, "only slots with a model render (%d viewports)" % viewports.size())
	for node in viewports:
		var viewport: SubViewport = node
		_check(viewport.own_world_3d and viewport.transparent_bg, "each preview has its own world")
		_check(viewport.size.x <= 192, "previews are small (%s)" % viewport.size)
	var grid_preview: Control = inv.get_slot(0).get_preview()
	var preview: Control = inv.get_detail_preview()
	var start: float = preview.get_spin()
	await create_timer(0.3).timeout
	var turned: float = preview.get_spin() - start
	_check(turned > 0.0 and turned < 0.3, "the selected item's model turns slowly (%.3f rad in 0.3 s)" % turned)
	_check(is_zero_approx(grid_preview.get_spin()), "grid previews are drawn once and stay still (A18-010)")
	_check(grid_preview.get_viewport_node().render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "a grid preview is not re-rendered every frame")
	inv.set_reduce_motion(true)
	var still: float = preview.get_spin()
	await create_timer(0.2).timeout
	_check(is_equal_approx(preview.get_spin(), still), "reduce_motion stops the turn")
	_check(_has_no_2d_art(inv.get_slot(2)) and not inv.get_slot(2).get_node("Shape/Preview").visible, "an item without model has no 2D icon node and no preview")
	_check(_has_no_2d_art(inv.get_slot(1)) and _has_no_2d_art(inv.get_slot(0)), "no grid slot ever has an icon or letter node")
	_check(_has_no_2d_art(inv.get_slot(23)), "an empty grid slot has no icon or letter node either")
	for index in 4:
		_check(not inv.get_hotbar_slot(index).has_node("Shape/Icon"), "hotbar slot %d has no 2D icon node" % index)

	var flat_papas := BoxMesh.new()
	flat_papas.size = Vector3(2.29, 1.85, 3.65)
	inv.set_items([{"id": &"papas", "display_name": "Papas", "count": 1,
		"model": flat_papas, "stand_flat": true}])
	await process_frame
	var papas_fit: Node3D = inv.get_slot(0).get_preview().get_viewport_node().get_node("Spin/Fit")
	_check(absf(papas_fit.transform.basis.y.normalized().dot(Vector3.UP)) < 0.1,
		"the Papas model stands upright to show its front")
	var papas_detail_fit: Node3D = inv.get_detail_preview().get_viewport_node().get_node("Spin/Fit")
	_check(absf(papas_detail_fit.transform.basis.y.normalized().dot(Vector3.UP)) < 0.1,
		"the Papas detail preview also stands upright")

	var flat_table := BoxMesh.new()
	flat_table.size = Vector3(2.29, 1.85, 3.65)
	inv.set_items([{"id": &"mesa", "display_name": "Mesa", "count": 1,
		"model": flat_table, "icon_kind": HudIcon.Kind.FURNITURE}])
	await process_frame
	var table_fit: Node3D = inv.get_slot(0).get_preview().get_viewport_node().get_node("Spin/Fit")
	_check(table_fit.transform.basis.y.normalized().dot(Vector3.UP) > 0.99,
		"furniture previews preserve their authored up direction")
	var table_detail_fit: Node3D = inv.get_detail_preview().get_viewport_node().get_node("Spin/Fit")
	_check(table_detail_fit.transform.basis.y.normalized().dot(Vector3.UP) > 0.99,
		"furniture detail previews preserve their authored up direction")
	inv.free()


func _test_many_items_and_layout() -> void:
	for container_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var box := Control.new()
		box.size = container_size
		root.add_child(box)
		var inv: Control = InventoryScene.instantiate()
		box.add_child(inv)
		var many: Array[Dictionary] = []
		for i in 31:
			many.append({"id": StringName("item_%d" % i), "display_name": "Objeto %d" % i, "count": i})
		inv.set_items(many)
		await process_frame
		await process_frame
		var tag := "%dx%d: " % [container_size.x, container_size.y]
		_check(inv.get_slot_count() == 36, tag + "more items add whole rows (%d)" % inv.get_slot_count())
		var panel: Rect2 = inv.get_node("Center/Panel").get_global_rect()
		_check(Rect2(Vector2.ZERO, container_size).encloses(panel), tag + "the screen fits (%s)" % panel)
		_check(absf(panel.get_center().x - container_size.x * 0.5) < 1.0, tag + "the screen is centered")
		for label: Label in inv.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.autowrap_mode == TextServer.AUTOWRAP_OFF and not label.clip_text:
				_check(label.size.x + 0.5 >= label.get_minimum_size().x, tag + "'%s' fits" % label.text)
		box.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var inv: Control = playground.get_node("Inventory")
	var names: Array[String] = []
	for i in inv.get_item_ids().size():
		names.append(inv.get_slot(i).get_item().display_name)
	_check(names == ["Celular", "WasteStation", "Vaper nivel 1", "Vaper nivel 2", "Portátil básico", "Papas", "Speedmin"], "the playground sends the in-game list (%s)" % [names])
	for i in 7:
		_check(inv.get_slot(i).get_preview().has_model(), "%s turns as a 3D model" % names[i])
	_check(inv.get_slot(0).get_preview().get_model().resource_path.ends_with("phone_tier1.glb"), "the playground injects the R3 stand-in models")
	inv.select_item(&"papas")
	_key(KEY_4)
	_check(inv.get_hotbar()[3] == &"papas" and inv.get_hotbar()[2] == &"", "the stub answers an assignment with set_hotbar (one slot per item)")
	inv.select_item(&"waste_station")
	inv.get_node("Center/Panel/Layout/Body/Details/List/PlaceButton").pressed.emit()
	_check(inv.is_store_enabled() and not inv.is_place_enabled(), "placing marks the item as out in the world")
	inv.get_node("Center/Panel/Layout/Body/Details/List/StoreButton").pressed.emit()
	_check(inv.is_place_enabled(), "storing brings it back")
	_key(KEY_TAB)
	_check(not inv.visible, "Tab closes the inventory")
	_key(KEY_TAB)
	_check(inv.visible, "Tab opens it again")
	playground.free()


## The game has four HUD quick slots: the hotbar follows the size the owner sets.
func _test_hotbar_size_and_status() -> void:
	var inv: Control = InventoryScene.instantiate()
	inv.set_hotbar_size(4)
	root.add_child(inv)
	await process_frame
	inv.set_items(_items())
	var requests: Array = []
	inv.hotbar_assign_requested.connect(func(slot: int, id: StringName) -> void: requests.append([slot, id]))
	_check(inv.get_hotbar().size() == 4 and inv.get_hotbar_slot(3) != null and inv.get_hotbar_slot(4) == null,
		"set_hotbar_size(4) builds four hotbar slots")
	_check(inv.get_hotbar_slot(3).get_key_cap().get_glyph() == "4", "the last slot shows the 4 keycap")
	inv.select_item(&"papas")
	_key(KEY_5)
	_check(requests.is_empty(), "key 5 is not a hotbar key with four slots")
	_key(KEY_4)
	_check(requests == [[3, &"papas"]], "key 4 assigns to the last slot (%s)" % [requests])
	inv.set_hotbar_size(2)
	_check(inv.get_hotbar().size() == 4, "the size is fixed once the hotbar is built")
	inv.show_status("Guarda primero los objetos que están encima.")
	_check(inv.get_detail_description() == "Guarda primero los objetos que están encima.",
		"show_status writes in the details pane")
	inv.select_item(&"phone")
	_check(inv.get_detail_description() == "Tu celular.", "the next selection restores the description")
	inv.free()


## Opening pops the panel and the slots in; selecting pops the details; the glass
## buttons lift and sweep; reduce_motion skips all of it.
func _test_motion() -> void:
	var inv: Control = await _make()
	inv.set_items(_items())
	var panel: Control = inv.get_node("Center")
	await process_frame
	_check(inv.is_opening() and panel.scale.x < 1.0 and inv.get_slot(20).modulate.a < 1.0 and inv.get_slot(20).is_popping(), "opening pops the panel and the slots in")
	await create_timer(0.9).timeout
	_check(not inv.is_opening() and panel.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(inv.get_slot(20).modulate.a, 1.0)
		and not inv.get_slot(20).is_popping(), "the opening settles at full size and opacity")
	inv.select_item(&"papas")
	var big: Control = inv.get_node("Center/Panel/Layout/Body/Details/List/BigHolder/BigShape")
	_check(big.scale.x < 1.0, "selecting pops the big glass")
	await create_timer(0.5).timeout
	_check(big.scale.is_equal_approx(Vector2.ONE), "the big glass settles")
	var place: Button = inv.get_node("Center/Panel/Layout/Body/Details/List/PlaceButton")
	inv.select_item(&"waste_station")
	place.mouse_entered.emit()
	await create_timer(0.1).timeout
	_check(place.is_sweeping(), "hovering a glass button sweeps light across it")
	await create_timer(0.6).timeout
	_check(place.scale.x > 1.0 and not place.is_sweeping(), "the hovered glass button lifts and the sweep ends")
	place.mouse_exited.emit()
	inv.visible = false
	inv.set_reduce_motion(true)
	inv.visible = true
	_check(not inv.is_opening() and panel.scale.is_equal_approx(Vector2.ONE), "reduce_motion opens without animation")
	place.mouse_entered.emit()
	_check(not place.is_sweeping() and place.scale.is_equal_approx(Vector2.ONE), "reduce_motion: no lift, no sweep")
	inv.free()


func _make() -> Control:
	var inv: Control = InventoryScene.instantiate()
	root.add_child(inv)
	await process_frame
	return inv


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _mouse(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = Vector2(1, 1)
	event.global_position = Vector2(1, 1)
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
