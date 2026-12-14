extends SceneTree
## T-310 / T-311 session wiring: the saved «Mostrar valores de barras» option reaches the HUD
## (at boot and when it changes), the inventory and the item wheel hold the bar labels, and a
## loaded game puts a running event back as a chip with no notice (A12-010).
##
##   godot --headless --path . -s res://tests/integration/test_hud_bar_labels_wiring.gd

const MAIN := preload("res://game/app/main.tscn")
const FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"
const ROWS: Array[String] = ["DopamineRow", "RuminationRow", "SleepRow", "StressRow"]
const EVENT_ID := &"connectivity"

var _failures := 0
var _stamp := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_path := "user://hud_labels_%s.save" % _stamp
	var prefs_path := "user://hud_labels_%s.cfg" % _stamp
	if DirAccess.copy_absolute(FIXTURE, save_path) != OK:
		printerr("FAIL test_hud_bar_labels_wiring: cannot copy the v1.0.0 fixture")
		quit(1)
		return
	# The option is on in the saved preferences before the game boots.
	var seeded := PlayerPreferences.new(prefs_path)
	seeded.write(&"bar_values", true)
	var app := _boot(save_path, prefs_path)
	var flow: Node = app.get_node("SessionFlow")
	var hud: Control = app.presentation_mount.get_node("Hud")
	await process_frame
	_check(hud.get_bar_labels_mode() == hud.BarLabelsMode.ALWAYS, "the saved option puts the HUD in always-on mode when the preferences are applied")
	_check(_all_labels(hud, true), "with the option on every bar shows its name and percentage")
	_check(flow._title.get_node("OptionsMenu").is_bar_values(), "the options screen shows the saved value")

	# Changing it from the menus saves it and applies it at once.
	flow._title.bar_values_change_requested.emit(false)
	_check(hud.get_bar_labels_mode() == hud.BarLabelsMode.ON_CHANGE and PlayerPreferences.new(prefs_path).read(&"bar_values") == false, "turning the option off saves it and returns the HUD to on-change")
	flow._pause.bar_values_change_requested.emit(true)
	_check(hud.get_bar_labels_mode() == hud.BarLabelsMode.ALWAYS and PlayerPreferences.new(prefs_path).read(&"bar_values") == true, "turning it on from the pause menu saves it and shows the labels")
	flow._pause.bar_values_change_requested.emit(false)

	# With the option off, the inventory and the item wheel hold the labels.
	hud.style = hud.style.duplicate()
	hud.style.bar_labels_seconds = 0.05
	for row_name: String in ROWS:
		hud.get_node("Margin/Rows/" + row_name).flash_labels(0.05)
	await create_timer(0.3).timeout
	_check(_all_labels(hud, false), "with the option off and no recent change the labels are hidden")
	flow._configure_inventory()
	flow._set_view(flow.View.INVENTORY)
	_check(_all_labels(hud, true), "opening the inventory holds the labels")
	flow._set_view(flow.View.WORLD)
	_check(_all_labels(hud, false), "closing the inventory releases them")
	flow._wheel_slot = &"vaper"
	flow._sync_bar_labels_hold()
	_check(_all_labels(hud, true), "the open item wheel holds the labels")
	flow._wheel_slot = &""
	flow._sync_bar_labels_hold()
	_check(_all_labels(hud, false), "closing the item wheel releases them")

	# A running event is saved, then comes back as a chip only after a load.
	_check(flow.events.trigger_event(EVENT_ID), "the event starts")
	await process_frame
	_check(hud.is_event_notice_visible(), "a live start shows its notice")
	_check(flow.session.save_service.save_now() == OK, "the run saves with the event running")
	_stop_audio(app)
	app.free()

	app = _boot(save_path, prefs_path)
	flow = app.get_node("SessionFlow")
	hud = app.presentation_mount.get_node("Hud")
	await process_frame
	await process_frame
	_check(flow.events.get_active_events() == [EVENT_ID], "the event is still running after the load")
	_check(hud.get_active_events() == [EVENT_ID] and hud.get_event_chip_texts().size() == 1, "the load puts the event back as a chip")
	_check(not hud.is_event_notice_visible(), "and shows no notice for it")
	_stop_audio(app)
	await process_frame
	await create_timer(0.1).timeout
	app.free()
	for path: String in [save_path, save_path + ".bak", save_path + ".tmp", prefs_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if _failures == 0:
		print("PASS test_hud_bar_labels_wiring")
	quit(1 if _failures > 0 else 0)


func _boot(save_path: String, prefs_path: String) -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = save_path
	root.add_child(app)
	# The options live in a per-test file, never in the player's settings. _apply_preferences
	# is what the session runs at boot (and after every change).
	var flow: Node = app.get_node("SessionFlow")
	flow._preferences = PlayerPreferences.new(prefs_path)
	flow._apply_preferences()
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	return app


func _all_labels(hud: Control, shown: bool) -> bool:
	for row_name: String in ROWS:
		if hud.get_node("Margin/Rows/" + row_name).are_labels_shown() != shown:
			return false
	return true


func _stop_audio(app: AppRoot) -> void:
	for player: Node in app.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
	for player: Node in app.find_children("*", "AudioStreamPlayer3D", true, false):
		(player as AudioStreamPlayer3D).stop()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_hud_bar_labels_wiring: %s" % message)
