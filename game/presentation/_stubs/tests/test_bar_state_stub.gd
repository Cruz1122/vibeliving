extends SceneTree
## Headless test for the bar state stub.
## Run: godot --headless --path . -s res://game/presentation/_stubs/tests/test_bar_state_stub.gd

const StubScene: PackedScene = preload("res://game/presentation/_stubs/bar_state_stub.tscn")

var _failures: int = 0
var _events: Array = []


func _initialize() -> void:
	var stub: Node = StubScene.instantiate()
	root.add_child(stub)
	stub.bar_changed.connect(func(bar_id: StringName, value: float) -> void: _events.append([bar_id, value]))

	for bar_id in [&"dopamine", &"sleep", &"stress", &"rumination"]:
		_check(is_equal_approx(stub.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)

	_check(stub.simulate_bar_value(&"stress", 0.4), "known id accepted")
	_check(is_equal_approx(stub.get_bar_value(&"stress"), 0.4), "value stored")
	_check(_events == [[&"stress", 0.4]], "bar_changed emitted once with new value")

	stub.simulate_bar_value(&"stress", 1.7)
	_check(is_equal_approx(stub.get_bar_value(&"stress"), 1.0), "value above range clamped to 1.0")
	stub.simulate_bar_value(&"sleep", -3.0)
	_check(is_equal_approx(stub.get_bar_value(&"sleep"), 0.0), "value below range clamped to 0.0")
	_check(_events.size() == 2, "no signal when the clamped value does not change")

	_check(not stub.simulate_bar_value(&"hunger", 0.5), "unknown id rejected")

	stub.free()
	if _failures == 0:
		print("PASS test_bar_state_stub")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
