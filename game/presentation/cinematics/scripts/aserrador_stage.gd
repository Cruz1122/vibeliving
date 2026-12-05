extends "res://game/presentation/cinematics/scripts/intro_stage.gd"
## Low-poly 3D sets of the tale cinematic, S04 «Que pase el aserrador» (#184),
## faithful to Jesús del Corral's text: Simón Pérez tells the narrator, on the
## porch of the hacienda by the Cauca, how he became a sawyer. It reuses the
## ending/intro stage (camera, people on R3's Rig_Humano, helpers) through the same
## hooks. No particles: the sawdust and the smoke are a few animated low-poly boxes.
## No words are painted in the sets: the tale is told by the subtitles only.
##
## Sets, in the order of the tale:
##   cauca_hacienda  the narrator founding the hacienda by the Cauca, Simón his steward
##   hacienda_porch  Saturday night on the porch: the twenty planks, Simón's story (and its end)
##   war_camp        the war of 85: two sentries desert by night (Simón and the Indian from Boyacá)
##   montana         four days through the forest, among chonta palms
##   rio_nus         the Nus river: the cable ferry (tarabita), its keeper, «¡Que pase el aserrador!»
##   mina_conde      the deal of the twelve reales with the Count
##   cocina          the workers' kitchen and its dog
##   conde_noche     the Count's porch at night: the tiple, the songs, his wife and two boys
##   monte_comino    marking comino trees; Simón spends the day by the river
##   tumba           felling the trees with five workers
##   aserradero      the 3.20 m scaffold: above or below, the sawdust, the fall, the deal
##   sopetran        the house in Sopetrán and the fifteen oxen branded with a saw

const TALE_SETS: Array[StringName] = [
	&"cauca_hacienda", &"hacienda_porch", &"war_camp", &"montana", &"rio_nus", &"mina_conde",
	&"cocina", &"conde_noche", &"monte_comino", &"tumba", &"aserradero", &"sopetran",
]
## Model ids the tale uses. The people of the tale have no R3 models of their own:
## the playground maps them to R3's characters and the scene adds hats, a ruana and
## props (their colors stay the models').
const TALE_MODEL_IDS: PackedStringArray = [
	"tale_newcomer",  # Simón Pérez, the steward who became a sawyer (straw hat)
	"tale_owner",     # the narrator, who is founding the hacienda (felt hat)
	"tale_indio",     # the Indian from Boyacá who deserts with Simón (ruana)
	"tale_ferryman",  # the keeper of the tarabita on the Nus
	"tale_count",     # the Count of Nadal
	"tale_lady",      # the Count's wife
	"tale_child",     # the Count's two small sons
	"tale_sawyer",    # the real sawyer of the mine
	"tale_peon",      # the five workers who fell the trees
]
const STRAW := Color(0.86, 0.72, 0.42)
const FELT := Color(0.28, 0.2, 0.15)
const WOOD := Color(0.62, 0.42, 0.25)
const WOOD_DARK := Color(0.42, 0.27, 0.16)
const PLANK := Color(0.85, 0.66, 0.42)
const SAWDUST := Color(0.93, 0.8, 0.58)
const DIRT := Color(0.66, 0.52, 0.36)
const GRASS := Color(0.42, 0.6, 0.3)
const JUNGLE := Color(0.24, 0.45, 0.22)
const WATER := Color(0.36, 0.5, 0.5)
const ROCK := Color(0.52, 0.5, 0.47)
const WHITEWASH := Color(0.93, 0.9, 0.82)
const TILE := Color(0.66, 0.3, 0.2)
const IRON := Color(0.16, 0.15, 0.15)
const BLADE := Color(0.78, 0.8, 0.84)
const NIGHT_SKY := Color(0.04, 0.05, 0.12)
## Height of the saw pit scaffold: «tres con veinte».
const SCAFFOLD_TOP := 3.2
## Top of the porch floors (people stand on them, not inside them).
const PORCH_TOP := 0.4
const CAJON_FLOOR := 0.62
const CHILD_SCALE := 0.62
## Fallback looks of the people of the tale (plain work clothes of the time).
const TALE_LOOKS := {
	"tale_newcomer": {"skin": Color(0.62, 0.45, 0.33), "hair": Color(0.2, 0.14, 0.1), "shirt": Color(0.88, 0.85, 0.76),
		"pants": Color(0.42, 0.36, 0.28), "hair_style": 0},
	"tale_owner": {"skin": Color(0.74, 0.56, 0.42), "hair": Color(0.3, 0.22, 0.16), "shirt": Color(0.55, 0.3, 0.26),
		"pants": Color(0.3, 0.3, 0.34), "hair_style": 0},
	"tale_indio": {"skin": Color(0.5, 0.34, 0.24), "hair": Color(0.06, 0.05, 0.05), "shirt": Color(0.6, 0.58, 0.5),
		"pants": Color(0.35, 0.32, 0.26), "hair_style": 0},
	"tale_ferryman": {"skin": Color(0.48, 0.33, 0.24), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.4, 0.5, 0.36),
		"pants": Color(0.3, 0.28, 0.26), "hair_style": 0},
	"tale_count": {"skin": Color(0.86, 0.7, 0.58), "hair": Color(0.45, 0.42, 0.4), "shirt": Color(0.2, 0.2, 0.24),
		"pants": Color(0.22, 0.22, 0.26), "hair_style": 0, "collar": true},
	"tale_lady": {"skin": Color(0.88, 0.72, 0.6), "hair": Color(0.3, 0.18, 0.1), "shirt": Color(0.56, 0.59, 0.76),
		"pants": Color(0.4, 0.3, 0.42), "hair_style": 1},
	"tale_child": {"skin": Color(0.84, 0.68, 0.56), "hair": Color(0.35, 0.22, 0.12), "shirt": Color(0.9, 0.9, 0.92),
		"pants": Color(0.25, 0.3, 0.45), "hair_style": 0, "scale": CHILD_SCALE},
	"tale_sawyer": {"skin": Color(0.55, 0.38, 0.26), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.36, 0.42, 0.58),
		"pants": Color(0.32, 0.28, 0.24), "hair_style": 0},
	"tale_peon": {"skin": Color(0.5, 0.35, 0.25), "hair": Color(0.1, 0.07, 0.05), "shirt": Color(0.78, 0.74, 0.64),
		"pants": Color(0.36, 0.32, 0.26), "hair_style": 0},
}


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
		&"cauca_hacienda":
			_build_cauca_hacienda()
		&"hacienda_porch":
			_build_hacienda_porch()
		&"war_camp":
			_build_war_camp()
		&"montana":
			_build_montana()
		&"rio_nus":
			_build_rio_nus()
		&"mina_conde":
			_build_conde_house(false)
		&"cocina":
			_build_cocina()
		&"conde_noche":
			_build_conde_house(true)
		&"monte_comino":
			_build_monte_comino()
		&"tumba":
			_build_tumba()
		&"aserradero":
			_build_aserradero()
		&"sopetran":
			_build_sopetran()


# --- People and props ---------------------------------------------------------------

## A person of the tale with their look, hat or ruana; seated ones get a stool.
func _cast(id: String, pos: Vector3, rot_y: float, mode: StringName, seated: bool = false) -> Dictionary:
	var a := _person(id, pos, rot_y, mode, seated, TALE_LOOKS.get(id, {}))
	var small := id == "tale_child"
	if small and a.get("rig", false):
		(a["root"] as Node3D).scale = Vector3.ONE * CHILD_SCALE
	if seated:
		var k := CHILD_SCALE if small else 1.0
		var at: Vector3 = (a["root"] as Node3D).position
		if a.get("rig", false):
			var seat: Vector3 = a["seat"]
			at = at + (seat - at) * k
		_stool(Vector3(at.x, pos.y, at.z), k)
	match id:
		"tale_newcomer", "tale_ferryman", "tale_peon", "tale_sawyer":
			_hat(a, STRAW, Color(0.15, 0.12, 0.1))
		"tale_owner":
			_hat(a, FELT, Color(0.1, 0.08, 0.06))
		"tale_indio":
			_hat(a, FELT.darkened(0.2), FELT)
			_ruana(a)
	return a


## A wooden stool whose seat is under a seated person (scaled for the children).
func _stool(at: Vector3, k: float = 1.0) -> void:
	_box(Vector3(0.4, 0.06, 0.4) * k, at + Vector3(0, 0.44 * k, 0), WOOD_DARK)
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.15, 0.15]:
			_box(Vector3(0.04, 0.42, 0.04) * k, at + Vector3(x, 0.21, z) * k, WOOD_DARK.darkened(0.2))


## [node, base]: a node that follows bone `bone` of the actor (rig or primitives)
## and the point of that bone in the node's space.
func _mount(a: Dictionary, bone: String) -> Array:
	if a.get("rig", false):
		var skeleton: Skeleton3D = a["skeleton"]
		return [_bone_mount(a, bone), skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin]
	match bone:
		"head":
			return [a["head"], Vector3(0, 0.0, 0)]
		"chest":
			return [a["chest"], Vector3(0, 0.45, 0)]
		"hand.L":
			return [a["hand_l"], Vector3(0, 0.05, 0)]
	return [a["hand_r"], Vector3(0, 0.05, 0)]


## Offset from the head bone to the crown, per kind of actor.
func _crown(a: Dictionary) -> float:
	return 0.31 if a.get("rig", false) else 0.3


func _hat(a: Dictionary, color: Color, band: Color) -> void:
	var m := _mount(a, "head")
	var at: Node3D = m[0]
	var base: Vector3 = m[1] + Vector3(0, _crown(a) - 0.06, 0)
	_cyl(0.25, 0.25, 0.02, base, color, 14, Vector3.ZERO, at)
	_cyl(0.11, 0.13, 0.12, base + Vector3(0, 0.065, 0), color, 12, Vector3.ZERO, at)
	_cyl(0.135, 0.135, 0.028, base + Vector3(0, 0.025, 0), band, 12, Vector3.ZERO, at)


## The Boyacá ruana: a woollen square over the shoulders, with stripes.
func _ruana(a: Dictionary) -> void:
	var m := _mount(a, "chest")
	var at: Node3D = m[0]
	var base: Vector3 = m[1]
	var wool := Color(0.36, 0.3, 0.26)
	_box(Vector3(0.56, 0.42, 0.28), base + Vector3(0, 0.04, 0.0), wool, Vector3.ZERO, at)
	for y: float in [-0.12, 0.1]:
		_box(Vector3(0.57, 0.035, 0.29), base + Vector3(0, y, 0.0), Color(0.62, 0.52, 0.34), Vector3.ZERO, at)


## A prop in the right hand, along the hanging arm (rest pose: pointing down).
func _in_hand(a: Dictionary, kind: StringName, side: String = "R") -> Node3D:
	var m := _mount(a, "hand." + side)
	var at: Node3D = m[0]
	var base: Vector3 = m[1] + Vector3(0, -0.06, 0.02)
	match kind:
		&"rifle":
			# Butt at the hand, barrel up: a sentry's rifle at his side.
			_box(Vector3(0.05, 0.36, 0.09), base + Vector3(0, 0.12, 0.02), WOOD_DARK, Vector3.ZERO, at)
			_box(Vector3(0.025, 0.75, 0.025), base + Vector3(0, 0.66, 0.02), IRON, Vector3.ZERO, at)
		&"machete":
			_box(Vector3(0.035, 0.12, 0.035), base, WOOD_DARK, Vector3.ZERO, at)
			_box(Vector3(0.008, 0.5, 0.06), base + Vector3(0, -0.3, 0.02), BLADE, Vector3.ZERO, at)
		&"axe":
			_box(Vector3(0.035, 0.8, 0.035), base + Vector3(0, -0.3, 0), WOOD, Vector3.ZERO, at)
			_box(Vector3(0.03, 0.12, 0.18), base + Vector3(0, -0.68, 0.06), IRON, Vector3.ZERO, at)
		&"cloth":
			_box(Vector3(0.22, 0.03, 0.28), base + Vector3(0, -0.04, 0.05), Color(0.8, 0.78, 0.7), Vector3.ZERO, at)
		&"cigar":
			_box(Vector3(0.02, 0.02, 0.1), base + Vector3(0, -0.02, 0.05), Color(0.45, 0.3, 0.18), Vector3.ZERO, at)
	return at


## A cigar in the mouth with its glowing tip; returns the tip node (for the smoke).
func _cigar(a: Dictionary) -> Node3D:
	var m := _mount(a, "head")
	var at: Node3D = m[0]
	var mouth: Vector3 = m[1] + Vector3(-0.03, 0.06 if a.get("rig", false) else 0.08, 0.13)
	_cyl(0.012, 0.012, 0.12, mouth + Vector3(0, -0.01, 0.05), Color(0.45, 0.3, 0.18), 6, Vector3(80, 0, 0), at)
	var tip := _glow_cyl(0.014, 0.02, mouth + Vector3(0, -0.02, 0.11), Color(1.0, 0.45, 0.15), 3.0, 6, Vector3(80, 0, 0), at)
	return tip


## A small mark on the face (the black eye, the broken nose), hidden until shown.
func _face_mark(a: Dictionary, offset: Vector3, color: Color, radius: float) -> Node3D:
	var m := _mount(a, "head")
	var mark := _ball(radius, (m[1] as Vector3) + offset, color, Vector3(1, 0.8, 0.5), m[0])
	mark.visible = false
	return mark


## The tiple (a small Colombian guitar) held across the chest.
func _tiple(a: Dictionary) -> void:
	var m := _mount(a, "chest")
	var at: Node3D = m[0]
	var base: Vector3 = m[1] + Vector3(0.02, -0.22, 0.2)
	var body := _cyl(0.15, 0.15, 0.08, base, Color(0.7, 0.45, 0.22), 10, Vector3(90, 0, 25), at)
	body.scale = Vector3(1.0, 1.0, 1.3)
	_cyl(0.045, 0.045, 0.085, base + Vector3(0, 0, 0.003), Color(0.18, 0.1, 0.05), 8, Vector3(90, 0, 0), at)
	_box(Vector3(0.05, 0.42, 0.03), base + Vector3(0.2, 0.2, 0.0), WOOD_DARK, Vector3(0, 0, -50), at)
	_box(Vector3(0.07, 0.1, 0.035), base + Vector3(0.38, 0.35, 0.0), WOOD_DARK, Vector3(0, 0, -50), at)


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
	for i in puffs.size():
		var puff: MeshInstance3D = puffs[i]
		var k := fposmod(_t * 0.45 * rate + float(i) / puffs.size(), 1.0)
		puff.visible = source.is_visible_in_tree()
		puff.position = origin + Vector3(0.08 * k + 0.03 * sin(k * 9.0 + i), 0.45 * k, 0.04 * k)
		puff.scale = Vector3.ONE * lerpf(0.5, 1.8, k)
		(puff.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - k)


# --- Pieces of the sets -----------------------------------------------------------

func _ground(color: Color, size: Vector2 = Vector2(90, 70), center: Vector3 = Vector3.ZERO) -> void:
	_box(Vector3(size.x, 0.2, size.y), center + Vector3(0, -0.1, 0), color)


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


func _rock(at: Vector3, size: Vector3) -> MeshInstance3D:
	return _ball(1.0, at, ROCK, size)


## A low house of the region: whitewashed walls, tile roof, a porch (corredor) in
## front with posts. `porch` is the porch floor's top (0 = no raised floor).
func _house(at: Vector3, width: float, depth: float, porch: float, night: bool, built: bool = true) -> void:
	var wall_h := 2.6
	_box(Vector3(width, 0.35, depth), at + Vector3(0, 0.175, 0), Color(0.62, 0.42, 0.3))
	if built:
		_box(Vector3(width, wall_h, depth), at + Vector3(0, wall_h * 0.5, 0), WHITEWASH)
	else:
		# Being founded: a frame of posts and half the walls.
		for x: float in [-width * 0.5, 0.0, width * 0.5]:
			for z: float in [-depth * 0.5, depth * 0.5]:
				_box(Vector3(0.14, wall_h, 0.14), at + Vector3(x, wall_h * 0.5, z), WOOD)
		_box(Vector3(width * 0.5, wall_h, 0.16), at + Vector3(-width * 0.25, wall_h * 0.5, -depth * 0.5), WHITEWASH)
		_box(Vector3(width, 0.12, 0.14), at + Vector3(0, wall_h, depth * 0.5), WOOD)
	var window := Color(1.0, 0.78, 0.45) if night else Color(0.18, 0.13, 0.1)
	if built:
		_box(Vector3(0.9, 2.0, 0.06), at + Vector3(0, 1.0 + 0.2, depth * 0.5 + 0.02), WOOD_DARK)
		for x: float in [-width * 0.3, width * 0.3]:
			if night:
				_glow(Vector3(0.7, 0.8, 0.04), at + Vector3(x, 1.5, depth * 0.5 + 0.03), window, 1.4)
			else:
				_box(Vector3(0.7, 0.8, 0.04), at + Vector3(x, 1.5, depth * 0.5 + 0.03), window)
			_box(Vector3(0.8, 0.06, 0.08), at + Vector3(x, 1.08, depth * 0.5 + 0.05), WOOD_DARK)
	# Roof over the house and its porch (a squashed triangular prism).
	var roof_depth := depth + 2.6
	var roof := _cyl(roof_depth * 0.6, roof_depth * 0.6, width + 0.8, at + Vector3(0, wall_h + 0.45, 1.2),
		TILE if built else Color(0.62, 0.5, 0.3), 3, Vector3(0, 0, 90))
	roof.rotation_degrees = Vector3(-90, 90, 0)
	roof.scale = Vector3(1.0, 1.0, 0.32)
	if not built:
		roof.scale = Vector3(1.0, 0.55, 0.32)
	# Porch floor and posts.
	if porch > 0.0:
		_box(Vector3(width, porch, 2.4), at + Vector3(0, porch * 0.5, depth * 0.5 + 1.2), Color(0.6, 0.38, 0.26))
		for i in 3:
			_box(Vector3(0.6, 0.12, 0.3), at + Vector3(0, porch * (i + 0.5) / 3.0 - 0.06, depth * 0.5 + 2.55 + (2 - i) * 0.3), Color(0.55, 0.36, 0.25))
	for x: float in [-width * 0.5 + 0.15, -width * 0.17, width * 0.17, width * 0.5 - 0.15]:
		_box(Vector3(0.14, wall_h + 0.2 - porch, 0.14), at + Vector3(x, porch + (wall_h + 0.2 - porch) * 0.5, depth * 0.5 + 2.3), WOOD)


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


# --- Sets ---------------------------------------------------------------------------

## «Entre Antioquia y Sopetrán, en las orillas del río Cauca»: the hacienda being
## founded, the river behind, the narrator and Simón, his steward.
func _build_cauca_hacienda() -> void:
	_d["env"] = _env_of(Color(0.62, 0.78, 0.92), Color(0.9, 0.86, 0.78), 0.75, Color(0.78, 0.84, 0.9), 0.006, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-6.5, 2.6, 8.5), Vector3(-4.5, 2.2, 7.5), Vector3(0.0, 1.2, -2.0), Vector3(0.4, 1.2, -2.0), 50.0),
		_shot_of(Vector3(1.9, 1.6, 3.4), Vector3(1.6, 1.55, 3.0), Vector3(0.45, 1.45, 0.4), Vector3(0.45, 1.45, 0.4), 42.0),
	]
	_ground(GRASS, Vector2(90, 44), Vector3(0, 0, 13.0))
	_ground(GRASS, Vector2(90, 30), Vector3(0, 0, -34.0))
	_box(Vector3(90, 0.2, 10), Vector3(0, -0.35, -14), WATER)  # the Cauca, below its banks
	_box(Vector3(90, 0.6, 0.8), Vector3(0, -0.3, -9.0), DIRT, Vector3(-30, 0, 0))
	_hills(GRASS.darkened(0.15), -32.0)
	_sky(false)
	_sun(Color(1.0, 0.92, 0.78), 0.9, Vector3(-40, -30, 0))
	_house(Vector3(0.5, 0, -3.0), 6.0, 3.0, 0.0, false, false)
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
	_d["owner"] = _cast("tale_owner", Vector3(-0.45, 0, 0.35), 50.0, &"point")
	_d["simon"] = _cast("tale_newcomer", Vector3(0.85, 0, 0.7), -60.0, &"listen")


## The porch of the hacienda on a Saturday night, with a lantern; Simón tells his story.
func _build_hacienda_porch() -> void:
	_d["env"] = _env_of(NIGHT_SKY, Color(0.35, 0.33, 0.55), 0.5, Color(0.1, 0.1, 0.22), 0.02)
	_d["shots"] = [
		_shot_of(Vector3(0.1, 1.6, 3.6), Vector3(0.0, 1.55, 3.3), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0), 46.0),
		_shot_of(Vector3(-1.4, 1.35, 2.2), Vector3(-1.25, 1.35, 2.0), Vector3(0.75, 1.15, 0.0), Vector3(0.75, 1.15, 0.0), 40.0),
		_shot_of(Vector3(-1.5, 1.2, 2.4), Vector3(-1.0, 1.15, 1.8), Vector3(0.75, 1.5, 0.0), Vector3(0.75, 1.65, 0.0), 44.0),
	]
	_ground(DIRT.darkened(0.3))
	_box(Vector3(7.0, PORCH_TOP, 3.4), Vector3(0, PORCH_TOP * 0.5, 0.0), Color(0.55, 0.35, 0.24))
	for i in 9:
		_box(Vector3(0.02, 0.012, 3.4), Vector3(-3.2 + i * 0.8, PORCH_TOP + 0.006, 0.0), Color(0.42, 0.27, 0.18))
	_box(Vector3(7.0, 2.8, 0.2), Vector3(0, PORCH_TOP + 1.4, -1.8), WHITEWASH.darkened(0.25))
	_box(Vector3(1.0, 2.0, 0.05), Vector3(-1.6, PORCH_TOP + 1.0, -1.68), WOOD_DARK)
	_box(Vector3(7.4, 0.12, 4.2), Vector3(0, PORCH_TOP + 2.9, 0.2), WOOD_DARK)
	for i in 6:
		_box(Vector3(0.1, 0.1, 4.2), Vector3(-3.0 + i * 1.2, PORCH_TOP + 2.8, 0.2), WOOD_DARK.darkened(0.2))
	for x: float in [-3.3, 3.3]:
		_box(Vector3(0.14, 2.8, 0.14), Vector3(x, PORCH_TOP + 1.4, 1.6), WOOD)
	_sky(true)
	_lantern(Vector3(0.0, PORCH_TOP + 2.2, -1.62), 1.8)
	_light(Vector3(0, PORCH_TOP + 1.6, 1.8), Color(0.55, 0.6, 1.0), 0.5, 5.0)
	_d["owner"] = _cast("tale_owner", Vector3(-0.8, PORCH_TOP, 0.0), 75.0, &"seated_talk", true)
	_d["simon"] = _cast("tale_newcomer", Vector3(0.8, PORCH_TOP, 0.0), -75.0, &"seated_listen", true)
	_d["tip"] = _cigar(_d["simon"])
	_d["smoke"] = _smoke(6)


## The war of 85, the plains of Ayapel at night: a camp, a fire, two sentries.
func _build_war_camp() -> void:
	_d["env"] = _env_of(NIGHT_SKY, Color(0.3, 0.3, 0.5), 0.45, Color(0.08, 0.08, 0.18), 0.025)
	_d["shots"] = [
		_shot_of(Vector3(2.5, 1.7, 5.2), Vector3(2.0, 1.6, 4.6), Vector3(-0.2, 1.2, 0.0), Vector3(-0.4, 1.2, 0.0), 46.0),
		_shot_of(Vector3(3.0, 1.9, 5.6), Vector3(2.0, 1.8, 5.2), Vector3(-1.0, 1.0, -0.5), Vector3(-4.0, 0.9, -1.5), 50.0),
	]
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
	var simon := _cast("tale_newcomer", Vector3(-0.1, 0, 0.3), 0.0, &"sentry")
	var indio := _cast("tale_indio", Vector3(0.9, 0, -0.1), 0.0, &"sentry")
	_in_hand(simon, &"rifle")
	_in_hand(indio, &"rifle")
	_d["simon"] = simon
	_d["indio"] = indio


## Four days through the forest among chonta palms, gurríes and monkeys.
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


## The mouth of the creek on the Nus: the cable ferry (tarabita) with its box
## (cajón), the keeper sitting among the rocks on the far bank.
func _build_rio_nus() -> void:
	_d["env"] = _env_of(Color(0.7, 0.82, 0.88), Color(0.85, 0.85, 0.8), 0.7, Color(0.75, 0.82, 0.85), 0.012, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-2.6, 1.8, 6.8), Vector3(-2.4, 1.8, 6.5), Vector3(0.0, 1.0, -5.0), Vector3(0.0, 1.0, -5.0), 50.0),
		_shot_of(Vector3(-1.0, 1.6, -3.4), Vector3(-1.1, 1.6, -3.6), Vector3(-2.6, 1.2, -7.4), Vector3(-2.6, 1.2, -7.4), 42.0),
		_shot_of(Vector3(-1.4, 1.6, 6.6), Vector3(-1.3, 1.6, 6.3), Vector3(0.0, 1.35, 3.6), Vector3(0.0, 1.35, 3.6), 40.0),
		_shot_of(Vector3(2.4, 1.6, 6.4), Vector3(2.3, 1.6, 6.1), Vector3(0.9, 1.35, 3.6), Vector3(0.9, 1.35, 3.6), 40.0),
		_shot_of(Vector3(5.5, 3.0, 2.0), Vector3(5.2, 2.9, 1.6), Vector3(0.0, 1.2, -2.0), Vector3(0.0, 1.2, 0.5), 52.0),
		_shot_of(Vector3(7.0, 2.3, 0.0), Vector3(7.2, 2.4, -1.0), Vector3(0.3, 1.2, 1.2), Vector3(0.0, 1.2, -1.5), 60.0),
	]
	# Near bank (z > 2.2), the river, the far bank (z < -6.2).
	_ground(Color(0.45, 0.5, 0.3), Vector2(90, 30), Vector3(0, 0, 17.2))
	_ground(Color(0.45, 0.5, 0.3), Vector2(90, 30), Vector3(0, 0, -21.2))
	_box(Vector3(90, 0.2, 8.4), Vector3(0, -0.5, -2.0), WATER)
	var flow: Array[Node3D] = []
	for i in 10:
		flow.append(_box(Vector3(1.6, 0.02, 0.1), Vector3(-12.0 + i * 2.7, -0.39, -5.0 + (i % 5) * 1.5), WATER.lightened(0.25)))
	_d["flow"] = flow
	_sky(false)
	_sun(Color(1.0, 0.95, 0.85), 0.9, Vector3(-45, 30, 0))
	_hills(JUNGLE.darkened(0.1), -26.0)
	for x: float in [-9.0, -6.0, 6.5, 9.5]:
		_jungle_tree(Vector3(x, 0, -9.0), 5.0, 0.25, JUNGLE)
		_jungle_tree(Vector3(x + 1.0, 0, 7.5), 4.5, 0.25, JUNGLE)
	# Rocks (peñas) on the far bank.
	for spec: Array in [[Vector3(-1.8, 0.3, -7.3), Vector3(0.9, 0.6, 0.8)], [Vector3(-0.2, 0.25, -8.2), Vector3(0.7, 0.5, 0.7)],
			[Vector3(-3.0, 0.4, -8.0), Vector3(1.2, 0.8, 1.0)], [Vector3(2.2, 0.3, -7.6), Vector3(1.0, 0.6, 0.8)]]:
		_rock(spec[0], spec[1])
	# The tarabita: two frames of posts, one cable, a pulley and the cajón.
	var high := 3.5
	for z: float in [3.2, -7.0]:
		for x: float in [-0.7, 0.7]:
			_box(Vector3(0.16, high + 0.3, 0.16), Vector3(x, (high + 0.3) * 0.5, z), WOOD_DARK)
		_box(Vector3(1.6, 0.16, 0.18), Vector3(0, high, z), WOOD_DARK)
		_box(Vector3(1.4, 0.08, 1.2), Vector3(0, CAJON_FLOOR - 0.04, z + (0.9 if z > 0 else -0.9)), WOOD)
	var length := 10.2
	_cyl(0.015, 0.015, length, Vector3(0, high - 0.05, -1.9), Color(0.2, 0.2, 0.22), 6, Vector3(90, 0, 0))
	_cyl(0.02, 0.02, length + 1.0, Vector3(0.35, 1.2, -1.9), Color(0.55, 0.45, 0.3), 5, Vector3(90, 0, 0))  # the pull rope
	var cajon := _node(_into, Vector3(0, CAJON_FLOOR, -7.0))
	_box(Vector3(1.0, 0.05, 0.9), Vector3(0, -0.025, 0), WOOD, Vector3.ZERO, cajon)
	for x: float in [-0.5, 0.5]:
		_box(Vector3(0.04, 0.55, 0.9), Vector3(x, 0.27, 0), WOOD, Vector3.ZERO, cajon)
	for z: float in [-0.45, 0.45]:
		_box(Vector3(1.0, 0.55, 0.04), Vector3(0, 0.27, z), WOOD, Vector3.ZERO, cajon)
	for x: float in [-0.48, 0.48]:
		_cyl(0.01, 0.01, high - CAJON_FLOOR - 0.6, Vector3(x * 0.5, (high - CAJON_FLOOR) * 0.5 + 0.2, 0), Color(0.55, 0.45, 0.3), 4, Vector3(0, 0, -15 * sign(x)), cajon)
	_cyl(0.08, 0.08, 0.06, Vector3(0, high - CAJON_FLOOR - 0.05, 0), IRON, 10, Vector3(0, 0, 90), cajon)
	_d["cajon"] = cajon
	var simon := _cast("tale_newcomer", Vector3(-0.2, 0, 4.0), 180.0, &"shout")
	var indio := _cast("tale_indio", Vector3(0.9, 0, 4.15), 190.0, &"listen")
	_d["simon"] = simon
	_d["indio"] = indio
	_d["keeper"] = _cast("tale_ferryman", Vector3(-2.6, 0, -7.0), 20.0, &"talk")


## The Count's house at the mine: by day, the deal of the twelve reales; by night
## the porch with the tiple, his wife and the two boys.
func _build_conde_house(night: bool) -> void:
	_sky(night)
	_ground(DIRT if not night else DIRT.darkened(0.45))
	_hills(JUNGLE.darkened(0.2 if not night else 0.6), -30.0)
	_house(Vector3(0, 0, -2.6), 7.0, 3.2, PORCH_TOP, night)
	# Workers' quarters (cuarteles de peones) and the mine's timber further away.
	for i in 3:
		var at := Vector3(-11.0 + i * 4.2, 0, -9.0)
		_box(Vector3(3.6, 2.0, 2.2), at + Vector3(0, 1.0, 0), Color(0.6, 0.45, 0.3).darkened(0.3 if night else 0.0))
		var roof := _cyl(1.6, 1.6, 3.9, at + Vector3(0, 2.4, 0), Color(0.62, 0.55, 0.32).darkened(0.3 if night else 0.0), 3, Vector3(0, 0, 90))
		roof.rotation_degrees = Vector3(-90, 90, 0)
		roof.scale = Vector3(1.0, 1.0, 0.45)
	for x: float in [7.5, 10.5]:
		_jungle_tree(Vector3(x, 0, -6.0), 5.0, 0.25, JUNGLE.darkened(0.3 if night else 0.0))
	if not night:
		_d["env"] = _env_of(Color(0.66, 0.8, 0.9), Color(0.9, 0.86, 0.78), 0.75, Color(0.8, 0.85, 0.9), 0.006, 0.6)
		_d["shots"] = [
			_shot_of(Vector3(-0.5, 2.05, 3.5), Vector3(-0.35, 2.02, 3.2), Vector3(0.0, 1.75, 0.2), Vector3(0.0, 1.75, 0.2), 44.0),
			_shot_of(Vector3(0.7, 2.05, 3.3), Vector3(0.55, 2.02, 3.0), Vector3(-0.3, 1.75, 0.2), Vector3(-0.5, 1.75, 0.2), 40.0),
		]
		_sun(Color(1.0, 0.93, 0.8), 0.9, Vector3(-40, -25, 0))
		# The wall he leans on to talk: the corner post of the porch.
		_d["count"] = _cast("tale_count", Vector3(0.75, PORCH_TOP, 0.3), -105.0, &"crossed")
		_d["simon"] = _cast("tale_newcomer", Vector3(-0.85, PORCH_TOP, 0.2), 80.0, &"talk")
		return
	_d["env"] = _env_of(NIGHT_SKY, Color(0.35, 0.33, 0.55), 0.5, Color(0.1, 0.1, 0.22), 0.02)
	_d["shots"] = [
		_shot_of(Vector3(3.6, 1.7, 5.0), Vector3(3.0, 1.6, 4.4), Vector3(0.0, 0.9, -0.6), Vector3(-0.6, 0.9, -0.6), 48.0),
		_shot_of(Vector3(1.3, 1.5, 2.8), Vector3(1.1, 1.45, 2.5), Vector3(-0.8, 1.0, -0.3), Vector3(-0.8, 1.0, -0.3), 42.0),
		_shot_of(Vector3(-2.6, 1.4, 2.6), Vector3(-2.3, 1.35, 2.3), Vector3(0.6, 0.95, -0.6), Vector3(0.6, 0.95, -0.6), 44.0),
	]
	_lantern(Vector3(0.0, PORCH_TOP + 2.0, -0.95), 2.2)
	_light(Vector3(0, 2.2, 2.8), Color(0.55, 0.6, 1.0), 0.6, 6.0)
	# The family on the porch: the lady in a chair, the boys on stools.
	_d["lady"] = _cast("tale_lady", Vector3(1.4, PORCH_TOP, -0.5), -60.0, &"seated_listen", true)
	_d["boy1"] = _cast("tale_child", Vector3(0.5, PORCH_TOP, 0.2), -30.0, &"seated_listen", true)
	_d["boy2"] = _cast("tale_child", Vector3(1.6, PORCH_TOP, 0.55), -80.0, &"seated_listen", true)
	var walker := _cast("tale_newcomer", Vector3(-4.5, 0, 3.0), 60.0, &"walk_tiple")
	if walker.get("rig", false):
		walker["clip"] = ANIM_WALK
	_d["walker"] = walker
	_d["walker_tip"] = _cigar(walker)
	var singer := _cast("tale_newcomer", Vector3(-0.8, PORCH_TOP, -0.2), 70.0, &"tiple", true)
	_tiple(singer)
	_d["singer"] = singer
	_d["tip"] = _cigar(singer)
	_d["smoke"] = _smoke(6)


## The workers' kitchen: an adobe stove, iron pots with lard, plantains and yuca;
## Simón eats everything, the kitchen dog watches him.
func _build_cocina() -> void:
	_d["env"] = _env_of(Color(0.2, 0.15, 0.1), Color(0.75, 0.6, 0.45), 0.55, Color(0.3, 0.22, 0.16), 0.01, 0.7)
	_d["shots"] = [
		_shot_of(Vector3(-2.3, 1.6, -1.3), Vector3(-2.15, 1.55, -1.15), Vector3(-0.2, 1.0, 0.2), Vector3(-0.2, 1.0, 0.2), 46.0),
		_shot_of(Vector3(-0.35, 0.8, 1.9), Vector3(-0.3, 0.8, 1.75), Vector3(0.55, 0.6, 0.2), Vector3(0.45, 0.7, 0.2), 48.0),
	]
	_ground(DIRT.darkened(0.15), Vector2(12, 10))
	_box(Vector3(8, 3.0, 0.2), Vector3(0, 1.5, -2.6), Color(0.7, 0.55, 0.4))
	_box(Vector3(0.2, 3.0, 6), Vector3(-3.4, 1.5, 0), Color(0.66, 0.5, 0.36))
	_box(Vector3(0.2, 3.0, 6), Vector3(3.4, 1.5, 0), Color(0.66, 0.5, 0.36))
	_box(Vector3(8, 0.15, 6), Vector3(0, 3.0, 0), Color(0.3, 0.2, 0.14))
	# The stove (fogón) with embers and the iron pots.
	_box(Vector3(2.2, 0.8, 0.9), Vector3(-1.6, 0.4, -2.0), Color(0.62, 0.46, 0.34))
	_glow(Vector3(1.6, 0.06, 0.5), Vector3(-1.6, 0.83, -2.0), Color(1.0, 0.45, 0.15), 2.2)
	for i in 3:
		_cyl(0.2, 0.17, 0.3, Vector3(-2.3 + i * 0.7, 1.0, -2.0), IRON, 10)
		_cyl(0.19, 0.19, 0.01, Vector3(-2.3 + i * 0.7, 1.15, -2.0), Color(0.95, 0.92, 0.8), 10)  # lard
	_light(Vector3(-1.6, 1.4, -1.4), Color(1.0, 0.6, 0.3), 1.8, 5.0)
	_light(Vector3(0.6, 2.4, 0.8), LAMP, 0.9, 6.0)
	# A bunch of plantains hanging from a beam.
	for i in 8:
		_cyl(0.035, 0.03, 0.25, Vector3(2.4 + (i % 4) * 0.08, 2.0 - int(i / 4) * 0.2, -2.3), Color(0.4, 0.55, 0.2) if i % 3 else Palette.BRAND_YELLOW, 6, Vector3(0, 0, 25))
	_cyl(0.02, 0.02, 0.6, Vector3(2.5, 2.4, -2.3), Color(0.4, 0.3, 0.2), 5)
	# The table with plates, peels and yucas.
	_box(Vector3(1.6, 0.06, 0.8), Vector3(-0.3, 0.76, -0.45), WOOD)
	for x: float in [-1.0, 0.4]:
		for z: float in [-0.75, -0.15]:
			_box(Vector3(0.06, 0.73, 0.06), Vector3(x, 0.365, z), WOOD_DARK)
	_cyl(0.15, 0.12, 0.04, Vector3(-0.25, 0.81, -0.3), Color(0.9, 0.88, 0.82), 10)
	for i in 4:
		_box(Vector3(0.16, 0.015, 0.04), Vector3(-0.75 + i * 0.12, 0.8, -0.6 + (i % 2) * 0.1), Color(0.35, 0.3, 0.12), Vector3(0, 30 * i, 0))
	for i in 3:
		_cyl(0.04, 0.035, 0.2, Vector3(0.1 + i * 0.08, 0.83, -0.65), Color(0.9, 0.85, 0.75), 6, Vector3(0, 0, 90))
	_d["simon"] = _cast("tale_newcomer", Vector3(-0.3, 0, 0.3), 180.0, &"eat", true)
	_d["dog"] = _dog(Vector3(0.75, 0, 0.2), -110.0)


## Marking comino trees on the hill; down by the river Simón smokes and washes.
func _build_monte_comino() -> void:
	_d["env"] = _env_of(Color(0.6, 0.75, 0.62), Color(0.7, 0.8, 0.65), 0.7, Color(0.55, 0.7, 0.55), 0.022, 0.5)
	_d["shots"] = [
		_shot_of(Vector3(-2.6, 1.6, 4.4), Vector3(-2.0, 1.7, 4.0), Vector3(0.2, 1.6, -0.5), Vector3(0.2, 2.3, -0.5), 50.0),
		_shot_of(Vector3(10.2, 1.5, 3.2), Vector3(10.0, 1.45, 2.9), Vector3(8.4, 0.8, 0.2), Vector3(8.4, 0.8, 0.2), 46.0),
	]
	_ground(Color(0.34, 0.42, 0.24), Vector2(51, 70), Vector3(-17.5, 0, 0))
	_ground(Color(0.34, 0.42, 0.24), Vector2(30, 70), Vector3(28.0, 0, 0))
	_sun(Color(0.95, 1.0, 0.85), 0.7, Vector3(-55, 15, 0))
	_box(Vector3(5.0, 0.2, 70), Vector3(10.5, -0.35, 0.0), WATER)  # the river down the creek
	for i in 4:
		_box(Vector3(0.08, 0.02, 1.2), Vector3(9.4 + i * 0.7, -0.24, -6.0 + i * 3.0), WATER.lightened(0.25))
	var marks: Array[Node3D] = []
	for i in 9:
		var at := Vector3(-4.5 + (i % 5) * 1.9, 0, -1.2 - int(i / 5) * 2.6 - (i % 2) * 0.5)
		_jungle_tree(at, 8.5, 0.32, JUNGLE.darkened(0.05))
		if i % 2 == 1:
			marks.append(_box(Vector3(0.22, 0.3, 0.06), at + Vector3(0, 1.3, 0.3), PLANK.lightened(0.25)))
	_d["marks"] = marks
	# Simón's riverside: a flat rock, his clothes drying on the stones.
	_box(Vector3(1.4, 0.12, 1.2), Vector3(8.2, 0.06, 0.2), ROCK)
	for i in 3:
		_box(Vector3(0.4, 0.03, 0.3), Vector3(6.6 + i * 0.1, 0.13 + i * 0.03, -0.6 + i * 0.45), [Color(0.85, 0.83, 0.75), Color(0.55, 0.5, 0.42), Color(0.75, 0.7, 0.6)][i], Vector3(0, 20 * i, 0))
		_rock(Vector3(6.6 + i * 0.1, 0.05, -0.6 + i * 0.45), Vector3(0.3, 0.1, 0.25))
	_d["count"] = null
	_d["sawyer"] = _cast("tale_sawyer", Vector3(1.0, 0, 0.0), -160.0, &"chop_one")
	_in_hand(_d["sawyer"], &"machete")
	_d["simon"] = _cast("tale_newcomer", Vector3(-0.6, 0, 0.6), 30.0, &"point_up")
	var washer := _cast("tale_newcomer", Vector3(8.3, 0.12, 0.25), 90.0, &"wash")
	_in_hand(washer, &"cloth")
	_d["washer"] = washer
	_d["tip"] = _cigar(washer)
	_d["smoke"] = _smoke(5)


## Felling the marked trees with five workers; one comino falls.
func _build_tumba() -> void:
	_d["env"] = _env_of(Color(0.62, 0.76, 0.64), Color(0.75, 0.82, 0.68), 0.7, Color(0.6, 0.72, 0.58), 0.018, 0.5)
	_d["shots"] = [_shot_of(Vector3(-5.5, 2.4, 6.0), Vector3(-4.6, 2.6, 5.4), Vector3(0.5, 2.0, -1.0), Vector3(1.5, 1.4, -1.0), 54.0)]
	_ground(Color(0.36, 0.42, 0.24))
	_sun(Color(0.95, 1.0, 0.85), 0.8, Vector3(-50, 20, 0))
	for i in 7:
		_jungle_tree(Vector3(-8.0 + i * 3.0, 0, -6.0 - (i % 2) * 2.0), 8.0, 0.3, JUNGLE)
	# Logs already down and stumps.
	for i in 3:
		_cyl(0.3, 0.3, 6.0, Vector3(-3.5 + i * 0.75, 0.3, 2.2 + i * 0.2), Color(0.45, 0.32, 0.22), 8, Vector3(0, 10 * i, 90))
	for x: float in [-5.0, 4.5, 6.0]:
		_cyl(0.3, 0.34, 0.5, Vector3(x, 0.25, -1.8), Color(0.45, 0.32, 0.22), 8)
	# The tree that falls: a pivot at its foot.
	var pivot := _node(_into, Vector3(0.6, 0, -1.4))
	_jungle_tree(Vector3.ZERO, 8.0, 0.32, JUNGLE.lightened(0.05), pivot)
	_box(Vector3(0.3, 0.25, 0.08), Vector3(0, 0.6, 0.3), PLANK.lightened(0.2), Vector3.ZERO, pivot)
	_d["pivot"] = pivot
	var peons: Array[Dictionary] = []
	for i in 5:
		var angle := -150.0 + i * 50.0
		var at := Vector3(0.6, 0, -1.4) + Basis(Vector3.UP, deg_to_rad(angle)) * Vector3(0, 0, 1.15)
		var peon := _cast("tale_peon", at, angle + 180.0, &"chop")
		_in_hand(peon, &"axe")
		peons.append(peon)
	_d["peons"] = peons
	_d["simon"] = _cast("tale_newcomer", Vector3(-2.2, 0, 1.0), 60.0, &"point")


## The saw pit: a scaffold three meters twenty high, the log on top, the big saw.
func _build_aserradero() -> void:
	_d["env"] = _env_of(Color(0.72, 0.82, 0.88), Color(0.9, 0.86, 0.76), 0.75, Color(0.8, 0.84, 0.86), 0.008, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-4.0, 2.4, 6.4), Vector3(-3.4, 2.6, 5.8), Vector3(0.3, 2.0, 0.0), Vector3(0.3, 2.3, 0.0), 54.0),
		_shot_of(Vector3(2.4, 1.6, 3.6), Vector3(2.2, 1.6, 3.3), Vector3(0.0, 1.35, 0.9), Vector3(0.0, 1.35, 0.9), 42.0),
		_shot_of(Vector3(4.0, 2.4, 3.2), Vector3(3.8, 2.4, 3.0), Vector3(0.5, 2.1, 0.2), Vector3(0.5, 2.1, 0.2), 58.0),
		_shot_of(Vector3(-3.6, 2.6, 5.4), Vector3(-3.2, 2.4, 5.0), Vector3(0.4, 2.6, 0.0), Vector3(0.4, 0.8, 0.6), 54.0),
		_shot_of(Vector3(0.6, 3.6, 4.8), Vector3(0.5, 3.5, 4.6), Vector3(0.2, 0.1, 1.7), Vector3(0.2, 0.1, 1.7), 50.0),
		_shot_of(Vector3(-2.2, 1.65, 3.8), Vector3(-1.9, 1.62, 3.5), Vector3(0.0, 1.35, 1.6), Vector3(0.0, 1.35, 1.6), 42.0),
		_shot_of(Vector3(4.2, 2.6, 3.6), Vector3(3.9, 2.7, 3.1), Vector3(0.5, 2.3, 0.2), Vector3(0.5, 2.3, 0.2), 58.0),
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
	_box(Vector3(0.05, 0.05, 0.5), Vector3(0, 4.1, -0.2), WOOD_DARK, Vector3.ZERO, saw)
	_box(Vector3(0.05, 0.05, 0.5), Vector3(0, 1.45, 0.25), WOOD_DARK, Vector3.ZERO, saw)
	_d["saw"] = saw
	# The sawdust: a falling stream of small boxes and a growing pile (no particles).
	var dust: Array[Node3D] = []
	for i in 12:
		dust.append(_box(Vector3(0.05, 0.05, 0.05), Vector3(0.5, 3.0, 0.3), SAWDUST, Vector3(30 * i, 45 * i, 0)))
	_d["dust"] = dust
	_d["dust_pile"] = _cyl(0.0, 0.38, 0.16, Vector3(0.35, 0.08, 1.05), SAWDUST, 8)
	_d["sawyer"] = _cast("tale_sawyer", Vector3(0.9, 0, 1.2), -120.0, &"talk")
	_d["simon"] = _cast("tale_newcomer", Vector3(-0.6, 0, 1.3), 110.0, &"listen")
	_d["eye"] = _face_mark(_d["simon"], Vector3(-0.045, 0.12, 0.11), Color(0.36, 0.18, 0.42), 0.035)
	_d["nose"] = _face_mark(_d["sawyer"], Vector3(0, 0.08, 0.13), Color(0.8, 0.15, 0.15), 0.03)
	var m := _mount(_d["sawyer"], "head")
	_d["kerchief"] = _box(Vector3(0.2, 0.1, 0.04), (m[1] as Vector3) + Vector3(0, 0.06, 0.12), Color(0.75, 0.15, 0.15), Vector3.ZERO, m[0])
	(_d["kerchief"] as Node3D).visible = false
	_d["cigar_hand"] = _in_hand(_d["simon"], &"cigar")


## Sopetrán: Simón's house in town and his fifteen oxen branded with a saw.
func _build_sopetran() -> void:
	_d["env"] = _env_of(Color(0.68, 0.82, 0.94), Color(0.92, 0.88, 0.8), 0.75, Color(0.82, 0.86, 0.9), 0.006, 0.6)
	_d["shots"] = [
		_shot_of(Vector3(-4.5, 2.0, 7.0), Vector3(-3.6, 2.0, 6.4), Vector3(0.5, 1.5, -1.5), Vector3(0.5, 1.5, -1.5), 50.0),
		_shot_of(Vector3(12.0, 3.2, 8.5), Vector3(10.8, 3.0, 8.0), Vector3(8.8, 0.9, -1.0), Vector3(8.2, 0.9, -1.0), 54.0),
	]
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
	_d["simon"] = _cast("tale_newcomer", Vector3(1.4, 0, 1.2), -20.0, &"crossed")


# --- Shot staging and animation ------------------------------------------------

func _put(a: Dictionary, pos: Vector3, rot_y: float, mode: StringName, rot_x: float = 0.0) -> void:
	var root: Node3D = a["root"]
	root.position = pos
	root.rotation_degrees = Vector3(rot_x, rot_y, 0)
	a["mode"] = mode
	if a.get("rig", false):
		a["clip"] = ANIM_IDLE


func _stage_tale_shot() -> void:
	var d: Dictionary = _data[_set_id]
	match _set_id:
		&"cauca_hacienda":
			(d["owner"] as Dictionary)["mode"] = [&"point", &"talk"][mini(_shot, 1)]
			(d["simon"] as Dictionary)["mode"] = [&"listen", &"nod"][mini(_shot, 1)]
		&"hacienda_porch":
			(d["owner"] as Dictionary)["mode"] = [&"seated_talk", &"seated_listen", &"seated_listen"][_shot]
			(d["simon"] as Dictionary)["mode"] = [&"seated_listen", &"seated_talk", &"smoke_up"][_shot]
		&"war_camp":
			for key: String in ["simon", "indio"]:
				var a: Dictionary = d[key]
				a["mode"] = &"sentry" if _shot == 0 else &"walk_rifle"
				if a.get("rig", false):
					a["clip"] = ANIM_IDLE if _shot == 0 else ANIM_WALK
				(a["root"] as Node3D).rotation_degrees.y = 0.0 if _shot == 0 else -100.0
		&"rio_nus":
			var simon: Dictionary = d["simon"]
			var indio: Dictionary = d["indio"]
			var keeper: Dictionary = d["keeper"]
			if _shot < 5:
				_put(simon, Vector3(-0.2, 0, 4.0), 180.0, [&"shout", &"listen", &"talk", &"look_back", &"wave"][_shot])
			else:
				_put(simon, Vector3(0, CAJON_FLOOR, 3.2), 20.0, &"wave")
			indio["mode"] = [&"listen", &"listen", &"listen", &"seated_shrug", &"listen", &"wave"][_shot]
			(indio["root"] as Node3D).rotation_degrees.y = 160.0 if _shot == 3 else 190.0
			keeper["mode"] = [&"look", &"talk", &"listen", &"crossed", &"pull_rope", &"pull_rope"][_shot]
			(keeper["root"] as Node3D).position = Vector3(-2.6, 0, -7.0) if _shot < 4 else Vector3(1.25, 0, -7.2)
		&"mina_conde":
			(d["count"] as Dictionary)["mode"] = &"crossed" if _shot == 0 else &"point"
			(d["simon"] as Dictionary)["mode"] = &"talk" if _shot == 0 else &"nod"
		&"conde_noche":
			_set_actor_visible(d["walker"], _shot == 0)
			_set_actor_visible(d["singer"], _shot > 0)
			for key: String in ["lady", "boy1", "boy2"]:
				(d[key] as Dictionary)["mode"] = &"seated_listen" if _shot < 2 else &"clap"
		&"monte_comino":
			for key: String in ["sawyer", "simon"]:
				_set_actor_visible(d[key], _shot == 0)
			_set_actor_visible(d["washer"], _shot == 1)
		&"aserradero":
			_stage_saw_pit(d)


func _stage_saw_pit(d: Dictionary) -> void:
	var simon: Dictionary = d["simon"]
	var sawyer: Dictionary = d["sawyer"]
	var top := Vector3(0.5, SCAFFOLD_TOP, -0.62)
	var below := Vector3(0.5, 0, 0.62)
	match _shot:
		0:
			_put(sawyer, Vector3(1.0, 0, 1.4), -130.0, &"point_up")
			_put(simon, Vector3(-0.5, 0, 1.6), 120.0, &"talk")
		1:
			_put(sawyer, Vector3(0.75, 0, 1.0), -110.0, &"talk")
			_put(simon, Vector3(-0.75, 0, 1.0), 110.0, &"scratch")
		2:
			_put(sawyer, top, 0.0, &"pit_top")
			_put(simon, below, 180.0, &"flail")
		3:
			_put(simon, top, 0.0, &"pit_top")
			_put(sawyer, below, 180.0, &"pit_bottom")
		4:
			_put(sawyer, Vector3(-0.3, 0.16, 1.6), 100.0, &"lie", -90.0)
			_put(simon, Vector3(0.7, 0.16, 2.2), -80.0, &"lie", -90.0)
		5:
			_put(sawyer, Vector3(0.75, 0, 1.6), -100.0, &"nod")
			_put(simon, Vector3(-0.75, 0, 1.6), 100.0, &"offer")
		6:
			_put(simon, top, 0.0, &"pit_top")
			_put(sawyer, below, 180.0, &"pit_bottom")
	(d["eye"] as Node3D).visible = _shot >= 4
	(d["nose"] as Node3D).visible = _shot == 4 or _shot == 5
	(d["kerchief"] as Node3D).visible = _shot == 6
	(d["cigar_hand"] as Node3D).visible = true
	var planks: Array = d["planks"]
	for i in planks.size():
		(planks[i] as Node3D).visible = i < (6 if _shot == 6 else 1)
	(d["dust_pile"] as Node3D).visible = _shot >= 2


func _animate_extra_set(d: Dictionary, p: float, delta: float) -> void:
	_drift_clouds(d, delta)
	var still := reduce_motion
	match _set_id:
		&"hacienda_porch":
			_animate_smoke(d["smoke"], d["tip"], 1.0 if _shot == 2 else 0.5)
		&"war_camp":
			(d["fire_light"] as OmniLight3D).light_energy = 2.0 * _pulse
			if _shot == 1:
				var k := 0.5 if still else p
				(d["simon"]["root"] as Node3D).position = Vector3(-0.1, 0, 0.3).lerp(Vector3(-4.6, 0, -0.6), k)
				(d["indio"]["root"] as Node3D).position = Vector3(0.9, 0, -0.1).lerp(Vector3(-3.4, 0, -1.0), k)
		&"montana":
			var k := 0.5 if still else p
			(d["simon"]["root"] as Node3D).position.x = lerpf(-5.0, 1.8, k)
			(d["indio"]["root"] as Node3D).position.x = lerpf(-6.2, 0.6, k)
		&"rio_nus":
			_animate_tarabita(d, p)
		&"conde_noche":
			if _shot == 0:
				var k := 0.5 if still else p
				(d["walker"]["root"] as Node3D).position = Vector3(-4.5, 0, 3.0).lerp(Vector3(-1.6, 0, 2.2), k)
				_animate_smoke(d["smoke"], d["walker_tip"], 0.7)
			else:
				_animate_smoke(d["smoke"], d["tip"], 0.7)
		&"cocina":
			var dog: Dictionary = d["dog"]
			(dog["tail"] as Node3D).rotation_degrees.y = 0.0 if still else 30.0 * sin(_t * 9.0)
			(dog["head"] as Node3D).rotation_degrees = Vector3(0, 0, (0.0 if still else 14.0 * sin(_t * 0.9)))
		&"monte_comino":
			if _shot == 1:
				_animate_smoke(d["smoke"], d["tip"], 0.6)
		&"tumba":
			# The axes bite for a while, then the comino falls (ease-in) and settles.
			var k := smoothstep(0.15, 0.6, 0.0 if still else p)
			(d["pivot"] as Node3D).rotation_degrees.z = -86.0 * k * k
			for peon: Dictionary in d["peons"]:
				peon["mode"] = &"chop" if k < 0.05 else &"look_up"
		&"aserradero":
			_animate_saw_pit(d, p)
		&"sopetran":
			var oxen: Array = d["oxen"]
			for i in oxen.size():
				var head: Node3D = (oxen[i] as Node3D).get_meta(&"head")
				head.rotation_degrees.x = 0.0 if still else 12.0 * maxf(sin(_t * 0.7 + i * 1.3), 0.0)


func _drift_clouds(d: Dictionary, delta: float) -> void:
	if d.has("clouds") and not reduce_motion:
		for cloud: Node3D in d["clouds"]:
			cloud.position.x = fposmod(cloud.position.x + delta * 0.6 + 35.0, 70.0) - 35.0


func _animate_tarabita(d: Dictionary, p: float) -> void:
	var flow: Array = d["flow"]
	if not reduce_motion:
		for i in flow.size():
			var strip: Node3D = flow[i]
			strip.position.x = fposmod(-12.0 + i * 2.7 + _t * 1.4 + 14.0, 28.0) - 14.0
	var cajon: Node3D = d["cajon"]
	var k := 0.5 if reduce_motion else smoothstep(0.1, 0.9, p)
	var z := -7.0
	if _shot == 4:
		z = lerpf(-7.0, 3.2, k)
	elif _shot == 5:
		z = lerpf(3.2, -7.0, k)
	cajon.position.z = z
	if _shot == 5:
		var simon: Dictionary = d["simon"]
		(simon["root"] as Node3D).position = Vector3(0, CAJON_FLOOR, z)


func _animate_saw_pit(d: Dictionary, p: float) -> void:
	var saw: Node3D = d["saw"]
	var sawing := _shot == 2 or _shot == 6 or (_shot == 3 and _t < 1.6)
	var stroke := 0.0 if reduce_motion or not sawing else sin(_t * (5.0 if _shot == 6 else 3.6))
	saw.visible = _shot >= 2 and _shot != 4 and _shot != 5
	saw.position.y = SCAFFOLD_TOP - 3.2 + 0.28 * stroke if saw.visible else 0.0
	# A crooked cut while Simón flails below.
	saw.rotation_degrees.x = (8.0 * sin(_t * 1.3)) if _shot == 2 and not reduce_motion else 0.0
	var dust: Array = d["dust"]
	var flowing := _shot == 2 or _shot == 6
	for i in dust.size():
		var box: Node3D = dust[i]
		box.visible = flowing
		if not flowing:
			continue
		var k := fposmod((0.0 if reduce_motion else _t) * 1.4 + float(i) / dust.size(), 1.0)
		var fall := (SCAFFOLD_TOP - 0.1) * k
		box.position = Vector3(0.5 + 0.12 * sin(i * 2.3) * k, SCAFFOLD_TOP - 0.15 - fall, 0.15 + 0.55 * k + 0.06 * cos(i * 1.7))
	var pile: Node3D = d["dust_pile"]
	pile.scale = Vector3.ONE * (lerpf(0.5, 1.0, p) if _shot == 2 else 1.0)
	var simon: Dictionary = d["simon"]
	var sawyer: Dictionary = d["sawyer"]
	var root: Node3D = simon["root"]
	match _shot:
		2:
			# «yo corcoveaba a lado y lado»: he bucks from side to side under the stream.
			root.position.x = 0.5 + (0.0 if reduce_motion else 0.18 * sin(_t * 5.0))
		3:
			# «una… dos…» and before three he falls head first onto his companion.
			var k := 0.0 if reduce_motion else smoothstep(1.6, 2.5, _t)
			var top := Vector3(0.5, SCAFFOLD_TOP, -0.62)
			var land := Vector3(0.55, 0.16, 0.85)
			var arc := top.lerp(land, k * k)
			arc.z = lerpf(top.z, land.z, k)
			root.position = arc
			root.rotation_degrees = Vector3(lerpf(0.0, 90.0, k), lerpf(0.0, -20.0, k), 0)
			simon["mode"] = &"pit_top" if k <= 0.0 else &"lie"
			var hit := smoothstep(2.3, 2.7, 0.0 if reduce_motion else _t)
			var sroot: Node3D = sawyer["root"]
			sroot.rotation_degrees = Vector3(-90.0 * hit, 180.0, 0)
			sroot.position = Vector3(0.5, 0.16 * hit, 0.62 + 0.4 * hit)
			sawyer["mode"] = &"pit_bottom" if hit <= 0.0 else &"lie"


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
			for side: String in ["L", "R"]:
				_limb(a, side, 4.0, -3.0, 0.0, 6.0)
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
					_limb(a, "R", 10.0, -6.0, 30.0, 6.0)
					_look(a, -12.0, 4.0)
				&"walk_tired":
					_look(a, 0.0, 18.0)
					_turn(a, "spine", Vector3.RIGHT, 8.0)
				&"walk_tiple":
					_limb(a, "L", 30.0, -6.0, 85.0, 40.0)
					_look(a, -15.0, -4.0)
		&"shout":
			for side: String in ["L", "R"]:
				_limb(a, side, 70.0, -8.0, 125.0, 45.0)
			_look(a, 0.0, -8.0 + 3.0 * sin(t * 4.0) * still)
		&"look_back":
			_limb(a, "R", 8.0, -6.0, 12.0, 6.0)
			_look(a, 45.0, 4.0)
		&"wave":
			var s := 1.0
			_turn(a, "upper_arm.R", Vector3.BACK, -130.0 * s)
			_turn(a, "forearm.R", Vector3.BACK, -(25.0 + 25.0 * sin(t * 6.0) * still) * s)
			_look(a, 0.0, -6.0)
		&"pull_rope":
			var h := sin(t * 3.0) * still
			_limb(a, "R", 70.0 + 25.0 * h, -6.0, 40.0, 20.0)
			_limb(a, "L", 70.0 - 25.0 * h, -6.0, 40.0, 20.0)
			_turn(a, "spine", Vector3.RIGHT, -6.0)
			_look(a, 0.0, -10.0)
		&"eat":
			var bite := maxf(sin(t * 3.2), 0.0) * still
			_limb(a, "R", 14.0 + 22.0 * bite, -6.0, 30.0 + 70.0 * bite, 24.0)
			_limb(a, "L", 14.0, -6.0, 22.0, 16.0)
			_look(a, 0.0, 14.0 - 8.0 * bite)
		&"tiple":
			_limb(a, "L", 14.0, 10.0, 30.0, 14.0)
			_limb(a, "R", 8.0, -4.0, 28.0 + 8.0 * sin(t * 10.0) * still, 30.0)
			_look(a, 10.0 * sin(t * 0.8) * still, -8.0)
		&"clap":
			var c := absf(sin(t * 5.0)) * still
			for side: String in ["L", "R"]:
				_limb(a, side, 16.0, -4.0 + 10.0 * c, 40.0, 40.0)
			_look(a, 0.0, -4.0)
		&"chop_one", &"chop":
			var swing := sin(t * (3.4 if a["mode"] == &"chop" else 2.6)) * still
			_limb(a, "R", 70.0 + 50.0 * swing, -6.0, 30.0, 20.0)
			if a["mode"] == &"chop":
				_limb(a, "L", 70.0 + 50.0 * swing, -6.0, 30.0, 35.0)
			_turn(a, "spine", Vector3.RIGHT, 10.0 - 10.0 * swing)
			_look(a, 0.0, 10.0)
		&"look_up":
			for side: String in ["L", "R"]:
				_limb(a, side, 20.0, -6.0, 30.0, 20.0)
			_look(a, 0.0, -25.0)
		&"wash":
			var rub := sin(t * 5.0) * still
			_turn(a, "spine", Vector3.RIGHT, 35.0)
			_turn(a, "chest", Vector3.RIGHT, 15.0)
			_limb(a, "R", 45.0 + 15.0 * rub, -6.0, 25.0, 25.0)
			_limb(a, "L", 45.0 - 15.0 * rub, -6.0, 25.0, 25.0)
			_look(a, 0.0, 15.0)
		&"scratch":
			# «fingí que me rascaba una pierna»
			_turn(a, "spine", Vector3.RIGHT, 40.0)
			_limb(a, "R", 25.0 + 6.0 * sin(t * 14.0) * still, -4.0, 10.0, 10.0)
			_look(a, 25.0, -10.0)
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
			for side: String in ["L", "R"]:
				_limb(a, side, 10.0, 55.0, 15.0, 0.0)
			_look(a, 10.0 * sin(t * 0.8) * still, 0.0)
		&"offer":
			_limb(a, "R", 60.0, -6.0, 15.0, 6.0)
			_limb(a, "L", 6.0, -4.0, 8.0, 4.0)
			_look(a, 0.0, 4.0)
		_:
			super._animate_extra_rig(a, t)
