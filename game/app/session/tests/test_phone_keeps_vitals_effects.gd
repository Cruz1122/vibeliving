extends SceneTree
## Opening the held phone (physical displays, as main.tscn ships) keeps the
## well-being screen effects on and changes no bar: a tired protagonist stays
## tired while looking at the phone or any app other than ScrollTok. The HUD
## panels (bars, balance, quick access) stay hidden around the held phone.
## Drives the real SessionFlow, HUD and phone.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_phone_keeps_vitals_effects.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const BARS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
const APPS: Array[StringName] = [&"crews", &"chateo", &"linkedout", &"stopify"]
const SETTLE_FRAMES := 8

var _failures: int = 0
var _save_path := "user://phone_vitals_effects_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var hud: Control = ui.get_node("Hud")
	var vitals: VitalsState = app.get_player_vitals()
	vitals.set_bar_value(&"sleep", 0.8)
	vitals.set_bar_value(&"stress", 0.6)
	await _frames(SETTLE_FRAMES)
	var bars := _bars(vitals)
	var hour: int = flow.session.clock.get_hour()
	_check(_effects_shown(hud), "the sleep, stress and dopamine effects show in the world")

	flow._open_phone()
	await _frames(SETTLE_FRAMES)
	_check(flow._view == flow.View.PHONE, "the phone view is open")
	_check(_effects_shown(hud), "the sleep, stress and dopamine effects stay on the phone home")
	_check(hud.get_sleep_effect_strength() > 0.0, "the sleep effect keeps its strength on the phone")
	_check(not hud.get_node("Margin").is_visible_in_tree() and not hud.get_node("BalancePill").is_visible_in_tree()
		and not hud.get_node("QuickAccess").is_visible_in_tree(), "the bars, balance and quick access stay hidden around the held phone")
	_check(_bars(vitals) == bars, "opening the phone changes no bar")
	for app_id: StringName in APPS:
		flow._phone.open_app(app_id)
		await _frames(SETTLE_FRAMES)
		_check(_effects_shown(hud), "the effects stay in %s" % app_id)
		_check(_bars(vitals) == bars, "%s changes no bar" % app_id)

	flow._phone.request_close()
	await _frames(SETTLE_FRAMES)
	_check(flow._view == flow.View.WORLD, "closing the phone returns to the world")
	_check(_effects_shown(hud) and hud.get_node("Margin").is_visible_in_tree()
		and hud.get_node("BalancePill").is_visible_in_tree() and hud.get_node("QuickAccess").is_visible_in_tree(),
		"the effects and the HUD panels show again in the world")
	_check(_bars(vitals) == bars, "closing the phone changes no bar")
	_check(flow.session.clock.get_hour() == hour, "no awake hour ticked during the check, so the bar comparison is about the phone alone")

	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_phone_keeps_vitals_effects: the held phone keeps the well-being effects and every bar")
	quit(0 if _failures == 0 else 1)


func _effects_shown(hud: Control) -> bool:
	return hud.get_node("SleepTint").is_visible_in_tree() and hud.get_node("StressTint").is_visible_in_tree() \
		and hud.get_node("DopamineAura").is_visible_in_tree()


func _bars(vitals: VitalsState) -> Dictionary:
	var values := {}
	for bar_id: StringName in BARS:
		values[bar_id] = vitals.get_bar_value(bar_id)
	return values


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
