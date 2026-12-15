class_name AserradorRules
extends RefCounted
## El Aserrador parameters, result classification and unlock for one save game
## (#121).
##
## The view never decides a meeting: it reports one hit or miss per phrase and
## this module classifies the result. The phrase count, the seconds per phrase
## and the hits needed to win are balance rules, so they live here and not in
## presentation.
##
## The unlock follows the approved provisional rule: El Aserrador becomes
## available with the sleep that ends day 3 (ASE-001, OQ-21). The app forwards
## the sleep day through [method on_sleep]; days before it start no meeting.

const CONTEXT_ACQUISITION: StringName = &"acquisition"
const CONTEXT_RECOVERY: StringName = &"recovery"
const CONTEXT_SCOPE_CHANGE: StringName = &"scope_change"
const CONTEXT_DAILY: StringName = &"daily"
const CONTEXTS: Array[StringName] = [
	CONTEXT_ACQUISITION, CONTEXT_RECOVERY, CONTEXT_SCOPE_CHANGE, CONTEXT_DAILY,
]

const RESULT_NONE: StringName = &""
const RESULT_PERFECT: StringName = &"perfect"
const RESULT_PARTIAL: StringName = &"partial"
const RESULT_FAILED: StringName = &"failed"

## GDD 1.1.0, Tabla 15 (ASE-015, ASE-016).
const NORMAL_PHRASE_COUNT: int = 3
const NORMAL_SECONDS_PER_PHRASE: float = 8.0
const NORMAL_MIN_HITS: int = 2
const RECOVERY_PHRASE_COUNT: int = 5
const RECOVERY_SECONDS_PER_PHRASE: float = 5.0
const RECOVERY_MIN_HITS: int = 3
## Word-length tier amendment to ASE-015 (X-D4, PROVISIONAL): words with more
## than 8 letters use the long-word tier (+2 s: 10 s normal, 7 s recovery) rather
## than a per-letter formula (#140).
const LONG_WORD_MIN_LENGTH: int = 9
const LONG_WORD_EXTRA_SECONDS: float = 2.0

const FIRST_DAY: int = 1
const DEFAULT_UNLOCK_DAY: int = 3
const DEFAULT_CONFIG: Dictionary = {
	"unlock_day": DEFAULT_UNLOCK_DAY,
}

const WARNING_PREFIX: String = "AserradorRules"
const SAVE_KEY_UNLOCKED: String = "unlocked"

var _config: Dictionary = {}
var _is_configured: bool = false
var _unlocked: bool = false


## [param config] accepts `unlock_day` (default 3).
func _init(config: Dictionary = {}) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_is_configured = int(_config["unlock_day"]) >= FIRST_DAY
	if not _is_configured:
		push_warning("%s: unlock_day must be at least %d" % [WARNING_PREFIX, FIRST_DAY])


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


## Day whose sleep unlocks El Aserrador.
func get_unlock_day() -> int:
	return int(_config["unlock_day"])


## True once the player slept on [member get_unlock_day] or later.
func is_aserrador_unlocked() -> bool:
	return _unlocked


## Processes the sleep that ends [param day]. Returns true only on the call that
## unlocks El Aserrador; later or earlier sleeps return false.
## S04 is the only unlock the live session uses. [method on_sleep] remains for
## older tests that still model the day-3 rule.
func unlock_from_cinematic() -> void:
	_unlocked = true


## Overwrites the unlock with [param unlocked]. A live session derives it from its
## RunMilestones (S04 seen) every time it loads, so the saved flag is only a cache:
## a v1.0.0 save set it on the first sleep, before S04 (T-543).
func sync_unlock(unlocked: bool) -> void:
	_unlocked = unlocked


func on_sleep(day: int) -> bool:
	if not _is_configured:
		push_warning("%s: cannot unlock with an invalid config" % WARNING_PREFIX)
		return false
	if day < FIRST_DAY:
		push_warning("%s: sleep day must be at least %d, got %d" % [WARNING_PREFIX, FIRST_DAY, day])
		return false
	if _unlocked or day < int(_config["unlock_day"]):
		return false
	_unlocked = true
	return true


# --- Save (core_save.md) ---


## Save provider. Only the unlock: the rest of the module is configuration.
func to_save() -> Dictionary:
	return {SAVE_KEY_UNLOCKED: _unlocked}


## Restores the unlock without waiting for the next sleep. Returns false and
## changes nothing for any other shape.
func from_save(data: Dictionary) -> bool:
	if data.size() != 1 or typeof(data.get(SAVE_KEY_UNLOCKED)) != TYPE_BOOL:
		push_warning("%s: save rejected, expected only the bool '%s'" % [WARNING_PREFIX, SAVE_KEY_UNLOCKED])
		return false
	_unlocked = data[SAVE_KEY_UNLOCKED]
	return true


func is_known_context(context: StringName) -> bool:
	return CONTEXTS.has(context)


## Phrases the meeting presents. Recovery uses 5; every other context uses the
## normal 3.
func get_phrase_count(context: StringName) -> int:
	if context == CONTEXT_RECOVERY:
		return RECOVERY_PHRASE_COUNT
	if is_known_context(context):
		return NORMAL_PHRASE_COUNT
	return _unknown_context(context)


## Seconds every phrase of [param context] gets on the clock.
func get_seconds_per_phrase(context: StringName) -> float:
	if context == CONTEXT_RECOVERY:
		return RECOVERY_SECONDS_PER_PHRASE
	if is_known_context(context):
		return NORMAL_SECONDS_PER_PHRASE
	return float(_unknown_context(context))


## Seconds allowed for one phrase of [param context] chosen from its word-length
## tier (X-D4, PROVISIONAL): base seconds for words up to 8 letters, +2 s for
## words over 8 letters (8 s / 10 s normal; 5 s / 7 s recovery).
func get_seconds_for_phrase(context: StringName, word_length: int) -> float:
	var base: float = get_seconds_per_phrase(context)
	if base <= 0.0:
		return 0.0
	if word_length >= LONG_WORD_MIN_LENGTH:
		return base + LONG_WORD_EXTRA_SECONDS
	return base


## Hits needed to win [param context].
func get_min_hits(context: StringName) -> int:
	if context == CONTEXT_RECOVERY:
		return RECOVERY_MIN_HITS
	if is_known_context(context):
		return NORMAL_MIN_HITS
	return _unknown_context(context)


## Hits that make [param context] perfect: every phrase.
func get_perfect_hits(context: StringName) -> int:
	return get_phrase_count(context)


## Classifies [param hits] in [param context]: perfect when every phrase was hit,
## partial when the win threshold was reached, failed otherwise. Hits above the
## phrase count never make a meeting better than perfect.
func get_result(context: StringName, hits: int) -> StringName:
	if not is_known_context(context):
		push_warning("%s: unknown context '%s'" % [WARNING_PREFIX, context])
		return RESULT_NONE
	var count: int = get_phrase_count(context)
	var counted: int = clampi(hits, 0, count)
	if count > 0 and counted >= count:
		return RESULT_PERFECT
	if counted >= get_min_hits(context):
		return RESULT_PARTIAL
	return RESULT_FAILED


func _unknown_context(context: StringName) -> int:
	push_warning("%s: unknown context '%s'" % [WARNING_PREFIX, context])
	return 0
