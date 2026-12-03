extends "res://game/presentation/cinematics/scripts/intro_stage.gd"
## Low-poly 3D sets of the tale cinematic, S04 "Que pase el aserrador" (#184).
## It reuses the ending stage and the intro's pieces (seated people, the house)
## through the same hooks; only its own sets, models and gestures are new. No
## particles: the sawdust is a few static piles.
##
## The tale is told only by its motif (NAR-007): a man with no money says he
## knows a trade, gets the chance and learns it on the job. No text of the tale
## is painted; the words in the sets are generic ("TALLER", "Se busca personal")
## or the game's own ("Reunión con cliente", "El Aserrador"). Author of the tale:
## Jesús del Corral; rights status unverified (#150).
##
## Sets: the protagonist's room at night (he remembers the story), a dirt road to
## a village workshop, the workshop (the owner asks, the man answers sure of
## himself, the owner sends him to the yard), the yard (he watches, tries, and
## by sunset saws like the others) and the room in the morning (he wakes up and
## goes to the laptop, where a client meeting waits).

## Every set of the tale, in the order it first appears.
const TALE_SETS: Array[StringName] = [
	&"bedroom_night",   # he sits on the bed and remembers
	&"tale_road",       # the man walks to the village workshop
	&"tale_workshop",   # 0 the owner asks, 1 the man answers sure of himself, 2 off to the yard
	&"tale_yard",       # 0 he watches the others, 1 he tries, 2 at sunset he saws like an expert
	&"bedroom_morning", # 0 he wakes up and stretches, 1 the laptop with the client meeting
]
## Model ids the tale uses. The people of the tale have no R3 models of their
## own: the playground maps them to employee_*.glb and the scene only adds the
## man's straw hat (their colors stay the models').
const TALE_MODEL_IDS: PackedStringArray = [
	"protagonist", "tale_newcomer", "tale_owner", "tale_worker_1", "tale_worker_2",
	"computer_desk", "office_chair", "laptop", "desk_lamp", "floor_lamp", "small_plant", "tall_plant",
	"coffee_table", "phone_tier1",
]
const STRAW := Color(0.86, 0.72, 0.42)
const WOOD := Color(0.62, 0.42, 0.25)
const WOOD_DARK := Color(0.42, 0.27, 0.16)
const PLANK := Color(0.85, 0.66, 0.42)
const DIRT := Color(0.7, 0.55, 0.38)
const GRASS := Color(0.45, 0.62, 0.32)
## Tops of the dirt road of _countryside() and of the workshop's plank floor:
## the people of the tale stand on them, not inside them.
const DIRT_TOP := 0.02
const WORKSHOP_FLOOR_TOP := 0.05
const BLADE := Color(0.78, 0.8, 0.84)
## Fallback looks of the people of the tale (plain work clothes).
const TALE_LOOKS := {
	"tale_newcomer": {"skin": Color(0.62, 0.45, 0.33), "hair": Color(0.2, 0.14, 0.1), "shirt": Color(0.85, 0.82, 0.72),
		"pants": Color(0.35, 0.3, 0.24), "hair_style": 0},
	"tale_owner": {"skin": Color(0.5, 0.35, 0.25), "hair": Color(0.4, 0.38, 0.36), "shirt": Color(0.55, 0.3, 0.26),
		"pants": Color(0.3, 0.3, 0.34), "hair_style": 0},
	"tale_worker_1": {"skin": Color(0.55, 0.38, 0.26), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.4, 0.5, 0.36),
		"pants": Color(0.3, 0.28, 0.26), "hair_style": 2},
	"tale_worker_2": {"skin": Color(0.86, 0.68, 0.55), "hair": Color(0.3, 0.18, 0.1), "shirt": Color(0.36, 0.42, 0.58),
		"pants": Color(0.3, 0.28, 0.26), "hair_style": 1},
}

## The game's name for the minigame the tale unlocks, shown on the laptop.
@export var minigame_name: String = "El Aserrador"


func _knows_set(id: StringName) -> bool:
	return TALE_SETS.has(id)


func _model_ids() -> PackedStringArray:
	return TALE_MODEL_IDS


func play_set(id: StringName, shot: int = 0, seconds: float = 6.0) -> void:
	super.play_set(id, shot, seconds)
	if _set_id == id:
		_stage_tale_shot()
		_update(0.0)


func _build_extra_set(id: StringName) -> void:
	match id:
		&"bedroom_night":
			_build_bedroom(false)
		&"bedroom_morning":
			_build_bedroom(true)
		&"tale_road":
			_build_road()
		&"tale_workshop":
			_build_workshop()
		&"tale_yard":
			_build_yard()


func _animate_extra_set(d: Dictionary, p: float, delta: float) -> void:
	match _set_id:
		&"tale_road":
			var man: Dictionary = d["man"]
			(man["root"] as Node3D).position.x = lerpf(-5.0, 0.6, 0.5 if reduce_motion else p)
			_drift_clouds(d, delta)
		&"tale_workshop":
			_drift_clouds(d, delta)
		&"tale_yard":
			_animate_yard(d)
		&"bedroom_night", &"bedroom_morning":
			if d.has("lamp"):
				(d["lamp"] as OmniLight3D).light_energy = float(d["lamp_energy"]) * (0.94 + 0.06 * _pulse)


# --- Sets -------------------------------------------------------------------------

## The protagonist's room (the house of the intro): night, or morning with the meeting.
func _build_bedroom(morning: bool) -> void:
	if morning:
		_d["env"] = _env_of(Color(0.75, 0.82, 0.95), Color(0.95, 0.88, 0.8), 0.75, Color(0.9, 0.85, 0.8), 0.006, 0.6)
		_d["shots"] = [
			_shot_of(Vector3(-0.1, 1.45, 0.7), Vector3(0.25, 1.4, 0.45), Vector3(2.2, 1.15, -1.4), Vector3(2.2, 1.2, -1.4), 50.0),
			_shot_of(Vector3(1.6, 1.7, 0.8), Vector3(0.9, 1.22, -1.5), Vector3(0.1, 1.0, -1.9), Vector3(0.3, 0.95, -2.15), 48.0),
		]
	else:
		_d["env"] = _env_of(Color(0.05, 0.05, 0.13), Color(0.4, 0.38, 0.62), 0.45, Color(0.14, 0.12, 0.3), 0.02)
		_d["shots"] = [_shot_of(Vector3(-0.2, 1.5, 0.8), Vector3(0.25, 1.4, 0.45), Vector3(2.2, 1.2, -1.5), Vector3(2.2, 1.25, -1.5), 48.0)]
	var wall := Color(0.4, 0.34, 0.52) if not morning else Color(0.72, 0.66, 0.8)
	_box(Vector3(9, 0.2, 8), Vector3(0, -0.1, 0), Color(0.5, 0.36, 0.26))
	for i in 9:
		_box(Vector3(0.02, 0.012, 8), Vector3(-4.0 + i * 1.0, 0.006, 0), Color(0.42, 0.3, 0.22))
	_box(Vector3(9, 3.0, 0.2), Vector3(0, 1.5, -2.6), wall)
	_box(Vector3(0.2, 3.0, 8), Vector3(-3.2, 1.5, 0), wall.darkened(0.1))
	_box(Vector3(0.2, 3.0, 8), Vector3(3.6, 1.5, 0), wall.darkened(0.1))
	_box(Vector3(9, 0.2, 8), Vector3(0, 3.0, 0), wall.darkened(0.4))
	# Window over the bed: the moon at night, the sun in the morning.
	_box(Vector3(1.3, 1.1, 0.08), Vector3(2.6, 1.85, -2.48), Color(0.9, 0.88, 0.85))
	_glow(Vector3(1.16, 0.96, 0.02), Vector3(2.6, 1.85, -2.43), Color(0.12, 0.15, 0.4) if not morning else Color(0.6, 0.8, 1.0), 0.9 if not morning else 1.3)
	_glow_cyl(0.13, 0.01, Vector3(2.85, 2.05, -2.41), Color(0.9, 0.92, 1.0) if not morning else Palette.BRAND_YELLOW, 1.8, 12, Vector3(90, 0, 0))
	_box(Vector3(0.04, 0.96, 0.03), Vector3(2.6, 1.85, -2.42), Color(0.9, 0.88, 0.85))
	if morning:
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.92, 0.78)
		sun.light_energy = 0.8
		sun.rotation_degrees = Vector3(-35, 160, 0)
		_into.add_child(sun)
	# The bed (R3's beds were not converted): a plain one in the house's colors.
	_box(Vector3(1.4, 0.3, 2.1), Vector3(2.6, 0.15, -1.4), Color(0.35, 0.28, 0.24))
	_box(Vector3(1.36, 0.14, 2.0), Vector3(2.6, 0.37, -1.4), Color(0.88, 0.88, 0.92))
	_box(Vector3(1.38, 0.06, 1.2), Vector3(2.6, 0.46, -0.95), Color(0.32, 0.45, 0.7))
	_box(Vector3(0.6, 0.12, 0.35), Vector3(2.6, 0.5, -2.15), Color(0.95, 0.95, 0.98))
	# Desk with the laptop: off at night, the client meeting in the morning.
	var top := 0.76
	var desk := _spawn("computer_desk", Vector3(0.3, 0, -2.1))
	if desk != null:
		top = _box_in_set(desk).end.y
	else:
		_box(Vector3(1.25, 0.05, 0.67), Vector3(0.3, 0.735, -2.1), Color(0.6, 0.45, 0.32))
		for x: float in [-0.28, 0.88]:
			_box(Vector3(0.05, 0.71, 0.6), Vector3(x, 0.355, -2.1), Color(0.3, 0.25, 0.22))
	_laptop_meeting(Vector3(0.3, top, -2.12), morning)
	if _spawn("desk_lamp", Vector3(0.82, top, -2.25), -30.0) == null:
		_cyl(0.06, 0.15, 0.16, Vector3(0.82, top + 0.5, -2.25), Palette.STRESS, 8, Vector3(0, 0, 30))
	if _spawn("small_plant", Vector3(-0.18, top, -2.25)) == null:
		_cyl(0.08, 0.06, 0.12, Vector3(-0.18, top + 0.06, -2.25), Color(0.75, 0.45, 0.3))
	if _spawn("floor_lamp", Vector3(-2.5, 0, -2.0)) == null:
		_cyl(0.03, 0.03, 1.6, Vector3(-2.5, 0.8, -2.0), GRAPHITE)
	_box(Vector3(0.12, 0.12, 0.005), Vector3(0.95, 1.38, -2.49), Palette.BRAND_YELLOW, Vector3(0, 0, -5))
	_text("Ser mi\npropio jefe", Vector3(0.95, 1.38, -2.484), 0.022, OUTLINE, Vector3(0, 0, -5), null, false)
	# The protagonist sits on the edge of the bed (and, in the morning, at the desk).
	var on_bed := _person("protagonist", Vector3(1.75, 0, -1.25), -90.0, &"stretch" if morning else &"sit_look_up", true)
	_d["hero_bed"] = on_bed
	if morning:
		_d["hero_desk"] = _seated("protagonist", Vector3(0.3, 0, -1.85), 180.0, &"type")
	_d["lamp_energy"] = 1.2 if not morning else 0.5
	_d["lamp"] = _light(Vector3(0.7, top + 0.45, -1.95), LAMP, float(_d["lamp_energy"]), 2.8)
	if not morning:
		_light(Vector3(2.4, 1.8, -1.9), Color(0.6, 0.65, 1.0), 0.9, 3.5)
		_light(Vector3(0.8, 1.7, -0.3), LAMP, 0.9, 3.5)
	else:
		_light(Vector3(2.2, 2.0, -1.6), Color(1.0, 0.95, 0.85), 1.0, 5.0)


## The road to the village workshop, in the warm colors of an old story.
func _build_road() -> void:
	_d["env"] = _env_of(Color(0.98, 0.84, 0.6), Color(0.95, 0.82, 0.62), 0.7, Color(0.98, 0.84, 0.62), 0.008, 0.6)
	_d["shots"] = [_shot_of(Vector3(-5.5, 1.6, 6.5), Vector3(0.5, 1.7, 6.0), Vector3(-4.6, 1.4, 0.0), Vector3(1.6, 1.5, -1.0), 52.0)]
	_countryside()
	_shed(Vector3(3.6, 0, -4.0), true)
	# A board by the door: the workshop is looking for people.
	_cyl(0.04, 0.04, 1.5, Vector3(1.2, 0.75, -1.6), WOOD_DARK, 6)
	_box(Vector3(1.2, 0.6, 0.05), Vector3(1.2, 1.4, -1.55), PLANK)
	_text("Se busca\npersonal", Vector3(1.2, 1.4, -1.52), 0.18, WOOD_DARK, Vector3.ZERO, null, false)
	var man := _person("tale_newcomer", Vector3(-5.0, DIRT_TOP, 0.0), 90.0, &"walk_tale", false, TALE_LOOKS["tale_newcomer"])
	if man.get("rig", false):
		man["clip"] = ANIM_WALK
	_hat(man)
	_d["man"] = man


## Inside the workshop: the owner and the man face to face.
func _build_workshop() -> void:
	_d["env"] = _env_of(Color(0.98, 0.84, 0.6), Color(0.95, 0.8, 0.62), 0.65, Color(0.95, 0.8, 0.6), 0.01, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-2.1, 1.65, 1.5), Vector3(-1.85, 1.62, 1.25), Vector3(0.6, 1.4, -0.5), Vector3(0.6, 1.42, -0.5), 46.0),
		_shot_of(Vector3(2.1, 1.65, 1.45), Vector3(1.85, 1.62, 1.2), Vector3(-0.7, 1.4, -0.3), Vector3(-0.7, 1.42, -0.3), 46.0),
		_shot_of(Vector3(-0.4, 1.9, 4.0), Vector3(-0.2, 1.8, 3.4), Vector3(0.4, 1.2, -1.0), Vector3(0.6, 1.2, -1.0), 50.0),
	]
	_box(Vector3(30, 0.2, 30), Vector3(0, -0.1, 0), DIRT)
	_box(Vector3(7.0, WORKSHOP_FLOOR_TOP, 5.0), Vector3(0, WORKSHOP_FLOOR_TOP * 0.5, -1.0), WOOD)
	for i in 10:
		_box(Vector3(0.02, 0.052, 5.0), Vector3(-3.3 + i * 0.7, 0.026, -1.0), WOOD_DARK)
	_box(Vector3(7.0, 3.2, 0.15), Vector3(0, 1.6, -3.5), WOOD)
	_box(Vector3(0.15, 3.2, 5.0), Vector3(-3.5, 1.6, -1.0), WOOD.darkened(0.1))
	_box(Vector3(0.15, 3.2, 5.0), Vector3(3.5, 1.6, -1.0), WOOD.darkened(0.1))
	for i in 8:
		_box(Vector3(0.05, 3.2, 0.02), Vector3(-3.1 + i * 0.9, 1.6, -3.42), WOOD_DARK)
	_box(Vector3(7.4, 0.15, 5.4), Vector3(0, 3.25, -1.0), WOOD_DARK)
	# Saws and tools hanging on the back wall, a workbench, planks leaning on the side.
	for i in 4:
		var saw := _node(_into, Vector3(-2.4 + i * 0.7, 2.2, -3.38), Vector3(0, 0, -8 + i * 5))
		_box(Vector3(0.12, 0.16, 0.04), Vector3(0, 0.22, 0), WOOD_DARK, Vector3.ZERO, saw)
		_box(Vector3(0.18, 0.55, 0.01), Vector3(0, -0.12, 0), BLADE, Vector3.ZERO, saw)
	_box(Vector3(2.4, 0.08, 0.8), Vector3(-1.6, 0.9, -2.9), WOOD_DARK)
	for x: float in [-2.7, -0.5]:
		_box(Vector3(0.08, 0.86, 0.7), Vector3(x, 0.45, -2.9), WOOD_DARK)
	_box(Vector3(0.9, 0.1, 0.25), Vector3(-1.9, 0.99, -2.85), PLANK)
	for i in 5:
		_box(Vector3(0.22, 2.2, 0.05), Vector3(3.2, 1.1, -2.6 + i * 0.3), PLANK.darkened(0.05 * (i % 2)), Vector3(0, 0, 8))
	_text("TALLER", Vector3(0, 2.75, -3.4), 0.36, WOOD_DARK.darkened(0.3), Vector3.ZERO, null, false)
	# Through the open front: the yard with logs and the hills.
	_sky(false)
	for i in 3:
		_cyl(0.25, 0.25, 2.0, Vector3(-1.5 + i * 0.55, 0.25, 4.5), WOOD, 8, Vector3(0, 0, 90))
	var owner := _person("tale_owner", Vector3(0.7, WORKSHOP_FLOOR_TOP, -0.5), -100.0, &"talk", false, TALE_LOOKS["tale_owner"])
	_d["owner"] = owner
	var man := _person("tale_newcomer", Vector3(-0.7, WORKSHOP_FLOOR_TOP, -0.3), 80.0, &"listen", false, TALE_LOOKS["tale_newcomer"])
	_hat(man)
	_d["man"] = man
	_light(Vector3(0, 2.8, 0.5), LAMP, 1.3, 7.0)
	_light(Vector3(-1.5, 1.8, 1.5), Color(1.0, 0.88, 0.7), 1.0, 5.0)


## The yard: logs on sawhorses, two workers sawing, the man learning.
func _build_yard() -> void:
	_d["env"] = _env_of(Color(0.98, 0.84, 0.6), Color(0.95, 0.82, 0.64), 0.7, Color(0.98, 0.84, 0.62), 0.008, 0.6)
	_d["sunset_env"] = _env_of(Color(0.95, 0.5, 0.35), Color(0.95, 0.6, 0.45), 0.6, Color(0.95, 0.55, 0.4), 0.008, 0.8)
	_d["shots"] = [
		_shot_of(Vector3(-0.6, 1.75, 4.4), Vector3(0.2, 1.65, 3.8), Vector3(0.0, 1.0, -0.5), Vector3(0.2, 1.0, -0.5), 52.0),
		_shot_of(Vector3(1.25, 1.45, 1.7), Vector3(1.0, 1.4, 1.4), Vector3(0.0, 1.0, -0.2), Vector3(0.0, 1.0, -0.2), 46.0),
		_shot_of(Vector3(-3.0, 1.3, 3.6), Vector3(-1.8, 1.4, 3.3), Vector3(0.3, 1.1, -0.4), Vector3(0.4, 1.1, -0.4), 50.0),
	]
	_countryside()
	_shed(Vector3(0.5, 0, -6.5), false)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.7)
	sun.light_energy = 0.8
	sun.rotation_degrees = Vector3(-40, -30, 0)
	_into.add_child(sun)
	_d["sun"] = sun
	# Three sawhorses with planks; the workers on the sides, the man in the middle.
	var cast := [["tale_worker_1", -2.4], ["tale_newcomer", 0.0], ["tale_worker_2", 2.4]]
	var sawyers: Array[Dictionary] = []
	for entry: Array in cast:
		var x: float = entry[1]
		_sawhorse(Vector3(x, 0, 0.0))
		var person := _person(entry[0], Vector3(x + 0.25, DIRT_TOP, -0.62), 0.0, &"saw", false, TALE_LOOKS[entry[0]])
		_hand_saw(person)
		if entry[0] == "tale_newcomer":
			_hat(person)
			_d["man"] = person
		sawyers.append(person)
		# Sawdust: static piles under the cut (no particles).
		for k in 3:
			_cyl(0.0, 0.12 - k * 0.03, 0.05, Vector3(x + 0.25 + k * 0.12 - 0.12, 0.025, 0.05 + k * 0.05), PLANK.lightened(0.2), 8)
	_d["sawyers"] = sawyers
	# The pile of cut planks next to the man grows during the last shot.
	var pile: Array[Node3D] = []
	for i in 8:
		var plank := _box(Vector3(1.0, 0.06, 0.22), Vector3(1.2, 0.03 + i * 0.062, 1.1 + (i % 2) * 0.05), PLANK.darkened(0.04 * (i % 3)), Vector3(0, -6 + (i % 3) * 5, 0))
		pile.append(plank)
	_d["pile"] = pile
	_light(Vector3(0, 2.6, 2.0), LAMP, 1.0, 8.0)


# --- Pieces -----------------------------------------------------------------------

## Hills, trees and a dirt road: the countryside of the tale.
func _countryside() -> void:
	_box(Vector3(80, 0.2, 60), Vector3(0, -0.1, 0), GRASS)
	_box(Vector3(80, DIRT_TOP, 2.6), Vector3(0, DIRT_TOP * 0.5, 0.2), DIRT)
	_sky(false)
	for spec: Array in [[-18.0, -22.0, 9.0], [-4.0, -26.0, 12.0], [12.0, -24.0, 10.0], [26.0, -20.0, 8.0]]:
		_ball(1.0, Vector3(spec[0], -2.0, spec[1]), GRASS.darkened(0.12), Vector3(spec[2], spec[2] * 0.45, spec[2] * 0.6))
	for x: float in [-9.0, -6.5, 7.5, 10.0]:
		_tree(Vector3(x, 0, -3.5), Color(0.35, 0.55, 0.28))
	for i in 12:
		_box(Vector3(0.08, 0.7, 0.08), Vector3(-10.0 + i * 1.6, 0.35, 1.8), WOOD_DARK)
	_box(Vector3(19.0, 0.06, 0.04), Vector3(-1.2, 0.55, 1.8), WOOD)


## The village workshop seen from outside: plank walls, a gable roof, TALLER.
func _shed(at: Vector3, sign_board: bool) -> void:
	_box(Vector3(6.0, 3.0, 4.0), at + Vector3(0, 1.5, 0), WOOD)
	for i in 9:
		_box(Vector3(0.05, 3.0, 0.02), at + Vector3(-2.8 + i * 0.7, 1.5, 2.01), WOOD_DARK)
	# Gable roof: a triangular prism (apex up) squashed to a low pitch, eaves over the walls.
	var roof := _cyl(3.7, 3.7, 4.3, at + Vector3(0, 3.0 + 1.85 * 0.42, 0), Color(0.55, 0.3, 0.22), 3, Vector3(-90, 0, 0))
	roof.scale = Vector3(1.0, 1.0, 0.42)
	_box(Vector3(1.6, 2.2, 0.06), at + Vector3(0, 1.1, 2.03), WOOD_DARK.darkened(0.3))
	if sign_board:
		_box(Vector3(2.2, 0.6, 0.06), at + Vector3(0, 2.6, 2.06), PLANK)
		_text("TALLER", at + Vector3(0, 2.6, 2.1), 0.36, WOOD_DARK.darkened(0.3), Vector3.ZERO, null, false)
	for i in 3:
		_cyl(0.22, 0.22, 1.8, at + Vector3(-2.2 + i * 0.5, 0.22, 2.6), WOOD, 8, Vector3(0, 0, 90))


## A sawhorse with a plank across it (along x), its top at about 0.75 m.
func _sawhorse(at: Vector3) -> void:
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.12, 0.12]:
			_box(Vector3(0.06, 0.75, 0.06), at + Vector3(x, 0.36, z * 2.0), WOOD_DARK, Vector3(z * 100.0, 0, 0))
		_box(Vector3(0.08, 0.08, 0.1), at + Vector3(x, 0.7, 0), WOOD_DARK)
	_box(Vector3(1.3, 0.07, 0.24), at + Vector3(0, 0.77, 0), PLANK)


## A hand saw in the right hand: wooden handle, steel blade pointing forward.
func _hand_saw(actor: Dictionary) -> void:
	var at: Node3D
	var base: Vector3
	if actor.get("rig", false):
		at = _bone_mount(actor, "hand.R")
		base = Vector3(-0.35, 0.86, 0.05)
	else:
		at = actor["hand_r"]
		base = Vector3(0, -0.05, 0.03)
	if actor.get("rig", false):
		# Rest pose: arm down, so the blade points down and a bit back; raising the
		# arm to saw turns it forward and slightly down, over the plank.
		var along := Vector3(0, -0.94, -0.34)
		_box(Vector3(0.04, 0.12, 0.1), base, WOOD_DARK, Vector3(20, 0, 0), at)
		_box(Vector3(0.006, 0.5, 0.12), base + along * 0.3 + Vector3(0, 0, 0.03), BLADE, Vector3(20, 0, 0), at)
		return
	_box(Vector3(0.04, 0.1, 0.12), base, WOOD_DARK, Vector3.ZERO, at)
	_box(Vector3(0.006, 0.12, 0.5), base + Vector3(0, -0.03, 0.3), BLADE, Vector3(8, 0, 0), at)


## The man's straw hat (the tale's own look, on top of the model).
func _hat(actor: Dictionary) -> void:
	var at: Node3D
	var base: Vector3
	if actor.get("rig", false):
		at = _bone_mount(actor, "head")
		base = Vector3(0, 1.8, 0.0)
	else:
		at = actor["head"]
		base = Vector3(0, 0.3, 0.0)
	_cyl(0.24, 0.24, 0.02, base, STRAW, 14, Vector3.ZERO, at)
	_cyl(0.11, 0.13, 0.11, base + Vector3(0, 0.06, 0), STRAW, 12, Vector3.ZERO, at)
	_cyl(0.135, 0.135, 0.025, base + Vector3(0, 0.025, 0), Color(0.45, 0.2, 0.15), 12, Vector3.ZERO, at)


## The laptop on the bedroom desk: asleep at night, the client meeting in the morning.
func _laptop_meeting(at: Vector3, morning: bool) -> void:
	var holder := _spawn("laptop", at)
	var glass := _mesh_named(holder, "Vidrio frontal") if holder != null else null
	var center := at + Vector3(0, 0.12, -0.092)
	var w := 0.34
	var h := 0.2
	var tilt := Vector3(-12, 0, 0)
	if glass != null:
		var box := _box_in_set(glass)
		var lean := atan2(box.size.z, maxf(box.size.y, 0.01))
		tilt = Vector3(-rad_to_deg(lean), 0, 0)
		center = box.get_center() + Vector3(0, sin(lean), cos(lean)) * 0.006
		w = box.size.x * 0.92
		h = Vector2(box.size.y, box.size.z).length() * 0.9
	else:
		_box(Vector3(0.34, 0.015, 0.24), at + Vector3(0, 0.008, 0.02), Color(0.85, 0.86, 0.9))
		_box(Vector3(0.34, 0.22, 0.012), at + Vector3(0, 0.12, -0.1), Color(0.85, 0.86, 0.9), Vector3(-12, 0, 0))
	var screen := _node(_into, center, tilt)
	_glow(Vector3(w, h, 0.003), Vector3.ZERO, Color(0.08, 0.06, 0.18), 1.2 if morning else 0.15, Vector3.ZERO, screen)
	if not morning:
		return
	_glow(Vector3(w, h * 0.12, 0.003), Vector3(0, h * 0.44, 0.001), Palette.CONTROL_TOWER_START, 1.4, Vector3.ZERO, screen)
	_text("Crews", Vector3(0, h * 0.44, 0.004), h * 0.08, Palette.TEXT, Vector3.ZERO, screen, false)
	_text("Reunión con cliente", Vector3(0, h * 0.2, 0.004), h * 0.1, Palette.TEXT, Vector3.ZERO, screen, false)
	_text("9:00", Vector3(0, h * 0.04, 0.004), h * 0.09, Palette.TEXT_MUTED, Vector3.ZERO, screen, false)
	_glow(Vector3(w * 0.7, h * 0.2, 0.003), Vector3(0, -h * 0.22, 0.001), Palette.BRAND_YELLOW, 1.2, Vector3.ZERO, screen)
	_text(minigame_name, Vector3(0, -h * 0.22, 0.005), h * 0.1, OUTLINE, Vector3.ZERO, screen, false)


func _drift_clouds(d: Dictionary, delta: float) -> void:
	if d.has("clouds") and not reduce_motion:
		for cloud: Node3D in d["clouds"]:
			cloud.position.x = fposmod(cloud.position.x + delta * 0.6 + 35.0, 70.0) - 35.0


# --- Shot staging and animation ------------------------------------------------

func _stage_tale_shot() -> void:
	var d: Dictionary = _data[_set_id]
	match _set_id:
		&"tale_workshop":
			var owner: Dictionary = d["owner"]
			var man: Dictionary = d["man"]
			owner["mode"] = [&"talk", &"crossed", &"point"][mini(_shot, 2)]
			man["mode"] = [&"listen", &"talk", &"nod"][mini(_shot, 2)]
		&"tale_yard":
			var man: Dictionary = d["man"]
			man["mode"] = [&"watch", &"saw_clumsy", &"saw"][mini(_shot, 2)]
			_apply_env(d["sunset_env"] if _shot == 2 else d["env"])
			(d["sun"] as DirectionalLight3D).light_color = Color(1.0, 0.6, 0.4) if _shot == 2 else Color(1.0, 0.88, 0.7)
		&"bedroom_morning":
			_set_actor_visible(d["hero_bed"], _shot == 0)
			_set_actor_visible(d["hero_desk"], _shot == 1)


func _animate_yard(d: Dictionary) -> void:
	var pile: Array = d["pile"]
	for i in pile.size():
		var shown := 2 if _shot < 2 else (pile.size() if reduce_motion else 2 + int(_t / 0.7))
		(pile[i] as Node3D).visible = i < shown


## Gestures of the tale on R3's skeleton; the intro's (type, ...) are inherited.
func _animate_extra_rig(a: Dictionary, t: float) -> void:
	match a["mode"]:
		&"listen":
			for side: String in ["L", "R"]:
				_limb(a, side, 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 6.0 + 5.0 * maxf(sin(t * 2.2), 0.0))
		&"nod":
			_limb(a, "R", 30.0 + 6.0 * sin(t * 1.4), -6.0, 50.0, 14.0)
			_limb(a, "L", 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 4.0 + 8.0 * maxf(sin(t * 3.0), 0.0))
			_turn(a, "chest", Vector3.RIGHT, -3.0)
		&"point":
			# The owner sends him to the yard with his arm.
			var k := smoothstep(0.2, 0.9, _t)
			_limb(a, "L", lerpf(6.0, 75.0, k), lerpf(-4.0, 40.0, k), lerpf(8.0, 4.0, k), 0.0)
			_limb(a, "R", 6.0, -4.0, 8.0, 4.0)
			_look(a, lerpf(0.0, 35.0, k), 0.0)
		&"walk_tale":
			_limb(a, "R", 4.0, -2.0, 10.0, 4.0)
			_look(a, -6.0 + 4.0 * sin(t * 0.6), -2.0)
		&"watch":
			# Saw down at his side, head turned to the worker on his right.
			_limb(a, "R", 10.0, -6.0, 20.0, 6.0)
			_look(a, -40.0 + 6.0 * sin(t * 0.8), 14.0)
		&"saw", &"saw_clumsy":
			var clumsy: bool = a["mode"] == &"saw_clumsy"
			var speed := 4.0 if clumsy else 6.0
			var stroke := sin(t * speed)
			var amount := 1.0
			if clumsy:
				# Uneven strokes that stop now and then: he is still learning the rhythm.
				amount = 0.5 + 0.5 * absf(sin(t * 0.9))
				if fposmod(t, 3.0) > 2.4:
					amount = 0.1
			_limb(a, "R", 38.0 + 16.0 * stroke * amount, -6.0, 58.0 - 22.0 * stroke * amount, 18.0)
			_limb(a, "L", 30.0, 8.0, 40.0, 30.0)
			_turn(a, "spine", Vector3.RIGHT, 14.0)
			_turn(a, "chest", Vector3.UP, 6.0 * stroke * amount)
			_look(a, (6.0 * sin(t * 0.7)) if clumsy else 0.0, 30.0)
		&"stretch":
			var k := smoothstep(0.2, 1.2, _t) * (1.0 - smoothstep(3.2, 4.2, _t))
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				_turn(a, "upper_arm." + side, Vector3.BACK, 150.0 * k * s)
				_turn(a, "forearm." + side, Vector3.BACK, 20.0 * k * s)
			_look(a, 0.0, -14.0 * k, 0.0)
		_:
			super._animate_extra_rig(a, t)
