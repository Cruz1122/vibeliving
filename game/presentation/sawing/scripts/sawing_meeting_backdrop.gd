extends "res://game/presentation/theme/scripts/native_stage.gd"
## Low-poly 3D meeting behind "El Aserrador" (GDD 1.1.0 p. 18-19: the meeting is 3D,
## seated, first person, with the people at the table). Warm breathing lights, glowing
## screens, fog, glow and a drifting camera, like the title room of the menus, but
## without particles: dust and sparks belong to the title screen only (team, 2/12).
##
## It is a module-private STAND-IN for the playground and the demos: in the game the
## 3D world is R3's and the characters and their reactions are R1's / #173. The
## minigame (sawing_minigame.tscn) never depends on it; it is drawn behind it.
##
## Models are INJECTED with set_model_library() (id -> PackedScene, R3's ids such as
## &"exec_m1" or &"office_chair"): this view never loads them by itself. In the game R1
## injects R3's models from game/world; the playground and the tests inject the copies
## in presentation/_models. Every missing id falls back to a figure built from Godot
## primitives, so the room also works with an empty library.
##
## Two rooms, picked with the meeting context: &"project_meeting" (boardroom: oval
## table, shareholders in office chairs, a monitor and a wall screen with a chart) and
## &"daily" (informal office: desks pushed together, employees with laptops, plants,
## lamps, whiteboard and mugs). The people are seated (R3's "Sentarse", held on its
## seated frames); the one speaking (the highlighted interlocutor chip) gestures and
## faces the player; play_reaction() shows #173's reactions on them.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CONTEXTS: Array[StringName] = [&"project_meeting", &"daily"]
## Ids #173 lists (sawing_reaction_stub.gd) plus a light nod for a hit.
## # PROVISIONAL (R3/R5: final ids)
const REACTIONS: Array[StringName] = [&"awkward_silence", &"looks", &"question", &"indifferent", &"nod"]

## R3 model ids this view knows (game/presentation/_models/README.md, «Reparto»).
## Seat i of a room is played by CAST[i % size]. # PROVISIONAL (R1: casting)
const PROJECT_CAST: Array[StringName] = [&"exec_f1", &"exec_m2", &"exec_m1", &"exec_f2"]
const DAILY_CAST: Array[StringName] = [&"employee_m2", &"employee_f1", &"employee_m1", &"employee_f2"]
const MODEL_IDS: Array[StringName] = [
	&"exec_m1", &"exec_m2", &"exec_f1", &"exec_f2",
	&"employee_m1", &"employee_m2", &"employee_f1", &"employee_f2",
	&"office_chair", &"oval_conference_table", &"computer_desk", &"coffee_table",
	&"laptop", &"monitor", &"small_plant", &"tall_plant", &"desk_lamp", &"floor_lamp",
	&"three_story_luxury_building", &"two_story_house", &"two_tier_tv_stand", &"pouf",
	&"monitor_without_stand", &"speedmin", &"potato_chips",
	&"sawyers_poster", &"robot_workflow_poster", &"restart_engineer_poster",
]
## R3's buildings around the rooms: [id, yaw, position]. The position drops the floor
## of the meeting to y = 0 and keeps the stairwell out of the camera.
## Boardroom: top floor of the office building, facing the balcony doors and the
## window of the facade.
## Daily: ground floor of the two-story house, the Startup's building in the GDD
## (user, 2/12): facing a plain side wall (posters), the glass facade on the right
## and the stairs behind the camera.
const BOARDROOM_SHELL: Array = [&"three_story_luxury_building", 180.0, Vector3(0.0, -6.58, -1.5)]
const DAILY_SHELL: Array = [&"two_story_house", 90.0, Vector3(0.0, -0.12, -0.79)]
## R3's pouf is modelled at x5 (2.3 m wide in the .blend): 0.2 gives a 47 cm pouf.
const POUF_SCALE := 0.2
## Laptops and monitors are modelled at x10 (_models/README.md).
const X10_SCALE := 0.1
## R3's rig: "Sentarse" is 1-18 transition, 18-36 seated (30 fps). The figures hold a
## seated frame and the gestures go on top with Skeleton3D.set_bone_pose_rotation().
const SIT_ANIMATION := &"Sentarse"
const SIT_HOLD_SECONDS := 0.9
## Measured on office_chair.glb: top of the cushion, and how far the thigh bone sits
## above it (half a thigh).
const CHAIR_SEAT_TOP := 0.525
const THIGH_HALF := 0.07
## Where the pelvis lands in seat space (the seat faces -Z): 2 cm behind the origin,
## a hand in front of the backrest.
const PELVIS_SEAT_Z := 0.02
## Arm angle of the idle pose (radians, + raised forward); gestures add to it.
const ARM_REST := 0.42
## The seated frame leaves the hands on the lap, at the height of the table edge:
## the forearms lift this much (radians) so the hands rest on the table top.
const FOREARM_LIFT := 0.32
## Listeners look at the speaker blended this much toward the camera (0 = straight
## at the speaker), so the faces stay in three-quarters. # PROVISIONAL (R5)
const LISTEN_TO_CAMERA := 0.5

## Colors sampled from R3's models (table, chair, laptop, plants, lamps) so the room
## matches them. Clothes come with the models: suits and blouses in dark and cool
## tones for the shareholders, plain saturated shirts for the employees.
const OAK := Color("c7aa85")
const OAK_DARK := Color("8a6a4c")
const GRAPHITE := Color("485259")
const UPHOLSTERY := Color("768e97")
const PORCELAIN := Color("ebeced")
const IVORY := Color("e5e2d6")
const TERRACOTTA := Color("ba7c5b")
const SAND := Color("d4c5ad")
const LEAF_DEEP := Color("3c794d")
const LEAF := Color("5f9961")
const LEAF_LIGHT := Color("89af6c")
const EMP_BLUE := Color("367aa1")
const EMP_BRICK := Color("944b43")
const EMP_PLUM := Color("794c89")
const EMP_OLIVE := Color("4a5838")

const SKINS: Array[Color] = [Color(0.96, 0.78, 0.62), Color(0.62, 0.42, 0.3), Color(0.88, 0.64, 0.48), Color(0.45, 0.3, 0.22), Color(0.98, 0.84, 0.72)]
const HAIRS: Array[Color] = [Color(0.72, 0.72, 0.78), Color(0.16, 0.11, 0.1), Color(0.95, 0.78, 0.38), Color(0.42, 0.24, 0.14), Color(0.86, 0.36, 0.2)]
## Primitive fallbacks dressed like R3's cast: suits, blouse; employee shirts.
const SUITS: Array[Color] = [Color("20232b"), Color("555c63"), Color("354451"), Color("242a32"), Color("2c3440")]
const TIES: Array[Color] = [Palette.BRAND_YELLOW, Color(0.94, 0.23, 0.3), Color("8f96c1"), Palette.DOPAMINE, Color("c5d4db")]
const HOODIES: Array[Color] = [EMP_BLUE, EMP_BRICK, EMP_PLUM, EMP_OLIVE, Color("a28b63")]
const PANTS := Color(0.16, 0.15, 0.24)
const INK := Color(0.08, 0.06, 0.12)
## Warm bulb of R3's lamps (ffe5b5), a little deeper for the glow.
const LAMP := Color(1.0, 0.86, 0.64)
const SCREEN_A := Color(0.545, 0.36, 1.0)
const SCREEN_B := Color(0.133, 0.827, 0.933)

## Meeting room: &"project_meeting" or &"daily". Anything else falls back to the boardroom.
@export var context: StringName = &"project_meeting":
	set(value):
		var clean: StringName = value if CONTEXTS.has(value) else &"project_meeting"
		if clean != value:
			push_warning("sawing_meeting_backdrop: unknown context %s, using project_meeting" % value)
		if clean == context and _room != null:
			return
		context = clean
		if is_node_ready():
			_rebuild()
## Turns off every movement: camera drift, breathing, gestures, nods, flicker.
## Reactions still show as still poses reached slowly.
@export var reduce_motion: bool = false
## Seconds of one full camera drift cycle. # PROVISIONAL (R5: meeting animation)
@export var drift_period: float = 22.0
## Seconds a reaction holds before the room goes back to idle (the minigame's pause
## is 2 s). # PROVISIONAL (R5: meeting animation)
@export var reaction_seconds: float = 2.0
## Fill the seats nobody speaks from with silent extras.
@export var fill_empty_seats: bool = true

var _room: Node3D
var _camera: Camera3D
var _cam_base := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _figures: Array[Figure] = []
var _names := PackedStringArray()
var _active: String = ""
var _last_speaker: int = -1
var _reaction: StringName = &""
var _reaction_left: float = 0.0
var _t: float = 0.0
var _lights: Array[Dictionary] = []          # {light, energy, phase}
var _glows: Array[Dictionary] = []           # {mat, a, b, phase, speed}
var _blinkers: Array[StandardMaterial3D] = []
var _bars: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _models: Dictionary = {}                 # StringName -> PackedScene
var _tables: Array[Node3D] = []
var _shell: Node3D                           # R3's building around the room, or null
static var _facets: Dictionary = {}


## One seated person: node handles, the smoothed pose and what was applied.
class Figure:
	var name: String = ""
	var model_id: StringName = &""
	var root: Node3D
	# Primitive figure.
	var body: Node3D
	var head: Node3D
	var mouth: Node3D
	var arm_l: Node3D
	var arm_r: Node3D
	var elbow_l: Node3D
	var elbow_r: Node3D
	# R3 model.
	var model: Node3D
	var skeleton: Skeleton3D
	var anim: AnimationPlayer
	var bones: Dictionary = {}      # bone name -> index
	var base: Dictionary = {}       # index -> Quaternion (seated frame, local)
	var parent_rot: Dictionary = {} # index -> Quaternion (parent, model space)
	# Smoothed targets.
	var phase: float = 0.0
	var head_yaw: float = 0.0
	var head_pitch: float = 0.0
	var lean: float = 0.0
	var arm_l_x: float = 0.0
	var arm_r_x: float = 0.0
	var energy: float = 1.0
	var talk: float = 0.0
	var nod: float = 0.0
	# Pose applied this frame (get_figure_pose).
	var pose: Dictionary = {}


func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild()


func _process(delta: float) -> void:
	advance(delta)


# --- Public API (playground / demos; R1 drives the real characters, #173) --------

## Injects R3's models: [param models] maps a model id (MODEL_IDS, e.g. &"exec_m1",
## &"office_chair", &"laptop") to its PackedScene. Ids that are missing, or values that
## are not a PackedScene, use the primitive figure. Rebuilds the room.
func set_model_library(models: Dictionary) -> void:
	_models.clear()
	for key in models:
		var value: Variant = models[key]
		if not value is PackedScene:
			push_warning("sawing_meeting_backdrop: model %s is not a PackedScene, using primitives" % key)
			continue
		_models[StringName(key)] = value
	if is_node_ready():
		_rebuild()


## Ids of the injected models.
func get_model_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for key in _models:
		out.append(key)
	return out


## Picks the room: &"project_meeting" (boardroom) or &"daily" (informal office).
func set_context(value: StringName) -> void:
	context = value


func get_context() -> StringName:
	return context


## Who sits at the table, in order (the minigame's get_interlocutors() without the
## player, who is the camera). They take the most visible seats; extras fill the rest.
func set_interlocutors(names: PackedStringArray) -> void:
	_names = names.duplicate()
	_last_speaker = -1
	if is_node_ready():
		_build_figures()
		advance(0.0)


## Who is talking now (the minigame's get_active_speaker()). That figure gestures and
## faces the player. "" means nobody; a name that is not at the table (the player)
## makes everyone look at the camera.
func set_active_speaker(speaker: String) -> void:
	_active = speaker
	var index: int = find_figure(speaker) if speaker != "" else -1
	if index >= 0:
		_last_speaker = index


## Plays a reaction of #173 on the figures for reaction_seconds: &"awkward_silence"
## (everyone freezes), &"looks" (they look at each other), &"question" (the last
## speaker leans forward), &"indifferent" (they carry on) or &"nod" (they nod, after a
## hit). Unknown ids are ignored.
func play_reaction(reaction_id: StringName) -> void:
	if not REACTIONS.has(reaction_id):
		return
	_reaction = reaction_id
	_reaction_left = reaction_seconds


## Reaction on screen, &"" when none.
func get_reaction() -> StringName:
	return _reaction


## Name of the figure gesturing, "" when nobody (or the player) speaks.
func get_speaking_figure() -> String:
	var index: int = _speaking_index()
	return _figures[index].name if index >= 0 else ""


func get_figure_count() -> int:
	return _figures.size()


## Name of every seated figure in seat order; "" for the silent extras.
func get_figure_names() -> PackedStringArray:
	var out := PackedStringArray()
	for figure in _figures:
		out.append(figure.name)
	return out


func find_figure(speaker: String) -> int:
	if speaker == "":
		return -1
	for i in _figures.size():
		if _figures[i].name == speaker:
			return i
	return -1


## Current pose of figure [param index], in radians: head_yaw (+ left), head_pitch
## (+ down), lean (+ forward), arm_l / arm_r (+ raised forward) and breath. The same
## numbers drive the primitive pivots or the bones of R3's skeleton.
func get_figure_pose(index: int) -> Dictionary:
	return _figures[index].pose.duplicate()


## Model id that plays figure [param index], &"" for a primitive figure.
func get_figure_model_id(index: int) -> StringName:
	return _figures[index].model_id


## Skeleton of figure [param index] (R3's Rig_Humano), null for a primitive figure.
func get_figure_skeleton(index: int) -> Skeleton3D:
	return _figures[index].skeleton


## Seat node of figure [param index] (its chair and its person).
func get_figure_root(index: int) -> Node3D:
	return _figures[index].root


## Room-space box of the table tops (empty when the table is made of primitives).
func get_table_box() -> AABB:
	var out := AABB()
	var first: bool = true
	for table in _tables:
		for node in table.find_children("Tablero*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = node
			var box: AABB = _room.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			out = box if first else out.merge(box)
			first = false
	return out


func get_camera() -> Camera3D:
	return _camera


func get_room() -> Node3D:
	return _room


## Moves the animation forward by [param seconds]. _process calls it; tests drive it.
func advance(seconds: float) -> void:
	if _room == null:
		return
	_t += seconds
	if _reaction != &"":
		_reaction_left -= seconds
		if _reaction_left <= 0.0:
			_reaction = &""
	_place_camera()
	_animate_room()
	var rate: float = 2.0 if reduce_motion else 6.0
	var k: float = 1.0 - exp(-rate * seconds)
	for i in _figures.size():
		_pose_figure(i, k)


# --- Animation ------------------------------------------------------------------

func _speaking_index() -> int:
	return find_figure(_active)


func _place_camera() -> void:
	if reduce_motion:
		_camera.position = _cam_base
		_camera.look_at(_cam_target, Vector3.UP)
		return
	var phase: float = _t / maxf(drift_period, 1.0) * TAU
	_camera.position = _cam_base + Vector3(sin(phase) * 0.06, sin(phase * 2.0) * 0.018, cos(phase) * 0.03)
	_camera.look_at(_cam_target + Vector3(sin(phase * 0.5) * 0.22, sin(phase * 1.5) * 0.05, 0.0), Vector3.UP)


func _animate_room() -> void:
	if reduce_motion:
		return
	for item in _lights:
		var light: OmniLight3D = item["light"]
		light.light_energy = item["energy"] * (1.0 + 0.07 * sin(_t * 1.3 + item["phase"]))
	for item in _glows:
		var mat: StandardMaterial3D = item["mat"]
		var k: float = 0.5 + 0.5 * sin(_t * item["speed"] + item["phase"])
		mat.emission = (item["a"] as Color).lerp(item["b"], k)
	if _rng.randf() < 0.03 and not _blinkers.is_empty():
		var m: StandardMaterial3D = _blinkers[_rng.randi() % _blinkers.size()]
		m.emission_energy_multiplier = 0.0 if m.emission_energy_multiplier > 0.5 else 2.0
	for i in _bars.size():
		_bars[i].scale.y = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 0.9 - (i % 5) * 0.7))
	for i in _hands.size():
		_hands[i].rotation.z = -_t * (TAU / 60.0) * (1.0 if i == 0 else 12.0)


func _pose_figure(i: int, k: float) -> void:
	var f: Figure = _figures[i]
	var speaking: int = _speaking_index()
	var cam: Vector3 = _camera.position
	var look: Vector3
	var t_pitch: float = 0.0
	var t_lean: float = 0.0
	var t_arm_l: float = ARM_REST
	var t_arm_r: float = ARM_REST
	var t_energy: float = 1.0
	var t_talk: float = 0.0
	var t_nod: float = 0.0
	if i == speaking:
		look = cam
		t_lean = 0.06
		t_talk = 1.0
	elif speaking >= 0:
		# Toward the speaker, but partly toward the player so the faces stay in view.
		look = _head_point(speaking).lerp(cam, LISTEN_TO_CAMERA)
	elif _active != "":
		look = cam   # the player speaks
	else:
		look = _table_point(f)
	match _reaction:
		&"awkward_silence":
			t_energy = 0.0
			t_talk = 0.0
			look = cam
		&"looks":
			t_talk = 0.0
			look = _head_point(_neighbour(i))
		&"question":
			t_talk = 0.0
			if i == _questioner():
				look = cam
				t_lean = 0.42
				t_pitch = -0.06
				t_arm_r = 1.05
			else:
				look = _head_point(_questioner())
		&"indifferent":
			t_talk = 0.0
			look = _table_point(f)
			t_pitch = 0.18
		&"nod":
			t_talk = 0.0
			look = cam
			t_nod = 1.0
	f.head_yaw = lerpf(f.head_yaw, _yaw_to(f, look), k)
	f.head_pitch = lerpf(f.head_pitch, t_pitch, k)
	f.lean = lerpf(f.lean, t_lean, k)
	f.arm_l_x = lerpf(f.arm_l_x, t_arm_l, k)
	f.arm_r_x = lerpf(f.arm_r_x, t_arm_r, k)
	f.energy = lerpf(f.energy, t_energy, k)
	f.talk = lerpf(f.talk, t_talk, k)
	f.nod = lerpf(f.nod, t_nod, k)

	var osc: float = 0.0 if reduce_motion else 1.0
	var e: float = f.energy * osc
	var t: float = _t + f.phase
	var gesture: float = (0.5 + 0.5 * sin(t * 3.4)) * f.talk * osc
	var gesture_l: float = (0.5 + 0.5 * sin(t * 2.6 + 1.3)) * f.talk * osc
	var bob: float = sin(t * 6.0) * 0.05 * f.talk * osc
	var nod_pitch: float = (sin(_t * 7.0) * 0.2 + 0.08) * f.nod * osc + (0.16 * f.nod if reduce_motion else 0.0)
	var pose: Dictionary = {
		"head_yaw": f.head_yaw + sin(t * 0.45) * 0.1 * e * (1.0 - f.talk) + sin(t * 2.3) * 0.08 * f.talk * osc,
		"head_pitch": f.head_pitch + nod_pitch + bob,
		"head_roll": sin(t * 0.8) * 0.04 * e,
		"lean": f.lean + sin(t * 1.7) * 0.01 * e,
		"breath": sin(t * 1.7) * 0.014 * e,
		"arm_l": f.arm_l_x + gesture_l * 0.45,
		"arm_r": f.arm_r_x + gesture * 0.95,
		"swing_l": 0.08 + sin(t * 1.9) * 0.12 * f.talk * osc,
		"swing_r": -0.08 - sin(t * 2.1) * 0.25 * f.talk * osc,
		"elbow_l": 0.3 + gesture_l * 0.4,
		"elbow_r": 0.3 + gesture * 0.7,
		"mouth": 3.0 * (0.5 + 0.5 * sin(t * 13.0)) * f.talk * osc,
	}
	f.pose = {
		"head_yaw": pose["head_yaw"],
		"head_pitch": pose["head_pitch"],
		"lean": pose["lean"],
		"arm_l": pose["arm_l"],
		"arm_r": pose["arm_r"],
		"breath": pose["breath"],
	}
	if f.skeleton != null:
		_apply_skeleton(f, pose)
	else:
		_apply_primitive(f, pose)


func _apply_primitive(f: Figure, pose: Dictionary) -> void:
	f.body.rotation.x = -pose["lean"]
	f.body.scale.y = 1.0 + pose["breath"]
	f.head.rotation.y = pose["head_yaw"]
	f.head.rotation.x = -pose["head_pitch"]
	f.head.rotation.z = pose["head_roll"]
	f.mouth.scale.y = 1.0 + pose["mouth"]
	f.arm_r.rotation.x = pose["arm_r"]
	f.arm_r.rotation.z = pose["swing_r"]
	f.elbow_r.rotation.x = pose["elbow_r"]
	f.arm_l.rotation.x = pose["arm_l"]
	f.arm_l.rotation.z = pose["swing_l"]
	f.elbow_l.rotation.x = pose["elbow_l"]


## Puts the pose on R3's skeleton, on top of the seated frame the AnimationPlayer
## left: every bone gets base * offset, so nothing accumulates. In model space
## (the model faces +Z) +X pitches forward and down, and -X raises an arm forward.
func _apply_skeleton(f: Figure, pose: Dictionary) -> void:
	var lean: float = pose["lean"]
	var breath: float = pose["breath"]
	var yaw: float = pose["head_yaw"]
	var pitch: float = pose["head_pitch"]
	_bone(f, &"spine", Quaternion(Vector3.RIGHT, lean * 0.5))
	_bone(f, &"chest", Quaternion(Vector3.RIGHT, lean * 0.5 - breath * 1.5))
	_bone(f, &"neck", Quaternion(Vector3.UP, yaw * 0.4) * Quaternion(Vector3.RIGHT, pitch * 0.3))
	_bone(f, &"head", Quaternion(Vector3.UP, yaw * 0.6) * Quaternion(Vector3.RIGHT, pitch * 0.7) * Quaternion(Vector3.BACK, pose["head_roll"]))
	# Arms: the seated frame is the rest; raising lifts the upper arm and bends the
	# forearm up, and the swing opens the arm to its side (L is +X, R is -X).
	for side in ["l", "r"]:
		var raise: float = float(pose["arm_" + side]) - ARM_REST
		var bend: float = float(pose["elbow_" + side]) - 0.3
		var swing: float = absf(float(pose["swing_" + side])) - 0.08
		var out_sign: float = 1.0 if side == "l" else -1.0
		var suffix: String = ".L" if side == "l" else ".R"
		# Leaning forward brings the hands back up so they do not sink into the table.
		var counter: float = lean * 0.9
		_bone(f, StringName("upper_arm" + suffix), Quaternion(Vector3.BACK, out_sign * swing * 0.8) * Quaternion(Vector3.RIGHT, -(raise * 0.7 + counter)))
		_bone(f, StringName("forearm" + suffix), Quaternion(Vector3.RIGHT, -(FOREARM_LIFT + lean * 0.5 + bend * 0.9 + raise * 0.5)))


## Sets bone [param bone] to its seated frame rotated by [param offset] (model space).
func _bone(f: Figure, bone: StringName, offset: Quaternion) -> void:
	if not f.bones.has(bone):
		return
	var index: int = f.bones[bone]
	var parent: Quaternion = f.parent_rot[index]
	f.skeleton.set_bone_pose_rotation(index, (parent.inverse() * offset * parent * f.base[index]).normalized())


## Head yaw that points figure [param f] at [param point] (room space), clamped.
func _yaw_to(f: Figure, point: Vector3) -> float:
	var local: Vector3 = f.root.transform.affine_inverse() * point
	return clampf(atan2(-local.x, -local.z), -1.25, 1.25)


func _head_point(index: int) -> Vector3:
	return _figures[index].root.transform * Vector3(0, 1.32, 0)


## A point on the table in front of the figure (papers, laptop).
func _table_point(f: Figure) -> Vector3:
	return f.root.transform * Vector3(0, 0.8, -0.8)


## The closest other figure: the one to exchange a look with.
func _neighbour(i: int) -> int:
	var best: int = i
	var best_dist: float = INF
	for j in _figures.size():
		var dist: float = _figures[j].root.position.distance_to(_figures[i].root.position)
		if j != i and dist < best_dist:
			best = j
			best_dist = dist
	return best


func _questioner() -> int:
	return _last_speaker if _last_speaker >= 0 else 0


# --- Building -----------------------------------------------------------------

## True when the room is laid out around R3's table (it decides the seats).
func _modelled() -> bool:
	return _models.has(&"computer_desk" if context == &"daily" else &"oval_conference_table")


func _rebuild() -> void:
	var viewport: SubViewport = $Viewport
	if _room != null:
		viewport.remove_child(_room)
		_room.free()
	_lights.clear()
	_glows.clear()
	_blinkers.clear()
	_bars.clear()
	_hands.clear()
	_figures.clear()
	_tables.clear()
	_shell = null
	_rng.seed = 11
	_room = Node3D.new()
	_room.name = "Room"
	viewport.add_child(_room)
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = 52.0
	_room.add_child(_camera)
	if context == &"daily":
		_build_daily()
	else:
		_build_boardroom()
	_camera.current = true
	_build_figures()
	advance(0.0)


func _environment(bg: Color, ambient: Color, ambient_energy: float, fog: Color, fog_density: float) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = fog
	env.fog_density = fog_density
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_room.add_child(world_env)


## Instances model [param id] under [param parent] (null when it was not injected).
## [param yaw_deg] turns it; [param model_scale] is X10_SCALE for laptops and monitors.
func _place(parent: Node, id: StringName, pos: Vector3, yaw_deg: float = 0.0, model_scale: float = 1.0) -> Node3D:
	if not _models.has(id):
		return null
	var node: Node3D = (_models[id] as PackedScene).instantiate()
	node.name = String(id).to_pascal_case()
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	node.scale = Vector3.ONE * model_scale
	node.set_meta(&"r3_model", id)
	parent.add_child(node)
	return node


## R3's building as the room's walls, floor, ceiling, windows and ceiling bulbs
## ([param shell]: BOARDROOM_SHELL or DAILY_SHELL). Each bulb of the floor the meeting
## is on gets a warm light. Null when the building was not injected.
func _place_shell(shell: Array) -> Node3D:
	_shell = _place(_room, shell[0], shell[2], shell[1])
	if _shell == null:
		return null
	_shell.name = "Building"
	for bulb in _shell.find_children("Bombillo de techo*", "MeshInstance3D", true, false):
		var at: Vector3 = _room_transform(bulb as Node3D) * (bulb as MeshInstance3D).get_aabb().get_center()
		if at.y > 1.5 and at.y < 3.4:
			_light(at + Vector3(0, -0.3, 0), LAMP, 1.1, 5.0)
	return _shell


## Transform of [param node] in room space (also before the room enters the tree).
func _room_transform(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != _room:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## R3's poster (0.6 x 0.9 m) hung on a wall: [param pos] is its bottom center and
## [param yaw_deg] turns its face toward the room.
func _poster(id: StringName, pos: Vector3, yaw_deg: float) -> Node3D:
	return _place(_room, id, pos, yaw_deg)


## A drink on a table: R3's Speedmin can (x10, scaled down), or a primitive mug.
func _drink(parent: Node, pos: Vector3, color: Color, node_name: String) -> void:
	var can: Node3D = _place(parent, &"speedmin", pos, 25.0, X10_SCALE)
	if can != null:
		can.name = node_name
		return
	var mug := Node3D.new()
	mug.name = node_name
	mug.position = pos + Vector3(0, 0.055, 0)
	parent.add_child(mug)
	_mug_body(mug, color)


## Bars of a chart drawn on the glass of a modelled screen (what the screen shows; the
## screen itself is R3's). The bars grow with the room animation (_bars).
func _screen_chart(screen: Node3D, chart_name: String) -> void:
	var glass := screen.find_child("Pantalla de vidrio", true, false) as MeshInstance3D
	if glass == null:
		return
	var box: AABB = glass.get_aabb()
	var to_room: Transform3D = _room_transform(glass)
	var center: Vector3 = to_room * (box.get_center() + Vector3(0, 0, box.size.z * 0.5))
	var width: float = (to_room.basis * Vector3(box.size.x, 0, 0)).length()
	var height: float = (to_room.basis * Vector3(0, box.size.y, 0)).length()
	var chart := Node3D.new()
	chart.name = chart_name
	chart.position = center + Basis(Vector3.UP, screen.rotation.y) * Vector3(0, 0, 0.002)
	chart.rotation.y = screen.rotation.y
	_room.add_child(chart)
	var colors: Array[Color] = [Palette.DOPAMINE, Color(0.98, 0.58, 0.18), Palette.BRAND_YELLOW, Palette.BUTTON, SCREEN_B]
	for i in colors.size():
		var pivot := Node3D.new()
		pivot.position = Vector3((-0.32 + i * 0.16) * width, -0.4 * height, 0.0)
		chart.add_child(pivot)
		var bar_h: float = (0.18 + i * 0.125) * height
		var bar := _box(pivot, Vector3(0.1 * width, bar_h, 0.002), Vector3(0, bar_h * 0.5, 0), Color.BLACK)
		bar.set_meta(&"screen_content", true)
		_glow(bar, colors[i], 1.6)
		_bars.append(pivot)


## Elegant boardroom at dusk in the colors of R3's furniture: blue-grey walls like the
## chair upholstery, oak panels like the table, graphite trim, the chart screen, tall
## windows with the city and warm pendant lamps.
func _build_boardroom() -> void:
	_environment(Color(0.07, 0.08, 0.1), Color(0.72, 0.7, 0.78), 0.55, Color(0.34, 0.33, 0.4), 0.022)
	if _place_shell(BOARDROOM_SHELL) != null:
		_furnish_boardroom()
	else:
		_build_primitive_boardroom()
	if _modelled():
		_build_oval_table()
	else:
		_build_primitive_board_table()
	var fill := _light(Vector3(0, 1.8, -0.4), LAMP, 0.7, 5.0)
	fill.omni_attenuation = 1.6


## The boardroom inside R3's building, furnished only with R3's models (Diego, 2/12):
## the TV stand with the chart on its screen, a lamp and plants.
func _furnish_boardroom() -> void:
	var stand: Node3D = _place(_room, &"two_tier_tv_stand", Vector3(2.0, 0, -5.45), -10.0)
	var top: float = 0.58
	if stand != null:
		var screen: Node3D = _place(_room, &"monitor_without_stand", Vector3(2.05, top, -5.5), -10.0, X10_SCALE)
		if screen != null:
			screen.name = "WallMonitor"
			_screen_glow(screen, "Pantalla de vidrio", Color(0.08, 0.1, 0.32), Color(0.14, 0.1, 0.38), 1.0)
			_screen_chart(screen, "WallChart")
		_place(_room, &"desk_lamp", Vector3(1.4, top, -5.4), 30.0)
	_place(_room, &"tall_plant", Vector3(3.3, 0, -5.4))
	_place(_room, &"tall_plant", Vector3(-3.3, 0, -5.4))
	_place(_room, &"small_plant", Vector3(2.7, top, -5.45))


## The boardroom of primitives, when R3's building is not injected.
func _build_primitive_boardroom() -> void:
	var wall := UPHOLSTERY.darkened(0.5)
	var wood := OAK.darkened(0.32)
	var wood_dark := GRAPHITE.darkened(0.25)
	# Room shell.
	_box(_room, Vector3(10, 0.2, 11), Vector3(0, -0.1, -3), Color(0.2, 0.23, 0.28))
	_box(_room, Vector3(10, 0.2, 11), Vector3(0, 3.5, -3), Color(0.17, 0.19, 0.24))
	_box(_room, Vector3(10, 3.6, 0.2), Vector3(0, 1.7, -7.6), wall)
	_box(_room, Vector3(0.2, 3.6, 11), Vector3(4.6, 1.7, -3), wall.darkened(0.12))
	_box(_room, Vector3(0.2, 3.6, 11), Vector3(-4.6, 1.7, -3), wall.darkened(0.12))
	# Carpet in the chair's blue-grey with a graphite border, ceiling coffers.
	_box(_room, Vector3(3.8, 0.02, 8.0), Vector3(0, 0.01, -3.0), GRAPHITE)
	_box(_room, Vector3(3.4, 0.025, 7.6), Vector3(0, 0.012, -3.0), UPHOLSTERY.darkened(0.2))
	for z in [-1.5, -3.5, -5.5]:
		_box(_room, Vector3(3.2, 0.06, 1.4), Vector3(0, 3.38, z), Color(0.21, 0.24, 0.3))
	# Back wall: oak panels and the chart screen.
	_box(_room, Vector3(6.4, 3.0, 0.1), Vector3(0, 1.5, -7.48), wood)
	for x in [-2.8, -1.6, 1.6, 2.8]:
		_box(_room, Vector3(0.08, 3.0, 0.06), Vector3(x, 1.5, -7.42), wood_dark)
	_box(_room, Vector3(6.4, 0.18, 0.12), Vector3(0, 0.09, -7.4), wood_dark)
	_build_chart_screen(Vector3(0, 2.05, -7.38))
	# Left wall: tall windows with the city at dusk.
	for z in [-1.4, -3.6, -5.8]:
		_build_city_window(Vector3(-4.48, 1.75, z))
	# Right wall: abstract art, a credenza with a trophy and a lamp.
	_build_art(Vector3(4.48, 1.95, -2.6), [Palette.BRAND_YELLOW, TERRACOTTA, SCREEN_B])
	_build_art(Vector3(4.48, 1.95, -5.0), [UPHOLSTERY, Color("8f96c1"), Palette.BRAND_YELLOW])
	_box(_room, Vector3(0.6, 0.8, 2.4), Vector3(4.2, 0.4, -3.8), wood_dark)
	_box(_room, Vector3(0.66, 0.05, 2.46), Vector3(4.2, 0.82, -3.8), OAK.darkened(0.15))
	_cyl(_room, 0.07, 0.11, 0.12, Vector3(4.2, 0.9, -3.2), Palette.BRAND_YELLOW, 6)
	_cyl(_room, 0.03, 0.03, 0.18, Vector3(4.2, 1.05, -3.2), Palette.BRAND_YELLOW, 6)
	_ball(_room, 0.11, Vector3(4.2, 1.22, -3.2), Palette.BRAND_YELLOW, Vector3(1.2, 0.8, 1.2), 6, 3)
	if _place(_room, &"desk_lamp", Vector3(4.15, 0.845, -4.6), -90.0) == null:
		_box(_room, Vector3(0.3, 0.22, 0.3), Vector3(4.2, 0.95, -4.5), INK)
	_tall_plant(Vector3(3.9, 0, -6.9), SAND, 1.2)
	_tall_plant(Vector3(-3.9, 0, -7.0), TERRACOTTA, 1.4)


## The player sits at the near end of R3's oval table, the shareholders around it.
func _build_oval_table() -> void:
	_cam_base = Vector3(0, 1.22, -0.55)
	_cam_target = Vector3(0, 0.92, -4.6)
	var table: Node3D = _place(_room, &"oval_conference_table", Vector3(0, 0, -3.0), 90.0)
	table.name = "BoardTable"
	_tables.append(table)
	var top: float = 0.75
	# A monitor with the chart, turned to the shareholders and the player.
	var monitor: Node3D = _place(_room, &"monitor", Vector3(0.32, top, -4.05), -15.0, X10_SCALE)
	if monitor != null:
		monitor.name = "TableMonitor"
		_screen_glow(monitor, "Pantalla de vidrio", Color(0.08, 0.1, 0.32), Color(0.14, 0.1, 0.38), 1.0)
		_screen_chart(monitor, "MonitorChart")
	# A small plant in the middle and drinks.
	if _place(_room, &"small_plant", Vector3(0, top, -3.25)) == null:
		_plant(Vector3(0, top, -3.25), IVORY, 0.45)
	if _models.has(&"speedmin"):
		_drink(_room, Vector3(-0.22, top, -3.95), IVORY, "Drink0")
		_drink(_room, Vector3(0.3, top, -3.55), IVORY, "Drink1")
	else:
		_cyl(_room, 0.05, 0.065, 0.2, Vector3(-0.2, top + 0.1, -3.9), Color(0.7, 0.88, 1.0), 8)
	if _shell == null:
		for z in [-3.9, -2.4]:
			_pendant(Vector3(0, 2.85 if z < -3.0 else 3.3, z), 3.5, 1.3)


func _build_primitive_board_table() -> void:
	_cam_base = Vector3(0, 1.24, 0.45)
	_cam_target = Vector3(0, 1.02, -6.0)
	var wood_dark := GRAPHITE.darkened(0.25)
	# Long table on two pedestals, with a lighter inlay.
	var table := _box(_room, Vector3(1.9, 0.09, 5.6), Vector3(0, 0.76, -3.25), OAK)
	table.name = "BoardTable"
	var gloss := StandardMaterial3D.new()
	gloss.albedo_color = OAK.darkened(0.1)
	gloss.roughness = 0.3
	table.material_override = gloss
	_box(_room, Vector3(0.36, 0.01, 5.3), Vector3(0, 0.81, -3.25), OAK.lightened(0.2))
	for z in [-1.6, -4.9]:
		_box(_room, Vector3(0.5, 0.72, 0.7), Vector3(0, 0.36, z), wood_dark)
	# Things on the table: pitchers, glasses, papers and a centerpiece.
	for z in [-2.0, -4.4]:
		_cyl(_room, 0.07, 0.09, 0.26, Vector3(0, 0.94, z), Color(0.7, 0.88, 1.0), 8)
	_plant(Vector3(0, 0.81, -3.2), IVORY, 0.45)
	# Pendant lamps over the table (warm, breathing).
	if _shell == null:
		for z in [-1.7, -3.3, -4.9]:
			_pendant(Vector3(0, 2.6, z), 3.5, 1.5)


func _build_chart_screen(center: Vector3) -> void:
	var screen := Node3D.new()
	screen.name = "ChartScreen"
	screen.position = center
	_room.add_child(screen)
	_box(screen, Vector3(2.9, 1.7, 0.08), Vector3.ZERO, Color("363a40"))
	var panel := _box(screen, Vector3(2.72, 1.52, 0.02), Vector3(0, 0, 0.05), Color.BLACK)
	_glow(panel, Color(0.08, 0.1, 0.32), 1.0)
	# Axes.
	_glow(_box(screen, Vector3(0.025, 1.1, 0.01), Vector3(-1.1, -0.05, 0.065), Color.BLACK), Color(0.85, 0.85, 1.0), 1.2)
	_glow(_box(screen, Vector3(2.3, 0.025, 0.01), Vector3(0.03, -0.59, 0.065), Color.BLACK), Color(0.85, 0.85, 1.0), 1.2)
	# Bars grow from the axis (animated).
	var colors: Array[Color] = [Palette.DOPAMINE, Color(0.98, 0.58, 0.18), Palette.BRAND_YELLOW, Palette.BUTTON, SCREEN_B]
	for i in colors.size():
		var pivot := Node3D.new()
		pivot.position = Vector3(-0.8 + i * 0.42, -0.57, 0.065)
		screen.add_child(pivot)
		var height: float = 0.25 + i * 0.17
		_glow(_box(pivot, Vector3(0.24, height, 0.01), Vector3(0, height * 0.5, 0), Color.BLACK), colors[i], 1.5)
		_bars.append(pivot)
	# Trend arrow going up to the right.
	var points: Array[Vector2] = [Vector2(-0.95, -0.3), Vector2(-0.45, -0.15), Vector2(0.0, -0.25), Vector2(0.5, 0.15), Vector2(0.95, 0.45)]
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var mid: Vector2 = (a + b) * 0.5
		var seg := _box(screen, Vector3((b - a).length(), 0.04, 0.01), Vector3(mid.x, mid.y, 0.075), Color.BLACK, Vector3(0, 0, rad_to_deg((b - a).angle())))
		_glow(seg, Color.WHITE, 1.8)
	_glow(_box(screen, Vector3(0.12, 0.12, 0.01), Vector3(0.97, 0.47, 0.075), Color.BLACK, Vector3(0, 0, 45)), Color.WHITE, 1.8)
	var light := _light(center + Vector3(0, -0.2, 0.9), Color(0.45, 0.5, 1.0), 1.1, 4.0)
	light.name = "ScreenLight"
	_glows.append({"mat": (panel.material_override as StandardMaterial3D), "a": Color(0.08, 0.1, 0.32), "b": Color(0.14, 0.1, 0.38), "phase": 0.0, "speed": 0.8})


func _build_city_window(center: Vector3) -> void:
	_box(_room, Vector3(0.12, 2.5, 1.9), center, GRAPHITE.darkened(0.4))
	var sky := _box(_room, Vector3(0.02, 2.3, 1.7), center + Vector3(0.07, 0, 0), Color.BLACK)
	_glow(sky, Color(0.3, 0.3, 0.6), 0.9)
	_glow(_box(_room, Vector3(0.015, 0.7, 1.7), center + Vector3(0.075, -0.8, 0), Color.BLACK), Color(0.85, 0.5, 0.45), 0.9)
	for i in 5:
		var h: float = 0.5 + _rng.randf() * 0.9
		var z: float = center.z - 0.68 + i * 0.34
		var y: float = center.y - 1.15 + h * 0.5
		_box(_room, Vector3(0.01, h, 0.28), Vector3(center.x + 0.085, y, z), Color(0.07, 0.08, 0.14))
		for row in int(h / 0.16):
			var lit := _box(_room, Vector3(0.005, 0.05, 0.05), Vector3(center.x + 0.092, center.y - 1.08 + row * 0.16, z - 0.06 + (row % 2) * 0.12), Color.BLACK)
			_glow(lit, LAMP, 2.0 if _rng.randf() < 0.5 else 0.0)
			_blinkers.append(lit.material_override)
	_box(_room, Vector3(0.14, 2.5, 0.06), center + Vector3(0.05, 0, 0), GRAPHITE.darkened(0.4))


func _build_art(center: Vector3, colors: Array) -> void:
	_box(_room, Vector3(0.06, 1.1, 1.5), center, OAK)
	_box(_room, Vector3(0.02, 0.98, 1.38), center + Vector3(-0.035, 0, 0), IVORY)
	_box(_room, Vector3(0.02, 0.5, 0.5), center + Vector3(-0.05, 0.15, -0.3), colors[0])
	_cyl(_room, 0.22, 0.22, 0.02, center + Vector3(-0.05, -0.12, 0.25), colors[1], 8, Vector3(0, 0, 90))
	_box(_room, Vector3(0.02, 0.12, 0.9), center + Vector3(-0.05, -0.34, 0.0), colors[2])


## Informal office in the morning, warm like R3's oak and plants: sage back wall,
## terracotta accent, oak floor, whiteboard with sticky notes, a wall clock, a window
## with clouds, a lounge corner and a pendant lamp.
func _build_daily() -> void:
	_environment(Color(0.12, 0.11, 0.12), Color(0.85, 0.8, 0.74), 0.72, Color(0.52, 0.48, 0.44), 0.018)
	if _place_shell(DAILY_SHELL) != null:
		_furnish_daily()
	else:
		_build_primitive_daily_room()
	if _modelled():
		_build_desk_pod()
	else:
		_build_primitive_daily_table()
	var fill := _light(Vector3(-2.6, 1.8, -2.4), Color(0.8, 0.9, 1.0), 0.8, 4.0)
	fill.name = "WindowLight"


## The daily office inside R3's two-story house, furnished only with R3's models (Diego,
## 2/12): three posters above the team (where the whiteboard was), a pouf and plants
## (the lounge corner is in _build_desk_pod()).
func _furnish_daily() -> void:
	_poster(&"robot_workflow_poster", Vector3(-1.0, 1.6, -4.59), 0.0)
	_poster(&"sawyers_poster", Vector3(0.0, 1.6, -4.59), 0.0)
	_poster(&"restart_engineer_poster", Vector3(1.0, 1.6, -4.59), 0.0)
	var pouf: Node3D = _place(_room, &"pouf", Vector3(2.55, 0, -2.7), 30.0, POUF_SCALE)
	if pouf != null:
		pouf.name = "Pouf"
	_place(_room, &"tall_plant", Vector3(-3.0, 0, -4.1))
	_place(_room, &"tall_plant", Vector3(1.15, 0, -4.2))


## The daily office of primitives, when R3's building is not injected.
func _build_primitive_daily_room() -> void:
	var modelled: bool = _modelled()
	var wall := Color("8fa58a")
	var floor_wood := OAK.darkened(0.12)
	_box(_room, Vector3(8, 0.2, 8), Vector3(0, -0.1, -1.5), floor_wood)
	for i in 9:
		_box(_room, Vector3(0.03, 0.01, 8), Vector3(-4 + i, 0.005, -1.5), floor_wood.darkened(0.22))
	_box(_room, Vector3(8, 0.2, 8), Vector3(0, 3.1, -1.5), IVORY.darkened(0.25))
	_box(_room, Vector3(8, 3.2, 0.2), Vector3(0, 1.5, -4.7), wall)
	_box(_room, Vector3(0.2, 3.2, 8), Vector3(-3.8, 1.5, -1.5), TERRACOTTA)
	_box(_room, Vector3(0.2, 3.2, 8), Vector3(3.8, 1.5, -1.5), SAND)
	_box(_room, Vector3(8, 0.15, 0.06), Vector3(0, 0.075, -4.58), IVORY)
	# Round rug under the table, in the chair's blue-grey.
	var rug_z: float = -2.4 if modelled else -2.0
	_cyl(_room, 1.9, 1.9, 0.02, Vector3(0, 0.01, rug_z), UPHOLSTERY, 12)
	_cyl(_room, 1.6, 1.6, 0.025, Vector3(0, 0.012, rug_z), UPHOLSTERY.lightened(0.18), 12)
	_build_whiteboard(Vector3(-0.2, 2.1 if modelled else 1.7, -4.56))
	_build_clock(Vector3(1.95, 2.35, -4.57))
	_build_day_window(Vector3(-3.68, 1.7, -2.4))
	# Poster and a shelf on the right wall, books in the employees' colors.
	_box(_room, Vector3(0.04, 0.9, 0.65), Vector3(3.68, 1.9, -1.5), Palette.BRAND_YELLOW)
	_ball(_room, 0.18, Vector3(3.65, 2.0, -1.5), TERRACOTTA, Vector3(0.2, 1, 1), 6, 3)
	_box(_room, Vector3(0.02, 0.08, 0.45), Vector3(3.65, 1.65, -1.5), INK)
	_box(_room, Vector3(0.35, 0.05, 1.4), Vector3(3.6, 1.35, -3.2), OAK)
	var books: Array[Color] = [EMP_BLUE, EMP_BRICK, EMP_PLUM, EMP_OLIVE]
	for i in books.size():
		_box(_room, Vector3(0.24, 0.32 - i * 0.03, 0.1), Vector3(3.6, 1.53 - i * 0.015, -3.7 + i * 0.13), books[i])
	# Lounge corner: beanbag, coffee table with donuts, a floor lamp; plants.
	_ball(_room, 0.55, Vector3(2.95, 0.3, -2.9), TERRACOTTA, Vector3(1.1, 0.6, 1.0), 8, 4)
	_tall_plant(Vector3(-3.2, 0, -4.1), IVORY, 1.4)
	_tall_plant(Vector3(1.15, 0, -4.25), TERRACOTTA, 0.9)


## Two of R3's computer desks side by side between the player and the team: the two
## in the middle face the player, the two at the ends sit in three-quarters.
func _build_desk_pod() -> void:
	_cam_base = Vector3(0, 1.24, -0.6)
	_cam_target = Vector3(0, 1.0, -4.2)
	var group := Node3D.new()
	group.name = "DailyTable"
	group.position = Vector3(0, 0, -2.6)
	_room.add_child(group)
	_tables.append(group)
	for i in 2:
		# Turned so the front of each desk (no rear bar) faces the team.
		var desk: Node3D = _place(group, &"computer_desk", Vector3(-0.625 + i * 1.25, 0, 0), 180.0)
		desk.name = "ComputerDesk%d" % i
	var top: float = 0.76
	# Snacks in the middle: R3's chips bag, or donuts on a tray.
	var chips: Node3D = _place(_room, &"potato_chips", Vector3(0, top + 0.082, -2.45), -70.0, X10_SCALE)
	if chips != null:
		chips.name = "Snacks"
	else:
		_box(_room, Vector3(0.36, 0.03, 0.26), Vector3(0, top + 0.015, -2.42), TERRACOTTA.lightened(0.3))
		var icing: Array[Color] = [Palette.DOPAMINE, Color(0.45, 0.25, 0.15), Palette.BRAND_YELLOW]
		for i in icing.size():
			_donut(Vector3(-0.1 + i * 0.1, top + 0.05, -2.42 + (i % 2) * 0.05), icing[i])
	# Lounge corner next to the beanbag: coffee table with a lamp, a succulent, mugs.
	var low: float = 0.39
	if _place(_room, &"coffee_table", Vector3(1.85, 0, -3.75)) == null:
		_box(_room, Vector3(1.1, 0.05, 0.6), Vector3(1.85, low - 0.025, -3.75), OAK)
	if _place(_room, &"desk_lamp", Vector3(2.15, low, -3.85), -40.0) != null:
		_light(Vector3(2.1, low + 0.6, -3.6), LAMP, 0.6, 2.2)
	if _place(_room, &"small_plant", Vector3(1.5, low, -3.8)) == null:
		_plant(Vector3(1.5, low, -3.8), TERRACOTTA, 0.4)
	for i in 2:
		_drink(_room, Vector3(1.75 + i * 0.14, low, -3.6 + i * 0.05), [IVORY, EMP_BLUE][i], "Mug%d" % (10 + i))
	_place(_room, &"floor_lamp", Vector3(2.85 if _shell != null else 3.3, 0, -4.2), -130.0)
	if _shell == null:
		_pendant(Vector3(0, 2.45, -2.6), 2.6, 1.6)


func _build_primitive_daily_table() -> void:
	_cam_base = Vector3(0, 1.3, 1.0)
	_cam_target = Vector3(0, 0.85, -4.0)
	# Small round table.
	var table := _cyl(_room, 0.95, 0.95, 0.07, Vector3(0, 0.74, -1.95), OAK.lightened(0.25), 12)
	table.name = "DailyTable"
	_cyl(_room, 0.08, 0.12, 0.72, Vector3(0, 0.36, -1.95), GRAPHITE, 8)
	_cyl(_room, 0.4, 0.4, 0.04, Vector3(0, 0.02, -1.95), GRAPHITE, 8)
	# Donuts in the middle.
	_box(_room, Vector3(0.42, 0.05, 0.3), Vector3(0.05, 0.8, -2.0), TERRACOTTA.lightened(0.3))
	var icing: Array[Color] = [Palette.DOPAMINE, Color(0.45, 0.25, 0.15), Palette.BRAND_YELLOW]
	for i in icing.size():
		_donut(Vector3(-0.07 + i * 0.12, 0.85, -2.0 + (i % 2) * 0.05), icing[i])
	# Pendant lamp over the table.
	if _shell == null:
		_pendant(Vector3(0, 2.35, -1.95), 2.6, 1.7)


func _build_whiteboard(center: Vector3) -> void:
	var board := Node3D.new()
	board.name = "Whiteboard"
	board.position = center
	_room.add_child(board)
	_box(board, Vector3(2.8, 1.45, 0.06), Vector3.ZERO, Color("b8bfc4"))
	_box(board, Vector3(2.66, 1.31, 0.02), Vector3(0, 0, 0.035), Color(0.97, 0.97, 0.99))
	_box(board, Vector3(2.4, 0.05, 0.12), Vector3(0, -0.75, 0.06), Color("b8bfc4"))
	# Three kanban columns with sticky notes.
	var headers: Array[Color] = [Palette.DOPAMINE, Palette.BRAND_YELLOW, Palette.BUTTON]
	var notes: Array[Color] = [Color(1.0, 0.92, 0.45), Color(1.0, 0.62, 0.78), Color(0.6, 0.92, 0.7), Color(0.55, 0.85, 1.0)]
	for col in 3:
		var x: float = -1.0 + col * 0.62
		_box(board, Vector3(0.5, 0.07, 0.01), Vector3(x, 0.52, 0.05), headers[col])
		for row in 3 - col:
			var note := _box(board, Vector3(0.2, 0.2, 0.012), Vector3(x - 0.12 + (row % 2) * 0.24, 0.3 - row * 0.26, 0.052), notes[(col + row) % notes.size()], Vector3(0, 0, -4 + (row * 7) % 9))
			note.name = "Note%d%d" % [col, row]
		if col < 2:
			_box(board, Vector3(0.012, 1.1, 0.01), Vector3(x + 0.31, -0.03, 0.05), Color(0.6, 0.62, 0.7))
	# Burn-down chart in marker on the right.
	var points: Array[Vector2] = [Vector2(0.75, 0.45), Vector2(0.95, 0.2), Vector2(1.08, 0.3), Vector2(1.22, -0.15)]
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var mid: Vector2 = (a + b) * 0.5
		_box(board, Vector3((b - a).length(), 0.025, 0.01), Vector3(mid.x, mid.y, 0.05), Color(0.2, 0.35, 0.9), Vector3(0, 0, rad_to_deg((b - a).angle())))
	_box(board, Vector3(0.015, 0.8, 0.01), Vector3(0.7, 0.1, 0.05), INK)
	_box(board, Vector3(0.6, 0.015, 0.01), Vector3(1.0, -0.3, 0.05), INK)


func _build_clock(center: Vector3) -> void:
	_cyl(_room, 0.28, 0.28, 0.06, center, TERRACOTTA, 12, Vector3(90, 0, 0))
	_cyl(_room, 0.24, 0.24, 0.02, center + Vector3(0, 0, 0.035), Color(0.98, 0.97, 0.95), 12, Vector3(90, 0, 0))
	for i in 2:
		var hand := Node3D.new()
		hand.position = center + Vector3(0, 0, 0.05)
		hand.rotation.z = -1.1 * (i + 1)
		_room.add_child(hand)
		var length: float = 0.13 if i == 0 else 0.19
		_box(hand, Vector3(0.025, length, 0.01), Vector3(0, length * 0.5, 0), INK)
		_hands.append(hand)


func _build_day_window(center: Vector3) -> void:
	_box(_room, Vector3(0.12, 1.7, 2.6), center, IVORY)
	var sky := _box(_room, Vector3(0.02, 1.5, 2.4), center + Vector3(0.07, 0, 0), Color.BLACK)
	_glow(sky, Color(0.5, 0.8, 1.0), 1.0)
	for i in 3:
		var cloud := _box(_room, Vector3(0.015, 0.12, 0.5 + i * 0.1), center + Vector3(0.08, 0.45 - i * 0.22, -0.7 + i * 0.6), Color.BLACK)
		_glow(cloud, Color.WHITE, 1.4)
	for i in 6:
		var h: float = 0.3 + _rng.randf() * 0.5
		_box(_room, Vector3(0.01, h, 0.36), Vector3(center.x + 0.085, center.y - 0.75 + h * 0.5, center.z - 1.0 + i * 0.4), Color(0.55, 0.62, 0.75).lerp(Color(0.85, 0.7, 0.6), i / 6.0))
	_box(_room, Vector3(0.14, 1.5, 0.06), center + Vector3(0.05, 0, 0), IVORY)
	_box(_room, Vector3(0.14, 0.06, 2.4), center + Vector3(0.05, 0, 0), IVORY)


func _pendant(pos: Vector3, ceiling: float, energy: float) -> void:
	_cyl(_room, 0.012, 0.012, ceiling - pos.y, Vector3(pos.x, (ceiling + pos.y) * 0.5, pos.z), INK, 4)
	_cyl(_room, 0.08, 0.3, 0.24, pos, IVORY, 8)
	var bulb := _cyl(_room, 0.24, 0.24, 0.02, pos + Vector3(0, -0.12, 0), Color.BLACK, 8)
	_glow(bulb, LAMP, 2.2)
	_light(pos + Vector3(0, -0.35, 0), LAMP, energy, 5.0)


func _light(pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.3
	_room.add_child(light)
	_lights.append({"light": light, "energy": energy, "phase": _lights.size() * 1.7})
	return light


## R3's tall plant, or a primitive one in a [param pot] pot.
func _tall_plant(base: Vector3, pot: Color, height: float) -> void:
	var plant: Node3D = _place(_room, &"tall_plant", base)
	if plant != null:
		plant.scale = Vector3.ONE * height
	else:
		_plant(base, pot, height)


func _plant(base: Vector3, pot: Color, height: float) -> void:
	_cyl(_room, 0.2 * height, 0.15 * height, 0.38 * height, base + Vector3(0, 0.19 * height, 0), pot, 8)
	for i in 6:
		var angle: float = i * TAU / 6.0
		var leaf_h: float = 0.55 * height * (0.8 + 0.2 * (i % 2))
		_box(_room, Vector3(0.1 * height, leaf_h, 0.03), base + Vector3(cos(angle) * 0.08 * height, 0.38 * height + leaf_h * 0.45, sin(angle) * 0.08 * height), [LEAF_DEEP, LEAF, LEAF_LIGHT][i % 3], Vector3(cos(angle) * 28, rad_to_deg(-angle), sin(angle) * 28))


func _donut(pos: Vector3, icing: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.02
	mesh.outer_radius = 0.055
	mesh.rings = 8
	mesh.ring_segments = 5
	_add(_room, _faceted(mesh, "donut"), pos, Vector3.ZERO, _mat(icing))


## Gives the glass of a modelled screen its own glowing material.
func _screen_glow(model: Node3D, mesh_name: String, a: Color, b: Color, energy: float, phase: float = 0.0) -> void:
	var glass := model.find_child(mesh_name, true, false) as MeshInstance3D
	if glass == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = a
	mat.emission_energy_multiplier = energy
	glass.material_override = mat
	_glows.append({"mat": mat, "a": a, "b": b, "phase": phase, "speed": 0.6 + phase * 0.1})


# --- Figures --------------------------------------------------------------------

## Seats in the order the interlocutors take them: [position, point the body faces].
func _seats() -> Array:
	if _modelled():
		if context == &"daily":
			# Behind the two desks (x -1.25..1.25, z -2.265..-2.935), 30 cm from the
			# edge, facing the player; the two at the corners in three-quarters.
			return [
				[Vector3(-0.42, 0, -3.235), Vector3(-0.1, 0, -0.6)],
				[Vector3(0.42, 0, -3.235), Vector3(0.1, 0, -0.6)],
				[Vector3(-1.32, 0, -3.05), Vector3(0, 0, -1.0)],
				[Vector3(1.32, 0, -3.05), Vector3(0, 0, -1.0)],
			]
		# Around the oval table (x -0.55..0.55, z -1.6..-4.4).
		return [
			[Vector3(-0.85, 0, -2.6), Vector3(0, 0, -1.6)],
			[Vector3(0.85, 0, -3.45), Vector3(0, 0, -2.3)],
			[Vector3(0, 0, -4.7), Vector3(0, 0, 0)],
			[Vector3(-0.85, 0, -3.65), Vector3(0, 0, -2.5)],
		]
	if context == &"daily":
		var center := Vector3(0, 0, -1.2)
		return [
			[Vector3(-0.62, 0, -2.95), center],
			[Vector3(0.66, 0, -2.95), center],
			[Vector3(-1.32, 0, -1.95), center],
			[Vector3(1.32, 0, -1.95), center],
		]
	return [
		[Vector3(-1.3, 0, -2.55), Vector3(0, 0, 0.0)],
		[Vector3(1.3, 0, -3.35), Vector3(0, 0, -0.8)],
		[Vector3(0, 0, -6.45), Vector3(0, 0, 0)],
		[Vector3(-1.3, 0, -4.35), Vector3(0, 0, -2.0)],
		[Vector3(1.3, 0, -5.15), Vector3(0, 0, -2.8)],
	]


func _build_figures() -> void:
	for f in _figures:
		_room.remove_child(f.root)
		f.root.free()
	_figures.clear()
	for i in range(_glows.size() - 1, -1, -1):
		if _glows[i].has("seat"):
			_glows.remove_at(i)
	var seats: Array = _seats()
	var cast: Array[StringName] = DAILY_CAST if context == &"daily" else PROJECT_CAST
	for i in seats.size():
		var name_here: String = _names[i] if i < _names.size() else ""
		if name_here == "" and not fill_empty_seats:
			continue
		var pos: Vector3 = seats[i][0]
		var facing: Vector3 = seats[i][1]
		var root := Node3D.new()
		root.name = "Seat%d" % i
		root.position = pos
		root.rotation.y = atan2(-(facing.x - pos.x), -(facing.z - pos.z))
		_room.add_child(root)
		var f: Figure = _build_model_figure(root, i, name_here, cast[i % cast.size()])
		if f == null:
			f = _build_figure(root, i, name_here)
		f.head_yaw = _yaw_to(f, _table_point(f))
		_figures.append(f)
	if _last_speaker >= _figures.size():
		_last_speaker = -1


## A seated person played by R3's model [param id]: office chair, the model held on
## the seated frames of "Sentarse" and dropped so the hips rest on the cushion and the
## feet on the floor. Null when the model was not injected (or has no seated pose).
func _build_model_figure(root: Node3D, seat: int, figure_name: String, id: StringName) -> Figure:
	if not _modelled() or not _models.has(id):
		return null
	var model: Node3D = _place(root, id, Vector3.ZERO, 180.0)
	model.name = "Model"
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeleton := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	if anim == null or skeleton == null or not anim.has_animation(SIT_ANIMATION):
		push_warning("sawing_meeting_backdrop: model %s has no %s, using primitives" % [id, SIT_ANIMATION])
		root.remove_child(model)
		model.free()
		return null
	var f := Figure.new()
	f.name = figure_name
	f.model_id = id
	f.phase = seat * 1.37
	f.root = root
	f.model = model
	f.skeleton = skeleton
	f.anim = anim
	f.arm_l_x = ARM_REST
	f.arm_r_x = ARM_REST
	# Seated frame, held: the AnimationPlayer only runs when told (manual), so the
	# bone overrides of _apply_skeleton() always go after it.
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(SIT_ANIMATION)
	anim.seek(SIT_HOLD_SECONDS, true)
	anim.pause()
	for bone in [&"pelvis", &"spine", &"chest", &"neck", &"head", &"upper_arm.L", &"upper_arm.R", &"forearm.L", &"forearm.R", &"thigh.L", &"foot.L"]:
		var index: int = skeleton.find_bone(bone)
		if index < 0:
			continue
		f.bones[bone] = index
		f.base[index] = skeleton.get_bone_pose_rotation(index)
		var parent: int = skeleton.get_bone_parent(index)
		f.parent_rot[index] = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	# Drop the model onto the chair: feet on the floor, unless that pushes the thighs
	# into the cushion; pelvis just in front of the backrest.
	var drop: float = 0.3
	var pelvis_z: float = -0.32
	if f.bones.has(&"pelvis") and f.bones.has(&"thigh.L") and f.bones.has(&"foot.L"):
		var foot: int = f.bones[&"foot.L"]
		var feet: float = skeleton.get_bone_global_pose(foot).origin.y - skeleton.get_bone_global_rest(foot).origin.y
		var thigh: float = skeleton.get_bone_global_pose(f.bones[&"thigh.L"]).origin.y - (CHAIR_SEAT_TOP + THIGH_HALF)
		drop = minf(feet, thigh)
		pelvis_z = skeleton.get_bone_global_pose(f.bones[&"pelvis"]).origin.z
	model.position = Vector3(0, -drop, PELVIS_SEAT_Z + pelvis_z)
	var chair: Node3D = _place(root, &"office_chair", Vector3.ZERO, 180.0)
	if chair != null:
		chair.name = "Chair"
	else:
		_primitive_chair(root, seat, context == &"daily")
	if context == &"daily":
		_build_laptop(root, seat)
		# R3's Speedmin can (33 cm at its real x10 scale) would hide the faces from
		# every seat: with it, the drinks go on the lounge table only.
		if not _models.has(&"speedmin"):
			_build_mug(root, seat, 0.76)
	elif seat % 2 == 1:
		_build_laptop(root, seat)
	return f


## Laptop in front of a seat, screen to the person: R3's laptop (x10, scaled down) with
## a glowing screen, or a primitive one.
func _build_laptop(root: Node3D, seat: int) -> void:
	var a: Color = [SCREEN_A, SCREEN_B, Palette.BUTTON, Palette.DOPAMINE][seat % 4]
	var b: Color = [SCREEN_B, SCREEN_A, SCREEN_B, SCREEN_A][seat % 4]
	var top: float = 0.76 if context == &"daily" else 0.75
	var laptop: Node3D = _place(root, &"laptop", Vector3(0.0, top, -0.52), 0.0, X10_SCALE)
	if laptop != null:
		laptop.name = "Laptop%d" % seat
		_screen_glow(laptop, "Vidrio frontal", a, b, 1.4, seat * 1.1)
		_glows.back()["seat"] = true
		return
	_primitive_laptop(root, seat, Vector3(0.0, top + 0.01, -0.55), a, b)


func _build_figure(root: Node3D, seat: int, figure_name: String) -> Figure:
	var daily: bool = context == &"daily"
	var f := Figure.new()
	f.name = figure_name
	f.phase = seat * 1.37
	f.root = root
	var skin: Color = SKINS[(seat * 2 + (1 if daily else 0)) % SKINS.size()]
	var cloth: Color = HOODIES[seat % HOODIES.size()] if daily else SUITS[seat % SUITS.size()]
	var hair: Color = HAIRS[(seat + (2 if daily else 0)) % HAIRS.size()]
	_primitive_chair(root, seat, daily)
	# Body pivot at the hips: legs, torso, clothes.
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0.55, 0.06)
	root.add_child(body)
	f.body = body
	_box(body, Vector3(0.38, 0.15, 0.44), Vector3(0, 0.02, -0.18), PANTS)
	var torso := _cyl(body, 0.23, 0.19, 0.56, Vector3(0, 0.3, 0), cloth, 6)
	torso.scale = Vector3(1, 1, 0.64)
	if daily:
		_ball(body, 0.14, Vector3(0, 0.56, 0.1), cloth.darkened(0.12), Vector3(1.25, 0.6, 0.9), 6, 3)
		for x in [-0.05, 0.05]:
			_box(body, Vector3(0.015, 0.14, 0.015), Vector3(x, 0.43, -0.135), Color(0.98, 0.98, 0.98))
		_box(body, Vector3(0.1, 0.1, 0.012), Vector3(0, 0.28, -0.135), [Palette.BRAND_YELLOW, INK, Color.WHITE, SCREEN_A, INK][seat % 5])
	else:
		_box(body, Vector3(0.13, 0.22, 0.02), Vector3(0, 0.46, -0.125), Color(0.96, 0.96, 0.98))
		var tie := _box(body, Vector3(0.055, 0.28, 0.02), Vector3(0, 0.4, -0.14), TIES[seat % TIES.size()])
		tie.name = "Tie"
		for side in [-1.0, 1.0]:
			_box(body, Vector3(0.05, 0.24, 0.02), Vector3(side * 0.085, 0.45, -0.132), cloth.darkened(0.25), Vector3(0, 0, -side * 18))
	# Head pivot at the neck.
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.6, 0)
	body.add_child(head)
	f.head = head
	_cyl(head, 0.06, 0.07, 0.12, Vector3(0, 0.03, 0), skin.darkened(0.1), 6)
	_ball(head, 0.155, Vector3(0, 0.2, 0), skin, Vector3(1, 1.12, 1), 8, 5)
	for x in [-0.055, 0.055]:
		_box(head, Vector3(0.035, 0.045, 0.02), Vector3(x, 0.22, -0.143), INK)
	_box(head, Vector3(0.03, 0.05, 0.05), Vector3(0, 0.17, -0.16), skin.darkened(0.12))
	f.mouth = _box(head, Vector3(0.065, 0.014, 0.012), Vector3(0, 0.11, -0.146), Color(0.55, 0.15, 0.2))
	_hair(head, (seat + (1 if daily else 0)) % 5, hair, daily)
	if seat % 3 == 1:
		for x in [-0.058, 0.058]:
			_box(head, Vector3(0.075, 0.06, 0.01), Vector3(x, 0.22, -0.157), Color(0.12, 0.1, 0.18))
			_box(head, Vector3(0.055, 0.042, 0.005), Vector3(x, 0.22, -0.16), Color(0.55, 0.75, 0.95))
		_box(head, Vector3(0.04, 0.012, 0.01), Vector3(0, 0.23, -0.158), Color(0.12, 0.1, 0.18))
	# Arms: shoulder pivot, elbow pivot, forearm reaching for the table.
	var arms: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ArmL" if side < 0 else "ArmR"
		shoulder.position = Vector3(side * 0.25, 0.5, 0)
		body.add_child(shoulder)
		_box(shoulder, Vector3(0.11, 0.34, 0.13), Vector3(0, -0.15, 0), cloth.darkened(0.06))
		var elbow := Node3D.new()
		elbow.position = Vector3(0, -0.31, 0)
		shoulder.add_child(elbow)
		_box(elbow, Vector3(0.1, 0.1, 0.3), Vector3(0, 0, -0.14), cloth.darkened(0.06))
		_ball(elbow, 0.055, Vector3(0, 0, -0.32), skin, Vector3.ONE, 6, 3)
		arms.append(shoulder)
		elbows.append(elbow)
	f.arm_l = arms[0]
	f.arm_r = arms[1]
	f.elbow_l = elbows[0]
	f.elbow_r = elbows[1]
	f.arm_l_x = ARM_REST
	f.arm_r_x = ARM_REST
	if _modelled():
		return f   # the modelled table is lower: its seat gets nothing on top
	if daily:
		var a: Color = [SCREEN_A, SCREEN_B, Palette.BUTTON, Palette.DOPAMINE][seat % 4]
		var b: Color = [SCREEN_B, SCREEN_A, SCREEN_B, SCREEN_A][seat % 4]
		_primitive_laptop(root, seat, Vector3(0.0, 0.775, -0.62), a, b)
		_build_mug(root, seat, 0.775)
	else:
		_build_papers(root, seat, 0.81)
	return f


func _primitive_chair(root: Node3D, seat: int, daily: bool) -> void:
	if daily:
		var shell: Color = [IVORY, Palette.BRAND_YELLOW, EMP_BLUE, TERRACOTTA][seat % 4]
		_box(root, Vector3(0.48, 0.07, 0.48), Vector3(0, 0.46, 0.04), shell)
		_box(root, Vector3(0.48, 0.5, 0.06), Vector3(0, 0.78, 0.3), shell, Vector3(-10, 0, 0))
		for x in [-0.2, 0.2]:
			_box(root, Vector3(0.03, 0.46, 0.03), Vector3(x, 0.23, 0.04), GRAPHITE)
		return
	var leather: Color = UPHOLSTERY.darkened(0.35)
	var tall: float = 1.15 if seat == 2 else 0.85
	_box(root, Vector3(0.58, 0.12, 0.56), Vector3(0, 0.47, 0.04), leather)
	_box(root, Vector3(0.58, tall, 0.12), Vector3(0, 0.55 + tall * 0.5, 0.32), leather, Vector3(-8, 0, 0))
	_cyl(root, 0.04, 0.04, 0.42, Vector3(0, 0.21, 0.04), GRAPHITE, 6)
	_box(root, Vector3(0.6, 0.04, 0.08), Vector3(0, 0.03, 0.04), GRAPHITE)
	_box(root, Vector3(0.08, 0.04, 0.6), Vector3(0, 0.03, 0.04), GRAPHITE)


func _hair(head: Node3D, style: int, color: Color, daily: bool) -> void:
	match style:
		0:   # bald on top, hair on the sides
			for x in [-0.15, 0.15]:
				_box(head, Vector3(0.04, 0.1, 0.2), Vector3(x, 0.2, 0.03), color)
			_box(head, Vector3(0.28, 0.1, 0.05), Vector3(0, 0.2, 0.14), color)
		2:   # long
			_ball(head, 0.168, Vector3(0, 0.27, 0.015), color, Vector3(1.03, 0.62, 1.06), 8, 4)
			_box(head, Vector3(0.32, 0.34, 0.1), Vector3(0, 0.14, 0.1), color)
		3:   # bun
			_ball(head, 0.165, Vector3(0, 0.27, 0.015), color, Vector3(1.02, 0.6, 1.05), 8, 4)
			_ball(head, 0.07, Vector3(0, 0.38, 0.1), color, Vector3.ONE, 6, 3)
		4:   # spiky (or slicked back for a suit)
			_ball(head, 0.165, Vector3(0, 0.27, 0.015), color, Vector3(1.02, 0.6, 1.05), 8, 4)
			if daily:
				for i in 3:
					_box(head, Vector3(0.06, 0.1, 0.06), Vector3(-0.07 + i * 0.07, 0.36, 0.0), color, Vector3(-15, 0, -20 + i * 20))
		_:   # short
			_ball(head, 0.165, Vector3(0, 0.28, 0.02), color, Vector3(1.02, 0.58, 1.05), 8, 4)


## Primitive laptop (lid facing the figure, sticker on the back).
func _primitive_laptop(root: Node3D, seat: int, pos: Vector3, a: Color, b: Color) -> void:
	var laptop := Node3D.new()
	laptop.name = "Laptop%d" % seat
	laptop.position = pos
	root.add_child(laptop)
	_box(laptop, Vector3(0.36, 0.02, 0.25), Vector3.ZERO, PORCELAIN)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.01, -0.12)
	lid.rotation_degrees = Vector3(-105, 0, 0)
	laptop.add_child(lid)
	_box(lid, Vector3(0.36, 0.015, 0.24), Vector3(0, 0, 0.12), PORCELAIN)
	var screen := _box(lid, Vector3(0.32, 0.005, 0.2), Vector3(0, -0.009, 0.12), Color.BLACK)
	_glow(screen, a, 1.5)
	_glows.append({"mat": screen.material_override, "a": a, "b": b, "phase": seat * 1.1, "speed": 0.6 + seat * 0.15, "seat": true})
	_ball(lid, 0.04, Vector3(0, 0.01, 0.12), [Palette.BRAND_YELLOW, Palette.DOPAMINE, Palette.BUTTON, SCREEN_B][seat % 4], Vector3(1, 0.15, 1), 6, 2)


## A drink next to the laptop: R3's Speedmin can, or a primitive mug.
func _build_mug(root: Node3D, seat: int, top: float) -> void:
	_drink(root, Vector3(0.34 if seat % 2 == 0 else -0.34, top, -0.32), [IVORY, TERRACOTTA, EMP_BLUE, SAND][seat % 4], "Mug%d" % seat)


func _mug_body(mug: Node3D, color: Color) -> void:
	_cyl(mug, 0.05, 0.045, 0.11, Vector3.ZERO, color, 8)
	_cyl(mug, 0.043, 0.043, 0.005, Vector3(0, 0.054, 0), Color(0.35, 0.2, 0.12), 8)
	_box(mug, Vector3(0.02, 0.06, 0.05), Vector3(0.06, 0, 0), color)


## Papers, a glass and a name plate in front of a shareholder, on a table [param top] high.
func _build_papers(root: Node3D, seat: int, top: float) -> void:
	var near: float = -0.62 if top > 0.8 else -0.5
	_box(root, Vector3(0.24, 0.006, 0.32), Vector3(0.05, top + 0.005, near), Color(0.97, 0.96, 0.92), Vector3(0, 12 - seat * 6, 0))
	_box(root, Vector3(0.24, 0.006, 0.32), Vector3(0.08, top + 0.01, near + 0.02), Color(0.95, 0.93, 0.88), Vector3(0, -4 + seat * 5, 0))
	_cyl(root, 0.035, 0.03, 0.12, Vector3(-0.22, top + 0.06, near + 0.07), Color(0.72, 0.9, 1.0), 8)
	_box(root, Vector3(0.22, 0.07, 0.03), Vector3(0, top + 0.04, near - 0.28), Color(0.85, 0.68, 0.3), Vector3(-15, 0, 0))


# --- Primitive helpers (same technique as the title room) -------------------------

func _box(parent: Node, box_size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return _add(parent, mesh, pos, rot_deg, _mat(color))


## Low-poly cylinder (or cone) with flat-shaded faces.
func _cyl(parent: Node, top: float, bottom: float, height: float, pos: Vector3, color: Color, segments: int = 8, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return _add(parent, _faceted(mesh, "c%.3f_%.3f_%.3f_%d" % [top, bottom, height, segments]), pos, rot_deg, _mat(color))


## Low-poly faceted sphere, stretched by [param stretch].
func _ball(parent: Node, radius: float, pos: Vector3, color: Color, stretch: Vector3 = Vector3.ONE, segments: int = 8, rings: int = 4) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	var node := _add(parent, _faceted(mesh, "s%.3f_%d_%d" % [radius, segments, rings]), pos, Vector3.ZERO, _mat(color))
	node.scale = stretch
	return node


func _add(parent: Node, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_deg
	node.material_override = mat
	parent.add_child(node)
	return node


## Shared matte material for a color.
func _mat(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.85
		_mats[key] = mat
	return _mats[key]


## Gives [param node] its own glowing material.
func _glow(node: MeshInstance3D, color: Color, energy: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	node.material_override = mat


## Rebuilds [param mesh] with one normal per triangle (flat-shaded, low-poly look).
func _faceted(mesh: PrimitiveMesh, key: String) -> Mesh:
	if _facets.has(key):
		return _facets[key]
	var arrays: Array = mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	for i in range(0, index.size() - 2, 3):
		var a: Vector3 = verts[index[i]]
		var b: Vector3 = verts[index[i + 1]]
		var c: Vector3 = verts[index[i + 2]]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized()
		if n.dot(normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]) < 0.0:
			n = -n
		out_v.append_array([a, b, c])
		out_n.append_array([n, n, n])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = out_n
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_facets[key] = result
	return result
