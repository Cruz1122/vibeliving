extends SceneTree
## Headless player-copy lint for authored content (T-300).
##
## Findings: A29-002, A29-005 to A29-010, A30-017. Glossary: `docs/design/glossary.md`.
## Decisions: UX-D1 / X-D9 (Crews = team, Mensajes = clients), UX-D2 (currency, device and
## computer tier names).
##
## The lint reads the player-facing strings of the authored `.tres` files and compares them
## with the canonical app names of `PhoneAppCatalog`, the same values the phone shows
## (`Phone.APP_NAMES`). It never hardcodes an app name: adding an app updates the catalog and
## the lint follows. A string that is correct today but trips a rule is listed in
## [constant WHITELIST] with the reason that keeps it, never by relaxing a rule.
##
## Run with:
##   godot --headless --path . -s res://game/content/tests/test_player_copy.gd

const PhoneAppCatalogScript: GDScript = preload("res://game/core/phone/phone_app_catalog.gd")
const ShopItemDataScript: GDScript = preload("res://game/core/schemas/balance/shop_item_data.gd")
const ComputerTierDataScript: GDScript = preload("res://game/core/schemas/balance/computer_tier_data.gd")
const EmployeeArchetypeDataScript: GDScript = preload("res://game/core/schemas/balance/employee_archetype_data.gd")
const EmployeeRecipeDataScript: GDScript = preload(
	"res://game/core/schemas/characters/employee_character_recipe_data.gd"
)

## Directories whose `.tres` files hold player-facing text. Feature identifiers and other
## non-player data live outside this list on purpose.
const CONTENT_ROOTS: Array[String] = [
	"res://game/content/balance/computers",
	"res://game/content/balance/employees",
	"res://game/content/balance/leisure/vendors",
	"res://game/content/balance/shop",
	"res://game/content/characters/clients",
	"res://game/content/characters/dialogue",
	"res://game/content/characters/employees",
	"res://game/content/characters/vendors",
	"res://game/content/contracts",
	"res://game/content/missions",
	"res://game/content/narrative",
]

const COMPUTERS_DIR: String = "res://game/content/balance/computers"
const SHOP_DIR: String = "res://game/content/balance/shop"
const EMPLOYEE_ARCHETYPES_DIR: String = "res://game/content/balance/employees"
const EMPLOYEE_RECIPES_DIR: String = "res://game/content/characters/employees"
## A dropped or renamed directory would silently empty the lint.
const MIN_EXPECTED_FILES: int = 100
const CATEGORY_COMPUTER: StringName = &"computer"

## Non-app words the glossary fixes. Case-insensitive whole words; content must use the
## canonical term instead.
const FORBIDDEN_TERMS: Dictionary[String, String] = {
	"teléfono": "the device is a 'celular' (docs/design/glossary.md)",
	"workstation": "computer tier 3 is 'Estación de trabajo' (docs/design/glossary.md)",
	"lukas": "the currency is spelled 'lucas' (UX-D2, docs/design/glossary.md)",
	"luka": "the currency is spelled 'luca' (UX-D2, docs/design/glossary.md)",
}

## Strings that are correct today but would trip a rule, keyed by `<resource path>|<term>`
## with the reason they stay. Every entry must still match, so dead reasons are removed.
const WHITELIST: Dictionary[String, String] = {}

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _string_regex: RegEx = RegEx.new()
var _whitelist_hits: Dictionary = {}
## `[path, text]` pairs for every player-facing string of the authored resources.
var _entries: Array = []


func _initialize() -> void:
	_string_regex.compile("(?<![&\\w])\"((?:[^\"\\\\]|\\\\.)*)\"")
	var files: Array[String] = _collect_tres_files()
	_entries = _player_strings(files)

	_check(
		files.size() >= MIN_EXPECTED_FILES,
		"the lint reads at least %d authored resources (got %d)" % [MIN_EXPECTED_FILES, files.size()]
	)

	_validate_retired_app_names()
	_validate_app_spelling()
	_validate_forbidden_terms()
	_validate_whitelist_is_alive()
	_validate_computer_names()
	_validate_employee_names()

	if _failures == 0:
		print("PASS test_player_copy")
	else:
		printerr("FAIL test_player_copy: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _validate_retired_app_names() -> void:
	for retired: String in PhoneAppCatalogScript.RETIRED_APP_NAMES:
		var reason: String = String(PhoneAppCatalogScript.RETIRED_APP_NAMES[retired])
		for entry: Array in _entries:
			var path: String = entry[0]
			var text: String = entry[1]
			if not _contains_word(text, retired):
				continue
			if _consume_whitelist(path, retired):
				continue
			_failures += 1
			printerr("FAIL: %s still says '%s'; %s (%s)" % [path, retired, reason, text])


func _validate_app_spelling() -> void:
	for app_id: StringName in PhoneAppCatalogScript.SPELLING_LINTED_APPS:
		var canonical: String = String(PhoneAppCatalogScript.APP_NAMES[app_id])
		for entry: Array in _entries:
			var path: String = entry[0]
			var text: String = entry[1]
			for spelling: String in _find_spellings(text, canonical):
				if spelling == canonical:
					continue
				if _consume_whitelist(path, spelling):
					continue
				_failures += 1
				printerr("FAIL: %s spells the app '%s' as '%s' (%s)" % [path, canonical, spelling, text])


func _validate_forbidden_terms() -> void:
	for term: String in FORBIDDEN_TERMS:
		for entry: Array in _entries:
			var path: String = entry[0]
			var text: String = entry[1]
			if not _contains_word(text, term):
				continue
			if _consume_whitelist(path, term):
				continue
			_failures += 1
			printerr("FAIL: %s says '%s'; use %s (%s)" % [path, term, FORBIDDEN_TERMS[term], text])


func _validate_whitelist_is_alive() -> void:
	for key: String in WHITELIST:
		if not _whitelist_hits.has(key):
			_failures += 1
			printerr("FAIL: whitelist entry no longer matches any string, remove it: %s" % key)
	_check(WHITELIST.size() == _whitelist_hits.size(), "every whitelist entry was used once or more")


func _validate_computer_names() -> void:
	var tiers_by_id: Dictionary = {}
	for path: String in _collect_tres_files_in(COMPUTERS_DIR):
		var tier: ComputerTierData = _load_computer_tier(path)
		_check(tier != null, "computer tier loads: %s" % path)
		if tier == null:
			continue
		_check(not tiers_by_id.has(tier.id), "computer tier id is unique: %s" % tier.id)
		tiers_by_id[tier.id] = tier

	_check(tiers_by_id.size() > 0, "the computer tier catalog is not empty")
	var sold: int = 0
	for path: String in _collect_tres_files_in(SHOP_DIR):
		var item: ShopItemData = _load_shop_item(path)
		_check(item != null, "shop item loads: %s" % path)
		if item == null or item.category != CATEGORY_COMPUTER:
			continue
		sold += 1
		_check(
			tiers_by_id.has(item.id),
			"the Ntronix computer '%s' is a computer tier id (%s)" % [item.id, path]
		)
		if not tiers_by_id.has(item.id):
			continue
		var tier: ComputerTierData = tiers_by_id[item.id]
		_check(
			item.display_name == tier.display_name,
			"shop and tier share the name of '%s': shop '%s' vs tier '%s'"
				% [item.id, item.display_name, tier.display_name]
		)
	_check(
		sold == tiers_by_id.size(),
		"every computer tier is sold at Ntronix (%d sold, %d tiers)" % [sold, tiers_by_id.size()]
	)


func _load_shop_item(path: String) -> ShopItemData:
	var res: Resource = load(path)
	_check(res != null and res.get_script() == ShopItemDataScript, "shop item schema: %s" % path)
	return res as ShopItemData


func _load_computer_tier(path: String) -> ComputerTierData:
	var res: Resource = load(path)
	_check(res != null and res.get_script() == ComputerTierDataScript, "computer tier schema: %s" % path)
	return res as ComputerTierData


## One display name per employee archetype: the balance catalog is the one the HUD shows,
## so the character recipe that renders the same employee repeats it (A29-005).
func _validate_employee_names() -> void:
	var archetypes_by_id: Dictionary = {}
	for path: String in _collect_tres_files_in(EMPLOYEE_ARCHETYPES_DIR):
		var archetype: EmployeeArchetypeData = _load_employee_archetype(path)
		_check(archetype != null, "employee archetype loads: %s" % path)
		if archetype == null:
			continue
		archetypes_by_id[archetype.id] = archetype

	var recipes: int = 0
	for path: String in _collect_tres_files_in(EMPLOYEE_RECIPES_DIR):
		var recipe: EmployeeCharacterRecipeData = _load_employee_recipe(path)
		_check(recipe != null, "employee recipe loads: %s" % path)
		if recipe == null:
			continue
		recipes += 1
		_check(
			archetypes_by_id.has(recipe.archetype_id),
			"employee recipe '%s' matches a balance archetype (%s)" % [recipe.archetype_id, path]
		)
		if not archetypes_by_id.has(recipe.archetype_id):
			continue
		var archetype: EmployeeArchetypeData = archetypes_by_id[recipe.archetype_id]
		_check(
			recipe.display_name == archetype.display_name,
			"employee recipe and balance archetype share the name of '%s': '%s' vs '%s'"
				% [recipe.archetype_id, recipe.display_name, archetype.display_name]
		)
	_check(
		recipes == archetypes_by_id.size(),
		"every balance archetype has one character recipe (%d recipes, %d archetypes)"
			% [recipes, archetypes_by_id.size()]
	)


func _load_employee_archetype(path: String) -> EmployeeArchetypeData:
	var res: Resource = load(path)
	_check(res != null and res.get_script() == EmployeeArchetypeDataScript, "archetype schema: %s" % path)
	return res as EmployeeArchetypeData


func _load_employee_recipe(path: String) -> EmployeeCharacterRecipeData:
	var res: Resource = load(path)
	_check(res != null and res.get_script() == EmployeeRecipeDataScript, "recipe schema: %s" % path)
	return res as EmployeeCharacterRecipeData


## Returns `[path, text]` for every player-facing string of the authored resources.
func _player_strings(files: Array[String]) -> Array:
	var entries: Array = []
	for path: String in files:
		var source: String = FileAccess.get_file_as_string(path)
		_check(not source.is_empty(), "authored resource is readable: %s" % path)
		for match_result: RegExMatch in _string_regex.search_all(source):
			var text: String = match_result.get_string(1).replace("\\n", " ").strip_edges()
			if text.is_empty() or text.begins_with("res://"):
				continue
			entries.append([path, text])
	return entries


## Consumes the whitelist entry for `<path>|<term>` when it exists.
func _consume_whitelist(path: String, term: String) -> bool:
	var key: String = "%s|%s" % [path, term.to_lower()]
	if not WHITELIST.has(key):
		return false
	_whitelist_hits[key] = true
	return true


## Returns every spelling of [param canonical] found in [param text], case-insensitive.
func _find_spellings(text: String, canonical: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var regex := RegEx.new()
	var err: Error = regex.compile(
		"(?i)(?<![\\p{L}\\p{N}_])" + _escape_regex(canonical) + "(?![\\p{L}\\p{N}_])"
	)
	if err != OK:
		_check(false, "spelling regex compiles for '%s'" % canonical)
		return found
	for match_result: RegExMatch in regex.search_all(text):
		found.append(match_result.get_string())
	return found


func _contains_word(text: String, term: String) -> bool:
	var regex := RegEx.new()
	var escaped: String = _escape_regex(term).replace("\\ ", "\\s+")
	var err: Error = regex.compile("(?i)(?:^|[^\\p{L}\\p{N}_])" + escaped + "(?:$|[^\\p{L}\\p{N}_])")
	_check(err == OK, "term regex compiles for '%s'" % term)
	if err != OK:
		return false
	return regex.search(text) != null


func _escape_regex(text: String) -> String:
	var escaped: String = text.replace("\\", "\\\\")
	for symbol: String in ["^", "$", ".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|", "/"]:
		escaped = escaped.replace(symbol, "\\" + symbol)
	return escaped


func _collect_tres_files() -> Array[String]:
	var paths: Array[String] = []
	for root: String in CONTENT_ROOTS:
		paths.append_array(_collect_tres_files_in(root))
	return paths


func _collect_tres_files_in(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	_check(dir != null, "content directory opens: %s" % dir_path)
	if dir == null:
		return paths

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		var child: String = "%s/%s" % [dir_path, entry]
		if dir.current_is_dir():
			if not entry.begins_with("."):
				paths.append_array(_collect_tres_files_in(child))
		elif entry.ends_with(".tres"):
			paths.append(child)
		entry = dir.get_next()
	dir.list_dir_end()
	paths.sort()
	return paths


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
