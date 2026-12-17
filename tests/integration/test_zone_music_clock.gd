extends SceneTree
## Wiring test for the zone music (2026-12-16): the real session hands its GameClock to the
## AudioDirector, so home and street switch between day (6:00-17:59) and night music, also
## after Dormir, which moves the clock without hour_changed.
## Run: godot --headless --path . -s res://tests/integration/test_zone_music_clock.gd

const MAIN := preload("res://game/app/app_root.tscn")
const AudioCatalog := preload("res://game/presentation/audio/scripts/audio_catalog.gd")

var _failures: int = 0
var _save_path: String = "user://zone_music_clock_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var audio: Node = flow.get("_audio")
	var clock: Object = flow.session.clock
	_check(audio.get("_clock") == clock, "the session hands its clock to the audio director")
	_check(flow.get("_title").visible and audio.get_place() == &"home", "the title has the home's sound")
	_check(audio.get_active_layers().has(&"amb_home") and audio.get_loop_player(&"amb_home").playing,
		"the home ambience plays on the title")
	for ambience: StringName in [&"amb_home", &"amb_street"]:
		_check(AudioCatalog.LOOPS[ambience]["gain_db"] >= -18.0, "%s is loud enough to be heard with its music" % ambience)
	var hour: int = clock.get_hour()
	var expected: StringName = &"mus_home_night" if audio.is_night_hour(hour) else &"mus_home_day"
	_check(audio.get_current_music() == expected, "home plays the music of the clock's hour (%d:00 -> %s, got %s)" % [hour, expected, audio.get_current_music()])
	for player: Node in app.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
	app.queue_free()
	await process_frame
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures == 0:
		print("PASS test_zone_music_clock")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_zone_music_clock: %s" % message)
