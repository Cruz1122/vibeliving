extends SceneTree
## Headless test of the screen effects by well-being and full bars (#179) against
## docs/contracts/presentation_hud.md: extreme sleep, dopamine flash at 100 %, the stress
## tick of the vibecoding zone, reduce_motion, the band of the vibecoding timing bar and
## the open eyelids of psychosis.
## Full rumination and high stress are covered by test_hud.gd.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_effects.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
## First colors of the stress bar and icon (#12); the tick never changes them.
const ORIGINAL_FILL: Dictionary = {&"stress": Color(0.976, 0.451, 0.086, 1)}

var _failures: int = 0


func _initialize() -> void:
	await _test_sleep_extreme()
	await _test_psychosis_opens_the_eyelids()
	await _test_doze_is_capped_and_silent()
	await _test_dopamine_full_flash()
	await _test_dopamine_flash_rate_capped()
	await _test_stress_zone_tick()
	await _test_set_reduce_motion()
	await _test_edge_pulse_is_capped()
	await _test_reduce_motion_lowers_every_effect()
	await _test_timing_band_stays_clear()
	if _failures == 0:
		print("PASS test_hud_effects")
	quit(1 if _failures > 0 else 0)


## #179: extreme sleep ("psicosis ficticia", 90 % or more) adds its own effect on top of
## the sleep tint: slower, heavier eyelids and a darker vignette.
func _test_sleep_extreme() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.sleep_fade_speed = 10.0
	hud.style.sleep_blink_period = 0.8  # short cycles keep the test fast
	root.add_child(hud)
	await process_frame
	var material := (hud.get_node("SleepTint") as ColorRect).material as ShaderMaterial
	hud.set_bar_value(&"sleep", 0.89)
	await create_timer(0.3).timeout
	_check(is_zero_approx(hud.get_sleep_extreme_strength()), "no extreme sleep effect at 89%")
	_check(is_equal_approx(material.get_shader_parameter(&"edge_alpha"), hud.style.sleep_tint_edge_alpha), "normal vignette at 89%")
	var eyelids_normal: float = await _eyelid_average(hud, material)
	hud.set_bar_value(&"sleep", 0.9)
	await create_timer(0.3).timeout
	_check(hud.get_sleep_extreme_strength() > 0.99, "the extreme sleep effect is on at 90%")
	_check(material.get_shader_parameter(&"edge_alpha") > hud.style.sleep_tint_edge_alpha + 0.2, "darker vignette at 90%")
	var eyelids_extreme: float = await _eyelid_average(hud, material)
	_check(eyelids_extreme > eyelids_normal * 1.1, "heavier eyelids at extreme sleep (%.3f > %.3f)" % [eyelids_extreme, eyelids_normal])
	hud.set_bar_value(&"sleep", 0.5)
	await create_timer(0.3).timeout
	_check(is_zero_approx(hud.get_sleep_extreme_strength()), "the extreme effect goes away below 90%")
	hud.free()


## State modifiers 5: during psychosis the eyelid effect stops, even after the doze
## would have shut them, and the tint and vignette stay. They return when it ends.
func _test_psychosis_opens_the_eyelids() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.sleep_fade_speed = 10.0
	hud.style.sleep_blink_period = 0.8
	hud.style.sleep_doze_seconds = 0.3
	root.add_child(hud)
	await process_frame
	var material := (hud.get_node("SleepTint") as ColorRect).material as ShaderMaterial
	hud.set_bar_value(&"sleep", 0.95)
	await create_timer(0.6).timeout
	_check(material.get_shader_parameter(&"eyelid") > 0.8, "the doze closes the eyelids before psychosis")
	_check(not hud.is_psychosis_active(), "psychosis is off until R1 says so, whatever the sleep bar")
	hud.set_psychosis_active(true)
	_check(hud.is_psychosis_active(), "set_psychosis_active(true) is kept")
	await create_timer(0.4).timeout
	var widest: float = 0.0
	for i in 20:
		await process_frame
		widest = maxf(widest, material.get_shader_parameter(&"eyelid"))
	_check(is_zero_approx(widest), "psychosis: no eyelids past the doze time (%.3f)" % widest)
	_check(hud.get_sleep_effect_strength() > 0.9 and hud.get_sleep_extreme_strength() > 0.99,
		"psychosis keeps the sleep tint and the extreme vignette")
	hud.set_psychosis_active(false)
	await create_timer(0.4).timeout
	_check(material.get_shader_parameter(&"eyelid") > 0.8, "the eyelids come back when psychosis ends")
	hud.free()


## BUG-D6 / A12-013: the game has no forced-sleep rule, so the HUD emits no dozed_off and
## the doze never shuts the eyelids far enough to block the view, whatever the style says.
func _test_doze_is_capped_and_silent() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.sleep_fade_speed = 10.0
	hud.style.sleep_blink_period = 0.8
	hud.style.sleep_doze_seconds = 0.3
	hud.style.sleep_doze_eyelid = 1.0
	root.add_child(hud)
	await process_frame
	_check(not hud.has_signal(&"dozed_off"), "the HUD no longer emits a dozed_off nobody listens to")
	var material := (hud.get_node("SleepTint") as ColorRect).material as ShaderMaterial
	hud.set_bar_value(&"sleep", 1.0)
	await create_timer(0.8).timeout
	var widest: float = 0.0
	for i in 40:
		await process_frame
		widest = maxf(widest, material.get_shader_parameter(&"eyelid"))
	_check(hud.get_doze_progress() >= 1.0, "the doze timer still runs")
	_check(widest > 0.8 and widest <= 0.9 + 0.0001, "the doze eyelid is capped at 0.9 (%.3f)" % widest)
	hud.free()


func _eyelid_average(hud: Control, material: ShaderMaterial) -> float:
	var total: float = 0.0
	var frames: int = 0
	var end: float = Time.get_ticks_msec() + hud.style.sleep_blink_period * 1600.0
	while Time.get_ticks_msec() < end:
		await process_frame
		total += material.get_shader_parameter(&"eyelid")
		frames += 1
	return total / maxf(frames, 1.0)


## #179: dopamine at 100 % plays a brief flash of the aura once per reach.
func _test_dopamine_full_flash() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.dopamine_fade_speed = 100.0
	hud.style.dopamine_full_flash_seconds = 0.4
	root.add_child(hud)
	await process_frame
	var material := (hud.get_node("DopamineAura") as ColorRect).material as ShaderMaterial
	hud.set_bar_value(&"dopamine", 0.99)
	await create_timer(0.2).timeout
	_check(hud.get_dopamine_full_count() == 0 and is_zero_approx(hud.get_dopamine_full_flash()), "no dopamine flash at 99%")
	var normal_alpha: float = material.get_shader_parameter(&"edge_alpha")
	hud.set_bar_value(&"dopamine", 1.0)
	var peak: float = 0.0
	var peak_alpha: float = 0.0
	for i in 12:
		await process_frame
		peak = maxf(peak, hud.get_dopamine_full_flash())
		peak_alpha = maxf(peak_alpha, material.get_shader_parameter(&"edge_alpha"))
	_check(hud.get_dopamine_full_count() == 1 and peak > 0.3, "dopamine flashes at 100%% (%.2f)" % peak)
	_check(peak_alpha > normal_alpha, "the flash brightens the aura (%.2f > %.2f)" % [peak_alpha, normal_alpha])
	await create_timer(0.5).timeout
	_check(is_zero_approx(hud.get_dopamine_full_flash()), "the flash is brief")
	_check(hud.get_dopamine_effect_strength() > 0.99, "the growing dopamine effect stays at 100%")
	hud.set_bar_value(&"dopamine", 1.2)
	_check(hud.get_dopamine_full_count() == 1, "no new flash while it stays at 100%")
	hud.set_bar_value(&"dopamine", 0.8)
	hud.set_bar_value(&"dopamine", 1.0)
	_check(hud.get_dopamine_full_count() == 2, "the flash comes back after dropping and reaching 100% again")
	hud.free()


## T-324 (P-27 review): dopamine hovering at 99-100 % every frame flashes the whole
## screen at most twice a second, and never restarts a flash that is still playing.
func _test_dopamine_flash_rate_capped() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.dopamine_fade_speed = 100.0
	hud.style.dopamine_full_flash_seconds = 0.4
	root.add_child(hud)
	await process_frame
	var started: int = Time.get_ticks_msec()
	var restarts: int = 0
	var last_flash: float = 0.0
	while Time.get_ticks_msec() - started < 1200:
		hud.set_bar_value(&"dopamine", 1.0)
		await process_frame
		var flash: float = hud.get_dopamine_full_flash()
		if last_flash > 0.5 and flash < last_flash * 0.5 and flash > 0.0:
			restarts += 1
		last_flash = flash
		hud.set_bar_value(&"dopamine", 0.99)
	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	var allowed: int = int(ceil(seconds / hud.DOPAMINE_FLASH_MIN_INTERVAL)) + 1
	_check(hud.get_dopamine_full_count() <= allowed, "%d flashes in %.2f s, at most %d" % [hud.get_dopamine_full_count(), seconds, allowed])
	_check(hud.get_dopamine_full_count() >= 2, "it still flashes again after the interval (%d)" % hud.get_dopamine_full_count())
	_check(restarts == 0, "no flash restarts mid-play (%d)" % restarts)
	hud.free()


## #179, T-527: from stress_zone_penalty_start (70 %, the rule of R2 #122) the stress zone
## is marked; only the stress bar draws a tick (it flashes when the zone shrinks), the bar
## keeps its colors and the icon does not change.
## A12-012: the full-screen red edge never pulses faster than 2 Hz, even when the style
## asks for more; the stress bar keeps its own, faster beat.
func _test_edge_pulse_is_capped() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	hud.style.stress_edge_fade_speed = 10.0
	hud.set_bar_value(&"stress", 1.0)
	for i in 30:
		await process_frame
	var default_hz: float = hud.get_stress_edge_pulse_hz()
	_check(default_hz > 0.0 and default_hz <= 2.0, "at full stress with the default style the edge pulses at most 2 Hz (%.2f)" % default_hz)
	hud.style.stress_pulse_max_hz = 10.0
	await process_frame
	await process_frame
	_check(hud.get_stress_edge_pulse_hz() <= 2.0, "a style asking for 10 Hz still gives at most 2 Hz on the edge (%.2f)" % hud.get_stress_edge_pulse_hz())
	_check(hud.style.stress_pulse_max_hz == 10.0, "the cap is on the edge only, not on the style value")
	var row: Control = hud.get_node("Margin/Rows/StressRow")
	_check(row.get_current_pulse_hz() > 2.0, "the stress bar keeps its own faster beat (%.2f)" % row.get_current_pulse_hz())
	hud.style.reduce_motion = true
	await process_frame
	_check(is_zero_approx(hud.get_stress_edge_pulse_hz()), "reduce motion stops the edge pulse")
	hud.free()


func _test_stress_zone_tick() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	var row: Node = _row(hud, "StressRow")
	for other: String in ["DopamineRow", "SleepRow", "RuminationRow"]:
		_check(_row(hud, other).get_marker() < 0.0, "%s has no tick" % other)
	_check(is_equal_approx(row.get_marker(), hud.style.stress_zone_penalty_start), "the stress bar carries the 70% tick")
	hud.set_bar_value(&"stress", 0.69)
	await process_frame
	_check(not hud.is_stress_zone_marked(), "the zone is not marked at 69%")
	_check(not row.is_marker_reached() and is_zero_approx(row.get_marker_flash()), "the tick is faint and still at 69%")
	_check(is_equal_approx(_param(row, &"tick_alpha"), hud.style.stress_zone_tick_dim_alpha), "the tick is dim below 70%")
	hud.set_bar_value(&"stress", 0.7)
	_check(hud.is_stress_zone_marked(), "the zone is marked at 70%")
	_check(is_equal_approx(_param(row, &"tick_pos"), 0.7), "the stress bar draws its tick at 70%% (%s)" % _param(row, &"tick_pos"))
	_check(row.get_marker_flash() > 0.99, "the tick flashes when the zone shrinks at 70%")
	_check(row.get_current_fill_color().is_equal_approx(ORIGINAL_FILL[&"stress"]), "the stress bar keeps its color at 70%")
	_check((row.get_node("Icon") as Control).color.is_equal_approx(ORIGINAL_FILL[&"stress"]), "the stress icon keeps its color at 70%")
	for i in 80:
		await process_frame
	hud.set_bar_value(&"stress", 0.75)
	_check(row.get_marker_flash() < 0.99, "moving inside the same step does not flash again")
	hud.set_bar_value(&"stress", 0.92)
	_check(row.get_marker_flash() > 0.99, "the tick flashes again when the zone shrinks at 90%")
	hud.set_bar_value(&"stress", 0.4)
	_check(not hud.is_stress_zone_marked(), "the zone is unmarked again below 70%")
	hud.free()
	var reduced: Control = _make_hud(0.0)
	reduced.style.reduce_motion = true
	root.add_child(reduced)
	await process_frame
	reduced.set_bar_value(&"stress", 0.8)
	var reduced_row: Node = _row(reduced, "StressRow")
	_check(is_zero_approx(reduced_row.get_marker_flash()), "reduce_motion: the tick does not flash")
	_check(is_equal_approx(_param(reduced_row, &"tick_alpha"), reduced.style.stress_zone_tick_lit_alpha), "reduce_motion: the tick stays lit")
	reduced.free()
	var loaded: Control = _make_hud(0.0)
	loaded.set_bar_value(&"stress", 0.8)
	root.add_child(loaded)
	await process_frame
	_check(is_zero_approx(_row(loaded, "StressRow").get_marker_flash()), "a loaded value above the step does not flash")
	loaded.free()
	# Review fix: the session binds the vitals to a HUD that is already ready, so the first
	# value of a save with high stress arrives through set_bar_value, not before _ready.
	var bound: Control = _make_hud(0.0)
	root.add_child(bound)
	await process_frame
	bound.set_bar_value(&"stress", 0.8)
	var bound_row: Node = _row(bound, "StressRow")
	_check(is_zero_approx(bound_row.get_marker_flash()), "the first sync of a high stress after load does not flash the 70% mark")
	_check(bound.is_stress_zone_marked(), "the zone is still marked after the silent first sync")
	bound.set_bar_value(&"stress", 0.95)
	_check(bound_row.get_marker_flash() > 0.99, "a later climb to 90% still flashes")
	bound.free()


## T-312: Hud.set_reduce_motion swaps the shared default style for a private copy, so
## the option reaches the HUD, item wheel and quick access without editing the .tres.
func _test_set_reduce_motion() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	var shared: HudStyle = hud.style
	_check(not hud.is_reduce_motion(), "reduce motion starts off")
	hud.set_reduce_motion(true)
	_check(hud.is_reduce_motion() and hud.style != shared, "turning it on gives the HUD its own style copy")
	_check(not shared.reduce_motion, "the shared default style is not edited")
	var wheel: Control = hud.get_node("ItemWheel")
	hud.open_item_wheel([{"id": &"a", "label": "A", "model": null}, {"id": &"b", "label": "B", "model": null}], &"a")
	_check(wheel.reduce_motion, "the item wheel opens without motion")
	hud.close_item_wheel()
	hud.set_reduce_motion(false)
	_check(not hud.is_reduce_motion(), "turning it off restores motion")
	hud.free()


## #179: reduce_motion stops every moving part of the screen effects and keeps still
## tints, so the information stays.
func _test_reduce_motion_lowers_every_effect() -> void:
	var hud: Control = _make_hud(0.0)
	hud.style.reduce_motion = true
	hud.style.sleep_fade_speed = 10.0
	hud.style.stress_edge_fade_speed = 10.0
	hud.style.dopamine_fade_speed = 100.0
	root.add_child(hud)
	await process_frame
	for bar_id in BAR_IDS:
		hud.set_bar_value(bar_id, 1.0)
	var sleep_material := (hud.get_node("SleepTint") as ColorRect).material as ShaderMaterial
	var stress_material := (hud.get_node("StressTint") as ColorRect).material as ShaderMaterial
	var biggest: float = 1.0
	var flash: float = 0.0
	var eyelid: float = 0.0
	var pulse: float = 0.0
	for i in 40:
		await process_frame
		biggest = maxf(biggest, (_row(hud, "StressRow").get_node("Bar") as Control).scale.x)
		flash = maxf(flash, hud.get_dopamine_full_flash())
		eyelid = maxf(eyelid, sleep_material.get_shader_parameter(&"eyelid"))
		pulse = maxf(pulse, stress_material.get_shader_parameter(&"pulse"))
	_check(is_zero_approx(eyelid), "reduce_motion: no eyelids")
	_check(is_zero_approx(pulse) and is_equal_approx(biggest, 1.0), "reduce_motion: no stress throb")
	_check(is_zero_approx(flash) and hud.get_dopamine_full_count() == 1, "reduce_motion: no dopamine flash")
	_check(not hud.get_node("SparkleBurst").emitting, "reduce_motion: no sparkles")
	_check(hud.get_sleep_effect_strength() > 0.9 and hud.get_sleep_extreme_strength() > 0.9, "reduce_motion keeps the still sleep tint and vignette")
	_check(hud.is_stress_tint_active() and hud.get_dopamine_effect_strength() > 0.9, "reduce_motion keeps the still stress and dopamine tints")
	hud.free()


## #179: no effect hides the vibecoding timing bar. The computer screen (#134) is a
## 1600x1000 monitor centered on the screen with the bar in its bottom dock, about
## 77 %-90 % of the height. Every full-screen overlay gets that band, caps its opacity
## inside it, and the lower eyelid never enters it.
func _test_timing_band_stays_clear() -> void:
	var hud: Control = _make_hud(0.0)
	root.add_child(hud)
	await process_frame
	var style: HudStyle = hud.style
	_check(style.timing_band_top <= 0.77 and style.timing_band_bottom >= 0.90, "the band covers the estimated timing bar (77%-90%)")
	_check(style.timing_band_max_alpha <= 0.5, "overlays stay see-through in the band")
	for overlay: String in ["SleepTint", "StressTint", "DopamineAura"]:
		var material := (hud.get_node(overlay) as ColorRect).material as ShaderMaterial
		_check(is_equal_approx(material.get_shader_parameter(&"band_top"), style.timing_band_top)
			and is_equal_approx(material.get_shader_parameter(&"band_bottom"), style.timing_band_bottom)
			and is_equal_approx(material.get_shader_parameter(&"band_max_alpha"), style.timing_band_max_alpha),
			"%s knows the timing bar band" % overlay)
	var code: String = ((hud.get_node("SleepTint") as ColorRect).material as ShaderMaterial).shader.code
	_check(code.contains("below_band"), "the lower eyelid is kept below the band")
	hud.free()


func _param(row: Node, param: StringName) -> Variant:
	var value: Variant = row.get_bar_shader_parameter(param)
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
