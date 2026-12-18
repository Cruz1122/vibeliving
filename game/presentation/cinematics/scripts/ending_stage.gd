extends Node3D
## Low-poly 3D sets of the ending (#139), in the same style as the title-menu room:
## warm breathing lights, flickering screens, glow, fog and a camera that moves
## slowly on every shot. No particles: the floating dust is only on the title
## screen. Internal to cinematics/: EndingSequence calls play_set()
## on every beat; tests read the query methods at the bottom.
##
## R3's models come in through set_model_library() (id -> PackedScene): the
## people (protagonist, anchor, employee_*, customer_f) are animated with their
## own AnimationPlayer (Reposo, Sentarse, Caminar of the 20-bone Rig_Humano) and
## per-bone gestures on top (Skeleton3D.set_bone_pose_rotation after the clip);
## the D2, the three-floor building, the furniture and the products replace the
## primitive props. A missing id falls back to the figure or prop made of Godot
## primitives, so the scene still works with no models at all. The view never
## loads models by itself.
##
## Each set is built the first time it is shown and kept (hidden) afterwards, so
## only the active set renders. The protagonist keeps the same look in every
## shot (purple hoodie, jeans, dark curly hair, glasses: the colors of
## protagonist.glb) and wears the D2 apron at the shop. The set palettes follow
## the colors of the models (D2 blue and yellow, the building's light stone and
## bronze, graphite furniture).

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
## Dressing of the modular rigs, shared with the character creator.
const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
var _avatar_factory: Script

## Model ids the sets use (set_model_library ignores any other id).
const MODEL_IDS: PackedStringArray = [
	"protagonist", "anchor", "employee_m1", "employee_m2", "employee_f1", "employee_f2", "customer_f",
	"d2", "three_story_luxury_building", "cash_register", "stocked_shelf_d2", "double_sided_gondola_shelf_d2",
	"chest_cooler_d2", "computer_desk", "office_chair", "monitor", "laptop", "potato_chips", "speedmin",
	"small_plant", "tall_plant", "desk_lamp",
]
## Models drawn at x10 by R3 (see _models/README.md): they are placed at scale 0.1.
const TENTH_SCALE: PackedStringArray = ["monitor", "laptop", "potato_chips", "speedmin"]
## Shared mannequin scenes, one per body type. The cast table supplies each outfit.
const RIG_IDS: PackedStringArray = ["rig_male", "rig_female"]
## The 5 skin tones of the rig ('Tono de piel' 1-5, linear RGB of its driver).
const SKIN_TONES: Array[Color] = RigOutfit.SKIN_TONES
## The protagonist's default look (the intro's: hoodie, blue jeans, curly hair,
## rectangular glasses). set_protagonist_look() overrides it (character creator).
const DEFAULT_PROTAGONIST_LOOK: Dictionary = RigOutfit.DEFAULT_LOOKS["male"]
## Outfit of every person on the modular rig: sex, top (1-8 male, 1-2 female),
## bottom (1-8 trousers, 9-10 female skirts), hair (1-4 male, 1-2 female), glasses
## (0 none, 1-3), shoes (0 barefoot, 1 sneakers = default, 2 dress shoes), skin (1-5)
## and optionally hair_color / top_color / bottom_color (a plain color instead of the print)
## and shoes_color (tint of the sneakers' canvas, SNEAKER_CANVAS by default). The intro and the tale add
## their people through _cast_table().
const CAST := {
	"anchor": {"sex": "male", "top": 6, "bottom": 6, "hair": 2, "glasses": 0, "shoes": 2, "skin": 4},
	"employee_m1": {"sex": "male", "top": 1, "bottom": 4, "hair": 1, "glasses": 0, "skin": 2},
	"employee_m2": {"sex": "male", "top": 5, "bottom": 3, "hair": 3, "glasses": 3, "skin": 4},
	"employee_f1": {"sex": "female", "top": 1, "bottom": 1, "hair": 1, "glasses": 2, "skin": 1},
	"employee_f2": {"sex": "female", "top": 2, "bottom": 9, "hair": 2, "glasses": 0, "skin": 5},
	"customer_f": {"sex": "female", "top": 2, "bottom": 3, "hair": 2, "glasses": 0, "skin": 3},
}
## Default tint of the sneakers' off-white canvas (multiplies its print): dark
## slate, so the shoes never read as bare feet.
const SNEAKER_CANVAS := RigOutfit.SNEAKER_CANVAS
## Clips of the Rig_Humano characters and the seated stretch of Sentarse
## (frames 18-36 at 24 fps).
const ANIM_IDLE := &"Reposo"
const ANIM_SIT := &"Sentarse"
const ANIM_WALK := &"Caminar"
## Mannequin clips for someone looking at a phone, standing or seated.
const ANIM_PHONE := &"CelularParado"
const ANIM_PHONE_SIT := &"CelularSentado"
const SIT_FROM := 0.75
const SIT_TO := 1.5

## Colors of the D2 model (facade, logo, furniture) and of the building.
const D2_BLUE := Color(0.129, 0.357, 0.827)       # 215BD3 logo plate, cooler
const D2_BLUE_WALL := Color(0.157, 0.416, 0.729)  # 286ABA facade, walls
const D2_BLUE_NIGHT := Color(0.176, 0.271, 0.439) # 2D4570 fascia, roof
const D2_YELLOW := Color(1.0, 0.898, 0.063)       # FFE510 the "2" of the logo
const D2_WHITE := Color(0.953, 0.973, 0.988)      # F3F8FC frames
const D2_EDGE := Color(0.112, 0.235, 0.485)       # 1C3C7C side of the logo plate
## R3's D2 logo (world/environment/buildings/d2.blend, "Logo D2 · *"): outlines
## traced from the model and reduced to a few points, counter-clockwise, x right,
## y up, in units of the plate height, as x, y pairs. Blue plate with chamfered corners, white
## border, a slanted white "D" (its counter is plate blue) and a yellow "2".
const D2_LOGO_PLATE: Array[float] = [-0.423, -0.5, 0.423, -0.5, 0.473, -0.45, 0.473, 0.45,
	0.423, 0.5, -0.423, 0.5, -0.473, 0.45, -0.473, -0.45]
const D2_LOGO_BORDER_OUT: Array[float] = [-0.385, -0.46, 0.385, -0.46, 0.431, -0.414, 0.431, 0.414,
	0.385, 0.46, -0.385, 0.46, -0.431, 0.414, -0.431, -0.414]
const D2_LOGO_BORDER_IN: Array[float] = [-0.362, -0.433, 0.362, -0.433, 0.405, -0.389, 0.405, 0.389,
	0.362, 0.433, -0.362, 0.433, -0.405, 0.389, -0.405, -0.389]
const D2_LOGO_D: Array[float] = [0.014, -0.342, 0.097, -0.282, 0.134, -0.218, 0.147, -0.175, 0.155, -0.084,
	0.141, 0.014, 0.107, 0.12, 0.086, 0.162, 0.035, 0.228, -0.028, 0.272, -0.063, 0.285, -0.1, 0.291,
	-0.172, 0.286, -0.441, 0.226, -0.293, -0.419]
const D2_LOGO_D_COUNTER: Array[float] = [-0.294, 0.145, -0.196, -0.282, -0.074, -0.253, -0.015, -0.227,
	0.02, -0.181, 0.028, -0.096, 0.002, 0.037, -0.04, 0.125, -0.074, 0.157, -0.138, 0.174]
const D2_LOGO_TWO: Array[float] = [0.239, 0.24, 0.277, 0.245, 0.304, 0.223, 0.308, 0.18, 0.285, 0.136,
	0.163, -0.005, 0.14, -0.079, 0.378, -0.079, 0.378, -0.01, 0.243, -0.01, 0.332, 0.089, 0.363, 0.135,
	0.378, 0.2, 0.365, 0.254, 0.325, 0.294, 0.298, 0.304, 0.265, 0.307, 0.209, 0.295, 0.167, 0.259,
	0.148, 0.193, 0.215, 0.186, 0.218, 0.206]
## Speedmin (world/products/food/speedmin.blend and the can of the MECANICAS
## video): lemon-yellow can, "SPEEDMIN" in condensed charcoal capitals and a
## charcoal lightning bolt under it. The bolt is traced from the model ("SPEEDMIN
## · Rayo"), in units of its height.
const SPEEDMIN_YELLOW := Color(0.98, 0.78, 0.13)  # FAC721 the can
const SPEEDMIN_INK := Color(0.09, 0.1, 0.12)      # 171A1F wordmark and bolt
const SPEEDMIN_BOLT: Array[float] = [0.25, 0.106, 0.051, 0.091, 0.229, 0.5, -0.25, -0.045, -0.299, -0.101,
	-0.25, -0.097, -0.025, -0.079, -0.223, -0.5, 0.25, 0.053, 0.299, 0.11]
const CONCRETE := Color(0.678, 0.694, 0.714)      # ADB1B6 shop floor
const GRAPHITE := Color(0.259, 0.29, 0.31)        # 424A4F furniture frames
const STONE := Color(0.89, 0.875, 0.827)          # E3DFD3 building
const BRONZE := Color(0.557, 0.463, 0.302)        # 8E764D building profiles
## Fictional Admiria's brand (news screen): a parody of a big chip maker's look
## (its green, an eye of curves, wide capitals) with its own shapes and never its
## name.
const ADMIRIA_GREEN := Color(0.463, 0.725, 0.0)   # 76B900 logo plate
const ADMIRIA_INK := Color(0.96, 0.97, 0.94)      # the eye drawn on the plate
const LOGO_ENERGY := 1.0

## Every set this script can build, in the order of the ending.
const SETS: Array[StringName] = [
	&"news_studio",     # fictional newscast: anchor, AI bubble chart, Admiria logo + DESTITUIDO
	&"office_error",    # the stalled office: red ERROR screens, puzzled employees
	&"office_no_code",  # the protagonist in front of a keyboard, hands that hesitate and stop
	&"building_silent", # the three-floor building at night: windows go dark, CERRADO
	&"d2_storefront",   # the D2 facade and the street, the protagonist sweeping in the apron
	&"d2_register",     # the protagonist at the D2 register scanning products, TOTAL
	&"credits_night",   # slow shot of the D2 at night under the credits
]

const OUTLINE := Palette.OUTLINE
const LAMP := Color(1.0, 0.851, 0.541)
## The D2 apron: the D2 is blue and yellow (d2.glb), not green.
const APRON := D2_BLUE
const APRON_DARK := D2_BLUE_NIGHT
const ERROR_RED := Palette.STRESS_CRITICAL
const WINDOW_OFF := Color(0.07, 0.08, 0.2)
## Height of the sidewalks of _street_ground(): people and props standing on
## them start at this height, never at the road's y = 0.
const SIDEWALK_TOP := 0.16
## Scale the game world gives the company's three-floor building.
const ENTERPRISE_SCALE := Vector3(1.26, 1.13, 1.12)

## The protagonist, the same in every shot (colors of protagonist.glb).
const HERO_LOOK := {
	"skin": Color(0.667, 0.51, 0.388), "hair": Color(0.176, 0.133, 0.114), "shirt": Color(0.333, 0.263, 0.42),
	"pants": Color(0.141, 0.282, 0.416), "shoes": Color(0.17, 0.2, 0.24), "hair_style": 3,
	"glasses": true, "hoodie": true,
}
## Fallback looks with the clothes of each R3 character.
const LOOKS := {
	"anchor": {"skin": Color(0.5, 0.353, 0.25), "hair": Color(0.35, 0.235, 0.14), "shirt": Color(0.208, 0.267, 0.318),
		"pants": Color(0.333, 0.36, 0.388), "shoes": Color(0.1, 0.1, 0.12), "hair_style": 0, "tie": D2_WHITE, "collar": true},
	"employee_m1": {"skin": Color(0.62, 0.45, 0.33), "hair": Color(0.67, 0.52, 0.28), "shirt": Color(0.212, 0.478, 0.631),
		"pants": Color(0.29, 0.345, 0.22), "hair_style": 0},
	"employee_m2": {"skin": Color(0.42, 0.28, 0.2), "hair": Color(0.08, 0.06, 0.06), "shirt": Color(0.58, 0.294, 0.263),
		"pants": Color(0.635, 0.545, 0.388), "hair_style": 0},
	"employee_f1": {"skin": Color(0.86, 0.68, 0.55), "hair": Color(0.3, 0.18, 0.1), "shirt": Color(0.475, 0.298, 0.537),
		"pants": Color(0.141, 0.282, 0.416), "hair_style": 1},
	"employee_f2": {"skin": Color(0.55, 0.38, 0.26), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.475, 0.298, 0.537),
		"pants": Color(0.2, 0.2, 0.26), "hair_style": 2},
	"customer_f": {"skin": Color(0.68, 0.46, 0.32), "hair": Color(0.25, 0.16, 0.1), "shirt": Color(0.561, 0.588, 0.757),
		"pants": Color(0.635, 0.545, 0.388), "hair_style": 2},
}
## Rig bones the gestures touch.
## Bones of the trunk, from the hips to the neck.
const TRUNK_BONES: PackedStringArray = ["pelvis", "spine", "chest", "neck"]
const BONES: PackedStringArray = ["pelvis", "spine", "chest", "neck", "head", "clavicle.L", "clavicle.R",
	"upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R",
	"thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R"]

## Turns off camera movement and strong flicker (GDD: limit intensities).
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
## Text of the shop sign at D2 (EndingSequence passes epilogue_location).
@export var location_label: String = "D2":
	set(value):
		location_label = value if not value.strip_edges().is_empty() else "D2"
		for label in _sign_labels:
			if is_instance_valid(label):
				label.text = location_label
				if label.has_meta(&"over_logo"):
					# The D2 model already has its logo: the label only shows another name.
					label.visible = location_label != "D2"
				if label.has_meta(&"logo"):
					# A D2 logo of the set gives way to the label when the shop has another name.
					var logo: Node3D = label.get_meta(&"logo")
					if is_instance_valid(logo):
						logo.visible = location_label == "D2"
						label.visible = not logo.visible
						if label.has_meta(&"board"):
							(label.get_meta(&"board") as Node3D).visible = not logo.visible
## Amount of the slow hand-held sway added to every camera move. # PROVISIONAL (R5: ritmo de cámara)
@export var handheld_amount: float = 1.0

var _sets: Dictionary = {}  # StringName -> Node3D
var _data: Dictionary = {}  # StringName -> Dictionary (actors, shots, env, animated parts)
var _set_id: StringName = &""
var _shot: int = 0
var _shot_seconds: float = 6.0
var _t: float = 0.0
var _pulse: float = 1.0
var _camera: Camera3D
var _env: Environment
var _rng := RandomNumberGenerator.new()
var _mat_cache: Dictionary = {}
var _into: Node3D
var _d: Dictionary = {}
var _sign_labels: Array[Label3D] = []
var _bold: FontVariation
var _models: Dictionary = {}  # String id -> PackedScene
var _protagonist_look: Dictionary = DEFAULT_PROTAGONIST_LOOK.duplicate()
var _warned_absent: Dictionary = {}  # String id -> true (one warning per missing mannequin)


func _ready() -> void:
	# A Viewport always turns physics interpolation back on, so the game's root setting does
	# not reach this world. The camera and the actors move every frame in _process.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 11
	_env = Environment.new()
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.current = true
	add_child(_camera)
	_bold = FontVariation.new()
	_bold.variation_embolden = 0.7
	set_process(false)


## Shows set `id` (building it the first time) and films its shot `shot`, which
## lasts `seconds`. Shots of the same set continue its animation; a new set
## starts it again.
func play_set(id: StringName, shot: int = 0, seconds: float = 6.0) -> void:
	if not _knows_set(id):
		push_warning("EndingStage: unknown set %s" % id)
		return
	if not _sets.has(id):
		_build_set(id)
	var changed := id != _set_id
	for key: StringName in _sets:
		(_sets[key] as Node3D).visible = key == id
	_set_id = id
	_shot = maxi(shot, 0)
	_shot_seconds = maxf(seconds, 0.05)
	_t = 0.0
	_apply_env(_data[id]["env"])
	if changed:
		_reset_set()
	set_process(true)
	_update(0.0)


## Hides every set and stops animating (the sequence is idle).
func stop() -> void:
	for key: StringName in _sets:
		(_sets[key] as Node3D).visible = false
	_set_id = &""
	set_process(false)


## R3's models, id -> PackedScene (ids: MODEL_IDS; others are ignored). Missing
## prop ids fall back to primitives; people without an injected mannequin stay
## hidden and are reported in get_absent_ids(). Sets already built and not on
## screen are dropped, so they are rebuilt with these models next time they show.
func set_model_library(models: Dictionary) -> void:
	_models.clear()
	_warned_absent.clear()
	for key: Variant in models:
		var id := String(key)
		if (_model_ids().has(id) or RIG_IDS.has(id)) and models[key] is PackedScene:
			_models[id] = models[key]
	_drop_hidden_sets()


func set_avatar_factory(factory: Script) -> void:
	_avatar_factory = factory
	_warned_absent.clear()


## The protagonist's outfit on the modular rig: sex ("male"/"female"), top,
## bottom, hair, glasses (0 = none), skin (1-5), optional hair_color. Missing keys
## keep the default look of that sex (RigOutfit.DEFAULT_LOOKS; male =
## DEFAULT_PROTAGONIST_LOOK). The character creator sends its look_confirmed look
## here. Sets already built and not on screen are rebuilt.
func set_protagonist_look(look: Dictionary) -> void:
	# The player's look as chosen: no legacy defaults merged in (they leaked the
	# old female top_color into the cinematics). MannequinAvatar.normalize, in
	# _person, fills whatever the look leaves out, exactly as the creator does.
	_protagonist_look = look.duplicate(true) if not look.is_empty() 		else RigOutfit.default_look("male")
	_drop_hidden_sets()


## The protagonist's outfit in use (DEFAULT_PROTAGONIST_LOOK merged with set_protagonist_look()).
func get_protagonist_outfit() -> Dictionary:
	return _protagonist_look.duplicate()


func _drop_hidden_sets() -> void:
	for key: StringName in _sets.keys():
		if key == _set_id:
			continue
		(_sets[key] as Node3D).queue_free()
		_sets.erase(key)
		_data.erase(key)


## Model ids the sets can use (the modular rigs included).
func get_model_ids() -> PackedStringArray:
	var out := _model_ids().duplicate()
	out.append_array(RIG_IDS)
	return out


## Ids of the injected models (sorted).
func get_injected_model_ids() -> PackedStringArray:
	var out := PackedStringArray(_models.keys())
	out.sort()
	return out


func _process(delta: float) -> void:
	if _set_id == &"":
		return
	_t += delta
	_update(delta)


func _update(delta: float) -> void:
	var d: Dictionary = _data[_set_id]
	var p := clampf(_t / _shot_seconds, 0.0, 1.0)
	if reduce_motion:
		_pulse = 1.0
	else:
		_pulse = 0.78 + 0.22 * sin(_t * 5.5)
		if _rng.randf() < 0.04:
			_pulse *= 0.55
	_place_camera(d, p)
	for actor: Dictionary in d["actors"]:
		_animate_actor(actor)
	match _set_id:
		&"news_studio":
			_animate_news(d, p)
		&"office_error":
			_animate_office(d)
		&"office_no_code":
			_animate_no_code(d)
		&"building_silent":
			_animate_building(d, p)
		&"d2_storefront", &"credits_night":
			_animate_street(d, delta)
		&"d2_register":
			_animate_register(d, p)
		_:
			_animate_extra_set(d, p, delta)


# --- Hooks for the other cinematics -----------------------------------------------
# The intro (#183) and the tale (#184) reuse this stage, its camera, its people
# and its helpers: their scripts extend this one and add their own sets, models
# and gestures through these methods. The ending never calls them.

## True if this stage can build set `id`.
func _knows_set(id: StringName) -> bool:
	return SETS.has(id)


## Model ids this stage accepts in set_model_library().
func _model_ids() -> PackedStringArray:
	return MODEL_IDS


## Outfits of the people of this stage on the modular rig (id -> outfit).
func _cast_table() -> Dictionary:
	return CAST


## Builds a set that is not one of SETS (into `_into`, filling `_d`).
func _build_extra_set(_id: StringName) -> void:
	pass


## Animates a set that is not one of SETS.
func _animate_extra_set(_set_data: Dictionary, _p: float, _delta: float) -> void:
	pass


## Gestures of a rigged actor whose mode the ending does not know.
func _animate_extra_rig(_a: Dictionary, _t: float) -> void:
	pass


# --- Queries (tests and EndingSequence) ---------------------------------------

## The set on screen (&"" when stopped).
func get_set_id() -> StringName:
	return _set_id


## Root node of the set on screen (null when stopped).
func get_active_set() -> Node3D:
	return _sets.get(_set_id) as Node3D if _set_id != &"" else null


## Low-poly people in the set on screen.
func get_actor_count() -> int:
	return (_data[_set_id]["actors"] as Array).size() if _set_id != &"" else 0


## Words painted in the set on screen (signs, screens, stamp), shown or about to show.
func get_painted_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if _set_id != &"":
		_collect_texts(_sets[_set_id], out)
	return out


## Colors of the protagonist in the set on screen ({} if it is not there):
## skin, hair, hoodie, glasses, apron, and model (true when it is protagonist.glb).
func get_protagonist_look() -> Dictionary:
	if _set_id == &"":
		return {}
	for actor: Dictionary in _data[_set_id]["actors"]:
		if actor.get("hero", false):
			var look: Dictionary = actor["look"]
			return {"skin": look["skin"], "hair": look["hair"], "hoodie": look["shirt"],
				"glasses": look.get("glasses", false), "apron": look.get("apron", false),
				"model": actor.get("rig", false)}
	return {}


## Ids of R3's models instanced in the set on screen (one entry per instance).
func get_model_instances() -> PackedStringArray:
	if _set_id == &"":
		return PackedStringArray()
	return PackedStringArray(_data[_set_id]["models"])


## People of the set on screen animated on the real skeleton: one Dictionary
## each with id, clip (current AnimationPlayer clip), seated, skeleton and root.
func get_rigged_actors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _set_id == &"":
		return out
	for actor: Dictionary in _data[_set_id]["actors"]:
		if actor.get("rig", false):
			var player: AnimationPlayer = actor["player"]
			out.append({"id": actor["model_id"], "clip": player.current_animation if player else &"",
				"seated": actor["seated"], "skeleton": actor["skeleton"], "root": actor["root"]})
	return out


## Ids of people in the set on screen whose mannequin was not injected
## (their roots are hidden; people are never drawn with primitives).
func get_absent_ids() -> PackedStringArray:
	var out := PackedStringArray()
	if _set_id == &"":
		return out
	for actor: Dictionary in _data[_set_id]["actors"]:
		if actor.get("absent", false):
			var id := String(actor["model_id"])
			if not out.has(id):
				out.append(id)
	return out


## Current blink factor of screens and lamps (always 1.0 with reduce_motion).
func get_pulse_value() -> float:
	return _pulse


## True if the set on screen has particles emitting (never: the ending has no
## particles, the floating dust belongs to the title screen only).
func is_emitting_particles() -> bool:
	if _set_id == &"":
		return false
	for node in (_sets[_set_id] as Node).find_children("*", "", true, false):
		if (node is CPUParticles3D and (node as CPUParticles3D).emitting) or (node is GPUParticles3D and (node as GPUParticles3D).emitting):
			return true
	return false


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	if node is Label3D:
		out.append((node as Label3D).text)
	for child in node.get_children():
		_collect_texts(child, out)


# --- Camera and environment -------------------------------------------------------

func _place_camera(d: Dictionary, p: float) -> void:
	var shots: Array = d["shots"]
	var s: Dictionary = shots[mini(_shot, shots.size() - 1)]
	var k := 0.5 if reduce_motion else smoothstep(0.0, 1.0, p)
	var pos: Vector3 = (s["from"] as Vector3).lerp(s["to"], k)
	var look: Vector3 = (s["look_from"] as Vector3).lerp(s["look_to"], k)
	if not reduce_motion:
		pos += Vector3(sin(_t * 0.7) * 0.04, sin(_t * 1.1) * 0.025, cos(_t * 0.5) * 0.02) * handheld_amount
	var fov := float(s.get("fov", 50.0))
	if not is_equal_approx(_camera.fov, fov):  # a shot's lens does not change while it plays
		_camera.fov = fov
	_camera.position = pos
	_camera.look_at(look, Vector3.UP)


func _apply_env(e: Dictionary) -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = e["bg"]
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = e["ambient"]
	_env.ambient_light_energy = float(e["ambient_energy"])
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = float(e.get("glow", 0.9))
	_env.glow_bloom = 0.08
	_env.glow_hdr_threshold = 0.9
	_env.fog_enabled = true
	_env.fog_light_color = e["fog"]
	_env.fog_density = float(e["fog_density"])


func _reset_set() -> void:
	var d: Dictionary = _data[_set_id]
	if d.has("windows"):
		for mat: StandardMaterial3D in d["windows"]:
			mat.emission_energy_multiplier = 1.3
	if d.has("scanned"):
		d["scanned"] = 0


# --- Building ------------------------------------------------------------------

func _build_set(id: StringName) -> void:
	_into = Node3D.new()
	_into.name = String(id).to_pascal_case()
	_into.set_meta(&"set_id", id)
	_into.visible = false
	add_child(_into)
	_d = {"actors": [], "shots": [], "env": {}, "models": []}
	match id:
		&"news_studio":
			_build_news()
		&"office_error":
			_build_office()
		&"office_no_code":
			_build_no_code()
		&"building_silent":
			_build_building()
		&"d2_storefront":
			_build_street(false)
		&"credits_night":
			_build_street(true)
		&"d2_register":
			_build_register()
		_:
			_build_extra_set(id)
	_sets[id] = _into
	_data[id] = _d


func _shot_of(from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, fov: float = 50.0) -> Dictionary:
	return {"from": from, "to": to, "look_from": look_from, "look_to": look_to, "fov": fov}


func _env_of(bg: Color, ambient: Color, ambient_energy: float, fog: Color, fog_density: float, glow: float = 0.9) -> Dictionary:
	return {"bg": bg, "ambient": ambient, "ambient_energy": ambient_energy, "fog": fog,
		"fog_density": fog_density, "glow": glow}


## S10: the fictional newscast.
func _build_news() -> void:
	_d["env"] = _env_of(Color(0.06, 0.05, 0.15), Color(0.42, 0.33, 0.72), 0.5, Color(0.25, 0.17, 0.45), 0.02)
	_d["shots"] = [
		_shot_of(Vector3(0.0, 1.78, 3.5), Vector3(0.0, 1.72, 2.7), Vector3(0, 1.78, -2.0), Vector3(0, 1.75, -2.0), 52.0),
		_shot_of(Vector3(-0.7, 2.05, 2.5), Vector3(-1.2, 2.0, 2.0), Vector3(-1.3, 2.32, -3.8), Vector3(-1.5, 2.3, -3.8), 52.0),
		_shot_of(Vector3(1.9, 1.78, 1.1), Vector3(1.2, 1.74, 1.5), Vector3(0.3, 1.62, -1.3), Vector3(0.35, 1.62, -1.3), 48.0),
	]
	# Studio: floor, round platform with a glowing rim, back wall with light strips.
	_box(Vector3(24, 0.2, 16), Vector3(0, -0.1, 0), Color(0.11, 0.09, 0.21))
	_cyl(3.7, 3.7, 0.25, Vector3(0, 0.125, -0.9), Color(0.22, 0.18, 0.4), 14)
	_glow_cyl(3.78, 0.07, Vector3(0, 0.05, -0.9), Palette.CONTROL_TOWER_END, 1.6, 14)
	for i in 6:
		_box(Vector3(24, 0.012, 0.06), Vector3(0, 0.006, 1.5 + i * 1.2), Color(0.16, 0.13, 0.28))
	_box(Vector3(17, 7.5, 0.3), Vector3(0, 3.75, -4.25), Color(0.24, 0.15, 0.42))
	for x: float in [-6.6, -5.2, 5.2, 6.6]:
		_glow(Vector3(0.14, 5.4, 0.05), Vector3(x, 3.0, -4.07), Palette.CONTROL_TOWER_START if absf(x) < 6.0 else Palette.CONTROL_TOWER_END, 1.8)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(5.5, 7.5, 0.3), Vector3(side * 8.2, 3.75, -2.2), Color(0.2, 0.13, 0.36), Vector3(0, -side * 35.0, 0))
		for row in 4:
			_glow(Vector3(3.6, 0.05, 0.04), Vector3(side * 8.0, 1.6 + row * 1.2, -2.0), Color(0.55, 0.36, 1.0), 1.2, Vector3(0, -side * 35.0, 0))
	# The big screen (raised 0.5 m so it clears the lower third): chart on the left, Admiria logo on the right.
	var outer := _into
	_into = _node(outer, Vector3(0, 0.5, 0))
	_box(Vector3(6.8, 3.5, 0.2), Vector3(0, 2.75, -3.98), Color(0.06, 0.06, 0.09))
	var screen := _glow(Vector3(6.5, 3.2, 0.03), Vector3(0, 2.75, -3.865), Color(0.09, 0.1, 0.3), 1.0)
	_d["screen_mat"] = screen.material_override
	_glow(Vector3(0.03, 2.9, 0.01), Vector3(0.15, 2.75, -3.845), Color(0.4, 0.4, 0.7), 0.8)
	_text("BURBUJA DE LA IA", Vector3(-1.6, 3.82, -3.83), 0.26, Palette.TEXT)
	_glow(Vector3(2.9, 0.035, 0.01), Vector3(-1.6, 1.5, -3.84), Palette.TEXT_MUTED, 1.0)
	_glow(Vector3(0.035, 2.2, 0.01), Vector3(-3.0, 2.58, -3.84), Palette.TEXT_MUTED, 1.0)
	var bars: Array[MeshInstance3D] = []
	for i in 9:
		var bar := _glow(Vector3(0.22, 1.0, 0.05), Vector3(-2.75 + i * 0.31, 1.52, -3.82), Palette.BUTTON, 1.5)
		bar.set_meta(&"full", 0.3 + i * 0.2)
		bars.append(bar)
	_d["bars"] = bars
	var arrow := _node(_into, Vector3(-0.75, 2.9, -3.75))
	_glow(Vector3(0.16, 0.75, 0.05), Vector3(0, 0.12, 0), ERROR_RED, 2.2, Vector3.ZERO, arrow)
	for side: float in [-1.0, 1.0]:
		_glow(Vector3(0.16, 0.5, 0.05), Vector3(side * 0.15, -0.36, 0), ERROR_RED, 2.2, Vector3(0, 0, -side * 45.0), arrow)
	_d["arrow"] = arrow
	_admiria_logo(Vector3(1.65, 2.85, -3.8), 3.92)
	var stamp := _node(_into, Vector3(1.65, 1.95, -3.62), Vector3(0, 0, -12))
	for edge: Array in [[Vector3(2.7, 0.07, 0.03), Vector3(0, 0.32, 0)], [Vector3(2.7, 0.07, 0.03), Vector3(0, -0.32, 0)],
			[Vector3(0.07, 0.7, 0.03), Vector3(-1.32, 0, 0)], [Vector3(0.07, 0.7, 0.03), Vector3(1.32, 0, 0)]]:
		_glow(edge[0], edge[1], ERROR_RED, 2.0, Vector3.ZERO, stamp)
	_box(Vector3(2.6, 0.58, 0.02), Vector3(0, 0, -0.02), Color(0.98, 0.93, 0.9), Vector3.ZERO, stamp)
	_text("DESTITUIDO", Vector3(0, 0, 0.03), 0.4, ERROR_RED, Vector3.ZERO, stamp)
	_d["stamp"] = stamp
	_into = outer
	# Anchor desk; no emblem on its front: the lower third and the subtitles cover it.
	var desk_color := Color(0.86, 0.26, 0.47)
	_box(Vector3(3.0, 1.0, 0.9), Vector3(0, 0.75, -0.55), desk_color)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.3, 1.0, 0.9), Vector3(side * 2.05, 0.75, -0.3), desk_color.darkened(0.12), Vector3(0, -side * 22.0, 0))
		_box(Vector3(1.4, 0.08, 1.05), Vector3(side * 2.05, 1.29, -0.35), Color(0.93, 0.9, 0.98), Vector3(0, -side * 22.0, 0))
	_box(Vector3(3.2, 0.08, 1.1), Vector3(0, 1.29, -0.6), Color(0.93, 0.9, 0.98))
	_glow(Vector3(3.0, 0.1, 0.02), Vector3(0, 1.05, -0.09), Palette.BRAND_YELLOW, 1.6)
	_box(Vector3(0.5, 0.02, 0.36), Vector3(-0.85, 1.34, -0.55), Color(0.97, 0.97, 1.0), Vector3(0, 12, 0))
	_cyl(0.07, 0.06, 0.16, Vector3(-0.35, 1.41, -0.45), Palette.BRAND_YELLOW)
	_box(Vector3(0.5, 0.03, 0.34), Vector3(1.05, 1.35, -0.75), Color(0.15, 0.15, 0.2))
	_glow(Vector3(0.46, 0.28, 0.01), Vector3(1.05, 1.5, -0.935), Palette.CONTROL_TOWER_END, 1.2, Vector3(-15, 0, 0))
	_box(Vector3(0.5, 0.32, 0.02), Vector3(1.05, 1.5, -0.915), Color(0.75, 0.75, 0.82), Vector3(-15, 0, 0))
	_glow_cyl(0.04, 0.012, Vector3(1.05, 1.5, -0.9), Palette.BRAND_YELLOW, 1.4, 8, Vector3(75, 0, 0))
	# Side monitors on stands: they blink red after the crash.
	var side_mats: Array[StandardMaterial3D] = []
	for side: float in [-1.0, 1.0]:
		var x := side * 4.4
		_cyl(0.05, 0.05, 1.6, Vector3(x, 1.05, -1.6), Color(0.12, 0.12, 0.16))
		_box(Vector3(1.5, 0.95, 0.12), Vector3(x, 2.25, -1.6), Color(0.06, 0.06, 0.09), Vector3(0, -side * 20.0, 0))
		var monitor := _glow(Vector3(1.38, 0.83, 0.02), Vector3(x + side * -0.02, 2.25, -1.53), Palette.CONTROL_TOWER_END, 1.3, Vector3(0, -side * 20.0, 0))
		side_mats.append(monitor.material_override)
		_box(Vector3(0.9, 0.06, 0.6), Vector3(x, 0.28, -1.6), Color(0.12, 0.12, 0.16))
	_d["side_mats"] = side_mats
	# Studio lights on stands.
	for side: float in [-1.0, 1.0]:
		var x := side * 6.0
		_cyl(0.05, 0.05, 3.2, Vector3(x, 1.6, 1.0), Color(0.14, 0.14, 0.18))
		_box(Vector3(0.6, 0.45, 0.5), Vector3(x, 3.3, 1.0), Color(0.14, 0.14, 0.18), Vector3(15, side * 35.0, 0))
		_glow(Vector3(0.5, 0.36, 0.02), Vector3(x - side * 0.14, 3.24, 0.78), LAMP, 2.6, Vector3(15, side * 35.0, 0))
	# The anchor, standing behind the desk.
	# A step further back and higher than the desk top (y 1.33): his talking
	# hands move above it instead of through it.
	var anchor := _person("anchor", Vector3(0.4, 0.36, -1.5), -6.0, &"talk")
	_d["anchor"] = anchor
	# Key light on the anchor's face (the studio lights are behind him).
	_light(Vector3(1.0, 2.3, 0.7), LAMP, 1.3, 4.5)
	_light(Vector3(0, 3.4, 2.2), LAMP, 2.0, 10.0)
	_light(Vector3(-4.0, 3.2, -2.6), Palette.CONTROL_TOWER_START, 1.6, 7.0)
	_light(Vector3(4.0, 3.2, -2.6), Palette.CONTROL_TOWER_END, 1.4, 7.0)
	_d["screen_light"] = _light(Vector3(0, 2.6, -3.0), Palette.BUTTON, 1.2, 5.0)


## Admiria's logo on the news screen: a green hexagonal plate with an eye made
## of concentric curves (two lids, two open iris rings turned like a spiral, a
## pupil) and the wide uppercase wordmark above it at height `wordmark_y`.
func _admiria_logo(center: Vector3, wordmark_y: float) -> Node3D:
	var logo := _node(_into, center)
	logo.name = "AdmiriaLogo"
	var tile := _glow_cyl(0.66, 0.08, Vector3.ZERO, ADMIRIA_GREEN, LOGO_ENERGY, 6, Vector3(90, 0, 0), logo)
	tile.name = "Tile"
	_d["logo_mat"] = tile.material_override
	var ink := _glow_mat(ADMIRIA_INK, 1.0)
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var front := 0.05
	_eye_arc(logo, "EyeArcTop", Vector3(0, -0.38, front), 0.62, 0.07, 38.0, 142.0, ink)
	_eye_arc(logo, "EyeArcBottom", Vector3(0, 0.38, front), 0.62, 0.07, 218.0, 322.0, ink)
	_eye_arc(logo, "EyeArcIris", Vector3(0, 0, front), 0.19, 0.05, 70.0, 340.0, ink, true)
	_eye_arc(logo, "EyeArcInner", Vector3(0, 0, front), 0.11, 0.04, 250.0, 520.0, ink, true)
	var pupil := _add_mesh(_cyl_mesh(0.045, 0.045, 0.02, 8), Vector3(0, 0, front), ink, Vector3(90, 0, 0), logo)
	pupil.name = "Pupil"
	# Wide capitals: the bold font stretched sideways, with a little letter spacing.
	var wide := FontVariation.new()
	wide.variation_embolden = 0.8
	wide.spacing_glyph = 4
	var word := _text("ADMIRIA", Vector3(0, wordmark_y - center.y, -0.03), 0.34, Palette.TEXT, Vector3.ZERO, logo)
	word.name = "Wordmark"
	word.font = wide
	word.scale.x = 1.4
	return logo


## One curved stroke of the Admiria eye: a flat low-poly ring segment around
## `at` (in the XY plane of `parent`), from `from_deg` to `to_deg`.
func _eye_arc(parent: Node3D, part: String, at: Vector3, radius: float, width: float, from_deg: float, to_deg: float, mat: Material, ring: bool = false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var segments := maxi(4, int(absf(to_deg - from_deg) / 15.0))
	var inner := radius - width * 0.5
	var outer := radius + width * 0.5
	for i in segments:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / segments))
		var b := deg_to_rad(lerpf(from_deg, to_deg, float(i + 1) / segments))
		var quad: Array[Vector3] = [Vector3(cos(a), sin(a), 0) * inner, Vector3(cos(a), sin(a), 0) * outer,
			Vector3(cos(b), sin(b), 0) * outer, Vector3(cos(b), sin(b), 0) * inner]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(quad[k])
	var arc := _add_mesh(st.commit(), at, mat, Vector3.ZERO, parent)
	arc.name = part
	arc.set_meta(&"radius", radius)
	if ring:
		arc.set_meta(&"ring", true)
	return arc


## R3's D2 logo in low poly, `height` m tall, facing +z: the blue plate with
## chamfered corners and a darker edge, the white border, the slanted white "D"
## and the yellow superscript "2" (outlines of d2.blend). `glow` > 0 lights it
## from inside (night). Used where the D2 model is not injected.
func _d2_logo(parent: Node3D, pos: Vector3, height: float, glow: float = 0.0) -> Node3D:
	var logo := _node(parent, pos)
	logo.name = "D2Logo"
	var depth := height * 0.054
	var step := height * 0.006
	var blue := _logo_mat(D2_BLUE, glow)
	var white := _logo_mat(D2_WHITE, glow * 1.3)
	_flat_shape(D2_LOGO_PLATE, height, 0.0, blue, logo, "Plate")
	_shape_rim(D2_LOGO_PLATE, height, depth, _logo_mat(D2_EDGE, glow * 0.6), logo, "Edge")
	_flat_shape(D2_LOGO_PLATE, height, -depth, _logo_mat(D2_EDGE, glow * 0.6), logo, "Back")
	_flat_shape(D2_LOGO_BORDER_OUT, height, step, white, logo, "Border")
	_flat_shape(D2_LOGO_BORDER_IN, height, step * 2.0, blue, logo, "BorderInside")
	_flat_shape(D2_LOGO_D, height, step * 3.0, white, logo, "LetterD")
	_flat_shape(D2_LOGO_D_COUNTER, height, step * 4.0, blue, logo, "LetterDCounter")
	_flat_shape(D2_LOGO_TWO, height, step * 3.0, _logo_mat(D2_YELLOW, glow * 1.3), logo, "LetterTwo")
	return logo


## A copy of the logo of R3's D2 model (its "Logo D2" meshes: plate, border, D
## and 2), `height` m tall and centered at `pos`. Null if the model has no logo.
func _d2_logo_from_model(shell: Node3D, pos: Vector3, height: float) -> Node3D:
	var parts: Array[MeshInstance3D] = []
	for node in shell.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).contains("Logo D2"):
			parts.append(node as MeshInstance3D)
	var plate := _mesh_named(shell, "Placa azul")
	if plate == null or parts.is_empty():
		return null
	var box := _box_in_set(plate)
	var fit := height / maxf(box.size.y, 0.01)
	var logo := _node(_into, pos)
	logo.name = "D2Logo"
	var to_logo := Transform3D(Basis.from_scale(Vector3.ONE * fit), -box.get_center() * fit)
	for part in parts:
		var copy := part.duplicate() as MeshInstance3D
		copy.transform = to_logo * (_into.global_transform.affine_inverse() * part.global_transform)
		logo.add_child(copy)
	return logo


## A Speedmin poster on a shop window, like the label of the can: lemon-yellow
## sheet with a charcoal edge, "SPEEDMIN" in condensed capitals and the bolt.
func _speedmin_poster(pos: Vector3, tilt_deg: float) -> Node3D:
	var poster := _node(_into, pos, Vector3(0, 0, tilt_deg))
	poster.name = "SpeedminPoster"
	_box(Vector3(1.08, 1.32, 0.02), Vector3(0, 0, -0.012), SPEEDMIN_INK, Vector3.ZERO, poster)
	_box(Vector3(1.0, 1.24, 0.03), Vector3.ZERO, SPEEDMIN_YELLOW, Vector3.ZERO, poster)
	_speedmin_word(Vector3(0, 0.36, 0.02), 0.25, poster)
	_flat_shape(SPEEDMIN_BOLT, 0.62, 0.0, _logo_mat(SPEEDMIN_INK, 0.0), _node(poster, Vector3(0, -0.15, 0.018)), "Bolt")
	return poster


## The Speedmin wordmark: charcoal capitals, heavy and narrow like the can's.
func _speedmin_word(pos: Vector3, height: float, parent: Node3D) -> Label3D:
	var word := _text("SPEEDMIN", pos, height, SPEEDMIN_INK, Vector3.ZERO, parent, false)
	word.name = "SpeedminWord"
	var heavy := FontVariation.new()
	heavy.variation_embolden = 1.1
	word.font = heavy
	word.scale.x = 0.74
	return word


## A Speedmin can in primitives (when speedmin.glb is not injected): an
## eight-sided lemon-yellow can with an aluminium lid, the wordmark and the bolt.
func _speedmin_can(pos: Vector3) -> Node3D:
	var can := _node(_into, pos)
	can.name = "SpeedminCan"
	_cyl(0.075, 0.075, 0.2, Vector3.ZERO, SPEEDMIN_YELLOW, 8, Vector3.ZERO, can)
	_cyl(0.066, 0.075, 0.02, Vector3(0, 0.11, 0), Color(0.66, 0.68, 0.72), 8, Vector3.ZERO, can)
	_speedmin_word(Vector3(0, 0.045, 0.076), 0.026, can)
	_flat_shape(SPEEDMIN_BOLT, 0.07, 0.0, _logo_mat(SPEEDMIN_INK, 0.0), _node(can, Vector3(0, -0.03, 0.077)), "Bolt")
	return can


## Material of the logos: lit color, or lit from inside when `glow` > 0. Seen
## from both sides, so a flat shape never vanishes behind its back face.
func _logo_mat(color: Color, glow: float) -> StandardMaterial3D:
	var mat := _glow_mat(color, glow) if glow > 0.0 else StandardMaterial3D.new()
	if glow <= 0.0:
		mat.albedo_color = color
		mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## A flat low-poly shape facing +z: polygon `points` (counter-clockwise, x right,
## y up) scaled by `size`, `z` m in front of `parent`.
func _flat_shape(outline: Array[float], size: float, z: float, mat: Material, parent: Node3D, part: String) -> MeshInstance3D:
	var points := _polygon(outline)
	var tris := Geometry2D.triangulate_polygon(points)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for i in range(0, tris.size(), 3):
		for k: int in [0, 2, 1]:  # Godot's front faces wind clockwise
			var p := points[tris[i + k]] * size
			st.add_vertex(Vector3(p.x, p.y, 0.0))
	var node := _add_mesh(st.commit(), Vector3(0, 0, z), mat, Vector3.ZERO, parent)
	node.name = part
	return node


## Points of an outline written as x, y pairs.
func _polygon(outline: Array[float]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, outline.size() - 1, 2):
		points.append(Vector2(outline[i], outline[i + 1]))
	return points


## The side walls of polygon `points` (scaled by `size`), from z = 0 back to -depth.
func _shape_rim(outline: Array[float], size: float, depth: float, mat: Material, parent: Node3D, part: String) -> MeshInstance3D:
	var points := _polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a := points[i] * size
		var b := points[(i + 1) % points.size()] * size
		st.set_normal(Vector3(b.y - a.y, a.x - b.x, 0.0).normalized())
		var quad: Array[Vector3] = [Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), Vector3(b.x, b.y, -depth), Vector3(a.x, a.y, -depth)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(quad[k])
	var node := _add_mesh(st.commit(), Vector3.ZERO, mat, Vector3.ZERO, parent)
	node.name = part
	return node


## S11, beat 1: the stalled office with every screen in error.
func _build_office() -> void:
	_d["env"] = _env_of(Color(0.08, 0.04, 0.11), Color(0.55, 0.32, 0.5), 0.4, Color(0.4, 0.1, 0.18), 0.028)
	_d["shots"] = [_shot_of(Vector3(-3.2, 2.05, 6.4), Vector3(-0.6, 1.95, 6.0), Vector3(-1.0, 1.25, -1.5), Vector3(0.6, 1.25, -1.5), 52.0)]
	_office_room(Color(0.37, 0.3, 0.52))
	# Poster of the in-game "Torre de control" app, crossed out.
	_box(Vector3(2.0, 1.15, 0.05), Vector3(-4.3, 2.6, -4.86), Color(0.5, 0.2, 0.62))
	_text("Torre de control", Vector3(-4.3, 2.85, -4.82), 0.2, Palette.TEXT)
	_text("SIN SERVICIO", Vector3(-4.3, 2.45, -4.82), 0.24, Palette.BRAND_YELLOW)
	for angle: float in [24.0, -24.0]:
		_glow(Vector3(2.1, 0.07, 0.02), Vector3(-4.3, 2.6, -4.8), ERROR_RED, 1.6, Vector3(0, 0, angle))
	var err := _glow_mat(ERROR_RED, 1.8)
	_d["err_mat"] = err
	for row in 2:
		for col in 3:
			_work_desk(Vector3(-3.4 + col * 3.4, 0, -3.1 + row * 2.4), err, col != row)
	var red_lights: Array[OmniLight3D] = []
	for row in 2:
		red_lights.append(_light(Vector3(0, 1.4, -2.7 + row * 2.4), ERROR_RED, 1.1, 6.0))
	_d["red_lights"] = red_lights
	_d["ceiling_light"] = _light(Vector3(0.0, 3.5, 0.5), LAMP, 1.3, 9.0)
	_d["ceiling_mat"] = (_into.get_meta(&"ceiling_mats") as Array)[1]
	# People: one seated at the back row (back to us, looking around), one shrugging
	# at the middle desk, two standing in the aisle, the protagonist in front.
	_seat(_person("employee_m1", Vector3(-3.4, 0, -2.75), 180.0, &"seated_look", true))
	_seat(_person("employee_f1", Vector3(0.0, 0, -0.35), 180.0, &"seated_shrug", true))
	_person("employee_f2", Vector3(-2.0, 0, 1.1), 24.0, &"crossed")
	_person("employee_m2", Vector3(2.3, 0, 0.9), -32.0, &"hands_head")
	# Between the two people behind him through the whole camera move: he hid one of them.
	_person("protagonist", Vector3(0.35, 0, 2.2), -12.0, &"look")
	_light(Vector3(-0.6, 2.4, 4.2), Color(1.0, 0.82, 0.7), 1.0, 6.0)


## S11, beat 2: nobody can program by hand. The protagonist at the keyboard.
func _build_no_code() -> void:
	_d["env"] = _env_of(Color(0.07, 0.05, 0.14), Color(0.48, 0.38, 0.75), 0.5, Color(0.22, 0.15, 0.42), 0.03)
	_d["shots"] = [_shot_of(Vector3(1.35, 1.75, 1.95), Vector3(0.95, 1.55, 1.4), Vector3(-0.1, 1.05, -0.35), Vector3(-0.1, 1.0, -0.3), 50.0)]
	_office_room(Color(0.33, 0.27, 0.5))
	# The protagonist's desk, monitor with an empty editor and a blinking caret.
	var top := 0.76
	var desk := _spawn("computer_desk", Vector3.ZERO)
	if desk != null:
		top = _box_in_set(desk).end.y
		var screen := _monitor(Vector3(0, top, -0.16), _glow_mat(Color(0.09, 0.07, 0.2), 1.2), false)
		var size := (screen.mesh as BoxMesh).size
		_editor(screen.position + Vector3(0, 0, 0.004), size.x, size.y)
		_box(Vector3(0.44, 0.02, 0.15), Vector3(0, top + 0.01, 0.12), Color(0.16, 0.17, 0.19))
		for row in 3:
			for col in 9:
				_box(Vector3(0.036, 0.012, 0.03), Vector3(-0.17 + col * 0.0425, top + 0.024, 0.08 + row * 0.04), Color(0.694, 0.722, 0.741))
		_box(Vector3(0.06, 0.025, 0.1), Vector3(0.34, top + 0.012, 0.13), Color(0.694, 0.722, 0.741))
		_cyl(0.045, 0.04, 0.11, Vector3(-0.42, top + 0.055, 0.05), Palette.DOPAMINE)
		# Turned toward the monitor (at -30 its head looked away, to the right).
		if _spawn("desk_lamp", Vector3(0.48, top, -0.16), 150.0) == null:
			_cyl(0.06, 0.15, 0.16, Vector3(0.5, top + 0.5, -0.2), Palette.STRESS, 8, Vector3(0, 0, 30))
	else:
		_box(Vector3(2.0, 0.07, 1.0), Vector3(0, 0.76, 0), Color(0.93, 0.9, 0.96))
		for x: float in [-0.9, 0.9]:
			_box(Vector3(0.06, 0.74, 0.9), Vector3(x, 0.37, 0), Color(0.42, 0.4, 0.5))
		_box(Vector3(0.12, 0.3, 0.12), Vector3(0, 0.93, -0.32), Color(0.1, 0.1, 0.13))
		_box(Vector3(1.2, 0.74, 0.06), Vector3(0, 1.32, -0.34), Color(0.08, 0.08, 0.11))
		_glow(Vector3(1.12, 0.66, 0.01), Vector3(0, 1.32, -0.305), Color(0.09, 0.07, 0.2), 1.2)
		_editor(Vector3(0, 1.32, -0.3), 1.12, 0.66)
		# Keyboard with rows of keys, mouse, mug and a desk lamp.
		_box(Vector3(0.72, 0.03, 0.24), Vector3(0, 0.805, 0.12), Color(0.16, 0.15, 0.2))
		for row in 3:
			for col in 10:
				_box(Vector3(0.05, 0.02, 0.05), Vector3(-0.29 + col * 0.064, 0.825, 0.05 + row * 0.068), Color(0.86, 0.84, 0.92))
		_box(Vector3(0.07, 0.03, 0.11), Vector3(0.52, 0.805, 0.14), Color(0.86, 0.84, 0.92))
		_cyl(0.06, 0.05, 0.13, Vector3(-0.62, 0.86, 0.05), Palette.DOPAMINE)
		_cyl(0.1, 0.12, 0.04, Vector3(0.78, 0.81, -0.25), OUTLINE)
		_cyl(0.02, 0.02, 0.42, Vector3(0.78, 1.02, -0.25), OUTLINE, 6, Vector3(0, 0, 18))
		_cyl(0.06, 0.15, 0.16, Vector3(0.68, 1.26, -0.2), Palette.STRESS, 8, Vector3(0, 0, 30))
	_light(Vector3(0.6, top + 0.4, -0.1), LAMP, 1.2, 2.6)
	_light(Vector3(0, top + 0.6, 0.1), Color(0.55, 0.45, 1.0), 1.1, 2.4)
	# The protagonist, seated, facing the screen.
	_d["keys"] = Vector3(0, top, 0.12)
	var hero := _person("protagonist", Vector3(0, 0, 0.25), 180.0, &"type_hesitate", true)
	_seat(hero)
	var marks: Array[Label3D] = []
	for i in 3:
		marks.append(_text("?", Vector3(-0.3 + i * 0.28, 1.38, 0.55), 0.2 + 0.05 * (i % 2), Palette.BRAND_YELLOW, Vector3(0, 155, 0)))
	for mark in marks:
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_d["marks"] = marks
	# A colleague in the back, just as lost.
	_work_desk(Vector3(-2.4, 0, -2.6), _glow_mat(Color(0.09, 0.07, 0.2), 1.0), true)
	_person("employee_f1", Vector3(-2.4, 0, -1.7), 160.0, &"hands_head")


## S11, beat 3: the three-floor building goes dark at night and closes.
func _build_building() -> void:
	_d["env"] = _env_of(Color(0.07, 0.08, 0.24), Color(0.32, 0.36, 0.75), 0.5, Color(0.12, 0.14, 0.34), 0.011)
	_d["shots"] = [_shot_of(Vector3(0.6, 1.7, 15.5), Vector3(0.0, 3.6, 18.5), Vector3(0, 4.4, -2.0), Vector3(0, 4.9, -2.0), 50.0)]
	_street_ground(Color(0.15, 0.14, 0.22), Color(0.38, 0.36, 0.48))
	_sky(true)
	# Company building: R3's three_story_luxury_building (front at z = 0) or three
	# primitive floors. Windows go dark one by one, a shutter rolls down, CERRADO.
	var windows: Array[StandardMaterial3D] = []
	var door := AABB(Vector3(-0.95, 0, 0), Vector3(1.9, 2.3, 0.05))
	var building := _spawn("three_story_luxury_building", Vector3(0, 0, -5.6))
	if building != null:
		# The same proportions as the company's building in the game world
		# (model_playtest_map.gd ENTERPRISE_SCALE).
		building.scale *= ENTERPRISE_SCALE
		# Keep its front on z = 0 (the scale pushes it toward the street).
		building.position.z -= _box_in_set(building).end.z
	var glass: Array[MeshInstance3D] = []
	if building != null:
		glass = _glass_meshes(building)
	if not glass.is_empty():
		var bounds := _box_in_set(building)
		for mesh: MeshInstance3D in glass:
			for pane in _panes(mesh):
				# Front windows and balcony doors only: thin in z, tall (not the
				# balcony railings) and on the front of the building.
				if pane.size.z < 0.12 and pane.size.x > 0.25 and pane.size.y > 1.2 and pane.end.z > bounds.end.z - 2.0:
					windows.append(_pane_glow(pane, LAMP, 1.3, 0.02).material_override)
		var leaves: Array[Node3D] = []
		for node in building.find_children("Entrada del edificio*", "Node3D", true, false):
			leaves.append(node)
		if not leaves.is_empty():
			door = _box_in_set(leaves[0])
			for leaf in leaves:
				door = door.merge(_box_in_set(leaf))
		_light(Vector3(0, 4.5, 3.0), Color(0.75, 0.8, 1.0), 1.0, 12.0)
	else:
		_box(Vector3(8.4, 9.0, 5.0), Vector3(0, 4.5, -2.5), STONE.darkened(0.25))
		for y: float in [3.0, 6.0, 9.0]:
			_box(Vector3(8.7, 0.22, 5.3), Vector3(0, y, -2.5), BRONZE)
		_box(Vector3(3.4, 1.0, 0.25), Vector3(0, 9.8, -1.0), Color(0.341, 0.357, 0.369))
		var slots: Array[Vector3] = []
		for x: float in [-3.1, -1.85, 1.85, 3.1]:
			slots.append(Vector3(x, 1.55, 0.03))
		for floor_y: float in [4.5, 7.5]:
			for i in 5:
				slots.append(Vector3(-3.2 + i * 1.6, floor_y, 0.03))
		for slot in slots:
			_box(Vector3(1.15, 1.55, 0.06), slot + Vector3(0, 0, -0.02), BRONZE.darkened(0.3))
			var win := _glow(Vector3(0.95, 1.35, 0.05), slot, LAMP, 1.3)
			windows.append(win.material_override)
		_glow(Vector3(1.9, 2.3, 0.04), Vector3(0, 1.15, 0.02), Color(0.208, 0.357, 0.424), 0.5)
	var order: Array[int] = []
	for i in windows.size():
		order.append(i)
	order.shuffle()
	_d["windows"] = windows
	_d["window_order"] = order
	# Entrance: a shutter that rolls down over the door, and the CERRADO sign above.
	var front := door.end.z + 0.08
	var shutter := _node(_into, Vector3(door.get_center().x, door.end.y + 0.05, front))
	var width := door.size.x + 0.2
	_box(Vector3(width, door.size.y + 0.05, 0.05), Vector3(0, -(door.size.y + 0.05) * 0.5, 0), Color(0.62, 0.63, 0.64), Vector3.ZERO, shutter)
	for i in int(door.size.y / 0.3):
		_box(Vector3(width, 0.03, 0.06), Vector3(0, -0.2 - i * 0.3, 0.01), Color(0.45, 0.47, 0.49), Vector3.ZERO, shutter)
	_d["shutter"] = shutter
	_box(Vector3(width + 0.2, 0.25, 0.3), Vector3(door.get_center().x, door.end.y + 0.15, front + 0.03), BRONZE)
	var closed := _node(_into, Vector3(door.get_center().x, door.position.y + door.size.y * 0.62, front + 0.12))
	_glow(Vector3(maxf(width + 0.3, 2.3), 0.72, 0.1), Vector3.ZERO, ERROR_RED, 1.6, Vector3.ZERO, closed)
	_text("CERRADO", Vector3(0, 0, 0.07), 0.5, Palette.TEXT, Vector3.ZERO, closed)
	_d["closed"] = closed
	_d["closed_mat"] = (closed.get_child(0) as MeshInstance3D).material_override
	# Neighbors keep their lights on.
	var blinkers: Array[StandardMaterial3D] = []
	for spec: Array in [[-10.5, 13.0, 6.0, Color(0.3, 0.32, 0.4)], [10.5, 7.0, 6.0, Color(0.42, 0.36, 0.34)],
			[-17.5, 9.0, 5.0, Color(0.25, 0.27, 0.36)], [17.0, 11.0, 5.0, Color(0.34, 0.33, 0.4)]]:
		var bx: float = spec[0]
		var bh: float = spec[1]
		var bw: float = spec[2]
		_box(Vector3(bw, bh, 5.0), Vector3(bx, bh * 0.5, -3.5), spec[3])
		_box(Vector3(bw + 0.3, 0.3, 5.3), Vector3(bx, bh, -3.5), (spec[3] as Color).darkened(0.25))
		for row in int((bh - 1.5) / 1.6):
			for col in 3:
				var lit := _rng.randf() < 0.55
				var w := _glow(Vector3(0.8, 0.9, 0.05), Vector3(bx - bw * 0.3 + col * bw * 0.3, 1.6 + row * 1.6, -0.97), LAMP, 1.2 if lit else 0.0)
				blinkers.append(w.material_override)
	_d["blinkers"] = blinkers
	for i in 10:
		var h := _rng.randf_range(6.0, 16.0)
		_box(Vector3(4.0, h, 3.0), Vector3(-24.0 + i * 5.2, h * 0.5, -16.0), Color(0.11, 0.11, 0.26))
	# Street furniture: lamps, a bench, a small tree and a parked car.
	for x: float in [-5.5, 5.5]:
		_street_lamp(Vector3(x, 0, 2.6), true)
	_box(Vector3(1.8, 0.1, 0.5), Vector3(-3.0, 0.5, 2.9), BRONZE.darkened(0.2))
	_box(Vector3(1.8, 0.45, 0.08), Vector3(-3.0, 0.8, 3.15), BRONZE.darkened(0.2))
	_tree(Vector3(7.2, 0, 2.6), Color(0.16, 0.36, 0.3))
	_car(Vector3(-6.5, 0, 6.0), Color(0.28, 0.5, 0.85))


## S11, beats 4 (afternoon) and the credits (night): the D2 facade and the street.
func _build_street(night: bool) -> void:
	var shop_model := _has("d2")
	if night:
		_d["env"] = _env_of(Color(0.06, 0.08, 0.2), Color(0.3, 0.38, 0.7), 0.5, Color(0.1, 0.14, 0.3), 0.012)
		_d["shots"] = [_shot_of(Vector3(-2.0, 2.6, 14.5), Vector3(1.2, 3.6, 17.5), Vector3(0.0, 4.2, 0.0), Vector3(0.4, 4.6, 0.0), 50.0)]
		_street_ground(Color(0.13, 0.15, 0.2), Color(0.3, 0.32, 0.38))
		_sky(true)
	else:
		_d["env"] = _env_of(Color(0.99, 0.72, 0.55), Color(0.92, 0.8, 0.72), 0.65, Color(0.98, 0.76, 0.62), 0.004, 0.7)
		if shop_model:
			_d["shots"] = [_shot_of(Vector3(-5.4, 1.9, 11.0), Vector3(1.4, 2.1, 9.6), Vector3(-1.4, 2.7, 0.0), Vector3(1.0, 2.9, 0.0), 50.0)]
		else:
			_d["shots"] = [_shot_of(Vector3(-4.2, 1.75, 9.0), Vector3(1.2, 1.95, 7.6), Vector3(-1.8, 2.1, 0.0), Vector3(0.8, 2.3, 0.0), 50.0)]
		_street_ground(Color(0.36, 0.36, 0.4), CONCRETE)
		_sky(false)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.84, 0.66)
		sun.light_energy = 0.9
		sun.rotation_degrees = Vector3(-35, -40, 0)
		_into.add_child(sun)
	# Neighbors: a terracotta house with a gable roof on the left, a blue-grey
	# building on the right (they make room for the wider D2 model).
	var nx := 12.6 if shop_model else 8.4
	_box(Vector3(6.0, 4.2, 5.0), Vector3(-nx, 2.1, -2.8), Color(0.83, 0.62, 0.5))
	_cyl(3.6, 3.6, 5.2, Vector3(-nx, 4.2, -2.8), Color(0.62, 0.35, 0.28), 3, Vector3(90, 0, 0))
	_glow(Vector3(1.4, 1.2, 0.05), Vector3(-nx - 1.2, 2.4, -0.28), LAMP, 1.8 if night else 0.3)
	_box(Vector3(1.1, 2.1, 0.06), Vector3(-nx + 1.0, 1.05, -0.28), Color(0.45, 0.3, 0.25))
	_box(Vector3(6.0, 7.5, 5.0), Vector3(nx, 3.75, -2.8), Color(0.45, 0.52, 0.6))
	for row in 3:
		for col in 3:
			_glow(Vector3(1.0, 1.1, 0.05), Vector3(nx - 1.8 + col * 1.8, 1.6 + row * 2.2, -0.28), LAMP if night else Color(0.75, 0.9, 1.0), 1.8 if night and (row + col) % 2 == 0 else 0.5)
	var front := 0.0
	var door := AABB(Vector3(-0.7, 0, 0), Vector3(1.4, 2.35, 0.1))
	var hanger: Node3D
	var shop := _spawn("d2", Vector3(0, 0, -6.4))
	if shop != null:
		front = _d2_facade(shop, night)
		door = _d2_door(shop)
		hanger = _node(_into, Vector3(door.get_center().x, 1.85, door.end.z + 0.04))
	else:
		_d2_facade_primitive(night)
		hanger = _node(_into, Vector3(0, 1.85, 0.14))
	_box(Vector3(0.62, 0.26, 0.03), Vector3(0, -0.18, 0), Palette.TEXT, Vector3.ZERO, hanger)
	_text("Abierto" if not night else "CERRADO", Vector3(0, -0.18, 0.025), 0.13, D2_BLUE if not night else ERROR_RED, Vector3.ZERO, hanger, false)
	_d["hanger"] = hanger
	# Fruit crates at the entrance.
	var crate_x := door.position.x - 2.9 if shop != null else -2.2
	for i in 3:
		var crate := Vector3(crate_x + i * 0.95, _street_y(front + 0.75), front + 0.75)
		_box(Vector3(0.85, 0.45, 0.55), crate + Vector3(0, 0.25, 0), Color(0.72, 0.5, 0.3))
		var fruit: Color = [Color(1.0, 0.55, 0.1), Color(0.9, 0.15, 0.2), Color(0.55, 0.8, 0.2)][i]
		for k in 6:
			_ball(0.1, crate + Vector3(-0.27 + (k % 3) * 0.27, 0.53, -0.12 + int(k / 3.0) * 0.24), fruit)
	# Street furniture.
	var lamp_x := 9.0 if shop_model else 5.6
	_street_lamp(Vector3(-lamp_x, 0, 2.6), night)
	_street_lamp(Vector3(lamp_x, 0, 2.6), night)
	_tree(Vector3(lamp_x + 0.8, 0, 1.8), Color(0.3, 0.62, 0.3) if not night else Color(0.18, 0.38, 0.3))
	_car(Vector3(4.0, 0, 6.2), Color(0.95, 0.35, 0.3))
	if night:
		_light(Vector3(door.get_center().x, 2.0, front + 1.6), LAMP, 1.8, 7.0)
		_light(Vector3(0, 4.6, front + 2.0), D2_BLUE, 1.2, 6.0)
		# The protagonist sits on an upturned crate and looks at the sky.
		var ground := _street_y(front + 1.25)
		var hero := _person("protagonist", Vector3(4.0, ground, front + 1.25), -18.0, &"sit_look_up", true, {"apron": true})
		var seat: Vector3 = hero.get("seat", Vector3(4.0, 0, front + 0.9))
		_box(Vector3(0.6, 0.42, 0.5), Vector3(seat.x, ground + 0.21, seat.z), Color(0.72, 0.5, 0.3), Vector3(0, -18, 0))
	else:
		_light(Vector3(-2.0, 3.0, front + 3.0), LAMP, 1.0, 8.0)
		var hero := _person("protagonist", Vector3(2.2, _street_y(front + 2.3), front + 2.3), -14.0, &"sweep", false, {"apron": true})
		if hero.get("rig", false):
			# The broom rides on the chest bone, so it sweeps with the torso.
			var broom := _bone_mount(hero, "chest")
			# Raised 12 cm so the bristles brush the sidewalk instead of sinking into it.
			_cyl(0.022, 0.022, 1.3, _broom_at(0.0), Color(0.75, 0.55, 0.3), 6, Vector3(-BROOM_TILT, 0, 0), broom)
			_box(Vector3(0.42, 0.1, 0.12), Vector3(-0.06, 0.18, 0.8), D2_YELLOW, Vector3.ZERO, broom)


## The broom's stick leans this much, and how far up from its middle each hand holds it (right, left).
const BROOM_TILT := 28.0
const BROOM_HANDS := Vector2(0.3, 0.52)


## A point of the broom's stick, `up` metres from its middle (chest rest space).
func _broom_at(up: float) -> Vector3:
	return Vector3(-0.06, 0.72, 0.5) + Vector3.UP.rotated(Vector3.RIGHT, -deg_to_rad(BROOM_TILT)) * up


## R3's D2 facade: posters of fictional brands on the shop windows, warm light
## behind the glass at night, and a label over the logo when the shop is not
## called "D2". Returns the z of the facade glass.
func _d2_facade(shop: Node3D, night: bool) -> float:
	var panes: Array[AABB] = []
	var glass := _mesh_named(shop, "Vidrios de fachada")
	if glass != null:
		for pane in _panes(glass):
			if pane.size.z < 0.15 and pane.size.x > 0.4 and pane.size.y > 0.8:
				panes.append(pane)
	panes.sort_custom(func(a: AABB, b: AABB) -> bool: return a.get_center().x < b.get_center().x)
	var front := 0.0
	for pane in panes:
		front = maxf(front, pane.end.z)
		if night:
			_pane_glow(pane, Color(1.0, 0.9, 0.7), 1.1, 0.03)
	if not panes.is_empty():
		var left: AABB = panes[0]
		_speedmin_poster(left.get_center() + Vector3(0.2, -0.1, left.size.z * 0.5 + 0.13), -4.0)
	var plate := _mesh_named(shop, "Placa azul")
	if plate != null:
		var box := _box_in_set(plate)
		var label := _text(location_label, box.get_center() + Vector3(0, 0, box.size.z * 0.5 + 0.06), box.size.y * 0.5, D2_YELLOW)
		label.set_meta(&"over_logo", true)
		label.visible = location_label != "D2"
		_sign_labels.append(label)
		if night:
			_light(box.get_center() + Vector3(0, -0.4, 1.4), Color(1.0, 0.95, 0.8), 1.4, 4.0)
	return front


## The sliding entrance of R3's D2, as a box in the set.
func _d2_door(shop: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in shop.find_children("Entrada principal*", "Node3D", true, false):
		var part := _box_in_set(node as Node3D)
		if part.size == Vector3.ZERO:
			continue
		box = part if first else box.merge(part)
		first = false
	return box if not first else AABB(Vector3(-0.7, 0, 0), Vector3(1.4, 2.35, 0.1))


## The D2 made of primitives when the model is not injected, in its blue and yellow.
func _d2_facade_primitive(night: bool) -> void:
	_box(Vector3(10.0, 4.2, 5.0), Vector3(0, 2.1, -2.5), D2_BLUE_WALL)
	_box(Vector3(10.1, 0.5, 5.05), Vector3(0, 0.25, -2.5), D2_BLUE_NIGHT)
	_box(Vector3(10.4, 0.25, 5.3), Vector3(0, 4.3, -2.5), D2_WHITE)
	# The sign as on R3's model: a navy fascia across the front and the D2 logo
	# plate over the entrance (another shop name replaces the logo with a label).
	_box(Vector3(10.1, 1.3, 0.2), Vector3(0, 3.55, 0.1), D2_BLUE_NIGHT)
	var logo := _d2_logo(_into, Vector3(0, 3.55, 0.26), 1.6, 0.9 if night else 0.0)
	if night:
		_d["board_mat"] = (logo.get_node("Plate") as MeshInstance3D).material_override
	var sign_label := _text(location_label, Vector3(0, 3.55, 0.3), 1.05, D2_YELLOW)
	sign_label.set_meta(&"logo", logo)
	logo.visible = location_label == "D2"
	sign_label.visible = not logo.visible
	_sign_labels.append(sign_label)
	_box(Vector3(8.4, 0.18, 0.5), Vector3(0, 2.6, 0.4), D2_BLUE_NIGHT)
	# Shop windows with shelves of products behind, posters of fictional brands.
	for side: float in [-1.0, 1.0]:
		var cx := side * 3.0
		_box(Vector3(3.2, 2.0, 0.12), Vector3(cx, 1.45, 0.0), D2_WHITE)
		_glow(Vector3(2.95, 1.75, 0.04), Vector3(cx, 1.45, 0.04), Color(1.0, 0.92, 0.7) if night else Color(0.24, 0.36, 0.42), 1.4 if night else 0.55)
		for level in 3:
			_box(Vector3(2.7, 0.05, 0.1), Vector3(cx, 0.85 + level * 0.5, 0.1), D2_BLUE)
			for k in 7:
				_box(Vector3(0.24, 0.3 + _rng.randf() * 0.12, 0.08), Vector3(cx - 1.15 + k * 0.38, 1.03 + level * 0.5, 0.12), Color.from_hsv(_rng.randf(), 0.45, 0.85))
	_speedmin_poster(Vector3(-3.6, 1.55, 0.18), -4.0)
	_box(Vector3(1.4, 2.35, 0.1), Vector3(0, 1.18, 0.02), D2_WHITE)
	_glow(Vector3(1.15, 2.1, 0.04), Vector3(0, 1.1, 0.07), Color(1.0, 0.92, 0.7) if night else Color(0.24, 0.36, 0.42), 1.2 if night else 0.45)

## S11, beat 5: the protagonist at the D2 register.
func _build_register() -> void:
	_d["env"] = _env_of(Color(0.12, 0.14, 0.24), Color(0.9, 0.9, 0.95), 0.55, Color(0.4, 0.44, 0.55), 0.008)
	_d["shots"] = [_shot_of(Vector3(1.0, 1.8, 3.8), Vector3(0.6, 1.66, 3.0), Vector3(-0.15, 1.3, -0.6), Vector3(-0.2, 1.32, -0.6), 50.0)]
	# The shop: inside R3's D2 (front glass behind the camera) or a primitive room
	# in the D2 colors: concrete floor, white walls with a blue band, cold tubes.
	var shell := _spawn("d2", Vector3(0, 0, -1.2))
	if shell != null:
		# The model's floor slab ("Piso") is 13 cm thick: sink the shell so its top
		# is the y = 0 where the people, the counter and the shelves stand.
		var floor_mesh := _mesh_named(shell, "Piso")
		if floor_mesh != null:
			shell.position.y -= _box_in_set(floor_mesh).end.y
	if shell == null:
		_box(Vector3(14, 0.2, 12), Vector3(0, -0.1, -1), CONCRETE)
		for gx in 9:
			for gz in 7:
				if (gx + gz) % 2 == 0:
					_box(Vector3(1.5, 0.01, 1.5), Vector3(-6.0 + gx * 1.5, 0.005, -6.0 + gz * 1.5), CONCRETE.lightened(0.18))
		_box(Vector3(14, 4.2, 0.2), Vector3(0, 2.1, -7.0), D2_WHITE)
		_box(Vector3(14, 0.6, 0.05), Vector3(0, 3.2, -6.88), D2_BLUE_WALL)
		_box(Vector3(0.2, 4.2, 12), Vector3(-6.0, 2.1, -1), D2_WHITE.darkened(0.06))
		_box(Vector3(14, 0.2, 12), Vector3(0, 4.2, -1), Color(0.86, 0.87, 0.9))
		for i in 4:
			_glow(Vector3(2.2, 0.06, 0.3), Vector3(-3.0 + (i % 2) * 6.0, 4.08, -4.0 + int(i / 2.0) * 3.2), Color(0.95, 0.98, 1.0), 2.4)
	else:
		for i in 4:
			_light(Vector3(-3.0 + (i % 2) * 6.0, 4.6, -4.0 + int(i / 2.0) * 3.2), Color(1.0, 0.95, 0.86), 1.3, 8.0)
	# Shelves full of products along the back wall, a gondola and the cooler.
	var stocked := 0
	for sx: float in [-3.0, -1.0, 1.0, 3.0]:
		if _spawn("stocked_shelf_d2", Vector3(sx, 0, -6.6)) != null:
			stocked += 1
	if stocked == 0:
		for sx: float in [-3.8, 0.0, 3.8]:
			_box(Vector3(3.2, 2.6, 0.7), Vector3(sx, 1.3, -6.5), D2_WHITE)
			for level in 4:
				_box(Vector3(3.1, 0.05, 0.6), Vector3(sx, 0.35 + level * 0.6, -6.25), D2_BLUE)
				for k in 8:
					_box(Vector3(0.28, 0.36 + _rng.randf() * 0.14, 0.3), Vector3(sx - 1.33 + k * 0.38, 0.58 + level * 0.6, -6.15), Color.from_hsv(_rng.randf(), 0.45, 0.85))
	_spawn("double_sided_gondola_shelf_d2", Vector3(-3.4, 0, -3.6), 90.0)
	_spawn("chest_cooler_d2", Vector3(3.2, 0, -2.8), -90.0)
	_spawn("tall_plant", Vector3(-2.2, 0, -5.9))
	# Hanging D2 logo over the aisle: a copy of the logo of R3's D2 model (its own
	# meshes) or the same logo in primitives. Another shop name hangs a blue board.
	var logo: Node3D = _d2_logo_from_model(shell, Vector3(0, 3.0, -3.0), 0.95) if shell != null else null
	if logo == null:
		logo = _d2_logo(_into, Vector3(0, 3.0, -3.0), 0.95)
	for x: float in [-0.3, 0.3]:
		_cyl(0.01, 0.01, 0.75, Vector3(x, 0.85, -0.03), OUTLINE, 4, Vector3.ZERO, logo)
	var board := _node(_into, Vector3(0, 3.0, -3.0))
	board.name = "HangingBoard"
	_box(Vector3(3.0, 0.7, 0.08), Vector3.ZERO, D2_BLUE, Vector3.ZERO, board)
	_box(Vector3(3.1, 0.06, 0.09), Vector3(0, -0.38, 0), D2_YELLOW, Vector3.ZERO, board)
	for x: float in [-1.3, 1.3]:
		_cyl(0.01, 0.01, 0.8, Vector3(x, 0.7, 0), OUTLINE, 4, Vector3.ZERO, board)
	var hanging := _text(location_label, Vector3(0, 0, 0.05), 0.5, D2_YELLOW, Vector3.ZERO, board)
	hanging.set_meta(&"logo", logo)
	hanging.set_meta(&"board", board)
	logo.visible = location_label == "D2"
	board.visible = not logo.visible
	_sign_labels.append(hanging)
	# Checkout counter: R3's cash_register (belt on -x, scanner, packing zone on +x;
	# the cashier stands on -z) or a primitive counter. A pole display shows TOTAL.
	var register := _spawn("cash_register", Vector3.ZERO)
	var scanner: MeshInstance3D
	var display := Vector3(-1.3, 1.85, -0.25)
	if register != null:
		var glass := _mesh_named(register, "Cristal del esc")
		var box := _box_in_set(glass) if glass != null else AABB(Vector3(-0.09, 0.9, 0.04), Vector3(0.21, 0.004, 0.25))
		scanner = _glow(Vector3(box.size.x, 0.006, box.size.z), box.get_center() + Vector3(0, 0.004, 0), ERROR_RED, 1.0)
		var customer_screen := _mesh_named(register, "Cristal vac")
		if customer_screen != null:
			_pane_glow(_box_in_set(customer_screen), Color(0.36, 0.8, 0.87), 1.2, 0.01)
		_d["belt"] = {"end": -0.3, "dir": -1.0, "span": 1.05, "y": 0.9}
		display = Vector3(-1.0, 1.55, 0.3)
	else:
		_box(Vector3(3.4, 0.95, 0.95), Vector3(0, 0.475, 0), D2_BLUE)
		_box(Vector3(3.5, 0.06, 1.05), Vector3(0, 0.98, 0), D2_WHITE)
		_box(Vector3(2.2, 0.04, 0.5), Vector3(0.55, 1.03, 0.12), Color(0.12, 0.12, 0.15))
		for i in 9:
			_box(Vector3(0.02, 0.045, 0.5), Vector3(-0.5 + i * 0.25, 1.035, 0.12), Color(0.25, 0.25, 0.3))
		scanner = _glow(Vector3(0.36, 0.02, 0.36), Vector3(-0.72, 1.02, 0.12), ERROR_RED, 1.0)
		_box(Vector3(0.6, 0.3, 0.45), Vector3(-1.3, 1.16, -0.15), GRAPHITE)
		_box(Vector3(0.55, 0.06, 0.35), Vector3(-1.3, 1.34, -0.1), GRAPHITE.lightened(0.1), Vector3(-15, 0, 0))
		_box(Vector3(0.45, 0.5, 0.3), Vector3(-1.45, 1.26, 0.3), Color(0.8, 0.65, 0.45))
		_d["belt"] = {"end": 0.5, "dir": 1.0, "span": 1.4, "y": 1.16}
	_d["scanner_mat"] = scanner.material_override
	# Pole display facing the customer: graphite frame, D2 blue screen, yellow digits.
	_cyl(0.03, 0.03, display.y - 0.95, Vector3(display.x, (display.y + 0.95) * 0.5 - 0.25, display.z - 0.05), GRAPHITE, 6)
	_box(Vector3(0.9, 0.5, 0.08), display, GRAPHITE)
	_glow(Vector3(0.82, 0.42, 0.02), display + Vector3(0, 0, 0.05), D2_BLUE_NIGHT, 1.0)
	var total := _text("TOTAL", display + Vector3(0, 0.1, 0.07), 0.13, D2_WHITE, Vector3.ZERO, null, false)
	var amount := _text("0", display + Vector3(0, -0.07, 0.07), 0.15, D2_YELLOW, Vector3.ZERO, null, false)
	_d["total"] = total
	_d["amount"] = amount
	_d["scanned"] = 0
	# Products waiting on the belt (R3's Speedmin cans and chips bags when
	# injected), and the one in the protagonist's hand.
	var belt: Dictionary = _d["belt"]
	var belt_items: Array[Node3D] = []
	for i in 4:
		var id := "speedmin" if i % 2 == 0 else "potato_chips"
		var item: Node3D = _spawn(id, Vector3(0, belt["y"], 0.0 if register != null else 0.12))
		if item == null:
			var tint := Color.from_hsv(_rng.randf(), 0.45, 0.9)
			if id == "speedmin":
				item = _speedmin_can(Vector3(0, belt["y"], 0.12))
			else:
				item = _box(Vector3(0.18, 0.22, 0.16), Vector3(0, belt["y"], 0.12), tint)
		belt_items.append(item)
	_d["belt_items"] = belt_items
	var carried: Node3D = _spawn("speedmin", Vector3(0, 1.2, 0), 0.0, null, false)
	_d["carried"] = carried if carried != null else _speedmin_can(Vector3(0, 1.2, 0))
	var hero := _person("protagonist", Vector3(-0.15, 0, -0.95), 0.0, &"scan", false, {"apron": true})
	_d["hero"] = hero
	# A customer looking at the phone while waiting.
	var customer := _person("customer_f", Vector3(1.75, 0, 0.9), 240.0, &"phone")
	if customer.get("rig", false):
		# CelularParado raises the right hand.
		var hand := _bone_mount(customer, "hand.R")
		var skeleton: Skeleton3D = customer["skeleton"]
		var at := skeleton.get_bone_global_rest(skeleton.find_bone("hand.R")).origin + Vector3(0, -0.07, 0.03)
		_box(Vector3(0.075, 0.15, 0.012), at, Color(0.13, 0.13, 0.16), Vector3.ZERO, hand)
		_glow(Vector3(0.065, 0.13, 0.004), at + Vector3(0, 0, 0.008), Palette.CONTROL_TOWER_END, 1.5, Vector3.ZERO, hand)
	_light(Vector3(0, 3.4, 1.5), Color(0.98, 0.98, 1.0), 1.4, 9.0)
	_light(display + Vector3(0, 0.1, 0.6), D2_BLUE, 0.6, 2.0)

# --- Pieces shared by several sets ----------------------------------------------

func _office_room(wall: Color) -> void:
	_box(Vector3(16, 0.2, 14), Vector3(0, -0.1, -1), Color(0.27, 0.25, 0.4))
	for i in 8:
		_box(Vector3(16, 0.01, 0.04), Vector3(0, 0.005, -5.0 + i * 1.4), Color(0.22, 0.2, 0.34))
	_box(Vector3(16, 4.2, 0.2), Vector3(0, 2.1, -5.0), wall)
	_box(Vector3(0.2, 4.2, 14), Vector3(-7.0, 2.1, -1), wall.darkened(0.12))
	_box(Vector3(0.2, 4.2, 14), Vector3(7.0, 2.1, -1), wall.darkened(0.12))
	_box(Vector3(16, 0.2, 14), Vector3(0, 4.2, -1), wall.darkened(0.35))
	_box(Vector3(16, 0.15, 0.06), Vector3(0, 0.075, -4.88), Color(0.2, 0.15, 0.28))
	# Night windows with the city on the back wall.
	for x: float in [-0.6, 2.6, 5.4]:
		_box(Vector3(2.4, 1.7, 0.1), Vector3(x, 2.4, -4.9), Color(0.2, 0.15, 0.28))
		_glow(Vector3(2.2, 1.5, 0.02), Vector3(x, 2.4, -4.84), Color(0.14, 0.2, 0.48), 0.9)
		for k in 4:
			var h := 0.4 + _rng.randf() * 0.7
			_box(Vector3(0.42, h, 0.01), Vector3(x - 0.8 + k * 0.53, 1.65 + h * 0.5, -4.825), Color(0.07, 0.07, 0.16))
			_glow(Vector3(0.06, 0.07, 0.005), Vector3(x - 0.8 + k * 0.53, 1.7 + h * 0.6, -4.818), LAMP, 2.0 if k % 2 == 0 else 0.0)
	# Ceiling panels (mostly off: the office stopped).
	var mats: Array = []
	for i in 3:
		var panel := _glow(Vector3(1.6, 0.05, 0.6), Vector3(-3.2 + i * 3.2, 4.08, -1.5), LAMP, 0.3)
		mats.append(panel.material_override)
	_into.set_meta(&"ceiling_mats", mats)
	# A plant and a water cooler.
	if _spawn("tall_plant", Vector3(-6.2, 0, -4.2)) == null:
		_cyl(0.24, 0.18, 0.45, Vector3(-6.2, 0.225, -4.2), Color(0.85, 0.75, 0.7))
		for i in 5:
			var angle: float = i * TAU / 5.0
			_ball(0.22, Vector3(-6.2 + cos(angle) * 0.15, 0.75 + (i % 2) * 0.2, -4.2 + sin(angle) * 0.15), Color(0.35, 0.65, 0.3))
	_box(Vector3(0.4, 1.0, 0.4), Vector3(6.2, 0.5, -4.2), Color(0.9, 0.9, 0.95))
	_cyl(0.17, 0.17, 0.45, Vector3(6.2, 1.25, -4.2), Color(0.45, 0.7, 1.0))


func _desk(at: Vector3, screen_mat: StandardMaterial3D) -> void:
	_box(Vector3(2.0, 0.07, 0.9), at + Vector3(0, 0.76, 0), Color(0.92, 0.9, 0.96))
	for x: float in [-0.92, 0.92]:
		_box(Vector3(0.06, 0.74, 0.82), at + Vector3(x, 0.37, 0), Color(0.42, 0.4, 0.5))
	_box(Vector3(0.1, 0.24, 0.1), at + Vector3(0, 0.9, -0.2), Color(0.1, 0.1, 0.13))
	_box(Vector3(1.0, 0.62, 0.06), at + Vector3(0, 1.28, -0.22), Color(0.08, 0.08, 0.11))
	var screen := _box(Vector3(0.92, 0.54, 0.01), at + Vector3(0, 1.28, -0.185), Color.BLACK)
	screen.material_override = screen_mat
	if screen_mat.emission == ERROR_RED:
		_text("ERROR", at + Vector3(0, 1.3, -0.17), 0.15, Palette.TEXT)
		_glow(Vector3(0.6, 0.025, 0.006), at + Vector3(0, 1.17, -0.176), Palette.TEXT, 1.2)
	_box(Vector3(0.6, 0.025, 0.2), at + Vector3(0, 0.81, 0.15), Color(0.16, 0.15, 0.2))
	_cyl(0.05, 0.045, 0.11, at + Vector3(0.7, 0.85, 0.1), Color.from_hsv(_rng.randf(), 0.6, 0.95))
	_box(Vector3(0.52, 0.07, 0.52), at + Vector3(0.55, 0.46, 0.75), Color(0.2, 0.15, 0.3))
	_box(Vector3(0.06, 0.42, 0.06), at + Vector3(0.55, 0.22, 0.75), Color(0.1, 0.1, 0.12))


## The empty code editor on a screen centered at `c` (`w` x `h`): title bar,
## line numbers, the blinking caret and a sticky note with a question mark.
func _editor(c: Vector3, w: float, h: float) -> void:
	_glow(Vector3(w, h * 0.09, 0.004), c + Vector3(0, h * 0.45, 0.002), Palette.CONTROL_TOWER_START, 1.4)
	for i in 8:
		_glow(Vector3(w * 0.045, h * 0.045, 0.004), c + Vector3(-w * 0.446, h * 0.32 - i * h * 0.106, 0.002), Palette.TEXT_MUTED, 0.6)
	_d["caret"] = _glow(Vector3(w * 0.016, h * 0.083, 0.006), c + Vector3(-w * 0.375, h * 0.32, 0.004), Palette.TEXT, 2.4)
	_box(Vector3(h * 0.3, h * 0.3, 0.004), c + Vector3(w * 0.41, h * 0.36, 0.004), Palette.BRAND_YELLOW, Vector3(0, 0, -6))
	_text("?", c + Vector3(w * 0.41, h * 0.36, 0.008), h * 0.24, OUTLINE, Vector3(0, 0, -6), null, false)

## A work desk of the office: R3's computer_desk, monitor (x0.1) and office_chair
## when injected, the primitive desk otherwise. The screen shows `screen_mat`
## (with ERROR when it is the red material); `chair` adds an empty chair; without
## `things` the desk has neither keyboard nor mug (the set puts its own). Returns the height
## of its top.
func _work_desk(at: Vector3, screen_mat: StandardMaterial3D, chair: bool, things: bool = true) -> float:
	var desk := _spawn("computer_desk", at)
	if desk == null:
		_desk(at, screen_mat)
		return 0.795
	var top := _box_in_set(desk).end.y
	_monitor(at + Vector3(0, top, -0.14), screen_mat, screen_mat.emission == ERROR_RED)
	var mug := Color.from_hsv(_rng.randf(), 0.45, 0.85)
	if things:
		_box(Vector3(0.44, 0.02, 0.15), at + Vector3(0, top + 0.01, 0.14), Color(0.16, 0.17, 0.19))
		_cyl(0.04, 0.035, 0.1, at + Vector3(0.45, top + 0.05, 0.08), mug)
	if chair and _spawn("office_chair", at + Vector3(0.15, 0, 0.75), 180.0 + _rng.randf_range(-25.0, 25.0)) == null:
		_box(Vector3(0.52, 0.07, 0.52), at + Vector3(0.15, 0.46, 0.75), Color(0.2, 0.15, 0.3))
	return top


## R3's monitor at `at` (screen toward +z) with a glowing panel over its screen,
## or the primitive one. Returns the glowing panel.
func _monitor(at: Vector3, screen_mat: StandardMaterial3D, error: bool) -> MeshInstance3D:
	var screen: MeshInstance3D
	var holder := _spawn("monitor", at)
	var glass := _mesh_named(holder, "Pantalla") if holder != null else null
	if glass != null:
		# Its near-black frame was lost against the dark offices and the monitor looked cut.
		for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			for surface in part.mesh.get_surface_count():
				var made := part.get_active_material(surface)
				if made != null and made.resource_name.begins_with("Marco") and not made.resource_name.contains("Marca"):
					part.set_surface_override_material(surface, _mat(MONITOR_FRAME))
		var box := _box_in_set(glass)
		var mesh := BoxMesh.new()
		# Flush with the glass: standing out, it hid the frame on the far side when the
		# monitor is seen at an angle, and the screen looked cut.
		mesh.size = Vector3(box.size.x * 0.94, box.size.y * 0.9, 0.001)
		screen = _add_mesh(mesh, box.get_center() + Vector3(0, 0, box.size.z * 0.5 + 0.001), screen_mat, Vector3.ZERO, null)
	else:
		_box(Vector3(0.1, 0.24, 0.1), at + Vector3(0, 0.12, -0.04), Color(0.1, 0.1, 0.13))
		_box(Vector3(1.0, 0.62, 0.06), at + Vector3(0, 0.52, -0.06), Color(0.08, 0.08, 0.11))
		screen = _box(Vector3(0.92, 0.54, 0.01), at + Vector3(0, 0.52, -0.025), Color.BLACK)
		screen.material_override = screen_mat
	if error:
		var size := (screen.mesh as BoxMesh).size
		_text("ERROR", screen.position + Vector3(0, size.y * 0.08, 0.012), size.y * 0.42, Palette.TEXT)
		_glow(Vector3(size.x * 0.62, size.y * 0.05, 0.004), screen.position + Vector3(0, -size.y * 0.22, 0.008), Palette.TEXT, 1.2)
	return screen


## Puts R3's office_chair under a seated rigged actor (none for a missing one).
func _seat(actor: Dictionary) -> void:
	if not actor.get("rig", false):
		return
	var seat: Vector3 = actor["seat"]
	var root: Node3D = actor["root"]
	if _spawn("office_chair", Vector3(seat.x, 0, seat.z), root.rotation_degrees.y) == null:
		_box(Vector3(0.52, 0.07, 0.52), Vector3(seat.x, 0.44, seat.z), Color(0.2, 0.15, 0.3))

func _street_ground(road: Color, sidewalk: Color) -> void:
	_box(Vector3(80, 0.2, 60), Vector3(0, -0.1, 0), road)
	_box(Vector3(60, SIDEWALK_TOP, 3.6), Vector3(0, SIDEWALK_TOP * 0.5, 1.8), sidewalk)
	_box(Vector3(60, SIDEWALK_TOP + 0.02, 0.2), Vector3(0, SIDEWALK_TOP * 0.5 + 0.01, 3.6), sidewalk.darkened(0.2))
	for i in 12:
		_box(Vector3(1.6, 0.012, 0.16), Vector3(-26.0 + i * 4.8, 0.006, 7.2), Palette.BRAND_YELLOW.darkened(0.15))
	_box(Vector3(60, SIDEWALK_TOP, 4.0), Vector3(0, SIDEWALK_TOP * 0.5, 13.0), sidewalk)


## Height of the street surface at `z` (the sidewalks of _street_ground() or the road).
func _street_y(z: float) -> float:
	return SIDEWALK_TOP if (z >= 0.0 and z <= 3.7) or (z >= 11.0 and z <= 15.0) else 0.0


func _sky(night: bool) -> void:
	if night:
		var moon := _glow_ball(1.4, Vector3(8, 15, -30), Color(0.85, 0.88, 1.0), 2.2)
		moon.name = "Moon"
		var stars: Array[StandardMaterial3D] = []
		for i in 50:
			var star := _glow(Vector3(0.12, 0.12, 0.12), Vector3(_rng.randf_range(-40, 40), _rng.randf_range(9, 26), -34), Color(1, 1, 0.9), _rng.randf_range(1.0, 2.5))
			stars.append(star.material_override)
		_d["stars"] = stars
	else:
		_glow_ball(2.6, Vector3(14, 12, -40), Color(1.0, 0.85, 0.45), 2.4)
		var clouds: Array[Node3D] = []
		for i in 5:
			var cloud := _node(_into, Vector3(-30 + i * 14.0, 13.0 + (i % 2) * 2.5, -30))
			for k in 3:
				_ball(1.6 - absf(k - 1) * 0.4, Vector3((k - 1) * 1.8, 0, 0), Color(1.0, 0.92, 0.88), Vector3(1.4, 0.7, 1.0), cloud)
			clouds.append(cloud)
		_d["clouds"] = clouds


func _street_lamp(at: Vector3, lit: bool) -> void:
	_cyl(0.08, 0.1, 4.2, at + Vector3(0, 2.1, 0), Color(0.18, 0.18, 0.24), 8)
	_box(Vector3(0.9, 0.08, 0.1), at + Vector3(0.35, 4.15, 0), Color(0.18, 0.18, 0.24))
	_glow(Vector3(0.5, 0.15, 0.3), at + Vector3(0.65, 4.06, 0), LAMP, 3.0 if lit else 0.4)
	if lit:
		_light(at + Vector3(0.65, 3.6, 0), LAMP, 1.6, 7.5)


func _tree(at: Vector3, leaves: Color) -> void:
	_cyl(0.13, 0.17, 1.8, at + Vector3(0, 0.9, 0), Color(0.45, 0.3, 0.2), 7)
	_ball(0.95, at + Vector3(0, 2.3, 0), leaves, Vector3(1, 0.9, 1))
	_ball(0.65, at + Vector3(0.5, 2.8, 0.2), leaves.lightened(0.1))


func _car(at: Vector3, color: Color) -> void:
	_box(Vector3(3.6, 0.7, 1.7), at + Vector3(0, 0.6, 0), color)
	_box(Vector3(2.0, 0.6, 1.5), at + Vector3(-0.2, 1.2, 0), color.lightened(0.1))
	_glow(Vector3(1.85, 0.45, 1.52), at + Vector3(-0.2, 1.2, 0), Color(0.45, 0.6, 0.85), 0.5)
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.85, 0.85]:
			_cyl(0.32, 0.32, 0.22, at + Vector3(x, 0.32, z), Color(0.1, 0.1, 0.12), 10, Vector3(90, 0, 0))
	_glow(Vector3(0.05, 0.16, 0.35), at + Vector3(1.8, 0.7, 0.5), Color(1.0, 0.95, 0.7), 2.0)
	_glow(Vector3(0.05, 0.16, 0.35), at + Vector3(1.8, 0.7, -0.5), Color(1.0, 0.95, 0.7), 2.0)


# --- R3 models -------------------------------------------------------------------

func _has(id: String) -> bool:
	return _models.has(id)


## Instances model `id` in a holder at `pos` (yaw `rot_y`), resting on the floor
## (its lowest point at the holder's y = 0) unless `ground` is false. Models drawn
## at x10 get scale 0.1. Returns null when the model was not injected.
func _spawn(id: String, pos: Vector3, rot_y: float = 0.0, parent: Node3D = null, ground: bool = true, extra_scale: float = 1.0) -> Node3D:
	if not _models.has(id):
		return null
	return _spawn_scene(_models[id], id, pos, rot_y, parent, ground, extra_scale)


## Instances `scene` like _spawn() does, recorded as model `id`.
func _spawn_scene(scene: PackedScene, id: String, pos: Vector3, rot_y: float = 0.0, parent: Node3D = null, ground: bool = true, extra_scale: float = 1.0) -> Node3D:
	var holder := _node(parent if parent != null else _into, pos, Vector3(0, rot_y, 0))
	holder.name = id.to_pascal_case()
	holder.set_meta(&"model_id", id)
	var model := scene.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * extra_scale * (0.1 if TENTH_SCALE.has(id) else 1.0)
	holder.add_child(model)
	if ground:
		model.position.y -= _bounds(model, model.transform).position.y
	(_d["models"] as Array).append(id)
	return holder


## Box of the meshes under `node`, in the space where `xf` places it.
func _bounds(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var found := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = xf * (node as MeshInstance3D).mesh.get_aabb()
		found = true
	for child in node.get_children():
		var box := _bounds(child, xf * (child as Node3D).transform if child is Node3D else xf)
		if box.size == Vector3.ZERO:
			continue
		out = box if not found else out.merge(box)
		found = true
	return out


## Box of `node`'s meshes in the space of the set being built.
func _box_in_set(node: Node3D) -> AABB:
	return _bounds(node, _into.global_transform.affine_inverse() * node.global_transform)


## First mesh under `root` whose node name contains `part`.
func _mesh_named(root: Node, part: String) -> MeshInstance3D:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).contains(part):
			return node as MeshInstance3D
	return null


## Glass meshes of a building (material or node named "Vidrio"), its doors left out.
func _glass_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or String(mesh.get_path()).contains("Entrada"):
			continue
		var mat := mesh.get_active_material(0)
		if String(mesh.name).contains("Vidrio") or (mat != null and mat.resource_name.contains("Vidrio")):
			out.append(mesh)
	return out

## First node under `root` whose name contains `part`.
func _node_named(root: Node, part: String) -> Node3D:
	for node in root.find_children("*", "Node3D", true, false):
		if String(node.name).contains(part):
			return node as Node3D
	return null


## The glass panes of a merged glass mesh (one closed box per pane), as boxes in
## the space of the set being built. Lets the sets light or dim every window of
## R3's buildings one by one without touching the model.
func _panes(mesh_node: MeshInstance3D) -> Array[AABB]:
	var xf := _into.global_transform.affine_inverse() * mesh_node.global_transform
	var faces := mesh_node.mesh.get_faces()
	var tris := faces.size() / 3
	var parent := PackedInt32Array()
	parent.resize(tris)
	for i in tris:
		parent[i] = i
	var owner_of := {}
	for t in tris:
		for k in 3:
			var key := Vector3i((faces[t * 3 + k] * 1000.0).round())
			if owner_of.has(key):
				var a := _root_of(parent, t)
				var b := _root_of(parent, owner_of[key])
				parent[a] = b
			else:
				owner_of[key] = t
	var boxes := {}
	for t in tris:
		var r := _root_of(parent, t)
		var box := AABB(xf * faces[t * 3], Vector3.ZERO).expand(xf * faces[t * 3 + 1]).expand(xf * faces[t * 3 + 2])
		boxes[r] = (boxes[r] as AABB).merge(box) if boxes.has(r) else box
	var out: Array[AABB] = []
	for box: AABB in boxes.values():
		out.append(box)
	return out


func _root_of(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


## A glowing panel laid over the front (+z) face of `box` (a pane or a screen).
func _pane_glow(box: AABB, color: Color, energy: float, inset: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var size := Vector3(maxf(box.size.x - inset * 2.0, 0.02), maxf(box.size.y - inset * 2.0, 0.02), 0.01)
	return _glow(size, box.get_center() + Vector3(0, 0, box.size.z * 0.5 + 0.012), color, energy, Vector3.ZERO, parent)


# --- Rigged people (Rig_Humano, 20 bones) ------------------------------------------

## A person of the set: R3's character `id` animated on its skeleton, or a
## hidden absent actor (recorded in get_absent_ids()) when no mannequin was injected.
func _person(id: String, pos: Vector3, rot_y: float, mode: StringName, seated: bool = false, extra: Dictionary = {}) -> Dictionary:
	var look: Dictionary = (HERO_LOOK if id == "protagonist" else LOOKS.get(id, LOOKS["employee_m1"])).merged(extra, true)
	var outfit := get_outfit(id)
	var rig_id := "rig_" + String(outfit.get("sex", "")) if not outfit.is_empty() else ""
	var holder: Node3D
	if _avatar_factory != null and not outfit.is_empty():
		holder = _node(_into, pos, Vector3(0, rot_y, 0))
		holder.name = id.to_pascal_case()
		holder.set_meta(&"model_id", id)
		var mannequin: Node3D = _avatar_factory.new()
		mannequin.name = "Model"
		holder.add_child(mannequin)
		mannequin.build(_avatar_factory.normalize(outfit))
		if id != "protagonist":
			_paint_sneakers(holder, outfit)
		look["skin"] = _skin_color(int(outfit.get("skin", 3)))
		look["glasses"] = int(outfit.get("glasses", 0)) > 0
		look["outfit"] = outfit
		(_d["models"] as Array).append(id)
	elif _models.has(rig_id):
		holder = _spawn_scene(_models[rig_id], id, pos, rot_y, null, false)
		_dress(holder, outfit)
		look["skin"] = _skin_color(int(outfit.get("skin", 3)))
		look["glasses"] = int(outfit.get("glasses", 0)) > 0
		look["outfit"] = outfit
	else:
		holder = _spawn(id, pos, rot_y, null, false)
	var skeletons: Array = holder.find_children("*", "Skeleton3D", true, false) if holder != null else []
	if skeletons.is_empty():
		if holder != null:
			holder.free()
			(_d["models"] as Array).erase(id)
		return _absent(id, look, pos, rot_y, mode, seated)
	var model: Node3D = holder.get_node("Model")
	var skeleton: Skeleton3D = skeletons[0]
	var players := model.find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer = players[0] if not players.is_empty() else null
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bones := {}
	for bone in BONES:
		bones[bone] = skeleton.find_bone(bone)
	var actor := {"rig": true, "model_id": id, "root": holder, "model": model, "skeleton": skeleton,
		"player": player, "bones": bones, "mode": mode, "phase": _rng.randf() * 10.0, "look": look,
		"hero": id == "protagonist", "seated": seated, "clip": ANIM_SIT if seated else ANIM_IDLE}
	if mode == &"phone" and player != null:
		var phone_clip := ANIM_PHONE_SIT if seated else ANIM_PHONE
		if player.has_animation(phone_clip):
			actor["clip"] = phone_clip
	if seated:
		# Sentarse keeps the hips at standing height: lower the body until the feet
		# touch the floor, and remember where the hips are to put the seat under them.
		var foot := skeleton.find_bone("foot.L")
		var rest_y := skeleton.get_bone_global_rest(foot).origin.y
		_pose_clip(actor, 0.0)
		model.position.y = -(skeleton.get_bone_global_pose(foot).origin.y - rest_y)
		var pelvis: int = bones["pelvis"]
		actor["seat"] = holder.transform * (model.transform * skeleton.get_bone_global_pose(pelvis).origin)
		_loosen_skirt(actor)
	if look.get("apron", false):
		_apron(actor)
	(_d["actors"] as Array).append(actor)
	return actor


## A seated person's skirt, let out SKIRT_EASE metres: bent at the hips, the thighs came
## through the cloth.
func _loosen_skirt(actor: Dictionary) -> void:
	if int((actor["look"].get("outfit", {}) as Dictionary).get("bottom", 0)) < FIRST_SKIRT:
		return
	for skirt: MeshInstance3D in (actor["model"] as Node).find_children("bottom_*", "MeshInstance3D", true, false):
		for surface in skirt.mesh.get_surface_count():
			var cloth := skirt.get_active_material(surface) as BaseMaterial3D
			if not skirt.visible or cloth == null:
				continue
			cloth = cloth.duplicate()
			cloth.grow = true
			cloth.grow_amount = SKIRT_EASE
			if skirt.material_override != null:
				skirt.material_override = cloth
			else:
				skirt.set_surface_override_material(surface, cloth)


## The bottoms of the wardrobe from this id on are skirts.
const FIRST_SKIRT := 9
const SKIRT_EASE := 0.022


## Stand-in for a person whose mannequin was not injected: an empty hidden node,
## so the set still builds. People are never drawn with primitives.
func _absent(id: String, look: Dictionary, pos: Vector3, rot_y: float, mode: StringName, seated: bool) -> Dictionary:
	if not _warned_absent.has(id):
		_warned_absent[id] = true
		if DisplayServer.get_name() != "headless":
			push_warning("Cinematic: no mannequin for '%s'; inject the avatar factory (set_protagonist_look) or the rig scenes (set_model_library)" % id)
	var root := _node(_into, pos, Vector3(0, rot_y, 0))
	root.name = id.to_pascal_case()
	root.visible = false
	var actor := {"rig": false, "absent": true, "model_id": id, "root": root, "mode": mode, "phase": 0.0,
		"look": look, "hero": id == "protagonist", "seated": seated, "seat": pos}
	(_d["actors"] as Array).append(actor)
	return actor


## Outfit of person `id` on the modular rig ({} if it has none).
func get_outfit(id: String) -> Dictionary:
	if id == "protagonist":
		return _protagonist_look.duplicate()
	var table := _cast_table()
	return (table[id] as Dictionary).duplicate() if table.has(id) else {}


## Shows only the outfit's meshes of a modular rig instance and paints its skin
## (RigOutfit.dress, shared with the character creator).
func _dress(holder: Node3D, outfit: Dictionary) -> void:
	var model := holder.get_node_or_null(^"Model")
	if model != null and model.has_method(&"apply_outfit"):
		model.apply_outfit(outfit)
		_paint_sneakers(holder, outfit)
	else:
		RigOutfit.dress(holder, outfit)


## Mannequins dress themselves without the cinematic canvas tint that
## RigOutfit.dress applies; the off-white sneakers read as bare feet under the
## warm set lights, so every cast member gets shoes_color (or SNEAKER_CANVAS).
func _paint_sneakers(holder: Node3D, outfit: Dictionary) -> void:
	for mesh: MeshInstance3D in holder.find_children("shoes_*", "MeshInstance3D", true, false):
		if mesh.visible:
			RigOutfit.paint_shoes(mesh, outfit.get("shoes_color", SNEAKER_CANVAS))


## sRGB color of skin tone `tone` (1-5).
func _skin_color(tone: int) -> Color:
	return RigOutfit.skin_color(tone)


## A node that follows bone `bone` of a rigged actor; its children are placed in
## the character's own space (standing rest pose), whatever the bone's axes.
func _bone_mount(actor: Dictionary, bone: String) -> Node3D:
	var skeleton: Skeleton3D = actor["skeleton"]
	var mount := BoneAttachment3D.new()
	mount.bone_name = bone
	skeleton.add_child(mount)
	var inner := Node3D.new()
	inner.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
	mount.add_child(inner)
	return inner


## Surface of a rigged actor (body and every worn piece) in its skeleton's rest
## space, the space _bone_mount() children use. Cached on the actor.
func _rest_surface(actor: Dictionary) -> TriangleMesh:
	if actor.has("rest_surface"):
		return actor["rest_surface"]
	var skeleton: Skeleton3D = actor["skeleton"]
	var model: Node3D = actor["model"]
	var to_skeleton := _relative_xf(skeleton, model).affine_inverse()
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.visible or mesh.is_in_group(&"mannequin_attachment"):
			continue
		var name_text := String(mesh.name)
		if name_text.begins_with("glasses") or name_text.begins_with("hair"):
			continue
		var xf := to_skeleton * _relative_xf(mesh, model)
		for vertex in mesh.mesh.get_faces():
			faces.append(xf * vertex)
	var surface := TriangleMesh.new()
	surface.create_from_faces(faces)
	actor["rest_surface"] = surface
	return surface


static func _relative_xf(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != null and node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf


## Where a ray from `from` along `dir` first meets the actor's rest surface
## (`fallback` when it misses).
func _surface_hit(actor: Dictionary, from: Vector3, dir: Vector3, fallback: Vector3) -> Vector3:
	var hit := _rest_surface(actor).intersect_ray(from, dir)
	return hit["position"] if not hit.is_empty() else fallback


## Front of the actor's clothes at height `y` (x across), in rest space.
func _front_at(actor: Dictionary, x: float, y: float) -> Vector3:
	return _surface_hit(actor, Vector3(x, y, 1.0), Vector3.FORWARD, Vector3(x, y, 0.14))


## A thin strap from `a` to `b` (rest space) on `parent`.
func _strap(a: Vector3, b: Vector3, width: float, color: Color, parent: Node3D) -> void:
	var length := a.distance_to(b)
	if length < 0.001:
		return
	var strap := _box(Vector3(width, length, 0.004), (a + b) * 0.5, color, Vector3.ZERO, parent)
	var up := (b - a) / length
	var side := up.cross(Vector3.BACK)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	strap.basis = Basis(side, up, side.cross(up).normalized())


## Cloth of the actor's top near the middle of the body: [points in rest space, their
## bones, their weights, bones per point, the piece]. Empty without a skinned top.
func _top_cloth(actor: Dictionary) -> Array:
	if actor.has("top_cloth"):
		return actor["top_cloth"]
	var cloth := []
	for piece: MeshInstance3D in (actor["model"] as Node).find_children("top_*", "MeshInstance3D", true, false):
		if not piece.visible or piece.skin == null:
			continue
		var to_skeleton := _relative_xf(actor["skeleton"], actor["model"]).affine_inverse() * _relative_xf(piece, actor["model"])
		var points := PackedVector3Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var per := 4
		for surface in piece.mesh.get_surface_count():
			var arrays := piece.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var from: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var share: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if from.size() != vertices.size() * per:
				continue
			for v in vertices.size():
				var point := to_skeleton * vertices[v]
				if absf(point.x) < 0.14:
					points.append(point)
					bones.append_array(from.slice(v * per, (v + 1) * per))
					weights.append_array(share.slice(v * per, (v + 1) * per))
		if not points.is_empty():
			cloth = [points, bones, weights, per, piece, to_skeleton]
		break
	actor["top_cloth"] = cloth
	return cloth


const MONITOR_FRAME := Color(0.5, 0.54, 0.64)


## A piece sewn onto the actor's top (a lanyard's cord, a tie): [param rows] of points in
## rest space, each joined to the next. It bends with the fabric under it, so it stays
## on the body in any pose. `hold` is the bone its two ends follow. `closed` joins the last point of each row to the first.
## [param trunk_only]: it follows the trunk alone; arms raised over the head pulled
## a tie on the chest into a kink.
func _sewn(actor: Dictionary, rows: Array[PackedVector3Array], color: Color, closed: bool, name_text: String, hold: String = "", trunk_only := false) -> MeshInstance3D:
	var cloth := _top_cloth(actor)
	if cloth.is_empty() or rows.size() < 2:
		return null
	var points: PackedVector3Array = cloth[0]
	var per: int = cloth[3]
	var piece: MeshInstance3D = cloth[4]
	var to_piece := (cloth[5] as Transform3D).affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := rows[0].size()
	var mixes: Array[Array] = []
	for row in rows:
		# One set of bones for the whole row: it keeps its width when the body bends.
		var middle := Vector3.ZERO
		for point in row:
			middle += point / float(columns)
		mixes.append(_nearest_weights(points, cloth[1], cloth[2], per, middle))
	for r in rows.size():
		# Shared with the rows around it, or the piece breaks where the fabric changes bone.
		var mix := _blend_weights(mixes, r, closed)
		var from_end := mini(r, rows.size() - 1 - r)
		if not hold.is_empty() and from_end < 5:
			# The ends stay with what hangs from them, mounted on the bone `hold`.
			var shares := {}
			for k in 4:
				shares[mix[0][k]] = float(shares.get(mix[0][k], 0.0)) + mix[1][k] * from_end / 5.0
			for bind in piece.skin.get_bind_count():
				if piece.skin.get_bind_name(bind) == hold:
					shares[bind] = float(shares.get(bind, 0.0)) + 1.0 - from_end / 5.0
			mix = _heaviest(shares)
		if trunk_only:
			var kept := {}
			for k in 4:
				var bind_name := piece.skin.get_bind_name(mix[0][k])
				if mix[1][k] > 0.0 and bind_name in TRUNK_BONES:
					kept[mix[0][k]] = float(kept.get(mix[0][k], 0.0)) + mix[1][k]
			if not kept.is_empty():
				mix = _heaviest(kept)
		for point in rows[r]:
			st.set_bones(mix[0])
			st.set_weights(mix[1])
			st.add_vertex(to_piece * point)
	for r in rows.size() - 1:
		for c in (columns if closed else columns - 1):
			var a := r * columns + c
			var b := r * columns + (c + 1) % columns
			for i: int in [a, a + columns, b, b, a + columns, b + columns]:
				st.add_index(i)
	st.generate_normals()
	var sewn := MeshInstance3D.new()
	sewn.name = name_text
	sewn.mesh = st.commit()
	var material := _mat(color).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	sewn.material_override = material
	piece.get_parent().add_child(sewn)
	sewn.transform = piece.transform
	sewn.skin = piece.skin
	sewn.skeleton = piece.skeleton
	return sewn


## The weights of row [param at] averaged with its neighbours' ([param wide]: four rows).
static func _blend_weights(mixes: Array[Array], at: int, wide: bool) -> Array:
	var reach := 4 if wide else 1
	var shares := {}
	for r in range(maxi(at - reach, 0), mini(at + reach, mixes.size() - 1) + 1):
		for k in 4:
			var bone: int = mixes[r][0][k]
			shares[bone] = float(shares.get(bone, 0.0)) + mixes[r][1][k] * (reach + 1.0 - absi(r - at))
	return _heaviest(shares)


## Bones and weights at [param at], mixed from the three nearest points of the cloth.
static func _nearest_weights(points: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, per: int, at: Vector3) -> Array:
	var near: Array[Vector2] = []  # [distance, point]
	for i in points.size():
		var distance := points[i].distance_to(at)
		if near.size() < 3 or distance < near[2].x:
			near.append(Vector2(distance, i))
			near.sort()
			near.resize(mini(near.size(), 3))
	var shares := {}
	for entry in near:
		for k in per:
			var i := int(entry.y) * per + k
			shares[bones[i]] = float(shares.get(bones[i], 0.0)) + weights[i] / (entry.x + 0.01)
	return _heaviest(shares)


## The four heaviest bones of [param shares] and their weights, adding up to one.
static func _heaviest(shares: Dictionary) -> Array:
	var order := shares.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return shares[a] > shares[b])
	var out_bones := PackedInt32Array()
	var out_weights := PackedFloat32Array()
	var total := 0.0
	for k in 4:
		out_bones.append(order[k] if k < order.size() else 0)
		out_weights.append(shares[order[k]] if k < order.size() else 0.0)
		total += out_weights[k]
	for k in 4:
		out_weights[k] /= total
	return [out_bones, out_weights]


## The D2 apron, fitted to the body: a bib that follows the chest on the chest
## bone, a skirt on the hips hanging just in front of the thighs (so trousers and
## legs stay behind it), straps round the neck and the yellow D2 patch.
func _apron(actor: Dictionary) -> void:
	var skeleton: Skeleton3D = actor["skeleton"]
	var neck_y := skeleton.get_bone_global_rest(skeleton.find_bone("neck")).origin.y
	var waist_y := skeleton.get_bone_global_rest(skeleton.find_bone("spine")).origin.y
	var bib := _bone_mount(actor, "chest")
	var bib_top := neck_y - 0.13
	_apron_sheet(actor, bib, 0.15, waist_y, bib_top, 0.012, false)
	var patch := _front_at(actor, 0.07, bib_top - 0.08) + Vector3(0, 0, 0.02)
	_box(Vector3(0.08, 0.05, 0.006), patch, D2_YELLOW, Vector3.ZERO, bib)
	for side: float in [-1.0, 1.0]:
		var corner := _front_at(actor, 0.13 * side, bib_top) + Vector3(0, 0, 0.012)
		var neck_side := _surface_hit(actor, Vector3(side, neck_y + 0.02, 0.0), Vector3(-side, 0, 0),
			Vector3(0.07 * side, neck_y, 0.0)) + Vector3(0.004 * side, 0, 0)
		var neck_back := _surface_hit(actor, Vector3(0.035 * side, neck_y + 0.03, -1.0), Vector3.BACK,
			Vector3(0.035 * side, neck_y, -0.07)) + Vector3(0, 0, -0.004)
		_strap(corner, neck_side, 0.025, APRON_DARK, bib)
		_strap(neck_side, neck_back, 0.025, APRON_DARK, bib)
	var hips := _bone_mount(actor, "pelvis")
	if actor["seated"]:
		_box(Vector3(0.38, 0.014, 0.4), Vector3(0, 1.08, 0.22), APRON, Vector3(-6, 0, 0), hips)
	else:
		_apron_sheet(actor, hips, 0.19, waist_y - 0.5, waist_y + 0.02, 0.02, true)
		var band := _front_at(actor, 0.0, waist_y) + Vector3(0, 0, 0.022)
		_box(Vector3(0.4, 0.035, 0.012), band, APRON_DARK, Vector3.ZERO, hips)


## A sheet of apron cloth over the actor's front between heights `low` and
## `high`, `half` wide, `lift` off the clothes. A `hanging` sheet does not dip
## between the legs: each row keeps the most forward point of the body.
func _apron_sheet(actor: Dictionary, parent: Node3D, half: float, low: float, high: float, lift: float, hanging: bool) -> void:
	const COLUMNS := 8
	const ROWS := 7
	var grid: Array[PackedVector3Array] = []
	for r in ROWS + 1:
		var y := lerpf(low, high, float(r) / ROWS)
		var row := PackedVector3Array()
		var row_front := -INF
		for c in COLUMNS + 1:
			var x := lerpf(-half, half, float(c) / COLUMNS)
			var p := _front_at(actor, x, y)
			row_front = maxf(row_front, p.z)
			row.append(p + Vector3(0, 0, lift))
		if hanging:
			for c in row.size():
				var x_k := absf(row[c].x) / half
				row[c].z = row_front + lift - 0.02 * x_k * x_k
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ROWS:
		for c in COLUMNS:
			var a := grid[r][c]
			var b := grid[r][c + 1]
			var d := grid[r + 1][c]
			var e := grid[r + 1][c + 1]
			for v: Vector3 in [a, d, b, b, d, e]:
				st.add_vertex(v)
	st.generate_normals()
	var sheet := MeshInstance3D.new()
	sheet.name = "Apron"
	sheet.mesh = st.commit()
	var material := _mat(APRON).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material_override = material
	parent.add_child(sheet)


## Poses the actor's clip at time `t`: Reposo / Caminar loop, Sentarse stays in
## its seated stretch (frames 18-36), swaying slowly inside it.
func _pose_clip(a: Dictionary, t: float) -> void:
	var skeleton: Skeleton3D = a["skeleton"]
	skeleton.reset_bone_poses()
	var player: AnimationPlayer = a["player"]
	var clip: StringName = a["clip"]
	if player == null or not player.has_animation(clip):
		return
	var at: float
	if clip == ANIM_SIT:
		at = lerpf(SIT_FROM + 0.5, SIT_TO - 0.01, 0.5 + 0.5 * sin(t * 0.5))
	else:
		at = fposmod(t, player.get_animation(clip).length)
	if player.current_animation != clip:
		player.play(clip)
	player.seek(at, true)


## Arm bone names per side, built once: _limb runs for every actor on every frame.
const UPPER_ARM := {"L": "upper_arm.L", "R": "upper_arm.R"}
const FOREARM := {"L": "forearm.L", "R": "forearm.R"}


## Rotates bone `bone` by `deg` degrees around `axis` given in the character's
## space (x = its left, y = up, z = where it looks), on top of the clip.
func _turn(a: Dictionary, bone: String, axis: Vector3, deg: float) -> void:
	var i: int = (a["bones"] as Dictionary).get(bone, -1)
	if i < 0 or is_zero_approx(deg):
		return
	var skeleton: Skeleton3D = a["skeleton"]
	var up := skeleton.get_bone_parent(i)
	var frame := skeleton.get_bone_global_pose(up).basis.get_rotation_quaternion() if up >= 0 else Quaternion.IDENTITY
	var spin := Quaternion(axis.normalized(), deg_to_rad(deg))
	skeleton.set_bone_pose_rotation(i, frame.inverse() * spin * frame * skeleton.get_bone_pose_rotation(i))


## Arm on `side` ("L" or "R"): `lift` raises it forward, `spread` opens it to the
## side, `bend` folds the elbow, `inward` turns the forearm across the body.
func _limb(a: Dictionary, side: String, lift: float, spread: float, bend: float, inward: float = 0.0) -> void:
	var s := 1.0 if side == "L" else -1.0
	_turn(a, UPPER_ARM[side], Vector3.RIGHT, -lift)
	_turn(a, UPPER_ARM[side], Vector3.BACK, spread * s)
	_turn(a, FOREARM[side], Vector3.RIGHT, -bend)
	_turn(a, FOREARM[side], Vector3.UP, -inward * s)


## Turns bone `bone` so it points along `dir` (character's space), whatever the clip does.
func _aim(a: Dictionary, bone: String, child: String, dir: Vector3) -> void:
	var skeleton: Skeleton3D = a["skeleton"]
	var bones: Dictionary = a["bones"]
	var from: int = bones.get(bone, -1)
	var to: int = bones.get(child, -1)
	if from < 0 or to < 0:
		return
	var now := (skeleton.get_bone_global_pose(to).origin - skeleton.get_bone_global_pose(from).origin).normalized()
	var axis := now.cross(dir.normalized())
	if axis.length_squared() > 0.000001:
		_turn(a, bone, axis, rad_to_deg(now.angle_to(dir)))


## Where the elbows go in a _reach(): out to the side more than back.
const ELBOW_OUT := Vector3(0.85, -0.3, -0.35)
## Elbows hanging under the hands: a hand raised to the mouth or the chest.
const ELBOW_DOWN := Vector3(0.6, -0.8, 0.1)
## From the wrist to the middle of the palm, along the forearm.
const PALM := 0.07


## Palm of hand `side` of a rigged actor in the space of the set being built.
func _palm(a: Dictionary, side: String) -> Vector3:
	var skeleton: Skeleton3D = a["skeleton"]
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("forearm." + side)).origin
	# Along the forearm, not the hand bone's own Y: the mannequin's hand bones
	# point back toward the elbow, which put the "palm" above the wrist.
	var world := skeleton.global_transform * (hand + (hand - wrist).normalized() * 0.07)
	return _into.to_local(world) if _into != null and _into.is_inside_tree() else world


## Two-bone reach: the arm on `side` bends so its wrist lands on `target` (world),
## its elbow out and back; `k` blends from the pose it has now. [param elbow_way] is where the
## elbow goes instead (character's space, for the left arm; the right one mirrors it).
func _reach(a: Dictionary, side: String, target: Vector3, k: float, elbow_way := ELBOW_OUT) -> void:
	if k <= 0.0:
		return
	var skeleton: Skeleton3D = a["skeleton"]
	var upper := skeleton.find_bone(UPPER_ARM[side])
	var fore := skeleton.find_bone(FOREARM[side])
	var hand := skeleton.find_bone("hand." + side)
	var l1 := skeleton.get_bone_global_rest(upper).origin.distance_to(skeleton.get_bone_global_rest(fore).origin)
	var l2 := skeleton.get_bone_global_rest(fore).origin.distance_to(skeleton.get_bone_global_rest(hand).origin)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var goal := skeleton.global_transform.affine_inverse() * target
	var span := goal - shoulder
	var d := clampf(span.length(), 0.05, l1 + l2 - 0.002)
	var dir := span.normalized()
	var s := 1.0 if side == "L" else -1.0
	# Elbows out to the side more than back: pressed back against the ribs, the cloth
	# at the front of the armpit folded and showed its dark inside.
	var pole := Vector3(elbow_way.x * s, elbow_way.y, elbow_way.z)
	var across := (pole - dir * dir.dot(pole)).normalized()
	var angle := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var elbow := shoulder + (dir * cos(angle) + across * sin(angle)) * l1
	var now := (skeleton.get_bone_global_pose(fore).origin - shoulder).normalized()
	_aim(a, UPPER_ARM[side], FOREARM[side], now.slerp((elbow - shoulder).normalized(), k))
	var at := skeleton.get_bone_global_pose(fore).origin
	var reach_now := (skeleton.get_bone_global_pose(hand).origin - at).normalized()
	_aim(a, FOREARM[side], "hand." + side, reach_now.slerp((shoulder + dir * d - at).normalized(), k))


## Like _reach(), but it is the palm that lands on `target` (world).
func _grip(a: Dictionary, side: String, target: Vector3, k: float = 1.0, elbow_way := ELBOW_OUT) -> void:
	if k <= 0.0:
		return
	var skeleton: Skeleton3D = a["skeleton"]
	var upper := skeleton.find_bone(UPPER_ARM[side])
	var fore := skeleton.find_bone(FOREARM[side])
	var hand := skeleton.find_bone("hand." + side)
	var from := skeleton.get_bone_pose_rotation(upper)
	var from_fore := skeleton.get_bone_pose_rotation(fore)
	var size := skeleton.global_transform.basis.get_scale().y
	var way := (target - skeleton.global_transform * skeleton.get_bone_global_pose(upper).origin).normalized()
	# The palm goes on from the forearm, whose direction depends on where the wrist is.
	for pass_i in 3:
		skeleton.set_bone_pose_rotation(upper, from)
		skeleton.set_bone_pose_rotation(fore, from_fore)
		_reach(a, side, target - way * PALM * size, 1.0, elbow_way)
		way = (skeleton.global_transform.basis * (skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_pose(fore).origin)).normalized()
	if k < 1.0:
		skeleton.set_bone_pose_rotation(upper, from.slerp(skeleton.get_bone_pose_rotation(upper), k))
		skeleton.set_bone_pose_rotation(fore, from_fore.slerp(skeleton.get_bone_pose_rotation(fore), k))


## Where bone `bone` takes a point of the standing rest pose (character's space), in the
## world: the chest, a thigh or the mouth, wherever the pose has put them.
func _carried(a: Dictionary, bone: String, at: Vector3) -> Vector3:
	var skeleton: Skeleton3D = a["skeleton"]
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * skeleton.get_bone_global_rest(i).affine_inverse() * at)


## A seated person's hands resting on the thighs.
func _hands_on_lap(a: Dictionary) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		_reach(a, side, _carried(a, "thigh." + side, LAP_WRIST * Vector3(s, 1, 1)), 1.0)


## Wrist of a hand resting on the left thigh (standing rest pose: the thigh points down).
const LAP_WRIST := Vector3(0.1, 0.66, 0.125)


## Where the wrists go from the middle of the keyboard (_keys_of, on the desk top; x outwards, y up, z towards him): over the keys, and resting on the wood
## in front of them.
const KEYS_WRIST := Vector3(0.095, 0.055, 0.09)
const REST_WRIST := Vector3(0.14, 0.03, 0.16)


## Middle of the keyboard `a` is seated at, on its desk top: a colleague's own (a["keys"]) or
## the protagonist's (his cubicle, the laptop at home). Vector3.INF without one.
func _keys_of(a: Dictionary) -> Vector3:
	if a.has("keys"):
		return a["keys"]
	return _now().get("keys", Vector3.INF) if a.get("hero", false) and a.get("seated", false) else Vector3.INF


## A point by the keyboard for the wrist on `side`, in the world (see KEYS_WRIST).
func _desk_point(a: Dictionary, side: String, at: Vector3) -> Vector3:
	# Seated facing -z, his left hand is on the -x side; a laptop's keys are narrower.
	var x := at.x * float(_now().get("keys_width", 1.0)) * (-1.0 if side == "L" else 1.0)
	# Every set hangs from the stage with no offset of its own.
	return global_transform * (_keys_of(a) + Vector3(x, at.y, at.z))


## The data of the set on show (_d is the one built last, not always the one shown).
func _now() -> Dictionary:
	return _data.get(_set_id, {})


## Arms folded flat across the chest, one forearm over the other, each hand by the
## opposite elbow.
func _cross_arms(a: Dictionary) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var over := side == "R"
		_aim(a, UPPER_ARM[side], FOREARM[side], Vector3(0.2 * s, -0.8, 0.62 if over else 0.48))
		_aim(a, FOREARM[side], "hand." + side, Vector3(-0.97 * s, 0.12 if over else 0.04, 0.1 if over else 0.08))


func _look(a: Dictionary, yaw: float, pitch: float = 0.0, roll: float = 0.0) -> void:
	_turn(a, "neck", Vector3.UP, yaw * 0.4)
	_turn(a, "head", Vector3.UP, yaw * 0.6)
	_turn(a, "head", Vector3.RIGHT, pitch)
	_turn(a, "head", Vector3.BACK, roll)


func _animate_rig(a: Dictionary, t: float) -> void:
	_pose_clip(a, t)
	match a["mode"]:
		&"talk":
			# Elbows a little out from the body: held in, the armpit folded over itself. The
			# forearms go almost straight ahead: turned in, one hand went through the other.
			_limb(a, "R", 38.0 + 8.0 * sin(t * 1.6), 8.0, 62.0 + 14.0 * sin(t * 2.3), 8.0)
			_limb(a, "L", 34.0 + 5.0 * sin(t * 1.3 + 1.0), 8.0, 66.0 + 8.0 * sin(t * 1.9 + 2.0), 8.0)
			_look(a, 9.0 * sin(t * 0.7), 4.0 * sin(t * 3.1), 3.0 * sin(t * 0.9))
		&"look":
			# Arms loose by the body, breathing: hanging straight he looked like a post.
			for side: String in ["L", "R"]:
				_limb(a, side, 5.0 + 2.0 * sin(t * 0.9), 5.0, 16.0 + 3.0 * sin(t * 0.9 + 0.6), 10.0)
			_look(a, 38.0 * sin(t * 0.55), -3.0, 3.0 * sin(t * 0.4))
		&"crossed":
			_cross_arms(a)
			_look(a, 14.0 * sin(t * 1.2) * maxf(sin(t * 0.4), 0.0), 6.0, -4.0)
			_turn(a, "chest", Vector3.BACK, 2.0 * sin(t * 0.6))
		&"hands_head":
			for side: String in ["L", "R"]:
				# Raised in the frontal plane, the forearm folding over the head.
				var s := 1.0 if side == "L" else -1.0
				_turn(a, UPPER_ARM[side], Vector3.BACK, (118.0 + 4.0 * sin(t * 1.4)) * s)
				_turn(a, UPPER_ARM[side], Vector3.RIGHT, -18.0)
				_turn(a, FOREARM[side], Vector3.BACK, 112.0 * s)
			_look(a, 0.0, 10.0, 7.0 * sin(t * 0.9))
			_turn(a, "chest", Vector3.UP, 8.0 * sin(t * 0.45))
		&"seated_look":
			for side: String in ["L", "R"]:
				_limb(a, side, 8.0, -4.0, 12.0, 10.0)
			_look(a, 50.0 * sin(t * 0.5))
		&"seated_shrug":
			var k := smoothstep(0.2, 0.6, sin(t * 0.9) * 0.5 + 0.5)
			for side: String in ["L", "R"]:
				_limb(a, side, 5.0 + 10.0 * k, 5.0 + 25.0 * k, 10.0 + 45.0 * k, 0.0)
			_look(a, 0.0, -6.0 * k, 12.0 * k)
		&"type_hesitate":
			_animate_hesitate_rig(a, t)
		&"sweep":
			var swing := sin(t * 2.4)
			_turn(a, "chest", Vector3.UP, 14.0 * swing)
			_turn(a, "spine", Vector3.RIGHT, 8.0)
			# Both hands on the stick, which rides on the chest.
			_grip(a, "R", _carried(a, "chest", _broom_at(BROOM_HANDS.x)))
			_grip(a, "L", _carried(a, "chest", _broom_at(BROOM_HANDS.y)))
			_look(a, -8.0 * swing, 10.0)
		&"scan":
			_animate_scan_rig(a, t)
		&"phone":
			if a["clip"] != ANIM_PHONE and a["clip"] != ANIM_PHONE_SIT:
				_limb(a, "R", 20.0, -6.0, 105.0, 24.0)
				_look(a, 0.0, 24.0, 3.0 * sin(t * 0.5))
			elif a["clip"] == ANIM_PHONE:
				# The clip bends the neck so far that long hair stood out from the back.
				_look(a, 0.0, -26.0)
		&"sit_look_up":
			for side: String in ["L", "R"]:
				_limb(a, side, 4.0, -3.0, 0.0, 6.0)
			_look(a, 10.0 * sin(t * 0.3), -22.0 + 3.0 * sin(t * 0.4))
		_:
			_animate_extra_rig(a, t)


## The protagonist's hands go to the keyboard, hover trembling, stop and fall
## back on the desk.
func _animate_hesitate_rig(a: Dictionary, t: float) -> void:
	var cycle := fposmod(_t, 4.4)
	var reach := 0.0
	if cycle < 1.1:
		reach = smoothstep(0.0, 1.1, cycle)
	elif cycle < 2.4:
		reach = 1.0
	elif cycle < 3.2:
		reach = 1.0 - smoothstep(2.4, 3.2, cycle)
	var tremble := 0.0 if reduce_motion or cycle < 1.1 or cycle > 2.4 else 0.006 * sin(t * 26.0)
	for side: String in ["L", "R"]:
		# From the wood in front of the keyboard to the keys and back: from the thighs, the
		# hands went through the desk top.
		_limb(a, side, 16.0, -4.0, 18.0, 16.0)
		if _keys_of(a) != Vector3.INF:
			_reach(a, side, _desk_point(a, side, REST_WRIST.lerp(KEYS_WRIST, reach) + Vector3(0, 0.03 * sin(reach * PI) + tremble, 0)), 1.0)
	var down := smoothstep(2.6, 3.4, cycle) * (1.0 - smoothstep(4.0, 4.4, cycle))
	_look(a, 10.0 * sin(t * 0.6) * (1.0 - reach), 8.0 + 16.0 * down, -8.0 * down)


## Where the cashier's palm takes the product and where it lets it go (character's space).
const SCAN_GRAB := Vector3(-0.36, 1.03, 0.42)
const SCAN_DROP := Vector3(0.12, 1.03, 0.42)


## Grab from the belt, swipe over the scanner, drop at the bag.
func _animate_scan_rig(a: Dictionary, _t_actor: float) -> void:
	var cycle := fposmod(_t, 1.8) / 1.8
	var k := 0.0
	if cycle >= 0.3 and cycle < 0.75:
		k = smoothstep(0.3, 0.75, cycle)
	elif cycle >= 0.75:
		k = 1.0 - smoothstep(0.75, 1.0, cycle)
	_turn(a, "spine", Vector3.RIGHT, 10.0)
	_turn(a, "chest", Vector3.UP, lerpf(-12.0, 18.0, k))
	# The hand goes along the edge of the counter, over it, with the can in the palm.
	_grip(a, "R", (a["skeleton"] as Skeleton3D).global_transform * (SCAN_GRAB.lerp(SCAN_DROP, k) + Vector3(0, 0.07 * sin(k * PI), 0)))
	_limb(a, "L", 38.0, -6.0, 45.0, 8.0)
	_look(a, lerpf(-12.0, 16.0, k), 8.0)
	a["carry"] = cycle >= 0.3 and cycle < 0.78


func _animate_actor(a: Dictionary) -> void:
	if a.get("rig", false):
		_animate_rig(a, _t + float(a["phase"]))


# --- Set animation ---------------------------------------------------------------

func _animate_news(d: Dictionary, p: float) -> void:
	# The second shot is the big screen: only the top of his head showed over the lower third.
	(d["anchor"]["root"] as Node3D).visible = _shot != 1 and not d["anchor"].get("absent", false)
	var rise := 1.0
	var crash := 0.0
	match _shot:
		0:
			rise = 0.35 + 0.65 * p
		1:
			crash = smoothstep(0.35, 0.6, p)
		_:
			crash = 1.0
	var bars: Array = d["bars"]
	for i in bars.size():
		var bar: MeshInstance3D = bars[i]
		var full: float = bar.get_meta(&"full")
		var grow := clampf(rise * bars.size() - i, 0.0, 1.0)
		var fallen := clampf(crash * 2.0 - float(bars.size() - 1 - i) / bars.size(), 0.0, 1.0)
		var h := maxf(lerpf(full * grow, 0.08 + 0.02 * i, fallen), 0.02)
		bar.scale.y = h
		bar.position.y = 1.52 + h * 0.5
		var mat: StandardMaterial3D = bar.material_override
		mat.emission = Palette.BUTTON.lerp(ERROR_RED, fallen)
	var arrow: Node3D = d["arrow"]
	arrow.visible = crash > 0.4
	arrow.position.y = 2.75 - (0.0 if reduce_motion else 0.08 * absf(sin(_t * 3.0)))
	var stamp: Node3D = d["stamp"]
	var stamp_t := _t - 0.9 if _shot == 0 else 10.0
	stamp.visible = stamp_t >= 0.0
	var pop := clampf(stamp_t / 0.22, 0.0, 1.0)
	stamp.scale = Vector3.ONE * lerpf(2.0, 1.0, pop * pop)
	(d["screen_light"] as OmniLight3D).light_color = Palette.BUTTON.lerp(ERROR_RED, crash)
	var logo: StandardMaterial3D = d["logo_mat"]
	logo.emission_energy_multiplier = LOGO_ENERGY * (1.0 - 0.6 * crash)
	for mat: StandardMaterial3D in d["side_mats"]:
		mat.emission = Palette.CONTROL_TOWER_END.lerp(ERROR_RED, crash)
		mat.emission_energy_multiplier = 1.3 * (_pulse if crash > 0.5 else 1.0)


func _animate_office(d: Dictionary) -> void:
	var err: StandardMaterial3D = d["err_mat"]
	err.emission_energy_multiplier = 1.8 * _pulse
	for light: OmniLight3D in d["red_lights"]:
		light.light_energy = 1.1 * _pulse
	var flicker := 1.0
	if not reduce_motion:
		flicker = 0.25 if _rng.randf() < 0.08 else 1.0
	(d["ceiling_light"] as OmniLight3D).light_energy = 1.3 * flicker
	(d["ceiling_mat"] as StandardMaterial3D).emission_energy_multiplier = 2.6 * flicker


func _animate_no_code(d: Dictionary) -> void:
	(d["caret"] as Node3D).visible = reduce_motion or fposmod(_t, 1.0) < 0.55
	var marks: Array = d["marks"]
	for i in marks.size():
		var mark: Label3D = marks[i]
		var phase := fposmod(_t * 0.45 + i * 0.33, 1.0)
		mark.position.y = 1.38 + 0.18 * phase  # low enough to stay in the push-in frame
		mark.modulate.a = sin(phase * PI)


func _animate_building(d: Dictionary, p: float) -> void:
	var windows: Array = d["windows"]
	var order: Array = d["window_order"]
	for n in order.size():
		var mat: StandardMaterial3D = windows[order[n]]
		var off_at := 0.06 + 0.56 * float(n) / order.size()
		var lit := p < off_at
		var energy := 1.3 if lit else 0.0
		if not is_equal_approx(mat.emission_energy_multiplier, energy):  # most windows keep their state
			mat.emission_energy_multiplier = energy
			mat.emission = LAMP if lit else WINDOW_OFF
	(d["shutter"] as Node3D).scale.y = clampf(smoothstep(0.6, 0.72, p), 0.02, 1.0)
	var closed: Node3D = d["closed"]
	var pop := smoothstep(0.74, 0.8, p)
	closed.visible = pop > 0.0
	closed.scale = Vector3.ONE * lerpf(1.6, 1.0, pop)
	(d["closed_mat"] as StandardMaterial3D).emission_energy_multiplier = 1.6 * _pulse
	if not reduce_motion and _rng.randf() < 0.05:
		var blinkers: Array = d["blinkers"]
		var mat: StandardMaterial3D = blinkers[_rng.randi() % blinkers.size()]
		mat.emission_energy_multiplier = 0.0 if mat.emission_energy_multiplier > 0.5 else 1.2
	_twinkle(d)


func _animate_street(d: Dictionary, delta: float) -> void:
	var hanger: Node3D = d["hanger"]
	hanger.rotation_degrees.z = 0.0 if reduce_motion else 6.0 * sin(_t * 1.7)
	if d.has("clouds") and not reduce_motion:
		for cloud: Node3D in d["clouds"]:
			cloud.position.x = fposmod(cloud.position.x + delta * 0.6 + 35.0, 70.0) - 35.0
	if d.has("board_mat") and _set_id == &"credits_night":
		(d["board_mat"] as StandardMaterial3D).emission_energy_multiplier = 0.9 * (0.9 + 0.1 * _pulse)
	_twinkle(d)


func _animate_register(d: Dictionary, p: float) -> void:
	var hero: Dictionary = d["hero"]
	var cycle := fposmod(_t, 1.8) / 1.8
	var count := int(floor(_t / 1.8))
	var belt: Dictionary = d["belt"]
	var span: float = belt["span"]
	var step := span / 4.0
	for i in (d["belt_items"] as Array).size():
		var item: Node3D = d["belt_items"][i]
		item.position.x = float(belt["end"]) + float(belt["dir"]) * fposmod(span - i * step - cycle * step, span)
	var carried: Node3D = d["carried"]
	carried.visible = hero.get("carry", false) and hero.get("rig", false)
	if carried.visible:
		carried.position = _palm(hero, "R") + Vector3(0, -0.05, 0.03)
	var beep := cycle > 0.5 and cycle < 0.6
	(d["scanner_mat"] as StandardMaterial3D).emission_energy_multiplier = 3.0 if beep else 1.0
	d["scanned"] = count + 1
	var total: Label3D = d["total"]
	var amount: Label3D = d["amount"]
	var show_total := p >= 0.5
	total.visible = show_total
	total.scale = Vector3.ONE * (1.0 + 0.3 * (1.0 - smoothstep(0.5, 0.56, p)))
	var amount_text := "%d" % (1250 * (count + 1) + 450 * (count % 3))
	if amount.text != amount_text:  # it changes once per scan; Label3D re-lays out on every set
		amount.text = amount_text


func _twinkle(d: Dictionary) -> void:
	if reduce_motion or not d.has("stars"):
		return
	var stars: Array = d["stars"]
	if _rng.randf() < 0.3:
		var star: StandardMaterial3D = stars[_rng.randi() % stars.size()]
		star.emission_energy_multiplier = _rng.randf_range(0.6, 2.6)


# --- Primitive helpers (same technique as the title room) ------------------------

func _node(parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation_degrees = rot_deg
	parent.add_child(node)
	return node


func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _mat_cache.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.85
		_mat_cache[key] = mat
	return _mat_cache[key]


func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


func _add_mesh(mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_deg
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else _into).add_child(node)
	return node


func _box(box_size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return _add_mesh(mesh, pos, _mat(color), rot_deg, parent)


func _glow(box_size: Vector3, pos: Vector3, color: Color, energy: float = 2.0, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return _add_mesh(mesh, pos, _glow_mat(color, energy), rot_deg, parent)


func _cyl_mesh(top: float, bottom: float, height: float, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


func _cyl(top: float, bottom: float, height: float, pos: Vector3, color: Color, segments: int = 10, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	return _add_mesh(_cyl_mesh(top, bottom, height, segments), pos, _mat(color), rot_deg, parent)


func _glow_cyl(radius: float, height: float, pos: Vector3, color: Color, energy: float, segments: int = 10, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	return _add_mesh(_cyl_mesh(radius, radius, height, segments), pos, _glow_mat(color, energy), rot_deg, parent)


func _ball_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 5
	return mesh


func _ball(radius: float, pos: Vector3, color: Color, ball_scale: Vector3 = Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var node := _add_mesh(_ball_mesh(radius), pos, _mat(color), Vector3.ZERO, parent)
	node.scale = ball_scale
	return node


func _glow_ball(radius: float, pos: Vector3, color: Color, energy: float) -> MeshInstance3D:
	return _add_mesh(_ball_mesh(radius), pos, _glow_mat(color, energy), Vector3.ZERO, null)


## A word painted in the set (sign, screen, stamp), with the theme's bold font.
func _text(text: String, pos: Vector3, height: float, color: Color, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null, outline: bool = true) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = _bold
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = color
	label.outline_size = 22 if outline else 0
	label.outline_modulate = OUTLINE
	label.position = pos
	label.rotation_degrees = rot_deg
	(parent if parent != null else _into).add_child(label)
	return label


func _light(pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.3
	_into.add_child(light)
	return light
