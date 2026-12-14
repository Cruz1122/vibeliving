extends SceneTree
## BAL-D7 (T-409): a Crews notification adds crews_banner_stress_delta exactly once,
## also while Crews is the open app; a muted phone adds nothing.
## Run: godot --headless --path . -s res://game/app/session/tests/test_crews_stress.gd

const APP := preload("res://game/app/app_root.tscn")
const EVENTS_CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

var _failures := 0
var _serial := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.save_path = "user://crews_stress_%d.save" % OS.get_process_id()
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.events.from_save({"last_day": 999, "active": []})
	var phone: Control = flow._phone
	var step: float = EVENTS_CONFIG.crews_banner_stress_delta / 100.0

	_check(is_equal_approx(_stress_after(flow, true), step), "one staff notification adds the Crews delta once")
	phone.open_app(&"crews")
	_check(is_equal_approx(_stress_after(flow, true), step), "with Crews open it still adds the delta once")
	_check(is_zero_approx(_stress_after(flow, false)), "a routine (quiet) staff update adds no stress")
	_check(is_equal_approx(_stress_after(flow, true, 50), step), "a batch of 50 follow-ups notifies and charges once")
	_check(_unread_probes(phone) >= 50, "the whole batch still arrives unread")
	phone.set_muted(true)
	_check(is_zero_approx(_stress_after(flow, true)), "a muted phone adds no notification stress")

	app.free()
	if _failures == 0:
		print("PASS test_crews_stress")
	quit(0 if _failures == 0 else 1)


## Stress change from [param count] new staff messages, shown as one batch, that do or
## do not [param notify].
func _stress_after(flow: Node, notify: bool, count := 1) -> float:
	var vitals = flow.app.get_player_vitals()
	vitals.set_bar_value(&"stress", 0.2)
	var before: float = vitals.get_bar_value(&"stress")
	var messages: Array[Dictionary] = []
	for _index in count:
		_serial += 1
		messages.append({"id": StringName("stress_probe_%d" % _serial), "sender": "Equipo",
			"author": "Ana", "body": "Avance", "unread": true, "notify": notify, "seq": _serial})
	flow._show_staff_messages(messages)
	return vitals.get_bar_value(&"stress") - before


func _unread_probes(phone: Control) -> int:
	return phone.get_crews_messages().filter(func(message: Dictionary) -> bool:
		return String(message["id"]).begins_with("stress_probe_") and message["unread"]).size()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
