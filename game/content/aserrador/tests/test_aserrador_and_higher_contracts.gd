extends SceneTree
## Headless data validation test for El Aserrador phrases and Startup/Enterprise contracts (#147).
## Every contract difficulty 1..5 must match at least 3 acquisition phrases (ASE-015).
##
## Run with:
##   godot --headless --path . -s res://game/content/aserrador/tests/test_aserrador_and_higher_contracts.gd

const ContractDataScript: GDScript = preload("res://game/core/schemas/contracts/contract_data.gd")
const PhraseDataScript: GDScript = preload("res://game/core/schemas/aserrador/aserrador_phrase_data.gd")
const PhraseBankDataScript: GDScript = preload("res://game/core/schemas/aserrador/aserrador_phrase_bank_data.gd")

const PHRASE_BANK_PATH: String = "res://game/content/aserrador/aserrador_phrases.tres"
const DIFFICULTY_TABLE_PATH: String = "res://game/content/aserrador/difficulty_vocabulary_table.tres"
const MIN_ACQUISITION_PHRASES_PER_DIFFICULTY: int = 3
const EXPECTED_PHRASE_COUNT: int = 42
const STARTUP_DIR: String = "res://game/content/contracts/startup"
const ENTERPRISE_DIR: String = "res://game/content/contracts/enterprise"
const FREELANCER_DIR: String = "res://game/content/contracts/freelancer"

const STAGE_STARTUP: StringName = &"startup"
const STAGE_ENTERPRISE: StringName = &"enterprise"
const ELIGIBILITY_NONE: StringName = &"none"

const EXPECTED_STARTUP_COUNT: int = 12
const STARTUP_WORK_MIN: int = 200
const STARTUP_WORK_MAX: int = 900
const STARTUP_WORK_MEAN_MIN: float = 500.0
const STARTUP_WORK_MEAN_MAX: float = 600.0
const STARTUP_PRICE_PER_UNIT: int = 12
const STARTUP_DEADLINE_MIN: int = 3
const STARTUP_DEADLINE_MAX: int = 6
const STARTUP_DIFFICULTY_MIN: int = 1
const STARTUP_DIFFICULTY_MAX: int = 5

const EXPECTED_ENTERPRISE_COUNT: int = 8
const ENTERPRISE_WORK_MIN: int = 800
const ENTERPRISE_WORK_MAX: int = 4000
const ENTERPRISE_WORK_MEAN_MIN: float = 2200.0
const ENTERPRISE_WORK_MEAN_MAX: float = 2600.0
const ENTERPRISE_PRICE_PER_UNIT: int = 16
const ENTERPRISE_DEADLINE_MIN: int = 4
const ENTERPRISE_DEADLINE_MAX: int = 8
const ENTERPRISE_DIFFICULTY_MIN: int = 2
const ENTERPRISE_DIFFICULTY_MAX: int = 5

const MIN_PHRASES_PER_MEETING_TYPE: int = 3
const MIN_PHRASES_PER_SUBCONTEXT: int = 3
const MIN_RECOVERY_PHRASES: int = 5

const VALID_MEETING_TYPES: Array[StringName] = [&"project_meeting", &"daily"]
const VALID_SUBCONTEXTS: Array[StringName] = [&"acquisition", &"recovery", &"scope_change", &"daily"]
const VALID_CONDITIONS: Array[StringName] = [&"price", &"deadline", &"work_units", &"quality"]

const STARTUP_CLIENT_IDS: Array[StringName] = [
	&"client_valeria_montoya",
	&"client_sergio_benavides",
	&"client_paola_castaneda",
	&"client_esteban_quintero",
	&"client_marcela_duarte",
]
const ENTERPRISE_CLIENT_IDS: Array[StringName] = [
	&"client_ricardo_salazar",
	&"client_elena_villalobos",
	&"client_hector_cardenas",
]

## Mirrors presentation_sawing.gd accent-stripping table (ASE-013).
const ACCENT_MAP: Dictionary = {
	"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
	"à": "a", "è": "e", "ì": "i", "ò": "o", "ù": "u",
}
const UPPER_TO_LOWER_ES: Dictionary = {
	"Á": "á", "É": "é", "Í": "í", "Ó": "ó", "Ú": "ú", "Ü": "ü", "Ñ": "ñ",
}
const REGIONAL_STEREOTYPE_TERMS: PackedStringArray = [
	"paisa", "paisas", "rolo", "rolos", "costeno", "costenos", "pastuso", "pastusos",
	"caleno", "calenos", "valluno", "vallunos", "santandereano", "llanero", "opita",
	"boyacense", "cachaco", "cachacos", "chocoano", "tolimense", "barranquillero",
	"bogotano", "medellinense",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_validate_phrase_bank()
	_validate_acquisition_coverage()

	var global_contract_ids: Dictionary = _collect_existing_freelancer_ids()
	_validate_stage_contracts(
		STARTUP_DIR,
		"startup",
		STAGE_STARTUP,
		EXPECTED_STARTUP_COUNT,
		STARTUP_CLIENT_IDS,
		STARTUP_WORK_MIN,
		STARTUP_WORK_MAX,
		STARTUP_WORK_MEAN_MIN,
		STARTUP_WORK_MEAN_MAX,
		STARTUP_PRICE_PER_UNIT,
		STARTUP_DEADLINE_MIN,
		STARTUP_DEADLINE_MAX,
		STARTUP_DIFFICULTY_MIN,
		STARTUP_DIFFICULTY_MAX,
		global_contract_ids
	)
	_validate_stage_contracts(
		ENTERPRISE_DIR,
		"enterprise",
		STAGE_ENTERPRISE,
		EXPECTED_ENTERPRISE_COUNT,
		ENTERPRISE_CLIENT_IDS,
		ENTERPRISE_WORK_MIN,
		ENTERPRISE_WORK_MAX,
		ENTERPRISE_WORK_MEAN_MIN,
		ENTERPRISE_WORK_MEAN_MAX,
		ENTERPRISE_PRICE_PER_UNIT,
		ENTERPRISE_DEADLINE_MIN,
		ENTERPRISE_DEADLINE_MAX,
		ENTERPRISE_DIFFICULTY_MIN,
		ENTERPRISE_DIFFICULTY_MAX,
		global_contract_ids
	)

	if _failures == 0:
		print("PASS test_aserrador_and_higher_contracts")
	else:
		printerr("FAIL test_aserrador_and_higher_contracts: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _validate_phrase_bank() -> void:
	var res: Resource = ResourceLoader.load(PHRASE_BANK_PATH)
	_check(res != null, "phrase bank resource loads: %s" % PHRASE_BANK_PATH)
	if res == null:
		return
	_check(
		res.get_script() == PhraseBankDataScript,
		"phrase bank uses AserradorPhraseBankData schema"
	)
	var bank: AserradorPhraseBankData = res as AserradorPhraseBankData
	_check(bank != null, "phrase bank casts to AserradorPhraseBankData")
	if bank == null:
		return

	_check(bank.is_provisional, "phrase bank is marked provisional")
	_check(not bank.phrases.is_empty(), "phrase bank has phrases")
	_check(
		bank.phrases.size() == EXPECTED_PHRASE_COUNT,
		"phrase bank has %d phrases (found %d)" % [EXPECTED_PHRASE_COUNT, bank.phrases.size()]
	)

	# Explicit ASE-013 accent/case normalization smoke checks.
	var norm_ref: String = _normalize_keyword("días")
	_check(norm_ref == "dias", "normalization maps 'días' -> 'dias' (got '%s')" % norm_ref)
	for variant: String in ["dias", "DIAS", "DÍAS", "DíAs", "dIaS"]:
		_check(
			_normalize_keyword(variant) == norm_ref,
			"variant '%s' normalizes identically to 'días'" % variant
		)

	var seen_ids: Dictionary = {}
	var counts_by_meeting_type: Dictionary = {}
	var counts_by_subcontext: Dictionary = {}
	var accented_keyword_count: int = 0
	var has_gdd_five_days_reference: bool = false
	var has_extra_feature_price_reference: bool = false
	var has_ai_module_work_reference: bool = false

	for phrase: AserradorPhraseData in bank.phrases:
		_check(phrase != null, "phrase entry is non-null")
		if phrase == null:
			continue
		_check(
			phrase.get_script() == PhraseDataScript,
			"phrase uses AserradorPhraseData schema: %s" % phrase.id
		)
		_check(not String(phrase.id).is_empty(), "phrase id is non-empty")
		_check(not seen_ids.has(phrase.id), "phrase id is unique: %s" % phrase.id)
		seen_ids[phrase.id] = true

		_check(
			VALID_MEETING_TYPES.has(phrase.meeting_type),
			"phrase meeting_type '%s' is valid: %s" % [phrase.meeting_type, phrase.id]
		)
		_check(
			VALID_SUBCONTEXTS.has(phrase.meeting_subcontext),
			"phrase meeting_subcontext '%s' is valid: %s" % [phrase.meeting_subcontext, phrase.id]
		)
		if phrase.meeting_subcontext == &"daily":
			_check(
				phrase.meeting_type == &"daily",
				"daily subcontext uses meeting_type &'daily': %s" % phrase.id
			)
		else:
			_check(
				phrase.meeting_type == &"project_meeting",
				"non-daily subcontext uses meeting_type &'project_meeting': %s" % phrase.id
			)

		counts_by_meeting_type[phrase.meeting_type] = int(counts_by_meeting_type.get(phrase.meeting_type, 0)) + 1
		counts_by_subcontext[phrase.meeting_subcontext] = int(counts_by_subcontext.get(phrase.meeting_subcontext, 0)) + 1

		_check(not phrase.speaker.strip_edges().is_empty(), "phrase has speaker: %s" % phrase.id)
		var clean_text: String = phrase.text.strip_edges()
		_check(not clean_text.is_empty(), "phrase has text: %s" % phrase.id)
		_check(
			not clean_text.ends_with("…") and not clean_text.ends_with("..."),
			"phrase text omits trailing ellipsis (minigame appends it): %s" % phrase.id
		)
		_check(not phrase.blurt.strip_edges().is_empty(), "phrase has blurt: %s" % phrase.id)
		_check(not phrase.failure_response.strip_edges().is_empty(), "phrase has failure_response: %s" % phrase.id)

		_check(
			phrase.vocabulary_level >= 1 and phrase.vocabulary_level <= 5,
			"phrase vocabulary_level (%d) in 1..5: %s" % [phrase.vocabulary_level, phrase.id]
		)
		_check(
			VALID_CONDITIONS.has(phrase.affected_condition),
			"phrase affected_condition '%s' is valid: %s" % [phrase.affected_condition, phrase.id]
		)
		_check(phrase.favorable_delta != 0.0, "phrase favorable_delta is non-zero: %s" % phrase.id)
		_check(phrase.unfavorable_delta != 0.0, "phrase unfavorable_delta is non-zero: %s" % phrase.id)
		_check(
			phrase.favorable_delta * phrase.unfavorable_delta < 0.0,
			"phrase favorable_delta and unfavorable_delta have opposite signs: %s" % phrase.id
		)
		_check(
			not phrase.favorable_effect_label.strip_edges().is_empty(),
			"phrase has favorable_effect_label: %s" % phrase.id
		)
		_check(
			not phrase.unfavorable_effect_label.strip_edges().is_empty(),
			"phrase has unfavorable_effect_label: %s" % phrase.id
		)
		_check(phrase.is_provisional, "phrase is marked provisional: %s" % phrase.id)

		# Keyword validation: single word, Spanish letters only, accent/case normalization.
		var kw: String = phrase.keyword
		_check(not kw.is_empty(), "phrase keyword is non-empty: %s" % phrase.id)
		_check(kw == kw.strip_edges(), "phrase keyword has no surrounding spaces: %s" % phrase.id)
		_check(_is_spanish_letters_only(kw), "phrase keyword '%s' is single-word letters-only: %s" % [kw, phrase.id])

		var norm_kw: String = _normalize_keyword(kw)
		_check(norm_kw.length() == kw.length(), "normalized keyword preserves length: %s" % phrase.id)
		var upper_accented: String = kw.to_upper()
		var lower_unaccented: String = norm_kw
		var upper_unaccented: String = norm_kw.to_upper()
		_check(
			_normalize_keyword(upper_accented) == norm_kw
				and _normalize_keyword(lower_unaccented) == norm_kw
				and _normalize_keyword(upper_unaccented) == norm_kw,
			"accented/unaccented upper/lower variants match identically for '%s' (%s)" % [kw, phrase.id]
		)
		if kw.to_lower() != norm_kw:
			accented_keyword_count += 1

		# ASE-022 reference phrase checks.
		if (
			phrase.text == "El software estará listo dentro de cinco"
			and phrase.keyword == "días"
			and phrase.blurt == "mañana"
			and phrase.affected_condition == &"deadline"
			and phrase.favorable_delta > 0.0
			and phrase.unfavorable_delta < 0.0
		):
			has_gdd_five_days_reference = true
		if (
			phrase.affected_condition == &"price"
			and phrase.favorable_delta > 0.0
			and phrase.unfavorable_delta < 0.0
			and "extra" in phrase.text.to_lower()
		):
			has_extra_feature_price_reference = true
		if (
			phrase.affected_condition == &"work_units"
			and phrase.favorable_delta < 0.0
			and phrase.unfavorable_delta > 0.0
			and "inteligencia artificial" in phrase.text.to_lower()
		):
			has_ai_module_work_reference = true

		# Zero Colombian regional stereotypes check.
		_check_no_regional_stereotypes(
			"phrase %s" % phrase.id,
			"%s %s %s %s %s %s %s" % [
				phrase.speaker,
				phrase.text,
				phrase.keyword,
				phrase.blurt,
				phrase.failure_response,
				phrase.favorable_effect_label,
				phrase.unfavorable_effect_label,
			]
		)

	for mtype: StringName in VALID_MEETING_TYPES:
		var count: int = int(counts_by_meeting_type.get(mtype, 0))
		_check(
			count >= MIN_PHRASES_PER_MEETING_TYPE,
			"meeting_type '%s' has at least %d phrases (found %d)" % [mtype, MIN_PHRASES_PER_MEETING_TYPE, count]
		)
	for sub: StringName in VALID_SUBCONTEXTS:
		var count: int = int(counts_by_subcontext.get(sub, 0))
		var required: int = MIN_RECOVERY_PHRASES if sub == &"recovery" else MIN_PHRASES_PER_SUBCONTEXT
		_check(
			count >= required,
			"meeting_subcontext '%s' has at least %d phrases (found %d)" % [sub, required, count]
		)

	_check(accented_keyword_count >= 1, "phrase bank includes accented Spanish keywords (found %d)" % accented_keyword_count)
	_check(has_gdd_five_days_reference, "phrase bank includes ASE-022 reference phrase ('cinco días' / 'mañana')")
	_check(has_extra_feature_price_reference, "phrase bank includes ASE-022 extra-feature price phrase")
	_check(has_ai_module_work_reference, "phrase bank includes ASE-022 AI-module work-reduction phrase")


## Every contract difficulty in the vocabulary table must supply a full normal
## meeting (ASE-015: 3 phrases) of acquisition lines. Same filter as
## SessionContent.acquisition_lines.
func _validate_acquisition_coverage() -> void:
	var bank_res: Resource = ResourceLoader.load(PHRASE_BANK_PATH)
	var table_res: Resource = ResourceLoader.load(DIFFICULTY_TABLE_PATH)
	var bank: AserradorPhraseBankData = bank_res as AserradorPhraseBankData
	var table: DifficultyVocabularyTableData = table_res as DifficultyVocabularyTableData
	_check(bank != null and table != null, "phrase bank and difficulty table load for acquisition coverage")
	if bank == null or table == null:
		return
	_check(table.tiers.size() == 5, "difficulty table has 5 tiers for acquisition coverage (found %d)" % table.tiers.size())
	var mean_length_by_difficulty: Dictionary = {}
	for tier: DifficultyVocabularyTierData in table.tiers:
		if tier == null:
			_check(false, "difficulty tier is non-null")
			continue
		_check(
			tier.min_vocabulary_level == tier.contract_difficulty
				and tier.max_vocabulary_level == tier.contract_difficulty,
			"difficulty %d vocabulary band is exactly level %d (found %d..%d)"
				% [
					tier.contract_difficulty,
					tier.contract_difficulty,
					tier.min_vocabulary_level,
					tier.max_vocabulary_level,
				]
		)
		if tier.contract_difficulty == 4:
			_check(
				tier.min_word_length >= 11,
				"difficulty 4 min_word_length >= 11 (found %d)" % tier.min_word_length
			)
		if tier.contract_difficulty == 5:
			_check(
				tier.min_word_length >= 15,
				"difficulty 5 min_word_length >= 15 (found %d)" % tier.min_word_length
			)
			_check(
				tier.max_word_length >= 18,
				"difficulty 5 max_word_length >= 18 (found %d)" % tier.max_word_length
			)
		var count: int = 0
		var matched: int = 0
		var sum_len: float = 0.0
		for phrase: AserradorPhraseData in bank.phrases:
			if phrase == null:
				continue
			if phrase.vocabulary_level < tier.min_vocabulary_level or phrase.vocabulary_level > tier.max_vocabulary_level:
				continue
			var in_length: bool = (
				phrase.word_length >= tier.min_word_length and phrase.word_length <= tier.max_word_length
			)
			_check(
				in_length,
				"difficulty %d phrase '%s' length %d fits %d..%d"
					% [
						tier.contract_difficulty,
						phrase.id,
						phrase.word_length,
						tier.min_word_length,
						tier.max_word_length,
					]
			)
			if not in_length:
				continue
			matched += 1
			sum_len += float(phrase.word_length)
			if phrase.meeting_subcontext == &"acquisition":
				count += 1
		if matched > 0:
			mean_length_by_difficulty[tier.contract_difficulty] = sum_len / float(matched)
		_check(
			count >= MIN_ACQUISITION_PHRASES_PER_DIFFICULTY,
			"difficulty %d matches at least %d acquisition phrases (found %d)"
				% [tier.contract_difficulty, MIN_ACQUISITION_PHRASES_PER_DIFFICULTY, count]
		)
	if mean_length_by_difficulty.has(1) and mean_length_by_difficulty.has(5):
		var avg_l1: float = float(mean_length_by_difficulty[1])
		var avg_l5: float = float(mean_length_by_difficulty[5])
		_check(avg_l5 >= 15.0, "difficulty 5 average word_length (%.2f) >= 15.0" % avg_l5)
		_check(
			avg_l5 >= avg_l1 * 2.5,
			"difficulty 5 average word_length (%.2f) >= 2.5 * difficulty 1 (%.2f)" % [avg_l5, avg_l1]
		)


func _collect_existing_freelancer_ids() -> Dictionary:
	var ids: Dictionary = {}
	for path: String in _list_tres_paths(FREELANCER_DIR):
		var res: Resource = ResourceLoader.load(path)
		if res is ContractData:
			ids[(res as ContractData).id] = path
	return ids


func _validate_stage_contracts(
	dir_path: String,
	filename_prefix: String,
	expected_stage: StringName,
	expected_count: int,
	canonical_clients: Array[StringName],
	work_min: int,
	work_max: int,
	work_mean_min: float,
	work_mean_max: float,
	price_per_unit: int,
	deadline_min: int,
	deadline_max: int,
	difficulty_min: int,
	difficulty_max: int,
	global_contract_ids: Dictionary
) -> void:
	var paths: Array[String] = _list_tres_paths(dir_path)
	_check(
		paths.size() == expected_count,
		"expected %d %s contract .tres files, found %d" % [expected_count, filename_prefix, paths.size()]
	)

	var expected_paths: Array[String] = []
	for idx: int in range(1, expected_count + 1):
		expected_paths.append("%s/%s_%02d.tres" % [dir_path, filename_prefix, idx])
	_check(
		paths == expected_paths,
		"%s filenames match %s_01.tres .. %s_%02d.tres" % [filename_prefix, filename_prefix, filename_prefix, expected_count]
	)

	var total_work: int = 0
	var prices_by_client: Dictionary = {}

	for path: String in paths:
		var res: Resource = ResourceLoader.load(path)
		_check(res != null, "contract resource loads: %s" % path)
		if res == null:
			continue
		_check(
			res.get_script() == ContractDataScript,
			"contract uses ContractData schema: %s" % path
		)
		var contract: ContractData = res as ContractData
		_check(contract != null, "contract casts to ContractData: %s" % path)
		if contract == null:
			continue

		_check(not String(contract.id).is_empty(), "contract id is non-empty: %s" % path)
		_check(
			not global_contract_ids.has(contract.id),
			"contract id is globally unique: %s" % contract.id
		)
		global_contract_ids[contract.id] = path

		_check(
			canonical_clients.has(contract.client_id),
			"contract client_id '%s' is canonical for %s: %s" % [contract.client_id, filename_prefix, contract.id]
		)
		_check(contract.stage == expected_stage, "contract stage is %s: %s" % [expected_stage, contract.id])
		_check(not contract.is_intro, "higher-stage contract is not intro: %s" % contract.id)
		_check(not contract.title.strip_edges().is_empty(), "contract has title: %s" % contract.id)
		_check(not contract.description.strip_edges().is_empty(), "contract has description: %s" % contract.id)
		_check(
			"dashboard" in contract.title.to_lower() and "dashboard" in contract.description.to_lower(),
			"contract asks for a dashboard in title and description: %s" % contract.id
		)
		_check(
			contract.difficulty >= difficulty_min and contract.difficulty <= difficulty_max,
			"contract difficulty (%d) in %d..%d: %s" % [contract.difficulty, difficulty_min, difficulty_max, contract.id]
		)
		_check(
			contract.work_units >= work_min and contract.work_units <= work_max,
			"contract work_units (%d) in %d..%d: %s" % [contract.work_units, work_min, work_max, contract.id]
		)
		_check(contract.base_price >= 0, "contract base_price (%d) >= 0: %s" % [contract.base_price, contract.id])
		var expected_price: int = contract.work_units * price_per_unit
		_check(
			contract.base_price == expected_price,
			"contract base_price (%d) == work_units * %d (%d): %s"
				% [contract.base_price, price_per_unit, expected_price, contract.id]
		)
		_check(
			contract.deadline_days >= deadline_min and contract.deadline_days <= deadline_max,
			"contract deadline_days (%d) in %d..%d: %s" % [contract.deadline_days, deadline_min, deadline_max, contract.id]
		)
		_check(contract.eligibility == ELIGIBILITY_NONE, "contract eligibility is &'none': %s" % contract.id)
		_check(contract.is_provisional, "contract is marked provisional: %s" % contract.id)

		_check_no_regional_stereotypes(
			"contract %s" % contract.id,
			"%s %s" % [contract.title, contract.description]
		)

		total_work += contract.work_units
		var prices: Array = prices_by_client.get(contract.client_id, [])
		prices.append(contract.base_price)
		prices_by_client[contract.client_id] = prices

	if paths.size() > 0:
		var mean_work: float = float(total_work) / float(paths.size())
		_check(
			mean_work >= work_mean_min and mean_work <= work_mean_max,
			"%s mean work_units (%.1f) in %.1f..%.1f" % [filename_prefix, mean_work, work_mean_min, work_mean_max]
		)

	for client_id: StringName in canonical_clients:
		var prices: Array = prices_by_client.get(client_id, [])
		_check(
			prices.size() >= 2,
			"canonical %s client '%s' appears in at least 2 contracts (found %d)"
				% [filename_prefix, client_id, prices.size()]
		)
		for i: int in range(1, prices.size()):
			_check(
				int(prices[i]) > int(prices[i - 1]),
				"recurring %s client '%s' has strictly rising base_price (%d -> %d)"
					% [filename_prefix, client_id, int(prices[i - 1]), int(prices[i])]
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


func _lowercase_spanish(text: String) -> String:
	var lowered: String = text.to_lower()
	var out: String = ""
	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		out += String(UPPER_TO_LOWER_ES.get(ch, ch))
	return out


func _normalize_keyword(text: String) -> String:
	var lowered: String = _lowercase_spanish(text)
	var out: String = ""
	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		var mapped: String = String(ACCENT_MAP.get(ch, ch))
		if mapped == "ñ" or (mapped >= "a" and mapped <= "z"):
			out += mapped
	return out


func _is_spanish_letters_only(word: String) -> bool:
	if word.is_empty():
		return false
	var lowered: String = _lowercase_spanish(word)
	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		var mapped: String = String(ACCENT_MAP.get(ch, ch))
		if not (mapped == "ñ" or (mapped >= "a" and mapped <= "z")):
			return false
	return true


func _check_no_regional_stereotypes(label: String, text: String) -> void:
	var normalized: String = ""
	var lowered: String = _lowercase_spanish(text)
	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		var mapped: String = String(ACCENT_MAP.get(ch, ch))
		if mapped == "ñ":
			mapped = "n"
		if (mapped >= "a" and mapped <= "z"):
			normalized += mapped
		else:
			normalized += " "
	var tokens: PackedStringArray = normalized.split(" ", false)
	for term: String in REGIONAL_STEREOTYPE_TERMS:
		_check(
			not tokens.has(term),
			"%s contains no Colombian regional stereotype term ('%s')" % [label, term]
		)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
