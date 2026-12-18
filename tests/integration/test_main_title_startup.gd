extends SceneTree

const MAIN := preload("res://game/app/main.tscn")
const MANNEQUIN := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const MILESTONES := preload("res://game/app/session/run_milestones.gd")
const PLAYGROUND_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const PURCHASE_ERROR_COLOR := Color(0.941, 0.227, 0.227)

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	root.add_child(app)
	await process_frame

	var flow: Node = app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	_check(title.is_visible_in_tree() and flow._view == flow.View.TITLE,
		"the main entry scene opens on the title screen")
	_check(app.physical_displays,
		"the main entry keeps the in-world phone and screen presentation")
	_check(app.world_scene.resource_path == PLAYGROUND_MAP.resource_path,
		"the main entry keeps the Playground map")
	_check(flow._player == null and flow._world == null,
		"a new run waits at the menu before mounting its world")
	_check(flow.economy.get_balance() == EconomyState.STARTING_BALANCE,
		"the main entry keeps the new-game debt of -80")
	_check(flow._inventory.owned_products().is_empty(),
		"the main entry does not seed developer-playtest inventory")
	_check(not flow.preview_all_shop_items,
		"the main entry uses the stage-filtered shop catalog")

	# Three save spaces: the first is the usual file, the others add _2 and _3.
	# They live in the load menu, hidden until "Cargar partida"; with no save none can be picked.
	var slots: Node = title.get_node(^"Center/Stack/SlotPicker/Slots")
	_check(slots != null and slots.get_child_count() == 3 and title.get_selected_slot() == 0
			and not title.is_slot_picker_open(),
		"the title keeps three save spaces in a hidden load menu, the first one chosen")
	_check(not (title.get_node(^"%ContinueButton") as Button).visible
			and (slots.get_child(1) as Button).disabled and (slots.get_child(1) as Button).text.contains("Vacío"),
		"with no save there is no Cargar partida and the empty spaces cannot be loaded")
	title.slot_selected.emit(1)
	var second: String = flow.session.save_service.save_path
	_check(second.ends_with("_2.save") and title.get_save_status() == &"NO_SAVE",
		"choosing space 2 points the save at its own empty file (%s)" % second)
	title.slot_selected.emit(0)
	_check(flow.session.save_service.save_path == flow._slot_base, "choosing space 1 goes back to the usual file")

	var loading: CanvasLayer = app.presentation_mount.get_node(^"LoadingScreen")
	_check(not loading.visible and not loading.is_loading(), "the loading screen waits hidden on the title")
	title.set_save_status(&"NO_SAVE")
	title.set_reduce_motion(true)
	(title.get_node(^"%StartButton") as Button).pressed.emit()
	_check(loading.visible and loading.is_loading() and loading.get_progress() > 0.0
			and loading.get_progress() < 100.0 and loading.get_status_text() == "Construyendo el mundo",
		"a new game shows the loading screen during the title exit (%.0f %%)" % loading.get_progress())
	await create_timer(0.35).timeout
	_check(flow._view == flow.View.CINEMATIC and flow._creator != null,
		"starting from the menu enters character creation")
	_check(loading.get_progress() == 100.0 and loading.is_loading()
			and loading.get_shown_progress() > 0.0 and loading.get_shown_progress() < 100.0,
		"the world is ready while the bar is still climbing (shown %.0f %%)" % loading.get_shown_progress())
	for i in 90:
		if not loading.visible:
			break
		await create_timer(0.05).timeout
	_check(not loading.visible and not loading.is_loading() and flow._creator != null,
		"the loading screen fades out and hands off to the character creator")
	if flow._creator != null:
		flow._confirm_look(MANNEQUIN.normalize(
			{"sex": "female", "top": 2, "bottom": 1, "hair": 2, "skin": 3}
		))
		await process_frame
	_check(flow._player != null and flow._creator == null
			and flow._cinematic_scene == MILESTONES.SCENE_RESIGNATION,
		"confirming the character starts the normal intro with the Playground map")
	_check(flow.economy.get_balance() == EconomyState.STARTING_BALANCE,
		"the fresh run still begins with -80 after character creation")

	flow._finish_story(&"")
	for frame in 12:
		await physics_frame
	var house := flow._world.get_node(^"House") as Node3D
	var player := flow._player as FpsController
	var at := house.to_local(player.global_position)
	var chair := flow.START_DESK_CHAIR as Vector3
	_check(not player.is_seated() and player.is_on_floor()
			and absf(at.x) < 3.0 and absf(at.z) < 2.7
			and Vector2(at.x - chair.x, at.z - chair.z).length() < 1.6,
		"after the intro the player stands up from the desk chair, inside the house (%s)" % at)
	_check(flow._player_camera.rotation.length() < 0.001, "the view is back at the eyes once standing")
	_check(house.has_node(^"OfficeBox") and house.has_node(^"Diploma"),
		"the office box sits past the bed and the diploma hangs by the headboard")
	var office_box := house.get_node_or_null(^"OfficeBox")
	_check(office_box != null and office_box.has_node(^"Solid")
			and office_box.find_children("*", "WorldInteractable", true, false).is_empty(),
		"the office box is solid decoration that cannot be picked up")
	var quick_slots: Array[StringName] = flow.hud.get_quick_slot_ids()
	_check(flow._view == flow.View.WORLD
			and flow._inventory.quick_items() == [&"", &"", &"", &""],
		"the new game enters the Playground with an empty quick bar")
	for slot_id in quick_slots:
		var quick_slot: Node = flow.hud.get_node(^"QuickAccess").get_slot(slot_id)
		_check(quick_slot.get_name_text() == "Vacío" and not flow.hud.has_slot_preview(slot_id),
			"%s starts empty with no leftover item model" % slot_id)
	_test_tutorial_shop_lock(flow)
	_test_shop_product_feedback(flow)

	flow._inventory.grant(&"decoracion_escultura")
	flow._assign_quick_item(0, &"decoracion_escultura")
	_check(flow.hud.get_slot_preview(quick_slots[0]) is PackedScene,
		"an assigned sculpture uses the same 3D asset as the inventory")
	flow._inventory.grant(&"mesa_reuniones")
	flow._assign_quick_item(1, &"mesa_reuniones")
	var table_slot: Node = flow.hud.get_node(^"QuickAccess").get_slot(quick_slots[1])
	var table_size: Vector3 = table_slot.get_preview_model_bounds().size
	_check(table_size.y < table_size.x and table_size.y < table_size.z,
		"an assigned table keeps its horizontal asset orientation (%s)" % table_size)

	app.free()
	await process_frame
	if _failures == 0:
		print("PASS test_main_title_startup")
	else:
		printerr("FAIL test_main_title_startup: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)


func _test_tutorial_shop_lock(flow: Node) -> void:
	var speedmin := _find_unaffordable_product(&"d2")
	_check(speedmin != null and speedmin.get_meta(&"product_id") == &"speedmin",
		"Speedmin stays available during the tutorial")
	var blocked := 0
	for target: WorldInteractable in get_nodes_in_group(&"playtest_shop_product"):
		if target.prompt_text == flow.SHOP_TUTORIAL_MESSAGE and not target.can_interact():
			blocked += 1
	_check(blocked > 0 and flow._purchase_item(&"d2", &"papas") == &"tutorial_locked"
		and flow._purchase_item(&"ntronix", &"escritorio") == &"tutorial_locked",
		"the tutorial disables other displays and rejects direct store purchase requests")
	var manager: MissionManager = flow.get_mission_manager()
	var next := manager._mission_index_or(&"m07_home_showroom")
	manager._state.bootstrap(next, manager._bootstrap_completed(next), manager._now())
	flow._on_shop_tutorial_mission_finished(&"m03_basic_consumerism")


func _test_shop_product_feedback(flow: Node) -> void:
	var starting_balance: int = flow.economy.get_balance()
	var ntronix_target: WorldInteractable
	for shop_id in [&"d2", &"ntronix"]:
		var target := _find_unaffordable_product(shop_id)
		_check(target != null, "%s has an unaffordable display product" % shop_id)
		if target == null:
			continue
		if shop_id == &"ntronix":
			ntronix_target = target
		var price: int = int(target.get_meta(&"product_price", 0))
		var shortfall := maxi(price - starting_balance, 0)
		var expected := "Te faltan %s para este producto" % CurrencyFormat.format(shortfall)
		_check(CurrencyFormat.format(1250) == "1,25 palos" and CurrencyFormat.format(250) == "250 lucas",
			"the shared helper spells lucas and palos (literal pin)")
		_check(expected.ends_with(" lucas para este producto") or expected.ends_with(" luca para este producto")
				or expected.ends_with(" palos para este producto") or expected.ends_with(" palo para este producto"),
			"the shortfall text is spelled with the UX-D2 currency words (got '%s')" % expected)
		var price_label := target.get_node_or_null(^"Price") as Label3D
		_check(target.prompt_text == expected and target.prompt_price == 0,
			"%s shows the exact shortfall instead of a generic prompt" % shop_id)
		if price_label != null:
			_check(price_label.text.contains("Te faltan %s" % CurrencyFormat.format(shortfall))
					and price_label.modulate.is_equal_approx(PURCHASE_ERROR_COLOR),
				"%s marks the unaffordable display price in red" % shop_id)
		flow._on_focus(target.interactable_id, target.interaction_kind, target.prompt_text)
		_check(flow._prompt.text == expected
				and flow._prompt.get_theme_color(&"font_color").is_equal_approx(PURCHASE_ERROR_COLOR),
			"%s reticle prompt is plain red text" % shop_id)
		var item_id: StringName = target.get_meta(&"product_id")
		var owned_before: int = flow._inventory.count_owned(item_id)
		flow._buy_display_product(target)
		_check(flow.economy.get_balance() == starting_balance
				and flow._inventory.count_owned(item_id) == owned_before,
			"%s failure neither charges money nor adds the product" % shop_id)
		_check(not flow._purchase_notice.is_visible() and flow._prompt.text == expected
				and flow._prompt.get_theme_color(&"font_color").is_equal_approx(PURCHASE_ERROR_COLOR),
			"%s keeps the single red shortage prompt and shows no false purchase dialog" % shop_id)

	if ntronix_target == null:
		return
	var product_id: StringName = ntronix_target.get_meta(&"product_id")
	var price: int = int(ntronix_target.get_meta(&"product_price"))
	var before_count: int = flow._inventory.count_owned(product_id)
	var funds_needed: int = price - flow.economy.get_balance()
	if funds_needed > 0:
		flow.economy.credit(funds_needed, &"shop_feedback_test_funds")
	_check(ntronix_target.prompt_text == "Comprar %s" % ntronix_target.get_meta(&"product_name")
			and ntronix_target.prompt_price == price,
		"earning enough money replaces the red shortfall with the real purchase prompt")
	flow._buy_display_product(ntronix_target)
	_check(flow.economy.get_balance() == 0
			and flow._inventory.count_owned(product_id) == before_count + 1,
		"Ntronix success charges the exact price and adds the product")
	_check(flow._purchase_notice.text == "Compraste %s" % ntronix_target.get_meta(&"product_name"),
		"Ntronix confirms purchase only after the inventory accepts it")


func _find_unaffordable_product(shop_id: StringName) -> WorldInteractable:
	for target: WorldInteractable in get_nodes_in_group(&"playtest_shop_product"):
		if target.get_meta(&"shop_id", &"") == shop_id \
				and target.prompt_text.begins_with("Te faltan "):
			return target
	return null
