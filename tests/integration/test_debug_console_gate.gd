extends SceneTree
## T-600 (A05-010, A26-001): release exports must not mount the debug console
## nor register the cheat commands. The gate predicate is injected so the test
## covers both outcomes from a debug build.

const MAIN := preload("res://game/app/app_root.tscn")
const SessionFlow := preload("res://game/app/session/session_flow.gd")

var _failures := 0
var _save_path := "user://debug_console_gate_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(SessionFlow.default_debug_tools_enabled() == (OS.is_debug_build() or OS.has_feature("vibeliving_debug")), "default predicate is debug build or the vibeliving_debug feature")
	await _check_gate(false)
	await _check_gate(true)
	SessionFlow.debug_tools_gate = Callable()
	DirAccess.remove_absolute(_save_path)
	if _failures > 0:
		push_error("test_debug_console_gate: %d failure(s)" % _failures)
		quit(1)
		return
	print("test_debug_console_gate: OK")
	quit(0)


func _check_gate(enabled: bool) -> void:
	SessionFlow.debug_tools_gate = func() -> bool: return enabled
	var app := MAIN.instantiate()
	app.save_path = _save_path
	root.add_child(app)
	await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var label := "gate %s" % enabled
	_check((flow.get_debug_console() != null) == enabled, "%s: get_debug_console() is %s" % [label, "mounted" if enabled else "null"])
	var consoles := flow.get_children().filter(func(child: Node) -> bool: return child is DebugConsole)
	_check(consoles.size() == (1 if enabled else 0), "%s: DebugConsole children == %d" % [label, 1 if enabled else 0])
	# Input must keep working without a console (null-safe call sites).
	var bar_key := InputEventKey.new()
	bar_key.pressed = true
	bar_key.unicode = ord("|")
	bar_key.keycode = KEY_BAR
	root.push_input(bar_key)
	await process_frame
	app.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
