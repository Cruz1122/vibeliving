extends SceneTree
## Session accessibility wiring (T-312, A31-001, A31-002, A12-007, A14-006, A31-013):
## reduce motion reaches the HUD, spoken lines reach a SubtitleBar that scales with the HUD
## scale, wellbeing modifiers mark HUD bars as debuffed, the audio channels come from
## the options menu, and old saves keep loading with the new defaults.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_accessibility_wiring.gd

const SESSION_FLOW_PATH := "res://game/app/session/session_flow.gd"
const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const AudioScene: PackedScene = preload("res://game/presentation/audio/audio_director.tscn")
const SubtitleScene: PackedScene = preload("res://game/presentation/audio/subtitle_bar.tscn")
const OptionsMenuScript: GDScript = preload("res://game/presentation/menus/scripts/options_menu.gd")
const Hallucinations := preload("res://game/presentation/hud/psychosis_hallucinations.gd")
const SETTINGS_PATH := "user://test_accessibility_wiring.cfg"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_session_source()
	_test_channels()
	await _test_subtitles_follow_the_director()
	await _test_debuffs_follow_the_wellbeing_cycle()
	await _test_psychosis_follows_the_rule()
	_test_v1_0_save_loads_with_defaults()
	if _failures == 0:
		print("PASS test_accessibility_wiring")
	else:
		printerr("FAIL test_accessibility_wiring: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_session_source() -> void:
	var source := FileAccess.get_file_as_string(SESSION_FLOW_PATH)
	_check(source.contains("hud.set_reduce_motion(reduced)"), "_apply_preferences pushes reduce motion to the HUD")
	_check(source.contains("_audio.subtitle_requested.connect(_subtitle_bar.show_line)"), "the session connects spoken lines to the SubtitleBar")
	_check(source.contains("hud.set_bar_debuff(bar_id, active, 1.0)") and source.contains("_wellbeing.get_debuffed_bars()"),
		"the session forwards wellbeing debuffs to the HUD")
	_check(source.contains("for channel: StringName in OPTIONS_MENU.CHANNELS"), "_apply_preferences iterates the menu channels")
	_check(source.contains("&\"master\", &\"music\", &\"ambience\", &\"sfx\", &\"crews\""), "the slider save path applies the ambience channel")
	_check(not source.contains("0.6, 1.25"), "no 0.6 HUD scale floor is left in the session")
	_check(source.contains("_subtitle_bar.visible = not hidden"), "subtitles hide on the title and under the pause")


func _test_channels() -> void:
	var channels: Array = OptionsMenuScript.CHANNELS
	_check(channels.has(&"ambience") and OptionsMenuScript.CHANNEL_LABELS[&"ambience"] == "Ambiente", "the options menu offers the Ambiente channel")
	for channel: StringName in channels:
		_check(PlayerPreferences.DEFAULTS.has(channel), "%s has a stored default" % channel)
	_check(is_equal_approx(PlayerPreferences.DEFAULTS[&"ambience"], 0.8), "Ambiente defaults to 0.8")


func _test_subtitles_follow_the_director() -> void:
	var director: Node = AudioScene.instantiate()
	root.add_child(director)
	var bar: Control = SubtitleScene.instantiate()
	root.add_child(bar)
	await process_frame
	director.subtitle_requested.connect(bar.show_line)
	director.set_subtitles_enabled(true)
	director.speak("Equipo", "Hola, jefe", true)
	_check(bar.is_showing() and bar.get_line_text() == "Hola, jefe" and bar.get_speaker_text() == "Equipo", "a spoken line shows in the bar")
	director.set_subtitles_enabled(false)
	_check(not bar.is_showing(), "turning subtitles off clears the bar")
	director.speak("Equipo", "Otra", true)
	_check(not bar.is_showing(), "no subtitle while the option is off")
	bar.set_ui_scale(1.25)
	_check(bar.get_text_font_size() == roundi(bar.font_size * 1.25), "the subtitle text follows the HUD scale")
	bar.set_ui_scale(0.8)
	_check(bar.get_text_font_size() >= 24, "a small HUD scale never shrinks subtitles under 24 px (%d)" % bar.get_text_font_size())
	director.free()
	bar.free()


func _test_debuffs_follow_the_wellbeing_cycle() -> void:
	var vitals := VitalsState.new()
	var cycle := WellbeingCycle.new(vitals)
	cycle.begin_new_game()
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	_check(cycle.get_debuffed_bars().is_empty(), "a fresh player has no debuffed bar")
	vitals.set_bar_value(&"stress", 0.8)
	for bar_id: StringName in VitalsState.BAR_IDS:
		hud.set_bar_debuff(bar_id, cycle.get_debuffed_bars().has(bar_id), 1.0)
	_check(hud.is_bar_debuffed(&"stress") and not hud.is_bar_debuffed(&"sleep"), "stress at 80 % marks only the stress bar")
	vitals.set_bar_value(&"stress", 0.2)
	for bar_id: StringName in VitalsState.BAR_IDS:
		hud.set_bar_debuff(bar_id, cycle.get_debuffed_bars().has(bar_id), 1.0)
	_check(not hud.is_bar_debuffed(&"stress"), "the mark clears when stress falls")
	hud.free()


## T-527 (A24-018): the psychosis visuals (HUD eyelids, figures at the edge of the view) come
## from WellbeingCycle.psychosis_started / psychosis_ended, which need sleep AND stress at 90 %;
## extreme sleep alone does not start them.
func _test_psychosis_follows_the_rule() -> void:
	var source := FileAccess.get_file_as_string(SESSION_FLOW_PATH)
	_check(source.contains("_wellbeing.psychosis_started.connect(_sync_psychosis)") and source.contains("_wellbeing.psychosis_ended.connect(_sync_psychosis)"),
		"the session drives the psychosis visuals from the WellbeingCycle signals")
	var vitals := VitalsState.new()
	var cycle := WellbeingCycle.new(vitals)
	cycle.begin_new_game()
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	var ghosts: Node = Hallucinations.new()
	root.add_child(ghosts)
	await process_frame
	var sync := func() -> void:
		hud.set_psychosis_active(cycle.is_psychotic())
		ghosts.set_active(cycle.is_psychotic())
	cycle.psychosis_started.connect(sync)
	cycle.psychosis_ended.connect(sync)
	vitals.set_bar_value(&"sleep", 0.95)
	_check(not hud.is_psychosis_active() and not ghosts.is_active(), "sleep at 95 % with low stress is not psychosis")
	vitals.set_bar_value(&"stress", 0.95)
	_check(hud.is_psychosis_active() and ghosts.is_active(), "sleep and stress at 95 % start the visuals")
	vitals.set_bar_value(&"stress", 0.3)
	_check(not hud.is_psychosis_active() and not ghosts.is_active(), "they stop when stress falls")
	hud.free()
	ghosts.free()


## A v1.0.0 settings file has no ambience key and may hold the old 0.6 HUD scale floor.
func _test_v1_0_save_loads_with_defaults() -> void:
	var config := ConfigFile.new()
	config.set_value("options", "master", 0.5)
	config.set_value("options", "ui_scale", 0.6)
	config.save(SETTINGS_PATH)
	var preferences := PlayerPreferences.new(SETTINGS_PATH)
	_check(is_equal_approx(preferences.read(&"master"), 0.5), "a saved volume is kept")
	_check(is_equal_approx(preferences.read(&"ambience"), 0.8), "a save without Ambiente reads the 0.8 default")
	_check(is_equal_approx(preferences.read(&"ui_scale"), 0.8), "an old 0.6 HUD scale is lifted to the new floor")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  FAIL: %s" % label)
