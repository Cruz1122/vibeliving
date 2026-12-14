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
## The LinkedOut name and headline the player typed (A16-018). Optional: saves
## from before 1.1 show an empty profile text.
const KEY_PROFILE_NAME: String = "profile_name"
const KEY_PROFILE_HEADLINE: String = "profile_headline"
## The D2 shelf units sold out until the next restock (A20-014):
## `{"sold_units": Array[int], "next_restock": int}` from the world, or empty.
## Optional: saves from before 1.1 start with full shelves.
const KEY_D2_STOCK: String = "d2_stock"
const D2_SOLD_UNITS: String = "sold_units"
const D2_NEXT_RESTOCK: String = "next_restock"

var profile_submitted := false
## Legacy save key from the retired tutorial; kept empty for old readers.
var completed_help: Array[StringName] = []
var completed_scenes: Array[StringName] = []
var protagonist_look: Dictionary = {}
var mission_state: Dictionary = {}
var profile_name := ""
var profile_headline := ""
var d2_stock: Dictionary = {}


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
		KEY_PROFILE_NAME: profile_name,
		KEY_PROFILE_HEADLINE: profile_headline,
		KEY_D2_STOCK: d2_stock.duplicate(true),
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
	var saved_name: Variant = data.get(KEY_PROFILE_NAME, "")
	var saved_headline: Variant = data.get(KEY_PROFILE_HEADLINE, "")
	var shelves: Variant = data.get(KEY_D2_STOCK, {})
	if not (saved_name is String and saved_headline is String and _is_d2_stock(shelves)):
		return false
	profile_submitted = profile
	completed_help = help_ids
	completed_scenes = scenes
	protagonist_look = (look as Dictionary).duplicate()
	mission_state = (missions as Dictionary).duplicate(true)
	profile_name = saved_name
	profile_headline = saved_headline
	d2_stock = (shelves as Dictionary).duplicate(true)
	return true


## Empty, or exactly the sold units (distinct non-negative ints) and a
## non-negative restock day.
static func _is_d2_stock(value: Variant) -> bool:
	if not (value is Dictionary):
		return false
	var state: Dictionary = value
	if state.is_empty():
		return true
	if state.size() != 2 or not state.has_all([D2_SOLD_UNITS, D2_NEXT_RESTOCK]):
		return false
	var next_restock: Variant = state[D2_NEXT_RESTOCK]
	var sold: Variant = state[D2_SOLD_UNITS]
	if not (next_restock is int and next_restock >= 0 and sold is Array):
		return false
	var seen: Dictionary = {}
	for unit: Variant in sold:
		if not (unit is int) or unit < 0 or seen.has(unit):
			return false
		seen[unit] = true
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
