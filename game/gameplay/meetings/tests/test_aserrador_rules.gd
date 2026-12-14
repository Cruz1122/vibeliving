extends SceneTree
## Headless unit test for El Aserrador rules and unlock (#121).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/meetings/tests/test_aserrador_rules.gd

const RulesScript: GDScript = preload("res://game/gameplay/meetings/aserrador_rules.gd")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_unlock_follows_the_sleep_of_day_three()
	_test_late_sleep_still_unlocks()
	_test_unlock_day_can_be_injected()
	_test_normal_meeting_parameters()
	_test_recovery_meeting_parameters()
	_test_results_follow_the_hit_count()
	_test_unknown_context_is_rejected()
	_test_word_length_time_tier()

	if _failures == 0:
		print("PASS test_aserrador_rules")
	else:
		printerr("FAIL test_aserrador_rules: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_rules(config: Dictionary = {}) -> AserradorRules:
	return RulesScript.new(config)


func _test_unlock_follows_the_sleep_of_day_three() -> void:
	var rules: AserradorRules = _new_rules()

	_check(rules.is_configured(), "the default rules are valid")
	_check(rules.get_unlock_day() == 3, "the default unlock day is 3")
	_check(not rules.is_aserrador_unlocked(), "a new game starts locked")
	_check(not rules.on_sleep(1), "sleeping day 1 unlocks nothing")
	_check(not rules.on_sleep(2), "sleeping day 2 unlocks nothing")
	_check(not rules.is_aserrador_unlocked(), "El Aserrador is still locked after day 2")
	_check(rules.on_sleep(3), "sleeping day 3 unlocks El Aserrador")
	_check(rules.is_aserrador_unlocked(), "the unlock is tracked")
	_check(not rules.on_sleep(3), "a replayed sleep emits no second unlock")
	_check(not rules.on_sleep(4), "later sleeps keep the unlock state")


func _test_late_sleep_still_unlocks() -> void:
	var rules: AserradorRules = _new_rules()

	_check(not rules.is_aserrador_unlocked(), "a skipped sleep leaves the rules locked")
	_check(rules.on_sleep(5), "sleeping after the unlock day still unlocks once")
	_check(rules.is_aserrador_unlocked(), "the late unlock is tracked")


func _test_unlock_day_can_be_injected() -> void:
	var rules: AserradorRules = _new_rules({"unlock_day": 4})

	_check(not rules.on_sleep(3), "the injected unlock day is respected")
	_check(rules.on_sleep(4), "the injected day unlocks the meeting")

	var invalid: AserradorRules = _new_rules({"unlock_day": 0})
	_check(not invalid.is_configured(), "an unlock day below 1 is invalid")
	_check(not invalid.on_sleep(3), "invalid rules cannot unlock")


func _test_normal_meeting_parameters() -> void:
	var rules: AserradorRules = _new_rules()

	for context: StringName in [
		RulesScript.CONTEXT_ACQUISITION, RulesScript.CONTEXT_SCOPE_CHANGE, RulesScript.CONTEXT_DAILY,
	]:
		_check(rules.get_phrase_count(context) == 3, "%s presents 3 phrases" % context)
		_check(rules.get_seconds_per_phrase(context) == 8.0, "%s gives 8 seconds per phrase" % context)
		_check(rules.get_min_hits(context) == 2, "%s needs 2 hits to win" % context)
		_check(rules.get_perfect_hits(context) == 3, "%s is perfect with 3 hits" % context)


func _test_recovery_meeting_parameters() -> void:
	var rules: AserradorRules = _new_rules()
	var context: StringName = RulesScript.CONTEXT_RECOVERY

	_check(rules.get_phrase_count(context) == 5, "a recovery presents 5 phrases")
	_check(rules.get_seconds_per_phrase(context) == 5.0, "a recovery gives 5 seconds per phrase")
	_check(rules.get_min_hits(context) == 3, "a recovery needs 3 hits to win")
	_check(rules.get_perfect_hits(context) == 5, "a recovery is perfect with 5 hits")


func _test_results_follow_the_hit_count() -> void:
	var rules: AserradorRules = _new_rules()

	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 5) == RulesScript.RESULT_PERFECT, "5 recovery hits are perfect")
	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 3) == RulesScript.RESULT_PARTIAL, "3 recovery hits win partially")
	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 1) == RulesScript.RESULT_FAILED, "1 recovery hit fails")
	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 4) == RulesScript.RESULT_PARTIAL, "4 recovery hits are partial")
	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 2) == RulesScript.RESULT_FAILED, "2 recovery hits fail")
	_check(rules.get_result(RulesScript.CONTEXT_RECOVERY, 0) == RulesScript.RESULT_FAILED, "0 recovery hits fail")

	_check(rules.get_result(RulesScript.CONTEXT_ACQUISITION, 3) == RulesScript.RESULT_PERFECT, "3 normal hits are perfect")
	_check(rules.get_result(RulesScript.CONTEXT_ACQUISITION, 2) == RulesScript.RESULT_PARTIAL, "2 normal hits win")
	_check(rules.get_result(RulesScript.CONTEXT_ACQUISITION, 1) == RulesScript.RESULT_FAILED, "1 normal hit fails")
	_check(rules.get_result(RulesScript.CONTEXT_ACQUISITION, 99) == RulesScript.RESULT_PERFECT, "extra hits never exceed perfect")


func _test_unknown_context_is_rejected() -> void:
	var rules: AserradorRules = _new_rules()

	_check(not rules.is_known_context(&"unknown"), "an unknown context is not known")
	_check(rules.get_phrase_count(&"unknown") == 0, "an unknown context presents no phrases")
	_check(rules.get_seconds_per_phrase(&"unknown") == 0.0, "an unknown context gives no time")
	_check(rules.get_min_hits(&"unknown") == 0, "an unknown context needs no hits")
	_check(rules.get_result(&"unknown", 1) == RulesScript.RESULT_NONE, "an unknown context has no result")


## T-411 / X-D4: one per-phrase timer chosen from a word-length tier (8 s for <= 8
## letters, 10 s for > 8 letters in normal meetings; 5 s / 7 s in recovery), never
## a per-letter formula (#140).
func _test_word_length_time_tier() -> void:
	var rules: AserradorRules = _new_rules()
	_check(rules.has_method(&"get_seconds_for_phrase"), "AserradorRules exposes get_seconds_for_phrase")
	if not rules.has_method(&"get_seconds_for_phrase"):
		return
	for context: StringName in [
		RulesScript.CONTEXT_ACQUISITION, RulesScript.CONTEXT_SCOPE_CHANGE, RulesScript.CONTEXT_DAILY,
	]:
		_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", context, 4), 8.0), "%s 4-letter word gets 8.0 s" % context)
		_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", context, 8), 8.0), "%s 8-letter word stays in base tier (8.0 s)" % context)
		_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", context, 9), 10.0), "%s 9-letter word uses long tier (10.0 s)" % context)
		_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", context, 20), 10.0), "%s 20-letter word uses flat long tier (10.0 s, not per-letter)" % context)
	_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", RulesScript.CONTEXT_RECOVERY, 8), 5.0), "recovery 8-letter word gets 5.0 s")
	_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", RulesScript.CONTEXT_RECOVERY, 9), 7.0), "recovery 9-letter word gets 7.0 s")
	_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", RulesScript.CONTEXT_RECOVERY, 16), 7.0), "recovery 16-letter word stays at flat long tier (7.0 s)")
	_check(is_equal_approx(rules.call(&"get_seconds_for_phrase", &"unknown", 12), 0.0), "unknown context gives 0.0 s even for long words")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
