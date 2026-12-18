extends "res://game/presentation/cinematics/scripts/ending_stage.gd"
## Low-poly 3D sets of the intro cinematic, S01 "la renuncia" (#183). It reuses
## the ending stage (ending_stage.gd): same camera, environment, lights, R3's
## injected people on Rig_Humano with per-bone gestures, primitive fallbacks and
## helpers; it only adds its own sets, models and gestures through the hooks of
## that script. No particles.
##
## Sets: the protagonist's desk at BuroSoft (diploma, AI chat, the moment he
## stops), the BuroSoft floor (overtime under the "somos familia" banner, the
## former boss, the night alone, three more clients), the boss's office (the
## resignation), the street outside BuroSoft (walking out with a box) and the
## protagonist's home with the balance in red. BuroSoft and its former boss are
## fictional; the former boss appears only here (NAR-016).

## Every set of the intro, in the order it first appears.
const INTRO_SETS: Array[StringName] = [
	&"burosoft_desk",   # 0 diploma and badge, 1 the AI chat answers for him, 2 he stops typing
	&"burosoft_floor",  # 0 overtime under the banner, 1 the boss at his desk, 2 alone at night, 3 three more clients
	&"boss_office",     # the protagonist leaves his badge on the boss's desk
	&"burosoft_street", # he walks out of BuroSoft carrying a box
	&"home_start",      # at home, the laptop shows the balance in red
]
## Model ids the intro uses. `former_boss` is the fictional former boss (no R3
## model of his own yet: the playground maps it to exec_m2.glb).
const INTRO_MODEL_IDS: PackedStringArray = [
	"protagonist", "former_boss", "employee_m1", "employee_m2", "employee_f1", "employee_f2",
	"computer_desk", "office_chair", "monitor", "laptop", "small_plant", "tall_plant",
	"single_bed", "token_guard_poster",
]
## Fallback look of the former boss (white shirt, grey trousers, red tie).
const BOSS_LOOK := {
	"skin": Color(0.78, 0.6, 0.47), "hair": Color(0.32, 0.3, 0.3), "shirt": Color(0.9, 0.91, 0.94),
	"pants": Color(0.33, 0.35, 0.38), "shoes": Color(0.1, 0.1, 0.12), "hair_style": 0,
	"tie": Color(0.8, 0.12, 0.16), "collar": true,
}
const BOSS_TIE := Color(0.8, 0.12, 0.16)
## The intro's people on R3's modular rig. The former boss has no model of his own:
## the male rig with the formal shirt (top 3), grey dress trousers (bottom 6), the
## side-part hair and a red tie on the chest bone (_tie).
const INTRO_CAST := {
	"former_boss": {"sex": "male", "top": 3, "bottom": 6, "hair": 2, "glasses": 0, "shoes": 2, "skin": 2, "hair_color": Color(0.36, 0.34, 0.33)},
}
## Ground speed (m/s) at which R3's Caminar clip plants its feet: walkers advance
## its clock by the distance they cover, so their feet never skate.
const WALK_SPEED := 1.1
## The resignation (boss_office): the boss's desk, where the protagonist stops in
## front of it, and the timeline of the beat in seconds: he walks in, reaches the
## desk top and lets go of the badge, turns round and walks out.
const OFFICE_DESK := Vector3(0.0, 0, -0.95)
const OFFICE_MONITOR := Vector3(-0.4, 0, -1.13)
const OFFICE_BOSS := Vector3(0.18, 0, -1.62)
const RESIGN_FROM := Vector3(0.3, 0, 1.45)
## He stops at the middle of the desk: off-centre (x 0.3) the desk's front leg
## lined up with his hanging right hand in the shot and read as a black stick in it.
const RESIGN_AT := Vector3(0.0, 0, -0.42)
const RESIGN_EXIT := Vector3(-0.3, 0, 2.5)
const RESIGN_ARRIVE := 1.6
const RESIGN_REACH := Vector2(1.8, 2.5)
const RESIGN_RELEASE := 2.6
const RESIGN_BACK := Vector2(2.7, 3.2)
const RESIGN_TURN := Vector2(3.2, 3.8)
## Pace of his first steps as he turns, against a full walk.
const TURN_PACE := 0.5
## The street (burosoft_street): he walks along the sidewalk from x = START to END.
const STREET_START := -4.2
const STREET_END := 2.6
## How far from the middle of the neck the badge cord goes round it.
const LANYARD_NECK := 0.085
## Height of the waistband over the hip joint, behind and in front (see _hem_band).
const LAP_BAND := Vector2(-0.012, 0.045)
const BUROSOFT_BLUE := Color(0.16, 0.45, 0.85)
const BUROSOFT_DARK := Color(0.1, 0.16, 0.32)
const MANILA := Color(0.93, 0.78, 0.45)
const CARDBOARD := Color(0.72, 0.53, 0.33)
const CODE_BLUE := Color(0.1, 0.16, 0.36)

## What each person feels, by set and shot: [second it starts, emotion], in order. The
## emotions are the faces of the mannequins (mannequin_face.gd) or the ones in OWN_FACES.
## The staff keeps one face per set: only who matters changes at a cut (a face takes ~20 ms).
## Anyone not listed wears the face of "others", or their own.
const FEELINGS := {
	"burosoft_desk:0": {"protagonist": [[0.0, "ilusionado"]], "others": [[0.0, "cansado"]]},
	"burosoft_floor:0": {"protagonist": [[0.0, "cansado"]], "former_boss": [[0.0, "falso"]],
		"employee_m1": [[0.0, "cansado"]], "employee_f2": [[0.0, "estresado"]], "others": [[0.0, "agobiado"]]},
	"burosoft_floor:1": {"protagonist": [[0.0, "agobiado"], [2.6, "estresado"]],
		"former_boss": [[0.0, "falso"], [2.4, "mandon"]],
		"employee_m1": [[0.0, "cansado"]], "employee_f2": [[0.0, "estresado"]], "others": [[0.0, "agobiado"]]},
	"burosoft_desk:1": {"protagonist": [[0.0, "pensativo"], [3.2, "cansado"]], "others": [[0.0, "cansado"]]},
	"burosoft_floor:2": {"protagonist": [[0.0, "cansado"]]},
	"burosoft_floor:3": {"protagonist": [[0.0, "agobiado"], [1.0, "sorprendido"], [3.2, "estresado"]],
		"former_boss": [[0.0, "falso"]],
		"employee_m1": [[0.0, "cansado"]], "employee_f2": [[0.0, "estresado"]], "others": [[0.0, "agobiado"]]},
	"burosoft_desk:2": {"protagonist": [[0.0, "cansado"], [1.8, "decidido"]], "others": [[0.0, "cansado"]]},
	"boss_office:0": {"protagonist": [[0.0, "decidido"]], "former_boss": [[0.0, "mandon"], [RESIGN_RELEASE - 0.2, "asustado"]]},
	"burosoft_street:0": {"protagonist": [[0.0, "decidido"], [2.0, "sereno"]]},
	"home_start:0": {"protagonist": [[0.0, "pensativo"], [2.6, "ilusionado"]]},
}
## Seconds the eyes stay closed when a face changes during a shot.
const FEELING_BLINK := 0.12
const OWN_FACES := {
	"falso": {"brows": "sospecha", "eyes": "punto", "mouth": "comercial", "extras": []},
	"mandon": {"brows": "enojadas", "eyes": "punto", "mouth": "triste", "extras": []},
	"agobiado": {"brows": "tristes", "eyes": "punto", "mouth": "nervios", "extras": []},
	"decidido": {"brows": "enojadas", "eyes": "punto", "mouth": "meh", "extras": []},
	"ilusionado": {"brows": "arriba", "eyes": "punto", "mouth": "sonrisa", "extras": []},
	"sereno": {"brows": "neutral", "eyes": "punto", "mouth": "sonrisa", "extras": []},
}

## Balance the protagonist starts with (GDD 1.1.0 p. 15 and 38: fixed at -80).
@export var opening_balance: int = -80
## Name of the fictional company of the intro (painted on its signs).
@export var company_name: String = "BuroSoft"


func _knows_set(id: StringName) -> bool:
	return INTRO_SETS.has(id)


func _model_ids() -> PackedStringArray:
	return INTRO_MODEL_IDS


func _cast_table() -> Dictionary:
	return CAST.merged(INTRO_CAST)


## Palm of hand `side` of a rigged actor in the space of the set being built.
func _palm(a: Dictionary, side: String) -> Vector3:
	var skeleton: Skeleton3D = a["skeleton"]
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("forearm." + side)).origin
	# Along the forearm, not the hand bone's own Y: the mannequin's hand bones
	# point back toward the elbow, which put the "palm" above the wrist.
	var world := skeleton.global_transform * (hand + (hand - wrist).normalized() * 0.07)
	return _into.to_local(world) if _into != null and _into.is_inside_tree() else world


## Walks actor `a` from `from` to `to` (fraction `k`), facing the way it goes, with
## the Caminar clip's clock tied to the distance covered (no skating feet).
func _walk_line(a: Dictionary, from: Vector3, to: Vector3, k: float) -> void:
	var root: Node3D = a["root"]
	root.position = from.lerp(to, k)
	var way := to - from
	root.rotation_degrees.y = rad_to_deg(atan2(way.x, way.z))
	if a.get("rig", false):
		a["clip"] = ANIM_WALK
		a["clip_t"] = k * from.distance_to(to) / WALK_SPEED + float(a["phase"])


## Walkers drive their Caminar clock by the ground they cover (a["clip_t"]).
func _pose_clip(a: Dictionary, t: float) -> void:
	if a.get("clip", &"") == ANIM_WALK and a.has("clip_t"):
		t = a["clip_t"]
	super._pose_clip(a, t)


## Puts the arms of a rigged actor back in their rest pose (drops the clip's arm
## swing), so a held pose (carrying a box) stays rigid on top of Caminar.
func _rest_arms(a: Dictionary) -> void:
	var skeleton: Skeleton3D = a["skeleton"]
	for side: String in ["L", "R"]:
		for bone: String in ["clavicle.", "upper_arm.", "forearm.", "hand."]:
			var i := skeleton.find_bone(bone + side)
			if i >= 0:
				skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


## Shows set `id` and stages shot `shot` (who is where, which props show).
func play_set(id: StringName, shot: int = 0, seconds: float = 6.0) -> void:
	super.play_set(id, shot, seconds)
	if _set_id == id:
		_stage_shot()
		_update(0.0)


## Balance text painted on the laptop: "−80 lucas" (signed, never only by color).
func get_balance_text() -> String:
	return CurrencyFormat.format(opening_balance)


func _build_extra_set(id: StringName) -> void:
	match id:
		&"burosoft_desk":
			_build_desk()
		&"burosoft_floor":
			_build_floor()
		&"boss_office":
			_build_boss_office()
		&"burosoft_street":
			_build_street_exit()
		&"home_start":
			_build_home()


func _animate_extra_set(d: Dictionary, p: float, delta: float) -> void:
	match _set_id:
		&"burosoft_desk":
			_animate_desk(d)
		&"burosoft_floor":
			_animate_floor(d, p)
		&"boss_office":
			_animate_boss_office(d)
		&"burosoft_street":
			_animate_street_exit(d, p, delta)
		&"home_start":
			_animate_home(d, p)
	_show_feelings(d)


# --- Sets -------------------------------------------------------------------------

## The protagonist's cubicle on his first job: this year's diploma on the partition, badge on the chest, the
## monitor with code (0), the AI chat that writes for him (1) or turned off (2).
func _build_desk() -> void:
	_d["env"] = _env_of(Color(0.07, 0.07, 0.15), Color(0.5, 0.48, 0.72), 0.55, Color(0.2, 0.2, 0.4), 0.02)
	_d["shots"] = [
		_shot_of(Vector3(1.45, 1.5, -0.3), Vector3(1.15, 1.42, -0.12), Vector3(-0.4, 1.12, 0.15), Vector3(-0.35, 1.15, 0.2), 46.0),
		_shot_of(Vector3(0.8, 1.62, 1.45), Vector3(0.68, 1.58, 1.25), Vector3(0.0, 1.0, -0.2), Vector3(0.0, 0.98, -0.2), 44.0),
		_shot_of(Vector3(0.95, 1.4, -0.3), Vector3(0.82, 1.38, -0.2), Vector3(-0.1, 1.2, 0.45), Vector3(-0.1, 1.2, 0.45), 40.0),
	]
	_office_room(Color(0.33, 0.33, 0.5))
	for mat: StandardMaterial3D in _into.get_meta(&"ceiling_mats"):
		mat.emission_energy_multiplier = 1.6
	# Desk, monitor, keyboard, the algorithms books and a mug.
	var top := 0.76
	var screen: MeshInstance3D
	var desk := _spawn("computer_desk", Vector3.ZERO)
	if desk != null:
		top = _box_in_set(desk).end.y
	else:
		_box(Vector3(1.25, 0.05, 0.67), Vector3(0, 0.735, 0), Color(0.93, 0.9, 0.96))
		for x: float in [-0.58, 0.58]:
			_box(Vector3(0.05, 0.71, 0.6), Vector3(x, 0.355, 0), GRAPHITE)
	screen = _monitor(Vector3(0, top, -0.16), _glow_mat(CODE_BLUE, 1.2), false)
	_d["keys"] = Vector3(0, top, 0.12)
	_d["screen_mat"] = screen.material_override
	var size := (screen.mesh as BoxMesh).size
	var c := screen.position + Vector3(0, 0, 0.006)
	_d["code"] = _code_lines(c, size)
	_d["chat"] = _chat(c, size)
	_cubicle(top)
	_d["lamp"] = _light(Vector3(-0.4, top + 0.45, -0.05), LAMP, 1.0, 2.6)
	_d["screen_light"] = _light(Vector3(0, top + 0.3, 0.15), Color(0.45, 0.55, 1.0), 1.1, 2.2)
	_light(Vector3(1.0, 1.75, -0.15), Color(1.0, 0.9, 0.8), 1.2, 3.5)
	var hero := _seated("protagonist", Vector3(0, 0, 0.25), 180.0, &"type")
	_badge(hero)
	_d["hero"] = hero
	# A colleague behind, still typing.
	_work_desk(Vector3(1.6, 0, -2.8), _glow_mat(CODE_BLUE, 1.0), false)
	_seated("employee_f1", Vector3(1.6, 0, -2.55), 180.0, &"type")


## What makes the protagonist's place his own, the same in every scene at BuroSoft: the
## partitions with his diploma and notes, the keyboard, his books, his plant and his mug (left
## of the keyboard: the boss drops the folders on the right). `top` is his desk's height.
func _cubicle(top: float) -> void:
	# Cubicle partitions: one behind the monitor, one on the protagonist's left with the diploma.
	var panel := Color(0.42, 0.45, 0.6)
	_box(Vector3(1.9, 1.3, 0.06), Vector3(0, 0.65, -0.48), panel)
	_box(Vector3(1.94, 0.05, 0.09), Vector3(0, 1.31, -0.48), GRAPHITE)
	_box(Vector3(0.06, 1.5, 1.7), Vector3(-0.85, 0.75, 0.35), panel.darkened(0.08))
	_box(Vector3(0.09, 0.05, 1.74), Vector3(-0.85, 1.51, 0.35), GRAPHITE)
	var diploma := _node(_into, Vector3(-0.81, 1.2, -0.05), Vector3(0, 90, 0))
	diploma.name = "Diploma"
	_box(Vector3(0.52, 0.38, 0.03), Vector3.ZERO, Color(0.36, 0.24, 0.16), Vector3.ZERO, diploma)
	_box(Vector3(0.46, 0.32, 0.01), Vector3(0, 0, 0.02), Color(0.97, 0.94, 0.86), Vector3.ZERO, diploma)
	_text("DIPLOMA", Vector3(0, 0.09, 0.03), 0.055, Color(0.3, 0.2, 0.12), Vector3.ZERO, diploma, false)
	_text("Ingeniería de Sistemas", Vector3(0, 0.0, 0.03), 0.04, BUROSOFT_DARK, Vector3.ZERO, diploma, false)
	# Freshly graduated: this year's class, on his first job.
	_text("Promoción 2026", Vector3(-0.05, -0.085, 0.03), 0.03, Color(0.3, 0.2, 0.12), Vector3.ZERO, diploma, false)
	_glow_cyl(0.035, 0.01, Vector3(0.15, -0.09, 0.03), Palette.BRAND_YELLOW, 1.2, 10, Vector3(90, 0, 0), diploma)
	# Sticky notes with tasks on the back partition.
	for i in 5:
		var note := Color(1.0, 0.88, 0.35) if i % 2 == 0 else Color(1.0, 0.6, 0.7)
		_box(Vector3(0.1, 0.1, 0.005), Vector3(-0.75 + i * 0.13, 1.1 + (i % 2) * 0.08, -0.447), note, Vector3(0, 0, -6 + i * 4))
	_box(Vector3(0.44, 0.02, 0.15), Vector3(0, top + 0.01, 0.12), Color(0.16, 0.17, 0.19))
	for row in 3:
		for col in 9:
			_box(Vector3(0.036, 0.012, 0.03), Vector3(-0.17 + col * 0.0425, top + 0.024, 0.08 + row * 0.04), Color(0.694, 0.722, 0.741))
	for i in 3:
		var book: Color = [Color(0.2, 0.42, 0.7), Color(0.75, 0.3, 0.3), Color(0.3, 0.6, 0.45)][i]
		_box(Vector3(0.24, 0.045, 0.17), Vector3(0.44, top + 0.023 + i * 0.046, -0.14), book, Vector3(0, -8 + i * 7, 0))
	_text("ALGORITMOS", Vector3(0.44, top + 0.141, -0.14), 0.028, Palette.TEXT, Vector3(-90, -6, 0), null, false)
	_cyl(0.042, 0.038, 0.1, Vector3(-0.4, top + 0.05, 0.1), BUROSOFT_BLUE).name = "Mug"
	if _spawn("small_plant", Vector3(-0.48, top, -0.2)) == null:
		_cyl(0.08, 0.06, 0.12, Vector3(-0.48, top + 0.06, -0.2), Color(0.75, 0.45, 0.3))


## The BuroSoft floor: rows of desks, the banner, the clock, the boss.
func _build_floor() -> void:
	_d["env"] = _env_of(Color(0.07, 0.07, 0.15), Color(0.5, 0.5, 0.72), 0.55, Color(0.22, 0.22, 0.42), 0.018)
	_d["shots"] = [
		_shot_of(Vector3(-4.2, 2.5, 5.6), Vector3(-2.4, 2.25, 5.0), Vector3(0.2, 1.4, -3.0), Vector3(0.4, 1.5, -3.0), 52.0),
		_shot_of(Vector3(-1.05, 1.62, 2.15), Vector3(-0.75, 1.56, 1.85), Vector3(0.55, 1.35, -0.05), Vector3(0.55, 1.35, -0.05), 46.0),
		_shot_of(Vector3(-2.6, 2.7, 4.6), Vector3(-1.4, 2.1, 3.2), Vector3(0.0, 1.0, -0.4), Vector3(0.0, 1.0, -0.5), 50.0),
		_shot_of(Vector3(-1.5, 2.3, -1.0), Vector3(-1.3, 2.22, -0.85), Vector3(0.42, 1.14, 0.1), Vector3(0.42, 1.16, 0.1), 46.0),
	]
	_office_room(Color(0.35, 0.35, 0.52))
	_d["ceiling_mats"] = _into.get_meta(&"ceiling_mats")
	# Company sign, the "somos familia" banner and the wall clock.
	_box(Vector3(2.3, 0.9, 0.05), Vector3(-4.6, 2.75, -4.86), BUROSOFT_DARK)
	_box(Vector3(0.5, 0.5, 0.03), Vector3(-5.35, 2.75, -4.82), BUROSOFT_BLUE, Vector3(0, 0, 45))
	_text(company_name, Vector3(-4.3, 2.75, -4.81), 0.32, Palette.TEXT)
	var banner := Color(0.86, 0.26, 0.47)
	_box(Vector3(4.6, 0.62, 0.04), Vector3(2.6, 3.62, -4.85), banner)
	_text("¡AQUÍ SOMOS FAMILIA!", Vector3(2.6, 3.62, -4.82), 0.34, Palette.TEXT)
	_d["clock"] = _clock(Vector3(-2.6, 2.75, -4.84))
	# Desks: a back row and the front row with the protagonist in the middle.
	var code := _glow_mat(CODE_BLUE, 1.3)
	_d["code_mat"] = code
	var people: Array[Dictionary] = []
	var cast := [["employee_m1", Vector3(-3.2, 0, -2.6)], ["employee_f1", Vector3(0.0, 0, -2.6)],
		["employee_m2", Vector3(3.2, 0, -2.6)], ["employee_f2", Vector3(-3.2, 0, 0.0)]]
	for entry: Array in cast:
		var at: Vector3 = entry[1]
		_work_desk(at, code, false)
		people.append(_seated(entry[0], at + Vector3(0, 0, 0.25), 180.0, &"type"))
	_work_desk(Vector3(3.2, 0, 0.0), code, true)
	_d["people"] = people
	_work_desk(Vector3.ZERO, code, false, false)
	# The protagonist's desk (the last one spawned): the folders land right of the
	# keyboard, in front of the monitor, in view of shot 3. The primitive desk's top
	# is at 0.795 (a 0.07 slab centered at 0.76).
	var top := 0.795
	var folder_at := Vector2(0.5, 0.28)
	var desk_node: Node3D = null
	for child in _into.get_children():
		if child.get_meta(&"model_id", "") == "computer_desk":
			desk_node = child as Node3D
	if desk_node != null:
		top = _box_in_set(desk_node).end.y
		folder_at = Vector2(0.43, 0.16)
	_d["desk_top"] = top
	_d["keys"] = Vector3(0, top, 0.12)
	_cubicle(top)
	var hero := _seated("protagonist", Vector3(0, 0, 0.25), 180.0, &"type")
	_badge(hero)
	_d["hero"] = hero
	# His own lamp (the only light left at night) and the three new client folders.
	_d["night_lamp"] = _light(Vector3(0.4, top + 0.5, 0.1), LAMP, 1.4, 3.2)
	var folders: Array[Node3D] = []
	for i in 3:
		# Fanned out a little, so the three of them read as three.
		var folder := _node(_into, Vector3(folder_at.x - 0.03 + i * 0.03, top + 0.012 + i * 0.026, folder_at.y + 0.04 - i * 0.04), Vector3(0, -18 + i * 16, 0))
		_box(Vector3(0.32, 0.022, 0.24), Vector3.ZERO, MANILA, Vector3.ZERO, folder)
		_box(Vector3(0.1, 0.024, 0.04), Vector3(-0.08, 0.001, -0.13), MANILA.darkened(0.12), Vector3.ZERO, folder)
		_box(Vector3(0.2, 0.004, 0.03), Vector3(0.0, 0.013, 0.02), Color(0.85, 0.2, 0.2), Vector3.ZERO, folder)
		folder.set_meta(&"rest_y", folder.position.y)
		folders.append(folder)
	_d["folders"] = folders
	# The former boss (fictional): white shirt and red tie.
	var boss := _person("former_boss", Vector3(-1.6, 0, -4.1), 0.0, &"crossed", false, BOSS_LOOK)
	_tie(boss)
	_d["boss"] = boss
	_d["lights"] = [_light(Vector3(-2.0, 3.4, -1.0), Color(0.95, 0.95, 1.0), 1.2, 9.0),
		_light(Vector3(2.5, 3.4, -1.0), Color(0.95, 0.95, 1.0), 1.2, 9.0),
		_light(Vector3(0.5, 2.6, 3.0), Color(1.0, 0.9, 0.8), 0.9, 7.0)]


## The boss's office: the protagonist walks to the boss's desk, leaves his badge
## on it (his hand reaches the desk top), turns round and walks out; the boss
## steps back with his hands up, clear of his monitor (it stands at the far end).
func _build_boss_office() -> void:
	_d["env"] = _env_of(Color(0.08, 0.06, 0.12), Color(0.62, 0.52, 0.62), 0.6, Color(0.3, 0.2, 0.3), 0.012)
	_d["shots"] = [_shot_of(Vector3(2.75, 1.55, 0.35), Vector3(2.55, 1.52, 0.15), Vector3(0.0, 1.05, -0.55), Vector3(0.2, 1.05, -0.5), 52.0)]
	var wall := Color(0.45, 0.36, 0.42)
	_box(Vector3(9, 0.2, 9), Vector3(0, -0.1, 0), Color(0.36, 0.26, 0.22))
	_box(Vector3(4.2, 0.012, 3.0), Vector3(0, 0.006, -0.6), Color(0.55, 0.16, 0.2))
	_box(Vector3(9, 3.6, 0.2), Vector3(0, 1.8, -3.0), wall)
	_box(Vector3(0.2, 3.6, 9), Vector3(-3.6, 1.8, 0), wall.darkened(0.1))
	_box(Vector3(0.2, 3.6, 9), Vector3(3.6, 1.8, 0), wall.darkened(0.1))
	_box(Vector3(9, 0.2, 9), Vector3(0, 3.6, 0), wall.darkened(0.4))
	# Big window with the city at night behind the boss.
	_box(Vector3(3.4, 1.9, 0.08), Vector3(0, 1.95, -2.88), GRAPHITE)
	_glow(Vector3(3.2, 1.7, 0.02), Vector3(0, 1.95, -2.83), Color(0.12, 0.16, 0.42), 0.9)
	for k in 7:
		var h := 0.3 + _rng.randf() * 0.9
		_box(Vector3(0.38, h, 0.01), Vector3(-1.4 + k * 0.47, 1.1 + h * 0.5, -2.815), Color(0.06, 0.06, 0.16))
		_glow(Vector3(0.05, 0.06, 0.005), Vector3(-1.4 + k * 0.47, 1.2 + h * 0.6, -2.808), LAMP, 2.0 if k % 2 == 0 else 0.0)
	_box(Vector3(0.05, 1.7, 0.03), Vector3(0, 1.95, -2.82), GRAPHITE)
	# Company sign and a framed "N.º 1" award on the wall.
	_box(Vector3(1.5, 0.5, 0.04), Vector3(-2.5, 2.6, -2.88), BUROSOFT_DARK)
	_text(company_name, Vector3(-2.5, 2.6, -2.85), 0.22, Palette.TEXT)
	_box(Vector3(0.6, 0.7, 0.04), Vector3(2.4, 2.1, -2.88), Color(0.55, 0.42, 0.18))
	_box(Vector3(0.5, 0.6, 0.01), Vector3(2.4, 2.1, -2.855), Color(0.97, 0.94, 0.86))
	_text("JEFE\nN.º 1", Vector3(2.4, 2.1, -2.845), 0.12, Color(0.45, 0.3, 0.1), Vector3.ZERO, null, false)
	_spawn("tall_plant", Vector3(-2.9, 0, -2.3))
	# The boss's desk; his monitor at its far (left) end, away from where he stands.
	var top := 0.76
	var desk := _spawn("computer_desk", OFFICE_DESK)
	var desk_box := AABB(OFFICE_DESK + Vector3(-0.62, 0, -0.33), Vector3(1.25, 0.76, 0.67))
	if desk != null:
		desk_box = _box_in_set(desk)
		top = desk_box.end.y
	else:
		_box(Vector3(1.25, 0.05, 0.67), OFFICE_DESK + Vector3(0, 0.735, 0), Color(0.36, 0.26, 0.2))
		_box(Vector3(1.2, 0.7, 0.05), OFFICE_DESK + Vector3(0, 0.36, -0.3), Color(0.3, 0.22, 0.17))
	_d["desk_top"] = top
	var screen := _monitor(OFFICE_MONITOR + Vector3(0, top, 0), _glow_mat(CODE_BLUE, 1.0), false)
	var holder := _node_with_model(_into, "monitor")
	# Its screen faces the boss, who works there, not whoever comes in.
	var facing := Transform3D(Basis(Vector3.UP, atan2(OFFICE_BOSS.x - OFFICE_MONITOR.x, OFFICE_BOSS.z - OFFICE_MONITOR.z)), OFFICE_MONITOR + Vector3(0, top, 0)) \
		* Transform3D(Basis.IDENTITY, -(OFFICE_MONITOR + Vector3(0, top, 0)))
	for part: Node3D in [holder, screen]:
		if part != null:
			part.transform = facing * part.transform
	_d["monitor_box"] = _box_in_set(holder) if holder != null else AABB(screen.position - Vector3(0.5, 0.52, 0.06), Vector3(1.0, 0.8, 0.12))
	var mug := Vector3(-0.05, top + 0.055, -0.82)
	_cyl(0.045, 0.04, 0.11, mug, BOSS_TIE)
	# The print lies on the side of the mug that faces the lens, touching it: a flat
	# label on the far side of a round mug stood in the air at its edges.
	var lens: Vector3 = (_d["shots"][0] as Dictionary)["from"]
	var yaw := atan2(lens.x - mug.x, lens.z - mug.z)
	_text("JEFE", mug + Vector3(sin(yaw), 0, cos(yaw)) * 0.0435 + Vector3(0, 0.005, 0), 0.02, Palette.TEXT, Vector3(0, rad_to_deg(yaw), 0), null, false).name = "MugPrint"
	_box(Vector3(0.22, 0.02, 0.16), Vector3(-0.42, top + 0.01, -0.82), MANILA, Vector3(0, 10, 0))
	if _spawn("office_chair", OFFICE_BOSS + Vector3(0, 0, -0.42), 0.0) == null:
		_box(Vector3(0.55, 0.9, 0.12), OFFICE_BOSS + Vector3(0, 0.9, -0.5), Color(0.15, 0.12, 0.18))
	# The boss behind the desk; the protagonist comes in from the door side.
	var boss := _person("former_boss", OFFICE_BOSS, 0.0, &"boss_wait", false, BOSS_LOOK)
	_tie(boss)
	_d["boss"] = boss
	var hero := _person("protagonist", RESIGN_FROM, 180.0, &"walk")
	var hand_badge: Node3D
	var badge := _node(_into, RESIGN_AT + Vector3(0, top + 0.004, -0.42), Vector3(0, -15, 0))
	if hero.get("rig", false):
		hand_badge = _node(_bone_mount(hero, "hand.R"), _hand_rest(hero, "R") + Vector3(0, -0.07, 0.03), Vector3(80, 0, 0))
		# Where the palm lands at the full reach: the badge is left right there.
		var root: Node3D = hero["root"]
		root.position = RESIGN_AT
		root.rotation_degrees.y = 180.0
		_pose_clip(hero, 0.0)
		_resign_reach(hero, 1.0)
		var palm := _palm(hero, "R")
		# Left on the desk top, never past its edge (the palm can end beyond it).
		var inner := desk_box.grow(-0.09)
		badge.position = Vector3(clampf(palm.x, inner.position.x, inner.end.x), top + 0.004,
			clampf(palm.z, inner.position.z, inner.end.z))
		_d["reach_palm"] = palm
		root.position = RESIGN_FROM
	else:
		hand_badge = _node(hero["root"], Vector3.ZERO)
	_badge_card(badge, true)
	_d["desk_badge"] = badge
	_badge_card(hand_badge, false)
	_d["hand_badge"] = hand_badge
	_d["hero"] = hero
	_light(Vector3(1.4, 2.6, 0.9), LAMP, 1.5, 6.0)
	_light(Vector3(0.2, 2.2, -0.2), Color(1.0, 0.92, 0.85), 1.1, 4.0)
	_light(Vector3(0, 2.0, -2.4), Color(0.5, 0.55, 1.0), 0.8, 4.0)


## The street outside BuroSoft at dusk: the protagonist walks along the sidewalk
## (Caminar, feet on it) holding the box in front with both forearms.
func _build_street_exit() -> void:
	_d["env"] = _env_of(Color(0.96, 0.6, 0.5), Color(0.85, 0.66, 0.66), 0.62, Color(0.92, 0.6, 0.55), 0.005, 0.7)
	# The camera pans slower than he walks: he crosses the frame from left to right.
	_d["shots"] = [_shot_of(Vector3(-2.2, 1.7, 6.4), Vector3(0.6, 1.7, 6.4), Vector3(-2.0, 0.95, 1.7), Vector3(0.8, 0.95, 1.7), 50.0)]
	_street_ground(Color(0.36, 0.34, 0.4), CONCRETE)
	_sky(false)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.75, 0.6)
	sun.light_energy = 0.85
	sun.rotation_degrees = Vector3(-25, -50, 0)
	_into.add_child(sun)
	# The BuroSoft tower: glass grid, entrance with a canopy and the company sign.
	var tower := Color(0.42, 0.5, 0.62)
	_box(Vector3(13.0, 16.0, 8.0), Vector3(0, 8.0, -4.1), tower)
	for row in 9:
		for col in 8:
			var lit := _rng.randf() < 0.6
			_glow(Vector3(1.3, 1.1, 0.04), Vector3(-5.6 + col * 1.6, 4.0 + row * 1.35, -0.08),
				Color(0.95, 0.9, 0.7) if lit else Color(0.3, 0.38, 0.55), 1.1 if lit else 0.35)
	_box(Vector3(13.2, 0.25, 8.2), Vector3(0, 3.3, -4.1), BUROSOFT_DARK)
	_box(Vector3(4.6, 0.9, 0.12), Vector3(0, 2.85, 0.0), BUROSOFT_DARK)
	_text(company_name, Vector3(0.25, 2.85, 0.08), 0.6, Palette.TEXT)
	_box(Vector3(0.6, 0.6, 0.05), Vector3(-1.45, 2.85, 0.08), BUROSOFT_BLUE, Vector3(0, 0, 45))
	_glow(Vector3(2.4, 2.3, 0.05), Vector3(0, 1.15, -0.06), Color(0.6, 0.75, 0.9), 0.6)
	_box(Vector3(0.06, 2.3, 0.08), Vector3(0, 1.15, -0.02), GRAPHITE)
	for x: float in [-4.5, -2.6, 2.6, 4.5]:
		_glow(Vector3(1.5, 2.2, 0.05), Vector3(x, 1.2, -0.06), Color(0.55, 0.7, 0.85), 0.5)
	# Street furniture, out of his way (the lamps and trees stand at the curb).
	for x: float in [-7.0, 6.0]:
		_street_lamp(Vector3(x, SIDEWALK_TOP, 3.2), false)
	_tree(Vector3(-5.8, SIDEWALK_TOP, 3.15), Color(0.32, 0.55, 0.3))
	_tree(Vector3(7.6, SIDEWALK_TOP, 3.15), Color(0.3, 0.5, 0.28))
	_car(Vector3(5.0, 0, 6.0), Color(0.3, 0.55, 0.85))
	# The protagonist walking along the sidewalk (on top of it) with his things in a box.
	var hero := _person("protagonist", Vector3(STREET_START, SIDEWALK_TOP, 1.7), 90.0, &"walk_carry")
	if hero.get("rig", false):
		hero["clip"] = ANIM_WALK
		# Measure the carrying pose: the box sits on both forearms, between the hands.
		var carry := _bone_mount(hero, "chest")
		_pose_clip(hero, 0.0)
		_carry_pose(hero)
		var skeleton: Skeleton3D = hero["skeleton"]
		var points: Array[Vector3] = []
		for side: String in ["L", "R"]:
			for bone: String in ["forearm.", "hand."]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone + side)).origin
				points.append(carry.to_local(at))
		var mid := (points[0] + points[1] + points[2] + points[3]) * 0.25
		var width := absf(points[1].x - points[3].x) + 0.1
		_carry_box(carry, mid + Vector3(0, 0.155, 0.03), width)
	_d["hero"] = hero
## Home, at night: the laptop shows the balance in red, a fresh start.
## The starter room of the game (model_playtest_map's House and its starting furniture),
## turned a quarter so its desk wall faces the camera: set (x, z) = house (z, -x), floor
## at 0. Same desk, laptop, chairs, bed and token poster, plus the "Ser mi propio jefe"
## note the house also has; the camera ends inside the laptop screen, where the game
## picks up with the player seated at that desk (SessionFlow._start_at_desk).
func _build_home() -> void:
	_d["env"] = _env_of(Color(0.08, 0.07, 0.1), Color(0.8, 0.72, 0.6), 0.75, Color(0.3, 0.25, 0.2), 0.01)
	_d["shots"] = [_shot_of(HOME_CAM_FROM, HOME_CAM_FROM, HOME_DESK_LOOK, HOME_DESK_LOOK, 50.0)]
	var wall := Color(0.93, 0.82, 0.6)
	var half := Vector2(2.7, 3.025)
	_box(Vector3(half.x * 2.0, 0.2, half.y * 2.0), Vector3(0, -0.1, 0), Color(0.84, 0.77, 0.67))
	_box(Vector3(half.x * 2.0, 0.2, half.y * 2.0), Vector3(0, HOME_CEILING + 0.1, 0), Color(0.6, 0.6, 0.66))
	_box(Vector3(half.x * 2.0, HOME_CEILING, 0.2), Vector3(0, HOME_CEILING * 0.5, -half.y - 0.1), wall)
	_box(Vector3(half.x * 2.0, HOME_CEILING, 0.2), Vector3(0, HOME_CEILING * 0.5, half.y + 0.1), wall.darkened(0.2))
	_box(Vector3(0.2, HOME_CEILING, half.y * 2.0), Vector3(-half.x - 0.1, HOME_CEILING * 0.5, 0), wall.darkened(0.12))
	_box(Vector3(0.2, HOME_CEILING, half.y * 2.0), Vector3(half.x + 0.1, HOME_CEILING * 0.5, 0), wall.darkened(0.08))
	# Baseboards (the house has no socket or power strip, so neither does this room).
	_box(Vector3(half.x * 2.0, 0.08, 0.02), Vector3(0, 0.04, -half.y + 0.01), wall.darkened(0.35))
	_box(Vector3(half.x * 2.0, 0.08, 0.02), Vector3(0, 0.04, half.y - 0.01), wall.darkened(0.35))
	_box(Vector3(0.02, 0.08, half.y * 2.0), Vector3(-half.x + 0.01, 0.04, 0), wall.darkened(0.35))
	_box(Vector3(0.02, 0.08, half.y * 2.0), Vector3(half.x - 0.01, 0.04, 0), wall.darkened(0.35))
	# His diploma by the bed's headboard, as in the house (house (-1.25, 1.42, -2.69)).
	var diploma := _node(_into, Vector3(-half.x + 0.01, 1.305, 1.25), Vector3(0, 90, 0))
	diploma.name = "HomeDiploma"
	_box(Vector3(0.52, 0.38, 0.02), Vector3.ZERO, Color(0.36, 0.24, 0.16), Vector3.ZERO, diploma)
	_box(Vector3(0.46, 0.32, 0.01), Vector3(0, 0, 0.012), Color(0.97, 0.94, 0.86), Vector3.ZERO, diploma)
	_text("DIPLOMA", Vector3(0, 0.09, 0.019), 0.055, Color(0.3, 0.2, 0.12), Vector3.ZERO, diploma, false)
	# The ceiling lamp of the house (CeilingLight at house (0, 2.56, -0.1)).
	_cyl(0.13, 0.09, 0.08, Vector3(-0.1, HOME_CEILING - 0.04, 0), Color(0.97, 0.97, 0.95), 10)
	_light(Vector3(-0.1, HOME_CEILING - 0.3, 0), Color(1.0, 0.92, 0.8), 1.1, 6.0)
	# The desk against the wall, the laptop centred with the chair (house (2.55, -1.42), (2.41, -1.42)).
	var top := 0.76
	var desk := _fitted("computer_desk", Vector3(-1.42, 0, -2.55), 0.0, 1.25)
	if desk != null:
		top = _box_in_set(desk).end.y
	else:
		_box(Vector3(1.25, 0.05, 0.67), Vector3(-1.42, 0.735, -2.55), Color(0.82, 0.66, 0.45))
		for x: float in [-1.98, -0.86]:
			for z: float in [-2.82, -2.28]:
				_box(Vector3(0.05, 0.71, 0.05), Vector3(x, 0.355, z), Color(0.12, 0.12, 0.14))
	_d["desk_top"] = top
	_laptop_balance(HOME_LAPTOP + Vector3(0, top, 0), 0.36)
	# The laptop's keys, low on the desk: the office typing pose put the hands up in its screen.
	_d["keys"] = HOME_LAPTOP + Vector3(0, top - 0.012, 0.08)
	_d["keys_width"] = 0.8
	# The note above the desk, on the wall: it is also in the house.
	_box(Vector3(0.12, 0.12, 0.005), Vector3(-0.95, 1.38, -half.y + 0.004), Palette.BRAND_YELLOW, Vector3(0, 0, -5))
	_text("Ser mi\npropio jefe", Vector3(-0.95, 1.38, -half.y + 0.01), 0.022, OUTLINE, Vector3(0, 0, -5), null, false)
	# The token poster on the side wall of the house, here the desk wall's right half.
	if _fitted("token_guard_poster", Vector3(1.7, 0.935, -half.y + 0.026), 0.0, 0.6) == null:
		_box(Vector3(0.6, 0.9, 0.01), Vector3(1.7, 1.385, -half.y + 0.01), Color(0.85, 0.2, 0.15))
		_box(Vector3(0.5, 0.3, 0.004), Vector3(1.7, 1.55, -half.y + 0.017), Color(0.98, 0.85, 0.3))
		_box(Vector3(0.5, 0.12, 0.004), Vector3(1.7, 1.05, -half.y + 0.017), Color(0.98, 0.85, 0.3))
	# The second chair and the single bed, where the house has them.
	if _fitted("office_chair", Vector3(2.0, 0, 2.35), 0.0, 0.69) == null:
		var seat := Color(0.42, 0.56, 0.64)
		_box(Vector3(0.5, 0.08, 0.5), Vector3(2.0, 0.47, 2.35), seat)
		_box(Vector3(0.48, 0.5, 0.07), Vector3(2.0, 0.78, 2.58), seat)
		_cyl(0.03, 0.03, 0.4, Vector3(2.0, 0.23, 2.35), GRAPHITE)
		for angle: float in [0.0, 72.0, 144.0, 216.0, 288.0]:
			_box(Vector3(0.3, 0.03, 0.04), Vector3(2.0, 0.03, 2.35), GRAPHITE, Vector3(0, angle, 0))
	if _fitted("single_bed", Vector3(-1.51, 0, 2.36), 90.0, 1.09) == null:
		_box(Vector3(2.0, 0.3, 1.0), Vector3(-1.51, 0.15, 2.36), Color(0.55, 0.38, 0.24))
		_box(Vector3(1.9, 0.18, 0.95), Vector3(-1.51, 0.39, 2.36), Color(0.94, 0.94, 0.96))
		_box(Vector3(1.3, 0.05, 0.97), Vector3(-1.21, 0.5, 2.36), Color(0.36, 0.62, 0.82))
		_box(Vector3(0.4, 0.1, 0.6), Vector3(-2.25, 0.53, 2.36), Color(0.97, 0.97, 0.99))
		_box(Vector3(0.08, 0.75, 1.0), Vector3(-2.55, 0.375, 2.36), Color(0.55, 0.38, 0.24))
	# The protagonist on the desk chair, pulled in to the laptop.
	var hero := _seated("protagonist", HOME_SEAT, 180.0, &"type")
	_d["hero"] = hero
	_d["lamp"] = _light(HOME_LAPTOP + Vector3(0, top + 0.3, 0.35), Color(0.6, 0.55, 1.0), 0.9, 2.0)


## Scales a model to `width` (its x size), centred on `pos` with its base there, like
## model_playtest_map._model() sizes the house furniture.
func _fitted(id: String, pos: Vector3, rot_y: float, width: float, parent: Node3D = null) -> Node3D:
	var holder := _spawn(id, pos, rot_y, parent, false)
	if holder == null:
		return null
	var model := holder.get_node("Model") as Node3D
	var box := _bounds(model, model.transform)
	if box.size.x > 0.01:
		var fit := width / box.size.x
		model.scale *= fit
		model.position = (model.position - Vector3(box.get_center().x, box.position.y, box.get_center().z)) * fit
	return holder


# --- Pieces -----------------------------------------------------------------------

## A seated person with a chair under them (R3's office_chair or a primitive seat).
func _seated(id: String, pos: Vector3, rot_y: float, mode: StringName, extra: Dictionary = {}) -> Dictionary:
	var actor := _person(id, pos, rot_y, mode, true, extra)
	_seat(actor)
	_hem_band(actor)
	return actor


## The waistband of a seated person's top, resting on the lap: the cloth and the thighs are
## two bodies that cross, and their edge was a ragged line.
func _hem_band(actor: Dictionary) -> void:
	if not actor.get("rig", false) or _avatar_factory == null:
		return
	var skeleton: Skeleton3D = actor["skeleton"]
	var hip := skeleton.get_bone_global_rest(skeleton.find_bone("thigh.L")).origin.y
	var outfit: Dictionary = actor["look"].get("outfit", {})
	var color: Color = _avatar_factory.garment_color(_avatar_factory.normalize(outfit), "top", Color.GRAY)
	var ring: Array[Vector3] = []
	var reach := PackedFloat32Array()
	for k in 32:
		var angle := k * TAU / 32.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var middle := Vector3(0, hip + lerpf(LAP_BAND.x, LAP_BAND.y, smoothstep(-0.2, 0.9, out.z)), 0)
		var at := _surface_hit(actor, middle + out * minf(0.3, 0.155 / maxf(absf(out.x), 0.01)), -out, middle + out * 0.12)
		ring.append(middle)
		reach.append((at - middle).length())
	# Even all round, and never inside the cloth: the fabric's facets made it ragged.
	var measured := reach.duplicate()
	for turn in 6:
		var before := reach.duplicate()
		for k in 32:
			reach[k] = maxf(measured[k], (before[posmod(k - 1, 32)] + before[k] + before[(k + 1) % 32]) / 3.0)
	var rows: Array[PackedVector3Array] = []
	for k in 33:
		var angle := (k % 32) * TAU / 32.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var at := ring[k % 32] + out * reach[k % 32]
		rows.append(PackedVector3Array([at - out * 0.015 + Vector3(0, -0.028, 0), at + out * 0.012 + Vector3(0, -0.024, 0),
			at + out * 0.013, at + out * 0.008 + Vector3(0, 0.024, 0), at - out * 0.015 + Vector3(0, 0.028, 0)]))
	_sewn(actor, rows, color.darkened(0.12), true, "HemBand")


## The first holder under `parent` of model `id` (null if it was not spawned).
func _node_with_model(parent: Node, id: String) -> Node3D:
	for child in parent.get_children():
		if child.has_meta(&"model_id") and child.get_meta(&"model_id") == id:
			return child as Node3D
	return null


## The BuroSoft badge on a lanyard, on the protagonist's chest.
func _badge(actor: Dictionary) -> void:
	if not actor.get("rig", false):
		return
	var at := _bone_mount(actor, "chest")
	var skeleton: Skeleton3D = actor["skeleton"]
	var neck_y := skeleton.get_bone_global_rest(skeleton.find_bone("neck")).origin.y + 0.03
	var card_y := neck_y - 0.3
	var card := _front_at(actor, 0.0, card_y) + Vector3(0, 0, 0.008)
	# One cord round the neck: up the chest on one side, over the collar, behind the nape
	# and down the other side, lying on the clothes all the way.
	# Each side is measured on its own: the fabric is not the same on both.
	var path: Array[Vector3] = []
	var outward: Array[Vector3] = []
	for side: float in [1.0, -1.0]:
		var half: Array[Vector3] = []
		var half_out: Array[Vector3] = []
		for k in 9:
			# Up the chest, opening from the card's clip to the side of the neck.
			var u := k / 8.0
			var x := lerpf(0.006, LANYARD_NECK, pow(u, 0.8)) * side
			half.append(_front_at(actor, x, lerpf(card_y + 0.055, neck_y - 0.07, u)))
			half_out.append(Vector3(0, 0, 1))
		for k in 4:
			# Over the collar, from the chest to the shoulder's root.
			var tilt := lerpf(0.0, PI * 0.5, (k + 1) / 5.0)
			var out := Vector3(0, sin(tilt), cos(tilt))
			var root_of_neck := Vector3(LANYARD_NECK * side, neck_y - 0.1, 0.0)
			half.append(_surface_hit(actor, root_of_neck + out * 0.15, -out, root_of_neck + out * 0.1))
			half_out.append(out)
		for k in 8:
			# Round the nape, seen from above.
			var angle := lerpf(0.0, -PI * 0.5, k / 7.0)
			var flat := Vector3(cos(angle) * LANYARD_NECK * side, 0, sin(angle) * LANYARD_NECK * 0.95 - 0.01)
			half.append(_surface_hit(actor, flat + Vector3(0, neck_y + 0.02, 0), Vector3.DOWN, flat + Vector3(0, neck_y - 0.03, 0)))
			half_out.append(Vector3.UP)
		if side < 0.0:
			half.pop_back()  # the middle of the nape is already there
			half_out.pop_back()
			half.reverse()
			half_out.reverse()
		path.append_array(half)
		outward.append_array(half_out)
	# The measured points follow every facet of the cloth and the cord looked broken at the
	# collarbone: it is drawn as one even curve that never goes under the fabric.
	for turn in 10:
		var before := path.duplicate()
		for k in range(1, path.size() - 1):
			path[k] = before[k].lerp((before[k - 1] + before[k + 1]) * 0.5, 0.6)
			outward[k] = (outward[k - 1] + outward[k] + outward[k + 1]).normalized()
			var cloth := _surface_hit(actor, path[k] + outward[k] * 0.04, -outward[k], path[k])
			var under := (cloth - path[k]).dot(outward[k])
			if under > 0.0:
				path[k] += outward[k] * under
	var rows: Array[PackedVector3Array] = []
	for k in path.size():
		var along := (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var out := (outward[k] - along * along.dot(outward[k])).normalized()
		var across := along.cross(out) * 0.0038
		rows.append(PackedVector3Array([path[k] - across - out * 0.003, path[k] - across + out * 0.003,
			path[k] + across + out * 0.003, path[k] + across - out * 0.003]))
	_sewn(actor, rows, BUROSOFT_BLUE, true, "Lanyard", "chest")
	var badge := _node(at, card)
	_badge_card(badge, false)
	# The clip that holds both ends of the cord to the card.
	var ends := (path[0] + path[path.size() - 1]) * 0.5 - card
	_box(Vector3(0.024, 0.026, 0.014), Vector3(0, 0.06, ends.z * 0.5), Color(0.3, 0.33, 0.42), Vector3.ZERO, badge).name = "BadgeClip"


## The badge card itself; lying on a desk when `flat`.
func _badge_card(at: Node3D, flat: bool) -> void:
	var rot := Vector3(-90, 0, 0) if flat else Vector3.ZERO
	var card := _node(at, Vector3.ZERO, rot)
	# Side by side or well apart, never one almost on the other: they flickered. And off
	# white, or the desk lamp made the card glow.
	_box(Vector3(0.075, 0.08, 0.006), Vector3(0, -0.0125, 0), Color(0.56, 0.57, 0.62), Vector3.ZERO, card)
	_box(Vector3(0.075, 0.025, 0.006), Vector3(0, 0.04, 0), BUROSOFT_BLUE, Vector3.ZERO, card)
	_box(Vector3(0.03, 0.035, 0.003), Vector3(0, -0.008, 0.0045), Color(0.3, 0.33, 0.43), Vector3.ZERO, card)


## The former boss's red tie, over the shirt of the model.
func _tie(actor: Dictionary) -> void:
	if not actor.get("rig", false):
		return
	var skeleton: Skeleton3D = actor["skeleton"]
	var knot_y := skeleton.get_bone_global_rest(skeleton.find_bone("neck")).origin.y - 0.02
	# [distance under the knot, half width, thickness]: the knot, the blade and its point.
	var knot: Array[Vector3] = [Vector3(0.0, 0.026, 0.012), Vector3(0.02, 0.026, 0.017), Vector3(0.048, 0.017, 0.013)]
	var blade: Array[Vector3] = [Vector3(0.04, 0.016, 0.006)]
	for k in 10:
		blade.append(Vector3(lerpf(0.07, 0.33, k / 9.0), lerpf(0.021, 0.038, k / 9.0), 0.006))
	blade.append(Vector3(0.365, 0.002, 0.005))
	for part: Array in [[blade, BOSS_TIE, "Tie"], [knot, BOSS_TIE.darkened(0.2), "TieKnot"]]:
		var rows: Array[PackedVector3Array] = []
		for cut: Vector3 in part[0]:
			var row := PackedVector3Array()
			for x: float in [-1.0, -0.96, 0.0, 0.96, 1.0]:
				# Its edges go into the shirt, so no gap shows from the side.
				var lift := -0.004 if absf(x) == 1.0 else cut.z
				row.append(_front_at(actor, x * cut.y, knot_y - cut.x) + Vector3(0, 0, lift))
			rows.append(row)
		_sewn(actor, rows, part[1], false, part[2], "", true)


## A cardboard box with a plant and a frame sticking out, held in front.
func _carry_box(at: Node3D, pos: Vector3, width: float = 0.46) -> void:
	var box := _box(Vector3(width, 0.26, 0.34), pos, CARDBOARD, Vector3.ZERO, at)
	box.name = "CarryBox"
	# A frame, his desk plant and his blue mug stick out, below his face: the same
	# plant and mug as on his BuroSoft desk.
	_box(Vector3(0.16, 0.2, 0.03), pos + Vector3(-width * 0.3, 0.16, -0.06), Color(0.36, 0.24, 0.16), Vector3(-12, 0, 8), at)
	if _fitted("small_plant", pos + Vector3(width * 0.22, 0.04, 0.03), 0.0, 0.24, at) == null:
		_cyl(0.05, 0.04, 0.1, pos + Vector3(width * 0.3, 0.16, 0.05), Color(0.75, 0.45, 0.3), 8, Vector3.ZERO, at)
		_ball(0.07, pos + Vector3(width * 0.3, 0.24, 0.05), Color(0.35, 0.62, 0.3), Vector3.ONE, at)
	_cyl(0.042, 0.038, 0.1, pos + Vector3(-width * 0.05, 0.16, 0.08), BUROSOFT_BLUE, 8, Vector3.ZERO, at)


## Rest position of hand `side` in the character's own space (for props in the hand).
func _hand_rest(a: Dictionary, side: String) -> Vector3:
	var skeleton: Skeleton3D = a["skeleton"]
	return skeleton.get_bone_global_rest(skeleton.find_bone("hand." + side)).origin


## The protagonist leans over the boss's desk and puts his right palm on its top
## (`k` 0 = standing, 1 = full reach).
## With [param spot] (world), the right hand goes to that point of the desk top
## and stays over it: a fixed arm pose let the palm sink into the desk.
func _resign_reach(a: Dictionary, k: float, spot := Vector3.INF) -> void:
	# Leaning in far enough for the palm to land on the top, not past its edge.
	_turn(a, "spine", Vector3.RIGHT, 16.0 * k)
	_turn(a, "chest", Vector3.RIGHT, 10.0 * k)
	_limb(a, "L", 4.0, -3.0, 6.0, 4.0)
	_look(a, 0.0, 22.0 * k)
	if spot == Vector3.INF:
		_limb(a, "R", 40.0 * k, -4.0, 6.0 * k, 4.0 * k)
		return
	var root: Node3D = a["root"]
	var forward := root.global_basis.z.normalized()
	# The wrist rides a hand's thickness over the top, a palm short of the spot.
	_reach(a, "R", spot - forward * 0.06 + Vector3(0, 0.04, 0), k)


## Two-bone reach: the arm on `side` bends so its wrist lands on `target` (world),
## its elbow out and back; `k` blends from the pose it has now.
func _reach(a: Dictionary, side: String, target: Vector3, k: float) -> void:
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
	var pole := Vector3(0.85 * s, -0.3, -0.35)
	var across := (pole - dir * dir.dot(pole)).normalized()
	var angle := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var elbow := shoulder + (dir * cos(angle) + across * sin(angle)) * l1
	var now := (skeleton.get_bone_global_pose(fore).origin - shoulder).normalized()
	_aim(a, UPPER_ARM[side], FOREARM[side], now.slerp((elbow - shoulder).normalized(), k))
	var at := skeleton.get_bone_global_pose(fore).origin
	var reach_now := (skeleton.get_bone_global_pose(hand).origin - at).normalized()
	_aim(a, FOREARM[side], "hand." + side, reach_now.slerp((shoulder + dir * d - at).normalized(), k))


## Both forearms forward under the box, elbows by the body.
func _carry_pose(a: Dictionary) -> void:
	_rest_arms(a)
	for side: String in ["L", "R"]:
		_limb(a, side, 2.0, -4.0, 92.0, 10.0)


## Wall clock facing +z; returns the hands {"hour", "minute"} to turn them.
func _clock(at: Vector3) -> Dictionary:
	_cyl(0.36, 0.36, 0.05, at, GRAPHITE, 16, Vector3(90, 0, 0))
	_cyl(0.32, 0.32, 0.052, at + Vector3(0, 0, 0.005), Palette.TEXT, 16, Vector3(90, 0, 0))
	for i in 12:
		var angle := i * TAU / 12.0
		_box(Vector3(0.02, 0.05, 0.01), at + Vector3(sin(angle) * 0.27, cos(angle) * 0.27, 0.035), OUTLINE, Vector3(0, 0, -rad_to_deg(angle)))
	var hour := _node(_into, at + Vector3(0, 0, 0.04))
	_box(Vector3(0.035, 0.17, 0.01), Vector3(0, 0.075, 0), OUTLINE, Vector3.ZERO, hour)
	var minute := _node(_into, at + Vector3(0, 0, 0.05))
	_box(Vector3(0.022, 0.26, 0.01), Vector3(0, 0.12, 0), ERROR_RED.darkened(0.2), Vector3.ZERO, minute)
	return {"hour": hour, "minute": minute}


## Lines of code on a screen centered at `c` (`size`): visible in the first shot.
func _code_lines(c: Vector3, size: Vector3) -> Node3D:
	var group := _node(_into, c)
	var w := size.x
	var h := size.y
	_glow(Vector3(w, h * 0.09, 0.003), Vector3(0, h * 0.45, 0), BUROSOFT_BLUE, 1.4, Vector3.ZERO, group)
	var widths := [0.5, 0.7, 0.35, 0.62, 0.45, 0.75, 0.3, 0.55]
	for i in widths.size():
		var lw: float = widths[i] * w * 0.8
		var color := Palette.CONTROL_TOWER_END if i % 3 == 0 else (Palette.BRAND_YELLOW if i % 3 == 1 else Palette.TEXT_MUTED)
		_glow(Vector3(lw, h * 0.035, 0.003), Vector3(-w * 0.42 + lw * 0.5 + (0.04 * w if i % 2 == 1 else 0.0), h * 0.3 - i * h * 0.085, 0.001), color, 1.2, Vector3.ZERO, group)
	return group


## An AI chat on the same screen: his short question, long answers that appear.
func _chat(c: Vector3, size: Vector3) -> Node3D:
	var group := _node(_into, c)
	var w := size.x
	var h := size.y
	_glow(Vector3(w, h * 0.09, 0.003), Vector3(0, h * 0.45, 0), Palette.CONTROL_TOWER_START, 1.4, Vector3.ZERO, group)
	_text("Asistente IA", Vector3(0, h * 0.45, 0.004), h * 0.06, Palette.TEXT, Vector3.ZERO, group, false)
	var bubbles: Array[Node3D] = []
	var specs := [[true, 0.3, 1], [false, 0.75, 3], [true, 0.22, 1], [false, 0.8, 3]]
	var y := h * 0.32
	for spec: Array in specs:
		var mine: bool = spec[0]
		var bw: float = spec[1] * w
		var lines: int = spec[2]
		var bh := h * (0.05 + 0.055 * lines)
		var bubble := _node(group, Vector3((w * 0.45 - bw * 0.5) if mine else (-w * 0.45 + bw * 0.5), y - bh * 0.5, 0.001))
		_glow(Vector3(bw, bh, 0.003), Vector3.ZERO, Palette.BUTTON if mine else Color(0.22, 0.2, 0.36), 1.3, Vector3.ZERO, bubble)
		for k in lines:
			_glow(Vector3(bw * (0.8 - 0.15 * (k % 2)), h * 0.025, 0.003), Vector3(-bw * 0.05, bh * 0.5 - h * 0.05 - k * h * 0.055, 0.001), Palette.TEXT, 1.1, Vector3.ZERO, bubble)
		bubbles.append(bubble)
		y -= bh + h * 0.04
	group.set_meta(&"bubbles", bubbles)
	return group


## The laptop on the home desk, its screen showing the in-game app with the balance.
func _laptop_balance(at: Vector3, width: float = 0.0) -> void:
	var holder := _fitted("laptop", at, 0.0, width) if width > 0.0 else _spawn("laptop", at)
	var glass := _mesh_named(holder, "Vidrio frontal") if holder != null else null
	var center: Vector3
	var w := 0.34
	var h := 0.2
	var tilt := Vector3.ZERO
	if glass != null:
		# The open lid leans back: its box in the set gives the angle and the height.
		var box := _box_in_set(glass)
		var lean := atan2(box.size.z, maxf(box.size.y, 0.01))
		tilt = Vector3(-rad_to_deg(lean), 0, 0)
		var normal := Vector3(0, sin(lean), cos(lean))
		center = box.get_center() + normal * 0.006
		w = box.size.x * 0.92
		h = Vector2(box.size.y, box.size.z).length() * 0.9
	else:
		_box(Vector3(0.34, 0.015, 0.24), at + Vector3(0, 0.008, 0.02), Color(0.85, 0.86, 0.9))
		_box(Vector3(0.34, 0.22, 0.012), at + Vector3(0, 0.12, -0.1), Color(0.85, 0.86, 0.9), Vector3(-12, 0, 0))
		center = at + Vector3(0, 0.12, -0.092)
		tilt = Vector3(-12, 0, 0)
	var screen := _node(_into, center, tilt)
	_glow(Vector3(w, h, 0.003), Vector3.ZERO, Color(0.08, 0.06, 0.18), 1.2, Vector3.ZERO, screen)
	_glow(Vector3(w, h * 0.12, 0.003), Vector3(0, h * 0.44, 0.001), Palette.CONTROL_TOWER_START, 1.4, Vector3.ZERO, screen)
	_text("Torre de control", Vector3(0, h * 0.44, 0.004), h * 0.08, Palette.TEXT, Vector3.ZERO, screen, false)
	_text("Saldo", Vector3(0, h * 0.18, 0.004), h * 0.1, Palette.TEXT_MUTED, Vector3.ZERO, screen, false)
	var balance := _text(get_balance_text(), Vector3(0, -h * 0.05, 0.004), h * 0.2, ERROR_RED if opening_balance < 0 else Palette.TEXT, Vector3.ZERO, screen, false)
	_d["balance"] = balance
	_glow(Vector3(w * 0.6, h * 0.05, 0.003), Vector3(0, -h * 0.3, 0.001), Palette.TEXT_MUTED, 0.8, Vector3.ZERO, screen)
	# A black pane over the screen that fades in at the very end of the push-in: the
	# laptop of the house, where the game picks up, is off.
	var off := _box(Vector3(w * 1.04, h * 1.04, 0.002), Vector3(0, 0, 0.007), Color.BLACK, Vector3.ZERO, screen)
	var off_mat := StandardMaterial3D.new()
	off_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	off_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	off_mat.albedo_color = Color(0, 0, 0, 0)
	off.material_override = off_mat
	off.name = "ScreenOff"
	_d["screen_off"] = off_mat


# --- Shot staging and animation ------------------------------------------------

## Who is where and what shows in the current shot of the current set.
func _stage_shot() -> void:
	var d: Dictionary = _data[_set_id]
	match _set_id:
		&"burosoft_desk":
			(d["code"] as Node3D).visible = _shot == 0
			(d["chat"] as Node3D).visible = _shot == 1
			(d["screen_mat"] as StandardMaterial3D).emission_energy_multiplier = 0.15 if _shot == 2 else 1.2
			(d["hero"] as Dictionary)["mode"] = &"quit_typing" if _shot == 2 else &"type"
		&"burosoft_floor":
			var night := _shot == 2
			for person: Dictionary in d["people"]:
				_set_actor_visible(person, not night)
			var boss: Dictionary = d["boss"]
			_set_actor_visible(boss, not night)
			var root: Node3D = boss["root"]
			if _shot == 0:
				root.position = Vector3(-1.6, 0, -4.1)
				root.rotation_degrees.y = 0.0
				boss["mode"] = &"crossed"
			else:
				# In front of the desk's right end: from shot 3's low camera behind the
				# desk the monitor no longer stands between the lens and his body.
				root.position = Vector3(1.2, 0, 0.6)
				root.rotation_degrees.y = -100.0
				boss["mode"] = &"give" if _shot == 3 else &"talk"
			for folder: Node3D in d["folders"]:
				folder.visible = _shot == 3
			for mat: StandardMaterial3D in d["ceiling_mats"]:
				mat.emission_energy_multiplier = 0.0 if night else 2.2
			for light: OmniLight3D in d["lights"]:
				light.light_energy = 0.15 if night else 1.1
			(d["night_lamp"] as OmniLight3D).light_energy = 1.6 if night else 0.5


func _set_actor_visible(actor: Dictionary, shown: bool) -> void:
	(actor["root"] as Node3D).visible = shown and not actor.get("absent", false)


## Puts on everybody in the shot the face they have at this second (FEELINGS).
func _show_feelings(d: Dictionary) -> void:
	var feelings: Dictionary = FEELINGS.get("%s:%d" % [_set_id, _shot], {})
	for actor: Dictionary in d["actors"]:
		var times: Array = feelings.get(actor["model_id"], feelings.get("others", []))
		var model := actor.get("model") as Node
		if times.is_empty() or model == null or not model.has_method(&"set_face"):
			continue
		var now: Array = times[0]
		var before := now
		for entry: Array in times:
			if _t >= float(entry[0]):
				before = now
				now = entry
		var face := _feeling_face(model, now[1])
		if before != now and _t < float(now[0]) + FEELING_BLINK:
			face = _feeling_face(model, before[1])
			face["eyes"] = "cansados"
		if actor.get("feeling", {}) != face:
			actor["feeling"] = face
			model.set_face(face)


func _feeling_face(model: Node, id: String) -> Dictionary:
	return (OWN_FACES[id] as Dictionary).duplicate() if OWN_FACES.has(id) else model.Face.emotion(id)


func _animate_desk(d: Dictionary) -> void:
	var chat: Node3D = d["chat"]
	if chat.visible:
		var bubbles: Array = chat.get_meta(&"bubbles")
		for i in bubbles.size():
			(bubbles[i] as Node3D).visible = reduce_motion or _t >= 0.3 + i * 1.1
	(d["lamp"] as OmniLight3D).light_energy = 1.0 * (0.92 + 0.08 * _pulse)


func _animate_floor(d: Dictionary, p: float) -> void:
	# The clock: past seven in the evening, near midnight when he is alone.
	var hours := 23.6 if _shot == 2 else 19.2
	hours += 0.0 if reduce_motion else p * 0.4
	var clock: Dictionary = d["clock"]
	(clock["hour"] as Node3D).rotation_degrees.z = -fposmod(hours, 12.0) * 30.0
	(clock["minute"] as Node3D).rotation_degrees.z = -fposmod(hours * 60.0, 60.0) * 6.0
	(d["code_mat"] as StandardMaterial3D).emission_energy_multiplier = 1.3 * (0.94 + 0.06 * _pulse)
	if _shot == 3:
		# The three folders drop on his desk one after the other.
		var folders: Array = d["folders"]
		for i in folders.size():
			var folder: Node3D = folders[i]
			var k := 1.0 if reduce_motion else smoothstep(0.6 + i * 0.7, 0.9 + i * 0.7, _t)
			folder.visible = k > 0.0
			folder.position.y = float(folder.get_meta(&"rest_y")) + (1.0 - k) * 0.35


func _animate_boss_office(d: Dictionary) -> void:
	var t := RESIGN_RELEASE + 0.1 if reduce_motion else _t
	var hero: Dictionary = d["hero"]
	var root: Node3D = hero["root"]
	if t < RESIGN_ARRIVE:
		# He walks in up to the front of the desk.
		# He slows down as he gets to the desk instead of stopping dead.
		var u := t / RESIGN_ARRIVE
		_walk_line(hero, RESIGN_FROM, RESIGN_AT, 0.45 * u + 0.55 * u * (2.0 - u))
		hero["mode"] = &"walk"
	elif t < RESIGN_TURN.x:
		root.position = RESIGN_AT
		root.rotation_degrees.y = 180.0
		hero["clip"] = ANIM_IDLE
		hero["mode"] = &"resign"
	elif t < RESIGN_TURN.y:
		# He turns round towards the door as he takes his first steps, at half pace
		# (turning on the spot, his feet slid on the carpet).
		var way := (RESIGN_EXIT - RESIGN_AT).normalized()
		var k := smoothstep(RESIGN_TURN.x, RESIGN_TURN.y, t)
		root.position = RESIGN_AT + way * WALK_SPEED * TURN_PACE * (t - RESIGN_TURN.x)
		root.rotation_degrees.y = rad_to_deg(lerp_angle(PI, atan2(way.x, way.z), k))
		hero["clip"] = ANIM_WALK
		hero["clip_t"] = float(hero["phase"]) - (RESIGN_TURN.y - t) * TURN_PACE
		hero["mode"] = &"walk"
	else:
		var start := RESIGN_AT + (RESIGN_EXIT - RESIGN_AT).normalized() * WALK_SPEED * TURN_PACE * (RESIGN_TURN.y - RESIGN_TURN.x)
		var length := start.distance_to(RESIGN_EXIT)
		_walk_line(hero, start, RESIGN_EXIT, clampf((t - RESIGN_TURN.y) * WALK_SPEED / length, 0.0, 1.0))
		hero["mode"] = &"walk"
	var placed := t >= RESIGN_RELEASE
	(d["desk_badge"] as Node3D).visible = placed
	(d["hand_badge"] as Node3D).visible = not placed
	(d["boss"] as Dictionary)["mode"] = &"shock" if t >= RESIGN_RELEASE - 0.2 else &"boss_wait"


func _animate_street_exit(d: Dictionary, p: float, delta: float) -> void:
	var hero: Dictionary = d["hero"]
	_walk_line(hero, Vector3(STREET_START, SIDEWALK_TOP, 1.7), Vector3(STREET_END, SIDEWALK_TOP, 1.7), 0.5 if reduce_motion else p)
	hero["mode"] = &"walk_carry"
	if d.has("clouds") and not reduce_motion:
		for cloud: Node3D in d["clouds"]:
			cloud.position.x = fposmod(cloud.position.x + delta * 0.6 + 35.0, 70.0) - 35.0


func _animate_home(d: Dictionary, p: float) -> void:
	(d["lamp"] as OmniLight3D).light_energy = 0.9 * (0.94 + 0.06 * _pulse)
	_home_camera(p)
	var off: StandardMaterial3D = d["screen_off"]
	off.albedo_color.a = 0.0 if reduce_motion else smoothstep(HOME_PUSH.y - 0.05, 1.0, p)
	var balance: Label3D = d["balance"]
	balance.modulate.a = 1.0 if reduce_motion else 0.8 + 0.2 * absf(sin(_t * 2.2))


## The starter room (see _build_home): its height, the laptop, the desk chair and the
## camera, which starts at the room's back and ends inside the laptop screen.
const HOME_CEILING := 2.555
const HOME_LAPTOP := Vector3(-1.42, 0.0, -2.41)
const HOME_SEAT := Vector3(-1.42, 0.0, -1.98)
const HOME_CAM_FROM := Vector3(1.5, 1.7, 2.5)
## Beside the protagonist's head at seated eye height, then down to the screen as he sees it.
const HOME_CAM_SIDE := Vector3(-2.3, 1.2, -2.2)
const HOME_SCREEN_LOOK := Vector3(-1.42, 0.88, -2.47)
const HOME_DESK_LOOK := Vector3(-1.45, 0.95, -2.3)
const HOME_CAM_SCREEN := Vector3(-1.42, 1.1, -2.2)
## Share of the home beat before the push-in starts, and when it reaches the screen.
const HOME_PUSH := Vector2(0.35, 0.97)


## The push-in of the last shot: from the back of the room to beside the protagonist's
## left shoulder (clear of his arm), then into the laptop screen. Each leg eases in and
## out; with reduce motion the camera holds the wide view.
func _home_camera(p: float) -> void:
	if reduce_motion:
		return
	var u := smoothstep(HOME_PUSH.x, HOME_PUSH.y, p)
	var pos: Vector3
	if u < 0.65:
		pos = HOME_CAM_FROM.lerp(HOME_CAM_SIDE, smoothstep(0.0, 1.0, u / 0.65))
	else:
		pos = HOME_CAM_SIDE.lerp(HOME_CAM_SCREEN, smoothstep(0.0, 1.0, (u - 0.65) / 0.35))
	var look := HOME_DESK_LOOK.lerp(HOME_SCREEN_LOOK, smoothstep(0.3, 0.9, u))
	_camera.position = pos
	_camera.look_at(look, Vector3.UP)


## Where the protagonist's wrists go from the middle of his keyboard ("keys" of the set, on the
## desk top; x outwards, y up, z towards him): over the keys, and resting on the wood
## in front of them.
const KEYS_WRIST := Vector3(0.095, 0.055, 0.09)
const REST_WRIST := Vector3(0.14, 0.03, 0.16)


## The protagonist seated at a keyboard of his own (his cubicle, or the laptop at home).
func _at_own_keyboard(a: Dictionary) -> bool:
	return a.get("model_id", "") == "protagonist" and a.get("seated", false) and _now().has("keys")


## A point by his keyboard for the wrist on `side`, in the world (see KEYS_WRIST).
func _desk_point(a: Dictionary, side: String, at: Vector3) -> Vector3:
	# Seated facing -z, his left hand is on the -x side; a laptop's keys are narrower.
	var x := at.x * float(_now().get("keys_width", 1.0)) * (-1.0 if side == "L" else 1.0)
	# Every set hangs from the stage with no offset of its own.
	return global_transform * ((_now()["keys"] as Vector3) + Vector3(x, at.y, at.z))


## The data of the set on show (_d is the one built last, not always the one shown).
func _now() -> Dictionary:
	return _data.get(_set_id, {})


## Gestures of the intro on R3's skeleton.
func _animate_extra_rig(a: Dictionary, t: float) -> void:
	match a["mode"]:
		&"type":
			var tap := 0.0 if reduce_motion else 1.0
			for side: String in ["L", "R"]:
				var ph := 0.0 if side == "L" else 1.7
				_limb(a, side, 16.0 + 2.5 * sin(t * 11.0 + ph) * tap, -4.0, 18.0 + 5.0 * sin(t * 13.0 + ph) * tap, 16.0)
				if _at_own_keyboard(a):
					# Each hand over its own half of the keys: with the pose alone they
					# met in the middle, one over the other.
					var lift := 0.008 * maxf(sin(t * 11.0 + ph), 0.0) * tap
					_reach(a, side, _desk_point(a, side, KEYS_WRIST + Vector3(0, lift, 0)), 1.0)
			_look(a, 4.0 * sin(t * 0.5), 10.0)
		&"quit_typing":
			# The hands leave the keyboard and fall; he looks up and aside: enough.
			# They come back to rest flat on the desk, in front of the keyboard: let
			# fall, they went through the top.
			var off := smoothstep(0.3, 1.4, _t)
			for side: String in ["L", "R"]:
				_limb(a, side, 16.0, -4.0, 18.0, 16.0)
				if _at_own_keyboard(a):
					_reach(a, side, _desk_point(a, side, KEYS_WRIST.lerp(REST_WRIST, off)), 1.0)
			_look(a, lerpf(0.0, 28.0, smoothstep(1.6, 2.6, _t)), lerpf(10.0, -6.0, off))
		&"give":
			# The boss holds the folders out and lets them drop on the desk.
			var out := smoothstep(0.2, 0.7, _t) * (1.0 - smoothstep(2.6, 3.4, _t))
			for side: String in ["L", "R"]:
				_limb(a, side, lerpf(6.0, 55.0, out), -4.0, lerpf(10.0, 35.0, out), 14.0)
			_look(a, 6.0 * sin(t * 0.8), 8.0 + 4.0 * sin(t * 3.0))
		&"boss_wait":
			# Arms crossed behind his desk, waiting.
			_cross_arms(a)
			_look(a, 0.0, 6.0, 3.0 * sin(t * 0.7))
		&"shock":
			# The boss steps back with both hands on his head: they stay above it,
			# far over the desk and the monitor at its far end.
			# Elbows out and up, forearms over the head: the palms land on its top and
			# sides, never inside it.
			var k := 1.0 if reduce_motion else smoothstep(RESIGN_RELEASE - 0.2, RESIGN_RELEASE + 0.5, _t)
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				_aim(a, "upper_arm." + side, "forearm." + side, Vector3(0.06 * s, -1.0, 0.0).slerp(Vector3(0.62 * s, 0.7, -0.12).normalized(), k))
				_aim(a, "forearm." + side, "hand." + side, Vector3(0.04 * s, -1.0, 0.08).slerp(Vector3(-0.68 * s, 0.62, -0.05).normalized(), k))
			_turn(a, "spine", Vector3.RIGHT, -5.0 * k)
			_look(a, 0.0, lerpf(6.0, -6.0, k), 5.0 * sin(t * 0.9) * k)
		&"resign":
			# He leans over the desk, his palm reaches its top and leaves the badge there.
			var tt := RESIGN_RELEASE if reduce_motion else _t
			var reach := smoothstep(RESIGN_REACH.x, RESIGN_REACH.y, tt) * (1.0 - smoothstep(RESIGN_BACK.x, RESIGN_BACK.y, tt))
			var spot: Node3D = _now().get("desk_badge")
			_resign_reach(a, reach, spot.global_position if spot != null else Vector3.INF)
			# Standing up again, he looks at the boss a moment before he turns.
			var glance := smoothstep(RESIGN_BACK.x, RESIGN_BACK.y, tt)
			_look(a, 10.0 * glance, -4.0 * glance)
		&"walk_carry":
			_carry_pose(a)
			_look(a, -10.0 + 6.0 * sin(t * 0.6), 4.0)
