extends SceneTree
## Headless tests for the Enterprise policies in the team view and the daily meetings
## in Crews (#203, UIX-006, AUT-002, AUT-004, ASE-023, ASE-024).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_policies_meetings.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const VIEW_PATH := "res://game/presentation/phone/apps/meetings/meetings_view.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const ATTRS := {&"productivity": 50, &"social": 80, &"discipline": 50, &"scrolltok": 20}
const POLICIES: Array[StringName] = [&"min_profit", &"viable_deadline", &"max_difficulty", &"station_reserve"]

var _failures: int = 0


func _initialize() -> void:
	await _test_four_policies()
	await _test_policy_toggle()
	await _test_policies_locked()
	await _test_offer_policy_match()
	await _test_policy_log()
	await _test_meetings_list()
	await _test_meeting_actions()
	await _test_delegate_only_enterprise_with_coordinator()
	await _test_unknown_ids()
	await _test_layouts()
	await _test_playground_loop()
	if _failures == 0:
		print("test_policies_meetings: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_four_policies() -> void:
	var phone: Control = await _enterprise_phone()
	var view: Control = _team_view(phone)
	var names: Dictionary = {&"min_profit": "Rentabilidad mínima", &"viable_deadline": "Plazo viable", &"max_difficulty": "Dificultad máxima", &"station_reserve": "Reserva de estaciones"}
	var fixed: Dictionary = {&"min_profit": "Fijado: 2 palos", &"viable_deadline": "Fijado: 3 días", &"max_difficulty": "Fijado: hasta 3", &"station_reserve": "Fijado: 1 estación"}
	var asked: Array = []
	phone.policy_value_requested.connect(func(id: StringName, value: int) -> void: asked.append([id, value]))
	for policy in POLICIES:
		var card: Node = view.get_card(&"policy", policy)
		_check(card != null and _has_text(card, names[policy]) and _has_text(card, fixed[policy]), "policy %s shows its name and value" % policy)
	var range_of: Dictionary = phone.policy_ranges
	for policy in POLICIES:
		var card: Node = view.get_card(&"policy", policy)
		var step: int = range_of[policy].z
		var before: int = phone.get_team()["policies"][POLICIES.find(policy)]["value"]
		_check(_button(card, "SetValue").disabled, "%s: Fijar is off while nothing changed" % policy)
		_button(card, "Plus").pressed.emit()
		_check(asked.size() == POLICIES.find(policy), "%s: the stepper alone emits nothing" % policy)
		_button(card, "SetValue").pressed.emit()
		_button(card, "SetValue").pressed.emit()
		_check(asked[-1] == [policy, before + step], "%s: Fijar emits policy_value_requested with the new value once" % policy)
		_check(_button(card, "SetValue").text == "Enviando…" and _has_text(card, fixed[policy]), "%s: pending, still showing the value the domain has" % policy)
		phone.set_policy(policy, before + step, true)
		_check(not _has_text(card, fixed[policy]) and _button(card, "SetValue").text == "Fijar" and _button(card, "SetValue").disabled, "%s: set_policy is the answer; Fijar rests until the next change" % policy)
	_check(asked.size() == 4, "the four policies can be set: %s" % [asked])
	_check(_has_text(view.get_card(&"policy", &"min_profit"), "Fijado: 2,5 palos"), "the new value is shown when the domain says so")
	# The stepper stops at the provisional limits.
	var difficulty: Node = view.get_card(&"policy", &"max_difficulty")
	for i in 20:
		_button(difficulty, "Plus").pressed.emit()
	_check(_button(difficulty, "Plus").disabled and _has_text(difficulty, "Hasta %d" % range_of[&"max_difficulty"].y), "the stepper stops at the maximum")
	phone.free()


func _test_policy_toggle() -> void:
	var phone: Control = await _enterprise_phone()
	var card: Node = _team_view(phone).get_card(&"policy", &"viable_deadline")
	var toggles: Array = []
	phone.policy_toggle_requested.connect(func(id: StringName, on: bool) -> void: toggles.append([id, on]))
	_check(_has_text(card, "Inactiva") and _button(card, "Toggle").text == "Activar", "an inactive policy says so in text")
	_button(card, "Toggle").pressed.emit()
	_button(card, "Toggle").pressed.emit()
	_check(toggles == [[&"viable_deadline", true]], "Activar emits policy_toggle_requested(id, true) once")
	_check(_has_text(card, "Inactiva") and _button(card, "Toggle").disabled, "it waits for the domain")
	phone.set_policy(&"viable_deadline", 3, true)
	_check(_has_text(card, "Activa") and _visible(card, "Check") and _button(card, "Toggle").text == "Desactivar", "set_policy(…, true) shows it active, with a check")
	_button(card, "Toggle").pressed.emit()
	_check(toggles[-1] == [&"viable_deadline", false], "Desactivar asks to turn it off")
	phone.free()


func _test_policies_locked() -> void:
	var phone: Control = await _enterprise_phone()
	phone.set_company_stage(&"startup")
	var view: Control = _team_view(phone)
	var emitted: Array = []
	phone.policy_value_requested.connect(func(id: StringName, v: int) -> void: emitted.append(id))
	phone.policy_toggle_requested.connect(func(id: StringName, v: bool) -> void: emitted.append(id))
	_check(_has_text(view, "Políticas · solo Enterprise") and _has_text(view, "Bloqueadas hasta Enterprise."), "before Enterprise the section says it is locked")
	_check(_visible(view.find_child("PoliciesHeader", true, false), "Lock"), "with a lock icon, not only a color")
	for policy in POLICIES:
		var card: Node = view.get_card(&"policy", policy)
		for name in ["Minus", "Plus", "SetValue", "Toggle"]:
			_check(_button(card, name).disabled, "%s %s is disabled before Enterprise" % [policy, name])
		var pill: Node = card.find_child("State", true, false)
		_check(_has_text(pill, "Bloqueada") and not _has_text(pill, "Activa") and not _has_text(pill, "Inactiva"), "%s: the badge says Bloqueada, not Activa / Inactiva" % policy)
		_check(_visible(pill, "Lock") and not _visible(pill, "Check"), "%s: the badge carries a lock, not a check" % policy)
		var controls: Control = card.find_child("Controls", true, false) as Control
		_check(controls != null and controls.modulate.a <= 0.6, "%s: stepper and buttons look disabled (faded)" % policy)
		_button(card, "Plus").pressed.emit()
		_button(card, "SetValue").pressed.emit()
		_button(card, "Toggle").pressed.emit()
	_check(emitted.is_empty(), "a locked policy emits nothing")
	phone.set_company_stage(&"enterprise")
	_check(not _button(view.get_card(&"policy", &"min_profit"), "Toggle").disabled and not _has_text(view, "Bloqueadas hasta Enterprise."), "Enterprise unlocks the section")
	var open_card: Node = view.get_card(&"policy", &"min_profit")
	var open_pill: Node = open_card.find_child("State", true, false)
	_check(_has_text(open_pill, "Activa") and not _visible(open_pill, "Lock") and _visible(open_pill, "Check"), "in Enterprise the badge goes back to Activa, with its check and no lock")
	_check(_has_text(view.get_card(&"policy", &"viable_deadline").find_child("State", true, false), "Inactiva"), "and an inactive policy says Inactiva again")
	_check((open_card.find_child("Controls", true, false) as Control).modulate.a == 1.0, "the controls are no longer faded")
	phone.free()


func _test_offer_policy_match() -> void:
	var phone: Control = await _enterprise_phone()
	phone.show_contract_offer(&"o1", "Gladys", "Tablero", 5000, "Día 6", 20, 70, 2)
	phone.set_offer_policy_match(&"o1", true)
	var rejected: Array = []
	var accepted: Array = []
	phone.contract_reject_requested.connect(func(id: StringName) -> void: rejected.append(id))
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	phone.open_contracts()
	var card: Node = _app(phone).find_child("ContractsView", true, false).get_card(&"offer", &"o1")
	_check(_has_text(card, "Tus políticas la aceptarían"), "an offer the policies would take says so")
	var reject := card.find_child("Reject", true, false) as Button
	_check(not reject.disabled, "and the player can still reject it by hand (AUT-004)")
	reject.pressed.emit()
	_check(rejected == [&"o1"] and accepted.is_empty(), "rejecting emits contract_reject_requested and never an accept")
	phone.free()
	# With the playground "domain": a rejected offer is not taken by the policies.
	var playground: Control = await _playground()
	phone = playground.get_node("%Phone")
	var contracts_before: int = phone.get_contracts().size()
	var offers: Array = phone.get_contract_offers()
	_check(offers.size() >= 2, "the playground has two offers")
	for offer in offers:
		_check(offer.get("policy_match", false), "the stub marks offer %s as matching the policies" % offer["id"])
	phone.open_contracts()
	var view: Control = _app(phone).find_child("ContractsView", true, false)
	(view.get_card(&"offer", offers[0]["id"]).find_child("Reject", true, false) as Button).pressed.emit()
	await process_frame
	playground.get_node("%ApplyPolicies").pressed.emit()
	await process_frame
	var taken: Array = []
	for contract in phone.get_contracts():
		taken.append(contract["summary"])
	_check(not taken.has(offers[0]["summary"]), "the offer rejected by hand is not taken")
	_check(phone.get_contracts().size() == contracts_before + offers.size() - 1, "the other offers are taken by the policies")
	playground.free()


func _test_meetings_list() -> void:
	var phone: Control = await _enterprise_phone()
	phone.go_home()
	phone.show_daily_meeting(&"m1", &"c1")
	_check(phone.is_banner_shown(), "a new daily meeting notifies in Crews")
	phone.show_daily_meeting(&"m2", &"c2", "12:30")
	phone.open_app(&"crews")
	var row: Button = _app(phone).find_child("MeetingsRow", true, false)
	_check(row != null and _has_text(row, "Reuniones de hoy") and _has_text(row, "2 pendientes · vencen 13:00"), "Crews shows a row with the pending meetings")
	row.pressed.emit()
	_check(_app(phone).is_meetings_open(), "the row opens the meetings")
	var view: Control = _meetings_view(phone)
	var card: Node = view.get_card(&"meeting", &"m1")
	_check(_has_text(card, "Proyecto: Camila · Tablero de ventas") and _has_text(card, "Abre 09:00 · Vence 13:00") and _has_text(card, "Pendiente"), "each pending meeting shows its project and its expiry")
	_check(_has_text(view.get_card(&"meeting", &"m2"), "Abre 09:00 · Vence 12:30"), "a due time from the domain wins over the default")
	phone.show_daily_meeting(&"m3", &"zz")
	_check(_has_text(view.get_card(&"meeting", &"m3"), "Proyecto: —"), "an unknown project shows a dash")
	phone.go_home()
	phone.open_meetings()
	_check(phone.get_current_app() == &"crews" and _app(phone).is_meetings_open(), "open_meetings() opens Crews on the meetings")
	phone.free()


func _test_meeting_actions() -> void:
	var phone: Control = await _enterprise_phone()
	phone.show_daily_meeting(&"m1", &"c1")
	phone.show_daily_meeting(&"m2", &"c2")
	phone.open_meetings()
	var view: Control = _meetings_view(phone)
	var log: Array = []
	phone.meeting_attend_requested.connect(func(id: StringName) -> void: log.append(["attend", id]))
	phone.meeting_skip_requested.connect(func(id: StringName) -> void: log.append(["skip", id]))
	var m1: Node = view.get_card(&"meeting", &"m1")
	_button(m1, "Attend").pressed.emit()
	_button(m1, "Attend").pressed.emit()
	_button(m1, "Skip").pressed.emit()
	_check(log == [["attend", &"m1"]], "Atender emits meeting_attend_requested once and blocks the rest")
	_check(_button(m1, "Attend").text == "Enviando…" and _has_text(m1, "Pendiente"), "the meeting waits pending")
	phone.set_daily_meeting_state(&"m1", &"attended")
	_check(_has_text(m1, "Atendida") and not _button(m1, "Attend").is_visible_in_tree(), "a finished meeting has no actions")
	var m2: Node = view.get_card(&"meeting", &"m2")
	_button(m2, "Skip").pressed.emit()
	_check(log[-1] == ["skip", &"m2"], "Saltar emits meeting_skip_requested")
	phone.set_daily_meeting_state(&"m2", &"pending")
	_check(not _button(m2, "Skip").disabled, "set_daily_meeting_state with the same state is a refusal")
	phone.set_daily_meeting_state(&"m2", &"expired")
	_check(_has_text(m2, "Vencida") and not _button(m2, "Skip").is_visible_in_tree(), "an expired meeting says so and has no actions")
	phone.remove_daily_meeting(&"m2")
	_check(view.get_card(&"meeting", &"m2") == null, "remove_daily_meeting takes it off")
	phone.free()


func _test_delegate_only_enterprise_with_coordinator() -> void:
	var phone: Control = await _enterprise_phone()
	phone.show_daily_meeting(&"m1", &"c1")
	phone.open_meetings()
	var view: Control = _meetings_view(phone)
	var card: Node = view.get_card(&"meeting", &"m1")
	var delegated: Array = []
	phone.meeting_delegate_requested.connect(func(id: StringName) -> void: delegated.append(id))
	_check(not _visible(card, "Delegate") and _has_text(view, "Para delegar necesitas a alguien de coordinación en la nómina."), "Enterprise without a coordinator: no Delegar, and it says why")
	phone.show_employee(&"e9", "Mateo Cárdenas", &"coordination", &"intermediate", 300, &"s3", &"", &"idle", ATTRS)
	_check(_visible(card, "Delegate"), "Enterprise with a coordinator on the payroll: Delegar appears")
	_button(card, "Delegate").pressed.emit()
	_button(card, "Delegate").pressed.emit()
	_check(delegated == [&"m1"], "Delegar emits meeting_delegate_requested once")
	phone.set_daily_meeting_state(&"m1", &"pending")
	phone.set_company_stage(&"startup")
	_check(not _visible(card, "Delegate") and not _has_text(view, "Para delegar necesitas a alguien de coordinación en la nómina."), "Startup: no Delegar even with a coordinator (OQ-25)")
	_check(_visible(card, "Attend") and _visible(card, "Skip"), "Startup keeps Atender and Saltar")
	phone.set_company_stage(&"enterprise")
	phone.remove_employee(&"e9")
	_check(not _visible(card, "Delegate"), "firing the coordinator takes Delegar away")
	phone.free()


func _test_unknown_ids() -> void:
	var phone: Control = await _enterprise_phone()
	phone.set_policy(&"nope", 3, true)
	phone.set_daily_meeting_state(&"nope", &"attended")
	phone.remove_daily_meeting(&"nope")
	phone.set_offer_policy_match(&"nope", true)
	_check(phone.get_team()["policies"].size() == 4, "an unknown policy is ignored")
	phone.show_daily_meeting(&"m1", &"c1", "", &"inventado")
	phone.open_meetings()
	var card: Node = _meetings_view(phone).get_card(&"meeting", &"m1")
	_check(_has_text(card, "inventado") and not _visible(card, "Attend"), "an unknown meeting state is shown as received, with no actions")
	phone.free()


func _test_layouts() -> void:
	var phone: Control = await _enterprise_phone()
	phone.show_contract(&"long", "Gimnasio Músculo Fino con un nombre larguísimo S.A.S.", "Un encargo muy largo. ".repeat(6), 1, "Día 9", 1, 0, 1, 1, &"active")
	phone.show_daily_meeting(&"m1", &"long", "12:59 si el cliente se conecta a tiempo")
	phone.show_employee(&"e9", "Mateo", &"coordination", &"junior", 1, &"s3", &"", &"idle", ATTRS)
	phone.set_policy(&"min_profit", 123456789, true)
	await process_frame
	var team: Control = _team_view(phone)
	var screen: Rect2 = team.get_global_rect()
	for policy in POLICIES:
		_check(_overflow(team.get_card(&"policy", policy), screen) == "", "policy %s fits the screen: %s" % [policy, _overflow(team.get_card(&"policy", policy), screen)])
	phone.open_meetings()
	await process_frame
	await process_frame
	var view: Control = _meetings_view(phone)
	screen = view.get_global_rect()
	var header := _app(phone).find_child("Header", true, false) as Control
	_check(screen.position.y >= header.get_global_rect().end.y - 0.5 and screen.end.x <= phone.get_global_rect().end.x + 0.5, "the meetings view sits below the header, inside the phone")
	_check(_overflow(view.get_card(&"meeting", &"m1"), screen) == "", "a long meeting fits the screen: %s" % _overflow(view.get_card(&"meeting", &"m1"), screen))
	phone.free()
	for box in [Vector2(2520, 1080), Vector2(1920, 1200), Vector2(1920, 1080)]:
		var holder := Control.new()
		holder.size = box
		root.add_child(holder)
		var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
		holder.add_child(playground)
		playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		_check(_overflow(playground.get_node("Center/Row"), Rect2(Vector2.ZERO, box), true) == "", "the playground fits %s: %s" % [box, _overflow(playground.get_node("Center/Row"), Rect2(Vector2.ZERO, box), true)])
		holder.free()
		var holder_view := Control.new()
		holder_view.size = box
		root.add_child(holder_view)
		var alone: Control = (load(VIEW_PATH) as PackedScene).instantiate()
		holder_view.add_child(alone)
		alone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		alone.set_meetings({})
		await process_frame
		_check(alone.size == box, "the meetings view opens alone and fills %s" % box)
		holder_view.free()


func _test_playground_loop() -> void:
	var playground: Control = await _playground()
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_team()["stage"] == &"enterprise", "playground: Enterprise")
	phone.open_team()
	var view: Control = _team_view(phone)
	for policy in POLICIES:
		var card: Node = view.get_card(&"policy", policy)
		var before: int = phone.get_team()["policies"][POLICIES.find(policy)]["value"]
		_button(card, "Plus").pressed.emit()
		_button(card, "SetValue").pressed.emit()
		await process_frame
		_check(phone.get_team()["policies"][POLICIES.find(policy)]["value"] > before, "playground: set %s" % policy)
	playground.get_node("%ApplyPolicies").pressed.emit()   # the offers become active projects
	await process_frame
	playground.get_node("%NewMeetings").pressed.emit()
	await process_frame
	var meetings: Array = phone.get_daily_meetings()
	_check(not meetings.is_empty(), "playground: daily meetings arrive for the active projects")
	phone.open_meetings()
	var card: Node = _meetings_view(phone).get_card(&"meeting", meetings[0]["id"])
	_check(_visible(card, "Delegate"), "playground: Delegar is there (Enterprise with a coordinator)")
	_button(card, "Delegate").pressed.emit()
	await process_frame
	_check(phone.get_daily_meetings()[0]["state"] == &"delegated" and _has_text(card, "Delegada"), "playground: delegate a meeting")
	playground.free()


# --- Helpers ---------------------------------------------------------------------

## Enterprise phone: two active projects (c1, c2), one development employee, the four
## policies received (min_profit 2.000 on, viable_deadline 3 off, max_difficulty 3 on,
## station_reserve 1 off). Team view open.
## AUT-003 (T-514): the policy screen lists the latest decisions, newest first.
func _test_policy_log() -> void:
	var phone: Control = await _enterprise_phone()
	var view: Control = _team_view(phone)
	_check(not _visible(view, "PolicyLog"), "no decisions, no log")
	for index in phone.POLICY_LOG_LIMIT + 2:
		phone.add_policy_log("Decisión %d" % index)
	await process_frame
	var log: Array = phone.get_team()["policy_log"]
	_check(log.size() == phone.POLICY_LOG_LIMIT and log[0] == "Decisión %d" % (phone.POLICY_LOG_LIMIT + 1), "the log keeps the newest %d lines first" % phone.POLICY_LOG_LIMIT)
	_check(_visible(view, "PolicyLog") and _has_text(view, "Últimas decisiones") and _has_text(view, log[0]), "the policy screen shows the log")
	var posted: Array[StringName] = []
	phone.notification_posted.connect(func(app_id: StringName) -> void: posted.append(app_id))
	phone.go_home()
	var crews_before: int = phone.get_crews_messages().size()
	phone.add_policy_log("Rutina")
	_check(posted.is_empty(), "a routine line raises no banner")
	phone.add_policy_log("Error", true)
	_check(posted == [phone.team_app], "a line the domain flags raises one banner in the team app: %s" % [posted])
	_check(phone.get_crews_messages().size() == crews_before, "the log never adds to the Crews history")
	phone.free()


func _enterprise_phone() -> Control:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	phone.set_company_stage(&"enterprise")
	phone.show_contract(&"c1", "Camila", "Tablero de ventas", 200, "Día 4", 20, 5, 70, 1, &"active")
	phone.show_contract(&"c2", "Gladys", "Otro tablero", 200, "Día 5", 20, 2, 70, 1, &"active")
	phone.show_station(&"s1", "Tu estación", 0, false)
	phone.show_station(&"s2", "Estación 2", 1, false)
	phone.show_station(&"s3", "Estación 3", 0, true)
	phone.show_employee(&"e1", "Ana Torres", &"development", &"intermediate", 300, &"s2", &"c1", &"working", ATTRS)
	phone.set_policy(&"min_profit", 2000, true)
	phone.set_policy(&"viable_deadline", 3, false)
	phone.set_policy(&"max_difficulty", 3, true)
	phone.set_policy(&"station_reserve", 1, false)
	phone.open_team()
	await process_frame
	return phone


## Playground in Enterprise with instant stub answers and two offers.
func _playground() -> Control:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	for stub in ["PhoneStateStub", "ContractsStub", "TeamStub", "EnterpriseStub"]:
		playground.get_node(stub).answer_delay = 0.0
	var phone: Control = playground.get_node("%Phone")
	while phone.get_team()["stage"] != &"enterprise":
		playground.get_node("%NextStage").pressed.emit()
	playground.get_node("%NewOffer").pressed.emit()
	await process_frame
	return playground


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _team_view(phone: Control) -> Control:
	return _app(phone).find_child("TeamView", true, false) as Control


func _meetings_view(phone: Control) -> Control:
	return _app(phone).find_child("MeetingsView", true, false) as Control


func _button(node: Node, button_name: String) -> Button:
	return node.find_child(button_name, true, false) as Button


func _visible(node: Node, child_name: String) -> bool:
	if node == null:
		return false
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


## Name of the first visible Control that sticks out of [param area] ("" if none).
func _overflow(node: Node, area: Rect2, vertical: bool = false, depth: int = 0) -> String:
	if node is Control and node.is_visible_in_tree():
		var rect: Rect2 = node.get_global_rect()
		if rect.position.x < area.position.x - 0.5 or rect.end.x > area.end.x + 0.5:
			return String(node.name)
		if vertical and depth < 2 and (rect.position.y < area.position.y - 0.5 or rect.end.y > area.end.y + 0.5):
			return String(node.name)
	if vertical and depth >= 2:
		return ""
	for child in node.get_children():
		var found: String = _overflow(child, area, vertical, depth + 1)
		if found != "":
			return found
	return ""


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
