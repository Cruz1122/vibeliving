extends RefCounted
## Catalog of R3's REAL 3D models (game/world/) for the cinematics of
## game/presentation/cinematics/ (intro, tale, ending). presentation/ may not load
## game/world/ by itself (tools/validate_structure.py): the composition root builds
## this id -> PackedScene Dictionary and injects it with set_model_library().
## Without it the cinematics fall back to primitive block figures.
##
## People: the two modular rigged characters (Rig_Humano, 20 bones, Caminar /
## Reposo / Sentarse) with every outfit inside; each cinematic dresses its cast
## (see game/presentation/cinematics/README.md, "Personajes modulares con esqueleto").
## Ids follow the cinematics' get_model_ids(); unknown ids are ignored there.

const RIGGED := "res://game/world/characters/rigged/"
const PLAYTEST := "res://game/world/environment/playtest_assets/"

const PATHS: Dictionary[String, String] = {
	"rig_male": RIGGED + "rigged_male.glb",
	"rig_female": RIGGED + "rigged_female.glb",
	"computer_desk": PLAYTEST + "computer_desk.glb",
	"office_chair": PLAYTEST + "office_chair.glb",
	"gaming_chair": PLAYTEST + "gaming_chair.glb",
	"monitor": PLAYTEST + "monitor.glb",
	"laptop": PLAYTEST + "laptop.glb",
	"desk_lamp": PLAYTEST + "desk_lamp.glb",
	"floor_lamp": PLAYTEST + "floor_lamp.glb",
	"small_plant": PLAYTEST + "small_plant.glb",
	"tall_plant": PLAYTEST + "tall_plant.glb",
	"single_bed": PLAYTEST + "single_bed.glb",
	"coffee_table": PLAYTEST + "coffee_table.glb",
	"one_seat_sofa": PLAYTEST + "one_seat_sofa.glb",
	"oval_conference_table": PLAYTEST + "oval_conference_table.glb",
	"phone_tier1": PLAYTEST + "phone_tier1.glb",
	"phone_tier2": PLAYTEST + "phone_tier2.glb",
	"phone_tier3": PLAYTEST + "phone_tier3.glb",
	"robot_workflow_poster": PLAYTEST + "robot_workflow_poster.glb",
	"token_guard_poster": PLAYTEST + "token_guard_poster.glb",
	"single_story_house": PLAYTEST + "single_story_house.glb",
	"two_story_house": PLAYTEST + "two_story_house.glb",
	"three_story_luxury_building": PLAYTEST + "three_story_luxury_building.glb",
	"d2": PLAYTEST + "d2.glb",
	"cash_register": PLAYTEST + "cash_register.glb",
	"stocked_shelf_d2": PLAYTEST + "stocked_shelf_d2.glb",
	"double_sided_gondola_shelf_d2": PLAYTEST + "double_sided_gondola_shelf_d2.glb",
	"chest_cooler_d2": PLAYTEST + "chest_cooler_d2.glb",
	"potato_chips": PLAYTEST + "potato_chips.glb",
	"speedmin": PLAYTEST + "speedmin.glb",
}


## The models, id -> PackedScene. `only` (e.g. a cinematic's get_model_ids())
## limits the catalog to those ids, so only what the scene uses is loaded.
static func build(only: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	for id: String in PATHS:
		if not only.is_empty() and not only.has(id):
			continue
		var scene := load(PATHS[id]) as PackedScene
		if scene != null:
			out[id] = scene
		else:
			push_warning("CinematicModels: could not load %s" % PATHS[id])
	return out
