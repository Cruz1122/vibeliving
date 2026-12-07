extends SceneTree
## Headless data validation test for the full characters catalog (#193).
##
## Run with:
##   godot --headless --path . -s res://game/content/characters/tests/test_characters_catalog.gd

const CharactersCatalogDataScript: GDScript = preload("res://game/core/schemas/characters/characters_catalog_data.gd")
const ClientProfileDataScript: GDScript = preload("res://game/core/schemas/contracts/client_profile_data.gd")
const ContractDataScript: GDScript = preload("res://game/core/schemas/contracts/contract_data.gd")
const VendorProfileDataScript: GDScript = preload("res://game/core/schemas/characters/vendor_profile_data.gd")
const EmployeeRecipeDataScript: GDScript = preload("res://game/core/schemas/characters/employee_character_recipe_data.gd")

const CATALOG_PATH: String = "res://game/content/characters/characters_catalog.tres"
const CHARACTER_CLIENTS_DIR: String = "res://game/content/characters/clients"
const FREELANCER_CLIENTS_DIR: String = "res://game/content/contracts/freelancer/clients"
const VENDORS_DIR: String = "res://game/content/characters/vendors"
const EMPLOYEES_DIR: String = "res://game/content/characters/employees"
const CONTRACT_DIRS: Array[String] = [
	"res://game/content/contracts/freelancer",
	"res://game/content/contracts/startup",
	"res://game/content/contracts/enterprise",
]

const STAGE_FREELANCER: StringName = &"freelancer"
const STAGE_STARTUP: StringName = &"startup"
const STAGE_ENTERPRISE: StringName = &"enterprise"

const EXPECTED_CLIENT_COUNT: int = 12
const EXPECTED_FREELANCER_CLIENT_COUNT: int = 4
const EXPECTED_STARTUP_CLIENT_COUNT: int = 5
const EXPECTED_ENTERPRISE_CLIENT_COUNT: int = 3
const EXPECTED_CHARACTER_CLIENT_FILES: int = 8
const EXPECTED_INITIAL_ESTEEM: int = 50
const EXPECTED_VENDOR_COUNT: int = 2
const EXPECTED_EMPLOYEE_RECIPE_COUNT: int = 4

const CANONICAL_CLIENTS: Dictionary = {
	&"client_camila_tellez": STAGE_FREELANCER,
	&"client_damian_orjuela": STAGE_FREELANCER,
	&"client_fabio_rincon": STAGE_FREELANCER,
	&"client_gladys_bermudez": STAGE_FREELANCER,
	&"client_valeria_montoya": STAGE_STARTUP,
	&"client_sergio_benavides": STAGE_STARTUP,
	&"client_paola_castaneda": STAGE_STARTUP,
	&"client_esteban_quintero": STAGE_STARTUP,
	&"client_marcela_duarte": STAGE_STARTUP,
	&"client_ricardo_salazar": STAGE_ENTERPRISE,
	&"client_elena_villalobos": STAGE_ENTERPRISE,
	&"client_hector_cardenas": STAGE_ENTERPRISE,
}

const EXPECTED_VENDOR_SHOPS: Dictionary = {
	&"d2": "D2",
	&"ntronix": "Ntronix",
}

const EXPECTED_EMPLOYEE_ARCHETYPES: Array[StringName] = [
	&"junior_entusiasta",
	&"senior_agotado",
	&"experto_parecer_productivo",
	&"coordinador_reuniones",
]

const VALID_EMPLOYEE_LEVELS: Array[StringName] = [
	&"junior",
	&"intermediate",
	&"senior",
]

## Denylist of real companies, platforms, products, and public figures forbidden by NAR-021/NAR-024.
const FORBIDDEN_REAL_NAMES: PackedStringArray = [
	"nvidia",
	"microsoft",
	"google",
	"openai",
	"anthropic",
	"apple",
	"meta",
	"amazon",
	"netflix",
	"spotify",
	"tiktok",
	"linkedin",
	"teams",
	"slack",
	"whatsapp",
	"d1",
	"alkosto",
	"ktronix",
	"bancolombia",
	"davivienda",
	"claro",
	"movistar",
	"rappi",
	"playstation",
	"xbox",
	"nintendo",
	"vscode",
	"cursor",
	"claude",
	"copilot",
	"chatgpt",
	"elon",
	"musk",
	"bezos",
	"zuckerberg",
	"altman",
	"jensen",
	"huang",
	"gates",
	"steve jobs",
	"red bull",
	"coca-cola",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _forbidden_regexes: Array[RegEx] = []


func _initialize() -> void:
	_compile_forbidden_regexes()
	var catalog: CharactersCatalogData = _load_catalog()
	if catalog != null:
		_validate_clients(catalog)
		_validate_contract_cross_references(catalog)
		_validate_vendors(catalog)
		_validate_employee_recipes(catalog)
		_validate_directory_counts()

	if _failures == 0:
		print("PASS test_characters_catalog")
	else:
		printerr("FAIL test_characters_catalog: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _compile_forbidden_regexes() -> void:
	for term: String in FORBIDDEN_REAL_NAMES:
		var regex := RegEx.new()
		var escaped: String = term.replace("-", "\\-").replace(" ", "\\s+")
		var err: Error = regex.compile("(?i)(?:^|[^\\p{L}\\p{N}_])" + escaped + "(?:$|[^\\p{L}\\p{N}_])")
		_check(err == OK, "forbidden-name regex compiles: %s" % term)
		_forbidden_regexes.append(regex)


func _load_catalog() -> CharactersCatalogData:
	var res: Resource = ResourceLoader.load(CATALOG_PATH)
	_check(res != null, "characters catalog loads: %s" % CATALOG_PATH)
	if res == null:
		return null
	_check(
		res.get_script() == CharactersCatalogDataScript,
		"catalog uses CharactersCatalogData schema"
	)
	var catalog: CharactersCatalogData = res as CharactersCatalogData
	_check(catalog != null, "catalog casts to CharactersCatalogData")
	if catalog != null:
		_check(catalog.is_provisional, "catalog is marked provisional")
	return catalog


func _validate_clients(catalog: CharactersCatalogData) -> void:
	_check(
		catalog.clients.size() == EXPECTED_CLIENT_COUNT,
		"catalog has %d clients (got %d)" % [EXPECTED_CLIENT_COUNT, catalog.clients.size()]
	)

	var seen_ids: Dictionary = {}
	var seen_contract_ids: Dictionary = {}
	var stage_counts: Dictionary = {
		STAGE_FREELANCER: 0,
		STAGE_STARTUP: 0,
		STAGE_ENTERPRISE: 0,
	}
	var has_returning_client: bool = false

	for client: ClientProfileData in catalog.clients:
		_check(client != null, "client entry is non-null")
		if client == null:
			continue
		_check(
			client.get_script() == ClientProfileDataScript,
			"client uses ClientProfileData schema: %s" % client.id
		)
		_check(not String(client.id).is_empty(), "client id is non-empty")
		_check(not seen_ids.has(client.id), "client id is unique: %s" % client.id)
		seen_ids[client.id] = true

		_check(
			CANONICAL_CLIENTS.has(client.id),
			"client id is in canonical 12-client roster: %s" % client.id
		)
		if CANONICAL_CLIENTS.has(client.id):
			var expected_stage: StringName = CANONICAL_CLIENTS[client.id]
			_check(
				client.stage_min == expected_stage,
				"client %s stage_min is %s (got %s)" % [client.id, expected_stage, client.stage_min]
			)

		if stage_counts.has(client.stage_min):
			stage_counts[client.stage_min] = int(stage_counts[client.stage_min]) + 1
		else:
			_check(false, "client %s has valid stage_min (got %s)" % [client.id, client.stage_min])

		if client.stage_min == STAGE_FREELANCER:
			_check(
				client.resource_path.begins_with(FREELANCER_CLIENTS_DIR + "/"),
				"freelancer client %s is referenced from %s (got %s)"
					% [client.id, FREELANCER_CLIENTS_DIR, client.resource_path]
			)
		else:
			_check(
				client.resource_path.begins_with(CHARACTER_CLIENTS_DIR + "/"),
				"non-freelancer client %s lives under %s (got %s)"
					% [client.id, CHARACTER_CLIENTS_DIR, client.resource_path]
			)

		_check(not client.display_name.strip_edges().is_empty(), "client has display_name: %s" % client.id)
		_check(not client.role_title.strip_edges().is_empty(), "client has role_title: %s" % client.id)
		_check(not client.company_name.strip_edges().is_empty(), "client has company_name: %s" % client.id)
		_check(
			client.initial_esteem == EXPECTED_INITIAL_ESTEEM,
			"client %s initial_esteem == %d (got %d)"
				% [client.id, EXPECTED_INITIAL_ESTEEM, client.initial_esteem]
		)
		_check(not client.speech_style.strip_edges().is_empty(), "client has speech_style: %s" % client.id)
		_check(not client.availability_note.strip_edges().is_empty(), "client has availability_note: %s" % client.id)
		_check(not client.conditions_note.strip_edges().is_empty(), "client has conditions_note: %s" % client.id)
		_check(not client.contract_ids.is_empty(), "client has non-empty contract_ids: %s" % client.id)

		if client.contract_ids.size() >= 2:
			has_returning_client = true

		for contract_id: StringName in client.contract_ids:
			var cid_str: String = String(contract_id)
			_check(not cid_str.is_empty(), "client %s contract_id is non-empty" % client.id)
			_check(
				not seen_contract_ids.has(contract_id),
				"contract_id is unique across clients: %s" % contract_id
			)
			seen_contract_ids[contract_id] = true
			_check(
				_contract_id_matches_stage(cid_str, client.stage_min),
				"client %s contract_id %s matches stage %s" % [client.id, cid_str, client.stage_min]
			)

		_validate_visual_recipe(
			"client %s" % client.id,
			client.base_model_id,
			client.outfit_id,
			client.color_palette_id,
			client.hair_id
		)
		_check(client.is_provisional, "client is marked provisional: %s" % client.id)

		_check_no_real_names("client %s.display_name" % client.id, client.display_name)
		_check_no_real_names("client %s.role_title" % client.id, client.role_title)
		_check_no_real_names("client %s.company_name" % client.id, client.company_name)
		_check_no_real_names("client %s.speech_style" % client.id, client.speech_style)
		_check_no_real_names("client %s.availability_note" % client.id, client.availability_note)
		_check_no_real_names("client %s.conditions_note" % client.id, client.conditions_note)

	_check(
		int(stage_counts[STAGE_FREELANCER]) == EXPECTED_FREELANCER_CLIENT_COUNT,
		"expected %d freelancer clients, got %d"
			% [EXPECTED_FREELANCER_CLIENT_COUNT, int(stage_counts[STAGE_FREELANCER])]
	)
	_check(
		int(stage_counts[STAGE_STARTUP]) == EXPECTED_STARTUP_CLIENT_COUNT,
		"expected %d startup clients, got %d"
			% [EXPECTED_STARTUP_CLIENT_COUNT, int(stage_counts[STAGE_STARTUP])]
	)
	_check(
		int(stage_counts[STAGE_ENTERPRISE]) == EXPECTED_ENTERPRISE_CLIENT_COUNT,
		"expected %d enterprise clients, got %d"
			% [EXPECTED_ENTERPRISE_CLIENT_COUNT, int(stage_counts[STAGE_ENTERPRISE])]
	)
	_check(
		has_returning_client,
		"at least one client has >= 2 contract_ids (returning identity, NAR-017)"
	)


func _validate_vendors(catalog: CharactersCatalogData) -> void:
	_check(
		catalog.vendors.size() == EXPECTED_VENDOR_COUNT,
		"catalog has %d vendors (got %d)" % [EXPECTED_VENDOR_COUNT, catalog.vendors.size()]
	)

	var seen_ids: Dictionary = {}
	var seen_shops: Dictionary = {}

	for vendor: VendorProfileData in catalog.vendors:
		_check(vendor != null, "vendor entry is non-null")
		if vendor == null:
			continue
		_check(
			vendor.get_script() == VendorProfileDataScript,
			"vendor uses VendorProfileData schema: %s" % vendor.id
		)
		_check(not String(vendor.id).is_empty(), "vendor id is non-empty")
		_check(not seen_ids.has(vendor.id), "vendor id is unique: %s" % vendor.id)
		seen_ids[vendor.id] = true

		_check(
			EXPECTED_VENDOR_SHOPS.has(vendor.shop_id),
			"vendor %s shop_id is d2 or ntronix (got %s)" % [vendor.id, vendor.shop_id]
		)
		_check(not seen_shops.has(vendor.shop_id), "vendor shop_id is unique: %s" % vendor.shop_id)
		seen_shops[vendor.shop_id] = true
		if EXPECTED_VENDOR_SHOPS.has(vendor.shop_id):
			var expected_shop_name: String = EXPECTED_VENDOR_SHOPS[vendor.shop_id]
			_check(
				vendor.shop_name == expected_shop_name,
				"vendor %s shop_name is %s (got %s)" % [vendor.id, expected_shop_name, vendor.shop_name]
			)

		_check(not vendor.display_name.strip_edges().is_empty(), "vendor has display_name: %s" % vendor.id)
		_check(not vendor.role_title.strip_edges().is_empty(), "vendor has role_title: %s" % vendor.id)
		_check(not vendor.speech_style.strip_edges().is_empty(), "vendor has speech_style: %s" % vendor.id)
		_check(not vendor.availability_note.strip_edges().is_empty(), "vendor has availability_note: %s" % vendor.id)

		_validate_visual_recipe(
			"vendor %s" % vendor.id,
			vendor.base_model_id,
			vendor.outfit_id,
			vendor.color_palette_id,
			vendor.hair_id
		)
		_check(vendor.is_provisional, "vendor is marked provisional: %s" % vendor.id)

		_check_no_real_names("vendor %s.display_name" % vendor.id, vendor.display_name)
		_check_no_real_names("vendor %s.shop_name" % vendor.id, vendor.shop_name)
		_check_no_real_names("vendor %s.role_title" % vendor.id, vendor.role_title)
		_check_no_real_names("vendor %s.speech_style" % vendor.id, vendor.speech_style)
		_check_no_real_names("vendor %s.availability_note" % vendor.id, vendor.availability_note)

	for shop_id: StringName in EXPECTED_VENDOR_SHOPS.keys():
		_check(seen_shops.has(shop_id), "vendor exists for shop: %s" % shop_id)


func _validate_employee_recipes(catalog: CharactersCatalogData) -> void:
	_check(
		catalog.employee_recipes.size() == EXPECTED_EMPLOYEE_RECIPE_COUNT,
		"catalog has %d employee recipes (got %d)"
			% [EXPECTED_EMPLOYEE_RECIPE_COUNT, catalog.employee_recipes.size()]
	)

	var seen_archetypes: Dictionary = {}

	for recipe: EmployeeCharacterRecipeData in catalog.employee_recipes:
		_check(recipe != null, "employee recipe entry is non-null")
		if recipe == null:
			continue
		_check(
			recipe.get_script() == EmployeeRecipeDataScript,
			"employee recipe uses EmployeeCharacterRecipeData schema: %s" % recipe.archetype_id
		)
		_check(not String(recipe.archetype_id).is_empty(), "employee archetype_id is non-empty")
		_check(
			not seen_archetypes.has(recipe.archetype_id),
			"employee archetype_id is unique: %s" % recipe.archetype_id
		)
		seen_archetypes[recipe.archetype_id] = true

		_check(
			recipe.archetype_id in EXPECTED_EMPLOYEE_ARCHETYPES,
			"employee archetype_id is canonical GDD preset: %s" % recipe.archetype_id
		)
		_check(not recipe.display_name.strip_edges().is_empty(), "employee has display_name: %s" % recipe.archetype_id)
		_check(
			recipe.level in VALID_EMPLOYEE_LEVELS,
			"employee %s level is valid (got %s)" % [recipe.archetype_id, recipe.level]
		)
		_check(not recipe.speech_style.strip_edges().is_empty(), "employee has speech_style: %s" % recipe.archetype_id)
		_check(not recipe.behavior_note.strip_edges().is_empty(), "employee has behavior_note: %s" % recipe.archetype_id)

		_validate_visual_recipe(
			"employee %s" % recipe.archetype_id,
			recipe.base_model_id,
			recipe.outfit_id,
			recipe.color_palette_id,
			recipe.hair_id
		)
		_check(recipe.is_provisional, "employee recipe is marked provisional: %s" % recipe.archetype_id)

		_check_no_real_names("employee %s.display_name" % recipe.archetype_id, recipe.display_name)
		_check_no_real_names("employee %s.speech_style" % recipe.archetype_id, recipe.speech_style)
		_check_no_real_names("employee %s.behavior_note" % recipe.archetype_id, recipe.behavior_note)

	for archetype_id: StringName in EXPECTED_EMPLOYEE_ARCHETYPES:
		_check(seen_archetypes.has(archetype_id), "employee archetype present: %s" % archetype_id)


func _validate_directory_counts() -> void:
	var client_files: Array[String] = _list_tres_paths(CHARACTER_CLIENTS_DIR)
	_check(
		client_files.size() == EXPECTED_CHARACTER_CLIENT_FILES,
		"expected %d Startup/Enterprise client .tres files in %s (got %d)"
			% [EXPECTED_CHARACTER_CLIENT_FILES, CHARACTER_CLIENTS_DIR, client_files.size()]
	)
	var vendor_files: Array[String] = _list_tres_paths(VENDORS_DIR)
	_check(
		vendor_files.size() == EXPECTED_VENDOR_COUNT,
		"expected %d vendor .tres files in %s (got %d)"
			% [EXPECTED_VENDOR_COUNT, VENDORS_DIR, vendor_files.size()]
	)
	var employee_files: Array[String] = _list_tres_paths(EMPLOYEES_DIR)
	_check(
		employee_files.size() == EXPECTED_EMPLOYEE_RECIPE_COUNT,
		"expected %d employee recipe .tres files in %s (got %d)"
			% [EXPECTED_EMPLOYEE_RECIPE_COUNT, EMPLOYEES_DIR, employee_files.size()]
	)


func _validate_visual_recipe(
	label: String,
	base_model_id: StringName,
	outfit_id: StringName,
	color_palette_id: StringName,
	hair_id: StringName
) -> void:
	_check(not String(base_model_id).is_empty(), "%s has base_model_id" % label)
	_check(not String(outfit_id).is_empty(), "%s has outfit_id" % label)
	_check(not String(color_palette_id).is_empty(), "%s has color_palette_id" % label)
	_check(not String(hair_id).is_empty(), "%s has hair_id" % label)


func _contract_id_matches_stage(contract_id: String, stage: StringName) -> bool:
	if stage == STAGE_FREELANCER:
		return contract_id.begins_with("intro_") or contract_id.begins_with("freelancer_")
	if stage == STAGE_STARTUP:
		return contract_id.begins_with("startup_")
	if stage == STAGE_ENTERPRISE:
		return contract_id.begins_with("enterprise_")
	return false


func _check_no_real_names(field_label: String, text: String) -> void:
	for i: int in _forbidden_regexes.size():
		var hit: RegExMatch = _forbidden_regexes[i].search(text)
		_check(
			hit == null,
			"%s contains forbidden real name/brand '%s'" % [field_label, FORBIDDEN_REAL_NAMES[i]]
		)


func _validate_contract_cross_references(catalog: CharactersCatalogData) -> void:
	var contracts_by_id: Dictionary = {}
	for dir_path: String in CONTRACT_DIRS:
		for path: String in _list_tres_paths(dir_path):
			var res: Resource = ResourceLoader.load(path)
			_check(res != null and res.get_script() == ContractDataScript, "contract loads: %s" % path)
			if res == null or res.get_script() != ContractDataScript:
				continue
			var contract: ContractData = res as ContractData
			contracts_by_id[contract.id] = contract

	var referenced_ids: Dictionary = {}
	for client: ClientProfileData in catalog.clients:
		if client == null:
			continue
		for contract_id: StringName in client.contract_ids:
			_check(
				contracts_by_id.has(contract_id),
				"client %s contract_id '%s' exists in game/content/contracts/" % [client.id, contract_id]
			)
			if contracts_by_id.has(contract_id):
				var contract: ContractData = contracts_by_id[contract_id] as ContractData
				_check(
					contract.client_id == client.id,
					"contract '%s' client_id (%s) matches catalog client (%s)"
						% [contract_id, contract.client_id, client.id]
				)
			referenced_ids[contract_id] = true

	for contract_id: StringName in contracts_by_id.keys():
		_check(
			referenced_ids.has(contract_id),
			"contract '%s' is listed in its client's contract_ids" % contract_id
		)


func _list_tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	_check(dir != null, "directory opens: %s" % dir_path)
	if dir == null:
		return paths

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".tres"):
			paths.append("%s/%s" % [dir_path, entry])
		entry = dir.get_next()
	dir.list_dir_end()
	paths.sort()
	return paths


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
