extends SceneTree
## Headless tests for #189 on the HUD: a notice for each unexpected event (CON-026) and
## the employee panel that E opens (EMP-007, WEL-001, EMP-011, EMP-012). The view
## decides no result.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_events.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const HUD_PATH := "res://game/presentation/hud/hud.tscn"
const PLAYGROUND_PATH := "res://game/presentation/hud/hud_events_playground.tscn"
const EVENTS: Array[StringName] = [&"ai_outage", &"employee_absence", &"requirements_change", &"connectivity"]
const STATE := {
	"name": "Ana Torres", "role": &"development", "level": &"intermediate", "status": &"working",
	"salary": 1300, "station_label": "Estación 2", "project_id": &"p1", "project_label": "Cliente · App",
	"projects": [{"id": &"p1", "label": "Cliente · App"}, {"id": &"p2", "label": "Tía Marta · Arepas"}],
	"bars": {&"dopamine": 0.42, &"sleep": 0.35, &"stress": 0.78, &"rumination": 0.6},
	"experience": 14.0, "quality_effect": -2,
}

var _failures: int = 0


func _initialize() -> void:
	await _test_each_event_notice()
	await _test_event_notice_queue()
	await _test_event_notice_detail_and_remount()
	await _test_event_end_and_unknown()
	await _test_event_notice_below_lock()
	await _test_panel_three_actions()
	await _test_panel_state()
	await _test_assign_waits_for_domain()
	await _test_fire_asks_and_waits()
	await _test_close()
	await _test_layouts()
	await _test_playground()
	await _test_palette()
	if _failures == 0:
		print("PASS test_hud_events")
	quit(0 if _failures == 0 else 1)


func _test_each_event_notice() -> void:
	var hud: Control = await _hud()
	hud.style = hud.style.duplicate()
	hud.style.event_notice_seconds = 1.0   # wide margins: the host runs loaded
	hud.style.lock_notice_fade = 0.0
	var titles: Array[String] = []
	for event_id in EVENTS:
		titles.append(hud.style.event_titles[event_id])
	# Back to back events queue: each one shows in its turn (A12-010).
	for event_id in EVENTS:
		hud.show_event_started(event_id, "detalle %s" % event_id)
	await create_timer(0.5).timeout   # the middle of the first notice
	for event_id in EVENTS:
		var title: String = hud.style.event_titles[event_id]
		_check(hud.is_event_notice_visible(), "%s shows a notice in its turn" % event_id)
		_check(hud.get_event_notice_text() == "%s\n%s\ndetalle %s" % [title, hud.style.event_bodies[event_id], event_id], "%s: title, line and the domain's detail: %s" % [event_id, hud.get_event_notice_text().c_escape()])
		await create_timer(1.0).timeout
	_check(hud.get_active_events() == EVENTS, "the four events go on at once")
	var chips: PackedStringArray = hud.get_event_chip_texts()
	await process_frame
	_check(hud.get_node("EventNotice").get_global_rect().position.y < 40.0, "the notice stays at the top: the chips under the clock do not push it down")
	_check(chips.size() == 4 and chips[0] == "%s · en curso · detalle ai_outage" % titles[0], "one chip per event under the clock: %s" % [chips])
	hud.free()


## A12-010: notices that arrive together show one after another in arrival order, an end
## does not cut a start that is still on screen, and a restored event shows only its chip.
func _test_event_notice_queue() -> void:
	var hud: Control = await _hud()
	hud.style = hud.style.duplicate()
	hud.style.event_notice_seconds = 1.0
	hud.style.event_end_seconds = 1.0
	hud.style.lock_notice_fade = 0.0
	hud.show_event_started(&"ai_outage", "uno")
	hud.show_event_started(&"connectivity", "dos")
	hud.show_event_ended(&"ai_outage")
	await process_frame
	_check(hud.get_event_notice_text().contains("uno") and hud.get_node("EventNotice").get_queued_count() == 2, "the first notice shows first and two wait: %s" % hud.get_event_notice_text().c_escape())
	await create_timer(1.5).timeout
	_check(hud.get_event_notice_text().contains("dos"), "the second shows next: %s" % hud.get_event_notice_text().c_escape())
	await create_timer(1.0).timeout
	_check(hud.get_event_notice_text().begins_with("Se acabó: Se cayó la IA"), "the end shows last, it did not cut the starts: %s" % hud.get_event_notice_text().c_escape())
	await create_timer(1.0).timeout
	_check(not hud.is_event_notice_visible() and hud.get_node("EventNotice").get_queued_count() == 0, "the queue empties")
	# A repeated start refreshes the one on screen instead of queueing a copy.
	hud.show_event_started(&"requirements_change", "primero")
	hud.show_event_started(&"requirements_change", "segundo")
	await process_frame
	_check(hud.get_node("EventNotice").get_queued_count() == 0 and hud.get_event_notice_text().contains("segundo"), "a repeated start only refreshes the detail")
	await create_timer(0.4).timeout
	# The queue is bounded.
	hud.style.event_notice_queue_max = 2
	for id in [&"ai_outage", &"employee_absence", &"requirements_change", &"connectivity", &"power_cut"]:
		hud.show_event_started(id)
	await process_frame
	_check(hud.get_node("EventNotice").get_queued_count() <= 2, "the queue keeps at most event_notice_queue_max notices")
	hud.free()
	# Replays on load are chip-only.
	var loaded: Control = await _hud()
	loaded.restore_event(&"ai_outage", "desde antes")
	await process_frame
	_check(not loaded.is_event_notice_visible() and loaded.get_active_events() == [&"ai_outage"] and loaded.get_event_chip_texts().size() == 1, "a restored event shows its chip and no notice")
	loaded.free()


## P-27 review: a remount mid-notice does not leave the queue stuck (the tween is bound
## to the node and pauses), and the urgent 03:00 cue jumps the queue and survives the cap.
func _test_event_notice_detail_and_remount() -> void:
	var hud: Control = await _hud()
	hud.style = hud.style.duplicate()
	hud.style.event_notice_seconds = 1.0
	hud.style.lock_notice_fade = 0.0
	var notice: Node = hud.get_node("EventNotice")
	hud.show_event_started(&"ai_outage", "uno")
	hud.show_event_started(&"connectivity", "dos")
	await process_frame
	var parent: Node = notice.get_parent()
	parent.remove_child(notice)
	parent.add_child(notice)
	await process_frame
	_check(notice.visible and hud.get_event_notice_text().contains("uno"), "a remount keeps the notice on screen: %s" % hud.get_event_notice_text().c_escape())
	await create_timer(1.5).timeout
	_check(hud.get_event_notice_text().contains("dos"), "the queue keeps moving after the remount: %s" % hud.get_event_notice_text().c_escape())
	hud.free()
	var first: Control = await _hud()
	first.style = first.style.duplicate()
	first.style.event_notice_queue_max = 2
	first.style.event_notice_seconds = 1.0
	first.style.lock_notice_fade = 0.0
	first.show_event_started(&"ai_outage", "uno")
	first.show_event_started(&"connectivity", "dos")
	first.set_time(2, 0)
	first.set_time(3, 0)
	first.show_event_started(&"requirements_change", "tres")
	first.show_event_started(&"power_cut", "cuatro")
	await create_timer(1.5).timeout
	_check(first.get_event_notice_text().begins_with(first.style.day_end_cue_title), "the 03:00 cue jumps the queue and is not dropped by the cap: %s" % first.get_event_notice_text().c_escape())
	first.free()


func _test_event_end_and_unknown() -> void:
	var hud: Control = await _hud()
	hud.style = hud.style.duplicate()
	hud.style.event_notice_seconds = 1.0
	hud.style.event_end_seconds = 0.5
	hud.style.lock_notice_fade = 0.0
	hud.show_event_started(&"connectivity")
	await process_frame
	await create_timer(1.3).timeout
	_check(not hud.is_event_notice_visible(), "the start notice goes away by itself")
	_check(hud.get_active_events() == [&"connectivity"], "the event goes on until the domain ends it")
	hud.show_event_ended(&"connectivity")
	await process_frame
	_check(hud.is_event_notice_visible() and hud.get_event_notice_text().begins_with("Se acabó: Problemas de conexión"), "the end is announced: %s" % hud.get_event_notice_text().c_escape())
	_check(hud.get_active_events().is_empty() and hud.get_event_chip_texts().is_empty(), "the chip goes away when it ends")
	hud.show_event_ended(&"connectivity")   # warning, ignored
	hud.show_event_started(&"power_cut")
	await create_timer(1.0).timeout   # it waits for the end notice, then shows
	_check(hud.get_event_notice_text().begins_with("Suceso inesperado"), "an unknown event still shows a generic notice")
	hud.free()


func _test_event_notice_below_lock() -> void:
	var hud: Control = await _hud()
	hud.set_day_locked(true)
	hud.show_event_started(&"ai_outage")
	await process_frame
	await process_frame
	var lock: Rect2 = hud.get_node("LockNotice").get_global_rect()
	var notice: Rect2 = hud.get_node("EventNotice").get_global_rect()
	_check(not lock.intersects(notice) and notice.position.y >= lock.end.y, "the event notice goes below the 04:00 notice")
	hud.free()


func _test_panel_three_actions() -> void:
	var hud: Control = await _hud()
	_check(not hud.is_employee_panel_open(), "the panel starts closed")
	hud.show_employee_panel(&"e1", STATE)
	await process_frame
	var panel: Control = hud.get_node("EmployeePanel")
	_check(hud.is_employee_panel_open() and hud.get_employee_panel_id() == &"e1", "E on an employee opens the panel")
	for tab in [["Tab_state", "Estado"], ["Tab_assign", "Asignar tarea"], ["Tab_fire", "Despedir"]]:
		var button: Button = panel.find_child(tab[0], true, false)
		_check(button != null and button.text == tab[1] and button.is_visible_in_tree() and not button.disabled, "the panel offers '%s'" % tab[1])
	_check(_visible(panel, "Page_state") and not _visible(panel, "Page_assign"), "it opens on Estado")
	_check(panel.mouse_filter == Control.MOUSE_FILTER_STOP and (panel.find_child("Tab_assign", true, false) as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "the open panel takes the clicks over it")
	hud.close_employee_panel()
	var blocking: Array = hud.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	_check(blocking.is_empty(), "closed, nothing of the HUD takes the mouse: %s" % [blocking])
	hud.free()


func _test_panel_state() -> void:
	var hud: Control = await _hud()
	hud.show_employee_panel(&"e1", STATE)
	await process_frame
	var panel: Control = hud.get_node("EmployeePanel")
	_check(_has_text(panel, "Ana Torres") and _has_text(panel, "Desarrollo · Intermedio") and _has_text(panel, "Trabajando"), "name, role, level and status in text")
	var expected := {&"dopamine": ["Dopamina", "42%"], &"sleep": ["Sueño", "35%"], &"stress": ["Estrés", "78%"], &"rumination": ["Elucubración", "60%"], &"experience": ["Experiencia", "14 h"]}
	for key in expected:
		var row: Node = panel.find_child("Row_%s" % key, true, false)
		_check(row != null and row.get_node("Name").text == expected[key][0] and row.get_percent_text() == expected[key][1], "%s shows %s" % [expected[key][0], expected[key][1]])
	var stress: Node = panel.find_child("Row_stress", true, false)
	_check(stress.get_current_fill_color() == hud.get_node("Margin/Rows/StressRow").fill_color, "stress keeps the HUD's orange at 78 %, never red")
	_check(_has_text(panel, "Estación: Estación 2") and _has_text(panel, "Proyecto: Cliente · App") and _has_text(panel, "Salario: 1,3 palos/día"), "station, project and salary in palos")
	_check(_has_text(panel, "Calidad del proyecto en su última jornada: −2"), "the last effect on quality, as received")
	var unknown: Dictionary = {"name": "Sin datos"}
	hud.show_employee_panel(&"e3", unknown)
	await process_frame
	_check(panel.find_child("Row_stress", true, false).get_percent_text() == "—" and _has_text(panel, "Salario: —") and _has_text(panel, "Calidad del proyecto en su última jornada: —"), "missing values show '—'")
	hud.free()


func _test_assign_waits_for_domain() -> void:
	var hud: Control = await _hud()
	var asked: Array = []
	hud.employee_assign_requested.connect(func(id: StringName, project: StringName) -> void: asked.append([id, project]))
	hud.show_employee_panel(&"e1", STATE)
	var panel: Control = hud.get_node("EmployeePanel")
	(panel.find_child("Tab_assign", true, false) as Button).pressed.emit()
	await process_frame
	_check(_visible(panel, "Page_assign"), "Asignar tarea shows the projects")
	var current: Button = panel.find_child("Project_p1", true, false)
	_check(current.disabled and current.text.begins_with("Actual · "), "the current project says so and cannot be chosen")
	(panel.find_child("Project_p2", true, false) as Button).pressed.emit()
	await process_frame
	(panel.find_child("Project_none", true, false) as Button).pressed.emit()
	_check(asked == [[&"e1", &"p2"]], "choosing a project emits employee_assign_requested once: %s" % [asked])
	_check(_visible(panel, "AssignPending") and (panel.find_child("Project_p2", true, false) as Button).disabled, "it waits 'Enviando…'")
	var answered: Dictionary = STATE.duplicate(true)
	answered["project_id"] = &"p2"
	answered["project_label"] = "Tía Marta · Arepas"
	hud.show_employee_panel(&"e1", answered)
	await process_frame
	_check(not _visible(panel, "AssignPending") and (panel.find_child("Project_p2", true, false) as Button).text.begins_with("Actual · "), "show_employee_panel is the answer")
	hud.free()


func _test_fire_asks_and_waits() -> void:
	var hud: Control = await _hud()
	var fired: Array = []
	hud.employee_fire_requested.connect(func(id: StringName) -> void: fired.append(id))
	hud.show_employee_panel(&"e1", STATE)
	var panel: Control = hud.get_node("EmployeePanel")
	(panel.find_child("Tab_fire", true, false) as Button).pressed.emit()
	await process_frame
	_check(_has_text(panel, "¿Despedir a Ana Torres? Su estación queda libre. Esto no se deshace.") and fired.is_empty(), "Despedir asks first and emits nothing")
	(panel.find_child("FireConfirm", true, false) as Button).pressed.emit()
	(panel.find_child("FireConfirm", true, false) as Button).pressed.emit()
	_check(fired == [&"e1"], "'Sí, despedir' emits employee_fire_requested once")
	_check((panel.find_child("FireConfirm", true, false) as Button).text == "Enviando…" and hud.is_employee_panel_open(), "the panel waits for the domain")
	hud.close_employee_panel()
	_check(not hud.is_employee_panel_open(), "close_employee_panel hides it (the employee left)")
	hud.free()


func _test_close() -> void:
	var hud: Control = await _hud()
	var closed: Array = []
	hud.employee_panel_closed.connect(func(id: StringName) -> void: closed.append(id))
	hud.show_employee_panel(&"e1", STATE)
	await process_frame
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	hud.get_node("EmployeePanel")._unhandled_input(event)
	_check(not hud.is_employee_panel_open() and closed == [&"e1"], "Esc closes the panel and reports it")
	hud.show_employee_panel(&"e1", STATE)
	(hud.get_node("EmployeePanel").find_child("Close", true, false) as Button).pressed.emit()
	_check(closed == [&"e1", &"e1"], "'Cerrar' closes it too")
	hud.free()


func _test_layouts() -> void:
	for box in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		for ui_scale in [1.0, 1.25]:
			var holder := Control.new()
			holder.size = box
			root.add_child(holder)
			var hud: Control = (load(HUD_PATH) as PackedScene).instantiate()
			holder.add_child(hud)
			hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hud.set_ui_scale(ui_scale)
			var long_state: Dictionary = STATE.duplicate(true)
			long_state["name"] = "Maximiliano Alejandro de la Santísima Trinidad"
			long_state["project_label"] = "Startup Disruptiva · Un clon de red social con blockchain, gatos y realidad aumentada"
			hud.show_employee_panel(&"e1", long_state)
			for event_id in EVENTS:
				hud.show_event_started(event_id, "Maximiliano Alejandro, hasta mañana")
			await process_frame
			await process_frame
			var area := Rect2(Vector2.ZERO, box)
			var panel: Control = hud.get_node("EmployeePanel")
			var panel_rect: Rect2 = panel.get_global_rect()
			_check(area.encloses(panel_rect), "%s x%.2f: the employee panel fits the screen %s" % [box, ui_scale, panel_rect])
			var bars: Rect2 = hud.get_node("Margin/Rows").get_global_rect()
			_check(not bars.intersects(panel_rect), "%s x%.2f: the panel leaves the bars and chips free" % [box, ui_scale])
			_check(not panel_rect.intersects(hud.get_node("QuickAccess/Slots").get_global_rect()), "%s x%.2f: the panel leaves the quick access free" % [box, ui_scale])
			_check(not panel_rect.intersects(hud.get_node("BalancePill").get_global_rect()), "%s x%.2f: the panel leaves the balance free" % [box, ui_scale])
			var notice: Rect2 = hud.get_node("EventNotice").get_global_rect()
			_check(area.encloses(notice) and not notice.intersects(bars) and not notice.intersects(hud.get_node("BalancePill").get_global_rect()), "%s x%.2f: the event notice fits and dodges the bars and the balance" % [box, ui_scale])
			_check(bars.end.y <= box.y, "%s x%.2f: four chips fit under the clock" % [box, ui_scale])
			_check(not notice.intersects(panel_rect) or hud.get_node("EventNotice").z_index > panel.z_index, "%s x%.2f: the event notice is drawn over the employee panel when they meet" % [box, ui_scale])
			_check(notice.position.y < box.y * 0.5, "%s x%.2f: the event notice stays in the top half %s" % [box, ui_scale, notice])
			_check(not notice.intersects(hud.get_node("QuickAccess/Slots").get_global_rect()), "%s x%.2f: the event notice leaves the quick access free" % [box, ui_scale])
			holder.free()


func _test_playground() -> void:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	holder.add_child(playground)
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stub: Node = playground.get_node("EventsStub")
	stub.answer_delay = 0.0
	stub.event_seconds = 0.0
	await process_frame
	var hud: Control = playground.get_node("Hud")
	for button in ["AiOutage", "Absence", "Requirements", "Connectivity"]:
		playground.get_node("%" + button).pressed.emit()
	_check(hud.get_active_events().size() == 4, "playground: the four events start")
	playground.get_node("%EndAll").pressed.emit()
	_check(hud.get_active_events().is_empty(), "playground: and end")
	playground.get_node("%EmployeeA").pressed.emit()
	await process_frame
	_check(hud.get_employee_panel_id() == &"e1", "playground: E opens Ana's panel")
	var panel: Control = hud.get_node("EmployeePanel")
	(panel.find_child("Project_none", true, false) as Button).pressed.emit()
	await process_frame
	_check(stub.employees[&"e1"]["project_id"] == &"" and (panel.find_child("Project_none", true, false) as Button).text.begins_with("Actual · "), "playground: the stub answers the assignment")
	var controls: Rect2 = playground.get_node("Controls").get_global_rect()
	_check(not controls.intersects(hud.get_node("Margin/Rows").get_global_rect()) and not controls.intersects(hud.get_node("QuickAccess/Slots").get_global_rect()), "playground: the controls leave the HUD free")
	holder.free()


# --- Helpers ------------------------------------------------------------------------

## Shared palette of 2/12: notices and chips without a yellow or orange border, and the
## employee panel without yellow (its bars keep the HUD colors).
func _test_palette() -> void:
	var hud: Control = await _hud()
	hud.show_event_started(&"ai_outage", "detalle")
	hud.show_employee_panel(&"e1", STATE)
	await process_frame
	var styled: Array = []
	for root_name in ["EventNotice", "Margin/Rows/EventChips", "EmployeePanel"]:
		var node: Node = hud.get_node(root_name)
		styled.append(node)
		styled.append_array(node.find_children("*", "Control", true, false))
	for node in styled:
		var control := node as Control
		for slot: StringName in [&"panel", &"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			if not control.has_theme_stylebox_override(slot):
				continue
			var style := control.get_theme_stylebox(slot) as StyleBoxFlat
			if style == null:
				continue
			var width: int = maxi(maxi(style.border_width_left, style.border_width_right), maxi(style.border_width_top, style.border_width_bottom))
			_check(not _is_loud(style.bg_color) and (width == 0 or not _is_loud(style.border_color)), "%s.%s has no yellow, orange or red" % [control.name, slot])
			_check(width <= 2, "%s.%s border is thin (%d px)" % [control.name, slot, width])
		if control is Label and control.has_theme_color_override(&"font_color"):
			_check(not _is_loud(control.get_theme_color(&"font_color")), "%s text is not yellow" % control.name)
	hud.free()


## Yellow, orange, red or pink (the bars' colors live in their shader, not in styles).
func _is_loud(color: Color) -> bool:
	if color.a < 0.05 or color.s < 0.3 or color.v < 0.25:
		return false
	return color.h < 0.2 or color.h > 0.88


func _hud() -> Control:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var hud: Control = (load(HUD_PATH) as PackedScene).instantiate()
	holder.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	return hud


func _visible(node: Node, child_name: String) -> bool:
	var child: Node = node.find_child(child_name, true, false)
	return child != null and child.is_visible_in_tree()


func _has_text(node: Node, text: String) -> bool:
	if node == null:
		return false
	if node is CanvasItem and not node.visible:
		return false
	if (node is Label or node is Button) and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _check(condition: bool, label: String) -> void:
	if label.is_empty():
		return
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
