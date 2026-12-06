extends RefCounted
## Records narrative progress that has no other save provider.

const SCENE_RESIGNATION: StringName = &"S01"
const SCENE_PROFILE: StringName = &"S02"
const SCENE_ASERRADOR: StringName = &"S04"
const SCENE_FIRST_NEGOTIATION: StringName = &"S05"
const SCENE_OFFICE_PRETENDS: StringName = &"S07"
const RECORDED_SCENES: Array[StringName] = [
	SCENE_RESIGNATION, SCENE_PROFILE, SCENE_ASERRADOR, SCENE_FIRST_NEGOTIATION, SCENE_OFFICE_PRETENDS,
]

const ANY_ID: Array[StringName] = []

const KEY_PROFILE: String = "profile_submitted"
const KEY_HELP: String = "completed_help"
const KEY_SCENES: String = "completed_scenes"

var profile_submitted := false
var completed_help: Array[StringName] = []
var completed_scenes: Array[StringName] = []


func mark_help(id: StringName) -> void:
	if not completed_help.has(id):
		completed_help.append(id)


func mark_scene(scene: StringName) -> void:
	if not RECORDED_SCENES.has(scene):
		push_warning("RunMilestones: '%s' is not a recorded scene" % scene)
		return
	if not completed_scenes.has(scene):
		completed_scenes.append(scene)


func has_scene(scene: StringName) -> bool:
	return completed_scenes.has(scene)


## El Aserrador unlocks when S04 ends (NAR-007), so the scene is the record.
func is_aserrador_unlocked() -> bool:
	return has_scene(SCENE_ASERRADOR)


func to_save() -> Dictionary:
	return {
		KEY_PROFILE: profile_submitted,
		KEY_HELP: completed_help.duplicate(),
		KEY_SCENES: completed_scenes.duplicate(),
	}


func from_save(data: Dictionary) -> bool:
	var profile: Variant = data.get(KEY_PROFILE)
	if not (profile is bool):
		return false
	var help_ids: Variant = _unique_ids(data.get(KEY_HELP), ANY_ID)
	# Absent in sections saved before #154.
	var scenes: Variant = _unique_ids(data.get(KEY_SCENES, ANY_ID), RECORDED_SCENES)
	if help_ids == null or scenes == null:
		return false
	profile_submitted = profile
	completed_help = help_ids
	completed_scenes = scenes
	return true


## The ids in [param value] as a typed array, or null when it is not an array of
## distinct non-empty StringNames (limited to [param allowed] when it has any).
static func _unique_ids(value: Variant, allowed: Array[StringName]) -> Variant:
	if not (value is Array):
		return null
	var ids: Array[StringName] = []
	for id: Variant in value:
		if not (id is StringName) or id.is_empty() or ids.has(id):
			return null
		if not allowed.is_empty() and not allowed.has(id):
			return null
		ids.append(id)
	return ids
