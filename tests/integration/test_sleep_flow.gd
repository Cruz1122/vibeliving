extends SceneTree
## Sleeping in the real main scene (T-130): one sleep per fade, active consumables age
## through the night, and the HUD has no dozed_off signal left to ignore (BUG-D6).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_sleep_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const FADE_WAIT_SECONDS := 12.0

var _failures := 0
var _save_path := "user://sleep_flow_integration_%d.save" % OS.get_process_id()
var _stress_penalties := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	for beat: int in range(intro.get_beat_count() + 1):
		intro.skip_beat()
	await process_frame

	await _test_double_bed_use_sleeps_once(flow)
	await _test_sleep_ages_active_consumable(app, flow)
	_test_shower_refusal_names_the_reason(flow)
	_check(not (ui.get_node("Hud") as Control).has_signal(&"dozed_off"), "the HUD has no dozed_off signal")

	app.free()
	await create_timer(0.5).timeout
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_sleep_flow")
	quit(0 if _failures == 0 else 1)


## A01-011: E on the bed while the fade runs must not skip a second day.
func _test_double_bed_use_sleeps_once(flow: Node) -> void:
	var clock: GameClock = flow.session.clock
	var day_before := clock.get_day()
	flow._begin_sleep()
	_check(flow._fade_running, "the first bed use starts the sleep fade")
	flow._begin_sleep()
	_check(clock.get_day() == day_before + 1, "a second bed use during the fade keeps one day, got %d -> %d" % [day_before, clock.get_day()])
	await _wait_for_fade(flow)
	flow._begin_sleep()
	_check(clock.get_day() == day_before + 2, "the bed works again once the fade ended")
	await _wait_for_fade(flow)


## A09-004: sleeping resolves an active Speedmin and its end stress penalty.
func _test_sleep_ages_active_consumable(app: AppRoot, flow: Node) -> void:
	var consumables: ConsumablesInventory = flow.consumables
	_stress_penalties = 0
	consumables.stress_penalty_requested.connect(func(_amount: float) -> void: _stress_penalties += 1)
	consumables.add(&"speedmin", 1)
	_check(consumables.use(&"speedmin"), "Speedmin starts before sleeping")
	_check(consumables.is_effect_active() and is_equal_approx(consumables.get_work_factor(), 1.5), "Speedmin boosts the work")
	flow._begin_sleep()
	_check(not consumables.is_effect_active(), "sleeping ends the active Speedmin")
	_check(is_equal_approx(consumables.get_work_factor(), 1.0), "the work factor is back to 1.0 on waking")
	_check(_stress_penalties == 1, "the Speedmin crash lands during the night, got %d" % _stress_penalties)
	await _wait_for_fade(flow)


func _wait_for_fade(flow: Node) -> void:
	var waited := 0.0
	while flow._fade_running and waited < FADE_WAIT_SECONDS:
		await create_timer(0.25).timeout
		waited += 0.25
	_check(not flow._fade_running, "the sleep fade finishes")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)



## T-400 review: the shower also refuses while a rumination buff runs; that player has not
## showered, so the prompt must not say "Ya te bañaste".
func _test_shower_refusal_names_the_reason(flow: Node) -> void:
	var wellbeing: WellbeingCycle = flow._wellbeing
	wellbeing._shower_buff_used = false
	wellbeing._start_buff()
	flow._on_interaction(&"use_furniture_shower", &"", null)
	_check(flow._prompt.text == flow.SHOWER_REFUSED_BUFF,
		"a running rumination buff explains the refusal, got '%s'" % flow._prompt.text)
	wellbeing._buff_active = false
	wellbeing._shower_buff_used = true
	flow._on_interaction(&"use_furniture_shower", &"", null)
	_check(flow._prompt.text == flow.SHOWER_REFUSED_USED,
		"a used shower asks the player to sleep, got '%s'" % flow._prompt.text)
