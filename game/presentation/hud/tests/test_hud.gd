extends SceneTree
## Headless test for the HUD bars against docs/contracts/presentation_hud.md.
## Bar effects: dopamine grows with the value (team, 1/12); sleep and stress grow with
## the value as before 1/12 and rumination shines a while at 100 % (user, 2/12).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
## First colors defined for the danger bars (#12). Only the stress bar turns red, at
## 100 % and with its pulse, as before 1/12; the icons never change.
const ORIGINAL_FILL: Dictionary = {&"sleep": Color(0.184, 0.502, 0.929, 1), &"stress": Color(0.961, 0.635, 0.039, 1)}

var _failures: int = 0


func _initialize() -> void:
	await _test_values_and_errors()
	await _test_animation()
	await _test_value_before_ready()
	await _test_danger_effects_grow()
	await _test_danger_bars_color_and_icon()
	await _test_dopamine_grows_with_value()
	await _test_rumination_only_at_full()
	await _test_rumination_nothing_below_full()
	await _test_rumination_shine_lasts_a_while()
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
	_test_soft_outlines(hud)
	hud.free()


## Shared palette of 2/12: less contrast, no thick dark outlines on the HUD texts.
func _test_soft_outlines(hud: Control) -> void:
	for label: Label in hud.find_children("*", "Label", true, false):
		var outline: int = label.get_theme_constant(&"outline_size")
		_check(outline <= 4, "%s has no thick dark outline (%d px)" % [label.get_path(), outline])


func _test_value_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_bar_value(&"stress", 1.0)
	root.add_child(hud)
	await process_frame
	_check(_row(hud, "StressRow").get_percent_text() == "100%", "value set before ready is shown")
	_check(_row(hud, "StressRow").is_alert(), "alert level applied for a value set before ready")
	hud.free()


## User, 2/12: sleep and stress keep their effects of before 1/12, growing with the value:
## sleep darkens the screen and droops the eyelids from 60 %; stress brings a red glow in
## from the edges from 40 %, makes its bar throb from 50 % and tints everything at 100 %.
func _test_danger_effects_grow() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	_check(hud.has_node("StressTint") and hud.has_node("SleepTint"), "the stress and sleep screen overlays exist")
	var sleep_by_value: Array[float] = []
	var edge_by_value: Array[float] = []
	for value: float in [0.3, 0.7, 0.85, 1.0]:
		hud.set_bar_value(&"sleep", value)
		hud.set_bar_value(&"stress", value)
		await create_timer(1.6).timeout
		sleep_by_value.append(hud.get_sleep_effect_strength())
		edge_by_value.append(hud.get_stress_edge_strength())
	_check(is_zero_approx(sleep_by_value[0]) and is_zero_approx(edge_by_value[0]), "no sleep or stress effect at 30%%: %s %s" % [sleep_by_value, edge_by_value])
	_check(sleep_by_value[1] > 0.0 and sleep_by_value[2] > sleep_by_value[1] and sleep_by_value[3] > sleep_by_value[2], "the sleep effect grows with the value: %s" % [sleep_by_value])
	_check(edge_by_value[1] > 0.0 and edge_by_value[2] > edge_by_value[1] and edge_by_value[3] > edge_by_value[2], "the stress glow grows with the value: %s" % [edge_by_value])
	_check(hud.get_node("SleepTint").visible and hud.get_node("StressTint").visible, "both overlays show at 100%")
	_check(hud.is_stress_tint_active(), "stress at 100% shows the red tint")
	var stress_bar: Control = _row(hud, "StressRow").get_node("Bar")
	var biggest: float = 1.0
	var widest: float = 1.0
	for i in 60:
		await process_frame
		biggest = maxf(biggest, stress_bar.scale.y)
		widest = maxf(widest, stress_bar.scale.x)
	_check(biggest > 1.02, "the stress bar throbs at 100%% (%.3f)" % biggest)
	# A heartbeat in thickness, never a stretch: the length stays (user, 8/12).
	_check(is_equal_approx(widest, 1.0), "the stress bar never gets longer (%.3f)" % widest)
	_check((_row(hud, "SleepRow").get_node("Bar") as Control).scale == Vector2.ONE, "the sleep bar itself does not throb")
	hud.set_bar_value(&"sleep", 0.0)
	hud.set_bar_value(&"stress", 0.0)
	await create_timer(1.2).timeout
	_check(not hud.get_node("SleepTint").visible and not hud.get_node("StressTint").visible, "the effects fade away when the values drop")
	_check(not hud.is_stress_tint_active() and not _row(hud, "StressRow").is_critical(), "no red tint below 100%")
	hud.free()


## Sleep and stress keep their first colors and their original icons: no badge, icons
## never change (user decisions of 2/12); only the stress bar turns red at 100 %, as
## before 1/12.
func _test_danger_bars_color_and_icon() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	for row_name: String in ["SleepRow", "StressRow"]:
		var bar_id: StringName = &"sleep" if row_name == "SleepRow" else &"stress"
		var row: Node = _row(hud, row_name)
		var icon: Control = row.get_node("Icon")
		_check(not ("alert" in icon), "%s icon is the original one, without a badge" % row_name)
		for value: float in [0.1, 0.75, 1.0]:
			hud.set_bar_value(bar_id, value)
			var red_at_full: bool = bar_id == &"stress" and value >= 1.0
			var expected: Color = Color(0.941, 0.227, 0.227, 1) if red_at_full else ORIGINAL_FILL[bar_id]
			_check(row.get_current_fill_color().is_equal_approx(expected),
				"%s bar color at %d%%" % [row_name, roundi(value * 100.0)])
			# Sleep: a lighter blue moon since 7/12 (user); the bar keeps its colour.
			_check(icon.color.is_equal_approx(ORIGINAL_FILL[bar_id]) or (bar_id == &"sleep" and icon.color.v > ORIGINAL_FILL[bar_id].v),
				"%s icon keeps its first color at %d%%" % [row_name, roundi(value * 100.0)])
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
		for i in 15:
			await process_frame
		_check(_param(row, &"liquid") > 0.5, "rumination is drawn as liquid at %d%%" % roundi(value * 100))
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


## Comment of 2/12 (Camilo): no shine, glow or sparkles below 100 %, not even right after
## it was full or while the bar is still climbing. The liquid design stays (user 6/12).
func _test_rumination_nothing_below_full() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	var row: Node = _row(hud, "RuminationRow")
	var sparkles: CPUParticles2D = hud.get_node("SparkleBurst")
	for value: float in [0.9, 0.99]:
		# Fresh, and right after a full bar (the sparkles live for seconds).
		for from_full: bool in [false, true]:
			if from_full:
				hud.set_bar_value(&"rumination", 1.0)
				for i in 5:
					await process_frame
			hud.set_bar_value(&"rumination", value)
			for i in 5:
				await process_frame
			var label: String = "%d%%%s" % [roundi(value * 100), " after 100%" if from_full else ""]
			_check(_no_rumination_effect(row), "no shine or glow at %s" % label)
			_check(_param(row, &"liquid") > 0.5, "the liquid design stays at %s" % label)
			_check(not sparkles.is_visible_in_tree(), "no sparkles on screen at %s" % label)
	hud.set_bar_value(&"rumination", 1.0)
	for i in 5:
		await process_frame
	_check(row.get_effect_intensity() > 0.9 and _param(row, &"liquid") > 0.5, "the effect is on at 100%")
	_check(sparkles.is_visible_in_tree() and sparkles.emitting, "the sparkles show at 100%")
	hud.free()

	# Climbing with an animation: the effect waits until the bar shows 100 %.
	var slow: Control = _make_hud(0.5)
	root.add_child(slow)
	await process_frame
	slow.set_bar_value(&"rumination", 0.9)
	await create_timer(0.7).timeout
	var slow_row: Node = _row(slow, "RuminationRow")
	var slow_sparkles: CPUParticles2D = slow.get_node("SparkleBurst")
	slow.set_bar_value(&"rumination", 1.0)
	await process_frame
	await process_frame
	_check(slow_row.get_shown_value() < 1.0, "the bar is still climbing (%.3f)" % slow_row.get_shown_value())
	_check(_no_rumination_effect(slow_row), "no effect while the bar shows %d%%" % roundi(slow_row.get_shown_value() * 100))
	_check(not slow_sparkles.is_visible_in_tree() and slow.get_sparkle_burst_count() == 0, "no sparkles while climbing")
	await create_timer(0.7).timeout
	_check(is_equal_approx(slow_row.get_shown_value(), 1.0), "the bar reached 100%")
	_check(slow_row.get_effect_intensity() > 0.9 and slow_sparkles.is_visible_in_tree() and slow.get_sparkle_burst_count() == 1, "the effect and the sparkles start once the bar shows 100%")
	slow.free()


## User, 2/12: the shine of the full bar shows for a while when it reaches 100 % and
## fades, even if the bar stays full; it comes back after dropping and refilling.
func _test_rumination_shine_lasts_a_while() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.rumination_full_seconds = 0.6
	hud.style.rumination_full_fade = 0.2
	root.add_child(hud)
	await process_frame
	var row: Node = _row(hud, "RuminationRow")
	hud.set_bar_value(&"rumination", 1.0)
	await create_timer(0.2).timeout
	_check(row.get_effect_intensity() > 0.9 and _param(row, &"glow") > 0.05, "the shine is on right after reaching 100%")
	await create_timer(0.8).timeout
	_check(_no_rumination_effect(row), "the shine is gone after a while at 100%")
	_check(row.get_percent_text() == "100%", "the bar still shows 100%")
	hud.set_bar_value(&"rumination", 0.8)
	await process_frame
	hud.set_bar_value(&"rumination", 1.0)
	await create_timer(0.2).timeout
	_check(row.get_effect_intensity() > 0.9, "the shine comes back after dropping and reaching 100% again")
	hud.free()


func _no_rumination_effect(row: Node) -> bool:
	return is_zero_approx(row.get_effect_intensity()) and is_zero_approx(_param(row, &"glow"))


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
