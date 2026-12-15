extends SceneTree
## Headless test for the compact HUD bars (team redesign, 12/12): no names or percentages,
## the bars start at the left with the stat icon on their left end, the icons react to
## the fill level (drawn whole at full brightness, glow near 100 %, they beat with
## their bar) and keep their approved colours, and set_bar_debuff shows a debuff on a
## bar and a badge on its icon (docs/contracts/presentation_hud.md).
## T-310 (UX-D7): each bar can show its name and percentage (4 s after a change of 10
## points, while the inventory is open, or always by option) and a glyph above the alert.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_bars.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ROWS: Dictionary = {&"dopamine": "DopamineRow", &"sleep": "SleepRow", &"stress": "StressRow", &"rumination": "RuminationRow"}

var _failures: int = 0


func _initialize() -> void:
	await _test_layout()
	await _test_shared_material_and_instance_uniforms()
	await _test_bar_labels()
	await _test_alert_glyph()
	await _test_icon_reactivity()
	await _test_debuff()
	await _test_capacity()
	await _test_near_empty_levels_draw()
	await _test_idle_icons_do_not_redraw()
	if _failures == 0:
		print("PASS test_hud_bars")
	quit(1 if _failures > 0 else 0)


func _test_layout() -> void:
	var hud: Control = await _make_hud()
	for bar_id: StringName in ROWS:
		var row: Control = _row(hud, bar_id)
		var icon: Control = row.get_node("Icon")
		var bar: Control = row.get_node("Bar")
		_check(not row.get_node("Bar/Name").visible and not row.get_node("Bar/Percent").visible, "%s: no name and no percentage until a change" % bar_id)
		_check(icon.get_global_rect().position.x < 40.0 and bar.get_global_rect().position.x < 80.0, "%s: icon and bar sit all the way left" % bar_id)
		_check(icon.get_global_rect().intersects(bar.get_global_rect()) and icon.get_global_rect().position.x < bar.get_global_rect().position.x, "%s: the icon sits on the left end of the bar" % bar_id)
		# ...and the bar is cut around it, so it never shows behind the badge (8/12).
		var notch_center: Vector2 = row.get_bar_shader_parameter(&"notch_center")
		var notch_radius: float = row.get_bar_shader_parameter(&"notch_radius")
		var badge_center: Vector2 = icon.get_global_rect().get_center() - bar.get_global_rect().position
		_check(notch_radius > icon.size.x * 0.5 and notch_center.distance_to(badge_center) < 1.0, "%s: the bar is cut around the badge" % bar_id)
		var sides: int = QuickShape.SIDES[icon.get_figure()]
		_check(sides > 0 and row.get_bar_shader_parameter(&"tip_sides") == sides, "%s: the bar's tip takes the badge's %d sides" % [bar_id, sides])
		_check(icon.badge, "%s: the icon has its glass badge" % bar_id)
		# The badge is a quick access figure, never the circle (user, 7/12).
		_check(icon.get_figure() != QuickShape.Kind.CIRCLE and icon.get_badge_outline().size() >= 3, "%s: the badge is a polygon figure, not a circle" % bar_id)
		# ...softened into a pebble: no straight sides, yet not round (user, 8/12).
		var radii: Array[float] = []
		for point in icon.get_badge_outline():
			radii.append(point.distance_to(icon.size * 0.5))
		var roundness: float = radii.min() / radii.max()
		_check(roundness > 0.88 and roundness < 0.995, "%s: the badge is a soft pebble (%.3f)" % [bar_id, roundness])
		var expected: Color = Palette.BAR_COLORS[bar_id]
		if bar_id == &"sleep":
			_check(icon.color.v > expected.v and icon.color.b > icon.color.r, "sleep: the moon is a lighter blue than the bar (7/12)")
		else:
			_check(icon.color.is_equal_approx(expected), "%s: the icon keeps its approved colour" % bar_id)
	var order: Array[String] = []
	for child in hud.get_node("Margin/Rows").get_children():
		if String(child.name).ends_with("Row"):
			order.append(String(child.name))
	_check(order == ["DopamineRow", "RuminationRow", "SleepRow", "StressRow"], "order: dopamine, rumination, sleep, stress (%s)" % [order])
	_check(_row(hud, &"dopamine").get_node("Icon").gradient != null, "the dopamine trophy takes the bar's gradient")
	_check(_row(hud, &"stress").get_node("Icon").kind == 2 and _row(hud, &"stress").get_node("Icon").get_glyph_polygons().size() == 1, "stress shows a one-piece gauge dial")
	hud.free()


## T-203 (P01-009): all HUD bar rows share one ShaderMaterial resource (carrying the
## shared dopamine gradient sampler) and drive per-row state via instance uniforms;
## idle bar icons do not rebuild polylines every frame.
func _test_shared_material_and_instance_uniforms() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	var shared_material: ShaderMaterial = _row(hud, &"dopamine").get_node("Bar").material as ShaderMaterial
	_check(shared_material != null, "bars have a ShaderMaterial")
	_check(shared_material.get_shader_parameter(&"fill_gradient") is GradientTexture1D,
		"shared bar material carries the dopamine fill_gradient texture")
	var test_values: Dictionary = {&"dopamine": 0.25, &"rumination": 0.5, &"sleep": 0.75, &"stress": 0.4}
	for bar_id: StringName in ROWS:
		hud.set_bar_value(bar_id, test_values[bar_id])
	await process_frame
	for bar_id: StringName in ROWS:
		var bar: ColorRect = _row(hud, bar_id).get_node("Bar") as ColorRect
		var icon: Control = _row(hud, bar_id).get_node("Icon")
		_check(bar.material == shared_material, "%s shares the single ShaderMaterial resource" % bar_id)
		_check(icon.get_badge_surface_count() == 1,
			"%s badge layers share one mesh surface (got %d)" % [bar_id, icon.get_badge_surface_count()])
		var state: Variant = bar.get_instance_shader_parameter(&"bar_state")
		_check(state is Vector4, "%s sets per-instance bar_state uniform" % bar_id)
		if state is Vector4:
			var v: Vector4 = state as Vector4
			_check(is_equal_approx(v.x, test_values[bar_id]), "%s instance value matches %.2f (got %.2f)" % [bar_id, test_values[bar_id], v.x])
			_check((v.z > 0.5) == (bar_id == &"dopamine"), "%s instance use_gradient flag matches" % bar_id)
			_check((v.w > 0.5) == (bar_id == &"rumination"), "%s instance liquid flag matches" % bar_id)
		var geom: Variant = bar.get_instance_shader_parameter(&"bar_geom")
		_check(geom is Vector4 and roundi((geom as Vector4).z) == QuickShape.SIDES[_row(hud, bar_id).get_node("Icon").get_figure()],
			"%s instance bar_geom carries tip_sides" % bar_id)
	var sleep_color: Variant = (_row(hud, &"sleep").get_node("Bar") as ColorRect).get_instance_shader_parameter(&"fill_color")
	var stress_color: Variant = (_row(hud, &"stress").get_node("Bar") as ColorRect).get_instance_shader_parameter(&"fill_color")
	_check(sleep_color is Color and stress_color is Color and not (sleep_color as Color).is_equal_approx(stress_color as Color),
		"rows carry distinct per-instance fill_color values")
	# Idle icons (no debuff, no cap, no pulse/beat change) should not redraw every frame.
	var sleep_icon: Control = _row(hud, &"sleep").get_node("Icon")
	await process_frame
	var redraws_before: int = sleep_icon.get_redraw_count()
	for i in 10:
		await process_frame
	_check(sleep_icon.get_redraw_count() == redraws_before,
		"idle bar icon performs 0 redraws across 10 frames (got %d)" % (sleep_icon.get_redraw_count() - redraws_before))
	hud.free()


func _labels_shown(hud: Control, bar_id: StringName) -> bool:
	var row: Control = _row(hud, bar_id)
	return row.get_node("Bar/Name").is_visible_in_tree() and row.get_node("Bar/Percent").is_visible_in_tree()


func _test_bar_labels() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	hud.style.bar_labels_seconds = 0.3
	var names: Dictionary = {&"dopamine": "Dopamina", &"sleep": "Sueño", &"stress": "Estrés", &"rumination": "Elucubración"}
	hud.set_bar_value(&"dopamine", 0.04)
	hud.set_bar_value(&"sleep", 0.5)
	await process_frame
	_check(_labels_shown(hud, &"sleep") and not _labels_shown(hud, &"stress"), "a change of 10 points or more shows that bar's labels only")
	_check(_row(hud, &"sleep").get_node("Bar/Name").text == names[&"sleep"] and _row(hud, &"sleep").get_percent_text() == "50%", "the labels carry the name and the percentage")
	_check(not _labels_shown(hud, &"dopamine"), "a change below 10 points shows nothing")
	hud.set_bar_value(&"dopamine", 0.08)
	hud.set_bar_value(&"dopamine", 0.12)
	hud.set_bar_value(&"dopamine", 0.16)
	await process_frame
	_check(_labels_shown(hud, &"dopamine"), "small changes add up to 10 points")
	await create_timer(0.6).timeout
	_check(not _labels_shown(hud, &"sleep") and not _labels_shown(hud, &"dopamine"), "the labels hide after the time")
	hud.set_bar_labels_mode(hud.BarLabelsMode.ALWAYS)
	await process_frame
	var all_shown: bool = true
	for bar_id: StringName in ROWS:
		all_shown = all_shown and _labels_shown(hud, bar_id)
	_check(all_shown, "the always-on mode shows every bar's labels")
	await create_timer(0.5).timeout
	_check(_labels_shown(hud, &"stress"), "the always-on mode does not time out")
	hud.set_bar_labels_mode(hud.BarLabelsMode.ON_CHANGE)
	await process_frame
	_check(not _labels_shown(hud, &"stress"), "back to the on-change mode hides them")
	hud.set_bar_labels_held(true)
	await process_frame
	_check(_labels_shown(hud, &"rumination") and _labels_shown(hud, &"sleep"), "holding the details (inventory open) shows them")
	hud.set_bar_labels_held(false)
	await process_frame
	_check(not _labels_shown(hud, &"rumination"), "releasing the details hides them")
	# They fit inside the bar next to the badge.
	hud.set_bar_labels_mode(hud.BarLabelsMode.ALWAYS)
	hud.set_bar_value(&"rumination", 1.0)
	await process_frame
	await process_frame
	for bar_id: StringName in ROWS:
		var row: Control = _row(hud, bar_id)
		var bar_rect: Rect2 = row.get_node("Bar").get_global_rect()
		var label: Label = row.get_node("Bar/Name")
		_check(label.size.x + 0.5 >= label.get_minimum_size().x, "%s: the name fits (%s vs %s)" % [bar_id, label.size.x, label.get_minimum_size().x])
		_check(bar_rect.encloses(label.get_global_rect()), "%s: the name stays inside the bar" % bar_id)
	hud.free()


func _test_alert_glyph() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	hud.style.bar_labels_seconds = 0.1
	for bar_id: StringName in [&"sleep", &"stress"]:
		var row: Control = _row(hud, bar_id)
		_check(not row.is_alert_glyph_shown(), "%s: no glyph below the threshold" % bar_id)
		hud.set_bar_value(bar_id, hud.style.danger_alert_start + 0.05)
		_check(row.is_alert_glyph_shown() and row.get_node("Bar/AlertGlyph").text == "!", "%s: a glyph above the threshold" % bar_id)
		hud.style.bar_labels_seconds = 0.1
		hud.set_bar_value(bar_id, 0.8)
		await create_timer(0.3).timeout
		_check(row.is_alert_glyph_shown() and not _labels_shown(hud, bar_id), "%s: the glyph stays once the labels are gone" % bar_id)
		hud.set_bar_value(bar_id, 0.2)
		_check(not row.is_alert_glyph_shown(), "%s: the glyph goes away below the threshold" % bar_id)
	hud.set_bar_value(&"dopamine", 1.0)
	hud.set_bar_value(&"rumination", 1.0)
	_check(not _row(hud, &"dopamine").is_alert_glyph_shown() and not _row(hud, &"rumination").is_alert_glyph_shown(), "good-high and non-danger bars never show the glyph")
	hud.free()


func _test_icon_reactivity() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	var icons: Dictionary = {}
	for bar_id: StringName in ROWS:
		icons[bar_id] = _row(hud, bar_id).get_node("Icon")
	for value: float in [0.1, 0.5, 0.9, 1.0]:
		for bar_id: StringName in ROWS:
			hud.set_bar_value(bar_id, value)
			_check(is_equal_approx(icons[bar_id].level, value), "%s icon follows the bar at %d %%" % [bar_id, value * 100])
	hud.set_bar_value(&"dopamine", 0.05)
	var low: float = icons[&"dopamine"].get_brightness()
	hud.set_bar_value(&"dopamine", 1.0)
	_check(low == 1.0 and icons[&"dopamine"].get_brightness() == 1.0, "the icon keeps full brightness at any level")
	_check(icons[&"dopamine"].get_glow() == 1.0, "a full bar glows")
	hud.set_bar_value(&"dopamine", 0.5)
	_check(icons[&"dopamine"].get_glow() == 0.0, "half a bar does not glow")
	icons[&"stress"].beat = 0.0
	_check(icons[&"stress"].get_grow() == 1.0, "the icon rests while its bar rests")
	icons[&"stress"].beat = 1.0
	_check(icons[&"stress"].get_grow() > 1.05, "the icon grows with its bar's beat (team, 7/12)")
	hud.free()


func _test_debuff() -> void:
	var hud: Control = await _make_hud()
	var row: Control = _row(hud, &"sleep")
	_check(not hud.is_bar_debuffed(&"sleep") and row.get_debuff_strength() == 0.0, "no debuff by default")
	hud.set_bar_debuff(&"sleep", true)
	_check(hud.is_bar_debuffed(&"sleep") and row.is_debuffed(), "set_bar_debuff marks the bar")
	await create_timer(0.6).timeout
	_check(is_equal_approx(row.get_debuff_strength(), 1.0), "the debuff fades in (%.2f)" % row.get_debuff_strength())
	_check(is_equal_approx(row.get_node("Icon").debuff, 1.0), "the icon shows the debuff badge")
	_check(is_equal_approx(row.get_bar_shader_parameter(&"debuff"), 1.0), "the bar draws the debuff")
	_check(not hud.is_bar_debuffed(&"stress") and _row(hud, &"stress").get_debuff_strength() == 0.0, "other bars are not debuffed")
	hud.set_bar_debuff(&"sleep", true, 0.4)
	await create_timer(0.6).timeout
	_check(is_equal_approx(row.get_debuff_strength(), 0.4), "the strength scales the debuff")
	hud.set_bar_debuff(&"sleep", false)
	await create_timer(0.6).timeout
	_check(not hud.is_bar_debuffed(&"sleep") and row.get_debuff_strength() == 0.0, "the debuff fades out")
	hud.set_bar_debuff(&"hunger", true)
	_check(not hud.is_bar_debuffed(&"hunger"), "unknown bar ids are ignored")
	var early: Control = HudScene.instantiate()
	early.set_bar_debuff(&"stress", true)
	root.add_child(early)
	await process_frame
	_check(_row(early, &"stress").is_debuffed(), "a debuff set before ready is shown")
	early.free()
	hud.free()


func _test_capacity() -> void:
	var hud: Control = await _make_hud()
	var row: Control = _row(hud, &"sleep")
	_check(not row.is_capped() and is_equal_approx(hud.get_bar_capacity(&"sleep"), 1.0), "no limit by default")
	hud.set_bar_capacity(&"sleep", 0.6)
	_check(row.is_capped() and is_equal_approx(hud.get_bar_capacity(&"sleep"), 0.6), "set_bar_capacity caps the bar")
	await create_timer(0.9).timeout
	var cap_param: float = row.get_bar_shader_parameter(&"capacity")
	_check(is_equal_approx(cap_param, 0.6), "the limit slides to 60 %% (%.2f)" % cap_param)
	_check(row.get_node("Icon").capped, "the icon shows the padlock")
	hud.set_bar_debuff(&"sleep", true)
	_check(row.is_capped() and row.is_debuffed(), "drain and cap can be on together")
	hud.set_bar_capacity(&"sleep", 1.0)
	await create_timer(0.9).timeout
	_check(not row.is_capped() and not row.get_node("Icon").capped, "capacity 1 removes the limit")
	hud.queue_free()


## Near-empty levels must load and draw without engine errors (the old icon clip
## produced an "Invalid polygon data" line, which tools/validate_godot.py treats as a
## failure). The engine only prints that error, so that validator is the assertion.
func _test_near_empty_levels_draw() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	for value: float in [0.00001, 0.00003, 0.00005, 0.00008, 0.0001, 0.0005, 0.001]:
		for bar_id: StringName in ROWS:
			hud.set_bar_value(bar_id, value)
		await process_frame
	_check(is_equal_approx(_row(hud, &"sleep").get_node("Icon").level, 0.001), "the icon follows a near-empty bar")
	hud.free()


## T-202 (P01-008): a bar icon only redraws while something about it changes. Rows push
## their live state every frame, and the icon must ignore a push that changes nothing.
func _test_idle_icons_do_not_redraw() -> void:
	var hud: Control = await _make_hud()
	hud.style.transition_duration = 0.0
	# Still HUD: nothing moves, so no icon may redraw.
	hud.style.reduce_motion = true
	for bar_id: StringName in ROWS:
		hud.set_bar_value(bar_id, 0.3)
	for _i in 5:
		await process_frame
	var still: Dictionary = _count_icon_draws(hud)
	for _i in 30:
		await process_frame
	for bar_id: StringName in ROWS:
		_check(still[bar_id][0] == 0, "reduce_motion: the %s icon does not redraw over 30 idle frames (%d)" % [bar_id, still[bar_id][0]])
	# Motion on, but sleep and rumination have no icon animation at a calm level, and the
	# stress icon only throbs once its bar passes the pulse start.
	hud.style.reduce_motion = false
	hud.set_bar_value(&"stress", 0.2)
	for _i in 5:
		await process_frame
	var calm: Dictionary = _count_icon_draws(hud)
	for _i in 30:
		await process_frame
	for bar_id: StringName in [&"sleep", &"rumination", &"stress"]:
		_check(calm[bar_id][0] == 0, "%s: a calm icon does not redraw over 30 idle frames (%d)" % [bar_id, calm[bar_id][0]])
	# A debuff badge blinks: that one keeps drawing.
	hud.set_bar_debuff(&"sleep", true)
	for _i in 10:
		await process_frame
	var blinking: Dictionary = _count_icon_draws(hud)
	for _i in 10:
		await process_frame
	_check(blinking[&"sleep"][0] >= 5, "a debuffed icon keeps animating its badge (%d redraws)" % blinking[&"sleep"][0])
	hud.free()


## Counts the draws of every row's icon from now on: {bar_id: [count]}.
func _count_icon_draws(hud: Control) -> Dictionary:
	var counters: Dictionary = {}
	for bar_id: StringName in ROWS:
		var counter: Array[int] = [0]
		counters[bar_id] = counter
		_row(hud, bar_id).get_node("Icon").draw.connect(func() -> void: counter[0] += 1)
	return counters


func _make_hud() -> Control:
	var hud: Control = HudScene.instantiate()
	hud.style = hud.style.duplicate()
	root.add_child(hud)
	await process_frame
	await process_frame
	return hud


func _row(hud: Control, bar_id: StringName) -> Control:
	return hud.get_node("Margin/Rows/" + ROWS[bar_id])


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
