extends SceneTree
## Autosave reliability through the real session (T-132): the sleep save finishes
## before the session closes, and a failed autosave or a missed client visit is
## announced to the player.
## Run: godot --headless --path . -s res://tests/integration/test_autosave_reliability.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const RunMilestones := preload("res://game/app/session/run_milestones.gd")
const GameSessionScript := preload("res://game/app/session/game_session.gd")

var _failures := 0
var _save_path := "user://autosave_reliability_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_flush_saves_the_pending_sleep()
	await _closing_after_sleep_keeps_the_new_day()
	await _failed_autosave_is_announced()
	await _missed_visit_is_announced_after_the_sleep_fade()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_autosave_reliability")
	quit(1 if _failures > 0 else 0)


func _flush_saves_the_pending_sleep() -> void:
	var path := "user://autosave_reliability_session_%d.save" % OS.get_process_id()
	var session: GameSession = GameSessionScript.new()
	session.save_service.save_path = path
	session.clock.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(session)
	_check(session.flush_autosave() == OK and not FileAccess.file_exists(path), "with no sleep there is nothing to flush")
	session.clock.sleep()
	_check(not FileAccess.file_exists(path), "the autosave is still deferred right after sleep")
	_check(session.flush_autosave() == OK and FileAccess.file_exists(path), "flushing writes the sleep save at once")
	var reader: GameSession = GameSessionScript.new()
	reader.save_service.save_path = path
	_check(reader.save_service.load_game() == OK and reader.clock.get_day() == 2, "the file holds the new day")
	reader.free()
	session.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _closing_after_sleep_keeps_the_new_day() -> void:
	var app := await _new_app()
	var flow: Node = app.get_node(^"SessionFlow")
	var saved := [0]
	flow.session.save_service.saved.connect(func() -> void: saved[0] += 1)
	flow.session.clock.sleep()
	flow._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(FileAccess.file_exists(_save_path), "closing the window in the sleep frame still writes the save")
	_check(saved[0] == 1, "one save was written")
	await process_frame
	_check(saved[0] == 1, "the deferred autosave does not write it a second time")
	app.queue_free()
	await process_frame


func _failed_autosave_is_announced() -> void:
	var app := await _new_app()
	var flow: Node = app.get_node(^"SessionFlow")
	# A directory where the temporary file belongs makes the write fail.
	var blocked := "user://autosave_blocked_%d.save" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(blocked + ".tmp")
	flow.session.save_service.save_path = blocked
	flow._fade_running = false
	flow._prompt.text = ""
	_check(flow.session.save_service.save_now() != OK, "an unwritable path fails to save")
	await process_frame
	_check(flow._prompt.text.begins_with("No se pudo guardar"), "the player is told the save failed: '%s'" % flow._prompt.text)
	DirAccess.remove_absolute(blocked + ".tmp")
	app.queue_free()
	await process_frame


func _missed_visit_is_announced_after_the_sleep_fade() -> void:
	var app := await _new_app(true)
	var flow: Node = app.get_node(^"SessionFlow")
	var project := &"autosave_reliability_project"
	flow.contracts.add_offer({
		"id": project, "client_id": &"client_missed", "work_required": 100.0,
		"agreed_price": 1000, "deadline_days": 5, "quality_expected": 80.0,
	})
	flow.contracts.accept(project, 1)
	# The first appointment plays a story scene that would take the view over.
	flow._milestones.mark_scene(RunMilestones.SCENE_ASERRADOR)
	_check(flow.appointments.schedule(project, 1, &"freelancer") == 2, "the appointment is booked for day 2")
	flow.session.clock.sleep()
	var status_when_announced: Array[StringName] = []
	flow._client_visits.visit_missed.connect(func(_id: StringName, _name: String) -> void:
		status_when_announced.append(flow.contracts.get_status(project)))
	flow._begin_sleep()
	_check(flow.session.clock.get_day() == 3, "sleeping on the appointment day starts day 3")
	_check(status_when_announced == [&"active"], "the miss is announced while the contract is still alive: %s" % [status_when_announced])
	_check(flow.contracts.get_status(project) == &"lost", "the missed appointment is then lost")
	_check(flow._fade_running, "the sleep fade is running")
	var shown_under_fade := false
	var frames := 0
	while flow._fade_running and frames < 600:
		shown_under_fade = shown_under_fade or flow._prompt.text.contains("esperar")
		await create_timer(0.05).timeout
		frames += 1
	_check(not flow._fade_running, "the sleep fade ended")
	_check(not shown_under_fade, "the notice is not shown under the sleep fade")
	await process_frame
	await process_frame
	var mine: Array = flow._phone.get_chat_messages().filter(func(entry: Dictionary) -> bool:
		return String(entry["id"]).begins_with("visit_missed:%s" % project))
	_check(mine.size() == 1, "Mensajes keeps a note from the client")
	_check(flow._prompt.text.contains("esperar"), "the prompt names the missed visit once the fade ends: '%s'" % flow._prompt.text)
	app.queue_free()
	await process_frame


func _new_app(with_world := false) -> AppRoot:
	var app := APP.instantiate() as AppRoot
	if with_world:
		app.world_scene = MAP
		app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	return app


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
