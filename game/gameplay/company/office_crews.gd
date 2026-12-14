class_name OfficeCrews
extends RefCounted
## Bounded, saveable office conversation history. Messages are presentation data only.

const MAX_MESSAGES := 100
const MAX_EVENTS := 200
const MAX_PENDING := 50
const KINDS: Array[StringName] = [&"start", &"progress", &"blocked", &"late", &"delivered", &"idle"]
const ADMIN_ROLES: Array[StringName] = [&"administrative", &"coordination"]
## Routine updates are added to Crews without a notification (BAL-D7).
const QUIET_KINDS: Array[StringName] = [&"start", &"progress", &"idle"]

var _messages: Array[Dictionary] = []
var _events: Array[StringName] = []
var _pending: Array[Dictionary] = []
var _serial := 0


func publish(event_id: StringName, kind: StringName, sender: Dictionary,
		active_staff: Array[Dictionary], context: Dictionary) -> Array[Dictionary]:
	if event_id == &"" or not KINDS.has(kind) or _events.has(event_id):
		return []
	_events.append(event_id)
	while _events.size() > MAX_EVENTS:
		var expired_event: StringName = _events.pop_front()
		_pending = _pending.filter(func(item: Dictionary) -> bool: return item["event_id"] != expired_event)
	var title: String = str(context.get("title", "el trabajo"))
	var body := _event_text(kind, title, context)
	var sent: Array[Dictionary] = []
	var admin: Dictionary = {}
	for employee in active_staff:
		if ADMIN_ROLES.has(employee.get("role", &"")) and _has_crews_duty(employee):
			admin = employee
			break
	if kind in [&"blocked", &"late"] and admin.is_empty():
		_pending.append({"event_id": event_id, "kind": kind, "title": title, "context": context.duplicate(true)})
		while _pending.size() > MAX_PENDING:
			_pending.pop_front()
	if active_staff.is_empty():
		return sent
	var main := _message(sender.get("display_name", "Tú"), body, event_id)
	main["kind"] = kind
	if QUIET_KINDS.has(kind):
		main["notify"] = false
	sent.append(main)
	if not admin.is_empty() and admin.get("id") != sender.get("id"):
		var answer := _reply_text(kind, title, context)
		var reply := _message(_delegated_author(admin), answer, StringName("%s_admin" % event_id))
		reply["reply_to"] = event_id
		if kind not in [&"blocked", &"late"]:
			reply["unread"] = false
			reply["notify"] = false
		sent.append(reply)
	else:
		var responder := _peer(sender, active_staff)
		if not responder.is_empty():
			var reaction := _message(responder.get("display_name", "Equipo"), _reply_text(kind, title, context), StringName("%s_reaction" % event_id))
			reaction["unread"] = false
			reaction["notify"] = false
			reaction["reply_to"] = event_id
			sent.append(reaction)
	for message in sent:
		_messages.append(message.duplicate(true))
	while _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
	return sent.duplicate(true)


func advance(active_staff: Array[Dictionary]) -> Array[Dictionary]:
	for employee in active_staff:
		if ADMIN_ROLES.has(employee.get("role", &"")) and _has_crews_duty(employee):
			var sent: Array[Dictionary] = []
			for item in _pending:
				var reply := _message(_delegated_author(employee), _reply_text(item["kind"], item["title"], item["context"]), StringName("%s_followup" % item["event_id"]))
				reply["reply_to"] = item["event_id"]
				sent.append(reply)
				_messages.append(reply.duplicate(true))
			_pending.clear()
			while _messages.size() > MAX_MESSAGES:
				_messages.pop_front()
			return sent
	return []


## Posts one Crews warning per seated employee whose pay box is unpaid before
## its first missed settlement (`missed_day == 0`, T-506, GDD-D1). Overdue
## employees (`missed_day > 0`) are already covered by the missed-pay notice, so
## they are skipped here. Only the first warning in the batch sets `notify = true`
## so one day produces one notification cue and one stress charge.
func publish_payroll_warnings(day: int, unpaid: Array[Dictionary]) -> Array[Dictionary]:
	var sent: Array[Dictionary] = []
	var already_notified := false
	for entry: Dictionary in unpaid:
		var emp_id: StringName = entry.get("id", &"")
		if emp_id == &"" or int(entry.get("missed_day", 0)) > 0:
			continue
		var event_id := StringName("payroll_warning_%s_%d" % [emp_id, day])
		if _events.has(event_id):
			continue
		_events.append(event_id)
		while _events.size() > MAX_EVENTS:
			var expired_event: StringName = _events.pop_front()
			_pending = _pending.filter(func(item: Dictionary) -> bool: return item["event_id"] != expired_event)
		var emp_name: String = str(entry.get("display_name", "Equipo"))
		var deficit: int = int(entry.get("deficit", entry.get("salary", 0)))
		var body: String = (
			"%s tiene la caja de nómina sin fondos (faltan %d lucas). Deposita antes del cierre del día %d para que trabaje hoy."
			% [emp_name, deficit, day]
		)
		var warning := _message(emp_name, body, event_id)
		warning["kind"] = &"payroll_warning"
		if already_notified:
			warning["notify"] = false
		else:
			already_notified = true
		sent.append(warning)
		_messages.append(warning.duplicate(true))
	while _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
	return sent.duplicate(true)


## Posts one Crews message when an employee resigns (T-509), naming the employee
## and the reason (`stress`, `unpaid`, or `discipline`).
func publish_resignation_notice(info: Dictionary) -> Array[Dictionary]:
	var emp_id: StringName = info.get("id", &"")
	if emp_id == &"":
		return []
	var day: int = int(info.get("day", 1))
	var event_id := StringName("employee_resigned_%s_%d" % [emp_id, day])
	if _events.has(event_id):
		return []
	_events.append(event_id)
	while _events.size() > MAX_EVENTS:
		var expired_event: StringName = _events.pop_front()
		_pending = _pending.filter(func(item: Dictionary) -> bool: return item["event_id"] != expired_event)
	var emp_name: String = str(info.get("display_name", "Equipo"))
	var reason: StringName = info.get("reason", &"")
	var reason_text: String = ""
	match reason:
		&"stress":
			reason_text = "por estrés extremo"
		&"unpaid":
			reason_text = "por falta de pago en la nómina"
		&"discipline":
			reason_text = "por falta de disciplina"
		_:
			reason_text = "del equipo"
	var body: String = "%s renunció %s. Su avance en el proyecto se conserva y su puesto quedó libre." % [emp_name, reason_text]
	var notice := _message(emp_name, body, event_id)
	notice["kind"] = &"resignation"
	_messages.append(notice.duplicate(true))
	while _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
	return [notice.duplicate(true)]


func get_messages() -> Array[Dictionary]:
	return _messages.duplicate(true)


func to_save() -> Dictionary:
	return {"messages": _messages.duplicate(true), "events": _events.duplicate(), "pending": _pending.duplicate(true), "serial": _serial}


func from_save(data: Dictionary) -> bool:
	if data.size() != 4 or not data.has_all(["messages", "events", "pending", "serial"]):
		return false
	if not (data["messages"] is Array) or not (data["events"] is Array) or not (data["pending"] is Array):
		return false
	var messages: Array = data["messages"]
	var events: Array = data["events"]
	var pending: Array = data["pending"]
	if messages.size() > MAX_MESSAGES or events.size() > MAX_EVENTS or pending.size() > MAX_PENDING \
			or not (data["serial"] is int) or data["serial"] < 0:
		return false
	var seen: Dictionary = {}
	var message_ids: Dictionary = {}
	for event_id in events:
		if not (event_id is StringName) or event_id == &"" or seen.has(event_id):
			return false
		seen[event_id] = true
	var max_serial := 0
	for message in messages:
		if not (message is Dictionary) or not message.has_all(["id", "sender", "author", "body", "unread", "notify", "seq"]):
			return false
		if not (message["id"] is StringName) or not (message["sender"] is String) or not (message["author"] is String) \
				or message["id"] == &"" or message_ids.has(message["id"]) or not (message["body"] is String) \
				or not (message["unread"] is bool) or not (message["notify"] is bool) \
				or not (message["seq"] is int) or message["seq"] <= 0:
			return false
		message_ids[message["id"]] = true
		max_serial = maxi(max_serial, message["seq"])
	for item in pending:
		if not (item is Dictionary) or not item.has_all(["event_id", "kind", "title", "context"]) \
				or not (item["event_id"] is StringName) or not KINDS.has(item["kind"]) \
				or not (item["title"] is String) or not (item["context"] is Dictionary) \
				or item["kind"] not in [&"blocked", &"late"] or not seen.has(item["event_id"]):
			return false
	if data["serial"] < max_serial:
		return false
	_messages.assign(messages.duplicate(true))
	_events.assign(events)
	_pending.assign(pending.duplicate(true))
	_serial = data.get("serial", 0)
	return true


func _message(author: String, body: String, id: StringName) -> Dictionary:
	_serial += 1
	return {"id": id, "sender": "Equipo", "author": author, "body": body, "unread": true, "notify": true, "seq": _serial}


func _has_crews_duty(employee: Dictionary) -> bool:
	var duty: Variant = employee.get("admin_duty", &"")
	if duty is bool:
		return duty
	return duty == &"crews"


func _delegated_author(employee: Dictionary) -> String:
	return "%s · por delegación" % employee.get("display_name", "Administración")


func _peer(sender: Dictionary, active_staff: Array[Dictionary]) -> Dictionary:
	var project_id: Variant = sender.get("project_id", &"")
	if project_id == &"":
		return {}
	for employee in active_staff:
		if employee.get("id") != sender.get("id") and employee.get("role") == &"development" \
				and employee.get("project_id", &"") == project_id:
			return employee
	return {}


func _reply_text(kind: StringName, title: String, context: Dictionary) -> String:
	var progress: Variant = context.get("progress", null)
	var detail: String = str(context.get("detail", ""))
	match kind:
		&"start": return "Ya revisé el alcance de %s; preparo el siguiente paso." % title
		&"progress": return "%s va por %s%%; sigo con la siguiente parte." % [title, str(progress)] if progress != null else "Avancé con %s; sigo con lo siguiente." % title
		&"blocked": return "El bloqueo de %s queda anotado: %s. Coordino una salida." % [title, detail] if not detail.is_empty() else "El bloqueo de %s queda anotado; coordino una salida." % title
		&"late": return "%s tiene atraso%s; reviso qué podemos priorizar." % [title, " · " + detail if not detail.is_empty() else ""]
		&"delivered": return "%s entregado; reviso que todo haya quedado registrado." % title
		_: return "Sin actividad nueva en %s; retomo cuando haya cambios." % title


func _event_text(kind: StringName, title: String, context: Dictionary) -> String:
	match kind:
		&"start": return "Arrancamos %s: alcance y primer paso claros." % title
		&"progress": return "%s avanza%s." % [title, " al %s%%" % context["progress"] if context.has("progress") else ""]
		&"blocked": return "%s bloqueado%s; queda señalado para resolver." % [title, " · " + str(context["detail"]) if context.has("detail") else ""]
		&"late": return "%s está atrasado%s; dejamos constancia y revisamos prioridades." % [title, " · " + str(context["detail"]) if context.has("detail") else ""]
		&"delivered":
			var payment: String = context.get("payment", "")
			return "%s listo y entregado." % title if payment.is_empty() else "%s listo y entregado. Ya entró el pago: %s." % [title, payment]
		_: return "%s sigue sin cambios por ahora." % title
