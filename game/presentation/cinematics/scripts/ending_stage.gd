extends Node3D
## Low-poly 3D sets of the ending (#139), in the same style as the title-menu room:
## built at runtime from Godot primitives (BoxMesh, CylinderMesh, SphereMesh,
## Label3D), flat saturated colors from the palette, warm breathing lights,
## flickering screens, soft dust and a camera that moves slowly on every shot.
## No external art. Internal to cinematics/: EndingSequence calls play_set() on
## every beat; tests read the query methods at the bottom.
##
## Each set is built the first time it is shown and kept (hidden) afterwards, so
## only the active set renders. Every person is a low-poly figure (legs, torso,
## head, two-segment arms). The protagonist keeps the same look in every shot
## (orange hoodie, dark messy hair, black glasses) and wears the green apron at D2.

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")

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
const APRON := Color(0.15, 0.62, 0.33)
const APRON_DARK := Color(0.1, 0.42, 0.24)
const ERROR_RED := Palette.STRESS_CRITICAL
const WINDOW_OFF := Color(0.07, 0.08, 0.2)

## The protagonist, the same in every shot.
const HERO_LOOK := {
	"skin": Color(0.86, 0.62, 0.45), "hair": Color(0.17, 0.1, 0.07), "shirt": Color(0.96, 0.5, 0.15),
	"pants": Color(0.2, 0.22, 0.42), "shoes": Color(0.95, 0.95, 0.98), "hair_style": 3,
	"glasses": true, "hoodie": true,
}

## Turns off camera movement, strong flicker and particles (GDD: limit intensities).
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		_apply_particles()
## Text of the shop sign at D2 (EndingSequence passes epilogue_location).
@export var location_label: String = "D2":
	set(value):
		location_label = value if not value.strip_edges().is_empty() else "D2"
		for label in _sign_labels:
			if is_instance_valid(label):
				label.text = location_label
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


func _ready() -> void:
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
	if not SETS.has(id):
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
	_apply_particles()
	set_process(true)
	_update(0.0)


## Hides every set and stops animating (the sequence is idle).
func stop() -> void:
	for key: StringName in _sets:
		(_sets[key] as Node3D).visible = false
	_set_id = &""
	_apply_particles()
	set_process(false)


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
## skin, hair, hoodie, glasses, apron.
func get_protagonist_look() -> Dictionary:
	if _set_id == &"":
		return {}
	for actor: Dictionary in _data[_set_id]["actors"]:
		if actor.get("hero", false):
			var look: Dictionary = actor["look"]
			return {"skin": look["skin"], "hair": look["hair"], "hoodie": look["shirt"],
				"glasses": look.get("glasses", false), "apron": look.get("apron", false)}
	return {}


## Current blink factor of screens and lamps (always 1.0 with reduce_motion).
func get_pulse_value() -> float:
	return _pulse


## True if the set on screen has particles emitting.
func is_emitting_particles() -> bool:
	if _set_id == &"":
		return false
	for particles: CPUParticles3D in _data[_set_id]["particles"]:
		if particles.emitting:
			return true
	return false


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	if node is Label3D:
		out.append((node as Label3D).text)
	for child in node.get_children():
		_collect_texts(child, out)


# --- Camera, environment, particles -------------------------------------------

func _place_camera(d: Dictionary, p: float) -> void:
	var shots: Array = d["shots"]
	var s: Dictionary = shots[mini(_shot, shots.size() - 1)]
	var k := 0.5 if reduce_motion else smoothstep(0.0, 1.0, p)
	var pos: Vector3 = (s["from"] as Vector3).lerp(s["to"], k)
	var look: Vector3 = (s["look_from"] as Vector3).lerp(s["look_to"], k)
	if not reduce_motion:
		pos += Vector3(sin(_t * 0.7) * 0.04, sin(_t * 1.1) * 0.025, cos(_t * 0.5) * 0.02) * handheld_amount
	_camera.fov = float(s.get("fov", 50.0))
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


func _apply_particles() -> void:
	for key: StringName in _data:
		for particles: CPUParticles3D in _data[key]["particles"]:
			particles.emitting = key == _set_id and not reduce_motion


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
	_d = {"actors": [], "particles": [], "shots": [], "env": {}}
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
	var logo_center := Vector3(1.65, 2.72, -3.8)
	var logo := _glow_cyl(0.8, 0.08, logo_center, Palette.CONTROL_TOWER_START, 1.3, 6, Vector3(90, 0, 0))
	_d["logo_mat"] = logo.material_override
	_cyl(0.6, 0.6, 0.1, logo_center + Vector3(0, 0, 0.02), Color(0.2, 0.08, 0.35), 6, Vector3(90, 0, 0))
	_text("A", logo_center + Vector3(0, 0.02, 0.09), 0.72, Palette.TEXT)
	_text("ADMIRIA", Vector3(1.65, 3.92, -3.83), 0.36, Palette.TEXT)
	var stamp := _node(_into, Vector3(1.65, 2.45, -3.62), Vector3(0, 0, -12))
	for edge: Array in [[Vector3(2.7, 0.07, 0.03), Vector3(0, 0.32, 0)], [Vector3(2.7, 0.07, 0.03), Vector3(0, -0.32, 0)],
			[Vector3(0.07, 0.7, 0.03), Vector3(-1.32, 0, 0)], [Vector3(0.07, 0.7, 0.03), Vector3(1.32, 0, 0)]]:
		_glow(edge[0], edge[1], ERROR_RED, 2.0, Vector3.ZERO, stamp)
	_box(Vector3(2.6, 0.58, 0.02), Vector3(0, 0, -0.02), Color(0.98, 0.93, 0.9), Vector3.ZERO, stamp)
	_text("DESTITUIDO", Vector3(0, 0, 0.03), 0.4, ERROR_RED, Vector3.ZERO, stamp)
	_d["stamp"] = stamp
	_into = outer
	# Anchor desk with a generic channel emblem (no words).
	var desk_color := Color(0.86, 0.26, 0.47)
	_box(Vector3(3.0, 1.0, 0.9), Vector3(0, 0.75, -0.55), desk_color)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.3, 1.0, 0.9), Vector3(side * 2.05, 0.75, -0.3), desk_color.darkened(0.12), Vector3(0, -side * 22.0, 0))
		_box(Vector3(1.4, 0.08, 1.05), Vector3(side * 2.05, 1.29, -0.35), Color(0.93, 0.9, 0.98), Vector3(0, -side * 22.0, 0))
	_box(Vector3(3.2, 0.08, 1.1), Vector3(0, 1.29, -0.6), Color(0.93, 0.9, 0.98))
	_glow(Vector3(3.0, 0.1, 0.02), Vector3(0, 1.05, -0.09), Palette.BRAND_YELLOW, 1.6)
	_glow_cyl(0.24, 0.04, Vector3(0, 0.62, -0.08), Palette.BRAND_YELLOW, 1.4, 12, Vector3(90, 0, 0))
	_cyl(0.13, 0.13, 0.05, Vector3(0, 0.62, -0.05), OUTLINE, 12, Vector3(90, 0, 0))
	_glow_cyl(0.06, 0.06, Vector3(0, 0.62, -0.02), ERROR_RED, 2.0, 10, Vector3(90, 0, 0))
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
	var anchor := _figure({"skin": Color(0.55, 0.35, 0.24), "hair": Color(0.08, 0.06, 0.06), "shirt": Color(0.2, 0.26, 0.6),
		"pants": Color(0.16, 0.16, 0.22), "shoes": OUTLINE, "hair_style": 0, "tie": Palette.BRAND_YELLOW, "collar": true},
		Vector3(0.4, 0.25, -1.3), -6.0, &"talk")
	_d["anchor"] = anchor
	_light(Vector3(0, 3.4, 2.2), LAMP, 2.0, 10.0)
	_light(Vector3(-4.0, 3.2, -2.6), Palette.CONTROL_TOWER_START, 1.6, 7.0)
	_light(Vector3(4.0, 3.2, -2.6), Palette.CONTROL_TOWER_END, 1.4, 7.0)
	_d["screen_light"] = _light(Vector3(0, 2.6, -3.0), Palette.BUTTON, 1.2, 5.0)
	_dust(Vector3(0, 2.4, -1.0), Vector3(5.0, 1.8, 2.5), Color(0.9, 0.85, 1.0, 0.4), 50)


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
			_desk(Vector3(-3.4 + col * 3.4, 0, -3.1 + row * 2.4), err)
	var red_lights: Array[OmniLight3D] = []
	for row in 2:
		red_lights.append(_light(Vector3(0, 1.4, -2.7 + row * 2.4), ERROR_RED, 1.1, 6.0))
	_d["red_lights"] = red_lights
	_d["ceiling_light"] = _light(Vector3(0.0, 3.5, 0.5), LAMP, 1.3, 9.0)
	_d["ceiling_mat"] = (_into.get_meta(&"ceiling_mats") as Array)[1]
	# People: seated behind the back row, standing in the aisle, the protagonist in front.
	_figure({"skin": Color(0.95, 0.78, 0.64), "hair": Color(0.55, 0.3, 0.12), "shirt": Color(0.27, 0.7, 0.72),
		"pants": Color(0.25, 0.22, 0.3), "hair_style": 1}, Vector3(-2.85, 0, -2.35), 196.0, &"seated_look", true)
	_figure({"skin": Color(0.48, 0.3, 0.2), "hair": Color(0.06, 0.05, 0.05), "shirt": Color(0.95, 0.42, 0.6),
		"pants": Color(0.2, 0.2, 0.3), "hair_style": 2}, Vector3(3.95, 0, -2.35), 196.0, &"seated_look", true)
	_figure({"skin": Color(0.74, 0.52, 0.36), "hair": Color(0.3, 0.18, 0.1), "shirt": Color(0.55, 0.36, 0.9),
		"pants": Color(0.18, 0.2, 0.36), "hair_style": 0}, Vector3(0.55, 0, 0.05), 200.0, &"seated_shrug", true)
	_figure({"skin": Color(0.9, 0.7, 0.55), "hair": Color(0.12, 0.08, 0.06), "shirt": Color(0.3, 0.55, 0.95),
		"pants": Color(0.22, 0.2, 0.28), "hair_style": 0, "scale": 1.04}, Vector3(-2.2, 0, 0.9), 28.0, &"crossed")
	_figure({"skin": Color(0.62, 0.42, 0.3), "hair": Color(0.85, 0.65, 0.3), "shirt": Color(0.98, 0.78, 0.25),
		"pants": Color(0.3, 0.25, 0.4), "hair_style": 1, "scale": 0.97}, Vector3(2.4, 0, 0.6), -32.0, &"hands_head")
	_figure(HERO_LOOK, Vector3(-0.5, 0, 1.9), -6.0, &"look")
	_dust(Vector3(0, 1.8, -1.0), Vector3(5.5, 1.5, 3.0), Color(1.0, 0.75, 0.75, 0.4), 45)


## S11, beat 2: nobody can program by hand. The protagonist at the keyboard.
func _build_no_code() -> void:
	_d["env"] = _env_of(Color(0.07, 0.05, 0.14), Color(0.48, 0.38, 0.75), 0.5, Color(0.22, 0.15, 0.42), 0.03)
	_d["shots"] = [_shot_of(Vector3(1.35, 1.75, 1.95), Vector3(0.95, 1.55, 1.4), Vector3(-0.1, 1.05, -0.35), Vector3(-0.1, 1.0, -0.3), 50.0)]
	_office_room(Color(0.33, 0.27, 0.5))
	# The protagonist's desk, monitor with an empty editor and a blinking caret.
	_box(Vector3(2.0, 0.07, 1.0), Vector3(0, 0.76, 0), Color(0.93, 0.9, 0.96))
	for x: float in [-0.9, 0.9]:
		_box(Vector3(0.06, 0.74, 0.9), Vector3(x, 0.37, 0), Color(0.42, 0.4, 0.5))
	_box(Vector3(0.12, 0.3, 0.12), Vector3(0, 0.93, -0.32), Color(0.1, 0.1, 0.13))
	_box(Vector3(1.2, 0.74, 0.06), Vector3(0, 1.32, -0.34), Color(0.08, 0.08, 0.11))
	_glow(Vector3(1.12, 0.66, 0.01), Vector3(0, 1.32, -0.305), Color(0.09, 0.07, 0.2), 1.2)
	_glow(Vector3(1.12, 0.06, 0.012), Vector3(0, 1.62, -0.3), Palette.CONTROL_TOWER_START, 1.4)
	for i in 8:
		_glow(Vector3(0.05, 0.03, 0.012), Vector3(-0.5, 1.53 - i * 0.07, -0.3), Palette.TEXT_MUTED, 0.6)
	var caret := _glow(Vector3(0.018, 0.055, 0.014), Vector3(-0.42, 1.53, -0.298), Palette.TEXT, 2.4)
	_d["caret"] = caret
	_box(Vector3(0.2, 0.2, 0.01), Vector3(0.46, 1.6, -0.3), Palette.BRAND_YELLOW, Vector3(0, 0, -6))
	_text("?", Vector3(0.46, 1.6, -0.293), 0.16, OUTLINE, Vector3(0, 0, -6), null, false)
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
	_light(Vector3(0.6, 1.15, -0.1), LAMP, 1.2, 2.6)
	_light(Vector3(0, 1.35, 0.1), Color(0.55, 0.45, 1.0), 1.1, 2.4)
	# Chair and the protagonist, seated, facing the screen.
	_box(Vector3(0.56, 0.08, 0.56), Vector3(0, 0.46, 0.62), Color(0.18, 0.14, 0.26))
	_box(Vector3(0.56, 0.7, 0.08), Vector3(0, 0.86, 0.92), Color(0.18, 0.14, 0.26), Vector3(8, 0, 0))
	_box(Vector3(0.07, 0.42, 0.07), Vector3(0, 0.22, 0.62), Color(0.1, 0.1, 0.12))
	_figure(HERO_LOOK, Vector3(0, 0, 0.6), 180.0, &"type_hesitate", true)
	var marks: Array[Label3D] = []
	for i in 3:
		marks.append(_text("?", Vector3(-0.3 + i * 0.28, 1.5, 0.55), 0.2 + 0.05 * (i % 2), Palette.BRAND_YELLOW, Vector3(0, 155, 0)))
	for mark in marks:
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_d["marks"] = marks
	# A colleague in the back, just as lost.
	_desk(Vector3(-2.4, 0, -2.6), _glow_mat(Color(0.09, 0.07, 0.2), 1.0))
	_figure({"skin": Color(0.6, 0.4, 0.28), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.3, 0.75, 0.55),
		"pants": Color(0.22, 0.2, 0.3), "hair_style": 2}, Vector3(-2.4, 0, -1.7), 160.0, &"hands_head")
	_dust(Vector3(0, 1.4, 0), Vector3(1.8, 0.8, 1.2), Color(0.85, 0.85, 1.0, 0.4), 30, 0.012)


## S11, beat 3: the three-floor building goes dark at night and closes.
func _build_building() -> void:
	_d["env"] = _env_of(Color(0.07, 0.08, 0.24), Color(0.32, 0.36, 0.75), 0.5, Color(0.12, 0.14, 0.34), 0.011)
	_d["shots"] = [_shot_of(Vector3(0.6, 1.7, 15.5), Vector3(0.0, 3.6, 18.5), Vector3(0, 4.4, -2.0), Vector3(0, 4.9, -2.0), 50.0)]
	_street_ground(Color(0.15, 0.14, 0.22), Color(0.38, 0.36, 0.48))
	_sky(true)
	# Company building: three floors with bands, windows that go dark one by one.
	_box(Vector3(8.4, 9.0, 5.0), Vector3(0, 4.5, -2.5), Color(0.4, 0.34, 0.62))
	for y: float in [3.0, 6.0, 9.0]:
		_box(Vector3(8.7, 0.22, 5.3), Vector3(0, y, -2.5), Color(0.3, 0.24, 0.48))
	_box(Vector3(3.4, 1.0, 0.25), Vector3(0, 9.8, -1.0), Color(0.16, 0.13, 0.24))
	for i in 3:
		_glow(Vector3(0.35, 0.3 + i * 0.2, 0.05), Vector3(-0.6 + i * 0.6, 9.55 + i * 0.1, -0.85), Palette.BUTTON, 1.2)
	var windows: Array[StandardMaterial3D] = []
	var slots: Array[Vector3] = []
	for x: float in [-3.1, -1.85, 1.85, 3.1]:
		slots.append(Vector3(x, 1.55, 0.03))
	for floor_y: float in [4.5, 7.5]:
		for i in 5:
			slots.append(Vector3(-3.2 + i * 1.6, floor_y, 0.03))
	for slot in slots:
		_box(Vector3(1.15, 1.55, 0.06), slot + Vector3(0, 0, -0.02), Color(0.2, 0.16, 0.3))
		var win := _glow(Vector3(0.95, 1.35, 0.05), slot, LAMP, 1.3)
		windows.append(win.material_override)
	var order: Array[int] = []
	for i in windows.size():
		order.append(i)
	order.shuffle()
	_d["windows"] = windows
	_d["window_order"] = order
	# Entrance: glass door, a shutter that rolls down, and the CERRADO sign.
	_glow(Vector3(1.9, 2.3, 0.04), Vector3(0, 1.15, 0.02), Color(0.35, 0.55, 0.9), 0.5)
	var shutter := _node(_into, Vector3(0, 2.35, 0.09))
	_box(Vector3(2.1, 2.3, 0.05), Vector3(0, -1.15, 0), Color(0.55, 0.55, 0.62), Vector3.ZERO, shutter)
	for i in 7:
		_box(Vector3(2.1, 0.03, 0.06), Vector3(0, -0.2 - i * 0.3, 0.01), Color(0.4, 0.4, 0.48), Vector3.ZERO, shutter)
	_d["shutter"] = shutter
	_box(Vector3(2.3, 0.25, 0.3), Vector3(0, 2.45, 0.12), Color(0.3, 0.24, 0.48))
	var closed := _node(_into, Vector3(0, 3.0, 0.3))
	_glow(Vector3(3.3, 0.85, 0.1), Vector3.ZERO, ERROR_RED, 1.6, Vector3.ZERO, closed)
	_text("CERRADO", Vector3(0, 0, 0.07), 0.62, Palette.TEXT, Vector3.ZERO, closed)
	_d["closed"] = closed
	_d["closed_mat"] = (closed.get_child(0) as MeshInstance3D).material_override
	# Neighbors keep their lights on.
	var blinkers: Array[StandardMaterial3D] = []
	for spec: Array in [[-10.0, 13.0, 6.0, Color(0.2, 0.22, 0.45)], [10.0, 7.0, 6.0, Color(0.32, 0.2, 0.42)],
			[-17.5, 9.0, 5.0, Color(0.22, 0.16, 0.36)], [17.0, 11.0, 5.0, Color(0.18, 0.22, 0.4)]]:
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
	_box(Vector3(1.8, 0.1, 0.5), Vector3(-3.0, 0.5, 2.2), Color(0.5, 0.3, 0.22))
	_box(Vector3(1.8, 0.45, 0.08), Vector3(-3.0, 0.8, 2.45), Color(0.5, 0.3, 0.22))
	_tree(Vector3(3.2, 0, 2.6), Color(0.16, 0.36, 0.3))
	_car(Vector3(-6.5, 0, 6.0), Color(0.28, 0.5, 0.85))
	_dust(Vector3(-5.5, 3.6, 2.6), Vector3(0.8, 0.6, 0.8), Color(1.0, 0.9, 0.6, 0.6), 14)
	_dust(Vector3(5.5, 3.6, 2.6), Vector3(0.8, 0.6, 0.8), Color(1.0, 0.9, 0.6, 0.6), 14)


## S11, beats 4 (afternoon) and the credits (night): the D2 facade and the street.
func _build_street(night: bool) -> void:
	if night:
		_d["env"] = _env_of(Color(0.07, 0.07, 0.22), Color(0.34, 0.36, 0.75), 0.5, Color(0.12, 0.13, 0.32), 0.012)
		_d["shots"] = [_shot_of(Vector3(-2.0, 2.6, 14.5), Vector3(1.2, 3.6, 17.5), Vector3(0.0, 4.2, 0.0), Vector3(0.4, 4.6, 0.0), 50.0)]
		_street_ground(Color(0.15, 0.14, 0.22), Color(0.36, 0.34, 0.46))
		_sky(true)
	else:
		_d["env"] = _env_of(Color(0.99, 0.66, 0.52), Color(0.95, 0.72, 0.62), 0.65, Color(0.98, 0.7, 0.58), 0.004, 0.7)
		_d["shots"] = [_shot_of(Vector3(-4.2, 1.75, 9.0), Vector3(1.2, 1.95, 7.6), Vector3(-1.8, 2.1, 0.0), Vector3(0.8, 2.3, 0.0), 50.0)]
		_street_ground(Color(0.34, 0.3, 0.4), Color(0.8, 0.72, 0.72))
		_sky(false)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.8, 0.62)
		sun.light_energy = 0.9
		sun.rotation_degrees = Vector3(-35, -40, 0)
		_into.add_child(sun)
	# Neighbors: a pink house with a gable roof on the left, a blue building on the right.
	_box(Vector3(6.0, 4.2, 5.0), Vector3(-8.4, 2.1, -2.8), Color(0.95, 0.55, 0.62))
	_cyl(3.6, 3.6, 5.2, Vector3(-8.4, 4.2, -2.8), Color(0.62, 0.25, 0.3), 3, Vector3(90, 0, 0))
	_glow(Vector3(1.4, 1.2, 0.05), Vector3(-9.6, 2.4, -0.28), LAMP, 1.8 if night else 0.3)
	_box(Vector3(1.1, 2.1, 0.06), Vector3(-7.4, 1.05, -0.28), Color(0.45, 0.25, 0.3))
	_box(Vector3(6.0, 7.5, 5.0), Vector3(8.4, 3.75, -2.8), Color(0.35, 0.5, 0.85))
	for row in 3:
		for col in 3:
			_glow(Vector3(1.0, 1.1, 0.05), Vector3(6.6 + col * 1.8, 1.6 + row * 2.2, -0.28), LAMP if night else Color(0.75, 0.9, 1.0), 1.8 if night and (row + col) % 2 == 0 else 0.5)
	# The D2 shop: cream facade, green base, sign with epilogue_location, awning.
	_box(Vector3(10.0, 4.2, 5.0), Vector3(0, 2.1, -2.5), Color(0.98, 0.91, 0.76))
	_box(Vector3(10.1, 0.7, 5.05), Vector3(0, 0.35, -2.5), APRON)
	_box(Vector3(10.4, 0.25, 5.3), Vector3(0, 4.3, -2.5), APRON_DARK)
	_box(Vector3(6.9, 1.55, 0.25), Vector3(0, 3.55, 0.08), Palette.BRAND_YELLOW)
	if night:
		var board := _glow(Vector3(6.6, 1.3, 0.1), Vector3(0, 3.55, 0.2), APRON, 0.9)
		_d["board_mat"] = board.material_override
	else:
		_box(Vector3(6.6, 1.3, 0.1), Vector3(0, 3.55, 0.2), APRON)
	var sign_label := _text(location_label, Vector3(0, 3.55, 0.3), 1.05, Palette.BRAND_YELLOW)
	_sign_labels.append(sign_label)
	for i in 10:
		var stripe := Palette.TEXT if i % 2 == 0 else APRON
		_box(Vector3(0.82, 0.07, 1.5), Vector3(-3.7 + i * 0.82, 2.62, 0.62), stripe, Vector3(22, 0, 0))
	_box(Vector3(8.4, 0.18, 0.08), Vector3(0, 2.33, 1.32), APRON_DARK)
	# Shop windows with shelves of products behind, posters of fictional brands.
	for side: float in [-1.0, 1.0]:
		var cx := side * 3.0
		_box(Vector3(3.2, 2.0, 0.12), Vector3(cx, 1.45, 0.0), APRON_DARK)
		_glow(Vector3(2.95, 1.75, 0.04), Vector3(cx, 1.45, 0.04), Color(1.0, 0.92, 0.7) if night else Color(0.75, 0.9, 0.95), 1.4 if night else 0.55)
		for level in 3:
			_box(Vector3(2.7, 0.05, 0.1), Vector3(cx, 0.85 + level * 0.5, 0.1), Color(0.55, 0.4, 0.3))
			for k in 7:
				var hue := _rng.randf()
				_box(Vector3(0.24, 0.3 + _rng.randf() * 0.12, 0.08), Vector3(cx - 1.15 + k * 0.38, 1.03 + level * 0.5, 0.12), Color.from_hsv(hue, 0.7, 0.95))
	_box(Vector3(1.4, 0.75, 0.03), Vector3(-3.6, 1.55, 0.18), Palette.BRAND_YELLOW, Vector3(0, 0, -4))
	_text("Speedmin", Vector3(-3.6, 1.55, 0.21), 0.22, OUTLINE, Vector3(0, 0, -4), null, false)
	_box(Vector3(1.2, 0.7, 0.03), Vector3(3.6, 1.8, 0.18), Palette.RUMINATION, Vector3(0, 0, 5))
	_text("Human", Vector3(3.6, 1.8, 0.21), 0.24, Palette.TEXT, Vector3(0, 0, 5))
	# Door with a swinging "Abierto" sign.
	_box(Vector3(1.4, 2.35, 0.1), Vector3(0, 1.18, 0.02), APRON_DARK)
	_glow(Vector3(1.15, 2.1, 0.04), Vector3(0, 1.1, 0.07), Color(1.0, 0.92, 0.7) if night else Color(0.7, 0.88, 0.92), 1.2 if night else 0.45)
	var hanger := _node(_into, Vector3(0, 1.85, 0.14))
	_box(Vector3(0.62, 0.26, 0.03), Vector3(0, -0.18, 0), Palette.TEXT, Vector3.ZERO, hanger)
	_text("Abierto" if not night else "CERRADO", Vector3(0, -0.18, 0.025), 0.13, APRON if not night else ERROR_RED, Vector3.ZERO, hanger, false)
	_d["hanger"] = hanger
	# Fruit crates at the entrance.
	for i in 3:
		var crate := Vector3(-2.2 + i * 0.95, 0, 0.75)
		_box(Vector3(0.85, 0.45, 0.55), crate + Vector3(0, 0.25, 0), Color(0.72, 0.5, 0.3))
		var fruit: Color = [Color(1.0, 0.55, 0.1), Color(0.9, 0.15, 0.2), Color(0.55, 0.8, 0.2)][i]
		for k in 6:
			_ball(0.1, crate + Vector3(-0.27 + (k % 3) * 0.27, 0.53, -0.12 + int(k / 3.0) * 0.24), fruit)
	# Street furniture.
	_street_lamp(Vector3(-5.6, 0, 2.6), night)
	_street_lamp(Vector3(5.6, 0, 2.6), night)
	_tree(Vector3(6.2, 0, 1.8), Color(0.3, 0.62, 0.3) if not night else Color(0.18, 0.38, 0.3))
	_car(Vector3(4.0, 0, 6.2), Color(0.95, 0.35, 0.3))
	if night:
		_light(Vector3(0, 2.0, 1.6), LAMP, 1.8, 7.0)
		_light(Vector3(0, 4.2, 2.0), APRON, 1.2, 6.0)
		_box(Vector3(0.8, 0.45, 0.55), Vector3(3.9, 0.25, 0.9), Color(0.72, 0.5, 0.3))
		_figure(HERO_LOOK.merged({"apron": true}), Vector3(3.9, 0.02, 1.0), -18.0, &"sit_look_up", true)
		_dust(Vector3(0, 2.5, 2.0), Vector3(7.0, 2.0, 2.5), Color(1.0, 0.9, 0.55, 0.65), 40)
	else:
		_light(Vector3(-2.0, 3.0, 3.0), LAMP, 1.0, 8.0)
		var hero := _figure(HERO_LOOK.merged({"apron": true}), Vector3(1.7, 0, 1.7), -14.0, &"sweep")
		var broom := _node(hero["chest"], Vector3(0, 0.12, 0.36))
		_cyl(0.025, 0.025, 1.3, Vector3(0, -0.55, 0.12), Color(0.75, 0.55, 0.3), 6, Vector3(-12, 0, 0), broom)
		_box(Vector3(0.45, 0.12, 0.12), Vector3(0, -1.2, 0.25), Palette.BRAND_YELLOW, Vector3.ZERO, broom)
		hero["broom"] = broom
		_dust(Vector3(-1.0, 0.4, 2.2), Vector3(1.2, 0.3, 0.6), Color(0.95, 0.85, 0.7, 0.5), 25)


## S11, beat 5: the protagonist at the D2 register.
func _build_register() -> void:
	_d["env"] = _env_of(Color(0.12, 0.1, 0.2), Color(0.9, 0.86, 0.95), 0.55, Color(0.45, 0.38, 0.5), 0.008)
	_d["shots"] = [_shot_of(Vector3(1.0, 1.8, 3.8), Vector3(0.6, 1.66, 3.0), Vector3(-0.15, 1.3, -0.6), Vector3(-0.2, 1.32, -0.6), 50.0)]
	# Checkered floor, mint walls, fluorescent lights.
	_box(Vector3(14, 0.2, 12), Vector3(0, -0.1, -1), Color(0.95, 0.92, 0.85))
	for gx in 9:
		for gz in 7:
			if (gx + gz) % 2 == 0:
				_box(Vector3(1.5, 0.01, 1.5), Vector3(-6.0 + gx * 1.5, 0.005, -6.0 + gz * 1.5), Color(0.55, 0.78, 0.62))
	_box(Vector3(14, 4.2, 0.2), Vector3(0, 2.1, -6.0), Color(0.72, 0.9, 0.8))
	_box(Vector3(0.2, 4.2, 12), Vector3(-6.0, 2.1, -1), Color(0.66, 0.85, 0.76))
	_box(Vector3(14, 0.2, 12), Vector3(0, 4.2, -1), Color(0.86, 0.86, 0.9))
	for i in 4:
		_glow(Vector3(2.2, 0.06, 0.3), Vector3(-3.0 + (i % 2) * 6.0, 4.08, -4.0 + int(i / 2.0) * 3.2), Color(0.95, 0.98, 1.0), 2.4)
	# Shelves full of products along the back wall.
	for sx: float in [-3.8, 0.0, 3.8]:
		_box(Vector3(3.2, 2.6, 0.7), Vector3(sx, 1.3, -5.5), Color(0.92, 0.92, 0.95))
		for level in 4:
			_box(Vector3(3.1, 0.05, 0.6), Vector3(sx, 0.35 + level * 0.6, -5.25), Color(0.62, 0.62, 0.7))
			for k in 8:
				var hue := _rng.randf()
				_box(Vector3(0.28, 0.36 + _rng.randf() * 0.14, 0.3), Vector3(sx - 1.33 + k * 0.38, 0.58 + level * 0.6, -5.15), Color.from_hsv(hue, 0.72, 0.95))
	# Hanging D2 sign over the aisle.
	_cyl(0.01, 0.01, 0.8, Vector3(-1.3, 3.7, -3.0), OUTLINE, 4)
	_cyl(0.01, 0.01, 0.8, Vector3(1.3, 3.7, -3.0), OUTLINE, 4)
	_box(Vector3(3.0, 0.7, 0.08), Vector3(0, 3.0, -3.0), APRON)
	var hanging := _text(location_label, Vector3(0, 3.0, -2.95), 0.5, Palette.BRAND_YELLOW)
	_sign_labels.append(hanging)
	# Checkout counter with conveyor belt, scanner, register and the TOTAL display.
	_box(Vector3(3.4, 0.95, 0.95), Vector3(0, 0.475, 0), APRON)
	_box(Vector3(3.5, 0.06, 1.05), Vector3(0, 0.98, 0), Palette.BRAND_YELLOW)
	_box(Vector3(2.2, 0.04, 0.5), Vector3(0.55, 1.03, 0.12), Color(0.12, 0.12, 0.15))
	for i in 9:
		_box(Vector3(0.02, 0.045, 0.5), Vector3(-0.5 + i * 0.25, 1.035, 0.12), Color(0.25, 0.25, 0.3))
	var scanner := _glow(Vector3(0.36, 0.02, 0.36), Vector3(-0.72, 1.02, 0.12), ERROR_RED, 1.0)
	_d["scanner_mat"] = scanner.material_override
	_box(Vector3(0.6, 0.3, 0.45), Vector3(-1.3, 1.16, -0.15), Color(0.22, 0.22, 0.28))
	_box(Vector3(0.55, 0.06, 0.35), Vector3(-1.3, 1.34, -0.1), Color(0.3, 0.3, 0.36), Vector3(-15, 0, 0))
	_cyl(0.03, 0.03, 0.45, Vector3(-1.3, 1.5, -0.25), OUTLINE, 6)
	_box(Vector3(0.9, 0.5, 0.08), Vector3(-1.3, 1.85, -0.25), OUTLINE)
	_glow(Vector3(0.82, 0.42, 0.02), Vector3(-1.3, 1.85, -0.2), Color(0.06, 0.2, 0.12), 1.0)
	var total := _text("TOTAL", Vector3(-1.3, 1.95, -0.18), 0.13, Palette.BUTTON, Vector3.ZERO, null, false)
	var amount := _text("0", Vector3(-1.3, 1.78, -0.18), 0.14, Palette.BRAND_YELLOW, Vector3.ZERO, null, false)
	_d["total"] = total
	_d["amount"] = amount
	_d["scanned"] = 0
	_box(Vector3(0.45, 0.5, 0.3), Vector3(-1.45, 1.26, 0.3), Color(0.8, 0.65, 0.45))
	# Products waiting on the belt, and the one in the protagonist's hand.
	var belt_items: Array[MeshInstance3D] = []
	for i in 4:
		var item := _box(Vector3(0.18, 0.22, 0.16), Vector3(1.6 - i * 0.35, 1.16, 0.12), Color.from_hsv(_rng.randf(), 0.7, 0.95))
		belt_items.append(item)
	_d["belt_items"] = belt_items
	_d["carried"] = _box(Vector3(0.18, 0.22, 0.16), Vector3(0, 1.2, 0), Palette.DOPAMINE)
	_box(Vector3(0.55, 0.28, 0.4), Vector3(1.85, 1.15, 0.15), Color(0.95, 0.3, 0.32))
	_box(Vector3(0.04, 0.22, 0.04), Vector3(1.85, 1.38, 0.15), OUTLINE)
	var hero := _figure(HERO_LOOK.merged({"apron": true}), Vector3(-0.15, 0, -0.95), 0.0, &"scan")
	_d["hero"] = hero
	# A customer looking at the phone while waiting.
	var customer := _figure({"skin": Color(0.68, 0.46, 0.32), "hair": Color(0.45, 0.45, 0.48), "shirt": Color(0.55, 0.36, 0.9),
		"pants": Color(0.25, 0.3, 0.45), "hair_style": 2}, Vector3(1.6, 0, 0.95), 236.0, &"phone")
	var phone := _glow(Vector3(0.08, 0.14, 0.015), Vector3(0, -0.33, 0.02), Palette.CONTROL_TOWER_END, 1.5, Vector3(0, 0, 0), customer["hand_l"])
	phone.rotation_degrees = Vector3(70, 0, 0)
	_light(Vector3(0, 3.4, 1.5), Color(0.98, 0.98, 1.0), 1.4, 9.0)
	_light(Vector3(-1.3, 1.9, 0.4), Palette.BUTTON, 0.6, 2.0)
	_dust(Vector3(0, 2.0, -1.0), Vector3(3.5, 1.5, 2.5), Color(1.0, 1.0, 0.9, 0.35), 30)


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
	_box(Vector3(0.45, 0.5, 0.45), Vector3(-6.2, 0.25, -4.2), Color(0.85, 0.75, 0.7))
	for i in 5:
		var angle: float = i * TAU / 5.0
		_box(Vector3(0.12, 0.8, 0.04), Vector3(-6.2 + cos(angle) * 0.12, 0.9, -4.2 + sin(angle) * 0.12), Color(0.35, 0.65, 0.3), Vector3(cos(angle) * 25, rad_to_deg(angle), sin(angle) * 25))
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


func _street_ground(road: Color, sidewalk: Color) -> void:
	_box(Vector3(80, 0.2, 60), Vector3(0, -0.1, 0), road)
	_box(Vector3(60, 0.16, 3.6), Vector3(0, 0.08, 1.8), sidewalk)
	_box(Vector3(60, 0.18, 0.2), Vector3(0, 0.09, 3.6), sidewalk.darkened(0.2))
	for i in 12:
		_box(Vector3(1.6, 0.012, 0.16), Vector3(-26.0 + i * 4.8, 0.006, 7.2), Palette.BRAND_YELLOW.darkened(0.15))
	_box(Vector3(60, 0.16, 4.0), Vector3(0, 0.08, 13.0), sidewalk)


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


# --- Low-poly people ------------------------------------------------------------

## Builds a person from primitives and registers it as an actor of the set.
## look: skin, hair, shirt, pants, shoes, hair_style (0 short, 1 long, 2 bun,
## 3 messy), glasses, hoodie, apron, tie, collar, scale.
func _figure(look: Dictionary, pos: Vector3, rot_y: float, mode: StringName, seated: bool = false) -> Dictionary:
	var skin: Color = look["skin"]
	var shirt: Color = look["shirt"]
	var pants: Color = look["pants"]
	var shoes: Color = look.get("shoes", Color(0.12, 0.1, 0.14))
	var hair: Color = look["hair"]
	var root := _node(_into, pos, Vector3(0, rot_y, 0))
	root.scale = Vector3.ONE * float(look.get("scale", 1.0))
	var hip_y := 0.5 if seated else 0.92
	var hips := _node(root, Vector3(0, hip_y, 0))
	_box(Vector3(0.4, 0.2, 0.24), Vector3(0, -0.02, 0), pants, Vector3.ZERO, hips)
	for side: float in [-1.0, 1.0]:
		var leg := _node(hips, Vector3(0.11 * side, -0.05, 0))
		_box(Vector3(0.17, 0.46, 0.19), Vector3(0, -0.21, 0), pants, Vector3.ZERO, leg)
		var knee := _node(leg, Vector3(0, -0.42, 0))
		_box(Vector3(0.15, 0.42, 0.17), Vector3(0, -0.21, 0), pants, Vector3.ZERO, knee)
		_box(Vector3(0.17, 0.09, 0.28), Vector3(0, -0.41, 0.05), shoes, Vector3.ZERO, knee)
		if seated:
			leg.rotation_degrees.x = -90.0
			knee.rotation_degrees.x = 90.0
	var chest := _node(root, Vector3(0, hip_y, 0))
	var torso := _cyl(0.25, 0.21, 0.62, Vector3(0, 0.31, 0), shirt, 8, Vector3.ZERO, chest)
	torso.scale = Vector3(1, 1, 0.62)
	if look.get("hoodie", false):
		_box(Vector3(0.36, 0.14, 0.13), Vector3(0, 0.6, -0.12), shirt.darkened(0.15), Vector3(-15, 0, 0), chest)
		for x: float in [-0.06, 0.06]:
			_box(Vector3(0.02, 0.16, 0.02), Vector3(x, 0.46, 0.16), Palette.TEXT, Vector3.ZERO, chest)
		_box(Vector3(0.3, 0.12, 0.02), Vector3(0, 0.12, 0.14), shirt.darkened(0.1), Vector3.ZERO, chest)
	if look.get("collar", false):
		_box(Vector3(0.22, 0.07, 0.05), Vector3(0, 0.6, 0.11), Palette.TEXT, Vector3.ZERO, chest)
	if look.has("tie"):
		_box(Vector3(0.06, 0.36, 0.02), Vector3(0, 0.38, 0.16), look["tie"], Vector3.ZERO, chest)
	if look.get("apron", false):
		_box(Vector3(0.44, 0.82, 0.03), Vector3(0, 0.12, 0.17), APRON, Vector3.ZERO, chest)
		_box(Vector3(0.24, 0.12, 0.012), Vector3(0, 0.02, 0.19), APRON_DARK, Vector3.ZERO, chest)
		_box(Vector3(0.09, 0.06, 0.012), Vector3(0.12, 0.4, 0.19), Palette.BRAND_YELLOW, Vector3.ZERO, chest)
		for x: float in [-0.16, 0.16]:
			_box(Vector3(0.035, 0.18, 0.03), Vector3(x, 0.57, 0.12), APRON_DARK, Vector3.ZERO, chest)
	_cyl(0.055, 0.06, 0.1, Vector3(0, 0.65, 0), skin, 6, Vector3.ZERO, chest)
	var head := _node(chest, Vector3(0, 0.67, 0))
	var face := _ball(0.13, Vector3(0, 0.15, 0), skin, Vector3(1, 1.14, 1.02), head)
	face.name = "Face"
	_box(Vector3(0.035, 0.05, 0.04), Vector3(0, 0.13, 0.13), skin.darkened(0.1), Vector3.ZERO, head)
	var eyes: Array[Node3D] = []
	for x: float in [-0.048, 0.048]:
		if look.get("glasses", false):
			_box(Vector3(0.085, 0.064, 0.012), Vector3(x, 0.17, 0.132), OUTLINE, Vector3.ZERO, head)
			_box(Vector3(0.064, 0.044, 0.012), Vector3(x, 0.17, 0.136), Color(0.85, 0.95, 1.0), Vector3.ZERO, head)
			eyes.append(_box(Vector3(0.022, 0.03, 0.01), Vector3(x, 0.168, 0.143), OUTLINE, Vector3.ZERO, head))
		else:
			eyes.append(_box(Vector3(0.03, 0.045, 0.02), Vector3(x, 0.17, 0.124), OUTLINE, Vector3.ZERO, head))
	if look.get("glasses", false):
		_box(Vector3(0.03, 0.012, 0.012), Vector3(0, 0.175, 0.136), OUTLINE, Vector3.ZERO, head)
	var mouth := _box(Vector3(0.06, 0.018, 0.02), Vector3(0, 0.08, 0.12), Color(0.45, 0.18, 0.2), Vector3.ZERO, head)
	_ball(0.148, Vector3(0, 0.235, -0.012), hair, Vector3(1, 0.72, 1.05), head)
	_box(Vector3(0.25, 0.16, 0.08), Vector3(0, 0.15, -0.1), hair, Vector3.ZERO, head)
	match int(look.get("hair_style", 0)):
		1:
			_box(Vector3(0.29, 0.36, 0.08), Vector3(0, 0.03, -0.1), hair, Vector3.ZERO, head)
			for x: float in [-0.13, 0.13]:
				_box(Vector3(0.04, 0.24, 0.15), Vector3(x, 0.09, -0.01), hair, Vector3.ZERO, head)
		2:
			_ball(0.075, Vector3(0, 0.34, -0.07), hair, Vector3.ONE, head)
		3:
			# Messy spiky hair with a fringe: the protagonist's silhouette in every shot.
			for spike: Array in [[Vector3(-0.1, 0.31, 0.06), Vector3(25, 0, 40)], [Vector3(0.0, 0.34, 0.08), Vector3(35, 0, 0)],
					[Vector3(0.1, 0.31, 0.04), Vector3(20, 0, -40)], [Vector3(-0.07, 0.33, -0.07), Vector3(-30, 0, 30)],
					[Vector3(0.07, 0.33, -0.07), Vector3(-30, 0, -30)], [Vector3(0.0, 0.3, -0.13), Vector3(-55, 0, 0)]]:
				_box(Vector3(0.07, 0.14, 0.07), spike[0], hair, spike[1], head)
			_box(Vector3(0.24, 0.05, 0.05), Vector3(0.02, 0.255, 0.115), hair, Vector3(15, 0, -8), head)
	var arms: Dictionary = {}
	for side: float in [-1.0, 1.0]:
		var shoulder := _node(chest, Vector3(0.29 * side, 0.55, 0))
		_box(Vector3(0.105, 0.3, 0.115), Vector3(0, -0.14, 0), shirt, Vector3.ZERO, shoulder)
		var elbow := _node(shoulder, Vector3(0, -0.29, 0))
		_box(Vector3(0.095, 0.27, 0.105), Vector3(0, -0.13, 0), shirt, Vector3.ZERO, elbow)
		var hand := _node(elbow, Vector3(0, -0.3, 0))
		_box(Vector3(0.085, 0.1, 0.07), Vector3.ZERO, skin, Vector3.ZERO, hand)
		var key := "r" if side > 0.0 else "l"
		arms["shoulder_" + key] = shoulder
		arms["elbow_" + key] = elbow
		arms["hand_" + key] = hand
	var actor := {"root": root, "hips": hips, "chest": chest, "head": head, "eyes": eyes, "mouth": mouth,
		"mode": mode, "phase": _rng.randf() * 10.0, "look": look, "hero": look.get("glasses", false), "seated": seated}
	actor.merge(arms)
	(_d["actors"] as Array).append(actor)
	return actor


## Sets the arm on `side` (+1 or -1) from a pose written for the +1 arm (mirrored for -1).
func _arm(actor: Dictionary, side: float, shoulder: Vector3, elbow: Vector3) -> void:
	var key := "r" if side > 0.0 else "l"
	(actor["shoulder_" + key] as Node3D).rotation_degrees = Vector3(shoulder.x, shoulder.y * side, shoulder.z * side)
	(actor["elbow_" + key] as Node3D).rotation_degrees = Vector3(elbow.x, elbow.y * side, elbow.z * side)


func _animate_actor(a: Dictionary) -> void:
	var t: float = _t + float(a["phase"])
	var chest: Node3D = a["chest"]
	var head: Node3D = a["head"]
	var breath := sin(t * 2.1)
	chest.scale = Vector3(1.0 + 0.008 * breath, 1.0 + 0.018 * breath, 1.0 + 0.012 * breath)
	var blink := fposmod(t, 3.7) < 0.12
	for eye: Node3D in a["eyes"]:
		eye.scale.y = 0.15 if blink else 1.0
	(a["mouth"] as Node3D).scale.y = 1.0
	match a["mode"]:
		&"talk":
			_arm(a, 1.0, Vector3(-30.0 + 8.0 * sin(t * 1.6), 0, 10.0 + 6.0 * sin(t * 1.1)), Vector3(-60.0 + 14.0 * sin(t * 2.3), 0, 0))
			_arm(a, -1.0, Vector3(-26.0 + 5.0 * sin(t * 1.3 + 1.0), 0, 8.0), Vector3(-66.0 + 8.0 * sin(t * 1.9 + 2.0), 0, 0))
			head.rotation_degrees = Vector3(4.0 * sin(t * 3.1), 9.0 * sin(t * 0.7), 3.0 * sin(t * 0.9))
			(a["mouth"] as Node3D).scale.y = 1.0 + 2.2 * absf(sin(t * 8.5))
		&"look":
			_arm(a, 1.0, Vector3(2.0 * sin(t * 0.8), 0, 6.0), Vector3(-6.0, 0, 0))
			_arm(a, -1.0, Vector3(2.0 * sin(t * 0.8 + 1.0), 0, 6.0), Vector3(-6.0, 0, 0))
			head.rotation_degrees = Vector3(-4.0, 38.0 * sin(t * 0.55), 4.0 * sin(t * 0.4))
		&"crossed":
			_arm(a, 1.0, Vector3(-30.0, 0, -6.0), Vector3(-88.0, -84.0, 0))
			_arm(a, -1.0, Vector3(-40.0, 0, -6.0), Vector3(-86.0, -80.0, 0))
			head.rotation_degrees = Vector3(6.0, 14.0 * sin(t * 1.2) * maxf(sin(t * 0.4), 0.0), -5.0)
			chest.rotation_degrees.z = 2.0 * sin(t * 0.6)
		&"hands_head":
			_arm(a, 1.0, Vector3(-12.0, 0, 150.0 + 4.0 * sin(t * 1.4)), Vector3(0, 0, 110.0))
			_arm(a, -1.0, Vector3(-12.0, 0, 150.0 + 4.0 * sin(t * 1.4 + 0.5)), Vector3(0, 0, 110.0))
			head.rotation_degrees = Vector3(-6.0, 0, 9.0 * sin(t * 0.9))
			chest.rotation_degrees.y = 8.0 * sin(t * 0.45)
		&"seated_look":
			_arm(a, 1.0, Vector3(-38.0, 0, 6.0), Vector3(-52.0, 0, 0))
			_arm(a, -1.0, Vector3(-38.0, 0, 6.0), Vector3(-52.0, 0, 0))
			head.rotation_degrees = Vector3(0, 45.0 * sin(t * 0.5), 0)
		&"seated_shrug":
			var s := smoothstep(0.2, 0.6, sin(t * 0.9) * 0.5 + 0.5)
			_arm(a, 1.0, Vector3(-20.0 - 15.0 * s, 0, 8.0 + 30.0 * s), Vector3(-60.0 - 25.0 * s, 25.0 * s, 0))
			_arm(a, -1.0, Vector3(-20.0 - 15.0 * s, 0, 8.0 + 30.0 * s), Vector3(-60.0 - 25.0 * s, 25.0 * s, 0))
			head.rotation_degrees = Vector3(-6.0 * s, 0, 12.0 * s)
		&"type_hesitate":
			_animate_hesitate(a, t)
		&"sweep":
			var swing := sin(t * 2.4)
			_arm(a, 1.0, Vector3(-48.0, 0, -18.0 + 10.0 * swing), Vector3(-30.0, 0, 0))
			_arm(a, -1.0, Vector3(-36.0, 0, -20.0 - 10.0 * swing), Vector3(-42.0, 0, 0))
			chest.rotation_degrees = Vector3(8.0, 14.0 * swing, 0)
			head.rotation_degrees = Vector3(12.0, -8.0 * swing, 0)
			if a.has("broom"):
				(a["broom"] as Node3D).rotation_degrees = Vector3(0, 0, 22.0 * swing)
		&"scan":
			_animate_scan(a, t)
		&"phone":
			_arm(a, -1.0, Vector3(-50.0, 0, -12.0), Vector3(-75.0, 0, 0))
			_arm(a, 1.0, Vector3(-8.0, 0, 8.0), Vector3(-30.0, 0, 0))
			head.rotation_degrees = Vector3(24.0, 0, 3.0 * sin(t * 0.5))
		&"sit_look_up":
			_arm(a, 1.0, Vector3(-50.0, 0, 4.0), Vector3(-30.0, 0, 0))
			_arm(a, -1.0, Vector3(-50.0, 0, 4.0), Vector3(-30.0, 0, 0))
			head.rotation_degrees = Vector3(-18.0 + 3.0 * sin(t * 0.4), 10.0 * sin(t * 0.3), 0)
		_:
			_arm(a, 1.0, Vector3(2.0 * sin(t * 0.8), 0, 6.0), Vector3(-6.0, 0, 0))
			_arm(a, -1.0, Vector3(2.0 * sin(t * 0.8), 0, 6.0), Vector3(-6.0, 0, 0))


## The protagonist's hands go to the keyboard, hover trembling, stop and fall back.
func _animate_hesitate(a: Dictionary, t: float) -> void:
	var cycle := fposmod(_t, 4.4)
	var reach := 0.0
	if cycle < 1.1:
		reach = smoothstep(0.0, 1.1, cycle)
	elif cycle < 2.4:
		reach = 1.0
	elif cycle < 3.2:
		reach = 1.0 - smoothstep(2.4, 3.2, cycle)
	var tremble := 0.0 if reduce_motion or cycle < 1.1 or cycle > 2.4 else 2.5 * sin(t * 26.0)
	for side: float in [-1.0, 1.0]:
		_arm(a, side, Vector3(lerpf(-12.0, -42.0, reach), 0, lerpf(10.0, -6.0, reach)),
			Vector3(lerpf(-40.0, -50.0, reach) + tremble * side, 0, 0))
	var down := smoothstep(2.6, 3.4, cycle) * (1.0 - smoothstep(4.0, 4.4, cycle))
	(a["head"] as Node3D).rotation_degrees = Vector3(8.0 + 16.0 * down, 10.0 * sin(t * 0.6) * (1.0 - reach), -8.0 * down)


## Grab from the belt (+x), swipe over the scanner, drop at the bag (-x).
func _animate_scan(a: Dictionary, _t_actor: float) -> void:
	var cycle := fposmod(_t, 1.8) / 1.8
	var k := 0.0
	if cycle < 0.3:
		k = 0.0
	elif cycle < 0.75:
		k = smoothstep(0.3, 0.75, cycle)
	else:
		k = 1.0 - smoothstep(0.75, 1.0, cycle)
	_arm(a, 1.0, Vector3(-58.0, 0, lerpf(32.0, -48.0, k)), Vector3(lerpf(-25.0, -40.0, k), 0, 0))
	_arm(a, -1.0, Vector3(-40.0, 0, 6.0), Vector3(-45.0, 0, 0))
	(a["chest"] as Node3D).rotation_degrees.y = lerpf(14.0, -12.0, k)
	(a["head"] as Node3D).rotation_degrees = Vector3(16.0, lerpf(10.0, -18.0, k), 0)
	a["carry"] = cycle >= 0.3 and cycle < 0.78


# --- Set animation ---------------------------------------------------------------

func _animate_news(d: Dictionary, p: float) -> void:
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
	logo.emission_energy_multiplier = 1.3 * (1.0 - 0.6 * crash)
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
		mark.position.y = 1.5 + 0.3 * phase
		mark.modulate.a = sin(phase * PI)


func _animate_building(d: Dictionary, p: float) -> void:
	var windows: Array = d["windows"]
	var order: Array = d["window_order"]
	for n in order.size():
		var mat: StandardMaterial3D = windows[order[n]]
		var off_at := 0.06 + 0.56 * float(n) / order.size()
		mat.emission_energy_multiplier = 0.0 if p >= off_at else 1.3
		mat.emission = WINDOW_OFF if p >= off_at else LAMP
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
	for i in (d["belt_items"] as Array).size():
		var item: MeshInstance3D = d["belt_items"][i]
		item.position.x = 0.5 + fposmod(1.4 - i * 0.35 - cycle * 0.35, 1.4)
	var carried: MeshInstance3D = d["carried"]
	carried.visible = hero.get("carry", false)
	if carried.visible:
		carried.global_position = (hero["hand_r"] as Node3D).global_position + Vector3(0, -0.02, 0.06)
	var beep := cycle > 0.5 and cycle < 0.6
	(d["scanner_mat"] as StandardMaterial3D).emission_energy_multiplier = 3.0 if beep else 1.0
	d["scanned"] = count + 1
	var total: Label3D = d["total"]
	var amount: Label3D = d["amount"]
	var show_total := p >= 0.5
	total.visible = show_total
	total.scale = Vector3.ONE * (1.0 + 0.3 * (1.0 - smoothstep(0.5, 0.56, p)))
	amount.text = "%d" % (1250 * (count + 1) + 450 * (count % 3))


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


func _dust(pos: Vector3, extents: Vector3, color: Color, amount: int, mote: float = 0.03) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.amount = amount
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.position = pos
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = extents
	dust.direction = Vector3(0.2, 1, 0)
	dust.spread = 60.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.08
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(mote, mote)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	quad.material = mat
	dust.mesh = quad
	dust.emitting = false
	_into.add_child(dust)
	(_d["particles"] as Array).append(dust)
	return dust
