extends SceneTree
## A played session quits without leaking objects or resources (T-148: P01-004).
## The leak report prints after a process exits, so this test boots the model
## playtest in a child Godot process with --verbose and reads its exit report.
## The headless dummy audio driver can keep audio streams alive at exit; those
## lines are the one accepted leak.
## Run: godot --headless --path . -s res://tests/integration/test_exit_leaks.gd

const SCENE := "res://game/app/model_playtest.tscn"
const QUIT_AFTER_FRAMES := "300"
const AUDIO_EXTENSIONS: PackedStringArray = ["ogg", "wav", "mp3"]

var _failures := 0


func _initialize() -> void:
	var output: Array = []
	var arguments := PackedStringArray([
		"--headless", "--verbose", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", QUIT_AFTER_FRAMES, SCENE,
	])
	var code := OS.execute(OS.get_executable_path(), arguments, output, true)
	_check(code == 0, "the playtest exits cleanly (exit code %d)" % code)
	var report := "\n".join(output)
	_check(report.contains("Godot Engine"), "the child process ran Godot")
	for line: String in report.split("\n"):
		var text := line.strip_edges()
		if text.begins_with("Leaked instance:") or text.contains("ObjectDB instances were leaked"):
			_check(false, "no object leaks at exit: %s" % text)
		elif text.begins_with("Resource still in use:") and not _is_audio(text):
			_check(false, "no resource stays in use at exit: %s" % text)
		elif text.contains("Texture with GL ID") and text.contains("leaked"):
			_check(false, "no texture leaks at exit: %s" % text)
	if _failures == 0:
		print("PASS test_exit_leaks")
	quit(0 if _failures == 0 else 1)


func _is_audio(line: String) -> bool:
	var path := line.trim_prefix("Resource still in use:").strip_edges().get_slice(" ", 0)
	return path.get_extension().to_lower() in AUDIO_EXTENSIONS or line.contains("AudioStream")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
