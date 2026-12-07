extends RefCounted
## STUB for the playground and the tests only: loads the stand-in copies of R3's
## models from game/presentation/_models/ (see its README) and returns them as
## the id -> PackedScene Dictionary that set_model_library() takes (EndingSequence and
## the story cinematics).
## ending_sequence.tscn never loads this file: in the game R1 injects the real
## models of game/world/ with the same ids.

const BASE := "res://game/presentation/_models/"
const PATHS: Dictionary[String, String] = {
	"protagonist": "characters/protagonist.glb",
	"anchor": "characters/anchor.glb",
	"employee_m1": "characters/employee_m1.glb",
	"employee_m2": "characters/employee_m2.glb",
	"employee_f1": "characters/employee_f1.glb",
	"employee_f2": "characters/employee_f2.glb",
	"customer_f": "characters/customer_f.glb",
	"d2": "environment/d2.glb",
	"three_story_luxury_building": "environment/three_story_luxury_building.glb",
	"cash_register": "stores/cash_register.glb",
	"stocked_shelf_d2": "stores/stocked_shelf_d2.glb",
	"double_sided_gondola_shelf_d2": "stores/double_sided_gondola_shelf_d2.glb",
	"chest_cooler_d2": "stores/chest_cooler_d2.glb",
	"computer_desk": "furniture/computer_desk.glb",
	"office_chair": "furniture/office_chair.glb",
	"monitor": "products/monitor.glb",
	"laptop": "products/laptop.glb",
	"potato_chips": "products/potato_chips.glb",
	"speedmin": "products/speedmin.glb",
	"small_plant": "decor/small_plant.glb",
	"tall_plant": "decor/tall_plant.glb",
	"desk_lamp": "decor/desk_lamp.glb",
	"floor_lamp": "decor/floor_lamp.glb",
	"coffee_table": "furniture/coffee_table.glb",
	"phone_tier1": "products/phone_tier1.glb",
	# R3's rigged modular characters (copies of game/world/characters/rigged/): every
	# person with an outfit in the stage's cast is dressed on them; the per-person
	# stand-ins below are only used when the rigs are missing.
	"rig_male": "characters/rigged_male.glb",
	"rig_female": "characters/rigged_female.glb",
	# The intro's fictional former boss has no R3 model of his own yet: the stand-in
	# is the formal-shirt executive (the intro adds his red tie).
	"former_boss": "characters/exec_m2.glb",
	# The people of the tale (#184) have no R3 models of their own yet: stand-ins
	# (the tale adds hats and the props).
	"tale_newcomer": "characters/employee_m1.glb",
	"tale_owner": "characters/employee_m2.glb",
	"tale_indio": "characters/employee_m2.glb",
	"tale_ferryman": "characters/anchor.glb",
	"tale_count": "characters/exec_m1.glb",
	"tale_lady": "characters/customer_f.glb",
	"tale_child": "characters/employee_m1.glb",
	"tale_sawyer": "characters/exec_m2.glb",
	"tale_girl": "characters/customer_f.glb",
	"tale_peon": "characters/employee_m2.glb",
}


## Every stand-in model, id -> PackedScene. `only` limits it to some ids.
static func load_all(only: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	for id: String in PATHS:
		if not only.is_empty() and not only.has(id):
			continue
		var scene := load(BASE + PATHS[id]) as PackedScene
		if scene != null:
			out[id] = scene
	return out
