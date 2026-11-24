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
	await _test_effects()
	await _test_stress_edge_and_sparkles()
	await _test_liquid_bar()
	await _test_playground()
	if _failures == 0:
		print("PASS test_hud")
	quit(1 if _failures > 0 else 0)


func _test_values_and_errors() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame

	for bar_id in [&"dopamine", &"sleep", &"stress", &"rumination"]:
		_check(is_equal_approx(hud.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)
	_check(not hud.is_stress_tint_active(), "no tint at start")
	_check(not hud.get_node("StressTint").visible, "tint overlay hidden at start")

	hud.set_bar_value(&"dopamine", 0.42)
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 0.42), "dopamine stored")
	_check(_row(hud, "DopamineRow").get_percent_text() == "42%", "dopamine label reads 42%")

	hud.set_bar_value(&"sleep", 1.7)
	_check(_row(hud, "SleepRow").get_percent_text() == "100%", "above range clamped to 100%")
	hud.set_bar_value(&"sleep", -3.0)
	_check(_row(hud, "SleepRow").get_percent_text() == "0%", "below range clamped to 0%")

	hud.set_bar_value(&"rumination", 0.5)
	hud.set_bar_value(&"rumination", NAN)
	_check(is_equal_approx(hud.get_bar_value(&"rumination"), 0.5), "NaN ignored, previous value kept")
	hud.set_bar_value(&"hunger", 0.9)
	_check(is_equal_approx(hud.get_bar_value(&"hunger"), 0.0), "unknown id ignored")

	hud.set_bar_value(&"stress", 1.0)
	_check(hud.is_stress_tint_active(), "tint active at stress 100%")
	_check(hud.get_node("StressTint").visible, "tint overlay visible at stress 100%")
	_check(_row(hud, "StressRow").is_critical(), "stress bar turns critical")
	hud.set_bar_value(&"stress", 0.99)
	_check(not hud.is_stress_tint_active() and is_zero_approx((hud.get_node("StressTint").material as ShaderMaterial).get_shader_parameter(&"full")), "full red cast removed below 100%")
	_check(not _row(hud, "StressRow").is_critical(), "stress bar back to normal")
	hud.free()


func _test_animation() -> void:
	var hud: Control = _make_hud(0.2)
	root.add_child(hud)
	await process_frame
	hud.set_bar_value(&"dopamine", 0.8)
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 0.8), "target set immediately")
	_check(_row(hud, "DopamineRow").get_shown_value() < 0.8, "bar animates instead of jumping")
	await create_timer(0.4).timeout
	_check(is_equal_approx(_row(hud, "DopamineRow").get_shown_value(), 0.8), "bar reaches target after transition")
	_check(_row(hud, "DopamineRow").get_percent_text() == "80%", "label reads 80% after transition")
	hud.free()


func _test_value_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_bar_value(&"stress", 1.0)
	root.add_child(hud)
	await process_frame
	_check(_row(hud, "StressRow").get_percent_text() == "100%", "value set before ready is shown")
	_check(hud.get_node("StressTint").visible, "tint applied for value set before ready")
	hud.free()


func _test_effects() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	await create_timer(0.2).timeout
	_check(is_zero_approx(hud.get_sleep_effect_strength()), "no sleep effect while sleep is low")
	_check(not hud.get_node("SleepTint").visible, "sleep tint hidden while sleep is low")
	_check(is_zero_approx(hud.get_dopamine_effect_strength()), "no dopamine screen effect while dopamine is low")

	hud.set_bar_value(&"sleep", 1.0)
	hud.set_bar_value(&"stress", 1.0)
	hud.set_bar_value(&"dopamine", 0.3)
	await create_timer(0.3).timeout
	var low_rainbow: float = _row(hud, "DopamineRow").get_effect_intensity()
	hud.set_bar_value(&"dopamine", 1.0)
	await create_timer(0.8).timeout
	_check(hud.get_sleep_effect_strength() > 0.9, "sleep 100% fades the dark blue effect in")
	_check(hud.get_node("SleepTint").visible, "sleep tint visible at sleep 100%")
	_check(_row(hud, "StressRow").get_effect_intensity() > 0.9, "stress bar throbs at 100%")
	var min_green: float = 1.0
	for i in 40:
		await process_frame
		min_green = minf(min_green, _row(hud, "StressRow").get_current_fill_color().g)
	_check(min_green < 0.15, "stress bar turns deeper red on each beat")
	_check(_row(hud, "DopamineRow").get_effect_intensity() > low_rainbow, "iridescence grows as dopamine rises")
	_check(hud.get_dopamine_effect_strength() > 0.5, "dopamine 100% fades the lucidity screen effect in")
	_check(hud.get_node("DopamineAura").visible, "dopamine aura visible at dopamine 100%")
	var wave_start: float = hud.get_dopamine_wave_phase()
	await create_timer(0.3).timeout
	_check(hud.get_dopamine_wave_phase() > wave_start, "border waves keep rolling around the screen")

	hud.style.reduce_motion = true
	await process_frame
	await process_frame
	_check(is_zero_approx(_row(hud, "StressRow").get_effect_intensity()), "reduce_motion stops the stress pulse")
	_check(hud.is_stress_tint_active(), "reduce_motion keeps the stress tint")

	hud.set_bar_value(&"sleep", 0.2)
	hud.set_bar_value(&"dopamine", 0.3)
	await create_timer(1.3).timeout
	_check(is_zero_approx(hud.get_sleep_effect_strength()), "sleep effect fades out when sleep drops")
	_check(not hud.get_node("DopamineAura").visible, "dopamine aura fades out when dopamine drops")
	hud.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 1.0), "playground syncs initial slider value")
	playground.get_node("Controls/List/StressSlider").value = 1.0
	_check(hud.is_stress_tint_active(), "stress slider at max tints the HUD")
	playground.get_node("Controls/List/BackgroundToggle").button_pressed = false
	_check(not playground.get_node("Background").visible, "the background toggle hides the test backdrop")
	playground.free()


func _test_stress_edge_and_sparkles() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	hud.set_bar_value(&"stress", 0.2)
	await create_timer(0.3).timeout
	_check(is_zero_approx(hud.get_stress_edge_strength()) and not hud.get_node("StressTint").visible, "no edge glow while stress is below the start")
	hud.set_bar_value(&"stress", 0.7)
	await create_timer(1.0).timeout
	var mid: float = hud.get_stress_edge_strength()
	_check(mid > 0.1 and mid < 0.99, "edge glow grows progressively before 100%% (got %.2f)" % mid)
	_check(hud.get_node("StressTint").visible and not hud.is_stress_tint_active(), "edge glow shows without the full tint")
	hud.set_bar_value(&"stress", 0.9)
	await create_timer(1.0).timeout
	_check(hud.get_stress_edge_strength() > mid, "edge glow is stronger at higher stress")
	hud.set_bar_value(&"stress", 1.0)
	await create_timer(0.6).timeout
	_check(is_equal_approx(hud.get_stress_edge_strength(), 1.0) and hud.is_stress_tint_active(), "edge glow is full at 100% with the tint")

	var sparkles: CPUParticles2D = hud.get_node("SparkleBurst")
	hud.set_bar_value(&"rumination", 0.5)
	_check(hud.get_sparkle_burst_count() == 0 and not sparkles.emitting, "no sparkles below 100% rumination")
	hud.set_bar_value(&"rumination", 1.0)
	_check(hud.get_sparkle_burst_count() == 1 and sparkles.emitting and sparkles.one_shot, "sparkles appear once when rumination reaches 100%")
	_check(sparkles.self_modulate.a < 1.0 and sparkles.amount == hud.style.rumination_sparkle_amount and sparkles.scale_amount_max <= 1.0, "sparkles are softened (opacity, amount and size from the style)")
	hud.set_bar_value(&"rumination", 1.0)
	hud.set_bar_value(&"rumination", 1.3)
	_check(hud.get_sparkle_burst_count() == 1, "sparkles do not appear again while rumination stays at 100%")
	hud.set_bar_value(&"rumination", 0.6)
	hud.set_bar_value(&"rumination", 1.0)
	_check(hud.get_sparkle_burst_count() == 2, "sparkles appear again only after dropping below and reaching 100% again")
	hud.free()

	var calm: Control = _make_hud(0.0)
	calm.style.reduce_motion = true
	root.add_child(calm)
	await process_frame
	calm.set_bar_value(&"rumination", 1.0)
	_check(calm.get_sparkle_burst_count() == 1 and not calm.get_node("SparkleBurst").emitting, "reduce motion skips the sparkles")
	calm.free()


func _test_liquid_bar() -> void:
	var hud: Control = _make_hud(0.2)
	root.add_child(hud)
	await process_frame
	var rumination: Node = _row(hud, "RuminationRow")
	var mat := (rumination.get_node("Bar") as ColorRect).material as ShaderMaterial
	_check(is_equal_approx(mat.get_shader_parameter(&"liquid"), 1.0), "rumination bar uses the liquid fill")
	_check(is_zero_approx(((_row(hud, "SleepRow").get_node("Bar") as ColorRect).material as ShaderMaterial).get_shader_parameter(&"liquid")), "other bars keep the solid fill")
	await create_timer(1.5).timeout
	var calm_px: float = rumination.get_liquid_wave_px()
	_check(is_equal_approx(calm_px, hud.style.liquid_wave_px), "liquid surface waves at rest")
	hud.set_bar_value(&"rumination", 0.6)
	await process_frame
	await process_frame  # process_frame fires before _process runs
	_check(rumination.get_liquid_wave_px() > calm_px + 1.0, "the liquid sloshes when the level changes")
	await create_timer(0.4).timeout
	_check(rumination.get_shown_value() > 0.55, "the liquid still fills left to right up to the value")
	await create_timer(1.2).timeout
	_check(is_equal_approx(rumination.get_liquid_wave_px(), calm_px), "the slosh settles back to the resting waves")
	hud.free()


## HUD with its own style copy, so tests never modify the shared default .tres.
func _make_hud(transition: float) -> Control:
	var hud: Control = HudScene.instantiate()
	var style: HudStyle = hud.style.duplicate()
	style.transition_duration = transition
	hud.style = style
	return hud


func _row(hud: Control, row: String) -> Node:
	return hud.get_node("Margin/Rows/%s" % row)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
