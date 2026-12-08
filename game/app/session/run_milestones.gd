extends RefCounted
## Narrative milestones of one run (#154) that no domain provider already owns:
## the LinkedOut profile, the tutorial helps the player finished or dismissed,
## and the narrative scenes that played. Facts other providers hold are derived
## there instead (first delivery: attributes; Enterprise and the ending:
## progression; the sleep before S04: the clock), so they cannot disagree.
##
## Saved in the existing `milestones` section. The scene list is optional on
## load: a section written before #154 holds only the profile flag and the helps,
## and it still loads with no scene recorded.

const SCENE_RESIGNATION: StringName = &"S01"
const SCENE_PROFILE: StringName = &"S02"
const SCENE_ASERRADOR: StringName = &"S04"
const SCENE_FIRST_NEGOTIATION: StringName = &"S05"
const SCENE_STARTUP: StringName = &"S06"
const SCENE_OFFICE_PRETENDS: StringName = &"S07"
## Scenes this record owns, in story order. The others derive from providers
## (S03, S08, S10, S11) or have nothing to record (S09, an interval).
const RECORDED_SCENES: Array[StringName] = [
	SCENE_RESIGNATION, SCENE_PROFILE, SCENE_ASERRADOR, SCENE_FIRST_NEGOTIATION,
	SCENE_STARTUP, SCENE_OFFICE_PRETENDS,
]

const ANY_ID: Array[StringName] = []

const KEY_PROFILE: String = "profile_submitted"
const KEY_HELP: String = "completed_help"
const KEY_SCENES: String = "completed_scenes"
## The protagonist chosen in «Crea tu personaje» (outfit keys of the cinematics).
## Optional: saves without it keep the cinematics' default protagonist.
const KEY_LOOK: String = "protagonist_look"

var profile_submitted := false
var completed_help: Array[StringName] = []
var completed_scenes: Array[StringName] = []
var protagonist_look: Dictionary = {}


func mark_help(id: StringName) -> void:
	if not completed_help.has(id):
		completed_help.append(id)


## Records [param scene] once. Returns true only the first time, so a replayed
## trigger can tell that the scene already happened.
func mark_scene(scene: StringName) -> bool:
	if not RECORDED_SCENES.has(scene):
		push_warning("RunMilestones: '%s' is not a recorded scene" % scene)
		return false
	if completed_scenes.has(scene):
		return false
	completed_scenes.append(scene)
	return true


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
		KEY_LOOK: protagonist_look.duplicate(),
	}


func from_save(data: Dictionary) -> bool:
	var profile: Variant = data.get(KEY_PROFILE)
	if not (profile is bool):
		return false
	var help_ids: Variant = _unique_ids(data.get(KEY_HELP), ANY_ID)
	# Absent in sections saved before #154.
	var scenes: Variant = _unique_ids(data.get(KEY_SCENES, ANY_ID), RECORDED_SCENES)
	var look: Variant = data.get(KEY_LOOK, {})
	if help_ids == null or scenes == null or not (look is Dictionary):
		return false
	profile_submitted = profile
	completed_help = help_ids
	completed_scenes = scenes
	protagonist_look = (look as Dictionary).duplicate()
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
