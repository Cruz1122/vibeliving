extends Node3D
## Paso de Niebla: guide the woman and the child through the fog to the lamp.
## Five levels. Shadow count rises with the level (3, 5, 7, 9, 11) and never
## drops because of the bond. Fog thickens and the light/shadow contrast rises:
## the ambient light falls while the sun and the lamp burn brighter. Creatures
## drift toward whoever is walking the path, faster each level, so a straight
## line into a chaser gets grabbed. At the start of each run every shadow picks
## once, and keeps it until restart: either that chase, or a random drift along
## its own lane. A touch plays the swallow: the shadow swells over the
## woman, then both are put back at the start.
## The roadside is dead wood: extra crooked trees, stumps and mist banks.
##
## Reaching the lamp between levels leaves the path and opens a refuge: its own
## room, with the outdoors hidden. Three pieces lock onto the bench and become one
## toy, a teddy bear or a toy car, alternating each visit. The player carries that
## single toy to the child. Handing it over raises the bond, up to 3. The next
## level reads that bond as an easier dodge: thinner fog, a shorter reach, and a
## much lazier chase, so each point of bond makes a sidestep land. The child also
## tucks in closer. Enemy count still climbs. At bond 0 the creatures are only a
## faint shadow. Each bond step makes the body and the eyes a little easier to see.
## Clearing level 5 plays an ending: the fog lifts, the shadows sink, and the pair
## walk past the lamp into the light. The result line appears when that finishes.
##
## API kept for waste_station_screen.gd: start(camera), stop(), status(),
## step(delta, direction). The path, the shadows and the refuge are built once.

const FOG := Color("253044")
const EXIT_Z := -27.0
const LEVELS := 5
const MAX_SHADOWS := 11
const SHADOW_COUNTS: Array[int] = [3, 5, 7, 9, 11]
const SHADOW_LANE_START := -5.1
const SHADOW_LANE_GAP := 3.55
const SHADOW_LANE_END := -25.6
const SHADOW_PACE: Array[float] = [1.0, 1.15, 1.32, 1.5, 1.7]
const FOG_DENSITIES: Array[float] = [0.085, 0.105, 0.125, 0.148, 0.172]
const AMBIENT_ENERGIES: Array[float] = [0.66, 0.58, 0.5, 0.42, 0.34]
const SUN_ENERGIES: Array[float] = [0.95, 1.2, 1.45, 1.7, 2.0]
const LAMP_ENERGIES: Array[float] = [1.2, 1.7, 2.2, 2.8, 3.4]
const ENDING_SECONDS := 2.8
const CAUGHT_SECONDS := 0.9
const SHADOW_REACH := 0.74
const BOND_CHASE_STEP := 0.18
const BOND_REACH_STEP := 0.12
const WOMAN_SCALE := 1.0
const CHILD_SCALE := 0.71
const BOND_CAP := 3
const CREATURE_BODY_ALPHA: Array[float] = [0.2, 0.38, 0.56, 0.78]
const CREATURE_EYE_ALPHA: Array[float] = [0.0, 0.42, 0.7, 1.0]
const CREATURE_WISP_ALPHA: Array[float] = [0.08, 0.16, 0.26, 0.38]
const BOND_FOG_RELIEF := 0.012
const PART_REACH := 0.48
const GIFT_REACH := 0.75
const CHILD_REACH := 0.85
const REFUGE_X := 28.0
const REFUGE_WOMAN := Vector3(28.0, 0.0, 1.15)
const REFUGE_CHILD := Vector3(26.45, 0.0, 1.2)
const REFUGE_EXIT := Vector3(28.0, 0.0, -2.35)
const GIFT_HOME := Vector3(28.0, 0.64, -0.55)
const PART_SPOTS: Array[Vector3] = [
	Vector3(26.9, 0.2, 0.15),
	Vector3(29.1, 0.2, 0.15),
	Vector3(28.0, 0.2, 0.55),
]
const PART_SLOTS: Array[Vector3] = [
	Vector3(27.72, 0.66, -0.55),
	Vector3(28.0, 0.66, -0.55),
	Vector3(28.28, 0.66, -0.55),
]
const BEAR_PART_COLORS: Array[Color] = [Color("8b5a3c"), Color("f0d0ae"), Color("c23b3b")]
const CAR_PART_COLORS: Array[Color] = [Color("2f6fad"), Color("d5e6f2"), Color("1c1c1c")]
const HIT := preload("res://game/presentation/hud/arcade/sounds/niebla/hurt.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/niebla/clear.wav")
const FOUND := preload("res://game/presentation/hud/arcade/sounds/niebla/found.wav")
const AIR := preload("res://game/presentation/hud/arcade/sounds/fog_air.wav")

var result := ""
var _camera: Camera3D
var _fog_env := Environment.new()
var _sun: DirectionalLight3D
var _lamp: OmniLight3D
var _woman: Node3D
var _child: Node3D
var _shadows: Array[Node3D] = []
var _creature_body: Array[StandardMaterial3D] = []
var _creature_eyes: Array[StandardMaterial3D] = []
var _creature_wisps: Array[StandardMaterial3D] = []
var _level := 1
var _active_shadows := 3
var _forest_trees := 0
var _fog_banks := 0
var _bond := 0
var _phase := &"walk"
var _ending := false
var _ending_time := 0.0
var _ending_fog := 0.0
var _ending_ambient := 0.0
var _ending_sun := 0.0
var _ending_lamp := 0.0
var _caught := false
var _caught_time := 0.0
var _caught_index := 0
var _caught_at := Vector3.ZERO
var _shadow_aim := PackedFloat32Array()
var _shadow_mark := PackedFloat32Array()
var _shadow_roam := PackedByteArray()
var _holding := false
var _built := false
var _given := false
var _time := 0.0
var _tries := 0
var _outdoors: Node3D
var _refuge: Node3D
var _gift: Node3D
var _bear: Node3D
var _car: Node3D
var _hearth: OmniLight3D
var _parts: Array[MeshInstance3D] = []
var _part_home: Array[Vector3] = []
var _part_set := PackedByteArray()
var _tokens: Array[MeshInstance3D] = []
var _voice := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()
var _seed_locked := false
var _locked_seed := 0
var _habit_rolls := 0


func _ready() -> void:
	_fog_env.background_mode = Environment.BG_COLOR
	_fog_env.background_color = FOG
	_fog_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_fog_env.ambient_light_color = Color("b4caff")
	_fog_env.ambient_light_energy = 0.66
	_fog_env.fog_enabled = true
	_fog_env.fog_light_color = FOG
	_fog_env.fog_density = FOG_DENSITIES[0]
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-58, 32, 0)
	_sun.light_color = Color("dbe6ff")
	_sun.light_energy = SUN_ENERGIES[0]
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 34.0
	add_child(_sun)
	_outdoors = Node3D.new()
	_outdoors.name = "Outdoors"
	add_child(_outdoors)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 2.4, EXIT_Z)
	_lamp.light_color = Color("ffe6b0")
	_lamp.light_energy = LAMP_ENERGIES[0]
	_lamp.omni_range = 9.0
	_outdoors.add_child(_lamp)
	_box(_outdoors, Vector3(13, 0.18, 37), Vector3(0, -0.1, -13), Color("293a49"))
	_box(_outdoors, Vector3(5.1, 0.05, 34), Vector3(0, -0.02, -13), Color("53606c"))
	for i in 13:
		for side in [-1.0, 1.0]:
			var z := 2.0 - i * 2.7
			var x: float = side * (3.3 + fposmod(i * 0.83, 1.4))
			var tree := _box(_outdoors, Vector3(0.32, 4.0 + i % 3 * 0.6, 0.39), Vector3(x, 1.9, z), Color("232d3d"))
			tree.rotation.z = side * sin(float(i)) * 0.12
			_sphere(_outdoors, Vector3(1.4, 1.1, 1.3), Vector3(x, 3.96, z), Color("293847"))
			_forest_trees += 1
			if i % 3 == 0:
				_box(_outdoors, Vector3(0.12, 0.82, 0.12), Vector3(side * 2.48, 0.41, z), Color("5e777e"))
				_box(_outdoors, Vector3(0.17, 0.12, 0.17), Vector3(side * 2.48, 0.85, z), Color("d9b290"), true)
	_box(_outdoors, Vector3(2.5, 0.12, 1.6), Vector3(0, 0.05, EXIT_Z), Color("c8ebd7"), true)
	for x in [-0.95, 0.95]:
		_box(_outdoors, Vector3(0.18, 2.3, 0.22), Vector3(x, 1.15, EXIT_Z), Color("709887"), true)
	_box(_outdoors, Vector3(2.1, 0.18, 0.22), Vector3(0, 2.3, EXIT_Z), Color("c8ebd7"), true)
	_dress_forest()
	_woman = _person(1.0, Color("5c9a97"), Color("332344"))
	_child = _person(0.71, Color("e4ac62"), Color("644650"))
	for i in MAX_SHADOWS:
		var shadow := Node3D.new()
		shadow.name = "Shadow%d" % i
		_outdoors.add_child(shadow)
		_creature_body.append(_sphere(shadow, Vector3(0.78, 1.38, 0.64), Vector3(0, 0.85, 0), Color("1c2234")).material_override as StandardMaterial3D)
		_creature_body.append(_sphere(shadow, Vector3(0.53, 0.48, 0.49), Vector3(0, 1.53, 0), Color("151b2d")).material_override as StandardMaterial3D)
		for side in [-1.0, 1.0]:
			_creature_eyes.append(_sphere(shadow, Vector3(0.085, 0.068, 0.055), Vector3(side * 0.105, 1.55, 0.22), Color("acbbda"), true).material_override as StandardMaterial3D)
			_creature_wisps.append(_sphere(shadow, Vector3(0.39, 0.62, 0.58), Vector3(side * 0.27, 0.37, 0), Color(0.12, 0.15, 0.23, 0.36)).material_override as StandardMaterial3D)
		_shadows.append(shadow)
	_shadow_aim.resize(MAX_SHADOWS)
	_shadow_mark.resize(MAX_SHADOWS)
	_shadow_roam.resize(MAX_SHADOWS)
	_rng.randomize()
	_build_refuge()
	_apply_level()
	_voice.volume_db = -10
	_air.volume_db = -19
	var breeze := AIR.duplicate() as AudioStreamWAV
	breeze.loop_mode = AudioStreamWAV.LOOP_FORWARD
	breeze.loop_end = 52920
	_air.stream = breeze
	add_child(_voice)
	add_child(_air)
	hide()


# --- Public API -------------------------------------------------------------------

func start(camera: Camera3D) -> void:
	_camera = camera
	if is_instance_valid(_camera):
		_camera.environment = _fog_env
	_time = 0.0
	_tries = 0
	_level = 1
	_bond = 0
	_phase = &"walk"
	_ending = false
	_ending_time = 0.0
	_caught = false
	_caught_time = 0.0
	_reset_kit()
	_show_outdoors()
	_refresh_tokens()
	_apply_level()
	_reset_positions()
	if _seed_locked:
		_rng.seed = _locked_seed
	_roll_shadow_habits()
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_voice.bus = bus
	_air.bus = bus
	_air.volume_db = -19
	_air.play()
	show()
	step(0.0, Vector2.ZERO)


func restart() -> void:
	start(_camera)


func stop() -> void:
	_air.stop()
	_voice.stop()
	if is_instance_valid(_camera):
		_camera.environment = null
	hide()


func set_seed(seed_value: int) -> void:
	_seed_locked = true
	_locked_seed = seed_value
	_rng.seed = seed_value


func get_habit_rolls() -> int:
	return _habit_rolls


func status() -> String:
	if not result.is_empty():
		return "%s · Nivel %d/%d · R para reintentar" % [result, _level, LEVELS]
	if _ending:
		return "Final · La niebla se abre"
	if _caught:
		return "La sombra te agarra"
	if is_camp():
		return "Refugio · Vínculo %d/%d · %s" % [_bond, BOND_CAP, _refuge_hint()]
	return "Nivel %d/%d · Sombras %d · Farol a %d m · Intentos %d" % [
		_level, LEVELS, _active_shadows, maxi(0, ceili(_woman.position.z - EXIT_Z)), _tries + 1]


func step(delta: float, direction: Vector2) -> void:
	if not result.is_empty():
		return
	delta = minf(delta, 0.04)
	_time += delta
	if _ending:
		_step_ending(delta)
	elif _caught:
		_step_caught(delta)
	elif is_camp():
		_step_refuge(delta, direction)
	else:
		_step_walk(delta, direction)


func get_level() -> int:
	return _level


func get_active_shadows() -> int:
	return _active_shadows


## How fast creatures sweep the path. Rises with the level, before the bond slowdown.
func get_shadow_pace() -> float:
	return SHADOW_PACE[clampi(_level - 1, 0, LEVELS - 1)]


func get_forest_tree_count() -> int:
	return _forest_trees


func get_fog_bank_count() -> int:
	return _fog_banks


func get_fog_density() -> float:
	return _fog_env.fog_density


func get_bond() -> int:
	return _bond


func is_ending() -> bool:
	return _ending


func is_caught() -> bool:
	return _caught


func is_camp() -> bool:
	return _phase == &"refuge"


func is_carrying() -> bool:
	return _holding


func placed_parts() -> int:
	var total := 0
	for flag in _part_set:
		total += int(flag)
	return total


func part_position(index: int) -> Vector3:
	return _part_home[clampi(index, 0, _part_home.size() - 1)]


func gift_position() -> Vector3:
	return GIFT_HOME


func refuge_exit() -> Vector3:
	return REFUGE_EXIT


## How close a shadow must be to catch the woman or the child. Bond shrinks it.
func get_shadow_reach() -> float:
	return SHADOW_REACH - float(_relief()) * BOND_REACH_STEP


## How hard the shadows chase. Bond 0 is 1; bond 3 is under half.
func get_shadow_chase() -> float:
	return maxf(0.46, 1.0 - float(_relief()) * BOND_CHASE_STEP)


## Body opacity of the creatures. Bond 0 is only a slight shadow.
func get_creature_alpha() -> float:
	if _creature_body.is_empty():
		return 1.0
	return _creature_body[0].albedo_color.a


## Eye glow, from hidden at bond 0 to fully lit at bond 3.
func get_creature_eye_alpha() -> float:
	if _creature_eyes.is_empty():
		return 1.0
	return _creature_eyes[0].emission_energy_multiplier


func get_child_follow() -> Vector3:
	return _child_follow_offset()


# --- Levels -----------------------------------------------------------------------

func _clear_level() -> void:
	_play(CLEAR)
	if _level >= LEVELS:
		_begin_ending()
		return
	_open_refuge()


func _apply_level() -> void:
	var index := clampi(_level - 1, 0, LEVELS - 1)
	var relief := _relief()
	_active_shadows = SHADOW_COUNTS[index]
	for i in MAX_SHADOWS:
		_shadows[i].visible = i < _active_shadows
	_fog_env.fog_enabled = true
	_fog_env.background_color = FOG
	_fog_env.fog_light_color = FOG
	_fog_env.ambient_light_color = Color("b4caff")
	_fog_env.fog_density = maxf(0.03, FOG_DENSITIES[index] - float(relief) * BOND_FOG_RELIEF)
	_fog_env.ambient_light_energy = AMBIENT_ENERGIES[index]
	_sun.light_color = Color("dbe6ff")
	_sun.light_energy = SUN_ENERGIES[index]
	_lamp.light_energy = LAMP_ENERGIES[index]
	_reveal_creatures()


## Level 1 keeps a wide gap. Later levels pack every shadow onto the same path,
## so the extra enemies are encounters, not an empty walk to the lamp.
func _shadow_z(index: int) -> float:
	var count := maxi(_active_shadows, 2)
	var gap := SHADOW_LANE_GAP
	var end := SHADOW_LANE_START - gap * float(count - 1)
	if end < SHADOW_LANE_END:
		gap = (SHADOW_LANE_START - SHADOW_LANE_END) / float(count - 1)
	return SHADOW_LANE_START - gap * float(index)


## Each shadow keeps one habit for the run: 0 chases, 1 wanders its lane.
func _roll_shadow_habits() -> void:
	_habit_rolls += 1
	for i in MAX_SHADOWS:
		_shadow_roam[i] = 1 if _rng.randf() < 0.5 else 0
		_shadow_mark[i] = _rng.randf_range(-1.9, 1.9)


func _reset_positions() -> void:
	result = ""
	_woman.position = Vector3.ZERO
	_child.position = _child_follow_offset()
	_woman.scale = Vector3.ONE * WOMAN_SCALE
	_child.scale = Vector3.ONE * CHILD_SCALE
	_woman.rotation.z = 0.0
	_child.rotation.z = 0.0
	for i in MAX_SHADOWS:
		_shadows[i].position = Vector3(0, 0, _shadow_z(i))
		_shadows[i].scale = Vector3.ONE
		_shadow_aim[i] = 0.0


func _step_walk(delta: float, direction: Vector2) -> void:
	_move_pair(delta, direction)
	var caught := _move_shadows(delta)
	_frame_camera()
	if _woman.position.z < EXIT_Z + 0.2 and _child.position.z < EXIT_Z + 1.25:
		_clear_level()
		return
	if caught >= 0:
		_begin_catch(caught)


func _step_refuge(delta: float, direction: Vector2) -> void:
	_woman.position += Vector3(direction.x, 0, direction.y) * delta * 3.8
	_clamp_refuge()
	if direction.length_squared() > 0.01:
		_woman.rotation.y = lerp_angle(_woman.rotation.y, atan2(-direction.x, -direction.y), delta * 9.0)
	var toward := _woman.position - _child.position
	if toward.length_squared() > 0.04:
		_child.rotation.y = lerp_angle(_child.rotation.y, atan2(-toward.x, -toward.z), delta * 6.0)
	_woman.get_node("Body").position.y = absf(sin(_time * 15.0)) * direction.length() * 0.055
	_child.get_node("Body").position.y = absf(sin(_time * 3.0)) * 0.02
	if _holding:
		if _woman.global_position.distance_to(_child.global_position) <= CHILD_REACH:
			_give_gift()
	elif _built:
		if _woman.global_position.distance_to(_gift.global_position) <= GIFT_REACH:
			_take_gift()
	else:
		_try_fit_part()
	_frame_camera()
	var at_door := absf(_woman.position.x - REFUGE_X) < 0.8 and _woman.position.z < REFUGE_EXIT.z + 0.15
	if at_door:
		_leave_refuge()


func _move_pair(delta: float, direction: Vector2) -> void:
	_woman.position += Vector3(direction.x, 0, direction.y) * delta * 3.8
	_woman.position.x = clampf(_woman.position.x, -2.3, 2.3)
	_woman.position.z = clampf(_woman.position.z, EXIT_Z - 0.7, 1.0)
	var speed := 4.1 + float(_relief()) * 0.7
	_child.position = _child.position.move_toward(_woman.position + _child_follow_offset(), delta * speed)
	if direction.length_squared() > 0.01:
		_woman.rotation.y = lerp_angle(_woman.rotation.y, atan2(-direction.x, -direction.y), delta * 9.0)
	_child.rotation.y = _woman.rotation.y
	_woman.get_node("Body").position.y = absf(sin(_time * 15.0)) * direction.length() * 0.055
	_child.get_node("Body").position.y = absf(sin(_time * 17.0 + 1.5)) * direction.length() * 0.045


## Chasers slide toward the woman's line and lunge near their lane. Wanderers
## ignore her and walk to random points on that same lane. Either one still grabs
## on contact. The habit is chosen once per run.
func _move_shadows(delta: float) -> int:
	var level_index := clampi(_level - 1, 0, LEVELS - 1)
	var chase := get_shadow_chase()
	var aim_speed := (1.35 + float(level_index) * 0.24) * get_shadow_pace() * chase
	var reach := get_shadow_reach()
	var caught := -1
	var closest := reach
	for i in _active_shadows:
		var shadow := _shadows[i]
		var lane_z := _shadow_z(i)
		if _shadow_roam[i] == 1:
			if absf(_shadow_aim[i] - _shadow_mark[i]) < 0.18:
				_shadow_mark[i] = _rng.randf_range(-1.9, 1.9)
			_shadow_aim[i] = move_toward(_shadow_aim[i], _shadow_mark[i], delta * aim_speed)
		else:
			var along := absf(_woman.position.z - lane_z)
			var lure := aim_speed
			if along < 1.8:
				lure *= 1.0 + (1.8 - along) * 0.28 * chase
			_shadow_aim[i] = move_toward(_shadow_aim[i], _woman.position.x, delta * lure)
		var weave := sin(_time * (1.4 + float(level_index) * 0.35) * get_shadow_pace() + float(i) * 2.21) * 0.22
		shadow.position.x = clampf(_shadow_aim[i] + weave, -2.35, 2.35)
		shadow.position.z = lane_z
		shadow.position.y = sin(_time * 2.4 + float(i)) * 0.08
		var gap := minf(shadow.position.distance_to(_woman.position), shadow.position.distance_to(_child.position))
		if gap < closest:
			closest = gap
			caught = i
	return caught


func _begin_catch(index: int) -> void:
	_caught = true
	_caught_time = 0.0
	_caught_index = index
	_caught_at = _woman.position
	_tries += 1
	_play(HIT)


func _step_caught(delta: float) -> void:
	_caught_time += delta
	var bite := _caught_blend()
	var shadow := _shadows[_caught_index]
	shadow.position = shadow.position.move_toward(_caught_at, delta * 7.0)
	shadow.scale = Vector3.ONE * lerpf(1.0, 1.9, bite)
	var sink := _caught_at + Vector3(0.0, -0.62 * bite, 0.0)
	_woman.position = _woman.position.move_toward(sink, delta * 5.0)
	_woman.scale = Vector3.ONE * lerpf(WOMAN_SCALE, 0.06, bite)
	_woman.rotation.z = lerpf(0.0, 0.55, bite)
	_child.position = _child.position.move_toward(_caught_at, delta * 3.4)
	_child.scale = Vector3.ONE * lerpf(CHILD_SCALE, 0.1, bite)
	if is_instance_valid(_camera):
		_camera.position = _caught_at + Vector3(0.35, lerpf(2.4, 1.35, bite), lerpf(2.8, 1.5, bite))
		_camera.look_at(_caught_at + Vector3(0.0, 0.7, 0.0))
	if _caught_time < CAUGHT_SECONDS:
		return
	_caught = false
	_reset_positions()


func _caught_blend() -> float:
	var t := clampf(_caught_time / CAUGHT_SECONDS, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _begin_ending() -> void:
	_ending = true
	_ending_time = 0.0
	_ending_fog = _fog_env.fog_density
	_ending_ambient = _fog_env.ambient_light_energy
	_ending_sun = _sun.light_energy
	_ending_lamp = _lamp.light_energy


func _step_ending(delta: float) -> void:
	_ending_time += delta
	var blend := _ending_blend()
	_fog_env.fog_density = lerpf(_ending_fog, 0.012, blend)
	_fog_env.background_color = FOG.lerp(Color("f3e2c4"), blend)
	_fog_env.fog_light_color = FOG.lerp(Color("f7e7c8"), blend)
	_fog_env.ambient_light_color = Color("b4caff").lerp(Color("ffe7c4"), blend)
	_fog_env.ambient_light_energy = lerpf(_ending_ambient, 1.2, blend)
	_sun.light_color = Color("dbe6ff").lerp(Color("ffe0b0"), blend)
	_sun.light_energy = lerpf(_ending_sun, 1.45, blend)
	_lamp.light_energy = lerpf(_ending_lamp, 4.4, blend)
	_air.volume_db = lerpf(-19.0, -40.0, blend)
	var sink := blend * blend
	for i in _active_shadows:
		var shadow := _shadows[i]
		shadow.position.y = lerpf(0.0, -1.6, sink)
		shadow.scale = Vector3.ONE * (1.0 - sink)
	var goal := Vector3(0.0, 0.0, EXIT_Z - 1.55)
	_woman.position = _woman.position.move_toward(goal, delta * 0.95)
	_woman.rotation.y = lerp_angle(_woman.rotation.y, 0.0, delta * 4.0)
	var beside := _woman.position + Vector3(0.32, 0.0, 0.42)
	_child.position = _child.position.move_toward(beside, delta * 1.15)
	_child.rotation.y = lerp_angle(_child.rotation.y, 0.0, delta * 4.0)
	_woman.get_node("Body").position.y = absf(sin(_time * 8.0)) * 0.04
	_child.get_node("Body").position.y = absf(sin(_time * 8.0 + 0.6)) * 0.03
	if is_instance_valid(_camera):
		_camera.position = _woman.position + Vector3(0.0, lerpf(3.2, 5.6, blend), lerpf(4.2, 7.4, blend))
		_camera.look_at(_woman.position + Vector3(0.0, 1.05, -1.4))
	if _ending_time >= ENDING_SECONDS:
		for i in _active_shadows:
			_shadows[i].hide()
		_ending = false
		result = "Salieron de la niebla"


func _ending_blend() -> float:
	var t := clampf(_ending_time / ENDING_SECONDS, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _frame_camera() -> void:
	if not is_instance_valid(_camera):
		return
	_camera.position = _woman.position + Vector3(0, 3.2, 4.2)
	_camera.look_at(_woman.position + Vector3(0, 0.72, -2.7))


func _relief() -> int:
	return mini(_bond, BOND_CAP)


func _reveal_creatures() -> void:
	var step := _relief()
	_paint_creatures(_creature_body, CREATURE_BODY_ALPHA[step], -1.0)
	_paint_creatures(_creature_eyes, CREATURE_EYE_ALPHA[step], CREATURE_EYE_ALPHA[step])
	_paint_creatures(_creature_wisps, CREATURE_WISP_ALPHA[step], -1.0)


func _paint_creatures(mats: Array[StandardMaterial3D], alpha: float, glow: float) -> void:
	for mat in mats:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var color := mat.albedo_color
		color.a = alpha
		mat.albedo_color = color
		if glow >= 0.0 and mat.emission_enabled:
			mat.emission_energy_multiplier = glow


func _child_follow_offset() -> Vector3:
	var relief := float(_relief())
	return Vector3(0.43 - relief * 0.1, 0.0, 0.78 - relief * 0.16)


func _refuge_hint() -> String:
	if _holding:
		return "Dáselo al niño"
	if _given:
		return "A la puerta"
	if _built:
		return "Lleva el %s" % _toy_name()
	return "Arma el %s %d/3" % [_toy_name(), placed_parts()]


func _open_refuge() -> void:
	_phase = &"refuge"
	_reset_kit()
	_outdoors.hide()
	_sun.hide()
	_refuge.show()
	_fog_env.fog_enabled = false
	_fog_env.background_color = Color("2c211c")
	_fog_env.ambient_light_color = Color("ffd2a8")
	_fog_env.ambient_light_energy = 0.95
	_woman.position = REFUGE_WOMAN
	_child.position = REFUGE_CHILD
	_child.rotation.y = 0.4


func _leave_refuge() -> void:
	_phase = &"walk"
	_reset_kit()
	_show_outdoors()
	_level += 1
	_apply_level()
	_reset_positions()


func _show_outdoors() -> void:
	if _refuge != null:
		_refuge.hide()
	if _outdoors != null:
		_outdoors.show()
	if _sun != null:
		_sun.show()


func _clamp_refuge() -> void:
	_woman.position.x = clampf(_woman.position.x, REFUGE_X - 2.3, REFUGE_X + 2.3)
	var in_door := absf(_woman.position.x - REFUGE_X) < 0.8
	var z_min := REFUGE_EXIT.z - 0.05 if in_door else -1.55
	_woman.position.z = clampf(_woman.position.z, z_min, 2.15)


func _try_fit_part() -> void:
	var best := -1
	var best_distance := PART_REACH
	for i in _parts.size():
		if _part_set[i] == 1:
			continue
		var distance := _parts[i].global_position.distance_to(_woman.global_position)
		if distance < best_distance:
			best = i
			best_distance = distance
	if best < 0:
		return
	_part_set[best] = 1
	_parts[best].position = PART_SLOTS[best]
	_play(FOUND)
	if placed_parts() < _parts.size():
		return
	for part in _parts:
		part.hide()
	_built = true
	_gift.position = GIFT_HOME
	_gift.show()
	_play(CLEAR)


func _take_gift() -> void:
	_holding = true
	_gift.reparent(_woman)
	_gift.position = Vector3(0.22, 0.9, 0.16)
	_gift.rotation = Vector3.ZERO


func _give_gift() -> void:
	_holding = false
	_given = true
	_gift.reparent(_child)
	_gift.position = Vector3(0.12, 0.82, 0.2)
	_gift.rotation = Vector3.ZERO
	if _bond < BOND_CAP:
		_bond += 1
		_refresh_tokens()
	_play(CLEAR)


func _reset_kit() -> void:
	_holding = false
	_built = false
	_given = false
	if _part_set.size() != _parts.size():
		return
	for i in _parts.size():
		var part := _parts[i]
		if part.get_parent() != _refuge:
			part.reparent(_refuge)
		part.position = _part_home[i]
		part.rotation = Vector3.ZERO
		part.show()
		_part_set[i] = 0
	_choose_toy()


func _refresh_tokens() -> void:
	for i in _tokens.size():
		_tokens[i].visible = i < _bond


func _toy_name() -> String:
	return "osito" if _gift == _bear else "carro"


## Even bond visits build the bear. Odd visits build the car.
func _choose_toy() -> void:
	if _bear == null or _car == null:
		return
	_park_toy(_bear)
	_park_toy(_car)
	_gift = _bear if _bond % 2 == 0 else _car
	var colors: Array[Color] = BEAR_PART_COLORS if _gift == _bear else CAR_PART_COLORS
	for i in _parts.size():
		var mat := _parts[i].material_override as StandardMaterial3D
		mat.albedo_color = colors[i]
		if mat.emission_enabled:
			mat.emission = colors[i]


func _park_toy(toy: Node3D) -> void:
	if toy.get_parent() != _refuge:
		toy.reparent(_refuge)
	toy.position = GIFT_HOME
	toy.rotation = Vector3.ZERO
	toy.hide()


func _build_bear() -> Node3D:
	var toy := Node3D.new()
	toy.name = "Bear"
	_refuge.add_child(toy)
	var fur := Color("8b5a3c")
	var belly := Color("f0d0ae")
	var nose := Color("3a2a28")
	_sphere(toy, Vector3(0.26, 0.24, 0.22), Vector3(0, 0.14, 0), fur)
	_sphere(toy, Vector3(0.16, 0.15, 0.1), Vector3(0, 0.12, 0.08), belly)
	_sphere(toy, Vector3(0.2, 0.19, 0.18), Vector3(0, 0.32, 0.01), fur)
	_sphere(toy, Vector3(0.08, 0.08, 0.05), Vector3(-0.09, 0.42, 0), fur)
	_sphere(toy, Vector3(0.08, 0.08, 0.05), Vector3(0.09, 0.42, 0), fur)
	_sphere(toy, Vector3(0.09, 0.07, 0.08), Vector3(0, 0.29, 0.09), belly)
	_sphere(toy, Vector3(0.04, 0.035, 0.04), Vector3(0, 0.3, 0.13), nose)
	_sphere(toy, Vector3(0.035, 0.035, 0.03), Vector3(-0.05, 0.35, 0.08), nose)
	_sphere(toy, Vector3(0.035, 0.035, 0.03), Vector3(0.05, 0.35, 0.08), nose)
	_sphere(toy, Vector3(0.1, 0.14, 0.1), Vector3(-0.16, 0.16, 0), fur)
	_sphere(toy, Vector3(0.1, 0.14, 0.1), Vector3(0.16, 0.16, 0), fur)
	_sphere(toy, Vector3(0.1, 0.1, 0.1), Vector3(-0.07, 0.04, 0.02), fur)
	_sphere(toy, Vector3(0.1, 0.1, 0.1), Vector3(0.07, 0.04, 0.02), fur)
	_box(toy, Vector3(0.09, 0.06, 0.04), Vector3(0, 0.23, 0.09), Color("c23b3b"))
	toy.position = GIFT_HOME
	toy.hide()
	return toy


func _build_car() -> Node3D:
	var toy := Node3D.new()
	toy.name = "Car"
	_refuge.add_child(toy)
	var paint := Color("d64545")
	_box(toy, Vector3(0.46, 0.1, 0.22), Vector3(0, 0.1, 0), paint)
	_box(toy, Vector3(0.2, 0.1, 0.16), Vector3(-0.02, 0.18, 0), Color("d5e6f2"))
	_box(toy, Vector3(0.1, 0.04, 0.2), Vector3(0.2, 0.12, 0), Color("f2d36b"))
	for side in [-1.0, 1.0]:
		for axle in [-0.14, 0.14]:
			_sphere(toy, Vector3(0.09, 0.09, 0.09), Vector3(axle, 0.05, side * 0.1), Color("1a1a1a"))
	_sphere(toy, Vector3(0.04, 0.04, 0.03), Vector3(0.22, 0.12, 0.07), Color("ffe08a"), true)
	_sphere(toy, Vector3(0.04, 0.04, 0.03), Vector3(0.22, 0.12, -0.07), Color("ffe08a"), true)
	toy.position = GIFT_HOME
	toy.hide()
	return toy


func _build_refuge() -> void:
	_refuge = Node3D.new()
	_refuge.name = "Refuge"
	add_child(_refuge)
	_hearth = OmniLight3D.new()
	_hearth.position = Vector3(REFUGE_X, 2.15, 0.2)
	_hearth.light_color = Color("ffc58a")
	_hearth.light_energy = 1.5
	_hearth.omni_range = 8.0
	_refuge.add_child(_hearth)
	_box(_refuge, Vector3(5.4, 0.14, 5.6), Vector3(REFUGE_X, -0.07, 0.15), Color("6b4630"))
	_box(_refuge, Vector3(2.4, 0.04, 1.7), Vector3(REFUGE_X, 0.02, 0.35), Color("8d3d3a"))
	_box(_refuge, Vector3(0.18, 2.35, 5.6), Vector3(REFUGE_X - 2.7, 1.16, 0.15), Color("4e4038"))
	_box(_refuge, Vector3(0.18, 2.35, 5.6), Vector3(REFUGE_X + 2.7, 1.16, 0.15), Color("4e4038"))
	_box(_refuge, Vector3(1.9, 2.35, 0.16), Vector3(REFUGE_X - 1.75, 1.16, -2.55), Color("4e4038"))
	_box(_refuge, Vector3(1.9, 2.35, 0.16), Vector3(REFUGE_X + 1.75, 1.16, -2.55), Color("4e4038"))
	_box(_refuge, Vector3(1.5, 0.16, 0.18), Vector3(REFUGE_X, 2.15, -2.55), Color("d7c4a3"), true)
	_box(_refuge, Vector3(0.14, 2.2, 0.14), Vector3(REFUGE_X - 0.72, 1.1, -2.55), Color("d7c4a3"), true)
	_box(_refuge, Vector3(0.14, 2.2, 0.14), Vector3(REFUGE_X + 0.72, 1.1, -2.55), Color("d7c4a3"), true)
	_box(_refuge, Vector3(1.15, 0.22, 1.9), Vector3(26.35, 0.16, 1.15), Color("c4b09a"))
	_box(_refuge, Vector3(1.25, 0.1, 2.0), Vector3(26.35, 0.28, 1.15), Color("8d3d3a"))
	_box(_refuge, Vector3(1.35, 0.42, 0.62), Vector3(REFUGE_X, 0.28, -0.55), Color("5c4030"))
	_box(_refuge, Vector3(0.9, 0.7, 0.28), Vector3(REFUGE_X + 2.35, 0.7, -0.4), Color("3d312b"))
	_box(_refuge, Vector3(0.16, 0.16, 0.16), Vector3(REFUGE_X + 2.35, 1.15, -0.4), Color("e4ac62"), true)
	_part_set.resize(PART_SPOTS.size())
	for i in PART_SPOTS.size():
		var size := Vector3(0.16, 0.28, 0.12) if i == 1 else Vector3(0.28, 0.14, 0.22)
		var part := _box(_refuge, size, PART_SPOTS[i], BEAR_PART_COLORS[i], true)
		part.name = "Part%d" % i
		_parts.append(part)
		_part_home.append(PART_SPOTS[i])
	_bear = _build_bear()
	_car = _build_car()
	_choose_toy()
	for i in BOND_CAP:
		var token := _sphere(_child, Vector3(0.07, 0.07, 0.07), Vector3(-0.12 + float(i) * 0.12, 1.38, 0.12), Color("ffe6b0"), true)
		token.visible = false
		_tokens.append(token)
	_refuge.hide()


# --- Build ------------------------------------------------------------------------

func _dress_forest() -> void:
	for i in 18:
		var z := 5.0 - float(i) * 1.9
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := side * (4.8 + fposmod(float(i) * 0.73, 2.1))
		_dead_tree(Vector3(x, 0.0, z), 3.2 + float(i % 4) * 0.45, side * 0.16)
	for i in 10:
		var z := 2.4 - float(i) * 3.0
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (2.9 + fposmod(float(i) * 0.37, 0.55))
		_dead_tree(Vector3(x, 0.0, z), 2.3 + float(i % 3) * 0.35, side * 0.28)
	for i in 8:
		var z := 3.0 - float(i) * 3.8
		var side := 1.0 if i % 2 == 0 else -1.0
		_box(_outdoors, Vector3(0.7, 0.28, 0.55), Vector3(side * 3.6, 0.12, z), Color("1a1816"))
		_box(_outdoors, Vector3(0.45, 0.22, 0.4), Vector3(side * 5.4, 0.1, z - 0.8), Color("141210"))
		if i % 2 == 0:
			var log := _box(_outdoors, Vector3(1.6, 0.22, 0.22), Vector3(side * 3.9, 0.16, z + 1.1), Color("2a211c"))
			log.rotation.y = side * 0.6
			log.rotation.z = 1.2
	for i in 16:
		var z := 6.0 - float(i) * 2.15
		var side := 1.0 if i % 2 == 0 else -1.0
		var edge := 2.15 + fposmod(float(i) * 0.47, 1.3)
		_fog_bank(Vector3(side * edge, 0.35 + float(i % 3) * 0.22, z), Vector3(2.4, 0.55, 1.6), Color(0.62, 0.68, 0.74, 0.2))
		if i % 2 == 0:
			_fog_bank(Vector3(side * (5.2 + float(i % 3) * 0.4), 1.1, z - 0.6), Vector3(3.2, 1.4, 2.2), Color(0.5, 0.56, 0.64, 0.16))


func _dead_tree(at: Vector3, height: float, lean: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.z = lean
	_outdoors.add_child(root)
	_box(root, Vector3(0.2, height, 0.16), Vector3(0, height * 0.5, 0), Color("1a1614"))
	var left := _box(root, Vector3(height * 0.34, 0.06, 0.05), Vector3(height * 0.12, height * 0.72, 0), Color("241c18"))
	left.rotation.z = 0.7
	var right := _box(root, Vector3(height * 0.28, 0.05, 0.05), Vector3(-height * 0.08, height * 0.86, 0.04), Color("2a211c"))
	right.rotation.z = -0.85
	if height > 3.0:
		var crown := _box(root, Vector3(0.5, 0.05, 0.05), Vector3(0.08, height * 0.96, -0.04), Color("14110f"))
		crown.rotation.z = 0.25
	_forest_trees += 1


func _fog_bank(at: Vector3, size: Vector3, shade: Color) -> void:
	_sphere(_outdoors, size, at, shade)
	_fog_banks += 1


func _person(height: float, coat: Color, hair: Color) -> Node3D:
	var person := Node3D.new()
	add_child(person)
	person.scale = Vector3.ONE * height
	var body := Node3D.new()
	body.name = "Body"
	person.add_child(body)
	for side in [-1.0, 1.0]:
		_box(body, Vector3(0.14, 0.45, 0.18), Vector3(side * 0.10, 0.23, 0), Color("303641"))
		_box(body, Vector3(0.12, 0.46, 0.14), Vector3(side * 0.23, 0.69, 0), coat.darkened(0.07))
	_box(body, Vector3(0.38, 0.55, 0.26), Vector3(0, 0.7, 0), coat)
	_sphere(body, Vector3(0.31, 0.32, 0.29), Vector3(0, 1.12, 0), Color("cf9e81"))
	_sphere(body, Vector3(0.33, 0.31, 0.31), Vector3(0, 1.19, 0.041), hair)
	if height > 0.9:
		_sphere(body, Vector3(0.14, 0.21, 0.12), Vector3(0, 1.22, 0.19), hair)
	return person


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(parent, mesh, Vector3.ONE, at, color, glow)


func _sphere(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 9
	mesh.rings = 5
	return _shape(parent, mesh, size, at, color, glow)


func _shape(parent: Node3D, mesh: Mesh, size: Vector3, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	node.material_override = mat
	parent.add_child(node)
	return node


func _play(stream: AudioStream) -> void:
	_voice.stream = stream
	_voice.play()
