class_name AserradorMeeting
extends RefCounted
## One El Aserrador meeting for a single contract (#121).
##
## The module picks the phrases from the approved bank, exposes the lines the
## view must display, records one hit or miss per phrase and commits every
## consequence once, at [method close]. It never reads input or draws anything.
##
## Phrase effects come from the typed bank (`affected_condition`,
## `favorable_delta`, `unfavorable_delta`): a hit applies the favorable delta and
## a miss applies the unfavorable one, always to the meeting's contract only.
## Acquisition and recovery failures lose the contract (ASE-019, OQ-51). A
## recovery meeting resolves its late contract through
## [method ContractsState.deliver_recovered] with the outcome's payout and esteem
## (CON-021, OQ-10); a scope change negotiation and a daily meeting never lose
## it, and the scope change outcome itself belongs to #163.
##
## A normal meeting is 3 phrases of 8 s; a recovery meeting is 5 phrases of 5 s.
## [AserradorRules] owns those numbers and the result classification.

## Emitted once, at [method close], after every consequence was applied.
signal meeting_resolved(meeting_id: StringName, result: StringName, hits: int, misses: int)

## Approved R5 phrase bank. Tests may inject another typed bank.
const DEFAULT_PHRASE_BANK: AserradorPhraseBankData = preload(
	"res://game/content/aserrador/aserrador_phrases.tres"
)
const WARNING_PREFIX: String = "AserradorMeeting"
const EMPTY_ID: StringName = &""
## Contexts that commit the bank deltas of each phrase.
const EFFECT_CONTEXTS: Array[StringName] = [
	AserradorRules.CONTEXT_ACQUISITION,
	AserradorRules.CONTEXT_RECOVERY,
	AserradorRules.CONTEXT_DAILY,
]
## Contexts where a failed meeting loses the contract.
const LOST_ON_FAILURE_CONTEXTS: Array[StringName] = [
	AserradorRules.CONTEXT_ACQUISITION,
	AserradorRules.CONTEXT_RECOVERY,
]
## A meeting only starts on a contract that was already accepted.
const MEETING_STATUSES: Array[StringName] = [
	ContractsState.STATUS_ACTIVE,
	ContractsState.STATUS_READY,
	ContractsState.STATUS_LATE,
]

var _contracts: ContractsState = null
var _phrase_bank: AserradorPhraseBankData = null
var _rules: AserradorRules = null
var _economy: Object = null
var _phrases: Array[AserradorPhraseData] = []
var _results: Dictionary[int, bool] = {}
var _meeting_id: StringName = EMPTY_ID
var _contract_id: StringName = EMPTY_ID
var _extra_contract_ids: Array[StringName] = []
var _context: StringName = &""
var _result: StringName = AserradorRules.RESULT_NONE
var _recovery_settled: bool = false
var _hits: int = 0
var _misses: int = 0
var _is_active: bool = false


## [param phrase_bank] defaults to the approved content bank. [param rules] is
## optional and defaults to a fresh [AserradorRules]. [param economy] is the money
## collaborator used to pay a recovery delivery; null only rejects a recovery.
func _init(
	contracts: ContractsState,
	phrase_bank: AserradorPhraseBankData = DEFAULT_PHRASE_BANK,
	rules: AserradorRules = null,
	economy: Object = null,
) -> void:
	_contracts = contracts
	_phrase_bank = phrase_bank
	_rules = rules if rules != null else AserradorRules.new()
	_economy = economy


## True when the collaborators needed to run a meeting are present.
func is_configured() -> bool:
	return _contracts != null and _phrase_bank != null and _rules != null and _rules.is_configured()


func is_active() -> bool:
	return _is_active


func get_meeting_id() -> StringName:
	return _meeting_id


func get_contract_id() -> StringName:
	return _contract_id


func get_context() -> StringName:
	return _context


## Phrases this meeting presents, after selecting them from the bank.
func get_phrase_count() -> int:
	return _phrases.size()


func get_seconds_per_phrase() -> float:
	return 0.0 if _context == &"" else _rules.get_seconds_per_phrase(_context)


## Base seconds for phrase [param index] from the X-D4 word-length tier rule
## (before attribute bonuses and state modifiers).
func get_phrase_seconds(index: int) -> float:
	if _context == &"" or index < 0 or index >= _phrases.size():
		return 0.0
	var phrase: AserradorPhraseData = _phrases[index]
	var length: int = phrase.word_length if phrase.word_length > 0 else phrase.keyword.length()
	return _rules.get_seconds_for_phrase(_context, length)


## Lines for `presentation_sawing.start_meeting`, in phrase order. The view only
## shows them; it computes no result.
func get_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for phrase: AserradorPhraseData in _phrases:
		lines.append({
			"speaker": phrase.speaker,
			"text": phrase.text,
			"word": phrase.keyword,
			"blurt": phrase.blurt,
			"failure_response": phrase.failure_response,
		})
	return lines


## Phrase at [param index], or null when the meeting has not started or the index
## is outside the selected phrases.
func get_phrase(index: int) -> AserradorPhraseData:
	if index < 0 or index >= _phrases.size():
		return null
	return _phrases[index]


## Opens a meeting for [param contract_id] and [param context].
##
## [param seed] rotates the starting phrase inside the bank entries of that
## context, so the same seed always presents the same lines. Returns false,
## without opening, for an empty id, an unknown context, a contract that is not
## accepted or a bank without enough phrases for the context.
##
## [param also_contract_ids] lists further accepted contracts that take the same
## phrase consequences: the one team daily covers every pending project. Unknown,
## closed or repeated ids are ignored.
func start(
	meeting_id: StringName,
	contract_id: StringName,
	context: StringName,
	seed: int = 0,
	also_contract_ids: Array[StringName] = [],
) -> bool:
	if not is_configured():
		push_warning("%s: the meeting needs contracts and a phrase bank" % WARNING_PREFIX)
		return false
	if _is_active:
		push_warning("%s: a meeting is already active" % WARNING_PREFIX)
		return false
	var internal_daily := context == AserradorRules.CONTEXT_DAILY and contract_id == EMPTY_ID
	if meeting_id == EMPTY_ID or (contract_id == EMPTY_ID and not internal_daily):
		push_warning("%s: meeting and contract ids cannot be empty" % WARNING_PREFIX)
		return false
	if not _rules.is_known_context(context):
		push_warning("%s: unknown context '%s'" % [WARNING_PREFIX, context])
		return false
	if not internal_daily and not _contracts.has_contract(contract_id):
		push_warning("%s: unknown contract '%s'" % [WARNING_PREFIX, contract_id])
		return false
	var status := StringName(_contracts.get_status(contract_id))
	var scheduled_acquisition := context == AserradorRules.CONTEXT_ACQUISITION \
			and status == ContractsState.STATUS_NEGOTIATION
	if not internal_daily and not scheduled_acquisition and not (status in MEETING_STATUSES):
		push_warning("%s: contract '%s' is not active, ready or late" % [WARNING_PREFIX, contract_id])
		return false
	var selected: Array[AserradorPhraseData] = _select_phrases(context, seed)
	if selected.is_empty():
		return false

	_meeting_id = meeting_id
	_contract_id = contract_id
	_extra_contract_ids = _eligible_extras(contract_id, also_contract_ids)
	_context = context
	_phrases = selected
	_results.clear()
	_result = AserradorRules.RESULT_NONE
	_recovery_settled = false
	_hits = 0
	_misses = 0
	_is_active = true
	return true


## Records the result of phrase [param index]. Every index resolves once; a
## repeated or out-of-range index is rejected. Unresolved phrases count as
## misses when [method close] commits the meeting.
func resolve_phrase(index: int, hit: bool) -> bool:
	if not _is_active or index < 0 or index >= _phrases.size() or _results.has(index):
		return false
	_results[index] = hit
	return true


## Closes the meeting, classifies it and applies every phrase consequence once.
##
## Returns the result: [constant AserradorRules.RESULT_PERFECT],
## [constant AserradorRules.RESULT_PARTIAL] or
## [constant AserradorRules.RESULT_FAILED]. Closing an already closed meeting
## applies nothing and returns the same result.
func close(day: int = -1) -> StringName:
	if not _is_active:
		return _result
	var counted_hits: int = 0
	for index: int in _phrases.size():
		if bool(_results.get(index, false)):
			counted_hits += 1
	_hits = counted_hits
	_misses = _phrases.size() - counted_hits
	_result = _rules.get_result(_context, _hits)
	var scheduled := _context == AserradorRules.CONTEXT_ACQUISITION \
			and _contracts.get_status(_contract_id) == ContractsState.STATUS_NEGOTIATION
	if _context == AserradorRules.CONTEXT_RECOVERY:
		# The project's work is already done; added work would only block its delivery.
		_apply_phrase_effects(true)
		_recovery_settled = _contracts.deliver_recovered(_contract_id, _economy, _result)
		if not _recovery_settled and _result == AserradorRules.RESULT_FAILED:
			# Not late with its work done any more: a failed recovery loses the
			# contract wherever it stands, as it did before the recovery payout.
			_recovery_settled = _contracts.mark_lost(_contract_id)
	elif scheduled:
		if _result == AserradorRules.RESULT_FAILED:
			_contracts.mark_lost(_contract_id)
		elif _contracts.open_project(_contract_id, day if day >= 1 else 1):
			_apply_phrase_effects()
	else:
		if _contract_id != EMPTY_ID and EFFECT_CONTEXTS.has(_context):
			_apply_phrase_effects()
		if _result == AserradorRules.RESULT_FAILED and LOST_ON_FAILURE_CONTEXTS.has(_context):
			_contracts.mark_lost(_contract_id)
	_is_active = false
	meeting_resolved.emit(_meeting_id, _result, _hits, _misses)
	return _result


## Stops the meeting without applying any phrase consequence.
func cancel() -> bool:
	if not _is_active:
		return false
	_is_active = false
	_result = AserradorRules.RESULT_NONE
	_hits = 0
	_misses = 0
	return true


## Hits counted at the last [method close], 0 before it.
func get_hits() -> int:
	return _hits


## Misses counted at the last [method close], 0 before it.
func get_misses() -> int:
	return _misses


## True when the last recovery meeting changed its contract: paid and delivered,
## or lost. False when the settlement was refused (the contract is not late with
## its work done, or the economy rejected the credit) and the contract is as it was.
func was_recovery_settled() -> bool:
	return _recovery_settled


func get_result() -> StringName:
	return _result


func _select_phrases(context: StringName, seed: int) -> Array[AserradorPhraseData]:
	var available: Array[AserradorPhraseData] = []
	for phrase: AserradorPhraseData in _phrase_bank.phrases:
		if phrase != null and phrase.meeting_subcontext == context and not phrase.keyword.is_empty():
			available.append(phrase)
	var count: int = _rules.get_phrase_count(context)
	if count <= 0 or available.size() < count:
		push_warning("%s: the bank has %d phrases for '%s' and the meeting needs %d" % [
			WARNING_PREFIX, available.size(), context, count,
		])
		return []
	var start_index: int = posmod(seed, available.size())
	var selected: Array[AserradorPhraseData] = []
	for offset: int in count:
		selected.append(available[(start_index + offset) % available.size()])
	return selected


func _eligible_extras(primary: StringName, candidates: Array[StringName]) -> Array[StringName]:
	var extras: Array[StringName] = []
	for id: StringName in candidates:
		if id != primary and id != EMPTY_ID and not extras.has(id) \
				and _contracts.has_contract(id) \
				and StringName(_contracts.get_status(id)) in MEETING_STATUSES:
			extras.append(id)
	return extras


func _apply_phrase_effects(skip_work: bool = false) -> void:
	for index: int in _phrases.size():
		var phrase: AserradorPhraseData = _phrases[index]
		if skip_work and phrase.affected_condition == &"work_units":
			continue
		var hit: bool = bool(_results.get(index, false))
		var delta: float = phrase.favorable_delta if hit else phrase.unfavorable_delta
		_contracts.apply_negotiated_change(_contract_id, phrase.affected_condition, delta)
		for extra: StringName in _extra_contract_ids:
			_contracts.apply_negotiated_change(extra, phrase.affected_condition, delta)
