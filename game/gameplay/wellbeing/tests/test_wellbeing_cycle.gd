extends SceneTree
## Headless unit test for the well-being rates, elucubración cycle and consumables (#122, #159).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/wellbeing/tests/test_wellbeing_cycle.gd

const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")
const WellbeingCycleScript: GDScript = preload("res://game/gameplay/wellbeing/wellbeing_cycle.gd")
const VibecodingSessionScript: GDScript = preload("res://game/gameplay/vibecoding/vibecoding_session.gd")

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _vitals: VitalsState
var _buff_activations: int = 0
var _buff_ends: int = 0
var _psychosis_starts: int = 0
var _psychosis_ends: int = 0


## Minimal contract double for the vibecoding integration test.
class StubContract extends RefCounted:
	var work_done: float = 0.0

	func get_remaining_work() -> float:
		return maxf(100.0 - work_done, 0.0)

	func add_work(units: float) -> float:
		var applied: float = minf(units, get_remaining_work())
		work_done += applied
		return applied

	func apply_quality_delta(_delta: float) -> void:
		pass

	func is_ready() -> bool:
		return false


func _initialize() -> void:
	_test_initial_values()
	_test_hourly_rates()
	_test_full_awake_day()
	_test_bars_never_leave_range()
	_test_rumination_fills_and_activates_buff()
	_test_buff_expires_after_thirty_real_seconds()
	_test_buff_does_not_retrigger_after_expiry()
	_test_psychosis_threshold()
	_test_psychosis_follows_stress_without_an_hour()
	_test_psychosis_refresh_after_load()
	_test_vaper_levels()
	_test_vaper_resistance()
	_test_sleep_resets_vaper_resistance()
	_test_sleep_ends_the_buff()
	_test_shower_activates_once_per_cycle()
	_test_shower_buff_is_once_per_wake_cycle()
	_test_full_bar_is_the_buff()
	_test_buff_multiplies_a_vibecoding_hit()
	_test_injected_rates_replace_the_defaults()

	if _failures == 0:
		print("PASS test_wellbeing_cycle")
	else:
		printerr("FAIL test_wellbeing_cycle: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_cycle() -> WellbeingCycle:
	_reset_counters()
	_vitals = VitalsStateScript.new()
	var cycle: WellbeingCycle = WellbeingCycleScript.new(_vitals)
	cycle.buff_activated.connect(_on_buff_activated)
	cycle.buff_ended.connect(_on_buff_ended)
	cycle.psychosis_started.connect(_on_psychosis_started)
	cycle.psychosis_ended.connect(_on_psychosis_ended)
	cycle.begin_new_game()
	return cycle


func _reset_counters() -> void:
	_buff_activations = 0
	_buff_ends = 0
	_psychosis_starts = 0
	_psychosis_ends = 0


func _on_buff_activated() -> void:
	_buff_activations += 1


func _on_buff_ended() -> void:
	_buff_ends += 1


func _on_psychosis_started() -> void:
	_psychosis_starts += 1


func _on_psychosis_ended() -> void:
	_psychosis_ends += 1


func _test_initial_values() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.50), "new game dopamine starts at 50")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.0), "new game sleep starts at 0")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.20), "new game stress starts at 20")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.0), "new game rumination starts at 0")
	_check(not cycle.is_buff_active(), "the buff starts inactive")
	_check(not cycle.is_psychotic(), "psychosis starts inactive")


func _test_hourly_rates() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	cycle.advance_hour(false, false)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.47), "an awake hour drains 3 dopamine")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.04), "an awake hour adds 4 sleep")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.03), "an awake hour adds 3 rumination")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.20), "an awake hour does not change stress")

	var working: WellbeingCycle = _new_cycle()
	working.advance_hour(true, true)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.45), "a working hour drains 5 dopamine")
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.09),
		"vibecoding adds 6 more rumination to the base 3"
	)


func _test_full_awake_day() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	for _hour: int in range(20):
		cycle.advance_hour(false, false)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.80), "20 awake hours leave sleep at 80")

	cycle.sleep_until(4, 0, 8)
	var hours_slept: float = 4.0
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.80 - hours_slept * 0.10),
		"sleeping from 04:00 to 08:00 lowers sleep 10 per hour"
	)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.0), "sleeping lowers stress 30")


func _test_bars_never_leave_range() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	for _hour: int in range(100):
		cycle.advance_hour(true, true)
	_check_bars_in_range("after a hundred working hours")
	for _hour: int in range(100):
		cycle.sleep_until(4, 0, 8)
	_check_bars_in_range("after a hundred sleeps")


func _test_rumination_fills_and_activates_buff() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_vitals.set_bar_value(BAR_RUMINATION, 0.97)
	cycle.advance_hour(false, false)

	_check(cycle.is_buff_active(), "a full rumination bar activates the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 1.0), "the bar stays full while the buff lasts")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 30.0), "the buff starts with 30 real seconds")
	var modifiers: StateModifiers = cycle.get_state_modifiers()
	_check(is_equal_approx(modifiers.work_multiplier, 2.0), "the buff multiplies work by 2")
	_check(is_equal_approx(modifiers.apply_zone(0.2), 1.0), "the buff zone fills the whole bar")
	_check(is_equal_approx(modifiers.phrase_seconds_delta, 3.0), "the buff adds 3 seconds to a phrase")
	_check(_buff_activations == 1, "activation emits once")


func _test_buff_expires_after_thirty_real_seconds() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	cycle._start_buff()
	cycle.advance_real_time(29.0)
	_check(cycle.is_buff_active(), "the buff is active one second before the end")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 1.0), "remaining time reaches one second")

	cycle.advance_real_time(1.0)
	_check(not cycle.is_buff_active(), "the buff ends at 30 real seconds")
	_check(is_zero_approx(cycle.get_buff_remaining_seconds()), "remaining time is zero after the end")
	var modifiers: StateModifiers = cycle.get_state_modifiers()
	_check(is_equal_approx(modifiers.work_multiplier, 1.0), "work returns to normal after the buff")
	_check(is_equal_approx(modifiers.zone_multiplier, 1.0), "zone returns to normal after the buff")
	_check(is_zero_approx(modifiers.phrase_seconds_delta), "the phrase bonus disappears after the buff")
	_check(_buff_ends == 1, "the end emits once")


func _test_buff_does_not_retrigger_after_expiry() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_RUMINATION, 0.99)
	cycle.advance_hour(false, false)
	_check(cycle.is_buff_active(), "the first fill starts the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 1.0), "the bar stays full while the buff lasts")

	for _hour: int in range(40):
		cycle.advance_hour(false, false)
		_check(
			is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 1.0),
			"rumination stays full while the buff is active"
		)
	_check(_buff_activations == 1, "the active buff does not re-trigger")

	cycle.advance_real_time(31.0)
	_check(not cycle.is_buff_active(), "the buff expires after 31 real seconds")
	_check(is_zero_approx(_vitals.get_bar_value(BAR_RUMINATION)), "expiry leaves the bar empty")

	cycle.advance_hour(false, false)
	_check(not cycle.is_buff_active(), "the first hour after expiry does not re-trigger the buff")
	_check(_buff_activations == 1, "an empty bar does not activate a second buff")

	var guard: int = 0
	while not cycle.is_buff_active() and guard < 100:
		cycle.advance_hour(false, false)
		guard += 1
	_check(cycle.is_buff_active(), "a fresh fill from 0 starts a second buff")
	_check(_buff_activations == 2, "the second activation is counted")
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 1.0),
		"the second buff also keeps the bar full"
	)


func _test_psychosis_threshold() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_vitals.set_bar_value(BAR_SLEEP, 0.89)
	cycle.advance_hour(false, false)
	_check(not cycle.is_psychotic(), "sleep at 90 or more alone is not psychosis")
	_check(_psychosis_starts == 0, "sleep alone emits nothing")

	_vitals.set_bar_value(BAR_STRESS, 0.90)
	_check(cycle.is_psychotic(), "sleep and stress at 90 or more activate psychosis")
	_check(_psychosis_starts == 1, "psychosis activation emits once")

	_vitals.set_bar_value(BAR_SLEEP, 0.90)
	_check(cycle.is_psychotic(), "sleep and stress exactly at 90 are psychotic")
	_check(_psychosis_starts == 1, "staying psychotic emits nothing more")
	_check(cycle.get_state_modifiers().has_decoy_zone, "psychosis reaches the state modifiers")

	cycle.sleep_until(23, 0, 8)
	_check(not cycle.is_psychotic(), "sleeping below 90 ends psychosis")
	_check(_psychosis_ends == 1, "psychosis end emits once")
	_check(not cycle.get_state_modifiers().has_decoy_zone, "the decoy ends with psychosis")

	_check_bars_in_range("after the psychosis transitions")


func _test_psychosis_follows_stress_without_an_hour() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_SLEEP, 0.95)
	_vitals.set_bar_value(BAR_STRESS, 0.85)
	_check(not cycle.is_psychotic() and _psychosis_starts == 0, "stress 85 with sleep 95 is not psychosis")

	_vitals.adjust_bar_value(BAR_STRESS, 0.05)
	_check(cycle.is_psychotic(), "a stress change alone starts psychosis")
	_check(_psychosis_starts == 1, "the stress change emits the start once")

	_vitals.adjust_bar_value(BAR_STRESS, -0.02)
	_check(not cycle.is_psychotic(), "stress below 90 ends psychosis")
	_check(_psychosis_ends == 1, "the stress drop emits the end once")

	_vitals.adjust_bar_value(BAR_DOPAMINE, 0.1)
	_check(_psychosis_starts == 1 and _psychosis_ends == 1, "other bars emit no psychosis edge")


func _test_psychosis_refresh_after_load() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	var saved: VitalsState = VitalsStateScript.new()
	saved.set_bar_value(BAR_SLEEP, 0.95)
	saved.set_bar_value(BAR_STRESS, 0.95)
	_check(_vitals.from_save(saved.to_save()), "the psychotic bars load")
	_check(cycle.is_psychotic(), "is_psychotic() reads the loaded bars at once")
	_check(_psychosis_starts == 0, "a load emits no psychosis edge on its own")

	cycle.refresh_psychosis()
	_check(_psychosis_starts == 1, "refresh_psychosis() catches up after a load")
	cycle.refresh_psychosis()
	_check(_psychosis_starts == 1, "a second refresh emits nothing")

	cycle.begin_new_game()
	_check(_psychosis_ends == 1, "a new game ends the loaded psychosis")


func _test_vaper_levels() -> void:
	var gains: Array[float] = []
	var stress_after: Array[float] = []
	for level: int in [1, 2, 3]:
		var cycle: WellbeingCycle = _new_cycle()
		_vitals.set_bar_value(BAR_STRESS, 0.5)
		gains.append(cycle.use_vaper(level))
		stress_after.append(_vitals.get_bar_value(BAR_STRESS))

	_check(is_equal_approx(gains[0], 0.15), "vaper level 1 adds 15 dopamine")
	_check(is_equal_approx(gains[1], 0.25), "vaper level 2 adds 25 dopamine")
	_check(is_equal_approx(gains[2], 0.40), "vaper level 3 adds 40 dopamine")
	_check(gains[2] > gains[1] and gains[1] > gains[0], "a higher vaper level adds more dopamine")
	_check(is_equal_approx(stress_after[0], 0.47), "vaper level 1 removes 3 stress")
	_check(is_equal_approx(stress_after[1], 0.45), "vaper level 2 removes 5 stress")
	_check(is_equal_approx(stress_after[2], 0.42), "vaper level 3 removes 8 stress")

	var repeated: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_STRESS, 0.5)
	repeated.use_vaper(1)
	repeated.use_vaper(1)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.44), "the resistance never reduces the vaper stress relief")
	_check(is_zero_approx(repeated.use_vaper(4)) and is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.44), "an unknown level changes no bar")


func _test_vaper_resistance() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	var gains: Array[float] = []

	for _use: int in range(5):
		_vitals.set_bar_value(BAR_DOPAMINE, 0.0)
		gains.append(cycle.use_vaper(1))

	_check(is_equal_approx(gains[0], 0.15), "the first vaper use gives the full gain")
	_check(is_equal_approx(gains[1], 0.12), "the second use gives 20 percent less")
	_check(is_equal_approx(gains[2], 0.096), "the third use compounds the 20 percent loss")
	_check(is_equal_approx(gains[4], 0.06144), "the fifth use keeps diminishing")
	_check(gains[4] < gains[0], "the fifth consecutive use gives less than the first")
	_check(cycle.get_consecutive_uses(&"vaper") == 5, "the source counts five consecutive uses")

	var floored: WellbeingCycle = _new_cycle()
	var last_gain: float = 0.0
	for _use: int in range(12):
		_vitals.set_bar_value(BAR_DOPAMINE, 0.0)
		last_gain = floored.use_vaper(3)
	_check(is_equal_approx(last_gain, 0.08), "the gain never drops below 20 percent of the base")


func _test_sleep_resets_vaper_resistance() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	cycle.use_vaper(1)
	cycle.use_vaper(1)
	_check(cycle.get_consecutive_uses(&"vaper") == 2, "two uses are recorded before sleeping")

	cycle.sleep_until(23, 0, 8)
	_check(cycle.get_consecutive_uses(&"vaper") == 0, "sleep clears the resistance counters")

	_vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	_check(is_equal_approx(cycle.use_vaper(1), 0.15), "after sleeping the vaper gives the full gain again")


func _test_sleep_ends_the_buff() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	cycle.shower()
	_check(cycle.is_buff_active(), "the shower starts a buff before sleeping")

	cycle.sleep_until(23, 0, 8)
	_check(not cycle.is_buff_active(), "sleeping ends the buff")
	_check(_buff_ends == 1, "sleeping emits the buff end once")


## The buff is the full bar, whoever fills or lowers it (the debug console too).
func _test_full_bar_is_the_buff() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_RUMINATION, 1.0)
	_check(cycle.is_buff_active(), "writing a full rumination bar starts the buff")
	_vitals.set_bar_value(BAR_RUMINATION, 0.6)
	_check(not cycle.is_buff_active(), "lowering the bar ends the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.6), "a lowered bar keeps the value it was given")


func _test_shower_activates_once_per_cycle() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_RUMINATION, 0.5)
	_vitals.set_bar_value(BAR_STRESS, 0.5)

	_check(cycle.shower(), "the first shower activates the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.45), "the shower removes 5 stress")
	_check(cycle.is_buff_active(), "the shower leaves the buff active")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 1.0), "the shower fills rumination")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 30.0), "the shower starts the 30 second timer")
	var buffed: StateModifiers = cycle.get_state_modifiers()
	_check(is_equal_approx(buffed.work_multiplier, 2.0), "the shower exposes the work multiplier")
	_check(is_equal_approx(buffed.apply_zone(0.2), 1.0), "the shower makes the whole bar the zone")
	_check(is_equal_approx(buffed.phrase_seconds_delta, 3.0), "the shower exposes the phrase bonus")

	cycle.advance_real_time(5.0)
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 25.0), "five seconds pass")

	_check(not cycle.shower(), "a second shower during the buff is a no-op")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.45), "the second shower keeps stress")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 25.0), "the second shower keeps the remaining time")
	var again: StateModifiers = cycle.get_state_modifiers()
	_check(is_equal_approx(again.work_multiplier, buffed.work_multiplier), "the second shower keeps the work multiplier")
	_check(is_equal_approx(again.zone_multiplier, buffed.zone_multiplier), "the second shower keeps the zone multiplier")
	_check(is_equal_approx(again.phrase_seconds_delta, 3.0), "the phrase bonus stays while the buff is active")


## A28-022: the buff expiring does not give the player a second shower.
func _test_shower_buff_is_once_per_wake_cycle() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	_vitals.set_bar_value(BAR_STRESS, 0.5)
	_check(cycle.shower(), "the first shower of the wake cycle works")
	cycle.advance_real_time(cycle.get_buff_duration_seconds() + 1.0)
	_check(not cycle.is_buff_active(), "the buff expired")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.0), "the expired buff empties rumination")

	var activations: int = _buff_activations
	_check(not cycle.shower(), "a shower after the buff expired is refused")
	_check(not cycle.is_buff_active(), "the refused shower starts no buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.45), "the refused shower keeps stress")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.0), "the refused shower keeps rumination")
	_check(_buff_activations == activations, "the refused shower emits no buff_activated")

	cycle.sleep_until(23, 0, 8)
	_check(cycle.shower(), "the first shower after sleeping works again")
	_check(cycle.is_buff_active(), "the shower after sleeping starts the buff")

	cycle.begin_new_game()
	_check(cycle.shower(), "a new game allows the shower again")


func _test_buff_multiplies_a_vibecoding_hit() -> void:
	var cycle: WellbeingCycle = _new_cycle()
	var config: Dictionary = {
		"zone_ratio": 1.0,
		"min_zone_ratio": 1.0,
		"base_crossing_seconds": 2.0,
		"speed_factor": 0.9,
		"min_crossing_seconds": 0.7,
		"zone_shrink_factor": 0.85,
		"hit_work_units": 10.0,
		"tool_factors": {&"i": 1.0},
		"team_factors": {1: 1.0},
		"miss_quality_delta": 0.0,
		"miss_stress_delta": 0.0,
	}
	var session: VibecodingSession = VibecodingSessionScript.new(config)
	var contract := StubContract.new()

	_check(session.start(&"contract", &"station", contract, &"i", 1), "the vibecoding session starts")
	session.set_state_modifiers(cycle.get_state_modifiers())
	_check(session.attempt(session.get_zone_center()), "the first hit resolves")
	var plain_work: float = contract.work_done
	_check(is_equal_approx(plain_work, 10.0), "a normal hit adds the configured work")

	cycle.shower()
	session.set_state_modifiers(cycle.get_state_modifiers())
	var before: float = contract.work_done
	_check(session.attempt(session.get_zone_center()), "the buffed hit resolves")
	_check(
		is_equal_approx(contract.work_done - before, plain_work * 2.0),
		"a hit during the buff adds 2 times the work"
	)

	_vitals.set_bar_value(BAR_DOPAMINE, 0.80)
	session.set_state_modifiers(cycle.get_state_modifiers())
	before = contract.work_done
	_check(session.attempt(session.get_zone_center()), "the buffed hit with high dopamine resolves")
	_check(
		is_equal_approx(contract.work_done - before, plain_work * 2.4),
		"high dopamine and the buff multiply a hit by 2.4, applied once"
	)


## ECO-018 / T-540: a designer's WellbeingRatesData replaces the defaults with no code edit.
func _test_injected_rates_replace_the_defaults() -> void:
	var rates: WellbeingRatesData = WellbeingRatesData.new()
	rates.dopamine_awake_hour = -10.0
	rates.stress_sleep_drop = -50.0
	rates.shower_stress_delta = -20.0
	rates.buff_duration_seconds = 12.0
	rates.start_stress = 40.0
	_reset_counters()
	_vitals = VitalsStateScript.new()
	var cycle: WellbeingCycle = WellbeingCycleScript.new(_vitals, rates)
	cycle.begin_new_game()
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.40), "the injected start stress applies")
	cycle.advance_hour(false, false)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.40), "the injected awake drain applies (0.50 - 0.10)")
	_check(cycle.shower(), "the shower starts the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.20), "the injected shower delta applies")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 12.0), "the injected buff duration applies")
	cycle.sleep_until(23, 0, 8)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.0), "the injected sleep stress drop applies")

	var defaults: WellbeingCycle = _new_cycle()
	_check(is_equal_approx(defaults.get_buff_duration_seconds(), 30.0), "without rates the buff lasts the shipped 30 seconds")


func _check_bars_in_range(context: String) -> void:
	for bar_id: StringName in VitalsStateScript.BAR_IDS:
		var value: float = _vitals.get_bar_value(bar_id)
		_check(value >= 0.0 and value <= 1.0, "%s %s stays in 0..100" % [context, bar_id])


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
