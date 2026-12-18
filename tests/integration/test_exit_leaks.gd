extends SceneTree
## A played session quits without leaking objects or resources (T-148: P01-004).
## The leak report prints after a process exits, so this test runs child Godot
## processes with --verbose and reads their exit reports: the model playtest, and the
## real boot, which loads the game and quits early.
## The headless dummy audio driver can keep audio streams alive at exit; those
## lines are the one accepted leak.
## Run: godot --headless --path . -s res://tests/integration/test_exit_leaks.gd

## Scene -> frames it runs before it quits.
const SCENES: Dictionary[String, String] = {
	"res://game/app/model_playtest.tscn": "300",
	"res://game/app/boot.tscn": "60",
}
const AUDIO_EXTENSIONS: PackedStringArray = ["ogg", "wav", "mp3"]

var _failures := 0


func _initialize() -> void:
	# Both at once: each one spends seconds loading the game.
	var runs: Dictionary[String, Thread] = {}
	for scene: String in SCENES:
		runs[scene] = Thread.new()
		runs[scene].start(_run_scene.bind(scene, SCENES[scene]))
	for scene: String in runs:
		var result: Array = runs[scene].wait_to_finish()
		_check_report(scene, result[0], result[1])
	if _failures == 0:
		print("PASS test_exit_leaks")
	quit(0 if _failures == 0 else 1)


## [exit code, everything the process printed].
func _run_scene(scene: String, frames: String) -> Array:
	var output: Array = []
	var arguments := PackedStringArray([
		"--headless", "--verbose", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", frames, scene,
	])
	var code := OS.execute(OS.get_executable_path(), arguments, output, true)
	return [code, "\n".join(output)]


func _check_report(scene: String, code: int, report: String) -> void:
	_check(code == 0, "%s exits cleanly (exit code %d)" % [scene, code])
	_check(report.contains("Godot Engine"), "%s: the child process ran Godot" % scene)
	_check(not report.contains("Bug in ResourceLoader"), "%s: no dependency is lost while loading" % scene)
	# The dummy driver's audio is the accepted leak here too, when nothing else is left.
	var only_audio := report.contains("Leaked instance: AudioStream") \
		and report.count("Leaked instance:") == report.count("Leaked instance: AudioStream")
	for line: String in report.split("\n"):
		var text := line.strip_edges()
		if text.begins_with("Leaked instance:") or text.contains("ObjectDB instances were leaked"):
			_check(only_audio, "%s: no object leaks at exit: %s" % [scene, text])
		elif text.begins_with("Resource still in use:") and not _is_audio(text):
			_check(false, "%s: no resource stays in use at exit: %s" % [scene, text])
		elif text.contains("Texture with GL ID") and text.contains("leaked"):
			_check(false, "%s: no texture leaks at exit: %s" % [scene, text])


func _is_audio(line: String) -> bool:
	var path := line.trim_prefix("Resource still in use:").strip_edges().get_slice(" ", 0)
	return path.get_extension().to_lower() in AUDIO_EXTENSIONS or line.contains("AudioStream")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
