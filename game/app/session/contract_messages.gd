extends RefCounted
## Player-facing lines of the contract lifecycle (T-308): the client's pitch, why an
## Aceptar was refused, and how a delivery went. Text only; SessionFlow decides when.


## The client's pitch for an offer. The tutorial offer (S02/S03) opens as a project at
## once, so its pitch never mentions a meeting nor invites rejecting it.
static func pitch(title: String, payment: int, days: int, is_intro: bool, contracts_app_name: String) -> String:
	if is_intro:
		return "Te escribo por un encargo: %s. Te pago %s y tienes %d días. Acepta y empieza hoy en el computador; cuando esté listo, entrégalo desde %s." % [
			title, CurrencyFormat.format(payment), days, contracts_app_name,
		]
	return "Te escribo por un encargo: %s. Te pago %s y son %d días de trabajo. Si aceptas, nos vemos al día siguiente a las 9. Todavía no es un proyecto: primero esa reunión. Si no te sirve, rechaza." % [
		title, CurrencyFormat.format(payment), days,
	]


## The client's line in its thread when Aceptar is refused for lack of meeting
## furniture: [param setup] is a MeetingFurniture.assess() verdict, [param where] a
## ClientVisits.place_label().
static func refusal_line(setup: Dictionary, where: String) -> String:
	return "%s Para aceptar, pon una mesa y dos sillas juntas en %s. %s" % [
		String(setup.get("line", "")), where, String(setup.get("hint", "")),
	]


## The prompt for the same refusal: what is missing and where.
static func refusal_prompt(setup: Dictionary, where: String) -> String:
	return "Para aceptar: mesa y dos sillas en %s. %s" % [where, String(setup.get("hint", ""))]


## How late a delivery is from [param hours_late] game hours past the deadline hour
## (ContractsState.get_hours_until_deadline, negated): "N h" under a day, else whole
## days. "" when on time (the deadline hour itself is on time, as in ContractsState).
static func late_label(hours_late: int) -> String:
	if hours_late <= 0:
		return ""
	if hours_late < 24:
		return "%d h" % hours_late
	@warning_ignore("integer_division")
	var days := hours_late / 24
	return "%d día%s" % [days, "" if days == 1 else "s"]
