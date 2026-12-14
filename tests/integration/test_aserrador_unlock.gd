extends SceneTree
## T-543 (ASE-001, OQ-21, CON-015): El Aserrador and scope changes unlock only
## when the S04 cinematic ends, never from sleeping alone or from a v1.0.0 save
## whose aserrador_rules flag was already set without S04 in RunMilestones.
## Run: godot --headless --path . -s res://tests/integration/test_aserrador_unlock.gd

const MAIN := preload("res://game/app/main.tscn")
const V1_0_FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"
const RunMilestones := preload("res://game/app/session/run_milestones.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_sleep_without_s04_and_unlock_after_s04()
	await _test_v1_0_save_with_rules_flag_still_gates_on_milestones()
	if _failures == 0:
		print("PASS test_aserrador_unlock")
	quit(0 if _failures == 0 else 1)


func _test_sleep_without_s04_and_unlock_after_s04() -> void:
	var save_path := "user://aserrador_unlock_new_%d.save" % OS.get_process_id()
	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	app.physical_displays = false
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})

	# Active non-intro contract at 50% progress with a generous deadline and 100% roll chance.
	var contract_id := _add_mid_progress_contract(flow, &"scope_gate_test_contract", 10)
	flow.scope_changes._roll = func(_chance: float) -> bool: return true

	# Sleep through days 1 -> 4 without S04: El Aserrador and scope changes stay locked.
	for _sleep_i: int in 3:
		flow.session.clock.sleep()
		await process_frame
	_check(not flow._milestones.is_aserrador_unlocked(),
		"sleeping through day 4 without S04 keeps RunMilestones.is_aserrador_unlocked false")
	_check(not flow.aserrador_rules.is_aserrador_unlocked(),
		"sleeping without S04 does not unlock AserradorRules")
	_check(flow.scope_changes.get_pending_requests().is_empty(),
		"sleeping without S04 rolls no scope change requests")

	# Play and finish the S04 cinematic: El Aserrador unlocks and the next day rolls scope changes.
	flow._play_story(RunMilestones.SCENE_ASERRADOR, flow.ASERRADOR_SCRIPT,
		"AserradorCinematic", PackedStringArray(), flow.ASERRADOR)
	await process_frame
	var story: Control = ui.get_node_or_null("AserradorCinematic")
	_check(story != null and story.is_playing(), "S04 cinematic starts")
	if story != null:
		story.cinematic_finished.emit(&"aserrador_story")
		await process_frame
	_check(flow._milestones.is_aserrador_unlocked(),
		"completing S04 sets RunMilestones.is_aserrador_unlocked")
	_check(flow.aserrador_rules.is_aserrador_unlocked(),
		"completing S04 unlocks AserradorRules")

	flow.session.clock.sleep()
	await process_frame
	var pending: Array = flow.scope_changes.get_pending_requests()
	_check(pending.size() == 1 and pending[0].get_contract_id() == contract_id,
		"after S04 finishes, the next day rolls scope changes for eligible active contracts")

	app.free()
	_cleanup_save(save_path)


func _test_v1_0_save_with_rules_flag_still_gates_on_milestones() -> void:
	var save_path := "user://aserrador_unlock_v1_%d.save" % OS.get_process_id()
	if DirAccess.copy_absolute(V1_0_FIXTURE, save_path) != OK:
		_check(false, "copied v1.0.0 fixture save")
		return
	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	app.physical_displays = false
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	var flow := app.get_node("SessionFlow")
	flow.events.from_save({"last_day": 999, "active": []})

	_check(flow.aserrador_rules.is_aserrador_unlocked(),
		"v1.0.0 fixture loads with legacy aserrador_rules unlocked flag set")
	_check(not flow._milestones.is_aserrador_unlocked(),
		"v1.0.0 fixture does not have S04 recorded in RunMilestones")

	var contract_id := _add_mid_progress_contract(flow, &"v1_scope_gate_contract", 10)
	flow.scope_changes._roll = func(_chance: float) -> bool: return true

	# Even with the legacy rules flag set, sleeping without S04 rolls no scope changes.
	flow.session.clock.sleep()
	await process_frame
	_check(flow.scope_changes.get_pending_requests().is_empty(),
		"v1.0.0 save with legacy aserrador_rules flag still gates scope changes on S04 milestone")

	# Once S04 finishes, scope changes unlock and roll on the following day.
	flow._play_story(RunMilestones.SCENE_ASERRADOR, flow.ASERRADOR_SCRIPT,
		"AserradorCinematic", PackedStringArray(), flow.ASERRADOR)
	await process_frame
	var story: Control = app.presentation_mount.get_node_or_null("AserradorCinematic")
	if story != null:
		story.cinematic_finished.emit(&"aserrador_story")
		await process_frame
	flow.session.clock.sleep()
	await process_frame
	var pending: Array = flow.scope_changes.get_pending_requests()
	var matched := pending.filter(func(r: ScopeChanges.ScopeChangeRequest) -> bool:
		return r.get_contract_id() == contract_id
	)
	_check(matched.size() == 1,
		"v1.0.0 save rolls scope changes once S04 is completed")

	app.free()
	_cleanup_save(save_path)


func _add_mid_progress_contract(flow: Node, _label: StringName, deadline_days: int) -> StringName:
	var day: int = flow.session.clock.get_day()
	var client_id: StringName = flow._offers.get_clients()[0]["id"]
	var offer: Dictionary = flow._offers.make_client_offer(client_id, day, 7)
	offer["deadline_days"] = deadline_days
	var id: StringName = offer["id"]
	var added: bool = flow.contracts.add_offer(offer)
	_check(added, "registered active test contract %s" % id)
	_check(flow.contracts.accept(id, day), "accepted active test contract %s" % id)
	var half_work: float = flow.contracts.get_work_required(id) * 0.5
	flow.contracts.add_work(id, half_work)
	return id


func _cleanup_save(path: String) -> void:
	for suffix: String in ["", SaveService.BACKUP_SUFFIX, SaveService.CORRUPT_SUFFIX, ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_aserrador_unlock: %s" % message)
