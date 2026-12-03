extends Node

const TeamBinding = preload("res://game/app/session/team_binding.gd")
const RunMilestones = preload("res://game/app/session/run_milestones.gd")
const SessionContent = preload("res://game/app/session/session_content.gd")
const HELP := preload("res://game/presentation/tutorial/tutorial_help.tscn")
const TUTORIAL: TutorialCatalogData = preload("res://game/content/tutorial/tutorial_catalog.tres")
const TITLE := preload("res://game/presentation/menus/title_menu.tscn")
const PAUSE := preload("res://game/presentation/menus/pause_menu.tscn")
const PHONE := preload("res://game/presentation/phone/phone.tscn")
const COMPUTER := preload("res://game/presentation/computer/computer_screen.tscn")
const STATION := preload("res://game/world/placement/office_station.tscn")
const PLAYER := preload("res://game/app/player/fps_controller.tscn")
const PROMPT := preload("res://game/presentation/interaction/interaction_prompt.tscn")
const SHOP := preload("res://game/presentation/shop/shop_catalog.tscn")
const AUDIO := preload("res://game/presentation/audio/audio_director.tscn")
const INTRO := preload("res://game/presentation/cinematics/intro_cinematic.tscn")
const INTRO_SCRIPT := preload("res://game/content/narrative/intro_script.tres")
const ENDING := preload("res://game/presentation/cinematics/ending_sequence.tscn")
const ENDING_SCRIPT := preload("res://game/content/narrative/ending_admiria_d2.tres")

enum View { TITLE, CINEMATIC, WORLD, PHONE, COMPUTER, SHOP, PAUSE }

var app: AppRoot
var hud: Control
var world_scene: PackedScene
var save_path: String = SaveService.DEFAULT_SAVE_PATH

var session := GameSession.new()
var economy := EconomyState.new()
var progression := CompanyProgression.new(economy)
var contracts := ContractsState.new()
var company := CompanyState.new(economy, progression, contracts)
var attributes := ProtagonistAttributes.new()

var _content := SessionContent.new()
var _inventory := ShopInventory.new(economy, _content.shop_catalog())
var _offers: OfferBoard
var _vibecoding: VibecodingSession
var _wellbeing: WellbeingCycle
var _scrolltok := false
var _view := View.TITLE
var _new_game := true
var _ending_complete := false
var _last_clock_minute := -1
var _preferences := PlayerPreferences.new()
var _milestones := RunMilestones.new()
var _current_project: StringName
var _title: Control
var _phone: Control
var _help: Control
var _shop: Control
var _shop_id: StringName
var _computer: Control
var _pause: Control
var _intro: Control
var _prompt: Label
var _player: FpsController
var _world: Node3D
var _company_doors: Dictionary[StringName, Node3D] = {}
var _station_slots: Dictionary[StringName, WorldInteractable] = {}
var _room: StringName
var _team: TeamBinding
var _audio: Node


func _ready() -> void:
	var vitals := app.get_player_vitals()
	_wellbeing = WellbeingCycle.new(vitals)
	_vibecoding = VibecodingSession.new(_content.vibecoding_config(), vitals, attributes)
	_vibecoding.attempt_resolved.connect(_on_attempt_resolved)
	_vibecoding.session_finished.connect(_on_work_finished)

	session.save_service.save_path = save_path
	var providers := {
		&"economy": economy,
		&"vitals": vitals,
		&"contracts": contracts,
		&"client_relations": contracts.get_clients(),
		&"attributes": attributes,
		&"progression": progression,
		&"company": company,
		&"inventory": _inventory,
		&"milestones": _milestones,
	}
	for id: StringName in providers:
		session.save_service.register_provider(id, providers[id])
	session.save_service.finished_source = func() -> bool: return _ending_complete
	progression.ending_triggered.connect(_play_ending)
	add_child(session)
	session.clock.set_process(false)
	session.clock.day_changed.connect(_on_day_changed)
	session.clock.hour_changed.connect(_on_hour_changed)
	session.clock.day_locked.connect(_on_day_locked)
	economy.balance_changed.connect(hud.set_balance)
	contracts.contract_status_changed.connect(_refresh_contract)
	contracts.work_added.connect(_on_work_added)
	contracts.delivered.connect(_on_delivered)

	_audio = AUDIO.instantiate()
	add_child(_audio)
	_title = _mount(TITLE)
	_title.set_save_status(SaveService.Status.find_key(session.save_service.get_status()))
	_title.start_requested.connect(_prepare_new)
	_title.new_game_requested.connect(_prepare_new)
	_title.continue_requested.connect(_prepare_continue)
	_title.exit_transition_finished.connect(_begin_play)
	_title.quit_requested.connect(get_tree().quit)

	_pause = _mount(PAUSE)
	_pause.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_pause.resume_requested.connect(_resume)
	_pause.quit_requested.connect(get_tree().quit)
	for menu: Control in [_title, _pause]:
		menu.volume_change_requested.connect(_save_volume)
		menu.mouse_sensitivity_change_requested.connect(_save_preference.bind(&"sensitivity"))
		menu.fov_change_requested.connect(_save_preference.bind(&"fov"))
		menu.ui_scale_change_requested.connect(_save_preference.bind(&"ui_scale"))
		menu.subtitles_change_requested.connect(_save_preference.bind(&"subtitles"))
		menu.reduce_motion_change_requested.connect(_save_preference.bind(&"reduce_motion"))

	_phone = _mount(PHONE)
	_phone.phone_close_requested.connect(_close_overlay)
	_phone.contract_accept_requested.connect(_accept_contract)
	_phone.contract_reject_requested.connect(_reject_contract)
	_phone.contract_cancel_requested.connect(_cancel_contract)
	_phone.delivery_requested.connect(_deliver_contract)
	_phone.scrolltok_start_requested.connect(_set_scrolltok.bind(true))
	_phone.scrolltok_stop_requested.connect(_set_scrolltok.bind(false))
	_phone.mute_requested.connect(_audio.set_notifications_muted)
	_phone.linkedout_profile_submitted.connect(_submit_profile)
	_team = TeamBinding.new(company, _phone, _audio)
	_phone.set_stopify_tracks(_audio.get_stopify_titles())
	_audio.bind_phone(_phone)
	_audio.stopify_state_changed.connect(_phone.set_stopify_state)
	_computer = _mount(COMPUTER)
	_computer.attempt_requested.connect(_attempt_work)
	_computer.computer_close_requested.connect(_close_computer)
	_audio.bind_computer(_computer)
	_shop = _mount(SHOP)
	_shop.purchase_requested.connect(_buy_item)
	_shop.sale_requested.connect(_sell_item)
	_shop.close_requested.connect(_close_overlay)
	_prompt = _mount(PROMPT) as Label
	_help = _mount(HELP)
	_help.set_help_texts(TUTORIAL.steps + TUTORIAL.contextual_tips)
	_help.help_dismissed.connect(_milestones.mark_help)
	_help.help_completed.connect(_milestones.mark_help)
	_apply_preferences()

	hud.quick_slot_select_requested.connect(hud.set_selected_quick_slot)
	hud.set_balance(economy.get_balance())
	_set_view(View.TITLE)


func _mount(scene: PackedScene) -> Control:
	var ui := scene.instantiate() as Control
	app.presentation_mount.add_child(ui)
	return ui


func _process(delta: float) -> void:
	if _scrolltok:
		session.clock.time_scale = _wellbeing.scrolltok_tick(delta)
	if _view == View.WORLD or _view == View.PHONE or _view == View.COMPUTER or _view == View.SHOP:
		_refresh_clock()


func _input(event: InputEvent) -> void:
	if _view == View.WORLD and event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if hud.get_selected_quick_slot() == &"phone":
				_open_phone()
			get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"open_phone") and not event.is_echo():
		if _view == View.WORLD:
			_open_phone()
			get_viewport().set_input_as_handled()
		elif _view == View.PHONE:
			_phone.request_close()
			get_viewport().set_input_as_handled()
	if _view == View.WORLD and event.is_action_pressed(&"pause") and not event.is_echo():
		_pause.show_main()
		_set_view(View.PAUSE)
		get_tree().paused = true
		get_viewport().set_input_as_handled()


func _prepare_new() -> void:
	_new_game = true


func _prepare_continue() -> void:
	if session.save_service.load_game() != OK:
		_title.set_save_status(&"CORRUPT")
		_title.reset_title()
		return
	_new_game = false


func _begin_play() -> void:
	_mount_world()
	_sync_doors()
	_configure_stage()
	if _new_game:
		_wellbeing.begin_new_game()
		company.add_player_station(&"computer", &"home")
		contracts.add_offer(_content.offer_definition(SessionContent.INTRO))
	else:
		_phone.set_linkedout_profile_sent(_milestones.profile_submitted)
		_help.set_done_helps(_milestones.completed_help)
		for id: StringName in contracts.get_contract_ids():
			_refresh_contract(id, contracts.get_status(id))

	_restore_stations()
	_team.refresh()
	app.bind_vitals_to_hud(app.get_player_vitals(), hud)
	hud.set_balance(economy.get_balance())
	_refresh_clock()
	if _new_game:
		_intro = _mount(INTRO)
		_intro.set_reduce_motion(_preferences.read(&"reduce_motion"))
		_intro.beat_changed.connect(_speak_intro)
		_intro.cinematic_finished.connect(_finish_intro)
		_set_view(View.CINEMATIC)
		if _intro.play_cinematic(INTRO_SCRIPT):
			return
		_finish_intro(&"")
	elif progression.is_ending_triggered():
		_play_ending()
	else:
		_set_view(View.WORLD)


func _speak_intro(_beat: int) -> void:
	_audio.speak("Protagonista", _intro.get_subtitle_text(), false)


func _finish_intro(_id: StringName) -> void:
	_audio.stop_voices()
	_intro.hide()
	_intro.queue_free()
	_intro = null
	_set_view(View.WORLD)
	_help.show_help(&"step_01_movement_phone")


func _play_ending() -> void:
	var ending := _mount(ENDING)
	ending.set_reduce_motion(_preferences.read(&"reduce_motion"))
	ending.ending_finished.connect(_finish_ending)
	_audio.set_stage(&"ending")
	_set_view(View.CINEMATIC)
	ending.play_ending(ENDING_SCRIPT)


func _finish_ending() -> void:
	_ending_complete = true
	if session.save_service.save_now() != OK:
		push_error("Unable to save the finished VibeLiving run.")
	get_tree().reload_current_scene.call_deferred()


func _mount_world() -> void:
	_world = world_scene.instantiate() as Node3D
	app.world_mount.add_child(_world)
	for target: Node3D in get_tree().get_nodes_in_group(&"world_interaction_target"):
		if not _world.is_ancestor_of(target):
			continue
		var interaction := WorldInteractable.new()
		interaction.interactable_id = StringName(target.get_meta(&"interactable_id"))
		interaction.prompt_text = String(target.get_meta(&"prompt_text", interaction.interactable_id))
		interaction.interaction_kind = StringName(target.get_meta(&"interaction_kind", &"default"))
		target.add_child(interaction)
		match interaction.interactable_id:
			&"door_startup":
				_company_doors[&"startup"] = target
			&"door_enterprise":
				_company_doors[&"enterprise"] = target

	for room: Area3D in get_tree().get_nodes_in_group(&"world_room"):
		if _world.is_ancestor_of(room):
			room.player_entered_room.connect(_enter_room)
			room.player_left_room.connect(_leave_room)
	for marker: Marker3D in get_tree().get_nodes_in_group(&"world_station_slot"):
		if _world.is_ancestor_of(marker):
			_mount_station_slot(marker)

	_player = PLAYER.instantiate()
	_player.set_input_enabled(false)
	app.world_mount.add_child(_player)
	_player.interaction_triggered.connect(_on_interaction)
	_player.interactable_focused.connect(_on_focus)
	_player.interactable_unfocused.connect(_on_unfocus)
	_player.walked.connect(_audio.notify_walked)
	_audio.bind_avatar(_player)
	_player.global_transform = (_world.get_node("Spawn") as Marker3D).global_transform
	_player.velocity = Vector3.ZERO
	_audio.set_place(&"home")
	_apply_camera_preferences()


func _save_volume(channel: StringName, value: float) -> void:
	_save_preference(value, channel)


func _save_preference(value: Variant, key: StringName) -> void:
	_preferences.write(key, value)
	_apply_preferences()


func _apply_preferences() -> void:
	for channel: StringName in [&"master", &"music", &"sfx", &"crews"]:
		var volume := clampf(_preferences.read(channel), 0.0, 1.0)
		_audio.set_channel_volume(channel, volume)
		_title.set_volume(channel, volume)
		_pause.set_volume(channel, volume)
	var sensitivity := clampf(_preferences.read(&"sensitivity"), 0.25, 2.0)
	var fov := clampf(_preferences.read(&"fov"), 60.0, 100.0)
	var scale := clampf(_preferences.read(&"ui_scale"), 0.6, 1.25)
	var subtitles: bool = _preferences.read(&"subtitles")
	var reduced: bool = _preferences.read(&"reduce_motion")
	for menu: Control in [_title, _pause]:
		menu.set_mouse_sensitivity(sensitivity)
		menu.set_fov(fov)
		menu.set_ui_scale(scale)
		menu.set_subtitles(subtitles)
		menu.set_reduce_motion(reduced)
	hud.set_ui_scale(scale)
	_audio.set_subtitles_enabled(subtitles)
	_phone.reduce_motion = reduced
	_computer.reduce_motion = reduced
	_help.set_reduce_motion(reduced)
	_help.set_ui_scale(scale)
	_apply_camera_preferences()


func _apply_camera_preferences() -> void:
	if is_instance_valid(_player):
		var sensitivity := clampf(_preferences.read(&"sensitivity"), 0.25, 2.0)
		_player.mouse_sensitivity = FpsController.DEFAULT_MOUSE_SENSITIVITY * sensitivity
		_player.set_field_of_view(clampf(_preferences.read(&"fov"), 60.0, 100.0))


func _set_view(view: View) -> void:
	_view = view
	_help.hide_help()
	_title.visible = view == View.TITLE
	_pause.visible = view == View.PAUSE
	_phone.visible = view == View.PHONE
	_computer.visible = view == View.COMPUTER
	_shop.visible = view == View.SHOP
	_prompt.hide()
	hud.visible = view == View.WORLD or view == View.PHONE or view == View.COMPUTER or view == View.SHOP
	hud.set_quick_access_input_enabled(view == View.WORLD)
	if is_instance_valid(_player):
		_player.set_input_enabled(view == View.WORLD)
	session.clock.set_process(hud.visible)


func _resume() -> void:
	get_tree().paused = false
	_set_view(View.WORLD)


func _open_phone() -> void:
	_set_view(View.PHONE)
	_help.complete_help(&"step_01_movement_phone")
	if not contracts.get_ids_with_status(ContractsState.STATUS_READY).is_empty():
		_help.show_help(&"step_04_complete_deliver")
	else:
		_help.show_help(&"step_02_linkedout_crews")


func _submit_profile() -> void:
	_milestones.profile_submitted = true
	_phone.set_linkedout_profile_sent(true)
	_help.complete_help(&"step_02_linkedout_crews")


func _close_overlay() -> void:
	_set_view(View.WORLD)
	if attributes.get_delivered_contracts() > 0:
		_help.show_help(&"step_06_sleep_days")


func _on_focus(_id: StringName, _kind: StringName, text: String) -> void:
	_prompt.text = "E · %s" % text
	_prompt.visible = _view == View.WORLD


func _on_unfocus(_id: StringName) -> void:
	_prompt.hide()


func _on_interaction(id: StringName, _kind: StringName, target: Node) -> void:
	match id:
		&"bed":
			_help.complete_help(&"step_06_sleep_days")
			var clock := session.clock
			_wellbeing.sleep_until(clock.get_hour(), clock.get_minute(), GameClock.WAKE_HOUR)
			clock.sleep()
		&"computer":
			_open_computer()
		&"shop_d2":
			_open_shop(&"d2", "D2")
		&"shop_ntronix":
			_open_shop(&"ntronix", "Ntronix")
		&"door_startup":
			_open_office(&"startup")
		&"door_enterprise":
			_open_office(&"enterprise")
		&"station_slot":
			_install_station(target as WorldInteractable)


func _enter_room(id: StringName) -> void:
	_room = id
	company.set_player_room(id)
	_audio.set_place(&"office")


func _leave_room(id: StringName) -> void:
	if _room == id:
		_room = &""
		company.set_player_room(&"")
		_audio.set_place(&"street")


func _mount_station_slot(marker: Marker3D) -> void:
	var room: StringName = marker.get_meta(&"room_id")
	var id := StringName("%s/%s" % [room, marker.name])
	var target := WorldInteractable.new()
	target.interactable_id = &"station_slot"
	target.prompt_text = "Colocar estación"
	target.set_meta(&"slot_id", id)
	target.set_meta(&"room_id", room)
	target.collision_layer = 1
	target.collision_mask = 0
	target.monitoring = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.9, 0.8)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.45
	target.add_child(collision)
	marker.add_child(target)
	_station_slots[id] = target


func _install_station(target: WorldInteractable) -> void:
	var item := _inventory.available_computer()
	if item == 0:
		_prompt.text = "Compra un computador en Ntronix"
		return
	var id: StringName = target.get_meta(&"slot_id")
	var room: StringName = target.get_meta(&"room_id")
	if company.add_station(id, room):
		_inventory.install_computer(item, id)
		_show_station(target)


func _show_station(target: WorldInteractable) -> void:
	target.interaction_enabled = false
	target.collision_layer = 0
	target.get_parent().add_child(STATION.instantiate())


func _restore_stations() -> void:
	for station: Dictionary in company.get_stations():
		var target: WorldInteractable = _station_slots.get(station["id"])
		if target != null:
			_show_station(target)


func _open_shop(shop_id: StringName, display_name: String) -> void:
	_shop_id = shop_id
	_set_view(View.SHOP)
	_shop.configure(shop_id, display_name, _inventory.get_products(shop_id, progression.get_stage()))
	_shop.set_assets(_inventory.get_sellable_assets(), economy.get_balance())


func _buy_item(item_id: StringName) -> void:
	var result := _inventory.purchase(_shop_id, item_id, progression.get_stage())
	_shop.show_purchase_result(item_id, result)
	_audio.play_purchase_result(result == &"")
	_refresh_shop()


func _sell_item(asset_id: StringName) -> void:
	var result := _inventory.sell(asset_id)
	_shop.show_sale_result(asset_id, result)
	_refresh_shop()


func _refresh_shop() -> void:
	_shop.set_products(_inventory.get_products(_shop_id, progression.get_stage()))
	_shop.set_assets(_inventory.get_sellable_assets(), economy.get_balance())


func _open_office(stage: StringName) -> void:
	if not progression.has_reached(stage):
		if progression.get_next_stage() != stage:
			_prompt.text = "Compra primero la oficina de Startup"
			return
		if not progression.try_promote(stage, session.clock.get_day()):
			_prompt.text = "Necesitas %d lucas" % progression.get_promotion_fee(stage)
			return
		_configure_stage()
	_sync_doors()


func _sync_doors() -> void:
	for stage: StringName in _company_doors:
		_company_doors[stage].set_open(progression.has_reached(stage))


func _configure_stage() -> void:
	var stage := progression.get_stage()
	_offers = OfferBoard.new(_content.clients_for_stage(stage), contracts.get_clients())
	_offers.set_stage(stage)
	_phone.set_company_stage(stage)
	_audio.set_stage(stage)
	_team.refresh()


func _on_day_changed(day: int) -> void:
	contracts.advance_day(day)
	contracts.get_clients().recover_day()
	company.advance_day(day)
	for offer: Dictionary in _offers.roll_day(day):
		contracts.add_offer(offer)
	_refresh_clock()
	progression.advance_day(day)


func _on_hour_changed(hour: int) -> void:
	company.advance_hour(hour)
	var late := not contracts.get_ids_with_status(ContractsState.STATUS_LATE).is_empty()
	_wellbeing.awake_hour(_vibecoding.is_active(), late, _scrolltok)


func _on_day_locked() -> void:
	_vibecoding.finish()
	_computer.set_progress_blocked(true, "Son las 04:00. Ve a dormir.")
	_refresh_clock()


func _set_scrolltok(active: bool) -> void:
	_scrolltok = active
	_phone.set_scrolltok_active(active)
	if not active:
		_wellbeing.stop_scrolltok()
		session.clock.time_scale = 1.0


func _refresh_clock() -> void:
	var clock := session.clock
	var minute := clock.get_day() * 1440 + clock.get_hour() * 60 + clock.get_minute()
	if minute == _last_clock_minute:
		return
	_last_clock_minute = minute
	hud.set_day(clock.get_day())
	hud.set_time(clock.get_hour(), clock.get_minute())
	hud.set_day_locked(clock.is_locked())
	_phone.set_status_time("%02d:%02d" % [clock.get_hour(), clock.get_minute()])


func _accept_contract(id: StringName) -> void:
	if not contracts.accept(id, session.clock.get_day()):
		_refresh_contract(id, contracts.get_status(id))


func _reject_contract(id: StringName) -> void:
	contracts.cancel(id)


func _cancel_contract(id: StringName) -> void:
	contracts.cancel(id)
	_phone.set_contract_state(id, contracts.get_status(id))


func _deliver_contract(id: StringName) -> void:
	contracts.deliver(id, economy)
	_phone.set_contract_state(id, contracts.get_status(id))


func _refresh_contract(id: StringName, state: StringName) -> void:
	var data := _content.get_contract(id)
	if data == null:
		return
	var client := _content.client_name(data.client_id)
	var expected := roundi(contracts.get_quality_expected(id))
	var payment := contracts.get_agreed_price(id)
	if state == ContractsState.STATUS_OFFER:
		_phone.show_contract_offer(id, client, data.description, payment, "%d días" % data.deadline_days, data.work_units, expected, data.difficulty)
		return
	for offer: Dictionary in _phone.get_contract_offers():
		if offer["id"] == id:
			_phone.remove_contract_offer(id)
			break
	if state == ContractsState.STATUS_CANCELLED and contracts.get_accepted_day(id) < 0:
		return
	_phone.show_contract(
		id, client, data.title, payment, _deadline(id), data.work_units,
		roundi(contracts.get_work_done(id)), expected, data.difficulty, state
	)


func _on_delivered(id: StringName, amount: int) -> void:
	attributes.register_delivery()
	_help.complete_help(&"step_04_complete_deliver")
	_help.show_help(&"step_05_bars_shop_rest")
	_phone.set_reputation(roundi(contracts.get_clients().get_reputation()))
	_phone.add_delivery_reply(StringName("delivery:%s" % id), id, "Pago recibido: %d lucas." % amount)


func _deadline(id: StringName) -> String:
	return "Día %d" % contracts.get_deadline_day(id)


func _open_computer() -> void:
	_set_view(View.COMPUTER)
	_computer.set_progress_blocked(session.clock.is_locked(), "Son las 04:00. Ve a dormir.")
	if session.clock.is_locked():
		_computer.clear_contract()
		return
	var active := contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	if active.is_empty():
		_computer.clear_contract()
		_computer.set_session_active(false, "Acepta una oferta desde el celular")
		return
	_current_project = active[0]
	var data := _content.get_contract(_current_project)
	_computer.set_contract(_current_project, _content.client_name(data.client_id), data.title, _deadline(_current_project))
	_vibecoding.set_stress(app.get_player_vitals().get_bar_value(&"stress") * 100.0)
	var tool := company.get_tool_tier(&"computer")
	_computer.set_tool_level(maxi(tool - 1, 0))
	if _vibecoding.start(_current_project, &"computer", contracts.create_view(_current_project), StringName(str(tool)), 1):
		_computer.set_zone(_vibecoding.get_effective_zone_ratio())
		_refresh_computer()
		_computer.set_session_active(true)
		_help.show_help(&"step_03_contract_laptop")


func _attempt_work(position: float) -> void:
	if not session.clock.is_locked():
		_vibecoding.attempt(position)


func _on_work_added(id: StringName, _applied: float, _remaining: float) -> void:
	_refresh_contract(id, contracts.get_status(id))


func _on_attempt_resolved(hit: bool, _work_added: float) -> void:
	_refresh_computer()
	_computer.show_attempt_result(hit)
	_vibecoding.set_stress(app.get_player_vitals().get_bar_value(&"stress") * 100.0)
	_computer.set_zone(_vibecoding.get_effective_zone_ratio())


func _refresh_computer() -> void:
	_computer.set_progress(contracts.get_work_done(_current_project) / contracts.get_work_required(_current_project))
	_computer.set_quality(contracts.get_quality(_current_project) / 100.0)


func _on_work_finished(reason: StringName) -> void:
	var message := ""
	if reason == VibecodingSession.REASON_COMPLETED:
		message = "Proyecto listo: entrégalo desde el celular"
		_help.complete_help(&"step_03_contract_laptop")
	_computer.set_session_active(false, message)


func _close_computer() -> void:
	_vibecoding.finish()
	_set_view(View.WORLD)
