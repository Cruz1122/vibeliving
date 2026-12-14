extends SceneTree
## Verifies P-53 requirements on the real main.tscn session:
## - A new game's inventory contains only the phone (no consumables, vapers, speedmin,
##   or unplaced furniture) and starts with an empty hotbar.
## - HUD quick slots and inventory slots never display 2D HudIcon/letter fallbacks:
##   empty or unowned slots draw nothing inside the glass, owned items show only their
##   rotating 3D model, and keys/counts stay visible for accessibility.
## - Auto-assignment of carried purchases (#430) keeps working, and placing/consuming
##   the last unit clears the 3D preview without showing a 2D icon.
## - A v1.0.0 save keeps every item it already owns (both placed and carried).
##
## Run:
##   godot --headless --path . -s res://game/app/session/tests/test_phone_only_start_and_3d_slots.gd

const MAIN := preload("res://game/app/main.tscn")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const V1_0_FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_new_game_phone_only_and_3d_slots()
	await _test_v1_0_fixture_keeps_owned_items()
	await _test_v1_0_legacy_carried_items_and_hotbar()
	if _failures == 0:
		print("PASS test_phone_only_start_and_3d_slots")
	else:
		printerr("FAIL test_phone_only_start_and_3d_slots: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_new_game_phone_only_and_3d_slots() -> void:
	var save_path := "user://p53_new_game_%d.save" % OS.get_process_id()
	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow._player.set_physics_process(false)

	# 1. New game inventory is strictly the phone; no carried/unplaced grants.
	flow._configure_inventory()
	var inv_ui: Control = flow._inventory_ui
	_check(inv_ui.get_item_ids() == [&"phone"],
		"new game inventory contains only the phone (got %s)" % [inv_ui.get_item_ids()])
	_check(flow._inventory.quick_items() == [&"", &"", &"", &""],
		"new game starts with an empty hotbar (%s)" % [flow._inventory.quick_items()])
	_check(flow.consumables.get_count(&"papas") == 0 and flow.consumables.get_count(&"speedmin") == 0,
		"new game grants no consumables in ConsumablesInventory")
	for product: StringName in [&"papas", &"speedmin", &"vaper_nivel_1", &"vaper_nivel_2",
			&"vaper_nivel_3", &"celular_nivel_2", &"celular_nivel_3"]:
		_check(flow._inventory.count_owned(product) == 0,
			"new game owns zero %s" % product)
	for entry: Dictionary in flow._inventory.get_all_products():
		var pid: StringName = entry["id"]
		_check(flow._inventory.available_units(pid).is_empty(),
			"new game has zero unplaced/carried units of %s in inventory" % pid)

	# 2. Empty HUD quick slots show neither 2D icons nor 3D previews, stay neutral, keep keys.
	var slots: Array[StringName] = flow.hud.get_quick_slot_ids()
	for i in slots.size():
		var slot_id := slots[i]
		var slot: Control = flow.hud.get_node(^"QuickAccess").get_slot(slot_id)
		_check(not flow.hud.has_slot_preview(slot_id),
			"empty quick slot %d has no 3D preview" % (i + 1))
		_check(not slot.get_node(^"Shape/Preview").visible,
			"empty quick slot %d hides its preview TextureRect" % (i + 1))
		_check(not slot.has_node(^"Shape/Icon"),
			"empty quick slot %d never shows a 2D HudIcon" % (i + 1))
		_check(slot.get_tint().is_equal_approx(QuickShape.NEUTRAL),
			"empty quick slot %d uses neutral glass (got %s)" % [i + 1, slot.get_tint()])
		_check(slot.get_number_text() == str(i + 1),
			"empty quick slot %d keeps its key label" % (i + 1))

	# 3. Inventory grid and hotbar slots never show 2D icons or letter fallbacks.
	var phone_grid_slot: Control = inv_ui.get_slot(0)
	_check(phone_grid_slot.get_preview().has_model() and phone_grid_slot.get_node(^"Shape/Preview").visible,
		"inventory slot 0 shows the phone 3D model")
	_check(not phone_grid_slot.has_node(^"Shape/Icon") and not phone_grid_slot.has_node(^"Shape/Letter"),
		"inventory slot 0 hides 2D icon and letter")
	var empty_grid_slot: Control = inv_ui.get_slot(1)
	_check(not empty_grid_slot.get_node(^"Shape/Preview").visible
			and not empty_grid_slot.has_node(^"Shape/Icon")
			and not empty_grid_slot.has_node(^"Shape/Letter"),
		"empty inventory grid slot draws nothing inside the glass")
	for i in slots.size():
		var hot_slot: Control = inv_ui.get_hotbar_slot(i)
		_check(not hot_slot.get_node(^"Shape/Preview").visible
				and not hot_slot.has_node(^"Shape/Icon"),
			"empty inventory hotbar slot %d draws nothing inside the glass" % (i + 1))
		_check(hot_slot.get_key_cap().get_glyph() == str(i + 1),
			"empty inventory hotbar slot %d keeps its keycap" % (i + 1))

	# 4. Assigning phone shows only its 3D model on slot 1; slots 2-4 stay empty.
	flow._assign_quick_item(0, &"phone")
	var slot0: Control = flow.hud.get_node(^"QuickAccess").get_slot(slots[0])
	_check(flow.hud.has_slot_preview(slots[0]) and slot0.get_node(^"Shape/Preview").visible
			and not slot0.has_node(^"Shape/Icon"),
		"assigned phone shows only its 3D model in HUD quick slot 1")
	_check(not flow.hud.get_node(^"QuickAccess").get_slot(slots[1]).has_node(^"Shape/Icon"),
		"unassigned HUD slot 2 still shows no 2D icon")

	# 5. Buying speedmin auto-assigns to slot 2 (#430), shows 3D model, count x1, no 2D icon.
	flow.economy.credit(50000, &"p53_test")
	_check(flow._purchase_item(&"d2", &"speedmin") == &"", "buying speedmin succeeds")
	_check(flow._inventory.quick_items()[1] == &"speedmin",
		"speedmin auto-assigns to first free quick slot (slot 2)")
	var slot1: Control = flow.hud.get_node(^"QuickAccess").get_slot(slots[1])
	_check(flow.hud.has_slot_preview(slots[1]) and slot1.get_node(^"Shape/Preview").visible
			and not slot1.has_node(^"Shape/Icon"),
		"owned speedmin shows only its 3D model in HUD quick slot 2")
	_check(slot1.get_count_text() == "x1" and slot1.get_number_text() == "2",
		"owned speedmin keeps count x1 and key 2")

	# Consuming and discarding the last speedmin clears the 3D preview and shows no 2D icon.
	while flow._inventory.get_remaining_uses(&"speedmin") > 0:
		flow._inventory.use_consumable(&"speedmin")
	flow._inventory.discard_empty_consumables()
	flow._refresh_quick_inventory()
	_check(not flow.hud.has_slot_preview(slots[1]) and not slot1.get_node(^"Shape/Preview").visible
			and not slot1.has_node(^"Shape/Icon"),
		"depleted speedmin clears its 3D preview and never falls back to a 2D icon")
	_check(slot1.get_count_text() == "x0" and slot1.get_number_text() == "2",
		"depleted speedmin keeps count x0 and key 2 for accessibility")

	# 6. Placeable furniture assigned to slot 3 clears its 3D preview when the last unit is placed.
	flow.preview_all_shop_items = true
	_check(flow._purchase_item(&"ntronix", &"pouf") == &"", "buying pouf succeeds")
	flow._assign_quick_item(2, &"pouf")
	var slot2: Control = flow.hud.get_node(^"QuickAccess").get_slot(slots[2])
	_check(flow.hud.has_slot_preview(slots[2]) and not slot2.has_node(^"Shape/Icon"),
		"available pouf shows its 3D model in HUD quick slot 3")
	var pouf_units: Array[int] = flow._inventory.available_units(&"pouf")
	var house := flow._world.get_node(^"House") as Node3D
	flow._confirm_furniture(pouf_units[0], house.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0)))
	_check(not flow.hud.has_slot_preview(slots[2]) and not slot2.get_node(^"Shape/Preview").visible
			and not slot2.has_node(^"Shape/Icon"),
		"placing the last pouf clears its 3D preview without showing a 2D icon")

	# 7. Higher-tier phones and vapers resolve to their tier-specific 3D models.
	var phone2: Resource = flow._product_model(&"celular_nivel_2")
	var vape2: Resource = flow._product_model(&"vaper_nivel_2")
	_check(phone2 != null and phone2.resource_path.ends_with("phone_tier2.glb"),
		"celular_nivel_2 uses phone_tier2.glb (got %s)" % (phone2.resource_path if phone2 != null else "null"))
	_check(vape2 != null and vape2.resource_path.ends_with("vape_tier2.glb"),
		"vaper_nivel_2 uses vape_tier2.glb (got %s)" % (vape2.resource_path if vape2 != null else "null"))

	# 8. Audit: a product whose model is null or unloadable must still show its name in the
	# grid tooltip and the detail panel (no 2D icon or letter exists to stand in for it).
	var modelless: Array[StringName] = []
	for entry: Dictionary in flow._inventory.get_all_products():
		var pid: StringName = entry["id"]
		if flow._product_model(pid) == null:
			modelless.append(pid)
	print("P-53 audit: products without a 3D model: %s" % [modelless])
	for pid in modelless:
		flow._inventory.grant(pid)
	flow._configure_inventory()
	for pid in modelless:
		var at: int = inv_ui.get_item_ids().find(pid)
		_check(at >= 0, "%s without a model is still listed in the inventory" % pid)
		if at < 0:
			continue
		var grid_slot: Control = inv_ui.get_slot(at)
		var shown_name: String = flow._quick_item_name(pid)
		_check(not grid_slot.get_preview().has_model() and grid_slot.tooltip_text == shown_name,
			"%s without a model names itself in its tooltip (%s)" % [pid, grid_slot.tooltip_text])
		inv_ui.select_item(pid)
		_check(inv_ui.get_detail_name() == shown_name,
			"%s without a model is named in the detail panel (%s)" % [pid, inv_ui.get_detail_name()])

	# 9. The wheel never draws an empty cell for a tier missing from SLOT_MODELS.
	for kind: Array in [[&"phone_tier4", &"phone_tier1"], [&"vape_tier9", &"vape_tier1"]]:
		_check(flow._wheel_model(kind[0], kind[1]) == flow.SLOT_MODELS[kind[1]],
			"%s has no model of its own: the wheel falls back to %s" % [kind[0], kind[1]])
	for wheel_slot: StringName in [&"phone", &"vaper"]:
		for option: Dictionary in flow._wheel_options(wheel_slot):
			_check(option.get("model") != null, "wheel option %s carries a model" % option.get("id"))

	app.free()
	await process_frame
	_remove_save(save_path)


func _test_v1_0_fixture_keeps_owned_items() -> void:
	var save_path := "user://p53_v1_0_fixture_%d.save" % OS.get_process_id()
	if DirAccess.copy_absolute(V1_0_FIXTURE, save_path) != OK:
		_check(false, "copy v1.0.0 fixture")
		return
	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	_check(flow._inventory.count_owned(&"escritorio") == 2, "v1.0.0 save keeps both escritorios")
	_check(flow._inventory.count_owned(&"computer_desktop") == 1, "v1.0.0 save keeps its desktop")
	_check(flow._inventory.count_owned(&"silla_gaming") == 1, "v1.0.0 save keeps its gaming chair")
	_check(flow._inventory.count_owned(&"cama_individual") == 1, "v1.0.0 save keeps its bed")
	_check(flow._inventory.count_owned(&"computer_basic_laptop") == 1, "v1.0.0 save keeps its laptop")
	app.free()
	await process_frame
	_remove_save(save_path)


func _test_v1_0_legacy_carried_items_and_hotbar() -> void:
	var save_path := "user://p53_v1_0_carried_%d.save" % OS.get_process_id()
	var snapshot = SaveService._parse(FileAccess.get_file_as_string(V1_0_FIXTURE))
	if not snapshot.is_valid():
		_check(false, "parse v1.0.0 fixture sections")
		return
	var sections: Dictionary = snapshot.sections.duplicate(true)
	var inv_data: Dictionary = sections[&"inventory"]
	var next_id: int = int(inv_data["next_item"])
	# Add carried consumables, a vaper, and an unplaced furniture piece; omit quick_items
	# to exercise the v1.0.0 legacy hotbar fallback [&"phone", &"vaper", &"papas", &"speedmin"].
	inv_data["items"][next_id] = &"speedmin"
	inv_data["items"][next_id + 1] = &"vaper_nivel_1"
	inv_data["items"][next_id + 2] = &"pouf"
	inv_data["next_item"] = next_id + 3
	inv_data.erase("quick_items")
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string(SaveService._encode(sections, false))
	file.close()

	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow._configure_inventory()

	_check(flow._inventory.count_owned(&"speedmin") == 1, "old save keeps its speedmin")
	_check(flow._inventory.count_owned(&"vaper_nivel_1") == 1, "old save keeps its vaper")
	_check(flow._inventory.count_owned(&"pouf") == 1, "old save keeps its unplaced pouf")
	var inv_ids: Array[StringName] = flow._inventory_ui.get_item_ids()
	for expected: StringName in [&"phone", &"vaper", &"speedmin", &"vaper_nivel_1", &"pouf"]:
		_check(inv_ids.has(expected), "old save inventory shows %s (got %s)" % [expected, inv_ids])
	_check(flow._inventory.quick_items() == [&"phone", &"vaper", &"papas", &"speedmin"],
		"old save without quick_items keeps legacy hotbar")

	var slots: Array[StringName] = flow.hud.get_quick_slot_ids()
	# Owned slots (phone, vaper, speedmin) show 3D models; unowned slot (papas = 0) draws nothing.
	for owned_idx: int in [0, 1, 3]:
		var slot: Control = flow.hud.get_node(^"QuickAccess").get_slot(slots[owned_idx])
		_check(flow.hud.has_slot_preview(slots[owned_idx]) and not slot.has_node(^"Shape/Icon"),
			"legacy slot %d with owned item shows only its 3D model" % (owned_idx + 1))
	var papas_slot: Control = flow.hud.get_node(^"QuickAccess").get_slot(slots[2])
	_check(not flow.hud.has_slot_preview(slots[2]) and not papas_slot.get_node(^"Shape/Preview").visible
			and not papas_slot.has_node(^"Shape/Icon"),
		"legacy slot 3 with 0 papas shows neither 3D model nor 2D icon")

	app.free()
	await process_frame
	_remove_save(save_path)


func _remove_save(path: String) -> void:
	for suffix: String in ["", SaveService.BACKUP_SUFFIX, SaveService.CORRUPT_SUFFIX]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
