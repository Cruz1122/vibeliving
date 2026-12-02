extends SubViewportContainer
## Low-poly 3D meeting behind "El Aserrador" (GDD 1.1.0 p. 18-19: the meeting is 3D,
## seated, first person, with the people at the table). Built at runtime from Godot
## primitives with flat saturated colors, warm breathing lights, glowing screens,
## dust and a drifting camera, the same technique and look as the title room of the
## menus. No external art.
##
## It is a module-private STAND-IN for the playground and the demos: in the game the
## 3D world is R3's and the characters and their reactions are R1's / #173. The
## minigame (sawing_minigame.tscn) never depends on it; it is drawn behind it.
##
## Two rooms, picked with the meeting context: &"project_meeting" (elegant boardroom,
## long table, suited shareholders and a screen with a chart) and &"daily" (informal
## office, small table, employees with laptops, whiteboard and mugs). The figures
## breathe and look around; the one speaking (the highlighted interlocutor chip)
## gestures and faces the player; play_reaction() shows #173's reactions on them.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CONTEXTS: Array[StringName] = [&"project_meeting", &"daily"]
## Ids #173 lists (sawing_reaction_stub.gd) plus a light nod for a hit.
## # PROVISIONAL (R3/R5: final ids)
const REACTIONS: Array[StringName] = [&"awkward_silence", &"looks", &"question", &"indifferent", &"nod"]

const SKINS: Array[Color] = [Color(0.96, 0.78, 0.62), Color(0.62, 0.42, 0.3), Color(0.88, 0.64, 0.48), Color(0.45, 0.3, 0.22), Color(0.98, 0.84, 0.72)]
const HAIRS: Array[Color] = [Color(0.72, 0.72, 0.78), Color(0.16, 0.11, 0.1), Color(0.95, 0.78, 0.38), Color(0.42, 0.24, 0.14), Color(0.86, 0.36, 0.2)]
const SUITS: Array[Color] = [Color(0.17, 0.17, 0.26), Color(0.15, 0.2, 0.42), Color(0.4, 0.13, 0.2), Color(0.3, 0.3, 0.38), Color(0.12, 0.28, 0.25)]
const TIES: Array[Color] = [Palette.BRAND_YELLOW, Color(0.94, 0.23, 0.3), Color(0.25, 0.82, 0.93), Palette.DOPAMINE, Palette.BUTTON]
const HOODIES: Array[Color] = [Palette.DOPAMINE, Palette.BUTTON, Color(0.98, 0.58, 0.18), Color(0.25, 0.7, 0.95), Color(0.64, 0.4, 0.95)]
const PANTS := Color(0.16, 0.15, 0.24)
const INK := Color(0.08, 0.06, 0.12)
const LAMP := Color(1.0, 0.851, 0.541)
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
## Turns off every movement: camera drift, breathing, gestures, nods, flicker, dust.
## Reactions still show as still poses reached slowly.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		for p in _particles:
			p.emitting = not value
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
var _particles: Array[CPUParticles3D] = []
var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
static var _facets: Dictionary = {}


## One seated person: node handles and the smoothed pose.
class Figure:
	var name: String = ""
	var root: Node3D
	var body: Node3D
	var head: Node3D
	var mouth: Node3D
	var arm_l: Node3D
	var arm_r: Node3D
	var elbow_l: Node3D
	var elbow_r: Node3D
	var phase: float = 0.0
	var head_yaw: float = 0.0
	var head_pitch: float = 0.0
	var lean: float = 0.0
	var arm_l_x: float = 0.0
	var arm_r_x: float = 0.0
	var energy: float = 1.0
	var talk: float = 0.0
	var nod: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild()


func _process(delta: float) -> void:
	advance(delta)


# --- Public API (playground / demos; R1 drives the real characters, #173) --------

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
## (+ down), lean (+ forward), arm_l / arm_r (+ raised forward) and breath (chest
## scale - 1).
func get_figure_pose(index: int) -> Dictionary:
	var f: Figure = _figures[index]
	return {
		"head_yaw": f.head.rotation.y,
		"head_pitch": -f.head.rotation.x,
		"lean": -f.body.rotation.x,
		"arm_l": f.arm_l.rotation.x,
		"arm_r": f.arm_r.rotation.x,
		"breath": f.body.scale.y - 1.0,
	}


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
		_bars[i].scale.y = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 0.9 - i * 0.7))
	for i in _hands.size():
		_hands[i].rotation.z = -_t * (TAU / 60.0) * (1.0 if i == 0 else 12.0)


func _pose_figure(i: int, k: float) -> void:
	var f: Figure = _figures[i]
	var speaking: int = _speaking_index()
	var cam: Vector3 = _camera.position
	var look: Vector3
	var t_pitch: float = 0.0
	var t_lean: float = 0.0
	var t_arm_l: float = 0.42
	var t_arm_r: float = 0.42
	var t_energy: float = 1.0
	var t_talk: float = 0.0
	var t_nod: float = 0.0
	if i == speaking:
		look = cam
		t_lean = 0.06
		t_talk = 1.0
	elif speaking >= 0:
		look = _head_point(speaking)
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
	var breath: float = sin(t * 1.7) * 0.014 * e
	var wander: float = sin(t * 0.45) * 0.1 * e * (1.0 - f.talk)
	var gesture: float = (0.5 + 0.5 * sin(t * 3.4)) * f.talk * osc
	var gesture_l: float = (0.5 + 0.5 * sin(t * 2.6 + 1.3)) * f.talk * osc
	var bob: float = sin(t * 6.0) * 0.05 * f.talk * osc
	var nod_pitch: float = (sin(_t * 7.0) * 0.2 + 0.08) * f.nod * osc + (0.16 * f.nod if reduce_motion else 0.0)
	f.body.rotation.x = -(f.lean + sin(t * 1.7) * 0.01 * e)
	f.body.scale.y = 1.0 + breath
	f.head.rotation.y = f.head_yaw + wander + sin(t * 2.3) * 0.08 * f.talk * osc
	f.head.rotation.x = -(f.head_pitch + nod_pitch + bob)
	f.head.rotation.z = sin(t * 0.8) * 0.04 * e
	f.mouth.scale.y = 1.0 + 3.0 * (0.5 + 0.5 * sin(t * 13.0)) * f.talk * osc
	f.arm_r.rotation.x = f.arm_r_x + gesture * 0.95
	f.arm_r.rotation.z = -0.08 - sin(t * 2.1) * 0.25 * f.talk * osc
	f.elbow_r.rotation.x = 0.3 + gesture * 0.7
	f.arm_l.rotation.x = f.arm_l_x + gesture_l * 0.45
	f.arm_l.rotation.z = 0.08 + sin(t * 1.9) * 0.12 * f.talk * osc
	f.elbow_l.rotation.x = 0.3 + gesture_l * 0.4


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
	_particles.clear()
	_figures.clear()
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
	_build_dust()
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


## Elegant boardroom at dusk: long glossy table, panelled back wall with the chart
## screen, tall windows with the city, pendant lamps.
func _build_boardroom() -> void:
	_cam_base = Vector3(0, 1.24, 0.45)
	_cam_target = Vector3(0, 1.02, -6.0)
	_environment(Color(0.08, 0.05, 0.14), Color(0.45, 0.33, 0.7), 0.55, Color(0.3, 0.2, 0.45), 0.022)
	var wall := Color(0.25, 0.19, 0.42)
	var wood := Color(0.4, 0.22, 0.15)
	var wood_dark := Color(0.24, 0.13, 0.11)
	# Room shell.
	_box(_room, Vector3(10, 0.2, 11), Vector3(0, -0.1, -3), Color(0.2, 0.15, 0.32))
	_box(_room, Vector3(10, 0.2, 11), Vector3(0, 3.5, -3), Color(0.16, 0.12, 0.25))
	_box(_room, Vector3(10, 3.6, 0.2), Vector3(0, 1.7, -7.6), wall)
	_box(_room, Vector3(0.2, 3.6, 11), Vector3(4.6, 1.7, -3), wall.darkened(0.12))
	_box(_room, Vector3(0.2, 3.6, 11), Vector3(-4.6, 1.7, -3), wall.darkened(0.12))
	# Carpet with a border, ceiling coffers.
	_box(_room, Vector3(3.8, 0.02, 8.0), Vector3(0, 0.01, -3.0), Color(0.45, 0.13, 0.25))
	_box(_room, Vector3(3.4, 0.025, 7.6), Vector3(0, 0.012, -3.0), Color(0.6, 0.18, 0.32))
	for z in [-1.5, -3.5, -5.5]:
		_box(_room, Vector3(3.2, 0.06, 1.4), Vector3(0, 3.38, z), Color(0.2, 0.15, 0.3))
	# Back wall: wood panels and the chart screen.
	_box(_room, Vector3(6.4, 3.0, 0.1), Vector3(0, 1.5, -7.48), wood)
	for x in [-2.8, -1.6, 1.6, 2.8]:
		_box(_room, Vector3(0.08, 3.0, 0.06), Vector3(x, 1.5, -7.42), wood_dark)
	_box(_room, Vector3(6.4, 0.18, 0.12), Vector3(0, 0.09, -7.4), wood_dark)
	_build_chart_screen(Vector3(0, 2.05, -7.38))
	# Left wall: tall windows with the city at dusk.
	for z in [-1.4, -3.6, -5.8]:
		_build_city_window(Vector3(-4.48, 1.75, z))
	# Right wall: abstract art, a credenza with a trophy and a plant.
	_build_art(Vector3(4.48, 1.95, -2.6), [Palette.BRAND_YELLOW, Palette.DOPAMINE, SCREEN_B])
	_build_art(Vector3(4.48, 1.95, -5.0), [Palette.BUTTON, SCREEN_A, Color(0.98, 0.58, 0.18)])
	_box(_room, Vector3(0.6, 0.8, 2.4), Vector3(4.2, 0.4, -3.8), wood_dark)
	_box(_room, Vector3(0.66, 0.05, 2.46), Vector3(4.2, 0.82, -3.8), wood)
	_cyl(_room, 0.07, 0.11, 0.12, Vector3(4.2, 0.9, -3.2), Palette.BRAND_YELLOW, 6)
	_cyl(_room, 0.03, 0.03, 0.18, Vector3(4.2, 1.05, -3.2), Palette.BRAND_YELLOW, 6)
	_ball(_room, 0.11, Vector3(4.2, 1.22, -3.2), Palette.BRAND_YELLOW, Vector3(1.2, 0.8, 1.2), 6, 3)
	_box(_room, Vector3(0.3, 0.22, 0.3), Vector3(4.2, 0.95, -4.5), INK)
	_plant(Vector3(3.9, 0, -6.9), Color(0.85, 0.75, 0.7), 1.2)
	_plant(Vector3(-3.9, 0, -7.0), Color(0.3, 0.26, 0.4), 1.4)
	# Long table on two pedestals, with a lighter inlay.
	var table := _box(_room, Vector3(1.9, 0.09, 5.6), Vector3(0, 0.76, -3.25), Color(0.3, 0.16, 0.12))
	table.name = "BoardTable"
	var gloss := StandardMaterial3D.new()
	gloss.albedo_color = Color(0.3, 0.16, 0.12)
	gloss.roughness = 0.3
	table.material_override = gloss
	_box(_room, Vector3(0.36, 0.01, 5.3), Vector3(0, 0.81, -3.25), Color(0.58, 0.34, 0.2))
	for z in [-1.6, -4.9]:
		_box(_room, Vector3(0.5, 0.72, 0.7), Vector3(0, 0.36, z), wood_dark)
	# Things on the table: pitchers, glasses, papers and a centerpiece.
	for z in [-2.0, -4.4]:
		_cyl(_room, 0.07, 0.09, 0.26, Vector3(0, 0.94, z), Color(0.7, 0.88, 1.0), 8)
	_plant(Vector3(0, 0.81, -3.2), Color(0.95, 0.95, 1.0), 0.45)
	# Pendant lamps over the table (warm, breathing).
	for z in [-1.7, -3.3, -4.9]:
		_pendant(Vector3(0, 2.6, z), 3.5, 1.5)
	var fill := _light(Vector3(0, 1.8, -0.4), LAMP, 0.7, 5.0)
	fill.omni_attenuation = 1.6


func _build_chart_screen(center: Vector3) -> void:
	var screen := Node3D.new()
	screen.name = "ChartScreen"
	screen.position = center
	_room.add_child(screen)
	_box(screen, Vector3(2.9, 1.7, 0.08), Vector3.ZERO, INK)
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
	_box(_room, Vector3(0.12, 2.5, 1.9), center, INK)
	var sky := _box(_room, Vector3(0.02, 2.3, 1.7), center + Vector3(0.07, 0, 0), Color.BLACK)
	_glow(sky, Color(0.32, 0.25, 0.62), 0.9)
	_glow(_box(_room, Vector3(0.015, 0.7, 1.7), center + Vector3(0.075, -0.8, 0), Color.BLACK), Color(0.78, 0.35, 0.55), 0.9)
	for i in 5:
		var h: float = 0.5 + _rng.randf() * 0.9
		var z: float = center.z - 0.68 + i * 0.34
		var y: float = center.y - 1.15 + h * 0.5
		_box(_room, Vector3(0.01, h, 0.28), Vector3(center.x + 0.085, y, z), Color(0.07, 0.06, 0.16))
		for row in int(h / 0.16):
			var lit := _box(_room, Vector3(0.005, 0.05, 0.05), Vector3(center.x + 0.092, center.y - 1.08 + row * 0.16, z - 0.06 + (row % 2) * 0.12), Color.BLACK)
			_glow(lit, LAMP, 2.0 if _rng.randf() < 0.5 else 0.0)
			_blinkers.append(lit.material_override)
	_box(_room, Vector3(0.14, 2.5, 0.06), center + Vector3(0.05, 0, 0), INK)


func _build_art(center: Vector3, colors: Array) -> void:
	_box(_room, Vector3(0.06, 1.1, 1.5), center, Color(0.85, 0.7, 0.35))
	_box(_room, Vector3(0.02, 0.98, 1.38), center + Vector3(-0.035, 0, 0), Color(0.95, 0.92, 0.88))
	_box(_room, Vector3(0.02, 0.5, 0.5), center + Vector3(-0.05, 0.15, -0.3), colors[0])
	_cyl(_room, 0.22, 0.22, 0.02, center + Vector3(-0.05, -0.12, 0.25), colors[1], 8, Vector3(0, 0, 90))
	_box(_room, Vector3(0.02, 0.12, 0.9), center + Vector3(-0.05, -0.34, 0.0), colors[2])


## Informal office in the morning: small round table, whiteboard with sticky notes,
## a wall clock, a window with clouds, a beanbag and a pendant lamp.
func _build_daily() -> void:
	_cam_base = Vector3(0, 1.3, 1.0)
	_cam_target = Vector3(0, 0.85, -4.0)
	_environment(Color(0.13, 0.1, 0.2), Color(0.68, 0.55, 0.8), 0.75, Color(0.5, 0.36, 0.5), 0.018)
	var wall := Color(0.2, 0.55, 0.58)
	var floor_wood := Color(0.62, 0.4, 0.28)
	_box(_room, Vector3(8, 0.2, 8), Vector3(0, -0.1, -1.5), floor_wood)
	for i in 9:
		_box(_room, Vector3(0.03, 0.01, 8), Vector3(-4 + i, 0.005, -1.5), floor_wood.darkened(0.22))
	_box(_room, Vector3(8, 0.2, 8), Vector3(0, 3.1, -1.5), Color(0.2, 0.3, 0.36))
	_box(_room, Vector3(8, 3.2, 0.2), Vector3(0, 1.5, -4.7), wall)
	_box(_room, Vector3(0.2, 3.2, 8), Vector3(-3.8, 1.5, -1.5), Color(0.95, 0.55, 0.35))
	_box(_room, Vector3(0.2, 3.2, 8), Vector3(3.8, 1.5, -1.5), wall.darkened(0.1))
	_box(_room, Vector3(8, 0.15, 0.06), Vector3(0, 0.075, -4.58), Color(0.95, 0.95, 0.95))
	# Round rug under the table.
	_cyl(_room, 1.9, 1.9, 0.02, Vector3(0, 0.01, -2.0), Color(0.98, 0.72, 0.25), 12)
	_cyl(_room, 1.6, 1.6, 0.025, Vector3(0, 0.012, -2.0), Color(0.96, 0.45, 0.4), 12)
	_build_whiteboard(Vector3(-0.2, 1.7, -4.56))
	_build_clock(Vector3(1.95, 2.35, -4.57))
	_build_day_window(Vector3(-3.68, 1.7, -2.4))
	# Poster and a shelf on the right wall.
	_box(_room, Vector3(0.04, 0.9, 0.65), Vector3(3.68, 1.9, -1.5), Palette.BRAND_YELLOW)
	_ball(_room, 0.18, Vector3(3.65, 2.0, -1.5), Palette.DOPAMINE, Vector3(0.2, 1, 1), 6, 3)
	_box(_room, Vector3(0.02, 0.08, 0.45), Vector3(3.65, 1.65, -1.5), INK)
	_box(_room, Vector3(0.35, 0.05, 1.4), Vector3(3.6, 1.35, -3.2), Color(0.95, 0.95, 0.95))
	var books: Array[Color] = [Palette.DOPAMINE, Palette.BUTTON, SCREEN_B, Palette.BRAND_YELLOW]
	for i in books.size():
		_box(_room, Vector3(0.24, 0.32 - i * 0.03, 0.1), Vector3(3.6, 1.53 - i * 0.015, -3.7 + i * 0.13), books[i])
	# Beanbag and plants.
	_ball(_room, 0.55, Vector3(2.7, 0.3, -3.8), Color(0.98, 0.55, 0.2), Vector3(1.1, 0.6, 1.0), 8, 4)
	_plant(Vector3(-3.2, 0, -4.1), Color(0.95, 0.95, 0.95), 1.4)
	_plant(Vector3(1.0, 0, -4.3), Color(0.98, 0.45, 0.4), 0.9)
	# Small round table.
	var table := _cyl(_room, 0.95, 0.95, 0.07, Vector3(0, 0.74, -1.95), Color(0.96, 0.94, 0.9), 12)
	table.name = "DailyTable"
	_cyl(_room, 0.08, 0.12, 0.72, Vector3(0, 0.36, -1.95), INK, 8)
	_cyl(_room, 0.4, 0.4, 0.04, Vector3(0, 0.02, -1.95), INK, 8)
	# Donuts in the middle.
	_box(_room, Vector3(0.42, 0.05, 0.3), Vector3(0.05, 0.8, -2.0), Color(0.98, 0.6, 0.75))
	var icing: Array[Color] = [Palette.DOPAMINE, Color(0.45, 0.25, 0.15), Palette.BRAND_YELLOW]
	for i in icing.size():
		_donut(Vector3(-0.07 + i * 0.12, 0.85, -2.0 + (i % 2) * 0.05), icing[i])
	# Pendant lamp over the table.
	_pendant(Vector3(0, 2.35, -1.95), 2.6, 1.7)
	var fill := _light(Vector3(-2.6, 1.8, -2.4), Color(0.75, 0.9, 1.0), 0.8, 4.0)
	fill.name = "WindowLight"


func _build_whiteboard(center: Vector3) -> void:
	var board := Node3D.new()
	board.name = "Whiteboard"
	board.position = center
	_room.add_child(board)
	_box(board, Vector3(2.8, 1.45, 0.06), Vector3.ZERO, Color(0.75, 0.78, 0.85))
	_box(board, Vector3(2.66, 1.31, 0.02), Vector3(0, 0, 0.035), Color(0.97, 0.97, 0.99))
	_box(board, Vector3(2.4, 0.05, 0.12), Vector3(0, -0.75, 0.06), Color(0.75, 0.78, 0.85))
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
	_cyl(_room, 0.28, 0.28, 0.06, center, Color(0.96, 0.45, 0.4), 12, Vector3(90, 0, 0))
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
	_box(_room, Vector3(0.12, 1.7, 2.6), center, Color(0.95, 0.95, 0.95))
	var sky := _box(_room, Vector3(0.02, 1.5, 2.4), center + Vector3(0.07, 0, 0), Color.BLACK)
	_glow(sky, Color(0.45, 0.78, 1.0), 1.0)
	for i in 3:
		var cloud := _box(_room, Vector3(0.015, 0.12, 0.5 + i * 0.1), center + Vector3(0.08, 0.45 - i * 0.22, -0.7 + i * 0.6), Color.BLACK)
		_glow(cloud, Color.WHITE, 1.4)
	for i in 6:
		var h: float = 0.3 + _rng.randf() * 0.5
		_box(_room, Vector3(0.01, h, 0.36), Vector3(center.x + 0.085, center.y - 0.75 + h * 0.5, center.z - 1.0 + i * 0.4), Color(0.6, 0.5, 0.85).lerp(Color(0.95, 0.65, 0.7), i / 6.0))
	_box(_room, Vector3(0.14, 1.5, 0.06), center + Vector3(0.05, 0, 0), Color(0.95, 0.95, 0.95))
	_box(_room, Vector3(0.14, 0.06, 2.4), center + Vector3(0.05, 0, 0), Color(0.95, 0.95, 0.95))


func _pendant(pos: Vector3, ceiling: float, energy: float) -> void:
	_cyl(_room, 0.012, 0.012, ceiling - pos.y, Vector3(pos.x, (ceiling + pos.y) * 0.5, pos.z), INK, 4)
	_cyl(_room, 0.08, 0.3, 0.24, pos, Color(0.85, 0.6, 0.25), 8)
	var bulb := _cyl(_room, 0.24, 0.24, 0.02, pos + Vector3(0, -0.12, 0), Color.BLACK, 8)
	_glow(bulb, LAMP, 3.0)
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


func _plant(base: Vector3, pot: Color, height: float) -> void:
	_cyl(_room, 0.2 * height, 0.15 * height, 0.38 * height, base + Vector3(0, 0.19 * height, 0), pot, 8)
	for i in 6:
		var angle: float = i * TAU / 6.0
		var leaf_h: float = 0.55 * height * (0.8 + 0.2 * (i % 2))
		_box(_room, Vector3(0.1 * height, leaf_h, 0.03), base + Vector3(cos(angle) * 0.08 * height, 0.38 * height + leaf_h * 0.45, sin(angle) * 0.08 * height), Color(0.3, 0.62, 0.28).lerp(Color(0.5, 0.75, 0.3), i % 2), Vector3(cos(angle) * 28, rad_to_deg(-angle), sin(angle) * 28))


func _donut(pos: Vector3, icing: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.02
	mesh.outer_radius = 0.055
	mesh.rings = 8
	mesh.ring_segments = 5
	_add(_room, _faceted(mesh, "donut"), pos, Vector3.ZERO, _mat(icing))


func _build_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = 60
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.position = Vector3(0, 1.7, -2.6)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.0, 1.1, 2.4)
	dust.direction = Vector3(0.2, 1, 0)
	dust.spread = 60.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.07
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	dust.mesh = _particle_quad(0.022, Color(1.0, 0.9, 0.7, 0.55))
	dust.emitting = not reduce_motion
	_room.add_child(dust)
	_particles.append(dust)


func _steam(parent: Node3D, pos: Vector3) -> void:
	var steam := CPUParticles3D.new()
	steam.name = "Steam"
	steam.amount = 8
	steam.lifetime = 2.2
	steam.preprocess = 2.2
	steam.position = pos
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3.ZERO
	steam.initial_velocity_min = 0.08
	steam.initial_velocity_max = 0.14
	steam.scale_amount_min = 0.8
	steam.scale_amount_max = 1.6
	steam.mesh = _particle_quad(0.035, Color(1, 1, 1, 0.35))
	steam.emitting = not reduce_motion
	parent.add_child(steam)
	_particles.append(steam)


func _particle_quad(side: float, color: Color) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(side, side)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	quad.material = mat
	return quad


# --- Figures --------------------------------------------------------------------

## Seats in the order the interlocutors take them: [position, point the body faces].
func _seats() -> Array:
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
	for i in range(_particles.size() - 1, -1, -1):
		if not is_instance_valid(_particles[i]):
			_particles.remove_at(i)
	for i in range(_glows.size() - 1, -1, -1):
		if _glows[i].has("figure"):
			_glows.remove_at(i)
	var seats: Array = _seats()
	for i in seats.size():
		var name_here: String = _names[i] if i < _names.size() else ""
		if name_here == "" and not fill_empty_seats:
			continue
		var pos: Vector3 = seats[i][0]
		var facing: Vector3 = seats[i][1]
		var f: Figure = _build_figure(i, name_here)
		f.root.position = pos
		f.root.rotation.y = atan2(-(facing.x - pos.x), -(facing.z - pos.z))
		f.head_yaw = _yaw_to(f, _table_point(f))
		_figures.append(f)
	if _last_speaker >= _figures.size():
		_last_speaker = -1


func _build_figure(seat: int, figure_name: String) -> Figure:
	var daily: bool = context == &"daily"
	var f := Figure.new()
	f.name = figure_name
	f.phase = seat * 1.37
	var root := Node3D.new()
	root.name = "Seat%d" % seat
	_room.add_child(root)
	f.root = root
	var skin: Color = SKINS[(seat * 2 + (1 if daily else 0)) % SKINS.size()]
	var cloth: Color = HOODIES[seat % HOODIES.size()] if daily else SUITS[seat % SUITS.size()]
	var hair: Color = HAIRS[(seat + (2 if daily else 0)) % HAIRS.size()]
	# Chair.
	if daily:
		var shell: Color = [Color(0.98, 0.98, 0.98), Palette.BRAND_YELLOW, Color(0.25, 0.7, 0.95), Palette.DOPAMINE][seat % 4]
		_box(root, Vector3(0.48, 0.07, 0.48), Vector3(0, 0.46, 0.04), shell)
		_box(root, Vector3(0.48, 0.5, 0.06), Vector3(0, 0.78, 0.3), shell, Vector3(-10, 0, 0))
		for x in [-0.2, 0.2]:
			_box(root, Vector3(0.03, 0.46, 0.03), Vector3(x, 0.23, 0.04), INK)
	else:
		var leather := Color(0.2, 0.1, 0.12)
		var tall: float = 1.15 if seat == 2 else 0.85
		_box(root, Vector3(0.58, 0.12, 0.56), Vector3(0, 0.47, 0.04), leather)
		_box(root, Vector3(0.58, tall, 0.12), Vector3(0, 0.55 + tall * 0.5, 0.32), leather, Vector3(-8, 0, 0))
		_cyl(root, 0.04, 0.04, 0.42, Vector3(0, 0.21, 0.04), INK, 6)
		_box(root, Vector3(0.6, 0.04, 0.08), Vector3(0, 0.03, 0.04), INK)
		_box(root, Vector3(0.08, 0.04, 0.6), Vector3(0, 0.03, 0.04), INK)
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
	f.arm_l_x = 0.42
	f.arm_r_x = 0.42
	if daily:
		_build_desk_things(root, seat)
	else:
		_build_papers(root, seat)
	return f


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


## Laptop (lid facing the figure, sticker on the back) and a mug, on the table.
func _build_desk_things(root: Node3D, seat: int) -> void:
	var laptop := Node3D.new()
	laptop.name = "Laptop%d" % seat
	laptop.position = Vector3(0.0, 0.775, -0.62)
	root.add_child(laptop)
	_box(laptop, Vector3(0.36, 0.02, 0.25), Vector3.ZERO, Color(0.7, 0.72, 0.8))
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.01, -0.12)
	lid.rotation_degrees = Vector3(-105, 0, 0)
	laptop.add_child(lid)
	_box(lid, Vector3(0.36, 0.015, 0.24), Vector3(0, 0, 0.12), Color(0.7, 0.72, 0.8))
	var screen := _box(lid, Vector3(0.32, 0.005, 0.2), Vector3(0, -0.009, 0.12), Color.BLACK)
	var a: Color = [SCREEN_A, SCREEN_B, Palette.BUTTON, Palette.DOPAMINE][seat % 4]
	var b: Color = [SCREEN_B, SCREEN_A, SCREEN_B, SCREEN_A][seat % 4]
	_glow(screen, a, 1.5)
	_glows.append({"mat": screen.material_override, "a": a, "b": b, "phase": seat * 1.1, "speed": 0.6 + seat * 0.15, "figure": true})
	_ball(lid, 0.04, Vector3(0, 0.01, 0.12), [Palette.BRAND_YELLOW, Palette.DOPAMINE, Palette.BUTTON, SCREEN_B][seat % 4], Vector3(1, 0.15, 1), 6, 2)
	var mug := Node3D.new()
	mug.name = "Mug%d" % seat
	mug.position = Vector3(0.28 if seat % 2 == 0 else -0.28, 0.83, -0.45)
	root.add_child(mug)
	var mug_color: Color = [Color(0.98, 0.98, 0.98), Palette.BRAND_YELLOW, Palette.DOPAMINE, Color(0.25, 0.7, 0.95)][seat % 4]
	_cyl(mug, 0.05, 0.045, 0.11, Vector3.ZERO, mug_color, 8)
	_cyl(mug, 0.043, 0.043, 0.005, Vector3(0, 0.054, 0), Color(0.35, 0.2, 0.12), 8)
	_box(mug, Vector3(0.02, 0.06, 0.05), Vector3(0.06, 0, 0), mug_color)
	if seat % 2 == 0:
		_steam(mug, Vector3(0, 0.1, 0))


## Papers, a glass and a name plate in front of a shareholder.
func _build_papers(root: Node3D, seat: int) -> void:
	_box(root, Vector3(0.24, 0.006, 0.32), Vector3(0.05, 0.815, -0.62), Color(0.97, 0.96, 0.92), Vector3(0, 12 - seat * 6, 0))
	_box(root, Vector3(0.24, 0.006, 0.32), Vector3(0.08, 0.82, -0.6), Color(0.95, 0.93, 0.88), Vector3(0, -4 + seat * 5, 0))
	_cyl(root, 0.035, 0.03, 0.12, Vector3(-0.22, 0.87, -0.55), Color(0.72, 0.9, 1.0), 8)
	_box(root, Vector3(0.22, 0.07, 0.03), Vector3(0, 0.85, -0.9), Color(0.85, 0.68, 0.3), Vector3(-15, 0, 0))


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
