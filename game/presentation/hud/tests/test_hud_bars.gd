extends SceneTree
## Headless test for the compact HUD bars (team redesign, 12/12): no names or percentages,
## the bars start at the left with the stat icon on their left end, the icons react to
## the fill level (fill from the bottom, dim when low, glow near 100 %, stress agitation,
## sleep droop) and keep their approved colours, and set_bar_debuff shows a debuff on a
## bar and a badge on its icon (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_bars.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const ROWS: Dictionary = {&"dopamine": "DopamineRow", &"sleep": "SleepRow", &"stress": "StressRow", &"rumination": "RuminationRow"}

var _failures: int = 0


func _initialize() -> void:
	await _test_layout()
	await _test_icon_reactivity()
	await _test_debuff()
	if _failures == 0:
		print("PASS test_hud_bars")
	quit(1 if _failures > 0 else 0)


func _test_layout() -> void:
	var hud: Control = await _make_hud()
	for bar_id: StringName in ROWS:
		var row: Control = _row(hud, bar_id)
		var icon: Control = row.get_node("Icon")
		var bar: Control = row.get_node("Bar")
		_check(not row.get_node("Name").visible and not row.get_node("Bar/Percent").visible, "%s: no name and no percentage" % bar_id)
		_check(icon.get_global_rect().position.x < 40.0 and bar.get_global_rect().position.x < 80.0, "%s: icon and bar sit all the way left" % bar_id)
		_check(icon.get_global_rect().intersects(bar.get_global_rect()) and icon.get_global_rect().position.x < bar.get_global_rect().position.x, "%s: the icon sits on the left end of the bar" % bar_id)
		_check(icon.color.is_equal_approx(Palette.BAR_COLORS[bar_id]), "%s: the icon keeps its approved colour" % bar_id)
		_check(icon.badge, "%s: the icon has its disc" % bar_id)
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
	var dim: float = icons[&"dopamine"].get_brightness()
	hud.set_bar_value(&"dopamine", 1.0)
	_check(dim < icons[&"dopamine"].get_brightness(), "a low level dims the icon (%.2f)" % dim)
	_check(icons[&"dopamine"].get_glow() == 1.0, "a full bar glows")
	hud.set_bar_value(&"dopamine", 0.5)
	_check(icons[&"dopamine"].get_glow() == 0.0, "half a bar does not glow")
	hud.set_bar_value(&"stress", 0.4)
	_check(icons[&"stress"].get_agitation() == 0.0, "calm stress icon at 40 %")
	hud.set_bar_value(&"stress", 0.98)
	_check(icons[&"stress"].get_agitation() > 0.9, "stress icon agitated near 100 %")
	hud.set_bar_value(&"sleep", 0.05)
	_check(icons[&"sleep"].get_droop() > 0.9, "sleep icon droops when low")
	hud.set_bar_value(&"sleep", 0.9)
	_check(icons[&"sleep"].get_droop() == 0.0, "sleep icon stands up when full")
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
	var material: ShaderMaterial = row.get_node("Bar").material
	_check(is_equal_approx(material.get_shader_parameter(&"debuff"), 1.0), "the bar draws the debuff")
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
