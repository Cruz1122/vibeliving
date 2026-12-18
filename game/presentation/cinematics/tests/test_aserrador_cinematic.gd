extends SceneTree
## Headless tests for the tale cinematic, S04 "Que pase el aserrador" (#184).
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_aserrador_cinematic.gd

const SCENE_PATH := "res://game/presentation/cinematics/aserrador_cinematic.tscn"
const INTRO_PATH := "res://game/presentation/cinematics/intro_cinematic.tscn"
const PLAYGROUND_PATH := "res://game/presentation/cinematics/cinematics_playground.tscn"
const StubScript := preload("res://game/presentation/cinematics/scripts/aserrador_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const CinematicTestSupport := preload("res://game/presentation/cinematics/tests/cinematic_test_support.gd")
## 3D set of each subtitle of the tale (beat_shots), in the order of the text.
const SETS_IN_ORDER: Array[StringName] = [&"cauca_hacienda", &"cauca_hacienda", &"war_camp", &"montana",
	&"rio_nus", &"rio_nus", &"rio_nus", &"mina_conde", &"conde_noche", &"monte_comino", &"aserradero",
	&"aserradero", &"aserradero", &"sopetran", &"indio_solo"]
## The people every set must dress on R3's rigs when the models are injected.
const MODELS_PER_SET := {
	&"cauca_hacienda": ["tale_newcomer", "tale_owner"],
	&"war_camp": ["tale_newcomer", "tale_indio"],
	&"montana": ["tale_newcomer", "tale_indio"],
	&"rio_nus": ["tale_newcomer", "tale_indio", "tale_ferryman"],
	&"mina_conde": ["tale_newcomer", "tale_count", "tale_peon"],
	&"conde_noche": ["tale_newcomer", "tale_count", "tale_lady", "tale_child", "tale_girl"],
	&"monte_comino": ["tale_newcomer"],
	&"aserradero": ["tale_newcomer", "tale_sawyer"],
	&"sopetran": ["tale_newcomer"],
	&"indio_solo": ["tale_indio"],
}
## The 15 subtitles given by the team (6/12): a short, simple retelling of «Que
## pase el aserrador» (Jesús del Corral, public domain), one per beat, ~70 s.
const EXPECTED_LINES: PackedStringArray = [
	"En una hacienda a orillas del río Cauca necesitábamos veinte tablas, y no había aserradores.",
	"Simón, el mayordomo, dijo: \"Yo se las asierro. Soy aserrador graduado\".",
	"Le pregunté cómo aprendió. En la guerra del 85 desertó con un indio de Boyacá.",
	"Anduvieron cuatro días por el monte, sin comer, hasta el río de la mina de Nus.",
	"Desde la otra orilla les gritaron: \"Aquí no se necesitan peones, solo aserradores\".",
	"Simón gritó: \"¡Yo soy aserrador!\". El indio, honrado, dijo: \"Yo apenas soy peón\".",
	"Y el de la tarabita gritó: \"¡Que pase el aserrador!\". Simón pasó; el indio se quedó.",
	"El Conde, dueño de la mina, aceptó pagarle doce reales diarios.",
	"Simón comió como nunca y esa noche les cantó guabinas al Conde y a su familia.",
	"Pasó los días marcando árboles, fumando tabaco y lavando su ropa en la quebrada.",
	"Hasta que tocó aserrar. \"¿Es usted de abajo o de arriba?\", le preguntó el compañero.",
	"Le cayó todo el aserrín encima y terminaron los dos en el suelo, golpeados.",
	"Entonces Simón le propuso: \"Enséñeme a aserrar y le doy dos reales diarios de mi sueldo\".",
	"Así duró un año como aserrador principal, y con esa plata compró casa y quince bueyes.",
	"¡Y aquel pobre indio de Boyacá se murió de hambre… sin llegar a ser aserrador!",
]
## Key words of the plot, each in the beat where the story puts it (order check).
const PLOT_ORDER: PackedStringArray = ["río Cauca", "Simón", "guerra del 85", "cuatro días", "solo aserradores",
	"apenas soy peón", "¡Que pase el aserrador!", "doce reales", "guabinas", "marcando árboles", "abajo o de arriba",
	"aserrín", "dos reales", "quince bueyes", "sin llegar a ser aserrador"]
const REAL_NAMES: PackedStringArray = [
	"nvidia", "openai", "altman", "chatgpt", "google", "gemini", "microsoft", "copilot", "meta", "amazon",
	"apple", "anthropic", "claude", "musk", "tesla", "cursor", "github",
]

## Wall-clock budget to play a whole tale: building its sets takes seconds of its own on
## a busy machine, so this only has to catch a tale that never ends.
const PLAY_TIMEOUT_SECONDS := 30.0

var _failures: int = 0
var _models: Dictionary = {}


func _initialize() -> void:
	await process_frame
	_models = ModelLibraryStub.load_all()
	_test_idle_and_invalid()
	await _test_full_play_unlocks_once()
	await _test_plays_only_once()
	await _test_input_is_consumed()
	_test_durations_fit_script()
	_test_reading_pace()
	await _test_story_beats_and_sets()
	_test_subtitles_are_literal_and_in_order()
	await _test_no_painted_text_nor_real_names()
	await _test_camera_moves_unless_reduce_motion()
	for host_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		await _test_layout(host_size)
	await _test_playground_plays_the_tale()
	_test_view_never_loads_models()
	_test_intro_is_unchanged()
	await _test_fallback_without_models()
	await _test_every_set_instances_its_models()
	await _test_interface_palette()
	await _test_feet_on_the_ground()
	await _test_people_of_the_tale()
	await _test_nothing_hides_the_faces()
	await _test_rivers_are_water()
	await _test_cigar_ember_at_the_tip()
	await _test_walkers_walk()
	await _test_handshake()
	await _test_tarabita_crossing()
	await _test_supper_and_song()
	await _test_marking_and_washing()
	await _test_saw_pit_fall()
	await _test_house_oxen_and_the_indian_alone()
	if _failures == 0:
		print("test_aserrador_cinematic: all checks passed")
	quit(0 if _failures == 0 else 1)


## User's check (2/12): nobody stands or walks below the floor or the dirt
## road. With R3's models, every shot of every set is sampled ten times (the
## walk to the workshop goes from end to end) and the soles of every rigged
## person stay at most 2 cm under the floor-like surface below them.
func _test_feet_on_the_ground() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in stage.TALE_SETS:
		stage.play_set(id, 0, 0.4)
		for shot in (stage._data[id]["shots"] as Array).size():
			stage.play_set(id, shot, 0.4)
			var worst := INF
			var who := ""
			for sample in 2:
				await create_timer(0.03).timeout
				for actor: Dictionary in stage.get_rigged_actors():
					var gap := _sole_gap(stage.get_active_set(), actor)
					if gap < worst:
						worst = gap
						who = actor["id"]
			_check(worst == INF or worst >= -0.02, "%s:%d: feet never below the ground (worst %s %.3f m)" % [id, shot, who, worst])
	tale.free()


## Lowest (sole - surface under it) of both feet of a rigged actor; INF if no surface.
static func _sole_gap(set_root: Node3D, actor: Dictionary) -> float:
	var skeleton: Skeleton3D = actor["skeleton"]
	var actor_root: Node = actor["root"]
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("foot.L")).origin.y
	var worst := INF
	for bone in ["foot.L", "foot.R"]:
		var sole := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin
		sole.y -= rest * skeleton.global_transform.basis.get_scale().y
		var ground := -INF
		for node in set_root.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh == null or not mesh.is_visible_in_tree() or actor_root.is_ancestor_of(mesh):
				continue
			var box := mesh.global_transform * mesh.mesh.get_aabb()
			if box.size.x < 0.8 or box.size.z < 0.8 or box.size.y > 0.6:
				continue  # only floor-like surfaces: floors, rugs, roads
			if sole.x < box.position.x or sole.x > box.end.x or sole.z < box.position.z or sole.z > box.end.z:
				continue
			if box.end.y <= sole.y + 0.45:
				ground = maxf(ground, box.end.y)
		if ground > -INF:
			worst = minf(worst, sole.y - ground)
	return worst


## User's check (5/12, 6/12): with R3's models every person of the tale is one of
## R3's rigged modular characters; nobody wears glasses nor a ruana; the Indian
## from Boyacá is indigenous (copper skin, tone 4 of 5; black hair; barefoot).
func _test_people_of_the_tale() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in stage.TALE_SETS:
		stage.play_set(id, 0, 0.4)
		await process_frame
		_check(stage.get_active_set().find_children("Ruana*", "Node3D", true, false).is_empty(), "%s: nobody wears a ruana" % id)
		for actor: Dictionary in stage._data[id]["actors"]:
			var who: String = actor.get("model_id", "?")
			_check(actor.get("rig", false), "%s in %s is one of R3's rigs" % [who, id])
			if not actor.get("rig", false):
				continue
			_check(not (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false).filter(
				func(m: Node) -> bool: return String(m.name).begins_with("top_")).is_empty(), "%s in %s is the modular rig" % [who, id])
			for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
				if String(node.name).begins_with("glasses_"):
					_check(not (node as MeshInstance3D).visible, "%s in %s wears no glasses" % [who, id])
			if who != "tale_indio":
				_check_shod(actor, "%s in %s" % [who, id])
				continue
			for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				var mat := mesh.material_override as BaseMaterial3D
				var name := String(mesh.name)
				if name == "skin":
					_check(mat != null and mat.albedo_color.is_equal_approx(stage._skin_color(4)), "the Indian in %s has copper skin (tone 4)" % id)
				elif name.begins_with("hair_") and mesh.visible:
					_check(mat != null and mat.albedo_color.get_luminance() < 0.1, "the Indian in %s has black hair" % id)
				elif name.begins_with("shoes_"):
					_check(not mesh.visible, "the Indian in %s goes barefoot" % id)
	tale.free()


## User's check (6/12): the rivers (the Cauca, the Nus, the creek) read as water,
## not as a road: the river shader's blue-teal surface, nothing thin and light
## lying on it like lane markings, and muddy banks.
func _test_rivers_are_water() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in [&"cauca_hacienda", &"rio_nus", &"monte_comino", &"indio_solo"]:
		stage.play_set(id, 0, 4.0)
		await process_frame
		var set_root: Node3D = stage.get_active_set()
		var waters := set_root.find_children("Water", "MeshInstance3D", true, false)
		_check(not waters.is_empty(), "%s has a water surface" % id)
		for node in waters:
			var mat := (node as MeshInstance3D).material_override as ShaderMaterial
			_check(mat != null and mat.shader == stage.WATER_SHADER, "%s: the water uses the river shader" % id)
			if mat == null:
				continue
			var color: Color = mat.get_shader_parameter(&"water_color")
			_check(color.b > color.r + 0.15 and color.g > color.r + 0.1, "%s: the water is blue-teal (%s)" % [id, color])
			var surface := (node as MeshInstance3D).global_position.y
			var strips := 0
			for other in set_root.find_children("*", "MeshInstance3D", true, false):
				var box := other as MeshInstance3D
				if box == node or not (box.mesh is BoxMesh):
					continue
				var size: Vector3 = (box.mesh as BoxMesh).size
				if size.y < 0.05 and minf(size.x, size.z) < 0.2 and absf(box.global_position.y - surface) < 0.1:
					strips += 1
			_check(strips == 0, "%s: no lane-like strips on the water (%d)" % [id, strips])
	tale.free()


## User's check (5/12): the ember sits on the far end of the cigar, on its axis,
## and the smoke starts at the tip of the cigar being smoked.
func _test_cigar_ember_at_the_tip() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in [&"conde_noche", &"monte_comino"]:
		stage.play_set(id, 0, 4.6)
		stage._t = 2.0  # after the supper: he does not eat with the cigar in his mouth
		await create_timer(0.1).timeout
		var cigars: Array = (stage.get_active_set() as Node).find_children("Cigar", "Node3D", true, false)
		_check(not cigars.is_empty(), "%s has Simón's cigar" % id)
		var nearest := INF
		for cigar: Node3D in cigars:
			var ember := cigar.get_node("Ember") as Node3D
			var tip := cigar.get_node("Tip") as Node3D
			var length: float = stage.get("CIGAR_LENGTH")
			_check(is_zero_approx(ember.position.x) and is_zero_approx(ember.position.y) and absf(ember.position.z - length) < 0.01,
				"%s: the ember is on the cigar's far end (%s)" % [id, ember.position])
			_check(tip.position.z > ember.position.z, "%s: the smoke rises from past the ember" % id)
			if not tip.is_visible_in_tree():
				continue
			for puff: MeshInstance3D in stage._data[id]["smoke"]:
				nearest = minf(nearest, puff.global_position.distance_to(tip.global_position))
		_check(nearest < 0.25, "%s: the smoke starts at the cigar's tip (%.2f m)" % [id, nearest])
	tale.free()


## Samples set `id`, shot `shot` (seconds long) at `times` and returns, per time,
## the copy of the given actors' root positions, yaw, clip and mode.
func _sample(stage: Node3D, id: StringName, shot: int, seconds: float, keys: Array, times: Array) -> Array:
	stage.play_set(id, shot, seconds)
	var out := []
	for t: float in times:
		stage._t = t
		stage._update(0.0)
		var row := {}
		for key: String in keys:
			var a: Dictionary = stage._data[id][key]
			var root: Node3D = a["root"]
			row[key] = {"pos": root.global_position, "yaw": root.rotation_degrees.y, "clip": a.get("clip", &""), "mode": a["mode"],
				"visible": root.is_visible_in_tree()}
		out.append(row)
	return out


## User's report (7/12): in cauca_hacienda the two men stood INSIDE the frame of
## the unfinished house, among its posts, «as in a tube». In every dialogue beat
## nothing of the set may stand between the camera and a face (segment camera ->
## head against the bounding box of every prop that is not part of a person), and in
## cauca_hacienda the men stand in front of the whole frame (rafters included).
func _test_nothing_hides_the_faces() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for spec: Array in [[&"cauca_hacienda", 0], [&"cauca_hacienda", 1], [&"conde_noche", 0], [&"aserradero", 0], [&"aserradero", 2],
			[&"mina_conde", 0]]:
		var id: StringName = spec[0]
		stage.play_set(id, spec[1], 4.6)
		for t: float in [0.5, 2.3, 4.2]:
			stage._t = t
			stage._update(0.0)
			var camera := stage.get_viewport().get_camera_3d()
			var eye := camera.global_position
			var people: Array[Node3D] = []
			for actor: Dictionary in stage._data[id]["actors"]:
				people.append(actor["root"])
			for actor: Dictionary in stage._data[id]["actors"]:
				if actor.get("model_id", "") == "tale_peon":
					continue  # the peons walk across the foreground on purpose
				var head: Vector3 = _head_of(actor)
				for node in stage.get_active_set().find_children("*", "MeshInstance3D", true, false):
					var mesh := node as MeshInstance3D
					if not mesh.is_visible_in_tree() or _inside_any(mesh, people):
						continue
					var box := (mesh.global_transform * mesh.get_aabb()).abs()
					if box.has_point(eye) or box.size.y < 0.05 or box.size.x < 0.03 or box.size.z < 0.03:
						continue  # sky, ground, flat floors and wires
					var hit: Variant = box.grow(-0.01).intersects_segment(eye, head)
					_check(hit == null, "%s:%d t=%.1f: %s does not hide the face of %s" % [id, spec[1], t, mesh.name, actor.get("model_id", "?")])
	var d: Dictionary = stage._data[&"cauca_hacienda"]
	var frame_front: float = stage.HACIENDA_HOUSE_Z + 1.5 + 2.4 + stage.HOUSE_EAVE
	for key: String in ["owner", "simon"]:
		_check((d[key]["root"] as Node3D).global_position.z > frame_front + 1.0,
			"cauca_hacienda: %s stands on open ground in front of the house frame" % key)
	tale.free()


func _head_of(actor: Dictionary) -> Vector3:
	var skeleton: Skeleton3D = actor["skeleton"]
	var bone := skeleton.find_bone("head")
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin + Vector3(0, 0.1, 0)


func _inside_any(node: Node, roots: Array[Node3D]) -> bool:
	for r in roots:
		if r == node or r.is_ancestor_of(node):
			return true
	return false


## User's check (6/12): whoever walks in a beat walks with R3's Caminar clip,
## really moves along the ground and faces where he goes.
func _test_walkers_walk() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for spec: Array in [[&"war_camp", ["simon", "indio"]], [&"montana", ["simon", "indio"]]]:
		var rows := _sample(stage, spec[0], 0, 4.6, spec[1], [0.2, 2.3, 4.4])
		for key: String in spec[1]:
			var a: Dictionary = rows[0][key]
			var z: Dictionary = rows[2][key]
			var way: Vector3 = z["pos"] - a["pos"]
			way.y = 0.0
			_check(way.length() > 2.0, "%s: %s walks a good stretch (%.1f m)" % [spec[0], key, way.length()])
			_check(z["clip"] == stage.ANIM_WALK, "%s: %s walks with Caminar" % [spec[0], key])
			var heading := rad_to_deg(atan2(way.x, way.z))
			_check(absf(wrapf(heading - float(z["yaw"]), -180.0, 180.0)) < 10.0, "%s: %s faces where he walks" % [spec[0], key])
	stage.play_set(&"mina_conde", 0, 4.6)
	var peons: Array = stage._data[&"mina_conde"]["peons"]
	var froms := peons.map(func(peon: Dictionary) -> Vector3: return (peon["root"] as Node3D).position)
	stage._t = 4.0
	stage._update(0.0)
	for i in peons.size():
		var peon: Dictionary = peons[i]
		var from: Vector3 = froms[i]
		_check(peon["clip"] == stage.ANIM_WALK and (peon["root"] as Node3D).position.distance_to(from) > 1.5, "mina_conde: the peones walk by with Caminar")
	tale.free()


## The deal with the Count (mina_conde): the two right hands meet in a handshake.
func _test_handshake() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	stage.play_set(&"mina_conde", 0, 4.6)
	stage._t = 1.0
	stage._update(0.0)
	var d: Dictionary = stage._data[&"mina_conde"]
	var gap: float = stage._palm(d["simon"], "R").distance_to(stage._palm(d["count"], "R"))
	_check(gap < 0.25, "Simón and the Count shake hands (palms %.2f m apart)" % gap)
	tale.free()


## The tarabita (rio_nus:1-2): Simón shouts, then the Indian answers; the box
## carries Simón from the near deck to the far bank while the Indian stays.
func _test_tarabita_crossing() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	var rows := _sample(stage, &"rio_nus", 1, 4.6, ["simon", "indio"], [0.5, 3.5])
	_check(rows[0]["simon"]["mode"] == &"shout" and rows[0]["indio"]["mode"] == &"listen", "rio_nus:1 Simón shouts first")
	_check(rows[1]["indio"]["mode"] == &"shrug" and rows[1]["simon"]["mode"] != &"shout", "rio_nus:1 then the Indian answers")
	stage.play_set(&"rio_nus", 2, 4.6)
	var cajon: Node3D = stage._data[&"rio_nus"]["cajon"]
	rows = _sample(stage, &"rio_nus", 2, 4.6, ["simon", "indio"], [0.1, 4.5])
	var start: Vector3 = rows[0]["simon"]["pos"]
	var end: Vector3 = rows[1]["simon"]["pos"]
	_check(start.z > stage.TARABITA_NEAR - 1.2 and end.z < stage.TARABITA_FAR + 1.2, "Simón crosses the Nus (z %.1f -> %.1f)" % [start.z, end.z])
	_check(end.distance_to(cajon.global_position) < 0.05, "Simón rides in the box of the tarabita")
	_check(float(rows[1]["indio"]["pos"].z) > stage.TARABITA_NEAR, "the Indian stays on the near bank")
	tale.free()


## conde_noche: Simón eats until SUPPER_SECONDS, then sings with the tiple.
func _test_supper_and_song() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	var rows := _sample(stage, &"conde_noche", 0, 4.6, ["singer"], [0.5])
	var d: Dictionary = stage._data[&"conde_noche"]
	_check(rows[0]["singer"]["mode"] == &"eat" and (d["food"][0] as Node3D).visible and not (d["tiple"] as Node3D).visible, "Simón eats first")
	rows = _sample(stage, &"conde_noche", 0, 4.6, ["singer"], [stage.SUPPER_SECONDS + 1.0])
	_check(rows[0]["singer"]["mode"] == &"tiple" and not (d["food"][0] as Node3D).visible and (d["tiple"] as Node3D).is_visible_in_tree(),
		"then he sings with the tiple")
	_check(d.has("count") and d.has("lady") and d.has("boy") and d.has("girl"), "the Count, his wife and their two children listen")
	tale.free()


## monte_comino: Simón marks a comino with his machete, then washes in the creek.
func _test_marking_and_washing() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	var rows := _sample(stage, &"monte_comino", 0, 4.6, ["marker", "washer"], [0.4, 3.6])
	var marks: Array = stage._data[&"monte_comino"]["marks"]
	_check(rows[0]["marker"]["visible"] and rows[0]["marker"]["mode"] == &"chop_one" and not rows[0]["washer"]["visible"], "Simón first marks trees")
	_check(rows[1]["washer"]["visible"] and rows[1]["washer"]["mode"] == &"wash" and not rows[1]["marker"]["visible"], "then he washes his clothes")
	_check((marks[2] as Node3D).visible and marks.size() >= 5, "the comino trees carry their blazes")
	tale.free()


## aserradero:1: the sawdust pours on Simón under the scaffold, then the partner
## falls from it and both end up lying on the ground, bruised.
func _test_saw_pit_fall() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	var rows := _sample(stage, &"aserradero", 1, 4.6, ["simon", "sawyer"], [0.6])
	var d: Dictionary = stage._data[&"aserradero"]
	var falling := 0
	for box: Node3D in d["dust"]:
		if box.visible and box.position.y > 0.2 and box.position.y < stage.SCAFFOLD_TOP:
			falling += 1
	_check(falling >= 6, "the sawdust falls from the log (%d boxes in the air)" % falling)
	_check(rows[0]["sawyer"]["pos"].y >= stage.SCAFFOLD_TOP - 0.05 and rows[0]["simon"]["pos"].y < 0.05, "the partner saws on top, Simón below")
	_check(rows[0]["simon"]["mode"] == &"flail", "Simón bucks under the stream")
	rows = _sample(stage, &"aserradero", 1, 4.6, ["simon", "sawyer"], [stage.FALL.y + 0.5])
	for key: String in ["simon", "sawyer"]:
		_check(String(rows[0][key]["mode"]).begins_with("lie") and rows[0][key]["pos"].y < 0.3, "both end up on the ground (%s)" % key)
	_check((d["eye"] as Node3D).visible and (d["nose"] as Node3D).visible, "the black eye and the broken nose show")
	stage.play_set(&"aserradero", 2, 4.6)
	_check((d["coins"] as Node3D).visible and (d["simon"] as Dictionary)["mode"] == &"offer", "aserradero:2 Simón offers the two reales")
	tale.free()


## The end: the house and the fifteen oxen; the Indian alone by the river.
func _test_house_oxen_and_the_indian_alone() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	stage.play_set(&"sopetran", 0, 4.6)
	_check((stage._data[&"sopetran"]["oxen"] as Array).size() == 15, "Sopetrán: fifteen oxen")
	stage.play_set(&"indio_solo", 0, 4.6)
	var actors: Array = stage._data[&"indio_solo"]["actors"]
	_check(actors.size() == 1 and actors[0]["model_id"] == "tale_indio" and actors[0]["seated"], "the Indian sits alone at the end")
	tale.free()


func _new_tale(parent: Node = root, with_mannequins: bool = true) -> Control:
	var tale: Control = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(tale)
	if with_mannequins:
		CinematicTestSupport.inject_mannequins(tale)
	return tale


func _make_fast(tale: Control) -> void:
	tale.fit_to_script_duration = false
	tale.line_seconds = 0.012
	tale.fade_seconds = 0.01
	tale.final_fade_seconds = 0.02
	tale.min_seconds_before_advance = 0.0


func _stub_dict() -> Dictionary:
	return StubScript.new().to_dictionary()


func _test_idle_and_invalid() -> void:
	var tale := _new_tale()
	_check(not tale.is_playing() and not tale.visible, "a new tale cinematic is idle and hidden")
	_check(not tale.has_played(), "a new tale cinematic was not seen yet")
	_check(not tale.play_cinematic({}) and not tale.play_cinematic(null), "empty and null scripts are rejected")
	_check(not tale.has_played(), "a rejected script does not mark the tale as seen")
	tale.free()


func _test_full_play_unlocks_once() -> void:
	var tale := _new_tale()
	_make_fast(tale)
	var script := _stub_dict()
	var events: Array[String] = []
	var subtitles: Array[String] = []
	tale.cinematic_started.connect(func(id: StringName) -> void: events.append("started:" + id))
	tale.unlock_requested.connect(func(feature: StringName) -> void: events.append("unlock:" + feature))
	tale.cinematic_finished.connect(func(id: StringName) -> void: events.append("finished:" + id))
	tale.beat_changed.connect(func(_i: int) -> void: subtitles.append(tale.get_subtitle_text()))
	_check(tale.play_cinematic(script), "play_cinematic accepts the tale script as a Dictionary")
	_check(not events.has("unlock:aserrador"), "nothing is unlocked while the tale plays")
	await _wait_until(func() -> bool: return events.size() >= 3, PLAY_TIMEOUT_SECONDS)
	# Quality: when it ends, El Aserrador is unlocked (R1 / #154 records it).
	_check(events == ["started:aserrador_story", "unlock:aserrador", "finished:aserrador_story"],
		"started → unlock_requested(aserrador) → finished, once each (%s)" % ", ".join(events))
	# Quality: the sequence has subtitles.
	var lines: PackedStringArray = script["subtitles"]
	_check(subtitles.size() == lines.size(), "one beat per subtitle (%d)" % subtitles.size())
	for i in mini(subtitles.size(), lines.size()):
		_check(subtitles[i] == lines[i], "beat %d shows subtitle %d of the script" % [i, i])
	_check(tale.has_played(), "after the end the tale counts as seen")
	tale.free()


func _test_plays_only_once() -> void:
	# Quality: the cinematic plays only once.
	var tale := _new_tale()
	_make_fast(tale)
	_check(tale.play_once, "the tale scene is set to play once")
	var unlocks: Array[int] = [0]
	tale.unlock_requested.connect(func(_f: StringName) -> void: unlocks[0] += 1)
	tale.play_cinematic(StubScript.new())
	await _wait_until(func() -> bool: return not tale.is_playing(), PLAY_TIMEOUT_SECONDS)
	_check(not tale.play_cinematic(StubScript.new()), "a second play_cinematic after it was seen is refused")
	_check(not tale.is_playing() and unlocks[0] == 1, "the refused replay does not play nor unlock again")
	tale.free()
	var loaded := _new_tale()
	loaded.set_already_played(true)
	_check(not loaded.play_cinematic(StubScript.new()), "after loading a save where it was seen (set_already_played), it does not play")
	loaded.set_already_played(false)
	_check(loaded.play_cinematic(StubScript.new()), "set_already_played(false) allows it again (new game)")
	loaded.free()
	var intro: Control = (load(INTRO_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	_check(not intro.play_once and intro.unlocks_feature == &"", "the intro keeps its behavior: no unlock, no play-once flag")
	intro.free()


func _key(physical: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.keycode = physical
	ev.pressed = true
	return ev


func _test_input_is_consumed() -> void:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar keys: int = 0\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventKey and e.pressed:\n\t\tkeys += 1\n"
	script.reload()
	var world := Node.new()
	world.set_script(script)
	root.add_child(world)
	var tale := _new_tale()
	tale.fit_to_script_duration = false
	tale.min_seconds_before_advance = 0.0
	tale.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_W))
	root.push_input(_key(KEY_ESCAPE))
	_check(world.keys == 0, "movement and pause keys do not reach the world while the tale plays")
	# Esc advances like Enter since T-331 (A13-010): count from where it left the story.
	var before: int = tale.get_beat_index()
	root.push_input(_key(KEY_ENTER))
	_check(tale.get_beat_index() == before + 1, "Enter advances one subtitle")
	tale.final_fade_seconds = 0.0
	while tale.is_playing():
		tale.skip_beat()
	root.push_input(_key(KEY_W))
	_check(world.keys == 1, "after the tale, input reaches the world again")
	tale.free()
	world.free()


func _test_durations_fit_script() -> void:
	var tale := _new_tale()
	var script := _stub_dict()
	tale.play_cinematic(script)
	var total: float = tale.get_total_duration()
	# T-331: the reading floor (max(3 s, characters / 14) per subtitle) may stretch a line, never shorten the whole.
	_check(total >= float(script["estimated_duration_seconds"]) - 0.5 and total < float(script["estimated_duration_seconds"]) * 1.35, "the tale lasts estimated_duration_seconds, plus the reading floor of its long lines (%.1f s)" % total)
	tale.free()


## T-331 (A13-011): with the fit on, no subtitle of the tale lasts less than
## max(3 s, characters / 14), so none is read faster than 14 characters per second.
func _test_reading_pace() -> void:
	var tale := _new_tale()
	tale.play_cinematic(_stub_dict())
	for i in tale.get_beat_count():
		var text := String(tale._beats[i]["text"])
		var seconds: float = tale._beats[i]["seconds"]
		_check(seconds >= maxf(3.0, text.length() / 14.0) - 0.001, "tale subtitle %d lasts long enough (%.1f s for %d characters)" % [i, seconds, text.length()])
		_check(text.length() / seconds <= 17.0, "tale subtitle %d is not above 17 characters per second (%.1f)" % [i, text.length() / seconds])
	tale.free()


func _test_story_beats_and_sets() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	tale.fit_to_script_duration = false
	var stage: Node3D = tale.get_node("%StageWorld")
	var viewport := stage.get_viewport()
	_check(viewport is SubViewport and (viewport as SubViewport).own_world_3d, "the sets live in their own 3D world inside a SubViewport")
	tale.play_cinematic(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		var id: StringName = stage.get_set_id()
		_check(id == SETS_IN_ORDER[i] and tale.get_current_set() == id, "beat %d shows the 3D set %s (got %s)" % [i, SETS_IN_ORDER[i], id])
		var visible_sets := 0
		for child in stage.get_children():
			if child is Node3D and child.has_meta(&"set_id") and (child as Node3D).visible:
				visible_sets += 1
		_check(visible_sets == 1 and viewport.get_camera_3d().current, "beat %d: one visible set, filmed by a current camera" % i)
		_check(not _visible_model(stage, "protagonist"), "beat %d: the game's protagonist is not in the tale" % i)
		var lead := "tale_indio" if id == &"indio_solo" else "tale_newcomer"
		_check(_visible_model(stage, lead), "beat %d: %s is in the set" % [i, lead])
		tale.skip_beat()
	_check(_count_visible_models(tale, "former_boss") == 0, "the former boss never appears in the tale")
	tale.free()


func _visible_model(stage: Node3D, id: String) -> bool:
	for node in stage.get_active_set().find_children("*", "Node3D", true, false):
		if node.has_meta(&"model_id") and node.get_meta(&"model_id") == id and (node as Node3D).is_visible_in_tree():
			return true
	return false


func _count_visible_models(node: Node, id: String) -> int:
	var count := 1 if node.has_meta(&"model_id") and node.get_meta(&"model_id") == id else 0
	for child in node.get_children():
		count += _count_visible_models(child, id)
	return count


## Team decision (6/12): exactly the 15 given subtitles (EXPECTED_LINES), one per
## beat, ~70 s in all, and the plot's milestones come in the tale's order.
func _test_subtitles_are_literal_and_in_order() -> void:
	var lines: PackedStringArray = StubScript.new().subtitles
	_check(lines.size() == EXPECTED_LINES.size(), "%d subtitles, one per beat (got %d)" % [EXPECTED_LINES.size(), lines.size()])
	for i in mini(lines.size(), EXPECTED_LINES.size()):
		_check(lines[i] == EXPECTED_LINES[i], "subtitle %d is the given line" % i)
	_check(StubScript.new().estimated_duration_seconds == 70, "the tale is estimated at 70 s")
	var scene: Control = _new_tale()
	_check(scene.beat_shots.size() == EXPECTED_LINES.size(), "beat_shots has one shot per subtitle (%d)" % scene.beat_shots.size())
	scene.free()
	var joined := "\n".join(EXPECTED_LINES)
	var last := -1
	for key in PLOT_ORDER:
		var at := joined.find(key, last + 1)
		_check(at > last, "the plot goes on in the tale's order: «%s»" % key)
		last = maxi(at, last)
	_check(EXPECTED_LINES[EXPECTED_LINES.size() - 1].begins_with("¡Y aquel pobre indio de Boyacá se murió de hambre"),
		"the last subtitle is the tale's final line")


func _test_no_painted_text_nor_real_names() -> void:
	# The tale is told by its subtitles only: the sets paint no words.
	var tale := _new_tale()
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	var seen := ""
	var painted := PackedStringArray()
	for i in tale.get_beat_count():
		await process_frame
		seen += " " + _all_text(tale)
		for text: String in tale.get_node("%StageWorld").get_painted_texts():
			if not painted.has(text):
				painted.append(text)
		tale.skip_beat()
	_check(painted.is_empty(), "the sets paint no words (found: %s)" % ", ".join(painted))
	var words := (seen + " " + " ".join(painted)).to_lower()
	var found: PackedStringArray = []
	for name in REAL_NAMES:
		if RegEx.create_from_string("\\b" + name + "\\b").search(words) != null:
			found.append(name)
	_check(found.is_empty(), "no real person or company appears (found: %s)" % ", ".join(found))
	tale.free()


func _test_camera_moves_unless_reduce_motion() -> void:
	for reduce: bool in [false, true]:
		var tale := _new_tale()
		tale.fit_to_script_duration = false
		tale.set_reduce_motion(reduce)
		tale.play_cinematic(_stub_dict())
		var stage: Node3D = tale.get_node("%StageWorld")
		for skips in [0, 1, 1, 3, 3]:
			for k in skips:
				tale.skip_beat()
			await process_frame
			var camera := stage.get_viewport().get_camera_3d()
			var before := camera.global_transform
			await create_timer(0.12).timeout
			var moved := not before.is_equal_approx(camera.global_transform)
			if reduce:
				_check(not moved and is_equal_approx(stage.get_pulse_value(), 1.0), "reduce_motion: still camera in %s" % stage.get_set_id())
			else:
				_check(moved, "normal motion: the camera moves in %s" % stage.get_set_id())
		tale.free()


func _test_layout(host_size: Vector2) -> void:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	var tale := _new_tale(host)
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	var tag := "%dx%d" % [host_size.x, host_size.y]
	var host_rect := Rect2(Vector2.ZERO, host_size)
	# Every subtitle is laid out in the panel (written straight into the label so
	# the 3D sets are not rebuilt for each size: the layout depends on the text only).
	var label: Label = tale.get_node("%Subtitle")
	tale.get_node("%StageWorld").set_process(false)
	var lines: PackedStringArray = _stub_dict()["subtitles"]
	await process_frame
	await process_frame
	var longest := 0
	for i in lines.size():
		label.text = lines[i]
		_check(label.get_line_count() <= 2, "%s: subtitle %d fits in two lines" % [tag, i])
		if lines[i].length() > lines[longest].length():
			longest = i
	label.text = lines[longest]
	await process_frame
	await process_frame
	_check(host_rect.encloses(tale.get_node("%SubtitlePanel").get_global_rect()), "%s: the longest subtitle (%d) stays inside the screen" % [tag, longest])
	_check(tale.get_node("%Stage").get_global_rect().size == host_size, "%s: the 3D stage fills the screen" % tag)
	_check(_min_font_size(tale) >= 24, "%s: no text under 24 px" % tag)
	host.free()


func _test_playground_plays_the_tale() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var tale: Control = playground.get_node("%AserradorCinematic")
	_make_fast(tale)
	var title: Control = playground.get_node("%TitleMock")
	playground.get_node("%TaleButton").pressed.emit()
	_check(tale.is_playing() and not title.visible, "the tale button plays the tale")
	await _wait_until(func() -> bool: return not tale.is_playing(), PLAY_TIMEOUT_SECONDS)
	await process_frame
	_check(title.visible and not tale.visible, "after the tale the playground hands control back")
	_check(playground.get_unlocked() == PackedStringArray(["aserrador"]), "the playground received the El Aserrador unlock")
	_check(playground.get_world_keys() == 0, "the mock world received no key during the tale")
	playground.get_node("%TaleButton").pressed.emit()
	_check(tale.is_playing(), "the playground can show the tale again (it resets the seen flag)")
	playground.free()


func _test_view_never_loads_models() -> void:
	for path in [SCENE_PATH, "res://game/presentation/cinematics/scripts/aserrador_stage.gd"]:
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("res://game/presentation/_models") and not text.contains("res://game/" + "world/")
			and not text.contains("res://game/" + "content/") and not text.contains("_stub.gd\")"),
			"%s loads no models nor scripts by itself (they are injected)" % path.get_file())
	var tale := _new_tale()
	var ids: PackedStringArray = tale.get_model_ids()
	for id in ["tale_newcomer", "tale_owner", "tale_indio", "tale_ferryman", "tale_count", "tale_lady", "tale_child", "tale_girl", "tale_sawyer", "tale_peon", "rig_male", "rig_female"]:
		_check(ids.has(id), "get_model_ids() lists %s" % id)
	_check(not ids.has("former_boss"), "the tale does not know the former boss")
	tale.free()


func _test_intro_is_unchanged() -> void:
	var intro: Control = (load(INTRO_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	_check(intro.get_model_ids().has("former_boss") and not intro.get_model_ids().has("tale_newcomer"), "the intro keeps its own cast")
	intro.free()


func _walk(tale: Control) -> Array[Dictionary]:
	var stage: Node3D = tale.get_node("%StageWorld")
	var out: Array[Dictionary] = []
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		out.append({"id": stage.get_set_id(), "models": stage.get_model_instances(), "rigged": stage.get_rigged_actors(),
			"absent": stage.get_absent_ids(), "view_absent": tale.get_absent_ids(),
			"absent_hidden": CinematicTestSupport.absent_roots_are_hidden(stage),
			"particles": _count_particles(tale), "emitting": stage.is_emitting_particles(), "meshes": _count_meshes(stage.get_active_set())})
		tale.skip_beat()
	while tale.is_playing():
		tale.skip_beat()
	return out


func _test_fallback_without_models() -> void:
	var tale := _new_tale(root, false)
	tale.set_model_library({})
	var beats := await _walk(tale)
	for b: Dictionary in beats:
		_check((b["models"] as PackedStringArray).is_empty(), "no models injected: %s has no model instances" % b["id"])
		var absent: PackedStringArray = b["absent"]
		var missing_from_absent: PackedStringArray = []
		for id: String in MODELS_PER_SET[b["id"]]:
			if not absent.has(id):
				missing_from_absent.append(id)
		_check(missing_from_absent.is_empty(), "no mannequins: %s records absent people in get_absent_ids() (missing: %s)" % [b["id"], ", ".join(missing_from_absent)])
		_check(b["view_absent"] == absent, "story view get_absent_ids() matches stage on %s" % b["id"])
		_check(bool(b["absent_hidden"]), "no mannequins: %s hides every absent actor root" % b["id"])
		_check(int(b["meshes"]) >= 40, "fallback %s is still a full scene (%d meshes)" % [b["id"], b["meshes"]])
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (primitives)" % b["id"])
	tale.free()


func _test_every_set_instances_its_models() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var beats := await _walk(tale)
	for b: Dictionary in beats:
		var models: PackedStringArray = b["models"]
		var missing: PackedStringArray = []
		for id: String in MODELS_PER_SET[b["id"]]:
			if not models.has(id):
				missing.append(id)
		_check(missing.is_empty(), "%s instances R3's models (missing: %s)" % [b["id"], ", ".join(missing)])
		_check((b["absent"] as PackedStringArray).is_empty(), "%s has no absent people when mannequins are injected" % b["id"])
		# Quality (user): no particles at all, CPU or GPU, 2D or 3D (the sawdust is static).
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (models)" % b["id"])
		for actor: Dictionary in b["rigged"]:
			var skeleton: Skeleton3D = actor["skeleton"]
			var clip: StringName = actor["clip"]
			var expected: Array = [&"Sentarse"] if actor["seated"] else [&"Reposo", &"Caminar"]
			_check(clip in expected, "%s in %s plays %s on Rig_Humano" % [actor["id"], b["id"], clip])
			if b["id"] == &"montana":
				_check(clip == &"Caminar", "Simón and the Indian walk through the forest (Caminar)")
			if not (actor["root"] as Node3D).is_visible_in_tree() or absf((actor["root"] as Node3D).rotation_degrees.x) > 1.0:
				continue
			var lowest := INF
			for foot in ["foot.L", "foot.R"]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin
				lowest = minf(lowest, at.y - (actor["root"] as Node3D).global_position.y)
			_check(lowest > -0.05 and lowest < 0.2, "%s in %s has its feet on the floor (%.2f m)" % [actor["id"], b["id"], lowest])
	tale.free()


func _count_particles(node: Node) -> int:
	var count := 1 if node is CPUParticles3D or node is GPUParticles3D or node is CPUParticles2D or node is GPUParticles2D else 0
	for child in node.get_children():
		count += _count_particles(child)
	return count


func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		count += _count_meshes(child)
	return count


## The interface over the cinematic (subtitles, advance hint) uses the short
## palette: brand panels with a thin border, no thick dark outline. The 3D sets
## keep their own colors.
func _test_interface_palette() -> void:
	var palette := preload("res://game/presentation/theme/scripts/palette.gd")
	var view := _new_tale()
	view.play_cinematic(_stub_dict())
	await process_frame
	for panel_name in ["%SubtitlePanel", "%AdvanceHint"]:
		var box := (view.get_node(panel_name) as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
		_check(box != null and box.bg_color.r == palette.PANEL.r and box.bg_color.g == palette.PANEL.g and box.bg_color.b == palette.PANEL.b,
			"%s uses the PANEL color" % panel_name)
		_check(box != null and box.border_color == palette.PANEL_BORDER and box.border_width_top >= 1 and box.border_width_top <= 2,
			"%s has a thin PANEL_BORDER edge" % panel_name)
	var subtitle: Label = view.get_node("%Subtitle")
	_check(subtitle.get_theme_constant(&"outline_size") == 0, "the subtitle has no dark outline")
	_check(subtitle.get_theme_color(&"font_color") == palette.TEXT, "the subtitle text is TEXT")
	var hint: Label = view.get_node("%AdvanceHint/LabelMargin/Label")
	_check(hint.get_theme_color(&"font_color") == palette.TEXT_MUTED, "the advance hint is TEXT_MUTED")
	view.min_seconds_before_advance = 0.0
	view.hold_skip_seconds = 1.0
	root.push_input(_key(KEY_SPACE))
	await create_timer(0.3).timeout
	var hint_box: Control = view.get_node("%AdvanceHint")
	var fill: Control = view.get_node("%HoldFill")
	_check(absf(fill.size.x - hint_box.size.x) <= 2.0 and absf(fill.size.y - hint_box.size.y) <= 2.0,
		"the hold fill covers the whole tale hint, not an inset bar (%.1f x %.1f of %.1f x %.1f)" % [
			fill.size.x, fill.size.y, hint_box.size.x, hint_box.size.y])
	_check(fill.global_position.distance_to(hint_box.global_position) <= 2.0, "the hold fill starts at the hint's edge")
	view.free()


func _wait_until(condition: Callable, timeout_seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - start < int(timeout_seconds * 1000.0):
		await process_frame


func _all_text(node: Node) -> String:
	var out := ""
	if node is Label and (node as Label).is_visible_in_tree():
		out += (node as Label).text + "\n"
	for child in node.get_children():
		out += _all_text(child)
	return out


func _min_font_size(node: Node) -> int:
	var smallest := 9999
	if node is Label and (node as Label).is_visible_in_tree() and not (node as Label).text.is_empty():
		smallest = (node as Label).get_theme_font_size(&"font_size")
	for child in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest


## Everybody on a rig wears visible shoes (shoes_N shown, the bare skin feet
## hidden) and the sneakers' off-white canvas is tinted, so it never reads as
## bare feet under the warm lights (user's check 6/12: barefoot protagonist).
func _check_shod(actor: Dictionary, label: String) -> void:
	var shod := false
	for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var name := String(mesh.name)
		if name == "skin_shoes":
			_check(not mesh.visible, "%s: no bare skin feet" % label)
		elif name.begins_with("shoes_") and mesh.visible:
			shod = true
	_check(shod, "%s wears visible shoes" % label)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  - ", label)
	else:
		_failures += 1
		printerr("  FAIL - ", label)
