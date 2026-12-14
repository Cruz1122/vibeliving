extends SceneTree
## Offline Day 1 smoke and cross-platform save verification (#114: TEC-001, TEC-002, TEC-009, SAV-012).
##
## Default run: plays Day 1 through delivering the intro contract and sleeping,
## reloads the save through the title screen, and removes its temporary save.
## Optional user args (passed after `--`):
##   --write-save=<path>   Write the Day 1 -> Day 2 save to <path> and keep it.
##   --verify-save=<path>  Load an existing save (e.g. produced on Linux) and verify Continue.

const MAIN := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var write_path := _get_user_arg("--write-save=")
	var verify_path := _get_user_arg("--verify-save=")

	if not verify_path.is_empty():
		await _verify_existing_save(verify_path)
	elif not write_path.is_empty():
		await _play_day_one_and_save(write_path)
	else:
		var temp_save := "user://export_smoke_offline_%d.save" % OS.get_process_id()
		await _play_day_one_and_save(temp_save)
		await _verify_existing_save(temp_save)
		_cleanup_save(temp_save)

	await create_timer(0.5).timeout
	if _failures == 0:
		print("PASS test_export_smoke_offline (os=%s)" % OS.get_name())
	quit(0 if _failures == 0 else 1)


func _play_day_one_and_save(save_path: String) -> void:
	_cleanup_save(save_path)
	var app := _open_game(save_path)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	var hud: Control = ui.get_node("Hud")

	_check(title.visible, "title menu opens on launch")
	_check(title.get_save_status() == &"NO_SAVE", "fresh profile reports NO_SAVE")

	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	_check(intro.is_playing(), "new game starts the intro sequence")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(hud.visible and hud.get_balance() == -80, "day 1 starts in room with -80 balance")

	var phone: Control = ui.get_node("Phone")
	_press_action(&"open_phone")
	_check(phone.visible, "phone opens offline")
	_check(phone.get_contract_offers().size() > 0 and phone.get_contract_offers()[0]["id"] == INTRO_ID, "intro offer available offline")
	phone.linkedout_profile_submitted.emit()
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(phone.get_contracts()[0]["state"] == &"active", "intro contract accepted")
	phone.request_close()

	await _interact(app, &"computer")
	var computer: Control = ui.get_node("ComputerScreen")
	_check(computer.visible and computer.is_session_running(), "laptop opens vibecoding session")
	for _hit: int in range(20):
		computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	_check(is_equal_approx(computer.get_progress(), 1.0), "intro contract reaches 100% progress")
	_check(not computer.is_session_running(), "session closes on completion")
	computer.computer_close_requested.emit()

	_press_action(&"open_phone")
	phone.delivery_requested.emit(INTRO_ID)
	_check(hud.get_balance() == 120, "delivering intro contract pays 200 and leaves 120 balance")
	phone.request_close()

	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.clock.get_day() == 2 and flow.session.clock.get_hour() == 8, "sleeping advances to day 2 at 08:00")
	_check(FileAccess.file_exists(save_path), "sleep persists save file at %s" % save_path)
	app.free()


func _verify_existing_save(save_path: String) -> void:
	_check(FileAccess.file_exists(save_path), "save file exists before load: %s" % save_path)
	var app := _open_game(save_path)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	var hud: Control = ui.get_node("Hud")

	_check(title.visible, "title menu opens with existing save")
	_check(title.get_save_status() == &"READY", "existing save reports READY on %s" % OS.get_name())
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame

	_check(hud.visible, "continue shows gameplay HUD")
	_check(flow.session.clock.get_day() == 2 and flow.session.clock.get_hour() == 8, "continue restores day 2 at 08:00")
	_check(hud.get_day() == 2 and hud.get_balance() == 120, "continue restores HUD day 2 and 120 balance")
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "continue preserves intro contract delivery")
	for bar_id: StringName in VitalsState.BAR_IDS:
		var value: float = hud.get_bar_value(bar_id)
		_check(value >= 0.0 and value <= 1.0, "continue restores valid HUD bar %s=%.3f" % [bar_id, value])
	app.free()


func _open_game(save_path: String) -> AppRoot:
	var app: AppRoot = MAIN.instantiate()
	app.save_path = save_path
	root.add_child(app)
	return app


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


func _get_user_arg(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""


func _cleanup_save(save_path: String) -> void:
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		var abs_path := ProjectSettings.globalize_path(save_path + suffix)
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)


## Middle of the zone the laptop shows now. The zone moves after every hit
## (19_state_modifiers.md, section 4), so a fixed position stops hitting.
func _zone_middle(computer: Control) -> float:
	var zone: Vector2 = computer.get_zone()
	return (zone.x + zone.y) * 0.5


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_export_smoke_offline: %s" % message)
