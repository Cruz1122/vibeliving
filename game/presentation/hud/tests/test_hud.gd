extends SceneTree
## Headless test for the HUD bars against docs/contracts/presentation_hud.md.
## Bar effects follow the team decision of 1/12: dopamine grows with the value,
## rumination only at 100 %, sleep and stress have no effect (color and icon only).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]

var _failures: int = 0


func _initialize() -> void:
	await _test_values_and_errors()
	await _test_animation()
	await _test_value_before_ready()
	await _test_danger_bars_have_no_effect()
	await _test_danger_bars_color_and_icon()
	await _test_dopamine_grows_with_value()
	await _test_rumination_only_at_full()
	await _test_view_does_not_enforce_rules()
	await _test_playground()
	if _failures == 0:
		print("PASS test_hud")
	quit(1 if _failures > 0 else 0)


func _test_values_and_errors() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame

	for bar_id in BAR_IDS:
		_check(is_equal_approx(hud.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)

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
	_check(_row(hud, "StressRow").is_alert(), "alert level applied for a value set before ready")
	hud.free()


## Decision of 1/12: sleep and stress have no screen effect and no animation.
func _test_danger_bars_have_no_effect() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	_check(not hud.has_node("StressTint") and not hud.has_node("SleepTint"), "no stress or sleep screen overlay exists")
	for value: float in [0.5, 0.8, 1.0]:
		hud.set_bar_value(&"sleep", value)
		hud.set_bar_value(&"stress", value)
		var before: Dictionary = {}
		for row_name: String in ["SleepRow", "StressRow"]:
			before[row_name] = _motion_snapshot(_row(hud, row_name))
		for i in 20:
			await process_frame
		for row_name: String in ["SleepRow", "StressRow"]:
			var row: Node = _row(hud, row_name)
			_check(_motion_snapshot(row) == before[row_name], "%s does not move at %d%%" % [row_name, roundi(value * 100)])
			_check((row.get_node("Bar") as Control).scale == Vector2.ONE, "%s does not throb at %d%%" % [row_name, roundi(value * 100)])
			_check(is_zero_approx(row.get_effect_intensity()), "%s has no effect at %d%%" % [row_name, roundi(value * 100)])
	_check(not hud.is_stress_tint_active(), "stress at 100% shows no red tint")
	var screen_overlays: Array[String] = []
	for child in hud.get_children():
		if child is ColorRect and (child as ColorRect).visible:
			screen_overlays.append(child.name)
	_check(screen_overlays.is_empty(), "sleep and stress full show no screen overlay: %s" % [screen_overlays])
	hud.free()


## Sleep and stress still tell their level apart: bar color, icon color and an icon
## badge, so the alert does not depend on color only (GDD 4.3).
func _test_danger_bars_color_and_icon() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	var start: float = hud.style.danger_alert_start
	_check(start > 0.0 and start <= 1.0, "the alert level is a style value in (0, 1]")
	for row_name: String in ["SleepRow", "StressRow"]:
		var bar_id: StringName = &"sleep" if row_name == "SleepRow" else &"stress"
		var row: Node = _row(hud, row_name)
		var icon: Control = row.get_node("Icon")
		hud.set_bar_value(bar_id, start - 0.05)
		var calm_fill: Color = row.get_current_fill_color()
		var calm_icon: Color = icon.color
		_check(not row.is_alert() and not icon.alert, "%s calm below the alert level" % row_name)
		hud.set_bar_value(bar_id, start)
		_check(row.is_alert() and icon.alert, "%s alert at the alert level (badge on the icon)" % row_name)
		_check(row.get_current_fill_color() != calm_fill, "%s bar changes color with the value" % row_name)
		_check(icon.color != calm_icon, "%s icon changes color with the value" % row_name)
		hud.set_bar_value(bar_id, 1.0)
		_check(row.is_alert(), "%s stays in alert at 100%%" % row_name)
		hud.set_bar_value(bar_id, 0.1)
		_check(not row.is_alert() and not icon.alert and row.get_current_fill_color() == calm_fill, "%s back to calm when it drops" % row_name)
	for row_name: String in ["DopamineRow", "RuminationRow"]:
		hud.set_bar_value(&"dopamine", 1.0)
		hud.set_bar_value(&"rumination", 1.0)
		_check(not _row(hud, row_name).is_alert(), "%s never shows the danger alert" % row_name)
	hud.free()


## Decision of 1/12: the dopamine effect grows with the value, from low values on.
func _test_dopamine_grows_with_value() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.dopamine_fade_speed = 100.0
	root.add_child(hud)
	await process_frame
	await process_frame
	_check(is_zero_approx(hud.get_dopamine_effect_strength()), "no dopamine effect at 0%")
	var last_screen: float = 0.0
	var last_bar: float = 0.0
	for value: float in [0.2, 0.5, 0.8, 1.0]:
		hud.set_bar_value(&"dopamine", value)
		for i in 6:
			await process_frame
		var screen: float = hud.get_dopamine_effect_strength()
		var bar: float = _row(hud, "DopamineRow").get_effect_intensity()
		_check(screen > last_screen, "dopamine screen effect grows at %d%% (%.3f > %.3f)" % [roundi(value * 100), screen, last_screen])
		_check(bar > last_bar, "dopamine bar effect grows at %d%% (%.3f > %.3f)" % [roundi(value * 100), bar, last_bar])
		last_screen = screen
		last_bar = bar
	_check(hud.get_node("DopamineAura").visible, "the dopamine aura shows at 100%")
	var wave: float = hud.get_dopamine_wave_phase()
	await create_timer(0.2).timeout
	_check(hud.get_dopamine_wave_phase() > wave, "the dopamine waves move")

	hud.style.reduce_motion = true
	await process_frame
	await process_frame
	wave = hud.get_dopamine_wave_phase()
	var row: Node = _row(hud, "DopamineRow")
	var snapshot: Dictionary = _motion_snapshot(row)
	for i in 10:
		await process_frame
	_check(is_equal_approx(hud.get_dopamine_wave_phase(), wave), "reduce_motion stops the dopamine waves")
	_check(_motion_snapshot(row) == snapshot, "reduce_motion stops the dopamine bar motion")
	_check(hud.get_dopamine_effect_strength() > 0.9, "reduce_motion keeps the still dopamine tint")

	hud.set_bar_value(&"dopamine", 0.0)
	for i in 6:
		await process_frame
	_check(not hud.get_node("DopamineAura").visible, "the dopamine effect goes away at 0%")
	hud.free()


## Decision of 1/12: the rumination effect (motion, glow, sparkles) only at 100 %.
func _test_rumination_only_at_full() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	var row: Node = _row(hud, "RuminationRow")
	var sparkles: CPUParticles2D = hud.get_node("SparkleBurst")
	for value: float in [0.0, 0.5, 0.99]:
		hud.set_bar_value(&"rumination", value)
		var snapshot: Dictionary = _motion_snapshot(row)
		for i in 15:
			await process_frame
		_check(_motion_snapshot(row) == snapshot, "rumination does not move at %d%%" % roundi(value * 100))
		_check(is_zero_approx(row.get_effect_intensity()) and is_zero_approx(_param(row, &"glow")), "rumination has no glow at %d%%" % roundi(value * 100))
		_check(hud.get_sparkle_burst_count() == 0 and not sparkles.emitting, "no sparkles at %d%%" % roundi(value * 100))

	hud.set_bar_value(&"rumination", 1.0)
	var time_at_full: float = _param(row, &"liquid_time")
	var max_glow: float = 0.0
	for i in 30:
		await process_frame
		max_glow = maxf(max_glow, _param(row, &"glow"))
	_check(row.get_effect_intensity() > 0.9, "rumination effect on at 100%")
	_check(_param(row, &"liquid_time") > time_at_full, "rumination moves at 100%")
	_check(max_glow > 0.05, "rumination glows at 100%")
	_check(hud.get_sparkle_burst_count() == 1 and sparkles.emitting and sparkles.one_shot, "the sparkles appear once at 100%")
	hud.set_bar_value(&"rumination", 1.3)
	_check(hud.get_sparkle_burst_count() == 1, "no new sparkles while it stays at 100%")
	hud.set_bar_value(&"rumination", 0.9)
	await process_frame
	await process_frame
	_check(is_zero_approx(row.get_effect_intensity()) and is_zero_approx(_param(row, &"glow")), "the effect stops below 100%")
	hud.set_bar_value(&"rumination", 1.0)
	_check(hud.get_sparkle_burst_count() == 2, "the sparkles come back after dropping and reaching 100% again")
	hud.free()

	var calm: Control = _make_hud(0.0)
	calm.style.reduce_motion = true
	root.add_child(calm)
	await process_frame
	calm.set_bar_value(&"rumination", 1.0)
	var calm_row: Node = _row(calm, "RuminationRow")
	await process_frame
	await process_frame
	var snapshot: Dictionary = _motion_snapshot(calm_row)
	for i in 15:
		await process_frame
	_check(_motion_snapshot(calm_row) == snapshot, "reduce_motion keeps the full rumination bar still")
	_check(_param(calm_row, &"glow") > 0.05, "reduce_motion keeps a still glow at 100%")
	_check(not calm.get_node("SparkleBurst").emitting, "reduce_motion skips the sparkles")
	calm.free()


## Whether rumination may be full with high stress or sleep is an R2 rule: the view
## shows whatever it receives.
func _test_view_does_not_enforce_rules() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	for bar_id in BAR_IDS:
		hud.set_bar_value(bar_id, 1.0)
	for bar_id in BAR_IDS:
		_check(is_equal_approx(hud.get_bar_value(bar_id), 1.0), "%s shown at 100%% with the other three full" % bar_id)
	await process_frame
	_check(_row(hud, "RuminationRow").get_effect_intensity() > 0.9, "rumination effect shown even with full stress and sleep")
	hud.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	_check(is_equal_approx(hud.get_bar_value(&"dopamine"), 1.0), "playground syncs initial slider value")
	playground.get_node("Controls/List/StressSlider").value = 1.0
	_check(is_equal_approx(hud.get_bar_value(&"stress"), 1.0) and _row(hud, "StressRow").is_alert(), "stress slider at max puts the bar in alert")
	playground.get_node("Controls/List/BackgroundToggle").button_pressed = false
	_check(not playground.get_node("Background").visible, "the background toggle hides the test backdrop")
	playground.free()


## Every animated shader input of a bar, to tell whether it moved between frames.
func _motion_snapshot(row: Node) -> Dictionary:
	var snapshot: Dictionary = {}
	for param: StringName in [&"anim_time", &"scroll_offset", &"wobble", &"shimmer", &"glow", &"liquid_time", &"liquid_amp_px", &"fill_color"]:
		snapshot[param] = _param(row, param)
	snapshot[&"scale"] = (row.get_node("Bar") as Control).scale
	return snapshot


func _param(row: Node, param: StringName) -> Variant:
	var material := (row.get_node("Bar") as ColorRect).material as ShaderMaterial
	var value: Variant = material.get_shader_parameter(param)
	return 0.0 if value == null else value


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
