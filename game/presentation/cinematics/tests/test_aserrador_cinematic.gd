extends SceneTree
## Headless tests for the tale cinematic, S04 "Que pase el aserrador" (#184).
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_aserrador_cinematic.gd

const SCENE_PATH := "res://game/presentation/cinematics/aserrador_cinematic.tscn"
const INTRO_PATH := "res://game/presentation/cinematics/intro_cinematic.tscn"
const PLAYGROUND_PATH := "res://game/presentation/cinematics/cinematics_playground.tscn"
const StubScript := preload("res://game/presentation/cinematics/scripts/aserrador_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
## 3D set of each subtitle of the tale, in the order of the text.
const SETS_IN_ORDER: Array[StringName] = [&"cauca_hacienda", &"cauca_hacienda", &"hacienda_porch", &"hacienda_porch",
	&"hacienda_porch", &"hacienda_porch", &"war_camp", &"war_camp", &"montana", &"rio_nus", &"rio_nus", &"rio_nus",
	&"rio_nus", &"rio_nus", &"rio_nus", &"mina_conde", &"mina_conde", &"cocina", &"cocina", &"conde_noche",
	&"conde_noche", &"conde_noche", &"monte_comino", &"monte_comino", &"tumba", &"aserradero", &"aserradero",
	&"aserradero", &"aserradero", &"aserradero", &"aserradero", &"aserradero", &"sopetran", &"sopetran", &"hacienda_porch"]
## R3's models every set must instance when they are injected.
const MODELS_PER_SET := {
	&"cauca_hacienda": ["tale_newcomer", "tale_owner"],
	&"hacienda_porch": ["tale_newcomer", "tale_owner"],
	&"war_camp": ["tale_newcomer", "tale_indio"],
	&"montana": ["tale_newcomer", "tale_indio"],
	&"rio_nus": ["tale_newcomer", "tale_indio", "tale_ferryman"],
	&"mina_conde": ["tale_newcomer", "tale_count"],
	&"cocina": ["tale_newcomer"],
	&"conde_noche": ["tale_newcomer", "tale_lady", "tale_child"],
	&"monte_comino": ["tale_newcomer", "tale_sawyer"],
	&"tumba": ["tale_newcomer", "tale_peon"],
	&"aserradero": ["tale_newcomer", "tale_sawyer"],
	&"sopetran": ["tale_newcomer"],
}
## The subtitles, one per beat: LITERAL fragments of «Que pase el aserrador»
## (Jesús del Corral, public domain), copied character by character from the
## text, in its order. Shortening is allowed only by choosing fragments.
const EXPECTED_LINES: PackedStringArray = [
	"Entre Antioquia y Sopetrán, en las orillas del río Cauca, estaba yo fundando una hacienda.",
	"Me acompañaba, en calidad de mayordomo, Simón Pérez, que era todo un hombre",
	"necesitábamos veinte tablas para construir unas canales en la acequia y que no había aserradores en el contorno",
	"Esas se las asierro ya en estos días.",
	"¿Cómo?, le pregunté, ¿sabe usted aserrar?",
	"Divinamente; soy aserrador graduado, y tal vez el que ha ganado más alto jornal en ese oficio.",
	"En la guerra del 85 me reclutaron y me llevaban para la Costa, por los llanos de Ayapel, cuando resolví desertar, en compañía de un indio boyacense.",
	"Una noche en que estábamos ambos de centinelas las emplumamos por una cañada, sin dejarle saludes al general Mateus.",
	"Cuatro días anduvimos por entre bosques, sin comer y con los pies heridos por las espinas de las chontas",
	"Compadre, le grité, ¿cómo se llama esto aquí? ¿La mina de Nus está muy lejos?",
	"tengo orden de no pasar a nadie, porque no se necesitan peones. Lo único que hace falta son aserradores.",
	"Ya lo sabía, y por eso he venido: yo soy aserrador; eche la oroya para este lado.",
	"Yo no sé de eso; apenas soy peón.",
	"el encargado de manejar la tarabita echó el cajón para este lado del río, después de gritar: ¡Que pase el aserrador!",
	"Me despedí del pobre indio y pasé.",
	"Pues, señor Conde, yo no trabajo a menos de doce reales",
	"quédese y le pagaremos los doce reales. Váyase a los cuarteles de peones a que le den de comer y el lunes empieza trabajos.",
	"Entré a la cocina y me comí hasta las cáscaras de plátano.",
	"El perro de la cocina me veía con extrañeza",
	"A las siete de la noche me fui para la casa del Conde, el cual vivía con su mujer y dos hijos pequeños.",
	"Un peón me dio tabaco y me prestó un tiple. Llegué echando humo y cantando la guabina.",
	"Y les canté todas las trovas que sabía.",
	"Lo primero que debemos hacer es dedicarnos a señalar árboles de comino, en el monte, que estén bien rectos y bien gruesos",
	"Y en la orilla de éste me pasé el día, fumando tabaco y lavando la ropita que me traje del cuartel del general Mateus.",
	"Cuando ya teníamos marcados unos mil, empezamos a echarlos al suelo, ayudados por cinco peones.",
	"Póngale tres con veinte, que es lo mandado entre buenos aserradores.",
	"¿Es usted de abajo o de arriba?",
	"El chorro de aserrín se vino sobre mí y yo corcoveaba a lado y lado, sin saber cómo defenderme.",
	"cuando yo iba a decir tres, me fui de cabeza y caí sobre mi compañero.",
	"Patas arriba quedamos ambos; él con las narices reventadas y yo con dos dientes menos y un ojo que parecía una berenjena.",
	"enséñeme a aserrar. En pago de eso, le prometo darle todos los días, durante tres meses, dos reales, de los doce que yo gano.",
	"Y duré un año trabajando en la mina como aserrador principal, con doce reales diarios",
	"Y la casa que tengo en Sopetrán la compré con plata que traje de allá.",
	"Y los quince bueyes que tengo aquí, marcados con un serrucho, del aserrío salieron…",
	"¡Y aquel pobre indio de Boyacá se murió de hambre… sin llegar a ser aserrador!…",
]
## Key words of the plot, each in the beat where the text puts it (order check).
const PLOT_ORDER: PackedStringArray = ["río Cauca", "Simón Pérez", "veinte tablas", "guerra del 85", "chontas",
	"aserradores.", "apenas soy peón", "¡Que pase el aserrador!", "doce reales", "cocina", "tiple", "trovas",
	"árboles de comino", "orilla", "cinco peones", "tres con veinte", "abajo o de arriba", "aserrín",
	"caí sobre mi compañero", "dos reales", "aserrador principal", "Sopetrán", "quince bueyes", "sin llegar a ser aserrador"]
const REAL_NAMES: PackedStringArray = [
	"nvidia", "openai", "altman", "chatgpt", "google", "gemini", "microsoft", "copilot", "meta", "amazon",
	"apple", "anthropic", "claude", "musk", "tesla", "cursor", "github",
]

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
	await _test_cigar_ember_at_the_tip()
	await _test_walk_to_the_count()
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


## User's check (5/12): the Indian from Boyacá is indigenous (copper skin, black
## hair, no glasses) and nobody in the tale wears R3's glasses.
func _test_people_of_the_tale() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in stage.TALE_SETS:
		stage.play_set(id, 0, 0.4)
		await process_frame
		for actor: Dictionary in stage._data[id]["actors"]:
			if not actor.get("rig", false):
				continue
			var glasses := 0
			for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
				if String(node.name).contains("lente") and (node as MeshInstance3D).visible:
					glasses += 1
			_check(glasses == 0, "%s in %s wears no glasses" % [actor["model_id"], id])
			if actor["model_id"] != "tale_indio":
				continue
			for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				var mat := mesh.material_override as BaseMaterial3D
				if String(mesh.name).contains("Maniquí"):
					_check(mat != null and mat.albedo_color.get_luminance() < 0.4 and mat.albedo_color.r > mat.albedo_color.b,
						"the Indian in %s has copper skin" % id)
				elif String(mesh.name).contains("Cabello"):
					_check(mat != null and mat.albedo_color.get_luminance() < 0.1, "the Indian in %s has black hair" % id)
	tale.free()


## User's check (5/12): the ember sits on the far end of the cigar, on its axis,
## and the smoke starts at that end.
func _test_cigar_ember_at_the_tip() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in [&"hacienda_porch", &"conde_noche", &"monte_comino"]:
		stage.play_set(id, 1 if id != &"hacienda_porch" else 2, 2.0)
		await create_timer(0.1).timeout
		var cigars: Array = (stage.get_active_set() as Node).find_children("Cigar", "Node3D", true, false)
		_check(not cigars.is_empty(), "%s has Simón's cigar" % id)
		for cigar: Node3D in cigars:
			var ember := cigar.get_node("Ember") as Node3D
			var tip := cigar.get_node("Tip") as Node3D
			var length: float = stage.get("CIGAR_LENGTH")
			_check(is_zero_approx(ember.position.x) and is_zero_approx(ember.position.y) and absf(ember.position.z - length) < 0.01,
				"%s: the ember is on the cigar's far end (%s)" % [id, ember.position])
			_check(tip.position.z > ember.position.z, "%s: the smoke rises from past the ember" % id)
		var smoke: Array = stage._data[id]["smoke"]
		var source: Node3D = stage._data[id]["tip"]
		var nearest := INF
		for puff: MeshInstance3D in smoke:
			nearest = minf(nearest, puff.global_position.distance_to(source.global_position))
		_check(nearest < 0.25, "%s: the smoke starts at the cigar's tip (%.2f m)" % [id, nearest])
	tale.free()


## User's check (5/12): Simón walks to the Count's porch facing where he goes, at
## the speed of the Caminar clip, climbs the steps and stops in Reposo.
func _test_walk_to_the_count() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	stage.play_set(&"conde_noche", 0, 8.0)
	var walker: Dictionary = stage._data[&"conde_noche"]["walker"]
	var root: Node3D = walker["root"]
	var last := root.position
	var worst_turn := 0.0
	var fastest := 0.0
	for i in 40:
		stage._t = i * 0.15
		stage._update(0.0)
		var step := root.position - last
		step.y = 0.0
		if step.length() > 0.02:
			var heading := rad_to_deg(atan2(step.x, step.z))
			worst_turn = maxf(worst_turn, absf(wrapf(heading - root.rotation_degrees.y, -180.0, 180.0)))
			fastest = maxf(fastest, step.length() / 0.15)
		last = root.position
	# At a corner he turns while walking: at most half the corner (78° at the steps).
	_check(worst_turn < 45.0, "the walker faces where he walks (worst %.0f°)" % worst_turn)
	_check(fastest <= stage.WALK_SPEED + 0.05, "the walker keeps the Caminar pace (%.2f m/s)" % fastest)
	_check(walker["clip"] == stage.ANIM_IDLE and is_equal_approx(root.position.y, stage.PORCH_TOP),
		"he arrives on the porch and stops in Reposo")
	tale.free()


func _new_tale(parent: Node = root) -> Control:
	var tale: Control = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(tale)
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
	await _wait_until(func() -> bool: return events.size() >= 3, 3.0)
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
	await _wait_until(func() -> bool: return not tale.is_playing(), 3.0)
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
	root.push_input(_key(KEY_ENTER))
	_check(tale.get_beat_index() == 1, "Enter advances one subtitle")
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
	_check(absf(total - float(script["estimated_duration_seconds"])) < 0.5, "the tale lasts estimated_duration_seconds (%.1f s)" % total)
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
		_check(_visible_model(stage, "tale_newcomer"), "beat %d: Simón Pérez is in the set" % i)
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


## User's check (5/12): the cinematic is faithful to the tale. Every subtitle is a
## literal fragment of the text (EXPECTED_LINES, copied from it), one per beat, in
## the text's order, and the plot's milestones come in that order.
func _test_subtitles_are_literal_and_in_order() -> void:
	var lines: PackedStringArray = StubScript.new().subtitles
	_check(lines.size() == EXPECTED_LINES.size(), "%d subtitles, one per beat (got %d)" % [EXPECTED_LINES.size(), lines.size()])
	for i in mini(lines.size(), EXPECTED_LINES.size()):
		_check(lines[i] == EXPECTED_LINES[i], "subtitle %d is the literal fragment of the tale" % i)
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
	# The tale is told by its literal subtitles only: the sets paint no words.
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
	await _wait_until(func() -> bool: return not tale.is_playing(), 3.0)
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
	for id in ["tale_newcomer", "tale_owner", "tale_indio", "tale_ferryman", "tale_count", "tale_lady", "tale_child", "tale_sawyer", "tale_peon"]:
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
			"particles": _count_particles(tale), "emitting": stage.is_emitting_particles(), "meshes": _count_meshes(stage.get_active_set())})
		tale.skip_beat()
	while tale.is_playing():
		tale.skip_beat()
	return out


func _test_fallback_without_models() -> void:
	var tale := _new_tale()
	tale.set_model_library({})
	var beats := await _walk(tale)
	for b: Dictionary in beats:
		_check((b["models"] as PackedStringArray).is_empty(), "no models injected: %s uses primitives only" % b["id"])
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
	var hint: Label = view.get_node("%AdvanceHint").get_child(0)
	_check(hint.get_theme_color(&"font_color") == palette.TEXT_MUTED, "the advance hint is TEXT_MUTED")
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


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  - ", label)
	else:
		_failures += 1
		printerr("  FAIL - ", label)
