extends SceneTree
## Integration test for the playtest furnishing flow:
## buy every household item, place it, sit, sleep and link screens.
## The house starts with a bed, a desk, a laptop and one chair.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_ntronix_furnishing.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const MannequinAvatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FURNITURE_IDS: Array[StringName] = [
	&"cama_individual", &"cama_doble", &"sofa_un_puesto", &"sofa_tres_puestos",
	&"pouf", &"silla_gaming", &"mesa_centro", &"mueble_tv", &"lampara_pie",
	&"planta_alta", &"televisor", &"monitor", &"decoracion_poster_aserrador",
	&"decoracion_poster_token", &"decoracion_poster_saltman", &"escritorio",
	&"silla", &"mesa_reuniones", &"ducha", &"decoracion_lampara",
	&"decoracion_planta", &"decoracion_cuadro", &"decoracion_escultura",
	&"wastestation", &"armario",
]

var _failures := 0
var _save_path := "user://ntronix_furnishing_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _check_wallpapers(flow: Node, tv: Node3D, monitor: Node3D) -> void:
	var tv_target := _first_id(tv, &"waste_display")
	var monitor_target := _first_id(monitor, &"waste_display")
	_check(tv_target != null and monitor_target != null, "both screens expose a wallpaper interaction")
	if tv_target == null or monitor_target == null:
		return
	var tv_panel := tv_target.get_parent() as MeshInstance3D
	var monitor_panel := monitor_target.get_parent() as MeshInstance3D
	var off := tv_panel.material_override
	var monitor_off := monitor_panel.material_override
	for option: String in ["Dashboard IA", "Token Quota Protected", "D2", "Apagada"]:
		flow._on_interaction(&"waste_display", &"", tv_target)
		_check(tv_target.prompt_text.contains(option), "interacting selects %s on the TV" % option)
		_check((tv_panel.material_override == off) == (option == "Apagada"), "the off option restores the original material")
		_check(monitor_panel.material_override == monitor_off, "changing the TV leaves the monitor alone")
	flow._on_interaction(&"waste_display", &"", monitor_target)
	var wallpaper := monitor_panel.material_override
	_check(wallpaper != monitor_off, "the monitor can also display a wallpaper")
	flow._open_waste_station()
	_check(monitor_panel.material_override != wallpaper, "the console temporarily replaces the wallpaper")
	flow._close_overlay()
	_check(monitor_panel.material_override == wallpaper, "closing the console restores the wallpaper")


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	flow.preview_all_shop_items = true
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	_check(intro != null and intro.is_playing(), "the playtest can start the intro")
	if intro != null:
		intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(flow._view == flow.View.WORLD, "the world view is active")
	var footprint := AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.5, 0.5))
	for path: NodePath in [^"House", ^"StartupOffice", ^"EnterpriseOffice"]:
		var building := flow._world.get_node(path) as Node3D
		var inside := Transform3D(Basis.IDENTITY, building.to_global(Vector3(0, 0.2, 0)))
		var above := Transform3D(Basis.IDENTITY, building.to_global(Vector3(0, 12, 0)))
		_check(flow._world.encloses_furniture(inside, footprint), "%s allows indoor placement" % path)
		_check(not flow._world.encloses_furniture(above, footprint), "%s rejects rooftop placement" % path)
	var home := flow._world.get_node(^"House") as Node3D
	var crossing := Transform3D(Basis.IDENTITY, home.to_global(Vector3(0, 0.2, 2.65)))
	_check(not flow._world.encloses_furniture(crossing, footprint), "the full furniture footprint must stay indoors")
	flow._inventory.assign_quick_item(1, &"vaper")
	flow._inventory.assign_quick_item(2, &"papas")
	flow._configure_inventory()
	_check(&"vaper" not in flow._inventory_ui.get_item_ids() and &"papas" not in flow._inventory_ui.get_item_ids(),
		"empty quick slots do not add unowned items to the inventory")
	await _check_starting_house(flow)
	flow.economy.credit(50000, &"ntronix_furnishing_test")

	for id: StringName in FURNITURE_IDS:
		var before: int = flow._inventory.count_owned(id)
		if id == &"wastestation":
			_check(before == 0 and not flow._inventory.is_product_placed(id), "the house does not start with a WasteStation")
		var result: StringName = flow._purchase_item(&"ntronix", id)
		_check(result == &"", "buy %s (got %s)" % [id, result])
		_check(flow._inventory.count_owned(id) == before + 1, "gain one %s" % id)

	var price_label := _price_label(flow._world, &"sofa_tres_puestos")
	_check(price_label != null and price_label.text.contains("lucas"),
		"the showroom sofa has a visible purchase label")
	var counter := _find_target(flow._world, &"shop_ntronix")
	_check(counter != null, "the Ntronix counter exposes the full catalog")
	if counter != null:
		flow._on_interaction(&"shop_ntronix", &"shop", counter)
		_check(flow._view == flow.View.SHOP, "the counter opens the shop view")
		flow._close_overlay()
		_check(flow._view == flow.View.WORLD, "the shop closes back to the world")
	var spawn := Vector3(30.0, 0.23, 28.0)
	var sofa := _place(flow, &"sofa_tres_puestos", spawn + Vector3(3, 0, 3))
	_check(not sofa.is_empty(), "a sofa can be placed")
	_check(_count_id(sofa.get("model"), &"sit") == 3, "the placed sofa has three seats")
	var sofa_seat := _first_id(sofa.get("model"), &"sit")
	if sofa_seat != null:
		flow._on_interaction(&"sit", &"sit", sofa_seat)
		_check(flow._player.is_seated(), "the player sits on the placed sofa")
		var stand := InputEventAction.new()
		stand.action = &"interact"
		stand.pressed = true
		flow._input(stand)
		_check(not flow._player.is_seated(), "E stands up from the sofa")
		var sofa_unit := int(sofa.get("unit"))
		flow._on_hold_completed(&"sit", &"sit", sofa_seat)
		_check(flow._inventory.available_units(&"sofa_tres_puestos").size() == 1,
			"holding the interact button returns the placed sofa to the inventory")
		_check(not flow._placed_furniture.has(sofa_unit), "the stored sofa leaves the placed list")

	var gaming_place := _place(flow, &"silla_gaming", spawn + Vector3(4, 0, 2))
	_check_swivel(flow, gaming_place.get("model"))
	var office_chair := _place(flow, &"silla", spawn + Vector3(2, 0, 2))
	_check_swivel(flow, office_chair.get("model"))

	var bed := _place(flow, &"cama_doble", spawn + Vector3(-3, 0, 3))
	_check(not bed.is_empty(), "a bed can be placed")
	var bed_target := _first_id(bed.get("model"), &"bed")
	_check(bed_target != null, "the placed bed offers sleep")
	if bed_target != null:
		var bed_node := bed_target.get_parent() as Node3D
		flow._player.global_position = bed_node.to_global(Vector3(1.1, 0.0, 0.0))
		var day: int = flow.session.clock.get_day()
		flow._on_interaction(&"bed", &"sleep", bed_target)
		_check(flow.session.clock.get_day() == day + 1, "sleeping advances exactly one day")
		_check(flow._player.is_sleeping(), "sleeping lowers the first-person camera")
		_check(flow._fade.visible, "sleeping runs the fade animation")
		_check(flow._player.is_lying(), "sleeping lays the first-person body on the mattress")
		await create_timer(0.3).timeout
		var lying: Vector3 = flow._player.global_position
		_check(Vector2(lying.x - bed_node.global_position.x, lying.z - bed_node.global_position.z).length() < 1.5,
			"the lying body stays over the bed footprint")
		_check(flow._player.get_head_pitch() > 0.8, "the lying head turns up toward the ceiling")
		flow._player.wake_up()
		_check(not flow._player.is_lying(), "wake_up ends the lying state")
		_check(not flow._player._body_shape.disabled, "waking restores the body collision")
		_check(is_zero_approx(flow._player.get_head_pitch()), "waking restores the head pitch")

	var tv := _place(flow, &"televisor", spawn + Vector3(6, 0, 3))
	_check(not tv.is_empty(), "a TV can be placed")
	var tv_panel: MeshInstance3D = flow._tv_surface
	_check(is_instance_valid(tv_panel), "the placed TV is assigned to the WasteStation")
	_check(tv_panel != null and not tv_panel.get_meta(&"default_waste_display", false),
		"the assigned panel is the purchased TV, not the authored house one")
	var tv_stand := tv["model"].find_child("ScreenStand", true, false) as MeshInstance3D
	_check(tv_stand != null and tv_stand.visible, "a floor TV keeps its base")

	var monitor := _place(flow, &"monitor", spawn + Vector3(9, 0, 3))
	_check(not monitor.is_empty(), "a monitor can be placed")
	_check(flow._tv_surface != tv_panel, "the newly placed monitor takes over the link")
	_check_wallpapers(flow, tv.get("model"), monitor.get("model"))
	# Only unplaced units appear in the inventory. Recovering placed units goes through the world.
	flow._inventory.assign_quick_item(3, &"monitor")
	flow._configure_inventory()
	var inventory: Control = flow._inventory_ui
	_check(&"monitor" not in inventory.get_item_ids() and inventory.get_hotbar()[3] == &"",
		"the last placed monitor disappears from the inventory and its hotbar")
	flow._inventory.grant(&"monitor")
	flow._configure_inventory()
	inventory.select_item(&"monitor")
	_check(inventory.get_detail_preview().has_model(), "the monitor shows its 3D model")
	_check(not inventory.is_store_enabled() and inventory.is_place_enabled(),
		"the in-stock monitor can be placed but cannot recover another from the menu")
	inventory.store_requested.emit(&"monitor")
	_check(flow._placed_furniture.has(monitor["unit"]), "the inventory cannot recall a monitor from the world")
	var monitor_target := _first_id(monitor["model"], &"waste_display")
	flow._on_hold_completed(&"waste_display", &"", monitor_target)
	_check(not flow._placed_furniture.has(monitor["unit"])
		and flow._inventory.available_units(&"monitor").size() == 2, "holding the interact button returns the placed monitor to stock")
	_check(inventory.get_item_ids().count(&"monitor") == 1, "one grid entry per product")
	inventory.hotbar_assign_requested.emit(2, &"phone")
	_check(flow._inventory.quick_items()[2] == &"phone" and flow._inventory.quick_items()[0] == &"",
		"assigning from the inventory keeps one slot per item")
	_check(inventory.get_hotbar()[2] == &"phone", "the inventory hotbar follows the assignment")
	inventory.hotbar_assign_requested.emit(0, &"phone")
	var restored: MeshInstance3D = flow._tv_surface
	_check(is_instance_valid(restored) and restored == tv_panel
		and not restored.get_meta(&"default_waste_display", false),
		"storing the linked monitor returns the link to the placed TV")

	flow._store_furniture(tv["unit"])
	_check(not flow._inventory.is_placed_on_wall(tv["unit"]), "a stored TV forgets its wall flag")
	# The showroom wall is rejected; the same preview can mount on the house wall.
	var interior := flow._world.get_node(^"Ntronix/ntronix/Interior") as Node3D
	var basic_phone := interior.find_child("phone_tier1", true, false) as Node3D
	var second_phone := interior.find_child("phone_tier2", true, false) as Node3D
	_check(basic_phone != null and second_phone != null
		and interior.to_local(basic_phone.global_position).x < interior.to_local(second_phone.global_position).x,
		"the starter phone is on the left of the Ntronix phone display")
	flow._player.set_physics_process(false)
	flow._player.global_position = interior.to_global(Vector3(0.0, 4.20, -2.5))
	flow._player.global_rotation.y = 0.0
	flow._player.set_input_enabled(true)
	await physics_frame
	flow._set_view(flow.View.INVENTORY)
	inventory.place_requested.emit(&"televisor")
	_check(flow._view == flow.View.WORLD and flow._viewmodel.visible
		and flow._viewmodel.get_equipped_item() == &"furniture_box" and flow._viewmodel.is_equipping(),
		"Colocar en el mundo closes the menu and draws the box")
	_check(not _has_collision(flow._furniture_placement.preview),
		"the TV placement preview carries no solid collider")
	var confirm := InputEventMouseButton.new()
	confirm.button_index = MOUSE_BUTTON_RIGHT
	confirm.pressed = true
	flow._input(confirm)
	flow._furniture_placement._physics_process(0.0)
	_check(not flow._inventory.placed_furniture().has(tv["unit"]), "a click during equip cannot place the TV")
	_check(flow._furniture_placement.is_wall_mounted(), "the TV preview snaps to the wall")
	_check(not flow._furniture_placement.valid, "the showroom wall rejects the TV")
	var box_animation: AnimationPlayer = flow._viewmodel._animation
	box_animation.advance(box_animation.current_animation_length + 0.01)
	flow._input(confirm)
	flow._furniture_placement._physics_process(0.0)
	_check(not flow._inventory.placed_furniture().has(tv["unit"]), "confirming outside does not place the TV")
	var house := flow._world.get_node(^"House") as Node3D
	var camera := flow._player_camera as Camera3D
	var camera_pose := camera.transform
	camera.global_position = house.to_global(Vector3(0, 1.6, -1.2))
	camera.look_at(house.to_global(Vector3(0, 1.6, -2.7)))
	flow._furniture_placement.request_confirmation()
	flow._furniture_placement._physics_process(0.0)
	camera.transform = camera_pose
	_check(flow._inventory.is_placed_on_wall(tv["unit"]), "a wall-mounted TV remembers the flag")
	var wall_model: Node3D = flow._placed_furniture.get(tv["unit"])
	if wall_model != null:
		var wall_stand := wall_model.find_child("ScreenStand", true, false) as MeshInstance3D
		_check(wall_stand != null and not wall_stand.visible, "a wall-mounted TV hides its base")
	flow._player.set_physics_process(true)

	var console := _place(flow, &"wastestation", spawn + Vector3(0, 0, 6))
	_check(not console.is_empty(), "the bought WasteStation can be placed")
	var starter_console: Node3D = console.get("model")
	var console_target := _first_id(starter_console, &"wastestation")
	var available_consoles: int = flow._inventory.available_units(&"wastestation").size()
	flow._on_hold_completed(&"wastestation", &"", console_target)
	_check(flow._inventory.available_units(&"wastestation").size() == available_consoles + 1,
		"holding the interact button stores a placed console")
	console = _place(flow, &"wastestation", spawn + Vector3(0, 0, 6))
	_check(not console.is_empty(), "the WasteStation can be placed")
	_check(flow._inventory.is_product_placed(&"wastestation"), "the WasteStation is placed")
	_check(flow._waste_console == null, "the authored TV-stand console steps aside when placed")
	var console_model: Node3D = flow._placed_furniture.get(_unit_for(flow, &"wastestation"))
	_check(console_model != null and _count_id(console_model, &"wastestation") == 1,
		"the placed WasteStation is playable")

	var pouf := _place(flow, &"pouf", spawn + Vector3(0, 0, 3))
	var pouf_model := pouf.get("model") as Node3D
	if pouf_model != null:
		var player := flow._player as FpsController
		player.wake_up()
		var bounds: AABB = flow._world._bounds(pouf_model)
		_check(is_equal_approx(bounds.size.x, 0.82), "the pouf is 82 cm wide")
		player.global_position = pouf_model.global_position + Vector3(1.30, 0.02, 0)
		player.global_rotation.y = PI * 0.5
		player._head.look_at(pouf_model.to_global(Vector3(0, bounds.end.y, 0)))
		await physics_frame
		await physics_frame
		player._update_focus()
		_check(player.try_interact() and player.is_seated(), "aiming at the pouf cushion from the side lets the player sit")
		player.stand_up()
		_check(flow._store_furniture(int(pouf["unit"])), "the pouf can be stored after standing up")
	else:
		_check(false, "the pouf can be placed")

	await _check_wardrobe(flow, spawn + Vector3(-6, 0, 6))

	var sell_unit: int = flow._inventory.available_units(&"pouf")[0]
	var before_sale: int = flow.economy.get_balance()
	flow._sell_item(StringName(str(sell_unit)))
	_check(flow._inventory.count_owned(&"pouf") == 0, "an unplaced furniture unit can be sold")
	_check(flow.economy.get_balance() > before_sale, "selling furniture credits its resale value")

	var saved_placed: Dictionary = flow._inventory.placed_furniture()
	var copy := ShopInventory.new(flow.economy, flow._content.shop_catalog())
	_check(copy.from_save(flow._inventory.to_save()), "the expanded inventory save round-trips")
	_check(copy.placed_furniture().size() == saved_placed.size(),
		"every placed furniture pose survives a save round-trip")
	_check(copy.is_placed_on_wall(tv["unit"]), "the wall mount survives a save round-trip")

	await _check_stairs(flow)

	app.free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures == 0:
		print("PASS test_ntronix_furnishing: shop, placement, seats, sleep, screens and console.")
		quit(0)
		return
	push_error("FAIL test_ntronix_furnishing: %d checks failed" % _failures)
	quit(1)


## E on a placed wardrobe swings its doors open, then shows only the clothing
## rows; applying keeps the run's identity, saves the new clothes and shuts the
## doors again.
func _check_wardrobe(flow: Node, at: Vector3) -> void:
	var model := await _place_wardrobe_indoors(flow)
	if model == null:
		var placed := _place(flow, &"armario", at)
		model = placed.get("model") as Node3D
	_check(model != null, "a wardrobe can be placed")
	var target := _first_id(model, &"use_furniture_wardrobe")
	_check(target != null, "the placed wardrobe offers to open")
	if target == null:
		return
	var before: Dictionary = flow._milestones.protagonist_look.duplicate(true)
	flow._on_interaction(&"use_furniture_wardrobe", &"", target)
	flow._on_interaction(&"use_furniture_wardrobe", &"", target)
	await create_timer(0.7).timeout
	_check(flow._world.is_wardrobe_open(model), "E swings the wardrobe doors open")
	var creator := flow.app.presentation_mount.get_node_or_null("CharacterCreator") as Control
	_check(creator != null and creator.is_wardrobe(), "the doors reveal the clothes-only creator")
	_check(flow.app.presentation_mount.find_children("CharacterCreator*", "", false, false).size() == 1,
		"a double E opens one wardrobe menu")
	if creator == null:
		return
	_check(not flow.progression.has_reached(CompanyProgression.STAGE_ENTERPRISE)
		and not creator.get_outfit_options("top").has(7) and not creator.get_outfit_options("bottom").has(7),
		"before Enterprise the wardrobe hides the tuxedo")
	# A long-sleeved top, so the first-person sleeves must show its colour.
	while not MannequinAvatar.wears_long_sleeves(creator.get_look()) or creator.get_look()["top"] == before.get("top"):
		creator.step_outfit("top", 1)
	var chosen: Dictionary = creator.get_look()
	creator.next_step()
	await process_frame
	var sleeve: StandardMaterial3D = flow._viewmodel.get_sleeve_material()
	_check(sleeve != null and flow._viewmodel.long_sleeves
		and sleeve.albedo_color.is_equal_approx(MannequinAvatar.garment_color(chosen, "top", Color.TRANSPARENT)),
		"the first-person sleeves take the new top's colour")
	var after: Dictionary = flow._milestones.protagonist_look
	_check(after.get("top") == chosen["top"] and after.get("top") != before.get("top"), "applying saves the new top")
	_check(after.get("sex") == before.get("sex") and after.get("hair") == before.get("hair"),
		"the wardrobe keeps sex and hair")
	_check(flow._view == flow.View.WORLD, "applying returns to the world")
	await create_timer(0.7).timeout
	_check(not flow._world.is_wardrobe_open(model), "closing the menu shuts the doors")


## The real placement path (preview, support and clearance) under the starting
## house's ceiling: the 2 m wardrobe must fit on some free floor near the bed.
func _place_wardrobe_indoors(flow: Node) -> Node3D:
	var player := flow._player as FpsController
	var bed: Node3D = flow._placed_furniture.get(_unit_for(flow, &"cama_individual"))
	var units: Array[int] = flow._inventory.available_units(&"armario")
	if bed == null or units.is_empty():
		_check(false, "the starting bed and a stored wardrobe exist")
		return null
	var placed_before: int = flow._placed_furniture.size()
	player.set_physics_process(false)
	player.global_position = bed.to_global(Vector3(1.25, 0, 0))
	flow._start_furnishing(&"armario")
	var valid := false
	for step in 16:
		var yaw := TAU * float(step) / 16.0
		var floor_point := player.global_position + Vector3(sin(yaw), 0.0, cos(yaw)) * 1.9
		_aim_at(player, floor_point)
		await physics_frame
		await physics_frame
		if flow._furniture_placement.valid:
			valid = true
			flow._furniture_placement.request_confirmation()
			await physics_frame
			break
	player.set_physics_process(true)
	_check(valid, "the real placement preview finds room for the 2 m wardrobe inside the house")
	if not valid:
		flow._cancel_furnishing()
		return null
	_check(flow._placed_furniture.size() == placed_before + 1, "confirming the preview places the wardrobe")
	return flow._placed_furniture.get(units[0]) as Node3D


## The real controller climbs both flights: forward up the right flight, left
## across the open landing (no central divider), then forward onto the deck.
func _check_starting_house(flow: Node) -> void:
	var player := flow._player as FpsController
	var chair: Node3D = flow._placed_furniture.get(_unit_for(flow, &"silla"))
	var seat := _first_id(chair, &"sit")
	var laptop: Node3D = flow._placed_furniture.get(_unit_for(flow, &"computer_basic_laptop"))
	var bed: Node3D = flow._placed_furniture.get(_unit_for(flow, &"cama_individual"))
	var spawn := player.global_transform
	player.set_physics_process(false)
	player.global_position = bed.to_global(Vector3(1.25, 0, 0))
	_aim_at(player, bed.to_global(flow._world._bounds(bed).get_center()))
	player._update_focus()
	_check(player._focused_id == &"bed", "aiming from the side can reach the bed (%s)" % player._interaction_ray.get_collider())
	player.global_transform = spawn
	flow._on_interaction(&"sit", &"sit", seat)
	await create_timer(0.32).timeout
	_check(player.is_seated(), "the humble starter chair can be sat")
	var computer_target := _first_id(laptop, &"computer")
	_check(computer_target != null, "the starter laptop still offers the computer")
	if computer_target != null:
		flow._on_interaction(&"computer", &"computer", computer_target)
	_check(flow._view == flow.View.PAY_BOX and flow._office_actions.visible,
		"the starter laptop opens the computer actions")
	flow._office_actions.close_dialog()
	player.stand_up()
	player.set_physics_process(true)

	var house := flow._world.get_node(^"House") as Node3D
	var old_sofa := house.global_transform * Transform3D(Basis(Vector3.UP, PI), flow._world.LEGACY_STARTER_SOFA_POSITION)
	var corrected := house.global_transform * Transform3D(Basis(Vector3.UP, PI), flow._world.STARTER_SOFA_POSITION)
	var resolved: Transform3D = flow._world.resolve_saved_furniture_pose(&"sofa_tres_puestos", old_sofa)
	_check(resolved.is_equal_approx(corrected), "old saves move a legacy sofa pose to the corrected one")
	var placement: Node3D = flow._furniture_placement
	placement.start(-1, &"pouf")
	placement.set_physics_process(false)
	placement.preview.global_position = house.to_global(Vector3(1.50, 0.135, 1.82))
	_check(not placement._is_clear(placement._bounds), "placement rejects the path of the closed entrance door")
	placement.preview.global_position = house.to_global(Vector3(-0.50, 0.135, 2.06))
	_check(placement._is_clear(placement._bounds), "placement accepts free floor beside the door path")
	placement.cancel()


func _aim_at(player: FpsController, point: Vector3) -> void:
	var direction := player._head.global_position.direction_to(point)
	player.global_rotation.y = atan2(-direction.x, -direction.z)
	player._head.rotation.x = asin(direction.y)


func _check_swivel(flow: Node, chair: Node3D) -> void:
	var seat := _first_id(chair, &"sit")
	_check(seat != null and seat.has_meta(&"seat_swivel"), "the chair exposes its swivel")
	if seat == null or not seat.has_meta(&"seat_swivel"):
		return
	var pivot := seat.get_meta(&"seat_swivel") as Node3D
	var before := pivot.rotation
	flow._on_interaction(&"sit", &"sit", seat)
	flow._player._rotate_view(Vector2(0.6, 0.2))
	_check(pivot.rotation.is_equal_approx(before - Vector3.UP * 0.6), "chair follows seated yaw only")
	flow._player.stand_up()
	flow._player._rotate_view(Vector2(0.6, 0.0))
	_check(pivot.rotation.is_equal_approx(before - Vector3.UP * 0.6), "standing yaw leaves the chair in place")


func _check_stairs(flow: Node) -> void:
	var interior := flow._world.get_node(^"Ntronix/ntronix/Interior") as Node3D
	var player: FpsController = flow._player
	player.global_position = interior.to_global(Vector3(5.1, 0.05, 1.15))
	player.global_rotation.y = interior.global_rotation.y
	for _i in 4:
		await physics_frame
	Input.action_press(&"move_forward", 1.0)
	for _i in 78:
		await physics_frame
	var landing := interior.to_local(player.global_position)
	_check(absf(landing.y - 2.10) < 0.12, "the player climbs the first Ntronix flight (y=%.2f)" % landing.y)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_left", 1.0)
	for _i in 24:
		await physics_frame
	Input.action_release(&"move_left")
	var crossed := interior.to_local(player.global_position)
	_check(crossed.x > 3.0 and crossed.x < 3.8, "the landing reaches the second flight (x=%.2f)" % crossed.x)
	player.global_rotation.y += PI
	Input.action_press(&"move_forward", 1.0)
	for _i in 100:
		await physics_frame
	Input.action_release(&"move_forward")
	var top := interior.to_local(player.global_position)
	_check(absf(top.y - 4.20) < 0.12, "the second flight reaches the showroom (y=%.2f)" % top.y)
	_check(top.z > 0.8, "the stairs open onto the second floor deck (z=%.2f)" % top.z)


func _place(flow: Node, id: StringName, at: Vector3) -> Dictionary:
	var units: Array[int] = flow._inventory.available_units(id)
	if units.is_empty():
		return {}
	var unit := units[0]
	flow._confirm_furniture(unit, Transform3D(Basis.IDENTITY, at))
	return {"unit": unit, "model": flow._placed_furniture.get(unit)}


func _unit_for(flow: Node, id: StringName) -> int:
	for unit: int in flow._placed_furniture:
		if flow._inventory.item_product(unit) == id:
			return unit
	return 0


func _find_target(world: Node, id: StringName) -> WorldInteractable:
	for target: WorldInteractable in world.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == id:
			return target
	return null


func _price_label(world: Node, product: StringName) -> Label3D:
	for target: WorldInteractable in world.find_children("*", "WorldInteractable", true, false):
		if target.is_in_group(&"playtest_shop_product") and target.get_meta(&"product_id", &"") == product:
			return target.get_node_or_null(^"Price") as Label3D
	return null


func _first_id(node: Node, id: StringName) -> WorldInteractable:
	if node == null:
		return null
	for target: WorldInteractable in node.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == id:
			return target
	return null


func _count_id(node: Node, id: StringName) -> int:
	if node == null:
		return 0
	var count := 0
	for target: WorldInteractable in node.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == id:
			count += 1
	return count


func _has_collision(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if _has_collision(child):
			return true
	return false


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_ntronix_furnishing: %s" % message)
