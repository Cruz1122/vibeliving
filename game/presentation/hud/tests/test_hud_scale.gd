extends SceneTree
## Headless test for Hud.set_ui_scale (team decision of 1/12: the HUD was too invasive).
## Every HUD group scales from its own corner and nothing is cut or overlaps at
## 1920x1080, 2520x1080 and 1920x1200 (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_scale.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]
const CONSUMABLE_IDS: Array[StringName] = [&"papas", &"speedmin"]
## El Aserrador covers the bottom 26.7 % of the screen during meetings.
const SAWING_STRIP_RATIO: float = 0.267
const EDGE_MARGIN: float = 24.0

var _failures: int = 0


func _initialize() -> void:
	await _test_api()
	await _test_scale_before_ready()
	await _test_quick_slot_font_floor()
	for container_size in SIZES:
		var hud: Control = HudScene.instantiate()
		var scales: Array[float] = [hud.style.ui_scale_min, 0.8, 1.0, 1.25, hud.style.ui_scale_max]
		hud.free()
		for ui_scale in scales:
			await _test_layout(container_size, ui_scale)
	await _test_proportional()
	await _test_notice_placement_once_per_frame()
	if _failures == 0:
		print("PASS test_hud_scale")
	quit(1 if _failures > 0 else 0)


## T-312 C-9: the quick slot texts never fall under 14 px on screen, whatever the HUD scale.
func _test_quick_slot_font_floor() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	for ui_scale: float in [0.8, 1.0, 1.25]:
		hud.set_ui_scale(ui_scale)
		await process_frame
		for slot_id: StringName in hud.get_quick_slot_ids():
			var slot: Control = hud.get_node("QuickAccess").get_slot(slot_id)
			for entry: Array in [["name", slot.get_name_font_size()], ["count", slot.get_count_font_size()], ["number", slot.get_number_font_size()]]:
				var on_screen: float = float(entry[1]) * ui_scale
				_check(on_screen >= 14.0 - 0.001, "%s %s font is %.1f px at scale %.2f (min 14)" % [slot_id, entry[0], on_screen, ui_scale])
	hud.set_ui_scale(1.0)
	await process_frame
	var any_slot: Control = hud.get_node("QuickAccess").get_slot(hud.get_quick_slot_ids()[0])
	_check(any_slot.get_name_font_size() == 18 and any_slot.get_count_font_size() == 16 and any_slot.get_number_font_size() == 15,
		"at scale 1 the authored sizes stay")
	hud.free()


func _test_api() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	var low: float = hud.style.ui_scale_min
	var high: float = hud.style.ui_scale_max
	_check(is_equal_approx(low, 0.8) and high >= 1.25 and high > 1.0, "the scale range covers 0.8-1.25 (%.2f-%.2f)" % [low, high])
	_check(is_equal_approx(hud.get_ui_scale(), 1.0), "the HUD starts at scale 1")
	hud.set_ui_scale(0.8)
	_check(is_equal_approx(hud.get_ui_scale(), 0.8), "the scale is stored")
	hud.set_ui_scale(0.1)
	_check(is_equal_approx(hud.get_ui_scale(), low), "a scale below the range is clamped")
	hud.set_ui_scale(9.0)
	_check(is_equal_approx(hud.get_ui_scale(), high), "a scale above the range is clamped")
	hud.set_ui_scale(NAN)
	_check(is_equal_approx(hud.get_ui_scale(), high), "NaN is ignored")
	hud.set_ui_scale(0.85)
	for path: String in ["Margin", "BalancePill", "LockNotice", "QuickAccess"]:
		_check((hud.get_node(path) as Control).scale.is_equal_approx(Vector2(0.85, 0.85)), "%s follows the scale" % path)
	_check(hud.get_node("DopamineAura").scale == Vector2.ONE, "the full-screen effect does not scale")
	hud.free()


func _test_scale_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_ui_scale(0.9)
	root.add_child(hud)
	await process_frame
	_check(is_equal_approx(hud.get_ui_scale(), 0.9) and (hud.get_node("Margin") as Control).scale.is_equal_approx(Vector2(0.9, 0.9)), "a scale set before ready is applied")
	hud.free()


func _test_layout(container_size: Vector2, ui_scale: float) -> void:
	var box := Control.new()
	box.size = container_size
	root.add_child(box)
	var hud: Control = HudScene.instantiate()
	box.add_child(hud)
	# Worst case: longest texts, notice shown, a slot selected.
	hud.set_balance(-1234567)
	hud.set_time(23, 59)
	hud.set_day_locked(true)
	for slot_id in CONSUMABLE_IDS:
		hud.set_quick_slot_count(slot_id, 99)
	hud.set_selected_quick_slot(&"speedmin")
	hud.set_ui_scale(ui_scale)
	await process_frame
	await process_frame
	var tag: String = "%dx%d @ %.2f: " % [container_size.x, container_size.y, ui_scale]
	var screen := Rect2(Vector2.ZERO, container_size)
	var bars: Rect2 = _rect(hud, "Margin/Rows")
	var balance: Rect2 = _rect(hud, "BalancePill")
	var notice: Rect2 = _rect(hud, "LockNotice")
	var quick: Rect2 = hud.get_node("QuickAccess").get_content_rect()
	var parts: Dictionary[String, Rect2] = {"bars": bars, "balance": balance, "notice": notice, "quick": quick}
	for part_name in parts:
		_check(screen.encloses(parts[part_name]), tag + "%s inside the screen %s" % [part_name, parts[part_name]])
	var names: Array[String] = parts.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			_check(not parts[names[i]].intersects(parts[names[j]]), tag + "%s does not touch %s" % [names[i], names[j]])

	# Anchored to their corners.
	var margin: float = EDGE_MARGIN * ui_scale
	_check(bars.position.distance_to(Vector2(margin, margin)) < 1.0, tag + "the bars keep the top left corner %s" % bars.position)
	_check(absf(balance.end.x - (container_size.x - EDGE_MARGIN)) < 1.0 and absf(balance.position.y - EDGE_MARGIN) < 1.0, tag + "the balance keeps the top right corner")
	_check(absf(quick.get_center().x - container_size.x * 0.5) < 1.0, tag + "the quick access stays centered")
	_check(absf(container_size.y - quick.end.y - EDGE_MARGIN * ui_scale) < 1.5, tag + "the quick access keeps the bottom edge")
	_check(absf(notice.get_center().x - container_size.x * 0.5) < 1.0, tag + "the notice stays centered")
	var strip := Rect2(0.0, container_size.y * (1.0 - SAWING_STRIP_RATIO), container_size.x, container_size.y * SAWING_STRIP_RATIO)
	_check(strip.encloses(quick), tag + "the quick access stays inside the El Aserrador strip")
	for part_name: String in ["bars", "balance", "notice"]:
		_check(not strip.intersects(parts[part_name]), tag + "%s stays out of the El Aserrador strip" % part_name)
	for label: Label in _labels(hud):
		_check(label.size.x + 0.5 >= label.get_minimum_size().x, tag + "'%s' fits" % label.text)
	box.free()


func _test_proportional() -> void:
	var sizes: Dictionary = {}
	for ui_scale: float in [1.0, 0.8]:
		var box := Control.new()
		box.size = Vector2(1920, 1080)
		root.add_child(box)
		var hud: Control = HudScene.instantiate()
		box.add_child(hud)
		hud.set_balance(-80)
		hud.set_ui_scale(ui_scale)
		await process_frame
		await process_frame
		sizes[ui_scale] = [_rect(hud, "Margin/Rows").size, _rect(hud, "BalancePill").size, hud.get_node("QuickAccess").get_content_rect().size]
		box.free()
	for i in 3:
		var big: Vector2 = sizes[1.0][i]
		var small: Vector2 = sizes[0.8][i]
		_check(small.is_equal_approx(big * 0.8), "group %d shrinks to 80%% (%s vs %s)" % [i, small, big])


## A resize of any group used to re-enter the placement chain; one event notice must
## lay the notices out at most once per frame, and settle (A12-016).
func _test_notice_placement_once_per_frame() -> void:
	var box := Control.new()
	box.size = Vector2(1920, 1080)
	root.add_child(box)
	var hud: Control = HudScene.instantiate()
	box.add_child(hud)
	hud.set_ui_scale(1.25)
	hud.set_balance(-1234567)
	await process_frame
	await process_frame
	var detail: String = "Marta no vendrá hoy; vuelve mañana por la mañana y deja sus tareas pendientes para el resto del equipo."
	var per_frame: Array[int] = []
	var before: int = hud.get_notice_placement_count()
	hud.show_event_started(&"employee_absence", detail)
	for i in 4:
		await process_frame
		var now: int = hud.get_notice_placement_count()
		per_frame.append(now - before)
		before = now
	for count: int in per_frame:
		_check(count <= 1, "the notices are placed at most once per frame (%s)" % [per_frame])
	var settled: int = hud.get_notice_placement_count()
	await process_frame
	await process_frame
	_check(hud.get_notice_placement_count() == settled, "placement settles after the event notice appears (%d -> %d)" % [settled, hud.get_notice_placement_count()])
	box.free()


func _rect(hud: Control, path: String) -> Rect2:
	return (hud.get_node(path) as Control).get_global_rect()


func _labels(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	for child in node.find_children("*", "Label", true, false):
		if (child as Label).is_visible_in_tree():
			found.append(child as Label)
	return found


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
