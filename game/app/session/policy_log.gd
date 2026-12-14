extends RefCounted
## Enterprise policy decisions in Crews and on the policy screen (AUT-003, T-514): what
## was decided, why, who decided, and the debuff behind a wrong decision. Text only;
## SessionFlow posts it when EnterprisePolicies emits decision_made.

## Stress points above which a wrong decision is blamed on stress (OQ-41).
const STRESS_THRESHOLD := 50.0


## Staff Crews entry for [param decision] (EnterprisePolicies.decision_made) on
## [param day], said by [param author] with [param text] (see [method line]). Routine
## decisions are added quietly (BAL-D7); a wrong one notifies.
static func crews_entry(decision: Dictionary, day: int, author: String, text: String) -> Dictionary:
	return {
		"id": StringName("policy:%s:%s:%d" % [decision.get("offer_id", &""), decision.get("reason", &""), day]),
		"sender": "Equipo", "author": author, "unread": true, "body": "Política · %s" % text,
		"notify": bool(decision.get("wrong", false)),
	}


## Who answers for [param decision]: the coordinator for a wrong assignment, else the
## acquisition employee, else the developer it went to (operations duty has no
## acquisition role). &"" when nobody is named.
static func responsible(decision: Dictionary) -> StringName:
	if decision.get("coordination_error", false):
		return decision.get("coordination_employee", &"")
	var acquisition: StringName = decision.get("acquisition_employee", &"")
	return acquisition if acquisition != &"" else decision.get("assigned_to", &"")


## One sentence: the decision, the reason and, for a wrong one, "Error por <cause>."
## [param assignee] names the developer of an assigned project.
static func line(decision: Dictionary, title: String, assignee: String, cause: String) -> String:
	var matches: bool = decision.get("matches_policies", false)
	var text := ""
	match StringName(decision.get("reason", &"")):
		&"assigned":
			text = "Aceptó «%s»%s. Asignado a %s%s." % [title,
				": cumple tus políticas" if matches else " aunque no cumple tus políticas",
				assignee, ", el menos indicado" if decision.get("coordination_error", false) else ""]
		&"policy_rejected":
			text = "Descartó «%s»: no cumple tus políticas." % title
		&"wrong_discard":
			text = "Descartó «%s» aunque cumple tus políticas." % title
		&"no_free_developer":
			text = "«%s» cumple tus políticas, pero no hay desarrolladores libres." % title
		&"accept_failed":
			text = "No pudo aceptar «%s»." % title
		&"assign_failed":
			text = "Aceptó «%s», pero no pudo asignarlo." % title
		_:
			text = "Revisó «%s»." % title
	if decision.get("wrong", false):
		text += " Error por %s." % cause if not cause.is_empty() else " Error."
	return text


## The debuff behind a wrong decision of [param employee_id] (OQ-41): "distracción",
## "estrés" above 50 stress points, or "" when only the base chance applies.
## [param company] is a CompanyState (or anything with the same two queries).
static func error_cause(company: Object, employee_id: StringName) -> String:
	if company.is_employee_distracted(employee_id):
		return "distracción"
	if company.get_employee_stress_points(employee_id) > STRESS_THRESHOLD:
		return "estrés"
	return ""
