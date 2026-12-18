extends RefCounted

const INTRO: ContractData = preload("res://game/content/contracts/freelancer/intro_contract.tres")
const CHARACTERS: CharactersCatalogData = preload("res://game/content/characters/characters_catalog.tres")
const COMPUTERS: Array[ComputerTierData] = [
	preload("res://game/content/balance/computers/computer_tier_1_basic_laptop.tres"),
	preload("res://game/content/balance/computers/computer_tier_2_desktop.tres"),
	preload("res://game/content/balance/computers/computer_tier_3_workstation.tres"),
	preload("res://game/content/balance/computers/computer_tier_4_high_end_tower.tres"),
]
## Tunable balance resources are loaded when asked, not preloaded as constants: GDScript folds
## constant resources at compile time, which would freeze a designer's edit of the .tres.
const VIBECODING_PATH := "res://game/content/balance/vibecoding_config.tres"
const CONTRACT_RULES_PATH := "res://game/content/balance/contract_rules.tres"
const WELLBEING_RATES_PATH := "res://game/content/balance/wellbeing_rates.tres"
const STREAK: StreakConfigData = preload("res://game/content/balance/leisure/streak_config.tres")
const PHRASES: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")
const VOCABULARY: DifficultyVocabularyTableData = preload("res://game/content/aserrador/difficulty_vocabulary_table.tres")
const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
const TOOLS: Array[ToolTierData] = [
	preload("res://game/content/balance/tools/tool_tier_0_contingency.tres"),
	preload("res://game/content/balance/tools/tool_tier_1_optical_studio.tres"),
	preload("res://game/content/balance/tools/tool_tier_2_openvibe.tres"),
	preload("res://game/content/balance/tools/tool_tier_3_vibex.tres"),
	preload("res://game/content/balance/tools/tool_tier_4_pointer_clawd.tres"),
]

var _contracts: Dictionary[StringName, ContractData] = {}
var _clients: Dictionary[StringName, ClientProfileData] = {}


func _init() -> void:
	for stage: StringName in STAGES:
		var directory := "res://game/content/contracts/%s/" % stage
		var files := ResourceLoader.list_directory(directory)
		files.sort()
		for file: String in files:
			if file.ends_with(".tres"):
				var data := load(directory + file) as ContractData
				_contracts[data.id] = data
	for client: ClientProfileData in CHARACTERS.clients:
		_clients[client.id] = client


func get_contract(id: StringName) -> ContractData:
	# OfferBoard embeds the original catalog id in each generated id.
	var fields := String(id).split(":")
	var template_id := StringName(fields[1]) if fields.size() == 4 else id
	return _contracts.get(template_id)


func client_name(id: StringName) -> String:
	return _clients[id].display_name


func get_client(id: StringName) -> ClientProfileData:
	return _clients.get(id)


func clients_for_stage(stage: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for client: ClientProfileData in CHARACTERS.clients:
		if STAGES.find(client.stage_min) > STAGES.find(stage):
			continue
		var catalog: Array[Dictionary] = []
		for id: StringName in client.contract_ids:
			var data := get_contract(id)
			if data != null and not data.is_intro and data.stage == stage:
				catalog.append(offer_definition(data))
		if not catalog.is_empty():
			entries.append({
				"id": client.id,
				"display_name": client.display_name,
				"esteem": client.initial_esteem,
				"conditions": {"note": client.conditions_note},
				"availability": [],
				"catalog": catalog,
			})
	return entries


func offer_definition(data: ContractData) -> Dictionary:
	return {
		"id": data.id,
		"client_id": data.client_id,
		"agreed_price": data.base_price,
		"deadline_days": data.deadline_days,
		"work_required": float(data.work_units),
		"client_esteem": float(_clients[data.client_id].initial_esteem),
		"difficulty": data.difficulty,
		"quality_expected": clampf(data.expected_quality, 0.0, 100.0),
	}


## Lines of an acquisition meeting for a contract of [param difficulty], in
## catalog order, as `start_meeting` reads them (presentation_sawing.md). The
## phrases inside the vocabulary band of that difficulty come first (ASE-014).
## The provisional bank has no acquisition phrase for some bands (difficulty 4),
## so an empty band falls back to every acquisition phrase.
func acquisition_lines(difficulty: int) -> Array[Dictionary]:
	var band: DifficultyVocabularyTierData = null
	for tier: DifficultyVocabularyTierData in VOCABULARY.tiers:
		if tier.contract_difficulty == difficulty:
			band = tier
	var all_lines: Array[Dictionary] = []
	var band_lines: Array[Dictionary] = []
	for phrase: AserradorPhraseData in PHRASES.phrases:
		if phrase.meeting_subcontext != &"acquisition":
			continue
		var line := {"speaker": phrase.speaker, "text": phrase.text, "word": phrase.keyword, "blurt": phrase.blurt, "failure_response": phrase.failure_response}
		all_lines.append(line)
		if band != null and _in_band(phrase, band):
			band_lines.append(line)
	return band_lines if not band_lines.is_empty() else all_lines


static func _in_band(phrase: AserradorPhraseData, band: DifficultyVocabularyTierData) -> bool:
	return phrase.vocabulary_level >= band.min_vocabulary_level \
		and phrase.vocabulary_level <= band.max_vocabulary_level \
		and phrase.word_length >= band.min_word_length \
		and phrase.word_length <= band.max_word_length


func vibecoding_config() -> Dictionary:
	var tunables := _load_tunables(VIBECODING_PATH, VibecodingConfigData.new()) as VibecodingConfigData
	var factors: Dictionary[StringName, float] = {}
	var zone_factors: Dictionary[StringName, float] = {}
	var team_factors: Dictionary[int, float] = {}
	for tool: ToolTierData in TOOLS:
		factors[StringName(str(tool.tier))] = tool.work_factor
		zone_factors[StringName(str(tool.tier))] = tool.zone_factor
	for computer: ComputerTierData in COMPUTERS:
		team_factors[computer.tier] = computer.equipment_factor
	# OQ-18, OQ-26 and OQ-52: every tunable lives in vibecoding_config.tres (ECO-018); the
	# tool, zone and team factors come from their tier resources.
	return {
		"zone_ratio": tunables.zone_ratio,
		"min_zone_ratio": tunables.min_zone_ratio,
		"base_crossing_seconds": tunables.base_crossing_seconds,
		"speed_factor": tunables.speed_factor,
		"min_crossing_seconds": tunables.min_crossing_seconds,
		"zone_shrink_factor": tunables.zone_shrink_factor,
		# The introduction contract teaches the bar: no ramp (BAL-D2).
		"flat_contract_ids": [INTRO.id],
		"hit_work_units": tunables.hit_work_units,
		"tool_factors": factors,
		# VIB-019: a higher tool tier widens the zone (PROVISIONAL, R5).
		"zone_factors": zone_factors,
		"team_factors": team_factors,
		# 19_state_modifiers.md, section 4. Stress and sleep zone penalties live
		# in StateModifiers.
		"zone_jump_distance": tunables.zone_jump_distance,
		"miss_quality_delta": tunables.miss_quality_delta,
		"miss_stress_delta": tunables.miss_stress_delta,
		"streak_threshold": STREAK.consecutive_hits_threshold,
		"streak_dopamine_bonus": STREAK.dopamine_bonus / 100.0,
	}


## Payout, quality and esteem rules for ContractsState (ECO-018). The caller adds its own
## entries, such as the sawing unlock day, on top.
func contract_rules_config() -> Dictionary:
	var rules := _load_tunables(CONTRACT_RULES_PATH, ContractRulesData.new()) as ContractRulesData
	return {
		"starting_quality": rules.starting_quality,
		"default_quality_expected": rules.default_quality_expected,
		"quality_tolerance": rules.quality_tolerance,
		"late_payout_ratio": rules.late_payout_ratio,
		"poor_quality_payout_ratio": rules.poor_quality_payout_ratio,
		"graded_payout_floor_ratio": rules.graded_payout_floor_ratio,
		"default_client_esteem": rules.default_client_esteem,
		"esteem_reward": rules.esteem_reward,
		"esteem_minor_penalty": rules.esteem_minor_penalty,
		"esteem_major_penalty": rules.esteem_major_penalty,
		"esteem_late_penalty": rules.esteem_late_penalty,
		"esteem_cancel_penalty": rules.esteem_cancel_penalty,
		"esteem_recovery_fail_penalty": rules.esteem_recovery_fail_penalty,
		"esteem_decline_delta": rules.esteem_decline_delta,
	}


func wellbeing_rates() -> WellbeingRatesData:
	return _load_tunables(WELLBEING_RATES_PATH, WellbeingRatesData.new()) as WellbeingRatesData


func shop_catalog() -> Array[ShopItemData]:
	var items: Array[ShopItemData] = []
	var directory := "res://game/content/balance/shop/"
	var files := ResourceLoader.list_directory(directory)
	files.sort()
	for file: String in files:
		if file.ends_with(".tres"):
			items.append(load(directory + file) as ShopItemData)
	return items


func phone_tiers() -> Array[PhoneTierData]:
	var tiers: Array[PhoneTierData] = []
	var directory := "res://game/content/balance/leisure/phones/"
	var files := ResourceLoader.list_directory(directory)
	files.sort()
	for file: String in files:
		if file.ends_with(".tres"):
			var tier := load(directory + file) as PhoneTierData
			if tier != null:
				tiers.append(tier)
	tiers.sort_custom(func(a: PhoneTierData, b: PhoneTierData) -> bool: return a.level < b.level)
	return tiers


## Loads a balance resource, falling back to the schema defaults (which equal the shipped
## values) so a broken edit to the .tres names the file instead of crashing SessionFlow.
static func _load_tunables(path: String, fallback: Resource) -> Resource:
	var loaded := load(path)
	if loaded == null or not is_instance_of(loaded, fallback.get_script()):
		push_error("SessionContent: cannot load balance resource %s; using built-in defaults" % path)
		return fallback
	return loaded
