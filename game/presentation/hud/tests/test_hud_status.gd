extends SceneTree
## Headless test for the HUD balance, day and time, 04:00 notice and quick access (#136)
## against docs/contracts/presentation_hud.md.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_status.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]
const CONSUMABLE_IDS: Array[StringName] = [&"papas", &"speedmin"]
## El Aserrador covers the bottom 26.7 % of the screen during meetings.
const SAWING_STRIP_RATIO: float = 0.267
const NEW_GAME_BALANCE: int = -80
const BALANCE_LABEL: String = "BalancePill/Row/Value"
const TIME_LABEL: String = "Margin/Rows/Status/Clock/Row/Time"
## Gap of the HUD groups to the screen edges at scale 1.
const EDGE_MARGIN: float = 24.0

var _failures: int = 0


## Mirrors the signals of docs/contracts/core_clock.md (#109).
class ClockDouble extends RefCounted:
	signal hour_changed(hour: int)
	signal day_changed(day: int)
	signal day_locked


func _initialize() -> void:
	await _test_balance()
	await _test_day_and_time()
	await _test_lock_notice()
	await _test_clock_and_day_end_cue()
	await _test_debt_marker()
	await _test_quick_slots()
	await _test_quick_input()
	await _test_quick_input_contexts()
	await _test_values_before_ready()
	await _test_employee_panel_experience_hours()
	for container_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		await _test_layout(container_size)
	await _test_playground()
	if _failures == 0:
		print("PASS test_hud_status")
	quit(1 if _failures > 0 else 0)


func _test_balance() -> void:
	var hud: Control = await _make_hud()
	var label: Label = hud.get_node(BALANCE_LABEL)
	_check(not label.text.contains("80") and not label.text.contains("0"), "no balance is shown before receiving one")
	hud.set_balance(NEW_GAME_BALANCE)
	_check(hud.get_balance() == NEW_GAME_BALANCE, "balance stored")
	_check(label.text == "−80 lucas", "a new game shows the minus sign (got '%s')" % label.text)
	hud.set_balance(0)
	_check(label.text == "0 lucas", "zero has no sign (got '%s')" % label.text)
	hud.set_balance(1250)
	_check(label.text == "1,25 palos", "amounts >= 1000 use palos (got '%s')" % label.text)
	hud.set_balance(-1234567)
	_check(label.text == "−1.234,567 palos", "a large debt keeps the minus sign and palos scale (got '%s')" % label.text)
	# Shared palette of 2/12: a warning is told by the text, not by red or pink.
	_check(label.get_theme_color(&"font_color") == Palette.TEXT_MUTED, "a debt uses the muted text color, not red (%s)" % label.get_theme_color(&"font_color"))
	var icon: Control = hud.get_node("BalancePill/Row/Shape/Icon")
	_check(icon.kind == icon.Kind.BILL, "the balance icon is a bill, not a coin")
	# Quick access look: glass hexagon (the slot's own drawing), tinted green, white icon.
	var shape: Control = hud.get_node("BalancePill/Row/Shape")
	_check(shape.get_script() == QuickShape and shape.kind == QuickShape.Kind.HEXAGON, "the balance sits in a glass hexagon from the quick access drawing")
	hud.set_balance(1250)
	_check(shape.tint.g > shape.tint.r and shape.tint.g > shape.tint.b, "the glass is tinted green (got %s)" % shape.tint)
	_check(icon.color == Color.WHITE and icon.get_parent() == shape, "the banknote is a white line icon inside the hexagon")
	_check(shape.get_content_rect().encloses(Rect2(icon.position, icon.size)), "the icon stays inside the glass")
	hud.set_balance(-5)
	_check(shape.tint == Palette.TEXT_MUTED, "a debt tints the glass muted, not red (got %s)" % shape.tint)
	_check(not hud.get_node("Margin/Rows/Status").is_ancestor_of(label), "the balance no longer sits next to the clock")
	hud.free()


func _test_day_and_time() -> void:
	var hud: Control = await _make_hud()
	var time: Label = hud.get_node(TIME_LABEL)
	_check(not time.text.contains("08"), "no time before receiving it")

	# The GameClock signals connect straight to the HUD methods.
	var clock := ClockDouble.new()
	clock.hour_changed.connect(hud.set_time)
	clock.day_changed.connect(hud.set_day)
	clock.day_locked.connect(hud.set_day_locked.bind(true))
	hud.set_day(1)
	hud.set_time(8, 0)
	_check(hud.get_day() == 1, "day stored")
	_check(_day_shown(hud).is_empty(), "the day is not shown (decision of 1/12): %s" % [_day_shown(hud)])
	_check(time.text == "08:00", "hour shown with two digits (got '%s')" % time.text)
	clock.hour_changed.emit(9)
	_check(time.text == "09:00", "the hour advances with hour_changed")
	hud.set_time(23, 45)
	_check(time.text == "23:45", "minutes shown")
	clock.hour_changed.emit(0)
	_check(time.text == "00:00", "midnight reads 00:00")
	clock.day_locked.emit()
	_check(hud.is_lock_notice_visible(), "day_locked shows the notice")
	clock.day_changed.emit(2)
	_check(hud.get_day() == 2 and _day_shown(hud).is_empty(), "sleeping changes the stored day, still not shown")

	# Rejected input keeps the previous value.
	hud.set_time(10, 30)
	hud.set_time(24, 0)
	hud.set_time(-1, 0)
	hud.set_time(10, 60)
	_check(time.text == "10:30", "a time outside 00:00-23:59 is ignored")
	hud.set_day(0)
	_check(hud.get_day() == 2, "a day below 1 is ignored")
	hud.free()


## UX-D3: the clock is on the HUD and a one-time cue warns before the 04:00 lock.
func _test_clock_and_day_end_cue() -> void:
	var hud: Control = await _make_hud()
	hud.style = hud.style.duplicate()
	hud.style.event_notice_seconds = 0.2
	hud.style.lock_notice_fade = 0.0
	var status: Control = hud.get_node("Margin/Rows/Status")
	hud.set_time(13, 20)
	await process_frame
	_check(status.is_visible_in_tree() and hud.get_node(TIME_LABEL).is_visible_in_tree() and hud.get_node(TIME_LABEL).text == "13:20", "the clock pill is visible and shows the hour")
	_check(hud.get_node("Margin/Rows").get_global_rect().encloses(status.get_global_rect()), "the clock pill sits inside the bars column")
	_check(hud._bars_rect().encloses(status.get_global_rect()), "the notices dodge the clock pill too")
	hud.set_time(2, 59)
	_check(not hud.is_event_notice_visible(), "no cue before 03:00")
	hud.set_time(3, 0)
	await process_frame
	_check(hud.is_event_notice_visible() and hud.get_event_notice_text().contains("Se acerca la hora límite"), "03:00 shows the time limit cue: %s" % hud.get_event_notice_text().c_escape())
	_check(hud.get_event_notice_text().contains("04:00") and hud.get_event_notice_text().contains("cama") and hud.get_event_notice_text().contains(" E."), "the cue says what to do: %s" % hud.get_event_notice_text().c_escape())
	await create_timer(0.5).timeout
	hud.set_time(3, 1)
	hud.set_time(3, 30)
	await process_frame
	_check(not hud.is_event_notice_visible(), "the cue is one-time")
	hud.set_time(9, 0)
	hud.set_time(2, 59)
	hud.set_time(3, 0)
	await process_frame
	_check(hud.is_event_notice_visible(), "the next night plays it again")
	await create_timer(0.5).timeout
	hud.set_time(2, 0)
	hud.set_time(4, 0)
	hud.set_time(9, 0)
	await process_frame
	_check(not hud.is_event_notice_visible(), "jumping past 03:00 (to the lock or to the morning) is not a crossing")
	hud.free()
	var loaded: Control = await _make_hud()
	loaded.set_time(3, 30)
	await process_frame
	_check(not loaded.is_event_notice_visible(), "a game loaded after 03:00 does not replay the cue")
	loaded.free()
	# P-27 review: a load into the same HUD (pause menu) jumps from 01:00 to 03:30.
	var reused: Control = await _make_hud()
	reused.set_time(1, 0)
	reused.set_time(3, 30)
	await process_frame
	_check(not reused.is_event_notice_visible(), "a load from 01:00 to 03:30 in the same HUD does not play the cue")
	reused.free()


## A12-014: a debt carries a glyph and the word «deuda», not only a minus sign and a colour.
func _test_debt_marker() -> void:
	var hud: Control = await _make_hud()
	var pill: Control = hud.get_node("BalancePill")
	_check(not pill.is_debt_marked(), "no debt marker before a balance arrives")
	hud.set_balance(-80)
	await process_frame
	var tag: Control = pill.get_node("Row/DebtTag")
	_check(pill.is_debt_marked() and tag.is_visible_in_tree() and tag.get_node("Word").text == "deuda" and tag.get_node("Mark").is_visible_in_tree(), "a negative balance shows the glyph and the word «deuda»")
	hud.set_balance(0)
	_check(not pill.is_debt_marked(), "a zero balance is no debt")
	hud.set_balance(150)
	_check(not pill.is_debt_marked(), "a positive balance is no debt")
	hud.set_balance(-1)
	_check(pill.is_debt_marked(), "any negative balance is a debt")
	hud.free()


func _test_lock_notice() -> void:
	var hud: Control = await _make_hud()
	var notice: Control = hud.get_node("LockNotice")
	_check(not hud.is_lock_notice_visible() and not notice.visible, "no notice at start")
	hud.set_time(4, 0)
	_check(not hud.is_lock_notice_visible(), "the HUD does not decide the lock from the hour it shows")
	hud.set_day_locked(true)
	_check(hud.is_lock_notice_visible() and notice.visible, "the notice appears when the lock is received")
	_check(hud.get_lock_notice_text().contains("04:00"), "the notice names the hour it received")
	_check(hud.get_lock_notice_text().contains("Duerm") or hud.get_lock_notice_text().contains("dorm"), "the notice says that sleeping resumes")
	_check(hud.get_lock_notice_text().contains("cama") and hud.get_lock_notice_text().contains(" E "), "the notice says to sleep in the bed with the interact key: %s" % hud.get_lock_notice_text().c_escape())
	var notice_panel: StyleBoxFlat = notice.get_theme_stylebox(&"panel")
	_check(notice_panel.border_color == Palette.PANEL_BORDER and notice_panel.border_width_top <= 2, "the notice has the panel border, not a yellow one (%s, %d px)" % [notice_panel.border_color, notice_panel.border_width_top])
	_check(notice_panel.bg_color == Palette.PANEL, "the notice uses the panel color")
	_check((notice.get_node("Row/Icon") as Control).color == Palette.TEXT_MUTED, "the notice icon is not yellow")
	hud.set_day_locked(true)
	_check(notice.visible, "repeating the lock keeps the notice")
	await create_timer(0.4).timeout
	_check(is_equal_approx(notice.modulate.a, 1.0), "the notice ends fully opaque")
	hud.set_day_locked(false)
	_check(not notice.visible, "the notice goes away when the lock is released")

	var still: HudStyle = hud.style.duplicate()
	still.reduce_motion = true
	hud.style = still
	hud.set_day_locked(true)
	_check(is_equal_approx(notice.modulate.a, 1.0), "reduce_motion shows the notice without a fade")
	hud.free()


func _test_quick_slots() -> void:
	var hud: Control = await _make_hud()
	_check(hud.get_quick_slot_ids() == SLOT_IDS, "four quick slots in order")
	_check(hud.get_selected_quick_slot() == &"", "nothing is selected until it is received")
	var names: Array[String] = []
	for slot_id in SLOT_IDS:
		var slot: Node = _slot(hud, slot_id)
		names.append(slot.get_name_text())
		_check(slot.get_number_text() == str(SLOT_IDS.find(slot_id) + 1), "%s shows its key" % slot_id)
	_check(names == ["Celular", "Vaper", "Papas", "Speedmin"], "slots show their names")

	for i in CONSUMABLE_IDS.size():
		hud.set_quick_slot_count(CONSUMABLE_IDS[i], i + 3)
		_check(hud.get_quick_slot_count(CONSUMABLE_IDS[i]) == i + 3, "%s count stored" % CONSUMABLE_IDS[i])
		_check(_slot(hud, CONSUMABLE_IDS[i]).get_count_text() == "x%d" % (i + 3), "%s shows its units" % CONSUMABLE_IDS[i])
	hud.set_quick_slot_count(&"papas", 0)
	_check(_slot(hud, &"papas").get_count_text() == "x0", "an empty consumable still shows x0")
	hud.set_quick_slot_count(&"papas", -2)
	_check(_slot(hud, &"papas").get_count_text() == "x0", "a negative count is shown as x0")
	for tool_id: StringName in [&"phone", &"vaper"]:
		hud.set_quick_slot_count(tool_id, 4)
		_check(_slot(hud, tool_id).get_count_text() == "", "%s shows no units" % tool_id)
	hud.set_quick_slot_count(&"sandwich", 4)
	_check(hud.get_quick_slot_count(&"sandwich") == 0, "unknown slot ignored")

	hud.set_selected_quick_slot(&"papas")
	_check(hud.get_selected_quick_slot() == &"papas", "selection shown as received")
	_check(_selected_slots(hud) == [&"papas"], "exactly one slot is marked")
	await process_frame
	_check(_slot(hud, &"papas").size == _slot(hud, &"speedmin").size, "the selected slot cell keeps its size (%s vs %s)" % [_slot(hud, &"papas").size, _slot(hud, &"speedmin").size])
	_check(_slot(hud, &"papas").scale == Vector2.ONE, "the slot cell itself is not scaled (only its figure grows)")
	var picked: Node = _slot(hud, &"papas")
	var plain: Node = _slot(hud, &"speedmin")
	_check(picked.get_outline_color().a > plain.get_outline_color().a and picked.get_outline_width() == 2.0, "the selection is a stronger thin rim (%s, %.1f px)" % [picked.get_outline_color(), picked.get_outline_width()])
	_check(plain.get_outline_width() == picked.get_outline_width(), "the other slots keep an outline of the same width")
	_check(picked.get_fill_color().a > plain.get_fill_color().a and plain.get_fill_color().a < 0.35, "every figure is see-through glass, the selected one a bit denser")
	hud.set_selected_quick_slot(&"sandwich")
	_check(hud.get_selected_quick_slot() == &"papas", "unknown selection ignored")
	hud.set_selected_quick_slot(&"")
	_check(_selected_slots(hud).is_empty(), "an empty id clears the selection")
	hud.free()


func _test_quick_input() -> void:
	var hud: Control = await _make_hud()
	var requests: Array[StringName] = []
	hud.quick_slot_select_requested.connect(func(id: StringName) -> void: requests.append(id))

	_press_key(KEY_3)
	_check(requests == [&"papas"], "key 3 asks for the third slot")
	_check(hud.get_selected_quick_slot() == &"", "the view does not select by itself")

	requests.clear()
	hud.quick_slot_select_requested.connect(hud.set_selected_quick_slot)
	for i in SLOT_IDS.size():
		_press_key(KEY_1 + i)
		_check(hud.get_selected_quick_slot() == SLOT_IDS[i], "key %d selects %s" % [i + 1, SLOT_IDS[i]])
	_check(requests == SLOT_IDS, "one request per key")
	_press_key(KEY_5)
	_check(requests.size() == SLOT_IDS.size(), "key 5 has no slot")
	_press_key(KEY_7)
	_press_key(KEY_0)
	_check(requests.size() == SLOT_IDS.size(), "other keys do nothing")
	_press_key(KEY_1, true)
	_check(requests.size() == SLOT_IDS.size(), "key repeats do nothing")
	_press_key(KEY_1 + SLOT_IDS.size() - 1)
	_check(requests.size() == SLOT_IDS.size() + 1 and requests[-1] == SLOT_IDS[-1],
		"pressing the selected slot's key asks again so the composition can toggle it off")

	hud.set_selected_quick_slot(&"phone")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(hud.get_selected_quick_slot() == &"vaper", "wheel down goes to the next slot")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(hud.get_selected_quick_slot() == &"phone", "wheel up goes back")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(hud.get_selected_quick_slot() == &"speedmin", "the wheel wraps to the last slot")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(hud.get_selected_quick_slot() == &"phone", "the wheel wraps to the first slot")
	hud.get_node("QuickAccess/Input").wheel_wraps = false
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(hud.get_selected_quick_slot() == &"phone", "without wrap the wheel stops at the end")
	var before_wheel := requests.size()
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(requests.size() == before_wheel, "the wheel at an end never re-sends the selected slot")

	hud.get_node("QuickAccess/Input").wheel_wraps = true
	hud.set_selected_quick_slot(&"")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(hud.get_selected_quick_slot() == &"phone", "with no selection, wheel down starts at the first slot")
	hud.set_selected_quick_slot(&"")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(hud.get_selected_quick_slot() == &"speedmin", "with no selection, wheel up starts at the last slot")
	hud.free()


## CTL-011: one input event never drives two contexts.
func _test_quick_input_contexts() -> void:
	var hud: Control = await _make_hud()
	var requests: Array[StringName] = []
	hud.quick_slot_select_requested.connect(func(id: StringName) -> void: requests.append(id))

	_check(hud.is_quick_access_visible(), "quick access visible by default")
	hud.set_quick_access_visible(false)
	_check(not hud.get_node("QuickAccess").visible and not hud.is_quick_access_visible(), "quick access hidden on request")
	_press_key(KEY_2)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(requests.is_empty(), "a hidden quick access ignores input")
	_check(hud.get_node("Margin").visible, "hiding the quick access keeps bars, balance and time")
	hud.set_quick_access_visible(true)

	# The held phone hides the panels and keeps the screen effects. A quick access
	# hidden on request stays hidden when the panels come back.
	hud.set_bar_value(&"sleep", 0.9)
	hud.set_panels_visible(false)
	await process_frame
	_check(not hud.get_node("Margin").visible and not hud.get_node("BalancePill").visible
		and not hud.is_quick_access_visible(), "hidden panels hide bars, time, balance and quick access")
	_check(hud.get_node("SleepTint").visible, "hidden panels keep the sleep effect")
	_press_key(KEY_2)
	_check(requests.is_empty(), "hidden panels ignore the quick access keys")
	hud.set_quick_access_visible(false)
	hud.set_panels_visible(true)
	_check(hud.get_node("Margin").visible and hud.get_node("BalancePill").visible
		and not hud.is_quick_access_visible(), "the panels come back without the quick access hidden on request")
	hud.set_quick_access_visible(true)
	hud.set_bar_value(&"sleep", 0.0)

	hud.set_quick_access_input_enabled(false)
	_press_key(KEY_2)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(requests.is_empty() and hud.is_quick_access_visible(), "input can be disabled while it stays visible")
	hud.set_quick_access_input_enabled(true)
	_press_key(KEY_2)
	_check(requests == [&"vaper"], "input works again")

	requests.clear()
	hud.visible = false
	_press_key(KEY_3)
	_check(requests.is_empty(), "a hidden HUD ignores input")
	hud.visible = true

	# An event that another context already handled never reaches the quick access.
	var field := LineEdit.new()
	root.add_child(field)
	await process_frame
	field.grab_focus()
	await process_frame
	_press_key(KEY_3)
	_check(requests.is_empty(), "typing a digit in a text field does not change the slot")
	field.free()

	# The HUD never blocks the mouse of the world or of the screens below it.
	_check(_blocking_controls(hud).is_empty(), "HUD controls ignore the mouse: %s" % [_blocking_controls(hud)])
	hud.free()


func _test_values_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_balance(NEW_GAME_BALANCE)
	hud.set_day(3)
	hud.set_time(4, 0)
	hud.set_day_locked(true)
	hud.set_quick_slot_count(&"speedmin", 2)
	hud.set_selected_quick_slot(&"speedmin")
	hud.set_quick_access_visible(false)
	root.add_child(hud)
	await process_frame
	_check(hud.get_node(BALANCE_LABEL).text == "−80 lucas", "balance set before ready is shown")
	_check(hud.get_day() == 3, "day set before ready is stored")
	_check(hud.get_node(TIME_LABEL).text == "04:00", "time set before ready is shown")
	_check(hud.is_lock_notice_visible(), "lock set before ready is shown")
	_check(_slot(hud, &"speedmin").get_count_text() == "x2", "count set before ready is shown")
	_check(_selected_slots(hud) == [&"speedmin"], "selection set before ready is shown")
	_check(not hud.get_node("QuickAccess").visible, "visibility set before ready is kept")
	hud.free()


func _test_layout(container_size: Vector2) -> void:
	var box := Control.new()
	box.size = container_size
	root.add_child(box)
	var hud: Control = HudScene.instantiate()
	box.add_child(hud)
	hud.set_balance(-1234567)
	hud.set_day(365)
	hud.set_time(23, 59)
	hud.set_day_locked(true)
	for slot_id in CONSUMABLE_IDS:
		hud.set_quick_slot_count(slot_id, 99)
	hud.set_selected_quick_slot(&"speedmin")
	await process_frame
	await process_frame
	var tag: String = "%dx%d: " % [container_size.x, container_size.y]
	var screen := Rect2(Vector2.ZERO, container_size)
	var bars: Rect2 = _rect(hud, "Margin/Rows/DopamineRow").merge(_rect(hud, "Margin/Rows/RuminationRow"))
	var status: Rect2 = _rect(hud, "Margin/Rows/Status")
	var notice: Rect2 = _rect(hud, "LockNotice")
	var quick: Rect2 = hud.get_node("QuickAccess").get_content_rect()
	var balance: Rect2 = _rect(hud, "BalancePill")
	for part: Rect2 in [bars, status, notice, quick, balance]:
		_check(screen.encloses(part), tag + "%s inside the screen" % part)
	_check(hud.get_node("Margin/Rows/Status").visible, tag + "the clock is on the HUD (UX-D3)")
	_check(absf(balance.end.x - (container_size.x - EDGE_MARGIN)) < 1.0 and absf(balance.position.y - EDGE_MARGIN) < 1.0, tag + "the balance pill sits in the top right corner (%s)" % balance)
	_check(not balance.intersects(bars.merge(status)) and not balance.intersects(notice) and not balance.intersects(quick), tag + "the balance touches nothing else")
	_check(not notice.intersects(bars.merge(status)), tag + "the notice does not touch the bars or the status")
	_check(not quick.intersects(notice) and not quick.intersects(bars.merge(status)), tag + "the quick access touches nothing else")
	_check(absf(quick.get_center().x - container_size.x * 0.5) < 1.0, tag + "quick access centered")
	_check(absf(notice.get_center().x - container_size.x * 0.5) < 1.0, tag + "notice centered")
	# Known overlap, documented in the contract: R1 hides the quick access in meetings.
	var strip := Rect2(0.0, container_size.y * (1.0 - SAWING_STRIP_RATIO), container_size.x, container_size.y * SAWING_STRIP_RATIO)
	_check(strip.encloses(quick), tag + "the quick access lies wholly inside the El Aserrador strip, so hiding it clears the strip")
	_check(not strip.intersects(bars.merge(status)) and not strip.intersects(notice) and not strip.intersects(balance), tag + "nothing else enters the El Aserrador strip")
	# Labels are not cut off.
	for label: Label in _labels(hud):
		_check(label.size.x + 0.5 >= label.get_minimum_size().x, tag + "'%s' fits" % label.text)
	box.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	var list: Node = playground.get_node("StatusControls/List")
	var time: Label = hud.get_node(TIME_LABEL)
	_check(hud.get_balance() == NEW_GAME_BALANCE, "the playground sends the new game balance")
	list.get_node("BalanceSlider").value = 250.0
	_check(hud.get_balance() == 250, "the balance slider moves the HUD")
	_check(time.text == "08:00" and hud.get_day() == 1, "the playground starts on day 1 at 08:00")
	list.get_node("Buttons/HourButton").pressed.emit()
	_check(time.text == "09:00", "the hour advances")
	list.get_node("TimeSlider").value = list.get_node("TimeSlider").max_value
	_check(time.text == "04:00" and hud.is_lock_notice_visible(), "reaching 04:00 shows the notice")
	list.get_node("Buttons/HourButton").pressed.emit()
	_check(time.text == "04:00", "a locked stub clock does not move")
	list.get_node("Buttons/SleepButton").pressed.emit()
	_check(hud.get_day() == 2 and time.text == "08:00" and not hud.is_lock_notice_visible(), "sleeping starts the next day")
	_press_key(KEY_4)
	_check(hud.get_selected_quick_slot() == &"speedmin", "key 4 selects through the stub")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(hud.get_selected_quick_slot() == &"phone", "the wheel wraps to the first slot through the stub")
	var before: int = hud.get_quick_slot_count(&"papas")
	list.get_node("Counts/PapasMinus").pressed.emit()
	_check(hud.get_quick_slot_count(&"papas") == before - 1, "the stub lowers a count")
	list.get_node("QuickToggle").button_pressed = false
	_check(not hud.is_quick_access_visible(), "the playground can hide the quick access")
	playground.free()


func _test_employee_panel_experience_hours() -> void:
	var hud: Control = await _make_hud()
	var panel: Control = hud.get_node("EmployeePanel")
	var base: Dictionary = {
		"name": "Junior entusiasta #1",
		"role": &"development",
		"level": &"junior",
		"status": &"working",
		"salary": 150,
		"bars": {&"dopamine": 0.6, &"sleep": 0.2, &"stress": 0.3, &"rumination": 0.4},
	}
	for case_data: Dictionary in [
		{"value": 0.0, "text": "0 h", "max_fill": 0.01},
		{"value": 0.5, "text": "0.5 h", "max_fill": 0.05},
		{"value": 40.0, "text": "40 h", "min_fill": 0.99},
	]:
		var state := base.duplicate(true)
		state["experience"] = case_data["value"]
		hud.show_employee_panel(&"e1", state)
		await process_frame
		var row: Node = panel.find_child("Row_experience", true, false)
		_check(row != null, "employee panel has Row_experience")
		_check(row.get_percent_text() == case_data["text"],
			"experience %.1f formats as '%s' (got '%s')" % [case_data["value"], case_data["text"], row.get_percent_text()])
		if case_data.has("max_fill"):
			_check(float(row._shown) <= float(case_data["max_fill"]),
				"experience %.1f does not saturate bar fill (got %.3f)" % [case_data["value"], float(row._shown)])
		if case_data.has("min_fill"):
			_check(float(row._shown) >= float(case_data["min_fill"]),
				"experience %.1f fills bar to cap (got %.3f)" % [case_data["value"], float(row._shown)])
	hud.show_employee_panel(&"e1", base)
	await process_frame
	var missing_row: Node = panel.find_child("Row_experience", true, false)
	_check(missing_row.get_percent_text() == "—", "missing experience shows '—' (got '%s')" % missing_row.get_percent_text())
	hud.free()


func _make_hud() -> Control:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	return hud


## Visible labels that show a day ("Día ...").
func _day_shown(hud: Control) -> Array[String]:
	var found: Array[String] = []
	for label: Label in _labels(hud):
		if label.text.contains("Día"):
			found.append(label.text)
	return found


func _slot(hud: Control, slot_id: StringName) -> Node:
	return hud.get_node("QuickAccess").get_slot(slot_id)


func _selected_slots(hud: Control) -> Array:
	return SLOT_IDS.filter(func(id: StringName) -> bool: return _slot(hud, id).is_selected())


func _rect(hud: Control, path: String) -> Rect2:
	return (hud.get_node(path) as Control).get_global_rect()


func _labels(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	for child in node.find_children("*", "Label", true, false):
		if (child as Label).is_visible_in_tree():
			found.append(child as Label)
	return found


func _blocking_controls(hud: Control) -> Array[String]:
	var found: Array[String] = []
	for child in hud.find_children("*", "Control", true, false):
		if (child as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			found.append(str(hud.get_path_to(child)))
	return found


func _press_key(key: Key, echo: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.unicode = key
		event.pressed = pressed
		event.echo = echo and pressed
		root.push_input(event)


func _wheel(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = Vector2(5, 5)
		root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
