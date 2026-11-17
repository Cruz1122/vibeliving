extends SceneTree
## Headless test for the HUD against docs/contracts/presentation_hud.md.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")

var _failures: int = 0


func _initialize() -> void:
	await _test_values_and_errors()
	await _test_animation()
	await _test_value_before_ready()
	await _test_playground()
	if _failures == 0:
		print("PASS test_hud")
	quit(1 if _failures > 0 else 0)


func _test_values_and_errors() -> void:
	var hud: Control = HudScene.instantiate()
	hud.transition_duration = 0.0
	root.add_child(hud)
	await process_frame

	for bar_id in [&"dopamine", &"sleep", &"stress", &"rumination"]:
		_check(is_equal_approx(hud.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)
	_check(not hud.is_stress_tint_active(), "no tint at start")
	_check(not hud.get_node("TintOverlay").visible, "tint overlay hidden at start")

	hud.set_bar_value(&"dopamine", 0.42)
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 0.42), "dopamine stored")
	_check(_percent(hud, "DopamineRow") == "42%", "dopamine label reads 42%")

	hud.set_bar_value(&"sleep", 1.7)
	_check(_percent(hud, "SleepRow") == "100%", "above range clamped to 100%")
	hud.set_bar_value(&"sleep", -3.0)
	_check(_percent(hud, "SleepRow") == "0%", "below range clamped to 0%")

	hud.set_bar_value(&"rumination", 0.5)
	hud.set_bar_value(&"rumination", NAN)
	_check(is_equal_approx(hud.get_bar_value(&"rumination"), 0.5), "NaN ignored, previous value kept")
	hud.set_bar_value(&"hunger", 0.9)
	_check(is_equal_approx(hud.get_bar_value(&"hunger"), 0.0), "unknown id ignored")

	hud.set_bar_value(&"stress", 1.0)
	_check(hud.is_stress_tint_active(), "tint active at stress 100%")
	_check(hud.get_node("TintOverlay").visible, "tint overlay visible at stress 100%")
	_check(_bar(hud, "StressRow").theme_type_variation == &"StressCriticalBar", "stress bar turns critical")
	hud.set_bar_value(&"stress", 0.99)
	_check(not hud.get_node("TintOverlay").visible, "tint removed below 100%")
	_check(_bar(hud, "StressRow").theme_type_variation == &"StressBar", "stress bar back to normal")
	hud.free()


func _test_animation() -> void:
	var hud: Control = HudScene.instantiate()
	hud.transition_duration = 0.2
	root.add_child(hud)
	await process_frame
	hud.set_bar_value(&"dopamine", 0.8)
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 0.8), "target set immediately")
	_check(_bar(hud, "DopamineRow").value < 0.8, "bar animates instead of jumping")
	await create_timer(0.4).timeout
	_check(is_equal_approx(_bar(hud, "DopamineRow").value, 0.8), "bar reaches target after transition")
	_check(_percent(hud, "DopamineRow") == "80%", "label reads 80% after transition")
	hud.free()


func _test_value_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_bar_value(&"stress", 1.0)
	root.add_child(hud)
	await process_frame
	_check(_percent(hud, "StressRow") == "100%", "value set before ready is shown")
	_check(hud.get_node("TintOverlay").visible, "tint applied for value set before ready")
	hud.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 0.75), "playground syncs initial slider value")
	playground.get_node("Controls/List/StressSlider").value = 1.0
	_check(hud.is_stress_tint_active(), "stress slider at max tints the HUD")
	playground.free()


func _percent(hud: Control, row: String) -> String:
	return (hud.get_node("Margin/Panel/Rows/%s/Percent" % row) as Label).text


func _bar(hud: Control, row: String) -> ProgressBar:
	return hud.get_node("Margin/Panel/Rows/%s/Bar" % row) as ProgressBar


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
