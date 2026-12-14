extends SceneTree
## Headless data validation test for El Aserrador phrase difficulty bands and contract eligibility (#192).
##
## Covers:
## - ASE-014: every phrase records exact `word_length` (`keyword.length()`) and `vocabulary_level` (1..5),
##   and `difficulty_vocabulary_table.tres` binds each contract difficulty to that same vocabulary level
##   (strict, non-overlapping) with a monotonically non-decreasing word-length ramp.
##   Difficulty 5 averages at least 15 letters and at least 2.5 times difficulty 1.
## - ASE-015: every difficulty tier 1..5 matches at least 3 acquisition phrases.
## - CON-012: all 31 contracts across `freelancer/`, `startup/`, and `enterprise/` explicitly declare
##   `eligibility = &"none"`.
##
## Run with:
##   godot --headless --path . -s res://game/content/aserrador/tests/test_phrase_difficulty_and_eligibility.gd

const ContractDataScript: GDScript = preload("res://game/core/schemas/contracts/contract_data.gd")
const PhraseDataScript: GDScript = preload("res://game/core/schemas/aserrador/aserrador_phrase_data.gd")
const PhraseBankDataScript: GDScript = preload("res://game/core/schemas/aserrador/aserrador_phrase_bank_data.gd")
const TierDataScript: GDScript = preload("res://game/core/schemas/aserrador/difficulty_vocabulary_tier_data.gd")
const TableDataScript: GDScript = preload("res://game/core/schemas/aserrador/difficulty_vocabulary_table_data.gd")

const PHRASE_BANK_PATH: String = "res://game/content/aserrador/aserrador_phrases.tres"
const DIFFICULTY_TABLE_PATH: String = "res://game/content/aserrador/difficulty_vocabulary_table.tres"

const CONTRACT_STAGE_DIRS: Dictionary = {
	"freelancer": {
		"dir": "res://game/content/contracts/freelancer",
		"expected_count": 11,
	},
	"startup": {
		"dir": "res://game/content/contracts/startup",
		"expected_count": 12,
	},
	"enterprise": {
		"dir": "res://game/content/contracts/enterprise",
		"expected_count": 8,
	},
}

const EXPECTED_PHRASE_COUNT: int = 42
const MIN_ACQUISITION_PHRASES_PER_DIFFICULTY: int = 3
const EXPECTED_TOTAL_CONTRACTS: int = 31
const EXPECTED_DIFFICULTY_TIERS: int = 5
const MIN_VOCAB_LEVEL: int = 1
const MAX_VOCAB_LEVEL: int = 5
const ELIGIBILITY_NONE: StringName = &"none"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var bank: AserradorPhraseBankData = _validate_phrases()
	var tiers_by_difficulty: Dictionary = _validate_difficulty_table(bank)
	_validate_all_contract_eligibility(tiers_by_difficulty)

	if _failures == 0:
		print("PASS test_phrase_difficulty_and_eligibility")
	else:
		printerr("FAIL test_phrase_difficulty_and_eligibility: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _validate_phrases() -> AserradorPhraseBankData:
	var res: Resource = ResourceLoader.load(PHRASE_BANK_PATH)
	_check(res != null, "phrase bank resource loads: %s" % PHRASE_BANK_PATH)
	if res == null:
		return null
	_check(res.get_script() == PhraseBankDataScript, "phrase bank uses AserradorPhraseBankData schema")
	var bank: AserradorPhraseBankData = res as AserradorPhraseBankData
	_check(bank != null, "phrase bank casts to AserradorPhraseBankData")
	if bank == null:
		return null

	_check(
		bank.phrases.size() == EXPECTED_PHRASE_COUNT,
		"phrase bank has the expanded count (%d phrases; found %d)"
			% [EXPECTED_PHRASE_COUNT, bank.phrases.size()]
	)

	for phrase: AserradorPhraseData in bank.phrases:
		_check(phrase != null, "phrase entry is non-null")
		if phrase == null:
			continue
		_check(phrase.get_script() == PhraseDataScript, "phrase uses AserradorPhraseData schema: %s" % phrase.id)
		var expected_len: int = phrase.keyword.length()
		_check(expected_len >= 1, "phrase keyword is non-empty: %s" % phrase.id)
		_check(
			phrase.word_length == expected_len,
			"phrase word_length (%d) == keyword.length() (%d) for '%s': %s"
				% [phrase.word_length, expected_len, phrase.keyword, phrase.id]
		)
		_check(
			phrase.vocabulary_level >= MIN_VOCAB_LEVEL and phrase.vocabulary_level <= MAX_VOCAB_LEVEL,
			"phrase vocabulary_level (%d) in %d..%d: %s"
				% [phrase.vocabulary_level, MIN_VOCAB_LEVEL, MAX_VOCAB_LEVEL, phrase.id]
		)
		_check(
			not phrase.blurt.strip_edges().is_empty(),
			"phrase has non-empty contextual blurt (ASE-007 / T-530): %s" % phrase.id
		)
		var has_fail_resp: bool = "failure_response" in phrase and not str(phrase.get("failure_response")).strip_edges().is_empty()
		_check(
			has_fail_resp,
			"phrase has non-empty team-written failure_response (ASE-010 / T-530): %s" % phrase.id
		)

	return bank


func _validate_difficulty_table(bank: AserradorPhraseBankData) -> Dictionary:
	var tiers_by_difficulty: Dictionary = {}
	var res: Resource = ResourceLoader.load(DIFFICULTY_TABLE_PATH)
	_check(res != null, "difficulty vocabulary table loads: %s" % DIFFICULTY_TABLE_PATH)
	if res == null:
		return tiers_by_difficulty
	_check(res.get_script() == TableDataScript, "difficulty table uses DifficultyVocabularyTableData schema")
	var table: DifficultyVocabularyTableData = res as DifficultyVocabularyTableData
	_check(table != null, "difficulty table casts to DifficultyVocabularyTableData")
	if table == null:
		return tiers_by_difficulty

	_check(table.is_provisional, "difficulty vocabulary table is marked provisional")
	_check(
		table.tiers.size() == EXPECTED_DIFFICULTY_TIERS,
		"difficulty table defines %d tiers (found %d)" % [EXPECTED_DIFFICULTY_TIERS, table.tiers.size()]
	)

	var prev_tier: DifficultyVocabularyTierData = null
	var mean_vocab_by_difficulty: Dictionary = {}
	var mean_length_by_difficulty: Dictionary = {}

	for idx: int in range(table.tiers.size()):
		var tier: DifficultyVocabularyTierData = table.tiers[idx]
		_check(tier != null, "tier at index %d is non-null" % idx)
		if tier == null:
			continue
		_check(tier.get_script() == TierDataScript, "tier at index %d uses DifficultyVocabularyTierData schema" % idx)

		var expected_difficulty: int = idx + 1
		_check(
			tier.contract_difficulty == expected_difficulty,
			"tier %d has contract_difficulty == %d (found %d)" % [idx, expected_difficulty, tier.contract_difficulty]
		)
		_check(
			not tiers_by_difficulty.has(tier.contract_difficulty),
			"tier contract_difficulty %d is unique" % tier.contract_difficulty
		)
		tiers_by_difficulty[tier.contract_difficulty] = tier

		_check(
			tier.min_vocabulary_level >= MIN_VOCAB_LEVEL and tier.min_vocabulary_level <= MAX_VOCAB_LEVEL,
			"tier %d min_vocabulary_level (%d) in %d..%d"
				% [tier.contract_difficulty, tier.min_vocabulary_level, MIN_VOCAB_LEVEL, MAX_VOCAB_LEVEL]
		)
		_check(
			tier.max_vocabulary_level >= MIN_VOCAB_LEVEL and tier.max_vocabulary_level <= MAX_VOCAB_LEVEL,
			"tier %d max_vocabulary_level (%d) in %d..%d"
				% [tier.contract_difficulty, tier.max_vocabulary_level, MIN_VOCAB_LEVEL, MAX_VOCAB_LEVEL]
		)
		_check(
			tier.min_vocabulary_level <= tier.max_vocabulary_level,
			"tier %d min_vocabulary_level (%d) <= max_vocabulary_level (%d)"
				% [tier.contract_difficulty, tier.min_vocabulary_level, tier.max_vocabulary_level]
		)
		_check(
			tier.min_vocabulary_level == tier.contract_difficulty
				and tier.max_vocabulary_level == tier.contract_difficulty,
			"tier %d vocabulary band is exactly level %d (found %d..%d)"
				% [
					tier.contract_difficulty,
					tier.contract_difficulty,
					tier.min_vocabulary_level,
					tier.max_vocabulary_level,
				]
		)
		_check(
			tier.min_word_length >= 1 and tier.min_word_length <= tier.max_word_length,
			"tier %d word_length bounds valid (%d..%d)"
				% [tier.contract_difficulty, tier.min_word_length, tier.max_word_length]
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
		_check(
			not tier.notes.strip_edges().is_empty(),
			"tier %d has explanatory notes" % tier.contract_difficulty
		)

		if prev_tier != null:
			_check(
				prev_tier.min_vocabulary_level <= tier.min_vocabulary_level,
				"min_vocabulary_level is monotonically non-decreasing (diff %d: %d -> diff %d: %d)"
					% [
						prev_tier.contract_difficulty,
						prev_tier.min_vocabulary_level,
						tier.contract_difficulty,
						tier.min_vocabulary_level,
					]
			)
			_check(
				prev_tier.max_vocabulary_level <= tier.max_vocabulary_level,
				"max_vocabulary_level is monotonically non-decreasing (diff %d: %d -> diff %d: %d)"
					% [
						prev_tier.contract_difficulty,
						prev_tier.max_vocabulary_level,
						tier.contract_difficulty,
						tier.max_vocabulary_level,
					]
			)
			_check(
				prev_tier.min_word_length <= tier.min_word_length,
				"min_word_length is monotonically non-decreasing (diff %d: %d -> diff %d: %d)"
					% [
						prev_tier.contract_difficulty,
						prev_tier.min_word_length,
						tier.contract_difficulty,
						tier.min_word_length,
					]
			)
			_check(
				prev_tier.max_word_length <= tier.max_word_length,
				"max_word_length is monotonically non-decreasing (diff %d: %d -> diff %d: %d)"
					% [
						prev_tier.contract_difficulty,
						prev_tier.max_word_length,
						tier.contract_difficulty,
						tier.max_word_length,
					]
			)
		prev_tier = tier

		if bank != null:
			var matched_by_vocab: Array[AserradorPhraseData] = []
			var matched_full: Array[AserradorPhraseData] = []
			var acquisition_count: int = 0
			for phrase: AserradorPhraseData in bank.phrases:
				if phrase == null:
					continue
				var in_vocab: bool = (
					phrase.vocabulary_level >= tier.min_vocabulary_level
					and phrase.vocabulary_level <= tier.max_vocabulary_level
				)
				if in_vocab:
					matched_by_vocab.append(phrase)
					if phrase.word_length >= tier.min_word_length and phrase.word_length <= tier.max_word_length:
						matched_full.append(phrase)
						if phrase.meeting_subcontext == &"acquisition":
							acquisition_count += 1
			_check(
				acquisition_count >= MIN_ACQUISITION_PHRASES_PER_DIFFICULTY,
				"difficulty %d matches at least %d acquisition phrases (found %d)"
					% [tier.contract_difficulty, MIN_ACQUISITION_PHRASES_PER_DIFFICULTY, acquisition_count]
			)

			_check(
				matched_full.size() >= 1,
				"difficulty %d matches at least 1 phrase in aserrador_phrases.tres (found %d)"
					% [tier.contract_difficulty, matched_full.size()]
			)
			_check(
				matched_full.size() == matched_by_vocab.size(),
				"difficulty %d word_length bounds (%d..%d) cover all vocabulary-band phrases (%d/%d)"
					% [
						tier.contract_difficulty,
						tier.min_word_length,
						tier.max_word_length,
						matched_full.size(),
						matched_by_vocab.size(),
					]
			)

			if not matched_full.is_empty():
				var sum_vocab: float = 0.0
				var sum_len: float = 0.0
				for p: AserradorPhraseData in matched_full:
					sum_vocab += float(p.vocabulary_level)
					sum_len += float(p.word_length)
				mean_vocab_by_difficulty[tier.contract_difficulty] = sum_vocab / float(matched_full.size())
				mean_length_by_difficulty[tier.contract_difficulty] = sum_len / float(matched_full.size())

	if tiers_by_difficulty.has(1) and tiers_by_difficulty.has(5):
		var tier_1: DifficultyVocabularyTierData = tiers_by_difficulty[1] as DifficultyVocabularyTierData
		var tier_5: DifficultyVocabularyTierData = tiers_by_difficulty[5] as DifficultyVocabularyTierData
		_check(
			tier_5.min_vocabulary_level > tier_1.max_vocabulary_level,
			"difficulty 5 vocabulary band (%d..%d) is strictly higher than difficulty 1 (%d..%d)"
				% [
					tier_5.min_vocabulary_level,
					tier_5.max_vocabulary_level,
					tier_1.min_vocabulary_level,
					tier_1.max_vocabulary_level,
				]
		)

	if mean_vocab_by_difficulty.has(1) and mean_vocab_by_difficulty.has(5):
		var avg_v1: float = float(mean_vocab_by_difficulty[1])
		var avg_v5: float = float(mean_vocab_by_difficulty[5])
		_check(
			avg_v5 > avg_v1,
			"difficulty 5 average vocabulary_level (%.2f) > difficulty 1 (%.2f)" % [avg_v5, avg_v1]
		)
	if mean_length_by_difficulty.has(1) and mean_length_by_difficulty.has(5):
		var avg_l1: float = float(mean_length_by_difficulty[1])
		var avg_l5: float = float(mean_length_by_difficulty[5])
		_check(
			avg_l5 >= 15.0,
			"difficulty 5 average word_length (%.2f) >= 15.0" % avg_l5
		)
		_check(
			avg_l5 >= avg_l1 * 2.5,
			"difficulty 5 average word_length (%.2f) >= 2.5 * difficulty 1 (%.2f)" % [avg_l5, avg_l1]
		)

	return tiers_by_difficulty


func _validate_all_contract_eligibility(tiers_by_difficulty: Dictionary) -> void:
	var total_contracts: int = 0
	for stage_name: String in CONTRACT_STAGE_DIRS.keys():
		var cfg: Dictionary = CONTRACT_STAGE_DIRS[stage_name]
		var dir_path: String = String(cfg["dir"])
		var expected_count: int = int(cfg["expected_count"])
		var paths: Array[String] = _list_tres_paths(dir_path)
		_check(
			paths.size() == expected_count,
			"stage '%s' has %d contract .tres files (found %d)" % [stage_name, expected_count, paths.size()]
		)
		for path: String in paths:
			total_contracts += 1
			var res: Resource = ResourceLoader.load(path)
			_check(res != null, "contract resource loads: %s" % path)
			if res == null:
				continue
			_check(res.get_script() == ContractDataScript, "contract uses ContractData schema: %s" % path)
			var contract: ContractData = res as ContractData
			_check(contract != null, "contract casts to ContractData: %s" % path)
			if contract == null:
				continue

			_check(
				contract.eligibility == ELIGIBILITY_NONE,
				"contract eligibility is &'none' (CON-012): %s (got '%s')" % [contract.id, contract.eligibility]
			)
			_check(
				_file_declares_explicit_eligibility_none(path),
				"contract .tres explicitly declares 'eligibility = &\"none\"': %s" % path
			)
			_check(
				tiers_by_difficulty.has(contract.difficulty),
				"contract difficulty (%d) has a tier in difficulty_vocabulary_table.tres: %s"
					% [contract.difficulty, contract.id]
			)

	_check(
		total_contracts == EXPECTED_TOTAL_CONTRACTS,
		"validated all %d contracts across freelancer/startup/enterprise (found %d)"
			% [EXPECTED_TOTAL_CONTRACTS, total_contracts]
	)


func _file_declares_explicit_eligibility_none(res_path: String) -> bool:
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return false
	var content: String = file.get_as_text()
	file.close()
	for raw_line: String in content.split("\n"):
		if raw_line.strip_edges() == 'eligibility = &"none"':
			return true
	return false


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
