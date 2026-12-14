extends RefCounted
## Narrative milestones of one run (#154) that no domain provider already owns:
## the LinkedOut profile, the optional mission-chain snapshot and the narrative
## scenes that played. `completed_help` is kept only so saves written before the
## mission system still round-trip; no runtime code writes or reads it.
## Facts other providers hold are derived there instead (first delivery:
## attributes; Enterprise and the ending: progression; the sleep before S04:
## the clock), so they cannot disagree.
##
## Saved in the existing `milestones` section. Every extra key is optional on
## load, so a section written before #154 or before the mission chain still loads.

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
## MissionState.to_save(), optional. Empty on saves from before the mission chain.
const KEY_MISSION_STATE: String = "mission_state"

var profile_submitted := false
## Legacy save key from the retired tutorial; kept empty for old readers.
var completed_help: Array[StringName] = []
var completed_scenes: Array[StringName] = []
var protagonist_look: Dictionary = {}
var mission_state: Dictionary = {}


func get_mission_state() -> Dictionary:
	return mission_state.duplicate(true)


func set_mission_state(state: Dictionary) -> void:
	mission_state = state.duplicate(true)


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
		KEY_MISSION_STATE: mission_state.duplicate(true),
	}


func from_save(data: Dictionary) -> bool:
	var profile: Variant = data.get(KEY_PROFILE)
	if not (profile is bool):
		return false
	# Legacy key: optional, and older or hand-edited saves may hold String ids.
	var help_ids: Variant = _unique_ids(_strings_as_names(data.get(KEY_HELP, ANY_ID)), ANY_ID)
	# Absent in sections saved before #154.
	var scenes: Variant = _unique_ids(data.get(KEY_SCENES, ANY_ID), RECORDED_SCENES)
	var look: Variant = data.get(KEY_LOOK, {})
	var missions: Variant = data.get(KEY_MISSION_STATE, {})
	if help_ids == null or scenes == null or not (look is Dictionary) or not (missions is Dictionary):
		return false
	profile_submitted = profile
	completed_help = help_ids
	completed_scenes = scenes
	protagonist_look = (look as Dictionary).duplicate()
	mission_state = (missions as Dictionary).duplicate(true)
	return true


## [param value] with every String element turned into a StringName. Other
## values pass through for [method _unique_ids] to judge.
static func _strings_as_names(value: Variant) -> Variant:
	if not (value is Array):
		return value
	var converted: Array = []
	for id: Variant in value:
		converted.append(StringName(id) if id is String else id)
	return converted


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
