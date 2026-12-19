extends "res://game/presentation/cinematics/scripts/intro_stage.gd"
## Low-poly 3D sets of the tale cinematic, S04 «Que pase el aserrador» (#184), after
## Jesús del Corral's tale, retold in 15 short beats (~70 s): Simón, the steward of a
## hacienda by the Cauca, says he is a sawyer; in the war of 85 he deserted with an
## Indian from Boyacá; at the Nus river the cable ferry (tarabita) only takes sawyers,
## so Simón crosses and the honest Indian stays; the Count hires him, Simón eats,
## sings, idles, fails at the saw pit, pays his partner to teach him and ends up rich,
## while the Indian starves. It reuses the ending/intro stage (camera, R3's rigged
## people, helpers) through the same hooks. No particles: the sawdust and the smoke
## are a few animated low-poly boxes. No words are painted in the sets.
##
## Sets, in the order of the tale (one beat per subtitle):
##   cauca_hacienda  0 the hacienda needs twenty planks; 1 Simón: «yo se las asierro»
##   war_camp        the two sentries desert by night, walking off with their rifles
##   montana         four days walking through the forest
##   rio_nus         0 the ferryman shouts from the far bank; 1 «¡yo soy aserrador!» /
##                   «apenas soy peón»; 2 the box of the tarabita takes Simón across
##   mina_conde      the deal of the twelve reales with the Count (handshake)
##   conde_noche     Simón eats, then sings with the tiple to the Count's family
##   monte_comino    marked trees; Simón smokes and washes his clothes in the creek
##   aserradero      0 «¿de abajo o de arriba?»; 1 the sawdust and the fall; 2 the deal
##   sopetran        his house and the fifteen oxen
##   indio_solo      the Indian alone by the river at dusk
## The tale's people are R3's modular rigs dressed by TALE_CAST (Simón in a white
## shirt and straw hat; the Indian with copper skin, black hair, a plain manta shirt,
## barefoot, no glasses and no ruana).

const TALE_SETS: Array[StringName] = [
	&"cauca_hacienda", &"war_camp", &"montana", &"rio_nus", &"mina_conde", &"conde_noche",
	&"monte_comino", &"aserradero", &"sopetran", &"indio_solo",
]
## Model ids the tale uses: its people (dressed on the modular rigs through
## TALE_CAST) and the furniture it borrows.
const TALE_MODEL_IDS: PackedStringArray = [
	"tale_newcomer",  # Simón Pérez, the steward who became a sawyer (straw hat)
	"tale_owner",     # the narrator, owner of the hacienda (felt hat)
	"tale_indio",     # the Indian from Boyacá who deserts with Simón
	"tale_ferryman",  # the keeper of the tarabita on the Nus
	"tale_count",     # the Count, owner of the mine
	"tale_lady",      # the Count's wife
	"tale_child",     # the Count's small son
	"tale_girl",      # the Count's small daughter
	"tale_sawyer",    # the real sawyer of the mine, Simón's partner
	"tale_peon",      # workers of the mine
]
## Light canvas of the alpargatas (the sneakers' canvas tinted) of the ferryman and
## the peons: everybody but the Indian wears shoes.
const ALPARGATA := Color(0.82, 0.76, 0.64)
## Outfits on R3's modular rig (see CAST in ending_stage.gd).
const TALE_CAST := {
	"tale_newcomer": {"sex": "male", "top": 3, "bottom": 8, "hair": 1, "glasses": 0, "shoes": 2, "skin": 2},
	"tale_owner": {"sex": "male", "top": 6, "bottom": 6, "hair": 1, "glasses": 0, "shoes": 2, "skin": 1},
	"tale_indio": {"sex": "male", "top": 1, "bottom": 3, "hair": 1, "glasses": 0, "shoes": 0, "skin": 4,
		"hair_color": Color(0.04, 0.035, 0.035), "top_color": Color(0.86, 0.82, 0.7), "bottom_color": Color(0.74, 0.68, 0.55)},
	"tale_ferryman": {"sex": "male", "top": 5, "bottom": 4, "hair": 1, "glasses": 0, "shoes": 1, "skin": 5,
		"shoes_color": ALPARGATA},
	"tale_count": {"sex": "male", "top": 7, "bottom": 7, "hair": 1, "glasses": 0, "shoes": 2, "skin": 1,
		"hair_color": Color(0.62, 0.6, 0.58)},
	"tale_lady": {"sex": "female", "top": 2, "bottom": 10, "hair": 2, "glasses": 0, "shoes": 2, "skin": 1},
	"tale_child": {"sex": "male", "top": 1, "bottom": 3, "hair": 1, "glasses": 0, "shoes": 2, "skin": 1,
		"top_color": Color(0.92, 0.92, 0.94), "bottom_color": Color(0.25, 0.3, 0.45)},
	"tale_girl": {"sex": "female", "top": 1, "bottom": 9, "hair": 1, "glasses": 0, "shoes": 2, "skin": 1,
		"top_color": Color(0.95, 0.8, 0.85)},
	"tale_sawyer": {"sex": "male", "top": 5, "bottom": 4, "hair": 1, "glasses": 0, "shoes": 2, "skin": 3},
	"tale_peon": {"sex": "male", "top": 1, "bottom": 8, "hair": 1, "glasses": 0, "shoes": 1, "skin": 4,
		"shoes_color": ALPARGATA,
		"top_color": Color(0.82, 0.78, 0.66)},
}
const STRAW := Color(0.86, 0.72, 0.42)
const FELT := Color(0.28, 0.2, 0.15)
const WOOD := Color(0.62, 0.42, 0.25)
const WOOD_DARK := Color(0.42, 0.27, 0.16)
const PLANK := Color(0.85, 0.66, 0.42)
const SAWDUST := Color(0.93, 0.8, 0.58)
const DIRT := Color(0.66, 0.52, 0.36)
const GRASS := Color(0.42, 0.6, 0.3)
const JUNGLE := Color(0.24, 0.45, 0.22)
const WATER := Color(0.16, 0.42, 0.5)
const WATER_CREST := Color(0.42, 0.68, 0.72)
const MUD := Color(0.45, 0.36, 0.26)
const WATER_SHADER := preload("res://game/presentation/cinematics/assets/shaders/river_water.gdshader")
const ROCK := Color(0.52, 0.5, 0.47)
const WHITEWASH := Color(0.93, 0.9, 0.82)
const TILE := Color(0.66, 0.3, 0.2)
const IRON := Color(0.16, 0.15, 0.15)
const BLADE := Color(0.78, 0.8, 0.84)
const NIGHT_SKY := Color(0.04, 0.05, 0.12)
const CIGAR := Color(0.6, 0.4, 0.22)
const EMBER := Color(1.0, 0.42, 0.12)
const COIN := Color(0.85, 0.82, 0.72)
const CIGAR_LENGTH := 0.12
## Degrees between the machete's blade and the forearm that holds it.
const MACHETE_ANGLE := 35.0
## The mouth in front of the lips (standing rest pose), to bring a hand to it.
const MOUTH := Vector3(0, 1.545, 0.15)
## How far the kneeling washer's body goes down: his knees rest on the rock.
const KNEEL_DROP := 0.436
## The Indian's face: as everybody's, and of sorrow once he is left behind.
const PLAIN := {"brows": "neutral", "eyes": "punto", "mouth": "sonrisa", "extras": []}
const SORROW := {"brows": "tristes", "eyes": "punto", "mouth": "triste", "extras": []}
## The lips of R3's head in the head bone's space (the bone sits at the jaw).
const CIGAR_MOUTH_Y := 0.05
const CIGAR_MOUTH_Z := 0.105
## Walls, foundation, roof rise and eave overhang of the houses (_house).
const HOUSE_WALL := 2.6
const HOUSE_PLINTH := 0.35
const HOUSE_RISE := 1.3
const HOUSE_EAVE := 0.35
## Height of the saw pit scaffold: «tres con veinte».
const SCAFFOLD_TOP := 3.2
## Top of the porch floors (people stand on them, not inside them).
const PORCH_TOP := 0.4
const CAJON_FLOOR := 0.62
## Depth of the unfinished house of cauca_hacienda: far enough behind the two men
## that its frame (posts, porch posts, rafters) never surrounds them.
const HACIENDA_HOUSE_Z := -6.0
## The two frames of the tarabita (near bank, far bank) along z.
const TARABITA_NEAR := 3.2
const TARABITA_FAR := -7.0
## The pull rope of the tarabita (x, y), where it ends while the ferryman pulls it and
## where he stands, behind its end.
const ROPE := Vector2(0.35, 1.25)
const ROPE_END := -7.72
const KEEPER_PULLS := Vector3(0.35, 0, -7.95)
const CHILD_SCALE := 0.62
## The conde_noche beat: Simón eats until this second, then plays and sings.
const SUPPER_SECONDS := 1.7
## The plate on the right thigh (standing rest pose) while he eats.
const PLATE_LAP := Vector3(-0.086, 0.64, 0.115)
## monte_comino: where he marks the tree, where he looks as he washes, and the stone he
## washes on (its height, how far from his knees).
const MARKER_AT := Vector3(0.65, 0, -1.15)
const WASH_YAW := -85.0
const WASH_STONE := Vector2(0.38, 0.42)
## The saw pit beat (aserradero:1): the sawdust falls on Simón until FALL.x, the
## partner falls from the scaffold until FALL.y and both lie on the ground.
const FALL := Vector2(2.0, 2.7)
## Which way the partner lies: his head clear of the cut planks on the ground.
const FALL_YAW := 40.0
## Where the two men talk in aserradero:0 and :2: on open ground 1.4 m in front of
## the scaffold's front posts (z = 0.4), not between its posts.
const SAW_PIT_FRONT_Z := 1.8
## Fallback looks of the people of the tale (primitive figures, no models injected).
const TALE_LOOKS := {
	"tale_newcomer": {"skin": Color(0.62, 0.45, 0.33), "hair": Color(0.2, 0.14, 0.1), "shirt": Color(0.92, 0.9, 0.86),
		"pants": Color(0.42, 0.3, 0.2), "hair_style": 0},
	"tale_owner": {"skin": Color(0.86, 0.7, 0.58), "hair": Color(0.3, 0.22, 0.16), "shirt": Color(0.3, 0.33, 0.38),
		"pants": Color(0.33, 0.35, 0.38), "hair_style": 0},
	"tale_indio": {"skin": Color(0.5, 0.34, 0.24), "hair": Color(0.04, 0.035, 0.035), "shirt": Color(0.86, 0.82, 0.7),
		"pants": Color(0.74, 0.68, 0.55), "hair_style": 0},
	"tale_ferryman": {"skin": Color(0.32, 0.2, 0.14), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.58, 0.29, 0.26),
		"pants": Color(0.29, 0.35, 0.22), "hair_style": 0},
	"tale_count": {"skin": Color(0.9, 0.75, 0.62), "hair": Color(0.62, 0.6, 0.58), "shirt": Color(0.12, 0.12, 0.14),
		"pants": Color(0.12, 0.12, 0.14), "hair_style": 0, "collar": true},
	"tale_lady": {"skin": Color(0.9, 0.75, 0.62), "hair": Color(0.3, 0.18, 0.1), "shirt": Color(0.56, 0.59, 0.76),
		"pants": Color(0.4, 0.3, 0.42), "hair_style": 1},
	"tale_child": {"skin": Color(0.9, 0.75, 0.62), "hair": Color(0.35, 0.22, 0.12), "shirt": Color(0.92, 0.92, 0.94),
		"pants": Color(0.25, 0.3, 0.45), "hair_style": 0, "scale": CHILD_SCALE},
	"tale_girl": {"skin": Color(0.9, 0.75, 0.62), "hair": Color(0.35, 0.22, 0.12), "shirt": Color(0.95, 0.8, 0.85),
		"pants": Color(0.5, 0.35, 0.5), "hair_style": 1, "scale": CHILD_SCALE},
	"tale_sawyer": {"skin": Color(0.67, 0.51, 0.39), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.58, 0.29, 0.26),
		"pants": Color(0.29, 0.35, 0.22), "hair_style": 0},
	"tale_peon": {"skin": Color(0.5, 0.35, 0.25), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.82, 0.78, 0.66),
		"pants": Color(0.42, 0.3, 0.2), "hair_style": 0},
}


func _knows_set(id: StringName) -> bool:
	return TALE_SETS.has(id)


func _model_ids() -> PackedStringArray:
	return TALE_MODEL_IDS


func _cast_table() -> Dictionary:
	return CAST.merged(TALE_CAST)


func play_set(id: StringName, shot: int = 0, seconds: float = 6.0) -> void:
	super.play_set(id, shot, seconds)
	if _set_id == id:
		_stage_tale_shot()
		_update(0.0)


func _build_extra_set(id: StringName) -> void:
	match id:
		&"cauca_hacienda":
			_build_cauca_hacienda()
		&"war_camp":
			_build_war_camp()
		&"montana":
			_build_montana()
		&"rio_nus":
			_build_rio_nus()
		&"mina_conde":
			_build_conde_house(false)
		&"conde_noche":
			_build_conde_house(true)
		&"monte_comino":
			_build_monte_comino()
		&"aserradero":
			_build_aserradero()
		&"sopetran":
			_build_sopetran()
		&"indio_solo":
			_build_indio_solo()


# --- People and props ---------------------------------------------------------------

## A person of the tale with their hat; seated ones get a stool (or a rock).
func _cast(id: String, pos: Vector3, rot_y: float, mode: StringName, seated: bool = false, on_rock: bool = false) -> Dictionary:
	var a := _person(id, pos, rot_y, mode, seated, TALE_LOOKS.get(id, {}))
	var small := id == "tale_child" or id == "tale_girl"
	if small and a.get("rig", false):
		(a["root"] as Node3D).scale = Vector3.ONE * CHILD_SCALE
	if seated:
		var k := CHILD_SCALE if small else 1.0
		var at: Vector3 = (a["root"] as Node3D).position
		if a.get("rig", false):
			var seat: Vector3 = a["seat"]
			at = at + (seat - at) * k
		if on_rock:
			_rock(Vector3(at.x, pos.y + 0.2, at.z), Vector3(0.34, 0.24, 0.3))
		else:
			_stool(Vector3(at.x, pos.y, at.z), k)
	match id:
		"tale_newcomer", "tale_ferryman", "tale_peon", "tale_sawyer":
			_hat(a, STRAW, Color(0.15, 0.12, 0.1))
		"tale_owner", "tale_count":
			_hat(a, FELT, Color(0.1, 0.08, 0.06))
	return a


## A wooden stool whose seat is under a seated person (scaled for the children).
func _stool(at: Vector3, k: float = 1.0) -> void:
	_box(Vector3(0.4, 0.06, 0.4) * k, at + Vector3(0, 0.44 * k, 0), WOOD_DARK)
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.15, 0.15]:
			_box(Vector3(0.04, 0.42, 0.04) * k, at + Vector3(x, 0.21, z) * k, WOOD_DARK.darkened(0.2))


## [node, base]: a node that follows bone `bone` of the actor and the point of
## that bone in the node's space (the hidden root of a missing actor).
func _mount(a: Dictionary, bone: String) -> Array:
	if not a.get("rig", false):
		return [a["root"], Vector3.ZERO]
	var skeleton: Skeleton3D = a["skeleton"]
	return [_bone_mount(a, bone), skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin]


## Offset from the head bone to the crown.
func _crown(_a: Dictionary) -> float:
	return 0.31


func _hat(a: Dictionary, color: Color, band: Color) -> void:
	var m := _mount(a, "head")
	# Low on the head with a crown wide enough to hold the (short) hair inside it.
	a["hat"] = _hat_shape(m[0], m[1] + Vector3(0, _crown(a) - 0.075, -0.005), color, band)


## A hat on its brim at `base`; returns its node.
func _hat_shape(parent: Node3D, base: Vector3, color: Color, band: Color) -> Node3D:
	var hat := _node(parent, base)
	hat.name = "Hat"
	_cyl(0.25, 0.25, 0.02, Vector3.ZERO, color, 14, Vector3.ZERO, hat)
	_cyl(0.125, 0.145, 0.13, Vector3(0, 0.07, 0), color, 12, Vector3.ZERO, hat)
	_cyl(0.15, 0.15, 0.03, Vector3(0, 0.026, 0), band, 12, Vector3.ZERO, hat)
	return hat


## A prop in the right hand, along the hanging arm (rest pose: pointing down).
func _in_hand(a: Dictionary, kind: StringName, side: String = "R") -> Node3D:
	var m := _mount(a, "hand." + side)
	var at: Node3D = m[0]
	var base: Vector3 = m[1] + Vector3(0, -0.06, 0.02)
	match kind:
		&"machete":
			# At an angle with the forearm, as a fist holds it: in line with the arm he
			# stabbed the trunk instead of chopping it.
			var machete := _node(at, base, Vector3(-MACHETE_ANGLE, 0, 0))
			machete.name = "Machete"
			_box(Vector3(0.035, 0.12, 0.035), Vector3.ZERO, WOOD_DARK, Vector3.ZERO, machete)
			_box(Vector3(0.008, 0.5, 0.06), Vector3(0, -0.3, 0.02), BLADE, Vector3.ZERO, machete)
			_node(machete, Vector3(0, -0.55, 0)).name = "Point"
		&"axe":
			_box(Vector3(0.035, 0.8, 0.035), base + Vector3(0, -0.3, 0), WOOD, Vector3.ZERO, at)
			_box(Vector3(0.03, 0.12, 0.18), base + Vector3(0, -0.68, 0.06), IRON, Vector3.ZERO, at)
		&"cigar":
			# Held between the fingers, pointing forward, the ember at its far end.
			var cigar := _node(at, base + Vector3(0, 0.0, 0.03))
			_box(Vector3(0.022, 0.022, 0.1), Vector3(0, 0, 0.05), CIGAR, Vector3.ZERO, cigar)
			_glow(Vector3(0.026, 0.026, 0.02), Vector3(0, 0, 0.105), EMBER, 3.0, Vector3.ZERO, cigar)
			return cigar
	return at


## A sentry's rifle slung across the back, muzzle up behind the right shoulder, on a strap
## that comes over it and crosses the chest. In the hand, it stuck out behind the elbow.
func _sling_rifle(a: Dictionary) -> void:
	if not a.get("rig", false):
		return
	var chest := _bone_mount(a, "chest")
	var rifle := _node(chest, Vector3(0, 1.14, -0.19), Vector3(0, 0, 28))
	rifle.name = "Rifle"
	_box(Vector3(0.05, 0.36, 0.06), Vector3(0, -0.36, 0), WOOD_DARK, Vector3.ZERO, rifle)
	_box(Vector3(0.04, 0.3, 0.045), Vector3(0, -0.04, 0), WOOD, Vector3.ZERO, rifle)
	_box(Vector3(0.025, 0.72, 0.025), Vector3(0, 0.18, 0), IRON, Vector3.ZERO, rifle)
	var line: Array[Vector3] = [Vector3(-0.16, 1.28, -0.16), Vector3(-0.145, 1.375, -0.06)]
	for k in 7:
		var u := k / 6.0
		line.append(_front_at(a, lerpf(-0.13, 0.15, u), lerpf(1.36, 0.94, u)) + Vector3(0, 0, 0.008))
	line.append(Vector3(0.19, 0.93, -0.02))
	line.append(Vector3(0.13, 0.9, -0.17))
	for k in line.size() - 1:
		_strap(line[k], line[k + 1], 0.035, WOOD_DARK.darkened(0.3), chest)


## A cigar in the mouth: a straight body from the lips forward (tilted a little
## down), the glowing ember on its far end and, just past it, the tip node the
## smoke rises from. All of it is one rigid piece on the head, so the ember never
## drifts off the cigar.
func _cigar(a: Dictionary) -> Node3D:
	var m := _mount(a, "head")
	var at: Node3D = m[0]
	var mouth: Vector3 = m[1] + Vector3(-0.025, CIGAR_MOUTH_Y, CIGAR_MOUTH_Z)
	var cigar := _node(at, mouth, Vector3(10, -6, 0))
	cigar.name = "Cigar"
	_cyl(0.014, 0.014, CIGAR_LENGTH, Vector3(0, 0, CIGAR_LENGTH * 0.5), CIGAR, 6, Vector3(90, 0, 0), cigar)
	var ember := _glow(Vector3(0.026, 0.026, 0.02), Vector3(0, 0, CIGAR_LENGTH + 0.005), EMBER, 3.0, Vector3.ZERO, cigar)
	ember.name = "Ember"
	var tip := _node(cigar, Vector3(0, 0, CIGAR_LENGTH + 0.02))
	tip.name = "Tip"
	return tip


## A small mark on the face (the black eye, the broken nose), hidden until shown.
func _face_mark(a: Dictionary, offset: Vector3, color: Color, radius: float) -> Node3D:
	var m := _mount(a, "head")
	var spot := (m[1] as Vector3) + offset
	if a.get("rig", false):
		# On the skin, not inside the head (both marks were hidden in it).
		spot.z = _front_at(a, spot.x, spot.y).z + radius * 0.2
	var mark := _ball(radius, spot, color, Vector3(1, 0.8, 0.35), m[0])
	mark.visible = false
	return mark


## Where the hands hold the tiple (chest, rest space): its neck and its strings.
const TIPLE_NECK := Vector3(0.28, 1.2, 0.18)
const TIPLE_STRINGS := Vector3(0.0, 0.986, 0.28)


## The tiple (a small Colombian guitar) held across the chest; returns it.
func _tiple(a: Dictionary) -> Node3D:
	var m := _mount(a, "chest")
	var at: Node3D = _node(m[0], Vector3.ZERO)
	at.name = "Tiple"
	var base: Vector3 = m[1] + Vector3(0.02, -0.22, 0.2)
	var body := _cyl(0.15, 0.15, 0.08, base, Color(0.7, 0.45, 0.22), 10, Vector3(90, 0, 25), at)
	body.scale = Vector3(1.0, 1.0, 1.3)
	_cyl(0.045, 0.045, 0.085, base + Vector3(0, 0, 0.003), Color(0.18, 0.1, 0.05), 8, Vector3(90, 0, 0), at)
	_box(Vector3(0.05, 0.42, 0.03), base + Vector3(0.2, 0.2, 0.0), WOOD_DARK, Vector3(0, 0, -50), at)
	_box(Vector3(0.07, 0.1, 0.035), base + Vector3(0.38, 0.35, 0.0), WOOD_DARK, Vector3(0, 0, -50), at)
	return at


## Smoke: a few grey boxes that rise from `source`, grow and fade out (no particles).
func _smoke(count: int) -> Array[MeshInstance3D]:
	var puffs: Array[MeshInstance3D] = []
	for i in count:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.85, 0.88, 0.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.05
		puffs.append(_add_mesh(box, Vector3.ZERO, mat, Vector3(20 * i, 35 * i, 0), null))
	return puffs


func _animate_smoke(puffs: Array, source: Node3D, rate: float = 1.0) -> void:
	if source == null or not source.is_inside_tree():
		return
	var origin := _into.to_local(source.global_position)
	# Drift on along the cigar (away from the face), then up.
	var away := _into.global_transform.basis.inverse() * source.global_transform.basis.z
	away.y = 0.0
	away = away.normalized() if away.length() > 0.001 else Vector3.RIGHT
	for i in puffs.size():
		var puff: MeshInstance3D = puffs[i]
		var k := fposmod(_t * 0.45 * rate + float(i) / puffs.size(), 1.0)
		puff.visible = source.is_visible_in_tree()
		puff.position = origin + away * (0.06 * k) + Vector3(0.03 * sin(k * 9.0 + i), 0.04 + 0.5 * k, 0.0)
		puff.scale = Vector3.ONE * lerpf(0.5, 1.8, k)
		(puff.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - k) * smoothstep(0.0, 0.3, k)


# --- Pieces of the sets -----------------------------------------------------------

func _ground(color: Color, size: Vector2 = Vector2(90, 70), center: Vector3 = Vector3.ZERO) -> void:
	_box(Vector3(size.x, 0.2, size.y), center + Vector3(0, -0.1, 0), color)


## Pale blue moonlight, so the night sets read without going black.
func _moon() -> void:
	_sun(Color(0.62, 0.68, 1.0), 0.45, Vector3(-50, 35, 0))


func _sun(color: Color, energy: float, rot: Vector3) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.light_color = color
	sun.light_energy = energy
	sun.rotation_degrees = rot
	_into.add_child(sun)
	return sun


func _hills(color: Color, z: float) -> void:
	for spec: Array in [[-24.0, 11.0], [-8.0, 14.0], [9.0, 12.0], [26.0, 10.0]]:
		_ball(1.0, Vector3(spec[0], -2.0, z), color, Vector3(spec[1], spec[1] * 0.55, spec[1] * 0.6))


## A forest tree: straight trunk and a low-poly crown (comino trees are tall and straight).
func _jungle_tree(at: Vector3, height: float, radius: float, leaves: Color, parent: Node3D = null) -> void:
	_cyl(radius * 0.8, radius, height, at + Vector3(0, height * 0.5, 0), Color(0.42, 0.3, 0.2), 7, Vector3.ZERO, parent)
	_ball(1.6, at + Vector3(0, height + 0.6, 0), leaves, Vector3(1.2, 0.7, 1.2), parent)
	_ball(1.1, at + Vector3(0.9, height + 0.2, 0.3), leaves.lightened(0.08), Vector3.ONE, parent)


## A chonta palm: thin ringed trunk with thorns and a crown of fronds.
func _chonta(at: Vector3, height: float) -> void:
	_cyl(0.07, 0.09, height, at + Vector3(0, height * 0.5, 0), Color(0.3, 0.26, 0.2), 6)
	for i in 6:
		_cyl(0.0, 0.03, 0.12, at + Vector3(0.08, 0.4 + i * 0.35, 0), Color(0.12, 0.1, 0.08), 4, Vector3(0, i * 60, -90))
	for i in 7:
		_box(Vector3(0.18, 0.02, 1.4), at + Vector3(0, height, 0) + Basis(Vector3.UP, i * TAU / 7.0) * Vector3(0, -0.1, 0.6),
			JUNGLE.lightened(0.1), Vector3(25, rad_to_deg(i * TAU / 7.0), 0))


## A water surface `size` wide (x, z) whose top is at `pos`: a subdivided plane
## with the low-poly water shader (blue-teal, faceted slow ripples running along
## `flow`, frozen with reduce_motion). Never a road: no lines on it.
func _water(size: Vector2, pos: Vector3, flow: Vector2, darken: float = 0.0) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.subdivide_width = clampi(int(size.x / 0.6), 1, 120)
	mesh.subdivide_depth = clampi(int(size.y / 0.6), 1, 120)
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter(&"water_color", WATER.darkened(darken))
	mat.set_shader_parameter(&"crest_color", WATER_CREST.darkened(darken))
	mat.set_shader_parameter(&"flow", flow)
	mat.set_shader_parameter(&"speed", 0.0 if reduce_motion else 1.0)
	var node := _add_mesh(mesh, pos, mat, Vector3.ZERO, null)
	node.name = "Water"
	return node


func _rock(at: Vector3, size: Vector3) -> MeshInstance3D:
	return _ball(1.0, at, ROCK, size)


## A low house of the region: whitewashed walls, a gable tile roof (a closed
## prism: no open ends, no faces inside out), a porch (corredor) in front with
## posts that reach the roof. `porch` is the porch floor's top (0 = no raised
## floor). Unbuilt (being founded): a frame of posts, half a wall and the bare
## rafters, no tiles yet.
func _house(at: Vector3, width: float, depth: float, porch: float, night: bool, built: bool = true) -> void:
	var front := depth * 0.5
	# The plinth stands 3 cm proud of the walls, and the wall sits on it.
	# Shared faces along the bottom used to flicker in stripes.
	_box(Vector3(width + 0.06, HOUSE_PLINTH, depth + 0.06), at + Vector3(0, HOUSE_PLINTH * 0.5, 0), Color(0.62, 0.42, 0.3))
	var wall_height := HOUSE_WALL - HOUSE_PLINTH
	var wall_y := HOUSE_PLINTH + wall_height * 0.5
	if built:
		_box(Vector3(width, wall_height, depth), at + Vector3(0, wall_y, 0), WHITEWASH)
	else:
		for x: float in [-width * 0.5, 0.0, width * 0.5]:
			for z: float in [-front, front]:
				_box(Vector3(0.14, wall_height, 0.14), at + Vector3(x, wall_y, z), WOOD)
		_box(Vector3(width * 0.5, wall_height, 0.16), at + Vector3(-width * 0.25, wall_y, -front), WHITEWASH)
		_box(Vector3(width + 0.14, 0.12, 0.14), at + Vector3(0, HOUSE_WALL - 0.06, front), WOOD)
		_box(Vector3(width + 0.14, 0.12, 0.14), at + Vector3(0, HOUSE_WALL - 0.06, -front), WOOD)
	var window := Color(1.0, 0.78, 0.45) if night else Color(0.18, 0.13, 0.1)
	if built:
		_box(Vector3(0.9, 2.0, 0.06), at + Vector3(0, 0.35 + 1.0, front + 0.03), WOOD_DARK)
		for x: float in [-width * 0.3, width * 0.3]:
			if night:
				_glow(Vector3(0.7, 0.8, 0.04), at + Vector3(x, 1.5, front + 0.03), window, 1.4)
			else:
				_box(Vector3(0.7, 0.8, 0.04), at + Vector3(x, 1.5, front + 0.03), window)
			_box(Vector3(0.8, 0.06, 0.08), at + Vector3(x, 1.08, front + 0.05), WOOD_DARK)
	# Roof over the house and its porch: from the back eave to the front eave.
	var back := -front - HOUSE_EAVE
	var fore := front + 2.4 + HOUSE_EAVE
	var ridge_z := (back + fore) * 0.5
	var half := (fore - back) * 0.5
	if built:
		var roof := PrismMesh.new()
		roof.size = Vector3(fore - back, HOUSE_RISE, width + 0.8)
		_add_mesh(roof, at + Vector3(0, HOUSE_WALL + HOUSE_RISE * 0.5, ridge_z), _mat(TILE), Vector3(0, 90, 0), null)
	else:
		var slope := sqrt(half * half + HOUSE_RISE * HOUSE_RISE)
		var tilt := rad_to_deg(atan2(HOUSE_RISE, half))
		_box(Vector3(width + 0.6, 0.12, 0.12), at + Vector3(0, HOUSE_WALL + HOUSE_RISE, ridge_z), WOOD_DARK)
		for i in 6:
			var x := -width * 0.5 + i * width / 5.0
			for sgn: float in [1.0, -1.0]:
				_box(Vector3(0.08, 0.08, slope), at + Vector3(x, HOUSE_WALL + HOUSE_RISE * 0.5, ridge_z + half * 0.5 * sgn),
					WOOD, Vector3(tilt * sgn, 0, 0))
	# Porch floor and its steps (solid blocks from the ground, even rises).
	if porch > 0.0:
		# Its back edge tucked into the wall, so no face lies on the wall's.
		_box(Vector3(width - 0.02, porch, 2.46), at + Vector3(0, porch * 0.5, front + 1.17), Color(0.6, 0.38, 0.26))
		for i in 3:
			var top := porch * (3 - i) / 4.0
			_box(Vector3(0.9, top, 0.3), at + Vector3(0, top * 0.5, front + 2.4 + 0.15 + 0.3 * i), Color(0.55, 0.36, 0.25))
	# Posts from the porch floor up to the underside of the roof.
	var post_z := front + 2.25
	var roof_y := HOUSE_WALL + HOUSE_RISE * (1.0 - absf(post_z - ridge_z) / half)
	for x: float in [-width * 0.5 + 0.15, -width * 0.17, width * 0.17, width * 0.5 - 0.15]:
		if absf(x) < 0.6 and porch > 0.0:
			continue  # keep the steps clear
		_box(Vector3(0.14, roof_y - porch, 0.14), at + Vector3(x, porch + (roof_y - porch) * 0.5, post_z), WOOD)


## Steps up a porch: height of the stair/porch surface at `z` (house front at `front_z`).
func _porch_height(z: float, front_z: float, porch: float) -> float:
	var out := front_z + 2.4  # the porch's edge
	if z <= out:
		return porch
	var i := int((z - out) / 0.3)
	return porch * (3 - i) / 4.0 if i < 3 else 0.0


func _lantern(at: Vector3, energy: float = 1.6) -> OmniLight3D:
	_box(Vector3(0.12, 0.2, 0.12), at, IRON)
	_glow(Vector3(0.09, 0.14, 0.09), at, LAMP, 2.6)
	return _light(at + Vector3(0, -0.1, 0.3), LAMP, energy, 6.0)


## A low-poly ox (white zebu or brown), with a saw branded on its flank.
func _ox(at: Vector3, rot_y: float, color: Color) -> Node3D:
	var ox := _node(_into, at, Vector3(0, rot_y, 0))
	_box(Vector3(0.6, 0.62, 1.35), Vector3(0, 0.95, 0), color, Vector3.ZERO, ox)
	_box(Vector3(0.4, 0.28, 0.4), Vector3(0, 1.35, 0.35), color.darkened(0.08), Vector3.ZERO, ox)  # hump
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.5, 0.5]:
			_box(Vector3(0.13, 0.66, 0.13), Vector3(x, 0.33, z), color.darkened(0.15), Vector3.ZERO, ox)
	var head := _node(ox, Vector3(0, 1.1, 0.72))
	_box(Vector3(0.32, 0.32, 0.5), Vector3(0, 0, 0.18), color, Vector3(25, 0, 0), head)
	_box(Vector3(0.26, 0.18, 0.12), Vector3(0, -0.14, 0.42), color.darkened(0.3), Vector3(25, 0, 0), head)
	for s: float in [-1.0, 1.0]:
		_cyl(0.015, 0.035, 0.26, Vector3(0.18 * s, 0.2, 0.05), Color(0.9, 0.88, 0.8), 5, Vector3(0, 0, -40 * s), head)
		_box(Vector3(0.14, 0.05, 0.08), Vector3(0.2 * s, 0.06, 0.08), color.darkened(0.1), Vector3.ZERO, head)
	_box(Vector3(0.04, 0.5, 0.04), Vector3(0, 0.8, -0.7), color.darkened(0.2), Vector3(-15, 0, 0), ox)
	# The brand: a small saw (blade and teeth) on the left flank.
	_box(Vector3(0.01, 0.06, 0.3), Vector3(0.305, 1.0, -0.25), Color(0.15, 0.1, 0.08), Vector3.ZERO, ox)
	for i in 4:
		_box(Vector3(0.01, 0.04, 0.04), Vector3(0.305, 0.955, -0.37 + i * 0.08), Color(0.15, 0.1, 0.08), Vector3(45, 0, 0), ox)
	_box(Vector3(0.01, 0.1, 0.06), Vector3(0.305, 1.02, -0.06), Color(0.15, 0.1, 0.08), Vector3.ZERO, ox)
	ox.set_meta(&"head", head)
	return ox


## The kitchen dog: a low-poly mutt that sits and looks, wagging its tail.
func _dog(at: Vector3, rot_y: float) -> Dictionary:
	var dog := _node(_into, at, Vector3(0, rot_y, 0))
	var fur := Color(0.62, 0.45, 0.28)
	_box(Vector3(0.24, 0.24, 0.5), Vector3(0, 0.32, -0.05), fur, Vector3(-30, 0, 0), dog)
	for x: float in [-0.07, 0.07]:
		_box(Vector3(0.06, 0.3, 0.06), Vector3(x, 0.15, 0.12), fur.darkened(0.1), Vector3.ZERO, dog)
		_box(Vector3(0.08, 0.1, 0.18), Vector3(x + sign(x) * 0.04, 0.06, -0.2), fur.darkened(0.1), Vector3.ZERO, dog)
	var head := _node(dog, Vector3(0, 0.55, 0.14))
	_box(Vector3(0.2, 0.18, 0.2), Vector3.ZERO, fur, Vector3.ZERO, head)
	_box(Vector3(0.11, 0.09, 0.14), Vector3(0, -0.03, 0.15), fur.lightened(0.15), Vector3.ZERO, head)
	_box(Vector3(0.045, 0.035, 0.03), Vector3(0, 0.0, 0.225), Color(0.08, 0.06, 0.06), Vector3.ZERO, head)
	for x: float in [-0.055, 0.055]:
		_box(Vector3(0.03, 0.035, 0.02), Vector3(x, 0.04, 0.1), Color(0.08, 0.06, 0.06), Vector3.ZERO, head)
		_box(Vector3(0.06, 0.12, 0.03), Vector3(x * 1.6, 0.06, -0.04), fur.darkened(0.25), Vector3(0, 0, 25 * sign(x)), head)
	var tail := _node(dog, Vector3(0, 0.15, -0.32))
	_box(Vector3(0.04, 0.04, 0.26), Vector3(0, 0.05, -0.12), fur.darkened(0.1), Vector3(-30, 0, 0), tail)
	return {"root": dog, "head": head, "tail": tail}


# --- Sets -------------------------------------------------------------------------

## The hacienda being founded by the Cauca: the frame of the house waits for planks
## (only two on the trestles), the narrator shrugs, Simón his steward listens (0);
## then Simón, proud, offers to saw them (1).
func _build_cauca_hacienda() -> void:
	_d["env"] = _env_of(Color(0.62, 0.78, 0.92), Color(0.9, 0.86, 0.78), 0.75, Color(0.78, 0.84, 0.9), 0.006, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-4.6, 2.3, 6.6), Vector3(-3.6, 2.1, 5.9), Vector3(0.0, 1.2, -0.8), Vector3(0.3, 1.2, -0.8), 48.0),
		_shot_of(Vector3(1.1, 1.62, 3.1), Vector3(1.0, 1.6, 2.85), Vector3(-0.05, 1.45, 0.6), Vector3(0.0, 1.45, 0.6), 44.0),
	]
	_ground(GRASS, Vector2(90, 44), Vector3(0, 0, 13.0))
	_ground(GRASS, Vector2(90, 30), Vector3(0, 0, -34.0))
	_water(Vector2(90, 10), Vector3(0, -0.25, -14), Vector2(1, 0))  # the Cauca, below its banks
	_box(Vector3(90, 0.6, 0.8), Vector3(0, -0.3, -9.0), DIRT, Vector3(-30, 0, 0))
	_hills(GRASS.darkened(0.15), -32.0)
	_sky(false)
	_sun(Color(1.0, 0.92, 0.78), 0.9, Vector3(-40, -30, 0))
	# The frame stands well behind the two men (its porch posts end at z = -2.25 and
	# its bare rafters at z = -1.75): they talk on open ground in front of it, never
	# between its posts, and nothing stands between the camera and their faces.
	_house(Vector3(0.5, 0, HACIENDA_HOUSE_Z), 6.0, 3.0, 0.0, false, false)
	# Timber and adobes waiting for the walls; the narrator's first fences.
	for i in 4:
		_box(Vector3(2.4, 0.16, 0.16), Vector3(-3.6, 0.08 + i * 0.16, -0.2 + (i % 2) * 0.05), WOOD)
	for i in 6:
		_box(Vector3(0.4, 0.14, 0.24), Vector3(3.6 + (i % 3) * 0.42, 0.07 + int(i / 3) * 0.14, -0.4), Color(0.7, 0.5, 0.36))
	for i in 10:
		_box(Vector3(0.08, 0.8, 0.08), Vector3(-8.0 + i * 1.6, 0.4, 2.8), WOOD_DARK)
	_box(Vector3(15.0, 0.05, 0.04), Vector3(-0.8, 0.62, 2.8), WOOD)
	for x: float in [-10.0, -7.0, 8.0, 11.0]:
		_tree(Vector3(x, 0, -6.0), Color(0.32, 0.52, 0.26))
	# Two trestles with only two planks: there are no sawyers around.
	for x: float in [-2.6, -1.4]:
		_box(Vector3(0.08, 0.7, 0.5), Vector3(x, 0.35, 1.1), WOOD_DARK)
	for i in 2:
		_box(Vector3(1.8, 0.05, 0.3), Vector3(-2.0, 0.725 + i * 0.05, 1.0 + i * 0.12), PLANK)
	_d["owner"] = _cast("tale_owner", Vector3(-0.6, 0, 0.6), 60.0, &"shrug")
	_d["simon"] = _cast("tale_newcomer", Vector3(0.6, 0, 0.75), -70.0, &"listen")


## The war of 85 at night: the camp and its fire; the two sentries (Simón and the
## Indian) desert, walking off with their rifles towards the dark gully.
func _build_war_camp() -> void:
	_d["env"] = _env_of(NIGHT_SKY, Color(0.45, 0.47, 0.68), 0.95, Color(0.08, 0.08, 0.18), 0.02)
	_moon()
	_d["shots"] = [_shot_of(Vector3(3.4, 1.8, 5.4), Vector3(2.4, 1.75, 5.0), Vector3(-0.6, 1.0, -0.2), Vector3(-3.2, 0.95, -0.9), 48.0)]
	_ground(GRASS.darkened(0.5))
	_sky(true)
	for i in 4:
		var x := 2.5 + i * 2.2
		var tent := _cyl(1.1, 1.1, 2.2, Vector3(x, 0.55, -3.5 - (i % 2) * 1.5), Color(0.5, 0.48, 0.36), 3, Vector3(0, 0, 0))
		tent.rotation_degrees = Vector3(90, 0, 0)
		tent.scale = Vector3(1.0, 1.0, 0.95)
	_cyl(0.4, 0.45, 0.12, Vector3(5.0, 0.06, -1.5), ROCK.darkened(0.3), 8)
	_d["fire"] = _glow_cyl(0.22, 0.4, Vector3(5.0, 0.3, -1.5), Color(1.0, 0.5, 0.15), 3.0, 6)
	_d["fire_light"] = _light(Vector3(5.0, 0.9, -1.5), Color(1.0, 0.6, 0.3), 2.0, 8.0)
	# The cañada they slip away through: a dark gully of brush on the left.
	for i in 8:
		_ball(1.0, Vector3(-4.0 - i * 0.9, 0.3, -1.5 + (i % 3) * 1.2), JUNGLE.darkened(0.4), Vector3(0.9, 0.7, 0.9))
	var simon := _cast("tale_newcomer", Vector3(-0.1, 0, 0.3), -100.0, &"walk_rifle")
	var indio := _cast("tale_indio", Vector3(0.9, 0, -0.1), -100.0, &"walk_rifle")
	_light(Vector3(-1.5, 2.2, 1.6), Color(0.6, 0.65, 1.0), 0.9, 7.0)
	_sling_rifle(simon)
	_sling_rifle(indio)
	_d["simon"] = simon
	_d["indio"] = indio


## Four days walking through the forest among chonta palms, tired and hungry.
func _build_montana() -> void:
	_d["env"] = _env_of(Color(0.55, 0.7, 0.6), Color(0.6, 0.78, 0.6), 0.65, Color(0.5, 0.66, 0.52), 0.03, 0.5)
	_d["shots"] = [_shot_of(Vector3(-3.5, 1.6, 4.0), Vector3(1.5, 1.6, 4.0), Vector3(-3.0, 1.1, 0.0), Vector3(2.0, 1.1, 0.0), 48.0)]
	_ground(Color(0.36, 0.42, 0.24))
	_box(Vector3(90, 0.02, 1.4), Vector3(0, 0.01, 0.0), DIRT.darkened(0.15))
	_sun(Color(0.9, 1.0, 0.85), 0.6, Vector3(-60, 20, 0))
	for i in 18:
		var x := -16.0 + i * 1.9
		_chonta(Vector3(x, 0, -1.6 - (i % 3) * 0.9), 3.2 + (i % 4) * 0.5)
		if i % 2 == 0:
			_jungle_tree(Vector3(x + 0.8, 0, -4.5 - (i % 3)), 6.0 + (i % 3), 0.3, JUNGLE)
	for i in 12:
		_ball(1.0, Vector3(-14.0 + i * 2.6, 0.35, 2.4 + (i % 2) * 0.6), JUNGLE.lightened(0.05), Vector3(0.9, 0.6, 0.7))
	var simon := _cast("tale_newcomer", Vector3(-5.0, 0.02, 0.1), 90.0, &"walk_tired")
	var indio := _cast("tale_indio", Vector3(-6.2, 0.02, -0.1), 90.0, &"walk_tired")
	for a: Dictionary in [simon, indio]:
		if a.get("rig", false):
			a["clip"] = ANIM_WALK
	_d["simon"] = simon
	_d["indio"] = indio


## The Nus river and its tarabita: both banks, the water, one cable between two
## frames, the landing decks on legs and the box (cajón) hanging from its pulley.
## `dusk` for the last beat (the Indian alone).
func _river(dusk: bool) -> void:
	# Near bank (z > 2.2), the river, the far bank (z < -6.2).
	var grass := Color(0.45, 0.5, 0.3).darkened(0.25 if dusk else 0.0)
	_ground(grass, Vector2(90, 30), Vector3(0, 0, 17.2))
	_ground(grass, Vector2(90, 30), Vector3(0, 0, -21.2))
	_water(Vector2(90, 8.4), Vector3(0, -0.4, -2.0), Vector2(1, 0), 0.25 if dusk else 0.0)
	# Muddy banks sloping from the grass down into the water, a few stones on them.
	var mud := MUD.darkened(0.25 if dusk else 0.0)
	_box(Vector3(90, 0.3, 1.1), Vector3(0, -0.38, 1.75), mud, Vector3(-28, 0, 0))
	_box(Vector3(90, 0.3, 1.1), Vector3(0, -0.38, -5.75), mud, Vector3(28, 0, 0))
	for x: float in [-7.5, -4.2, 3.4, 8.1, 11.5]:
		_rock(Vector3(x, -0.3, 1.5), Vector3(0.35, 0.18, 0.3))
		_rock(Vector3(x - 1.7, -0.3, -5.5), Vector3(0.3, 0.16, 0.28))
	_hills(JUNGLE.darkened(0.4 if dusk else 0.1), -26.0)
	for x: float in [-9.0, -6.0, 6.5, 9.5]:
		_jungle_tree(Vector3(x, 0, -9.0), 5.0, 0.25, JUNGLE.darkened(0.3 if dusk else 0.0))
		_jungle_tree(Vector3(x + 1.0, 0, 7.5), 4.5, 0.25, JUNGLE.darkened(0.3 if dusk else 0.0))
	# Rocks (peñas) on the far bank.
	for spec: Array in [[Vector3(-1.8, 0.3, -7.3), Vector3(0.9, 0.6, 0.8)], [Vector3(-1.1, 0.25, -8.6), Vector3(0.7, 0.5, 0.7)],
			[Vector3(-3.6, 0.4, -8.0), Vector3(1.2, 0.8, 1.0)], [Vector3(2.2, 0.3, -7.9), Vector3(1.0, 0.6, 0.8)]]:
		_rock(spec[0], spec[1])
	# The tarabita: two frames of posts, one cable, a pulley and the cajón.
	var high := 3.5
	for z: float in [TARABITA_NEAR, TARABITA_FAR]:
		for x: float in [-0.7, 0.7]:
			_box(Vector3(0.16, high + 0.3, 0.16), Vector3(x, (high + 0.3) * 0.5, z), WOOD_DARK)
		_box(Vector3(1.6, 0.16, 0.18), Vector3(0, high, z), WOOD_DARK)
		# The landing decks stand on the river side of each frame, on four legs.
		var deck_z := z + (-0.9 if z > 0 else 0.9)
		_box(Vector3(1.4, 0.08, 1.2), Vector3(0, CAJON_FLOOR - 0.04, deck_z), WOOD)
		for x: float in [-0.62, 0.62]:
			for dz: float in [-0.52, 0.52]:
				_box(Vector3(0.08, CAJON_FLOOR + 0.5, 0.08), Vector3(x, (CAJON_FLOOR - 0.5) * 0.5, deck_z + dz), WOOD_DARK)
	var length := TARABITA_NEAR - TARABITA_FAR
	var mid := (TARABITA_NEAR + TARABITA_FAR) * 0.5
	_cyl(0.015, 0.015, length, Vector3(0, high - 0.05, mid), Color(0.2, 0.2, 0.22), 6, Vector3(90, 0, 0))
	_cyl(0.02, 0.02, length, Vector3(ROPE.x, ROPE.y, mid), Color(0.55, 0.45, 0.3), 5, Vector3(90, 0, 0))  # the pull rope
	# The end of the rope the ferryman pulls, past the far frame.
	_d["rope_end"] = _cyl(0.02, 0.02, TARABITA_FAR - ROPE_END, Vector3(ROPE.x, ROPE.y, (TARABITA_FAR + ROPE_END) * 0.5), Color(0.55, 0.45, 0.3), 5, Vector3(90, 0, 0))
	var cajon := _node(_into, Vector3(0, CAJON_FLOOR, TARABITA_FAR))
	_box(Vector3(1.0, 0.05, 0.9), Vector3(0, -0.025, 0), WOOD, Vector3.ZERO, cajon)
	for x: float in [-0.5, 0.5]:
		_box(Vector3(0.04, 0.55, 0.9), Vector3(x, 0.27, 0), WOOD, Vector3.ZERO, cajon)
	for z: float in [-0.45, 0.45]:
		_box(Vector3(1.0, 0.55, 0.04), Vector3(0, 0.27, z), WOOD, Vector3.ZERO, cajon)
	# From the sides of the box up to the pulley: leaning the other way, they crossed the rider.
	for x: float in [-0.48, 0.48]:
		_cyl(0.01, 0.01, high - CAJON_FLOOR - 0.6, Vector3(0.27 * sign(x), (high - CAJON_FLOOR) * 0.5 + 0.2, 0), Color(0.55, 0.45, 0.3), 4, Vector3(0, 0, 12 * sign(x)), cajon)
	_cyl(0.08, 0.08, 0.06, Vector3(0, high - CAJON_FLOOR - 0.05, 0), IRON, 10, Vector3(0, 0, 90), cajon)
	_d["cajon"] = cajon


## The Nus: the ferryman shouts from the far bank (0); Simón shouts that he is a
## sawyer and the Indian, honest, says he is only a peón (1); the box takes Simón
## across while the Indian stays on the bank (2).
func _build_rio_nus() -> void:
	_d["env"] = _env_of(Color(0.7, 0.82, 0.88), Color(0.85, 0.85, 0.8), 0.7, Color(0.75, 0.82, 0.85), 0.01, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(3.3, 1.8, 6.6), Vector3(3.2, 1.78, 6.4), Vector3(-2.3, 1.0, -6.9), Vector3(-2.3, 1.0, -6.9), 30.0),
		_shot_of(Vector3(1.95, 1.58, 1.6), Vector3(1.93, 1.56, 1.85), Vector3(1.9, 1.4, 4.15), Vector3(1.9, 1.4, 4.15), 46.0),
		_shot_of(Vector3(6.4, 2.6, 0.8), Vector3(6.0, 2.5, 0.2), Vector3(0.6, 1.3, 1.4), Vector3(0.0, 1.4, -3.2), 56.0),
	]
	_river(false)
	_sky(false)
	_sun(Color(1.0, 0.95, 0.85), 0.9, Vector3(-45, 30, 0))
	_d["simon"] = _cast("tale_newcomer", Vector3(1.4, 0, 4.1), 180.0, &"listen")
	_d["indio"] = _cast("tale_indio", Vector3(2.4, 0, 4.2), 190.0, &"listen")
	_d["keeper"] = _cast("tale_ferryman", Vector3(-2.6, 0, -6.9), 18.0, &"shout")


## The Count's house at the mine: by day, the deal of the twelve reales (a
## handshake on the porch, two peones carrying axes across the yard); by night the
## porch with the lantern where Simón eats and then sings to the Count's family.
func _build_conde_house(night: bool) -> void:
	_sky(night)
	_ground(DIRT if not night else DIRT.darkened(0.45))
	_hills(JUNGLE.darkened(0.2 if not night else 0.6), -30.0)
	_house(Vector3(0, 0, -2.6), 7.0, 3.2, PORCH_TOP, night)
	# Workers' quarters (cuarteles de peones) and the mine's timber further away.
	for i in 3:
		var at := Vector3(-11.0 + i * 4.2, 0, -9.0)
		_box(Vector3(3.6, 2.0, 2.2), at + Vector3(0, 1.0, 0), Color(0.6, 0.45, 0.3).darkened(0.3 if night else 0.0))
		var roof := PrismMesh.new()
		roof.size = Vector3(2.7, 0.9, 3.9)
		_add_mesh(roof, at + Vector3(0, 2.45, 0), _mat(Color(0.62, 0.55, 0.32).darkened(0.3 if night else 0.0)), Vector3(0, 90, 0), null)
	for x: float in [7.5, 10.5]:
		_jungle_tree(Vector3(x, 0, -6.0), 5.0, 0.25, JUNGLE.darkened(0.3 if night else 0.0))
	if not night:
		_d["env"] = _env_of(Color(0.66, 0.8, 0.9), Color(0.9, 0.86, 0.78), 0.75, Color(0.8, 0.85, 0.9), 0.006, 0.6)
		_d["shots"] = [_shot_of(Vector3(-1.7, 2.05, 5.6), Vector3(-1.3, 2.0, 5.1), Vector3(-0.4, 1.4, 0.3), Vector3(-0.3, 1.45, 0.3), 50.0)]
		_sun(Color(1.0, 0.93, 0.8), 0.9, Vector3(-40, -25, 0))
		_d["count"] = _cast("tale_count", Vector3(0.42, PORCH_TOP, 0.50), -90.0, &"shake")
		_d["simon"] = _cast("tale_newcomer", Vector3(-0.42, PORCH_TOP, 0.20), 90.0, &"shake")
		var peons: Array[Dictionary] = []
		for i in 2:
			var peon := _cast("tale_peon", Vector3(-4.6 + i * 0.7, 0, 2.3 + i * 0.5), 90.0, &"walk")
			_in_hand(peon, &"axe", "R")
			peons.append(peon)
		_d["peons"] = peons
		return
	_d["env"] = _env_of(NIGHT_SKY, Color(0.4, 0.37, 0.6), 0.6, Color(0.1, 0.1, 0.22), 0.018)
	# The camera looks in between the two middle porch posts (x = ±1.19, z = 1.25),
	# so no post crosses the people, and the family sits in an arc where nobody
	# hides another's face (the children in front are short).
	_d["shots"] = [_shot_of(Vector3(0.35, 1.85, 3.75), Vector3(0.25, 1.8, 3.45), Vector3(-0.15, 1.0, -0.2), Vector3(-0.15, 1.0, -0.25), 50.0)]
	_moon()
	_lantern(Vector3(-0.4, PORCH_TOP + 2.0, -0.95), 2.2)
	_light(Vector3(0.6, 2.2, 2.8), Color(0.55, 0.6, 1.0), 0.7, 6.0)
	# The family on the porch, facing Simón: the Count and the lady on stools, the children.
	_d["count"] = _cast("tale_count", Vector3(0.6, PORCH_TOP, -0.6), -79.0, &"seated_listen", true)
	_d["lady"] = _cast("tale_lady", Vector3(1.0, PORCH_TOP, 0.0), -96.0, &"seated_listen", true)
	_d["boy"] = _cast("tale_child", Vector3(0.82, PORCH_TOP, 0.8), -112.0, &"seated_listen", true)
	_d["girl"] = _cast("tale_girl", Vector3(0.45, PORCH_TOP, 0.45), -113.0, &"seated_listen", true)
	# Simón on a stool by a small table with his plate (empty once he ate).
	var singer := _cast("tale_newcomer", Vector3(-1.2, PORCH_TOP, -0.25), 80.0, &"eat", true)
	_d["singer"] = singer
	_d["tiple"] = _tiple(singer)
	_d["tip"] = _cigar(singer)
	_d["smoke"] = _smoke(6)
	var table := Vector3(-1.0, PORCH_TOP, -0.78)
	_box(Vector3(0.5, 0.04, 0.4), table + Vector3(0, 0.6, 0), WOOD)
	for x: float in [-0.21, 0.21]:
		for z: float in [-0.16, 0.16]:
			_box(Vector3(0.04, 0.58, 0.04), table + Vector3(x, 0.29, z), WOOD_DARK)
	# The plate is on his lap while he eats, and back on the table, empty, when he sings.
	var plate := _node(_into, table + Vector3(0, 0.633, 0))
	plate.name = "Plate"
	_d["plate"] = plate
	_d["plate_table"] = plate.position
	_d["plate_lap"] = plate.position
	if singer.get("rig", false):
		var lap := (_carried(singer, "thigh.L", PLATE_LAP * Vector3(-1, 1, 1)) + _carried(singer, "thigh.R", PLATE_LAP)) * 0.5
		_d["plate_lap"] = _into.to_local(lap)
	_cyl(0.12, 0.1, 0.025, Vector3.ZERO, Color(0.92, 0.9, 0.84), 10, Vector3.ZERO, plate)
	var food: Array[Node3D] = []
	for i in 4:
		food.append(_cyl(0.025, 0.022, 0.1, Vector3(-0.05 + i * 0.03, 0.027, -0.02 + (i % 2) * 0.04), Palette.BRAND_YELLOW if i % 2 else Color(0.9, 0.85, 0.7), 6, Vector3(0, 30 * i, 90), plate))
	_d["food"] = food


## In the forest by the creek: comino trees marked with white blazes; Simón smokes
## his cigar and washes his clothes on a flat rock in the creek.
func _build_monte_comino() -> void:
	_d["env"] = _env_of(Color(0.6, 0.75, 0.62), Color(0.72, 0.82, 0.66), 0.75, Color(0.55, 0.7, 0.55), 0.018, 0.5)
	_d["shots"] = [_shot_of(Vector3(-1.4, 1.55, 4.4), Vector3(-1.1, 1.5, 4.1), Vector3(0.9, 0.95, 0.4), Vector3(1.0, 1.0, 0.3), 50.0)]
	_ground(Color(0.34, 0.42, 0.24), Vector2(40, 70), Vector3(-18.5, 0, 0))
	_ground(Color(0.34, 0.42, 0.24), Vector2(40, 70), Vector3(25.0, 0, 0))
	_sun(Color(0.95, 1.0, 0.85), 0.75, Vector3(-55, 15, 0))
	_water(Vector2(3.5, 70), Vector3(3.25, -0.2, 0.0), Vector2(0, 1))  # the creek
	_box(Vector3(0.7, 0.2, 70), Vector3(1.65, -0.22, 0.0), MUD, Vector3(0, 0, -24))  # its banks
	_box(Vector3(0.7, 0.2, 70), Vector3(4.85, -0.22, 0.0), MUD, Vector3(0, 0, 24))
	# Comino trees, tall and straight, with the white blazes Simón cut on them.
	var marks: Array[Node3D] = []
	for i in 7:
		var at := Vector3(-3.6 + (i % 4) * 1.5, 0, -1.4 - int(i / 4) * 2.2 - (i % 2) * 0.4)
		_jungle_tree(at, 8.5, 0.32, JUNGLE.darkened(0.05))
		var mark := _box(Vector3(0.24, 0.32, 0.06), at + Vector3(0, 1.35, 0.3), PLANK.lightened(0.3))
		if i == 2:
			mark.position = at + Vector3(0.3, 1.35, 0.05)
			mark.rotation_degrees.y = 90.0
		marks.append(mark)
	_d["marks"] = marks
	# Simón's flat rock in the creek and his clothes drying on the stones.
	_box(Vector3(1.2, 0.3, 1.0), Vector3(2.2, -0.05, 0.4), ROCK)
	for i in 3:
		_rock(Vector3(0.6 + i * 0.35, 0.05, -0.3 + i * 0.4), Vector3(0.3, 0.1, 0.25))
		_box(Vector3(0.4, 0.03, 0.3), Vector3(0.6 + i * 0.35, 0.16, -0.3 + i * 0.4), [Color(0.85, 0.83, 0.75), Color(0.55, 0.5, 0.42), Color(0.75, 0.7, 0.6)][i], Vector3(0, 20 * i, 0))
	# First he marks a comino with his machete, then he washes on the flat rock
	# (the beat cuts from one to the other: the days go by).
	# An arm and a blade away from the trunk: closer, the machete went through it.
	var marker := _cast("tale_newcomer", MARKER_AT, -90.0, &"chop_one")
	_in_hand(marker, &"machete")
	_d["marker"] = marker
	_d["marker_tip"] = _cigar(marker)
	# He kneels on the flat rock and rubs the cloth on a stone in front of him.
	var washer := _cast("tale_newcomer", Vector3(2.4, 0.1 - KNEEL_DROP, 0.5), WASH_YAW, &"wash")
	var stone := _node(_into, Vector3(2.4, 0.1, 0.5) + Basis(Vector3.UP, deg_to_rad(WASH_YAW)) * Vector3(0, 0, WASH_STONE.y), Vector3(0, WASH_YAW, 0))
	stone.name = "WashStone"
	_box(Vector3(0.5, WASH_STONE.x, 0.36), Vector3(0, WASH_STONE.x * 0.5, 0), ROCK.lightened(0.06), Vector3.ZERO, stone)
	_box(Vector3(0.36, 0.025, 0.3), Vector3(0, WASH_STONE.x + 0.012, 0), Color(0.8, 0.78, 0.7), Vector3(0, 8, 0), stone)
	_box(Vector3(0.02, 0.2, 0.26), Vector3(0.18, WASH_STONE.x - 0.09, 0), Color(0.8, 0.78, 0.7), Vector3(0, 8, 0), stone)
	_d["wash_stone"] = stone
	_d["washer"] = washer
	_d["tip"] = _cigar(washer)
	_d["smoke"] = _smoke(5)


## The saw pit: a scaffold three meters twenty high, the log on top, the big saw.
## 0 «¿de abajo o de arriba?»; 1 the sawdust on Simón and the fall of both; 2 the deal.
func _build_aserradero() -> void:
	_d["env"] = _env_of(Color(0.72, 0.82, 0.88), Color(0.9, 0.86, 0.76), 0.75, Color(0.8, 0.84, 0.86), 0.008, 0.6)
	_d["shots"] = [
		# Shots 0 and 2: the two men stand on open ground IN FRONT of the scaffold
		# (its front posts are at z = 0.4) and the camera stays back far enough to show
		# its top, so the posts read as behind them, never as a cage around them.
		_shot_of(Vector3(0.0, 1.8, 5.6), Vector3(0.0, 1.76, 5.2), Vector3(0.0, 1.75, 0.8), Vector3(0.0, 1.72, 0.8), 48.0),
		_shot_of(Vector3(-4.4, 2.3, 6.8), Vector3(-3.9, 2.2, 6.3), Vector3(0.4, 2.1, 0.2), Vector3(0.4, 1.0, 0.9), 52.0),
		_shot_of(Vector3(0.1, 1.75, 5.8), Vector3(0.1, 1.72, 5.5), Vector3(0.0, 1.6, 1.4), Vector3(0.0, 1.6, 1.4), 44.0),
	]
	_ground(DIRT)
	_sky(false)
	_sun(Color(1.0, 0.93, 0.8), 0.9, Vector3(-40, -25, 0))
	_hills(JUNGLE.darkened(0.1), -30.0)
	for x: float in [-8.0, -5.0, 6.0, 9.0]:
		_jungle_tree(Vector3(x, 0, -6.0), 6.5, 0.3, JUNGLE)
	# The scaffold: four posts, beams, a plank walk on top behind the log.
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.1, 0.4]:
			_box(Vector3(0.18, SCAFFOLD_TOP, 0.18), Vector3(x, SCAFFOLD_TOP * 0.5, z), WOOD_DARK)
		_box(Vector3(0.12, 0.12, 1.7), Vector3(x, SCAFFOLD_TOP - 0.06, -0.35), WOOD_DARK)
		_box(Vector3(0.08, 3.4, 0.08), Vector3(x, SCAFFOLD_TOP * 0.5, -0.35), WOOD_DARK.darkened(0.15), Vector3(28, 0, 0))
	_box(Vector3(3.4, 0.1, 0.9), Vector3(0, SCAFFOLD_TOP - 0.05, -0.75), PLANK.darkened(0.1))
	# The ladder to climb up.
	for x: float in [-2.25, -1.85]:
		_box(Vector3(0.06, SCAFFOLD_TOP + 0.3, 0.06), Vector3(x, (SCAFFOLD_TOP + 0.3) * 0.5, -0.6), WOOD)
	for i in 9:
		_box(Vector3(0.42, 0.04, 0.04), Vector3(-2.05, 0.35 + i * 0.36, -0.6), WOOD)
	# The log (troza) with its chalk line, and the cut planks.
	_cyl(0.34, 0.34, 3.6, Vector3(0, SCAFFOLD_TOP + 0.34, 0.05), Color(0.5, 0.36, 0.24), 9, Vector3(0, 0, 90))
	_box(Vector3(3.6, 0.005, 0.02), Vector3(0, SCAFFOLD_TOP + 0.68, 0.05), Color(0.95, 0.95, 0.95))
	var planks: Array[Node3D] = []
	for i in 6:
		planks.append(_box(Vector3(2.6, 0.06, 0.3), Vector3(3.6, 0.03 + i * 0.062, 1.6), PLANK.darkened(0.04 * (i % 3))))
	_d["planks"] = planks
	# The big saw (comemaderas): a long blade with a handle at each end.
	var saw := _node(_into, Vector3(0.5, 0, 0.05))
	_box(Vector3(0.01, 2.6, 0.22), Vector3(0, 2.75, 0), BLADE, Vector3.ZERO, saw)
	for i in 10:
		_box(Vector3(0.011, 0.06, 0.06), Vector3(0, 1.6 + i * 0.25, 0.12), BLADE.darkened(0.2), Vector3(45, 0, 0), saw)
	# Cross handles (tillers) at both ends of the blade, as on a real pit saw: they
	# run across, so the lower one no longer goes through the man below.
	_box(Vector3(0.46, 0.05, 0.05), Vector3(0, 4.1, 0), WOOD_DARK, Vector3.ZERO, saw)
	_box(Vector3(0.46, 0.05, 0.05), Vector3(0, 1.45, 0), WOOD_DARK, Vector3.ZERO, saw)
	_d["saw"] = saw
	# The sawdust: a falling stream of small boxes and a growing pile (no particles).
	var dust: Array[Node3D] = []
	for i in 12:
		dust.append(_box(Vector3(0.05, 0.05, 0.05), Vector3(0.5, 3.0, 0.3), SAWDUST, Vector3(30 * i, 45 * i, 0)))
	_d["dust"] = dust
	_d["dust_pile"] = _cyl(0.0, 0.38, 0.16, Vector3(0.35, 0.08, 1.05), SAWDUST, 8)
	_d["sawyer"] = _cast("tale_sawyer", Vector3(0.75, 0, SAW_PIT_FRONT_Z), -110.0, &"updown")
	_d["simon"] = _cast("tale_newcomer", Vector3(-0.75, 0, SAW_PIT_FRONT_Z), 110.0, &"scratch")
	_d["eye"] = _face_mark(_d["simon"], Vector3(-0.042, 0.115, 0.1), Color(0.36, 0.18, 0.42), 0.032)
	_d["nose"] = _face_mark(_d["sawyer"], Vector3(0, 0.085, 0.12), Color(0.8, 0.15, 0.15), 0.028)
	# Their hats on the ground after the fall: on the heads, they went through it.
	_d["loose_hats"] = [_hat_shape(_into, Vector3(2.35, 0.012, 2.75), STRAW, Color(0.15, 0.12, 0.1)),
		_hat_shape(_into, Vector3(-1.35, 0.012, 1.95), STRAW, Color(0.15, 0.12, 0.1))]
	# The two reales on Simón's open right palm for the deal (placed each frame).
	var coins := _node(_into, Vector3.ZERO)
	for i in 2:
		_cyl(0.04, 0.04, 0.008, Vector3(0.035 * i, 0.014 * i, 0.005 * i), COIN, 10, Vector3(90, 0, 0), coins)
	_d["coins"] = coins


## Sopetrán: Simón's house and his fifteen oxen, after a year as head sawyer.
func _build_sopetran() -> void:
	_d["env"] = _env_of(Color(0.68, 0.82, 0.94), Color(0.92, 0.88, 0.8), 0.75, Color(0.82, 0.86, 0.9), 0.006, 0.6)
	_d["shots"] = [_shot_of(Vector3(-3.2, 3.4, 11.0), Vector3(-2.2, 3.2, 10.4), Vector3(3.6, 1.0, -0.4), Vector3(3.8, 1.1, -0.4), 54.0)]
	_ground(GRASS)
	_box(Vector3(40, 0.02, 3.0), Vector3(-6.0, 0.01, 1.6), DIRT)
	_sky(false)
	_sun(Color(1.0, 0.93, 0.8), 0.9, Vector3(-40, -30, 0))
	_hills(GRASS.darkened(0.15), -30.0)
	_house(Vector3(0.0, 0, -3.0), 6.0, 3.0, 0.0, false)
	_house(Vector3(-8.0, 0, -3.5), 6.0, 3.0, 0.0, false)
	for x: float in [-4.0, 4.0]:
		_tree(Vector3(x, 0, -1.2), Color(0.34, 0.55, 0.28))
	# The corral with the fifteen oxen.
	for i in 17:
		_box(Vector3(0.1, 1.0, 0.1), Vector3(3.2 + i * 0.75, 0.5, 2.6), WOOD_DARK)
	_box(Vector3(12.2, 0.06, 0.05), Vector3(9.2, 0.85, 2.6), WOOD)
	_box(Vector3(12.2, 0.06, 0.05), Vector3(9.2, 0.5, 2.6), WOOD)
	var oxen: Array[Node3D] = []
	for i in 15:
		var at := Vector3(4.4 + (i % 5) * 2.3, 0, 1.3 - int(i / 5) * 2.2 + (i % 2) * 0.3)
		oxen.append(_ox(at, 85.0 + (i % 3) * 8.0, [Color(0.92, 0.9, 0.84), Color(0.55, 0.38, 0.26), Color(0.82, 0.78, 0.7)][i % 3]))
	_d["oxen"] = oxen
	# 1 mm above the dirt path (top at 0.02): the soles used to lie on its plane.
	_d["simon"] = _cast("tale_newcomer", Vector3(1.6, 0.021, 2.2), 15.0, &"crossed")


## Dusk by the Nus: the Indian alone on a rock of the near bank, head down, the
## empty box of the tarabita on the far side.
func _build_indio_solo() -> void:
	_d["env"] = _env_of(Color(0.86, 0.52, 0.42), Color(0.7, 0.52, 0.58), 0.6, Color(0.7, 0.45, 0.45), 0.014, 0.7)
	_d["shots"] = [_shot_of(Vector3(4.7, 1.3, 2.0), Vector3(4.5, 1.28, 2.2), Vector3(2.3, 0.75, 4.4), Vector3(2.3, 0.75, 4.4), 46.0)]
	_river(true)
	_glow_ball(2.2, Vector3(-18, 3.0, -38), Color(1.0, 0.6, 0.3), 2.2)
	_sun(Color(1.0, 0.62, 0.42), 0.7, Vector3(-12, -120, 0))
	_d["indio"] = _cast("tale_indio", Vector3(2.5, 0, 4.4), 215.0, &"sad_seated", true, true)
	_feel(_d["indio"], SORROW)


# --- Shot staging and animation ------------------------------------------------

func _put(a: Dictionary, pos: Vector3, rot_y: float, mode: StringName, rot_x: float = 0.0) -> void:
	var root: Node3D = a["root"]
	root.position = pos
	root.rotation_degrees = Vector3(rot_x, rot_y, 0)
	a["mode"] = mode
	if a.get("rig", false):
		a["clip"] = ANIM_IDLE


## Puts the people of the set where shot `_shot` starts (sets are cached and
## replayed, so every shot restates who stands where and what they do).
func _stage_tale_shot() -> void:
	var d: Dictionary = _data[_set_id]
	match _set_id:
		&"cauca_hacienda":
			(d["owner"] as Dictionary)["mode"] = [&"shrug", &"listen"][mini(_shot, 1)]
			(d["simon"] as Dictionary)["mode"] = [&"listen", &"boast"][mini(_shot, 1)]
		&"rio_nus":
			var simon: Dictionary = d["simon"]
			var indio: Dictionary = d["indio"]
			var keeper: Dictionary = d["keeper"]
			# In the first shot they leave the ferryman in sight between the two of them.
			_put(simon, Vector3(1.5 if _shot == 0 else 1.4, 0, 4.1), 180.0, [&"listen", &"shout", &"ride"][mini(_shot, 2)])
			_put(indio, Vector3(1.3, 0, 4.6) if _shot == 2 else Vector3(2.98 if _shot == 0 else 2.4, 0, 4.2), 200.0 if _shot == 2 else 190.0, [&"listen", &"listen", &"sad"][mini(_shot, 2)])
			_feel(indio, SORROW if _shot == 2 else PLAIN)
			if _shot < 2:
				_put(keeper, Vector3(-2.6, 0, -6.9), 18.0, &"shout" if _shot == 0 else &"listen")
			else:
				_put(keeper, KEEPER_PULLS, 0.0, &"pull_rope")
			(d["rope_end"] as Node3D).visible = _shot == 2
		&"aserradero":
			_stage_saw_pit(d)


func _feel(a: Dictionary, face: Dictionary) -> void:
	var model := a.get("model") as Node
	if model != null and model.has_method(&"set_face"):
		model.set_face(face)


func _stage_saw_pit(d: Dictionary) -> void:
	var simon: Dictionary = d["simon"]
	var sawyer: Dictionary = d["sawyer"]
	match _shot:
		0:
			_put(sawyer, Vector3(0.7, 0, SAW_PIT_FRONT_Z), -62.0, &"updown")
			_put(simon, Vector3(-0.7, 0, SAW_PIT_FRONT_Z), 62.0, &"scratch")
		1:
			_put(sawyer, Vector3(0.5, SCAFFOLD_TOP, -0.45), 0.0, &"pit_top")
			_put(simon, Vector3(0.5, 0, 0.62), 180.0, &"flail")
		_:
			# At arm's length: their hands meet over the coins.
			_put(sawyer, Vector3(0.44, 0, SAW_PIT_FRONT_Z + 0.4), -100.0, &"take")
			_put(simon, Vector3(-0.44, 0, SAW_PIT_FRONT_Z + 0.4), 100.0, &"offer")
	_drop_hats(d, false)
	(d["eye"] as Node3D).visible = _shot == 2
	(d["nose"] as Node3D).visible = _shot == 2
	(d["coins"] as Node3D).visible = _shot == 2
	var planks: Array = d["planks"]
	for i in planks.size():
		(planks[i] as Node3D).visible = i < 2
	(d["dust_pile"] as Node3D).visible = _shot >= 1


## The two men's hats: on their heads, or on the ground beside them once they fell.
func _drop_hats(d: Dictionary, dropped: bool) -> void:
	for key: String in ["simon", "sawyer"]:
		((d[key] as Dictionary)["hat"] as Node3D).visible = not dropped
	for hat: Node3D in d["loose_hats"]:
		hat.visible = dropped


func _animate_extra_set(d: Dictionary, p: float, delta: float) -> void:
	_drift_clouds(d, delta)
	var still := reduce_motion
	match _set_id:
		&"war_camp":
			(d["fire_light"] as OmniLight3D).light_energy = 2.0 * _pulse
			var k := 0.5 if still else p
			_walk_line(d["simon"], Vector3(-0.1, 0, 0.3), Vector3(-4.4, 0, -0.6), k)
			_walk_line(d["indio"], Vector3(0.9, 0, -0.1), Vector3(-3.3, 0, -1.0), k)
		&"montana":
			var k := 0.5 if still else p
			_walk_line(d["simon"], Vector3(-4.0, 0.02, 0.1), Vector3(1.6, 0.02, 0.1), k)
			_walk_line(d["indio"], Vector3(-5.2, 0.02, -0.1), Vector3(0.4, 0.02, -0.1), k)
		&"rio_nus":
			_animate_tarabita(d, p)
		&"mina_conde":
			var peons: Array = d["peons"]
			for i in peons.size():
				var from := Vector3(-4.6 + i * 0.7, 0, 2.3 + i * 0.5)
				_walk_line(peons[i], from, from + Vector3(2.5, 0, 0), 0.5 if still else p)
		&"conde_noche":
			# «comió como nunca» and then «les cantó guabinas» with the tiple.
			var singing := still or _t >= SUPPER_SECONDS
			var singer: Dictionary = d["singer"]
			singer["mode"] = &"tiple" if singing else &"eat"
			(d["tiple"] as Node3D).visible = singing
			# No cigar in his mouth while he eats.
			((d["tip"] as Node3D).get_parent() as Node3D).visible = singing
			(d["plate"] as Node3D).position = d["plate_table"] if singing else d["plate_lap"]
			for food: Node3D in d["food"]:
				food.visible = not singing
			_animate_smoke(d["smoke"], d["tip"], 0.7)
		&"monte_comino":
			# The blazes appear one by one: the days go by marking trees.
			var washing := not still and p >= 0.5
			_set_actor_visible(d["marker"], not washing)
			_set_actor_visible(d["washer"], washing)
			var marks: Array = d["marks"]
			(marks[2] as Node3D).visible = still or p >= 0.3
			_animate_smoke(d["smoke"], d["tip"] if washing else d["marker_tip"], 0.6)
		&"aserradero":
			_animate_saw_pit(d, p)
		&"sopetran":
			var oxen: Array = d["oxen"]
			for i in oxen.size():
				var head: Node3D = (oxen[i] as Node3D).get_meta(&"head")
				head.rotation_degrees.x = 0.0 if still else 12.0 * maxf(sin(_t * 0.7 + i * 1.3), 0.0)
		&"indio_solo":
			_animate_tarabita(d, p)


func _drift_clouds(d: Dictionary, delta: float) -> void:
	if d.has("clouds") and not reduce_motion:
		for cloud: Node3D in d["clouds"]:
			cloud.position.x = fposmod(cloud.position.x + delta * 0.6 + 35.0, 70.0) - 35.0


## The river flows; in rio_nus:1 Simón shouts, then the Indian answers; in
## rio_nus:2 the box carries Simón from the near deck to the far one.
func _animate_tarabita(d: Dictionary, p: float) -> void:
	var cajon: Node3D = d["cajon"]
	var near := TARABITA_NEAR - 0.9
	var far := TARABITA_FAR + 0.9
	cajon.position.z = far
	if _set_id != &"rio_nus":
		return
	match _shot:
		1:
			var answer := not reduce_motion and _t >= 2.0
			(d["simon"] as Dictionary)["mode"] = &"listen" if answer else &"shout"
			(d["indio"] as Dictionary)["mode"] = &"shrug" if answer else &"listen"
		2:
			var k := 0.45 if reduce_motion else smoothstep(0.08, 0.92, p)
			cajon.position.z = lerpf(near, far, k)
			(d["simon"]["root"] as Node3D).position = Vector3(0, CAJON_FLOOR, cajon.position.z)


## aserradero:1: the partner saws on top, the sawdust pours on Simón, who bucks
## from side to side; at FALL.x the partner loses his footing and falls, and both
## end up lying on the ground, bruised (the black eye and the broken nose).
func _animate_saw_pit(d: Dictionary, p: float) -> void:
	var saw: Node3D = d["saw"]
	var tt := FALL.y + 1.0 if reduce_motion else _t
	var sawing := _shot == 1 and tt < FALL.x
	var stroke := sin(tt * 3.6) if sawing and not reduce_motion else 0.0
	saw.position.y = 0.28 * stroke
	saw.rotation_degrees.x = 8.0 * sin(tt * 1.3) if sawing and not reduce_motion else 0.0
	var dust: Array = d["dust"]
	for i in dust.size():
		var box: Node3D = dust[i]
		box.visible = sawing
		if not sawing:
			continue
		var k := fposmod(tt * 1.4 + float(i) / dust.size(), 1.0)
		var drop := (SCAFFOLD_TOP - 0.1) * k
		box.position = Vector3(0.5 + 0.12 * sin(i * 2.3) * k, SCAFFOLD_TOP - 0.15 - drop, 0.15 + 0.45 * k + 0.06 * cos(i * 1.7))
	var pile: Node3D = d["dust_pile"]
	pile.scale = Vector3.ONE * (lerpf(0.4, 1.0, clampf(tt / FALL.x, 0.0, 1.0)) if _shot == 1 else 1.0)
	if _shot == 2 and (d["simon"] as Dictionary).get("rig", false):
		(d["coins"] as Node3D).position = _palm(d["simon"], "R") + Vector3(0, 0.055, 0.03)
	if _shot != 1:
		return
	var simon: Dictionary = d["simon"]
	var sawyer: Dictionary = d["sawyer"]
	var sroot: Node3D = simon["root"]
	var proot: Node3D = sawyer["root"]
	var fall := smoothstep(FALL.x, FALL.y, tt)
	var lying := tt >= FALL.y
	# The partner: from the plank on top, over the log, down onto the ground.
	var top := Vector3(0.5, SCAFFOLD_TOP, -0.45)
	var land := Vector3(0.95, 0.14, 1.15)
	var at := top.lerp(land, fall)
	at.y = lerpf(top.y, land.y, fall * fall) + 0.5 * sin(fall * PI) * (1.0 - fall)
	proot.position = at
	proot.rotation_degrees = Vector3(90.0 * fall * fall, FALL_YAW * fall * fall, 0)
	sawyer["mode"] = &"lie_face_down" if lying else &"pit_top"
	# Simón: bucking under the stream, knocked flat when the partner lands.
	var hit := smoothstep(FALL.y - 0.25, FALL.y, tt)
	sroot.position = Vector3(0.5 + (0.0 if reduce_motion or hit > 0.0 else 0.18 * sin(tt * 5.0)), 0.14 * hit, 0.62 + 0.3 * hit)
	sroot.rotation_degrees = Vector3(-90.0 * hit, lerpf(180.0, 110.0, hit), 0)
	simon["mode"] = &"lie" if hit > 0.5 else &"flail"
	(d["eye"] as Node3D).visible = lying
	(d["nose"] as Node3D).visible = lying
	_drop_hats(d, lying)


## Gestures of the tale on R3's skeleton; the intro's and the ending's are inherited.
func _animate_extra_rig(a: Dictionary, t: float) -> void:
	var still := 0.0 if reduce_motion else 1.0
	match a["mode"]:
		&"listen":
			for side: String in ["L", "R"]:
				_limb(a, side, 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 6.0 + 5.0 * maxf(sin(t * 2.2), 0.0) * still)
		&"nod":
			_limb(a, "R", 30.0 + 6.0 * sin(t * 1.4) * still, -6.0, 50.0, 14.0)
			_limb(a, "L", 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 4.0 + 8.0 * maxf(sin(t * 3.0), 0.0) * still)
		&"point":
			var k := smoothstep(0.2, 0.9, _t)
			_limb(a, "L", lerpf(6.0, 75.0, k), lerpf(-4.0, 40.0, k), lerpf(8.0, 4.0, k), 0.0)
			_limb(a, "R", 6.0, -4.0, 8.0, 4.0)
			_look(a, lerpf(0.0, 30.0, k), 0.0)
		&"point_up":
			var k := smoothstep(0.2, 0.9, _t)
			_limb(a, "R", lerpf(6.0, 145.0, k), -10.0, 6.0, 0.0)
			_look(a, 0.0, lerpf(0.0, -30.0, k))
		&"seated_talk":
			_limb(a, "R", 14.0 + 8.0 * sin(t * 1.6) * still, -6.0, 36.0 + 14.0 * sin(t * 2.3) * still, 18.0)
			_limb(a, "L", 6.0, -3.0, 10.0, 8.0)
			_look(a, 8.0 * sin(t * 0.7) * still, 3.0 * sin(t * 3.1) * still)
		&"seated_listen":
			_hands_on_lap(a)
			_look(a, 0.0, 6.0 + 4.0 * maxf(sin(t * 1.8), 0.0) * still)
		&"smoke_up":
			# «soltó una bocanada de humo, clavó en el techo la mirada»
			var puff := smoothstep(0.0, 0.6, fposmod(_t, 5.0)) * (1.0 - smoothstep(1.4, 2.0, fposmod(_t, 5.0)))
			_limb(a, "R", lerpf(4.0, 40.0, puff), -6.0, lerpf(0.0, 120.0, puff), 40.0)
			_limb(a, "L", 4.0, -3.0, 0.0, 6.0)
			_look(a, 0.0, lerpf(6.0, -30.0, smoothstep(0.8, 2.2, _t)))
		&"sentry":
			_limb(a, "R", 10.0, -6.0, 30.0, 6.0)
			_look(a, 25.0 * sin(t * 0.4) * still, 0.0)
		&"walk_rifle", &"walk_tired", &"walk_tiple":
			match a["mode"]:
				&"walk_rifle":
					# The right hand on the strap of the rifle.
					_grip(a, "R", _carried(a, "chest", Vector3(-0.07, 1.24, 0.19)), 1.0, ELBOW_DOWN)
					_look(a, -12.0, 4.0)
				&"walk_tired":
					_look(a, 0.0, 18.0)
					_turn(a, "spine", Vector3.RIGHT, 8.0)
				&"walk_tiple":
					_limb(a, "L", 30.0, -6.0, 85.0, 40.0)
					_look(a, -15.0, -4.0)
		&"shout":
			_look(a, 0.0, -8.0 + 3.0 * sin(t * 4.0) * still)
			# Both hands cupped around the mouth.
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				_grip(a, side, _carried(a, "head", MOUTH + Vector3(0.115 * s, -0.055, 0.0)), 1.0, ELBOW_DOWN)
		&"look_back":
			_limb(a, "R", 8.0, -6.0, 12.0, 6.0)
			_look(a, 45.0, 4.0)
		&"wave":
			var s := 1.0
			_turn(a, "upper_arm.R", Vector3.BACK, -130.0 * s)
			_turn(a, "forearm.R", Vector3.BACK, -(25.0 + 25.0 * sin(t * 6.0) * still) * s)
			_look(a, 0.0, -6.0)
		&"pull_rope":
			# Hand over hand along the rope, leaning back.
			_turn(a, "spine", Vector3.RIGHT, -6.0)
			var h := sin(t * 3.0) * still
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				_grip(a, side, global_transform * Vector3(ROPE.x, ROPE.y, KEEPER_PULLS.z + 0.36 + 0.09 * h * s), 1.0, Vector3(0.8, -0.6, 0.0))
			_look(a, 0.0, -4.0)
		&"eat":
			# From the plate on his lap to the mouth; the left hand holds the plate.
			var bite := smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(t * 3.2)) * still
			_turn(a, "spine", Vector3.RIGHT, 8.0)
			_look(a, 0.0, 16.0 - 10.0 * bite)
			var plate: Node3D = _now().get("plate")
			if plate != null:
				var flat := (a["root"] as Node3D).global_basis
				_grip(a, "L", plate.global_position + flat * Vector3(0.12, 0.0, 0.0))
				_grip(a, "R", (plate.global_position + flat * Vector3(-0.03, 0.07, 0.0)).lerp(_carried(a, "head", MOUTH + Vector3(-0.03, -0.02, 0.0)), bite), 1.0, ELBOW_DOWN)
		&"tiple":
			# The left hand holds the neck, the right one strums over the mouth of the box.
			_grip(a, "L", _carried(a, "chest", TIPLE_NECK), 1.0, ELBOW_DOWN)
			_grip(a, "R", _carried(a, "chest", TIPLE_STRINGS + Vector3(0, 0.035 * sin(t * 10.0) * still, 0)))
			_look(a, 10.0 * sin(t * 0.8) * still, -8.0)
		&"clap":
			var c := absf(sin(t * 5.0)) * still
			for side: String in ["L", "R"]:
				_limb(a, side, 16.0, -4.0 + 10.0 * c, 40.0, 40.0)
			_look(a, 0.0, -4.0)
		&"chop_one":
			# Raised over the shoulder, then down on the bark, where the blade stays a moment.
			var beat := 0.75 if reduce_motion else fposmod(_t, 1.2) / 1.2
			var down := clampf((beat - 0.5) / 0.14, 0.0, 1.0) * (1.0 - smoothstep(0.84, 1.0, beat))
			_turn(a, "spine", Vector3.RIGHT, 4.0 + 6.0 * down)
			_aim(a, "upper_arm.R", "forearm.R", Vector3(-0.2, -0.1, 0.95).normalized().slerp(Vector3(-0.1, -0.75, 0.66).normalized(), down))
			_aim(a, "forearm.R", "hand.R", Vector3(0.0, 0.95, 0.1).normalized().slerp(Vector3(0.05, -0.32, 0.95).normalized(), down))
			_limb(a, "L", 14.0, 8.0, 26.0, 6.0)
			_look(a, 0.0, 2.0 + 4.0 * down)
		&"look_up":
			for side: String in ["L", "R"]:
				_limb(a, side, 20.0, -6.0, 30.0, 20.0)
			_look(a, 0.0, -25.0)
		&"wash":
			# On his knees on the rock, rubbing the cloth on the stone.
			var rub := sin(t * 5.0) * still
			_turn(a, "spine", Vector3.RIGHT, 16.0 + 2.0 * rub)
			_turn(a, "chest", Vector3.RIGHT, 20.0)
			for side: String in ["L", "R"]:
				_aim(a, "shin." + side, "foot." + side, Vector3(0, 0.1, -1.0))
				_turn(a, "foot." + side, Vector3.RIGHT, 60.0)
				var s := 1.0 if side == "L" else -1.0
				var stone: Node3D = _now().get("wash_stone")
				if stone != null:
					_reach(a, side, stone.global_transform * Vector3(0.07 * s, WASH_STONE.x + 0.07, -0.07 + 0.06 * rub), 1.0)
			_look(a, 0.0, 4.0)
		&"scratch":
			# «fingí que me rascaba una pierna»: the right shoulder drops so the hand gets there.
			# The bend is shared with the chest: all of it at the waist, the trousers showed
			# through the shirt.
			_turn(a, "spine", Vector3.RIGHT, 12.0)
			_turn(a, "spine", Vector3.BACK, 8.0)
			_turn(a, "chest", Vector3.RIGHT, 16.0)
			_grip(a, "R", _carried(a, "thigh.R", Vector3(-0.11, 0.7 + 0.03 * sin(t * 14.0) * still, 0.1)))
			_limb(a, "L", 4.0, 8.0, 16.0, 6.0)
			_look(a, 25.0, -12.0)
		&"pit_top":
			var s := sin(t * 3.6) * still
			_turn(a, "spine", Vector3.RIGHT, 18.0)
			for side: String in ["L", "R"]:
				_limb(a, side, 55.0 + 15.0 * s, -4.0, 25.0 - 15.0 * s, 25.0)
			_look(a, 0.0, 30.0)
		&"pit_bottom":
			var s := sin(t * 3.6) * still
			for side: String in ["L", "R"]:
				_limb(a, side, 150.0 + 12.0 * s, -6.0, 25.0, 10.0)
			_look(a, 0.0, -22.0)
		&"flail":
			for side: String in ["L", "R"]:
				_limb(a, side, 110.0 + 20.0 * sin(t * 9.0 + (0.0 if side == "L" else 1.5)) * still, 25.0, 115.0, 55.0)
			_turn(a, "chest", Vector3.UP, 25.0 * sin(t * 5.0) * still)
			_look(a, 20.0 * sin(t * 6.0) * still, 12.0)
		&"lie":
			# On his back: one arm on the ground, the other hand on his belly.
			_aim(a, "upper_arm.L", "forearm.L", Vector3(0.75, -0.62, -0.18))
			_aim(a, "forearm.L", "hand.L", Vector3(0.5, -0.86, -0.04))
			_grip(a, "R", _carried(a, "spine", Vector3(0.0, 1.03, 0.15)))
			_look(a, 10.0 * sin(t * 0.8) * still, 0.0)
		&"lie_face_down":
			# The arms flat on the ground (in front of him, he lies on his face), the head aside.
			_aim(a, "upper_arm.L", "forearm.L", Vector3(0.95, 0.1, 0.22))
			_aim(a, "forearm.L", "hand.L", Vector3(0.1, 0.99, 0.06))
			_aim(a, "upper_arm.R", "forearm.R", Vector3(-0.55, -0.82, 0.2))
			_aim(a, "forearm.R", "hand.R", Vector3(-0.1, -0.99, 0.08))
			_look(a, -65.0, 0.0, 4.0 * sin(t * 0.8) * still)
		&"offer":
			_grip(a, "R", _deal_point(Vector3(-0.07, 1.1, -0.02)))
			_limb(a, "L", 6.0, 4.0, 14.0, 6.0)
			_look(a, 0.0, 6.0)
		&"take":
			# The partner's hand comes for the two reales.
			var k := 1.0 if reduce_motion else smoothstep(0.5, 1.3, _t)
			_limb(a, "R", 8.0, 4.0, 20.0, 8.0)
			_grip(a, "R", _deal_point(Vector3(0.07, 1.06, -0.03)), k)
			_limb(a, "L", 6.0, 4.0, 14.0, 6.0)
			_look(a, 0.0, 6.0 + 8.0 * maxf(sin(t * 3.0), 0.0) * still)
		&"shrug":
			# «no había aserradores»: a slow shrug with the palms up.
			var k := 1.0 if reduce_motion else smoothstep(0.15, 0.6, sin(t * 1.4) * 0.5 + 0.5)
			for side: String in ["L", "R"]:
				_limb(a, side, 8.0 + 12.0 * k, 4.0 + 10.0 * k, 20.0 + 55.0 * k, 25.0 * k)
			_look(a, 0.0, -4.0 * k, 10.0 * k)
		&"boast":
			# «Soy aserrador graduado»: a hand on his chest, chin up, the other hand out.
			_grip(a, "R", _carried(a, "chest", Vector3(0.02, 1.2, 0.185)))
			_limb(a, "L", 12.0 + 6.0 * sin(t * 1.8) * still, 6.0, 36.0, 10.0)
			_look(a, 0.0, -10.0 + 3.0 * sin(t * 2.0) * still)
		&"shake":
			# The deal: the right hands meet and shake.
			_limb(a, "R", 42.0 + 6.0 * sin(t * 7.0) * still, -6.0, 26.0, 12.0)
			_limb(a, "L", 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 2.0)
		&"updown":
			# «¿Es usted de abajo o de arriba?»: up to the scaffold, down to the pit.
			var k := 0.0 if reduce_motion else smoothstep(-0.3, 0.3, sin(t * 2.2))
			_limb(a, "R", lerpf(150.0, 20.0, k), -10.0, 8.0, 0.0)
			_limb(a, "L", 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, lerpf(-28.0, 18.0, k))
		&"sad":
			for side: String in ["L", "R"]:
				_limb(a, side, 4.0, -3.0, 6.0, 4.0)
			_turn(a, "spine", Vector3.RIGHT, 8.0)
			_look(a, 0.0, 22.0)
		&"sad_seated":
			# Forearms on the thighs, hands together between the knees, head down.
			_turn(a, "spine", Vector3.RIGHT, 30.0)
			var skeleton: Skeleton3D = a["skeleton"]
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				_reach(a, side, skeleton.global_transform * Vector3(0.05 * s, 0.64 + 0.02 * s, 0.03), 1.0, Vector3(0.9, -0.2, -0.1))
			_look(a, 0.0, 14.0 + 2.0 * sin(t * 0.6) * still)
		&"ride":
			# Holding on to the two ropes the box of the tarabita hangs from.
			for side: String in ["L", "R"]:
				_grip(a, side, (a["skeleton"] as Skeleton3D).global_transform * Vector3(0.4 if side == "L" else -0.4, 1.02, 0.0), 1.0, Vector3(0.3, -0.6, -0.7))
			_look(a, -15.0, 6.0)
		&"walk":
			pass
		_:
			super._animate_extra_rig(a, t)


## A point of the deal (aserradero:2), from the ground between the two men.
func _deal_point(at: Vector3) -> Vector3:
	return global_transform * (Vector3(0, 0, SAW_PIT_FRONT_Z + 0.4) + at)
