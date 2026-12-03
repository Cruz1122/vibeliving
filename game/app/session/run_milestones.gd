extends RefCounted

var profile_submitted := false
var completed_help: Array[StringName] = []


func mark_help(id: StringName) -> void:
	if not completed_help.has(id):
		completed_help.append(id)


func to_save() -> Dictionary:
	return {"profile_submitted": profile_submitted, "completed_help": completed_help.duplicate()}


func from_save(data: Dictionary) -> bool:
	var profile: Variant = data.get("profile_submitted")
	var help_ids: Variant = data.get("completed_help")
	if not (profile is bool) or not (help_ids is Array):
		return false
	var restored: Array[StringName] = []
	for id: Variant in help_ids:
		if not (id is StringName) or id.is_empty() or restored.has(id):
			return false
		restored.append(id)
	profile_submitted = profile
	completed_help = restored
	return true
