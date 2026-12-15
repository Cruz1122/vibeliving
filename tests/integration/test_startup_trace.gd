extends SceneTree
## Boots the model playtest with the startup trace on and asserts the eight
## T-210 sections (scene load, map build, static batching, WasteStation,
## TitleMenu, OptionsMenu, avatar dressing, first frame) each appear once.
## Run: godot --headless --path . -s res://tests/integration/test_startup_trace.gd

const StartupTrace := preload("res://game/core/startup_trace.gd")
const PLAYTEST := preload("res://game/app/model_playtest.tscn")

const SECTIONS: Array[String] = [
	"scene_load",
	"map_build",
	"static_batching",
	"waste_station",
	"title_menu",
	"options_menu",
	"avatar_dressing",
	"first_frame",
]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Simulate a launch with the flag, before the session flow boots the trace.
	StartupTrace.reset(PackedStringArray([StartupTrace.FLAG]))
	_check(StartupTrace.enabled, "the startup trace arms when --startup-trace is present")

	var app := PLAYTEST.instantiate() as AppRoot
	root.add_child(app)
	# model_playtest auto-starts (no title menu): the world mounts, the static
	# batch runs deferred, and the trace finishes on the first frame.
	for frame in 120:
		if StartupTrace.has_once("first_frame"):
			break
		await process_frame

	for section: String in SECTIONS:
		_check(StartupTrace.has_once(section), "the trace records '%s' exactly once" % section)

	# Absence of the flag keeps the trace off: no timings are recorded or printed.
	StartupTrace.reset(PackedStringArray(), true)
	_check(not StartupTrace.enabled, "without --startup-trace the trace stays off")
	_check(StartupTrace.mark() < 0, "without the flag mark() records nothing")
	var before := StartupTrace.sections().size()
	StartupTrace.section("never", Time.get_ticks_usec())
	_check(StartupTrace.sections().size() == before, "without the flag section() records nothing")

	# A second session start (Continue after the title) finishes the trace again:
	# the table prints once, so the second finish() changes nothing.
	StartupTrace.reset(PackedStringArray([StartupTrace.FLAG]), true)
	StartupTrace.section("one", StartupTrace.mark())
	StartupTrace.finish()
	var finished := StartupTrace.sections().size()
	StartupTrace.finish()
	StartupTrace.section("late", StartupTrace.mark())
	_check(StartupTrace.sections().size() == finished and StartupTrace.has_once("first_frame"),
		"finish() is idempotent: a second call adds no first_frame and prints no second table")

	app.free()
	await process_frame
	if _failures == 0:
		print("PASS test_startup_trace")
	else:
		printerr("FAIL test_startup_trace: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
