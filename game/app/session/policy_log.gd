extends RefCounted
## Enterprise policy decisions on the policy screen (AUT-003, T-514): what was decided,
## under which policy, who decided, and the debuff behind a wrong decision. Text and the
## banner rule only; SessionFlow posts it when EnterprisePolicies emits decision_made.

const TeamStyle = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")

## Stress points above which a wrong decision is blamed on stress (OQ-41).
const STRESS_THRESHOLD := 50.0


## The in-game hour of [param day] and [param hour] that wrong decisions share one
## banner in: [method should_alert] lets the first through and holds the rest.
static func hour_tick(day: int, hour: int) -> int:
	return day * 24 + hour


## True when [param decision] is wrong and no wrong decision has alerted in
## [param tick] yet ([param last_tick]). Routine decisions never alert (BAL-D7).
static func should_alert(decision: Dictionary, tick: int, last_tick: int) -> bool:
	return bool(decision.get("wrong", false)) and tick != last_tick


## The policy that decided, as the log names it: the one the offer breaks, else every
## enabled one (it met them all). [param enabled] holds the enabled policy ids.
static func policy_text(decision: Dictionary, enabled: Array) -> String:
	var failed: StringName = decision.get("failed_policy", &"")
	if failed != &"":
		return "la política «%s»" % TeamStyle.POLICY_TEXT.get(failed, String(failed))
	var names := PackedStringArray()
	for policy_id: StringName in enabled:
		names.append(TeamStyle.POLICY_TEXT.get(policy_id, String(policy_id)))
	return "tus políticas" if names.is_empty() else "tus políticas (%s)" % ", ".join(names)


## Who answers for [param decision]: the coordinator for a wrong assignment, else the
## acquisition employee, else the developer it went to (operations duty has no
## acquisition role). &"" when nobody is named.
static func responsible(decision: Dictionary) -> StringName:
	if decision.get("coordination_error", false):
		return decision.get("coordination_employee", &"")
	var acquisition: StringName = decision.get("acquisition_employee", &"")
	return acquisition if acquisition != &"" else decision.get("assigned_to", &"")


## One sentence: the decision, the policy ([param policy], see [method policy_text])
## and, for a wrong one, "Error por <cause>." [param assignee] names the developer of
## an assigned project.
static func line(decision: Dictionary, title: String, assignee: String, cause: String, policy: String) -> String:
	var matches: bool = decision.get("matches_policies", false)
	var text := ""
	match StringName(decision.get("reason", &"")):
		&"assigned":
			text = "Aceptó «%s»%s. Asignado a %s%s." % [title,
				": cumple %s" % policy if matches else " aunque no cumple %s" % policy,
				assignee, ", el menos indicado" if decision.get("coordination_error", false) else ""]
		&"policy_rejected":
			text = "Descartó «%s»: no cumple %s." % [title, policy]
		&"wrong_discard":
			text = "Descartó «%s» aunque cumple %s." % [title, policy]
		&"no_free_developer":
			text = "«%s» cumple %s, pero no hay desarrolladores libres." % [title, policy]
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
