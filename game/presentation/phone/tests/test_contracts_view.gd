extends SceneTree
## Headless tests for the contracts view (#135): the eight data of every offer and
## project, the actions each state allows, accept / deliver / cancel intents and the
## near-deadline notification.
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_contracts_view.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const VIEW_PATH := "res://game/presentation/phone/apps/contracts/contracts_view.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const BRIEF := "Gráficas automáticas con confirmación manual en cada paso."

var _failures: int = 0


func _initialize() -> void:
	await _test_eight_data()
	await _test_allowed_actions()
	await _test_negotiation_shows_the_meeting()
	await _test_accept()
	await _test_delivery()
	await _test_recovery_request()
	await _test_cancel_confirmation()
	await _test_locked_entries()
	await _test_view_decides_nothing()
	await _test_deadline_notification()
	await _test_deadline_muted_and_hidden()
	await _test_refresh_keeps_nodes_and_focus()
	await _test_unknown_ids()
	await _test_movable_to_crews()
	await _test_currency_luka_palo()
	await _test_layouts()
	await _test_playground_loop()
	if _failures == 0:
		print("test_contracts_view: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_eight_data() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var offer: Node = view.get_card(&"offer", &"o1")
	_check(offer != null, "the view lists the offer")
	for text in ["Gladys", BRIEF, "Pago 1,18 palos", "Entrega: Día 3, 18:00", "Trabajo: 30 uds.", "Calidad esperada: 80", "Dificultad: 2", "Oferta"]:
		_check(_has_text(offer, text), "offer shows '%s' before accepting" % text)
	var project: Node = view.get_card(&"contract", &"c1")
	for text in ["Camila", "Pago 200 lucas", "Entrega: Día 4, 10:00", "Trabajo: 5 / 20 uds.", "Calidad esperada: 70", "Dificultad: 1", "Activo"]:
		_check(_has_text(project, text), "project shows '%s'" % text)
	phone.go_back()
	_check(phone.get_current_app() == &"chateo" and not _app(phone).is_contracts_open(), "Back closes the contracts view and stays in Chateo")
	_check(phone.get_contract_offers().size() == 1, "closing the view leaves the offer available")
	# The card inside the conversation also has an Accept button, so it shows the same data.
	_app(phone).open_conversation("Gladys")
	var chat_card: Node = _app(phone).find_child("Chat", true, false).find_child("Offer_o1", false, false)
	for text in ["Gladys", BRIEF, "Pago 1,18 palos", "Entrega: Día 3, 18:00", "Trabajo: 30 uds.", "Calidad esperada: 80", "Dificultad: 2", "Oferta"]:
		_check(_has_text(chat_card, text), "the offer in the chat shows '%s' before accepting" % text)
	# Old callers with five arguments: what is missing shows as a dash.
	phone.show_contract_offer(&"o9", "Viejo", "Algo", 1, "Hoy")
	_app(phone).open_contracts()
	var old: Node = view.get_card(&"offer", &"o9")
	_check(_has_text(old, "Trabajo: —") and _has_text(old, "Calidad esperada: —") and _has_text(old, "Dificultad: —"), "data that did not arrive shows a dash, never an invented value")
	phone.free()


func _test_allowed_actions() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	_check(_actions(view.get_card(&"offer", &"o1")) == ["Accept", "Reject"], "offer: accept and reject")
	var expected: Dictionary = {
		&"negotiation": ["Cancel"], &"active": ["Cancel"], &"ready": ["Cancel", "Deliver"], &"late": ["Cancel"],
		&"delivered": [], &"cancelled": [], &"lost": [], &"inventado": [],
	}
	for state in expected:
		phone.set_contract_state(&"c1", state)
		_check(_actions(view.get_card(&"contract", &"c1")) == expected[state], "state %s enables only %s" % [state, expected[state]])
	var emitted: Array = []
	phone.delivery_requested.connect(func(id: StringName) -> void: emitted.append(id))
	phone.contract_cancel_requested.connect(func(id: StringName) -> void: emitted.append(id))
	phone.set_contract_state(&"c1", &"late")
	_check(_has_text(view.get_card(&"contract", &"c1"), "Atrasado"), "a late project is shown as Atrasado (GDD, tabla 13)")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 20, 70, 1, &"late")
	_check(_actions(view.get_card(&"contract", &"c1")) == ["Cancel", "Deliver", "Recover"], "a late project with its work done offers Entregar, Pedir recuperación and Cancelar")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 19, 70, 1, &"late")
	_check(_actions(view.get_card(&"contract", &"c1")) == ["Cancel"], "a late project with work left offers Cancelar only")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 5, 70, 1, &"active")
	phone.set_contract_state(&"c1", &"delivered")
	_check(_has_text(view.get_card(&"contract", &"c1"), "Entregado"), "and the domain can still deliver it (penalty or recovery)")
	phone.set_contract_state(&"c1", &"active")
	_button(view, &"c1", "Deliver").pressed.emit()
	phone.set_contract_state(&"c1", &"delivered")
	_button(view, &"c1", "Cancel").pressed.emit()
	_button(view, &"c1", "ConfirmCancel").pressed.emit()
	_check(emitted.is_empty(), "an action the state does not allow emits nothing, not even by force")
	phone.free()


func _test_accept() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var accepted: Array = []
	var rejected: Array = []
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	phone.contract_reject_requested.connect(func(id: StringName) -> void: rejected.append(id))
	var card: Node = view.get_card(&"offer", &"o1")
	var accept := card.find_child("Accept", true, false) as Button
	accept.pressed.emit()
	accept.pressed.emit()
	(card.find_child("Reject", true, false) as Button).pressed.emit()
	_check(accepted == [&"o1"] and rejected.is_empty(), "Aceptar emits contract_accept_requested(offer_id) exactly once")
	_check(_actions(card).is_empty() and accept.text == "Enviando…", "the offer waits pending")
	_app(phone).close_contracts()
	_app(phone).open_conversation("Gladys")
	_check(_app(phone).get_offer_buttons(&"o1")[0].disabled, "the same offer is also pending in the chat")
	_app(phone).get_offer_buttons(&"o1")[0].pressed.emit()
	_check(accepted.size() == 1, "and the chat cannot accept it twice")
	phone.remove_contract_offer(&"o1")
	phone.show_contract(&"c9", "Gladys", BRIEF, 1180, "Día 3, 18:00", 30, 0, 80, 2, &"active")
	_app(phone).open_contracts()
	_check(view.get_card(&"offer", &"o1") == null and view.get_card(&"contract", &"c9") != null, "the accepted offer becomes a project when the domain says so")
	phone.show_contract_offer(&"o2", "Damián", "Otro", 50, "Día 5")
	(view.get_card(&"offer", &"o2").find_child("Reject", true, false) as Button).pressed.emit()
	_check(rejected == [&"o2"], "Rechazar emits contract_reject_requested")
	phone.free()


func _test_delivery() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var delivered: Array = []
	phone.delivery_requested.connect(func(id: StringName) -> void: delivered.append(id))
	_check(_button(view, &"c1", "Deliver").disabled, "Entregar is off while the project is active")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 20, 70, 1, &"active")
	_check(_button(view, &"c1", "Deliver").disabled, "complete work alone does not enable Entregar: the state decides")
	var card: Node = view.get_card(&"contract", &"c1")
	_check(_has_text(card, "Trabajo: 20 / 20 uds.") and _has_text(card, "Calidad esperada: 70"), "progress and quality are separate data")
	phone.set_contract_state(&"c1", &"ready")
	_check(not _button(view, &"c1", "Deliver").disabled, "Entregar is on when the state is ready")
	_button(view, &"c1", "Deliver").pressed.emit()
	_button(view, &"c1", "Deliver").pressed.emit()
	_check(delivered == [&"c1"], "Entregar emits delivery_requested(contract_id) exactly once")
	_check(_button(view, &"c1", "Deliver").text == "Enviando…" and _actions(view.get_card(&"contract", &"c1")).is_empty(), "the project waits pending")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 20, 70, 1, &"ready")
	_check(_button(view, &"c1", "Deliver").disabled, "a refresh with the same state keeps it pending")
	phone.go_home()
	phone.open_app(&"chateo")
	_app(phone).open_contracts()
	view = _view(phone)
	_check(_button(view, &"c1", "Deliver").disabled, "pending survives leaving and reopening the app")
	phone.set_contract_state(&"c1", &"ready")
	_check(not _button(view, &"c1", "Deliver").disabled, "set_contract_state with the same state is a refusal: it can be requested again")
	_button(view, &"c1", "Deliver").pressed.emit()
	phone.set_contract_state(&"c1", &"delivered")
	_check(_has_text(view.get_card(&"contract", &"c1"), "Entregado"), "the domain's answer is shown")
	phone.remove_contract(&"c1")
	_check(view.get_card(&"contract", &"c1") == null, "remove_contract takes it off the list")
	phone.free()


func _test_recovery_request() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var requested: Array = []
	phone.recovery_requested.connect(func(id: StringName) -> void: requested.append(id))
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 19, 70, 1, &"late")
	_check(_button(view, &"c1", "Recover").disabled, "Pedir recuperación is off while the late project has work left")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 20, 70, 1, &"late")
	var card: Control = view.get_card(&"contract", &"c1")
	_check(not _button(view, &"c1", "Recover").disabled, "Pedir recuperación is on for a late project with its work done")

	# The risk comes first: pressing the button only asks, and nothing is booked.
	_button(view, &"c1", "Recover").pressed.emit()
	_check(requested.is_empty(), "Pedir recuperación books nothing by itself")
	_check(card.is_confirming(), "the card asks before it books")
	var question: String = ""
	for label: Label in card.find_child("RecoverRow", true, false).find_children("*", "Label", true, false):
		question += label.text + " "
	for word: String in ["5 frases", "precio completo", "8", "15", "pierdes el contrato"]:
		_check(question.contains(word), "the question states the outcomes (%s)" % word)
	_button(view, &"c1", "KeepRecover").pressed.emit()
	_check(requested.is_empty() and not card.is_confirming(), "declining the question books nothing")

	_button(view, &"c1", "Recover").pressed.emit()
	_button(view, &"c1", "ConfirmRecover").pressed.emit()
	_button(view, &"c1", "ConfirmRecover").pressed.emit()
	_check(requested == [&"c1"], "confirming emits recovery_requested(contract_id) exactly once")
	phone.set_contract_state(&"c1", &"late")
	_check(not _button(view, &"c1", "Recover").disabled, "a refusal lets the player ask again")
	phone.free()


func _test_cancel_confirmation() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var cancelled: Array = []
	phone.contract_cancel_requested.connect(func(id: StringName) -> void: cancelled.append(id))
	var confirm := view.get_card(&"contract", &"c1").find_child("ConfirmRow", true, false) as Control
	_check(not confirm.is_visible_in_tree(), "no confirmation until Cancelar is pressed")
	_button(view, &"c1", "ConfirmCancel").pressed.emit()
	_check(cancelled.is_empty(), "the hidden confirmation emits nothing")
	_button(view, &"c1", "Cancel").pressed.emit()
	_check(cancelled.is_empty() and confirm.is_visible_in_tree(), "Cancelar only asks for confirmation")
	await process_frame
	_check(_button(view, &"c1", "KeepContract").has_focus(), "the safe answer takes the focus")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 6, 70, 1, &"active")
	_check(confirm.is_visible_in_tree(), "a refresh does not close the question")
	_button(view, &"c1", "KeepContract").pressed.emit()
	_check(cancelled.is_empty() and not confirm.is_visible_in_tree(), "No, seguir cancels nothing")
	_button(view, &"c1", "Cancel").pressed.emit()
	phone.go_back()
	_check(_app(phone).is_contracts_open() and not confirm.is_visible_in_tree(), "Back closes the question first")
	_button(view, &"c1", "Cancel").pressed.emit()
	phone.set_contract_state(&"c1", &"delivered")
	_check(not confirm.is_visible_in_tree(), "the question closes if the new state does not allow it")
	phone.set_contract_state(&"c1", &"late")
	_button(view, &"c1", "Cancel").pressed.emit()
	_button(view, &"c1", "ConfirmCancel").pressed.emit()
	_button(view, &"c1", "ConfirmCancel").pressed.emit()
	_check(cancelled == [&"c1"], "confirming emits contract_cancel_requested(contract_id) exactly once")
	_check(_actions(view.get_card(&"contract", &"c1")).is_empty(), "then it waits pending")
	phone.free()


func _test_locked_entries() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var emitted: Array = []
	phone.contract_reject_requested.connect(func(id: StringName) -> void: emitted.append(id))
	phone.contract_cancel_requested.connect(func(id: StringName) -> void: emitted.append(id))
	phone.set_contract_locked(&"o1", true)
	phone.set_contract_locked(&"c1", true)
	var offer: Node = view.get_card(&"offer", &"o1")
	_check(_actions(offer) == ["Accept"], "a locked offer can only be accepted")
	_check(not (offer.find_child("Reject", true, false) as Button).visible, "a locked offer hides Rechazar")
	(offer.find_child("Reject", true, false) as Button).pressed.emit()
	_check(_actions(view.get_card(&"contract", &"c1")).is_empty(), "a locked active project offers no Cancelar")
	_check(not _button(view, &"c1", "Cancel").visible, "a locked project hides Cancelar")
	_button(view, &"c1", "Cancel").pressed.emit()
	_button(view, &"c1", "ConfirmCancel").pressed.emit()
	_check(emitted.is_empty(), "a locked entry emits no reject or cancel, not even by force")
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 20, 70, 1, &"late")
	_check(_actions(view.get_card(&"contract", &"c1")) == ["Deliver"], "a locked late project with its work done can still be delivered")
	phone.set_contract_state(&"c1", &"ready")
	_check(_actions(view.get_card(&"contract", &"c1")) == ["Deliver"], "the lock survives a state change")
	phone.show_contract_offer(&"o1", "Gladys", BRIEF, 1180, "Día 3, 18:00", 30, 80, 2)
	_check(phone.get_contract_offers()[0].get("locked", false), "the lock survives a refreshed offer")
	_app(phone).close_contracts()
	_app(phone).open_conversation("Gladys")
	var buttons: Array = _app(phone).get_offer_buttons(&"o1")
	_check(buttons.filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled).size() == 1,
		"the offer in the chat shows only Aceptar too")
	phone.set_contract_locked(&"c1", false)
	_app(phone).close_conversation()
	_app(phone).open_contracts()
	_check(_actions(view.get_card(&"contract", &"c1")) == ["Cancel", "Deliver"], "unlocking brings Cancelar back")
	phone.free()


func _test_view_decides_nothing() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	phone.set_contract_state(&"c1", &"ready")
	_button(view, &"c1", "Deliver").pressed.emit()
	(view.get_card(&"offer", &"o1").find_child("Accept", true, false) as Button).pressed.emit()
	await process_frame
	var contracts: Array[Dictionary] = phone.get_contracts()
	_check(contracts.size() == 1 and contracts[0]["state"] == &"ready" and contracts[0]["payment"] == 200 and contracts[0]["work_done"] == 5, "requesting a delivery changes no state, payment or work")
	_check(phone.get_contract_offers().size() == 1 and phone.get_contract_offers()[0]["payment"] == 1180, "requesting an accept keeps the offer as received")
	phone.set_contract_hours_left(&"c1", -30.0)
	_check(phone.get_contracts()[0]["state"] == &"ready", "a passed deadline does not make the project late: the domain says it")
	phone.show_contract(&"c5", "", "", -7, "", -1, -1, -1, -1, &"active")
	var card: Node = view.get_card(&"contract", &"c5")
	_check(_has_text(card, "Pago −7 lucas") and _has_text(card, "—"), "payment shown with real minus and empty texts as a dash")
	phone.free()


func _test_deadline_notification() -> void:
	var phone: Control = await _phone_with_contracts()
	phone.go_home()
	phone.deadline_warning_hours = 6.0
	phone.banner_duration = 0.15
	phone.reduce_motion = true
	var banner: Button = phone.find_child("NotificationBanner", true, false)
	var warnings: Array[StringName] = []
	var banners: Array[StringName] = []
	phone.deadline_warning_raised.connect(func(id: StringName) -> void: warnings.append(id))
	phone.notification_banner_shown.connect(func(app_id: StringName) -> void: banners.append(app_id))
	phone.set_contract_hours_left(&"c1", 6.5)
	await process_frame
	_check(not phone.is_banner_shown(), "no notification while there is time left")
	phone.set_contract_hours_left(&"c1", 6.0)
	await process_frame
	_check(phone.is_banner_shown() and banner.get_title().contains("Camila"), "reaching the threshold notifies, naming the client")
	_check(warnings == [&"c1"], "reaching the threshold raises one deadline warning")
	_check(banners == [&"chateo"], "the deadline banner is reported with its app, not as Crews")
	await create_timer(0.3).timeout
	for hours in [5.0, 4.0, 4.0, 0.5]:
		phone.set_contract_hours_left(&"c1", hours)
		phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 8, 70, 1, &"active")
		await process_frame
		_check(not phone.is_banner_shown(), "no repeat on refresh (%s h)" % hours)
	phone.set_contract_hours_left(&"c1", 20.0)
	phone.set_contract_hours_left(&"c1", 5.0)
	await process_frame
	_check(phone.is_banner_shown(), "an extended deadline warns again when it gets close again")
	_check(warnings == [&"c1", &"c1"], "refreshes raise nothing; an extended deadline raises once more")
	banner.pressed.emit()
	_check(phone.get_current_app() == &"chateo" and _app(phone).is_contracts_open(), "pressing the notification opens the contracts view")
	_check(_visible_text(_view(phone).get_card(&"contract", &"c1"), "Vence pronto"), "the card is marked while it is close")
	phone.set_contract_state(&"c1", &"delivered")
	_check(not _visible_text(_view(phone).get_card(&"contract", &"c1"), "Vence pronto"), "a delivered project is not close to anything")
	phone.go_home()
	for state in [&"late", &"delivered", &"cancelled", &"lost", &"negotiation"]:
		phone.show_contract(&"z_%s" % state, "Zoe", "Z", 1, "Hoy", 1, 0, 1, 1, state)
		phone.set_contract_hours_left(&"z_%s" % state, 1.0)
	await process_frame
	_check(not phone.is_banner_shown(), "only active and ready projects warn")
	phone.show_contract(&"c7", "Ana", "A", 1, "Hoy", 1, 0, 1, 1, &"active")
	phone.show_contract(&"c8", "Beto", "B", 1, "Hoy", 1, 1, 1, 1, &"ready")
	phone.set_contract_hours_left(&"c7", 1.0)
	phone.set_contract_hours_left(&"c8", 1.0)
	await process_frame
	_check(phone.is_banner_shown() and banner.get_title().begins_with("2 "), "(%s) two at once share one banner, none is lost" % banner.get_title())
	_check(warnings == [&"c1", &"c1", &"c7", &"c8"], "a shared banner still raises one warning per contract")
	phone.free()


func _test_deadline_muted_and_hidden() -> void:
	var phone: Control = await _phone_with_contracts()
	phone.go_home()
	phone.deadline_warning_hours = 6.0
	var warnings: Array[StringName] = []
	phone.deadline_warning_raised.connect(func(id: StringName) -> void: warnings.append(id))
	phone.set_muted(true)
	phone.set_contract_hours_left(&"c1", 3.0)
	await process_frame
	_check(not phone.is_banner_shown(), "no banner while muted")
	_check(warnings == [&"c1"], "the deadline warning is raised even while muted")
	phone.set_muted(false)
	await process_frame
	_check(phone.is_banner_shown(), "the warning waits and shows when unmuted")
	phone.set_muted(true)
	phone.set_muted(false)
	await process_frame
	_check(not phone.is_banner_shown(), "and only once")
	_check(warnings == [&"c1"], "showing the waiting banner raises no second warning")
	phone.hide()
	phone.show_contract(&"c2", "Fabio", "F", 1, "Hoy", 1, 0, 1, 1, &"active")
	phone.set_contract_hours_left(&"c2", 2.0)
	phone.show_contract(&"c3", "Gone", "G", 1, "Hoy", 1, 0, 1, 1, &"active")
	phone.set_contract_hours_left(&"c3", 2.0)
	phone.remove_contract(&"c3")
	await process_frame
	_check(not phone.is_banner_shown(), "nothing pops up while the phone is hidden")
	phone.show()
	await process_frame
	var banner: Button = phone.find_child("NotificationBanner", true, false)
	_check(phone.is_banner_shown() and banner.get_title().contains("Fabio"), "it shows when the player takes the phone out, without removed contracts")
	phone.free()


func _test_refresh_keeps_nodes_and_focus() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	var cancel: Button = _button(view, &"c1", "Cancel")
	cancel.grab_focus()
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 9, 70, 1, &"active")
	phone.set_contract_hours_left(&"c1", 2.0)
	phone.add_chat_message(&"x1", "Otro", "Hola")
	_check(is_instance_valid(cancel) and _button(view, &"c1", "Cancel") == cancel and cancel.has_focus(), "refreshes keep the buttons and the focus (no lost clicks)")
	_check(_has_text(view.get_card(&"contract", &"c1"), "Trabajo: 9 / 20 uds."), "and update the values")
	phone.remove_contract(&"c1")
	await process_frame
	var owner: Control = root.gui_get_focus_owner()
	_check(owner != null and owner.is_inside_tree(), "removing the focused project leaves the focus on something")
	phone.remove_contract_offer(&"o1")
	_check(_visible_text(view, "Sin contratos por ahora. Los clientes escriben por aquí."), "empty view says so")
	_app(phone).close_contracts()
	# Comment of 2/12: no "Contratos" item in the Mensajes list; projects open their card.
	_check(_app(phone).find_child("ContractsRow", true, false) == null, "Mensajes has no Contratos item in its list")
	phone.free()


func _test_unknown_ids() -> void:
	var phone: Control = await _phone_with_contracts()
	phone.set_contract_state(&"zzz", &"ready")
	phone.set_contract_hours_left(&"zzz", 1.0)
	phone.remove_contract(&"zzz")
	_check(phone.get_contracts().size() == 1, "unknown ids only warn")
	# Setters also work before the phone enters the tree.
	var early: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	early.show_contract(&"c1", "Camila", BRIEF, 200, "Hoy", 20, 5, 70, 1, &"active")
	early.set_contract_hours_left(&"c1", 1.0)
	root.add_child(early)
	await process_frame
	await process_frame
	_check(early.get_contracts().size() == 1 and early.is_banner_shown(), "state sent before _ready is kept and its warning shown")
	early.free()
	phone.free()


func _test_movable_to_crews() -> void:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	phone.contracts_app = &"crews"
	root.add_child(phone)
	await process_frame
	phone.show_contract_offer(&"o1", "Gladys", BRIEF, 1180, "Día 3", 30, 80, 2)
	var accepted: Array = []
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	phone.open_app(&"chateo")
	_check(_app(phone).find_child("ContractsRow", true, false) == null, "with contracts_app = crews, Chateo does not show the view")
	phone.open_app(&"crews")
	_check(_app(phone).find_child("ContractsRow", true, false) != null, "and Crews does (OQ-14, #144)")
	_app(phone).open_contracts()
	(_view(phone).get_card(&"offer", &"o1").find_child("Accept", true, false) as Button).pressed.emit()
	_check(accepted == [&"o1"], "with the same intents")
	phone.free()


func _test_currency_luka_palo() -> void:
	var phone: Control = await _phone_with_contracts()
	var view: Control = _view(phone)
	phone.show_contract_offer(&"o7", "Gladys", "Grande", 12500, "Día 3", 30, 80, 2)
	phone.show_contract(&"c7", "Camila", "Deuda", -1500, "Día 4", 20, 5, 70, 1, &"active")
	_check(_has_text(view.get_card(&"offer", &"o7"), "Pago 12,5 palos"), "the offer shows palos with Spanish decimal comma")
	_check(_has_text(view.get_card(&"contract", &"c7"), "Pago −1,5 palos"), "a negative amount keeps the real minus sign and palos scale")
	_app(phone).open_conversation("Gladys")
	_check(_has_text(_app(phone).find_child("Chat", true, false).find_child("Offer_o7", false, false), "Pago 12,5 palos"), "the offer inside the conversation also uses palos")
	_check(_dollar(phone) == "", "no visible text in the contracts or chat says $ (found: %s)" % _dollar(phone))
	phone.open_team()
	await process_frame
	_check(_dollar(phone) == "", "no visible text in the team view says $ (found: %s)" % _dollar(phone))
	phone.free()


## First Label / Button text under [param node] with a dollar sign, or "".
func _dollar(node: Node) -> String:
	if (node is Label or node is Button) and (node.text as String).contains("$"):
		return node.text
	for child in node.get_children():
		var found: String = _dollar(child)
		if found != "":
			return found
	return ""


func _test_layouts() -> void:
	var phone: Control = await _phone_with_contracts()
	phone.show_contract(&"long", "Gimnasio Músculo Fino con un nombre larguísimo S.A.S. e hijos", "Un encargo muy largo. ".repeat(12), 123456789, "Mañana a las 12:00 en punto si no llueve y si el contador contesta", 100000, 99999, 100, 5, &"ready")
	phone.set_contract_hours_left(&"long", 1.0)
	await process_frame
	await process_frame
	var view: Control = _view(phone)
	_button(view, &"long", "Cancel").pressed.emit()
	await process_frame
	await process_frame
	var screen: Rect2 = view.get_global_rect()
	var header := _app(phone).find_child("Header", true, false) as Control
	_check(screen.position.y >= header.get_global_rect().end.y - 0.5, "the view starts below the header")
	_check(screen.size.x > 300.0 and screen.end.x <= phone.get_global_rect().end.x + 0.5, "the view fits inside the phone")
	_check(_overflow(view.get_card(&"contract", &"long"), screen) == "", "nothing on a long card is wider than the screen: %s" % _overflow(view.get_card(&"contract", &"long"), screen))
	_app(phone).close_contracts()
	_app(phone).open_contracts()
	for i in 4:
		await process_frame
	_check((view.find_child("ContractsScroll", true, false) as ScrollContainer).scroll_vertical == 0, "the view opens at the top")
	_check(_app(phone).find_child("ChatsBack", true, false).has_focus(), "with the focus on its back button")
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
		_check(playground.size == box and _overflow(playground.get_node("Center/Row"), Rect2(Vector2.ZERO, box), true) == "", "the playground fits %s" % box)
		holder.free()
		# The reusable view on its own, outside the phone.
		var holder_view := Control.new()
		holder_view.size = box
		root.add_child(holder_view)
		var alone: Control = (load(VIEW_PATH) as PackedScene).instantiate()
		holder_view.add_child(alone)
		alone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		alone.set_entries([], [])
		await process_frame
		_check(alone.size == box, "the view opens alone and fills %s" % box)
		holder_view.free()


func _test_playground_loop() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	playground.get_node("PhoneStateStub").answer_delay = 0.0
	playground.get_node("ContractsStub").answer_delay = 0.0
	playground.get_node("%OpenContracts").pressed.emit()
	var offer: Dictionary = phone.get_contract_offers()[0]
	_check(offer["work_required"] >= 0 and offer["expected_quality"] >= 0 and offer["difficulty"] >= 0, "the playground offer carries the eight data")
	var view: Control = _view(phone)
	(view.get_card(&"offer", offer["id"]).find_child("Accept", true, false) as Button).pressed.emit()
	await process_frame
	_check(phone.get_contract_offers().is_empty() and phone.get_contracts().size() == 1 and phone.get_contracts()[0]["state"] == &"active", "playground: accept an offer")
	var id: StringName = phone.get_contracts()[0]["id"]
	playground.get_node("%FewHours").pressed.emit()
	await process_frame
	_check(phone.is_banner_shown(), "playground: the near-deadline notification can be seen")
	playground.get_node("%FinishWork").pressed.emit()
	_button(view, id, "Deliver").pressed.emit()
	await process_frame
	_check(phone.get_contracts()[0]["state"] == &"delivered", "playground: deliver it")
	playground.free()


# --- Helpers ---------------------------------------------------------------------

## Phone with one offer (o1) and one active project (c1), contracts view open.
## T-308: a project in negotiation shows its date as the meeting, with one next step.
func _test_negotiation_shows_the_meeting() -> void:
	var phone: Control = await _phone_with_contracts()
	phone.show_contract(&"c2", "Gladys", BRIEF, 900, "Día 5 · 09:00", 20, 0, 70, 1, &"negotiation")
	await process_frame
	var card: Node = _view(phone).get_card(&"contract", &"c2")
	_check(_has_text(card, "Reunión: Día 5 · 09:00") and not _has_text(card, "Entrega: Día 5 · 09:00"),
		"a negotiation card labels its date as the meeting")
	var next_step := card.find_child("NextStep", true, false) as Label
	_check(next_step != null and _visible_text(card, next_step.text) and next_step.text.begins_with("Siguiente:"),
		"a negotiation card shows one next-step line")
	var active_step := _view(phone).get_card(&"contract", &"c1").find_child("NextStep", true, false) as Label
	_check(active_step != null and not active_step.visible, "an active project shows no negotiation next step")
	phone.go_back()
	await process_frame
	var nested: Node = _app(phone).find_child("Deadline", true, false)
	var labels: Array = _app(phone).find_children("Deadline", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(nested != null and labels.has("Reunión: Día 5 · 09:00") and labels.has("Entrega: Día 4, 10:00"),
		"the project rows in Mensajes label the meeting and the delivery apart: %s" % [labels])
	phone.free()


func _phone_with_contracts() -> Control:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	phone.show_contract_offer(&"o1", "Gladys", BRIEF, 1180, "Día 3, 18:00", 30, 80, 2)
	phone.show_contract(&"c1", "Camila", BRIEF, 200, "Día 4, 10:00", 20, 5, 70, 1, &"active")
	phone.open_app(&"chateo")
	_app(phone).open_contracts()
	await process_frame   # the deferred focus settles
	return phone


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _view(phone: Control) -> Control:
	return _app(phone).find_child("ContractsView", true, false) as Control


func _button(view: Control, contract_id: StringName, button_name: String) -> Button:
	return view.get_card(&"contract", contract_id).find_child(button_name, true, false) as Button


## Names of the main action buttons that can be pressed now, sorted.
func _actions(card: Node) -> Array:
	var names: Array = []
	for button_name in ["Accept", "Cancel", "Deliver", "Recover", "Reject"]:
		var button := card.find_child(button_name, true, false) as Button
		if button != null and button.is_visible_in_tree() and not button.disabled:
			names.append(button_name)
	return names


func _has_text(node: Node, text: String) -> bool:
	if node == null:
		return false
	if (node is Label or node is Button) and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _visible_text(node: Node, text: String) -> bool:
	if node is CanvasItem and not node.visible:
		return false
	if (node is Label or node is Button) and node.text == text:
		return true
	for child in node.get_children():
		if _visible_text(child, text):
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
		return ""   # inside the phone things scroll or slide on purpose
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
