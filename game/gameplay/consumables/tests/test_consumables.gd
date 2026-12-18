extends SceneTree
## Headless unit test for the D2 consumables module (#158).
##
## Covers every acceptance bullet of the card: use subtracts one unit and
## applies the effect for its duration, a hit after the duration uses the base
## factor, a new consumable replaces the active one, ten days without buying
## food cause no charge or punishment, and prices come from game/content.
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/consumables/tests/test_consumables.gd

const ConsumablesInventoryScript: GDScript = preload("res://game/gameplay/consumables/consumables_inventory.gd")

const PAPAS: ShopItemData = preload("res://game/content/balance/shop/d2_papas.tres")
const SPEEDMIN: ShopItemData = preload("res://game/content/balance/shop/d2_speedmin.tres")
const PAPAS_EFFECT: ConsumableEffectData = preload("res://game/content/balance/leisure/consumables/consumable_papas.tres")
const SPEEDMIN_EFFECT: ConsumableEffectData = preload("res://game/content/balance/leisure/consumables/consumable_speedmin.tres")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


class FakeContract:
	extends RefCounted

	var remaining: float = 100.0

	func get_remaining_work() -> float:
		return remaining

	func add_work(units: float) -> float:
		var applied: float = minf(units, remaining)
		remaining -= applied
		return applied

	func apply_quality_delta(_delta: float) -> void:
		pass

	func is_ready() -> bool:
		return remaining <= 0.0


func _initialize() -> void:
	_test_prices_come_from_content()
	_test_inventory_caps_at_nine_units_per_type()
	_test_use_subtracts_one_unit_and_activates_the_effect()
	_test_effect_expires_after_its_duration()
	_test_new_consumable_replaces_the_active_one()
	_test_speedmin_applies_stress_when_it_naturally_ends()
	_test_use_requests_the_instant_bar_deltas()
	_test_ten_days_without_food_charge_nothing()
	_test_work_factor_reaches_vibecoding_rules()
	_test_approved_effects_leave_the_zone_unchanged()
	_test_invalid_inputs_change_nothing()
	_test_instances_are_independent()
	_test_portions_come_from_balance_data()
	_test_each_portion_applies_its_share()
	_test_split_speedmin_crashes_once_in_total()
	_test_open_unit_and_portion_reject_invalid_use()
	_test_portion_is_refused_while_the_effect_is_full()

	if _failures == 0:
		print("PASS test_consumables")
	else:
		printerr("FAIL test_consumables: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_inventory() -> ConsumablesInventory:
	return ConsumablesInventoryScript.new(_catalog())


func _catalog() -> Array[ShopItemData]:
	var catalog: Array[ShopItemData] = [PAPAS, SPEEDMIN]
	return catalog


func _vibecoding_config() -> Dictionary:
	return {
		"zone_ratio": 0.20,
		"min_zone_ratio": 0.08,
		"base_crossing_seconds": 2.0,
		"speed_factor": 1.0,
		"min_crossing_seconds": 1.0,
		"zone_shrink_factor": 1.0,
		"hit_work_units": 10.0,
		"tool_factors": {&"1": 1.0},
		"team_factors": {1: 1.0},
		"stress_zone_multipliers": [
			{"threshold": 70.0, "multiplier": 0.85},
		],
		"miss_quality_delta": -0.5,
		"miss_stress_delta": 0.02,
	}


func _test_prices_come_from_content() -> void:
	_check(PAPAS.id == &"papas" and PAPAS.price == 35, "content defines papas at 35 lucas (Freelancer)")
	_check(SPEEDMIN.id == &"speedmin" and SPEEDMIN.price == 70, "content defines speedmin at 70 lucas (Freelancer)")

	var inventory: ConsumablesInventory = _new_inventory()
	_check(inventory.get_price(&"papas") == PAPAS.price, "papas price is read from the injected content catalog")
	_check(inventory.get_price(&"speedmin") == SPEEDMIN.price, "speedmin price is read from the injected content catalog")


func _test_inventory_caps_at_nine_units_per_type() -> void:
	var inventory: ConsumablesInventory = _new_inventory()

	_check(inventory.add(&"papas", 12) == 9, "a stack accepts at most nine units")
	_check(inventory.get_count(&"papas") == 9, "the papas stack holds nine units")
	_check(inventory.add(&"papas", 1) == 0, "a full stack accepts no more units")
	_check(inventory.add(&"speedmin", 9) == 9, "each type has its own stack limit")
	_check(inventory.get_count(&"papas") == 9, "filling speedmin does not touch papas")
	_check(inventory.get_count(&"speedmin") == 9, "the speedmin stack holds nine units")


func _test_use_subtracts_one_unit_and_activates_the_effect() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(&"papas", 2)
	var used_events: Array[Dictionary] = []
	inventory.item_used.connect(
		func(item_id: StringName, remaining: int) -> void:
			used_events.append({"id": item_id, "remaining": remaining})
	)

	_check(inventory.use(&"papas"), "using papas with units succeeds")
	_check(inventory.get_count(&"papas") == 1, "use subtracts exactly one unit")
	_check(inventory.get_active_item_id() == &"papas", "papas becomes the active consumable")
	_check(inventory.is_effect_active(), "the effect is active")
	_check(is_equal_approx(inventory.get_work_factor(), PAPAS_EFFECT.work_multiplier), "papas work comes from ConsumableEffectData")
	_check(is_equal_approx(inventory.get_work_multiplier(), PAPAS_EFFECT.work_multiplier), "the vibecoding multiplier matches the work factor")
	_check(is_equal_approx(inventory.get_zone_factor(), 1.0), "papas does not widen the zone")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), PAPAS_EFFECT.duration_game_minutes / 60.0), "papas duration comes from ConsumableEffectData")
	_check(used_events.size() == 1, "one use emits one item_used event")
	if used_events.size() == 1:
		_check(used_events[0]["id"] == &"papas" and used_events[0]["remaining"] == 1, "item_used reports the remaining unit")

	_check(inventory.use(&"papas"), "using the last unit succeeds")
	_check(inventory.get_count(&"papas") == 0, "the stack is empty after the second use")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), 2.0), "using the same consumable restarts its duration")

	_check(not inventory.use(&"papas"), "an empty stack rejects use")
	_check(inventory.get_active_item_id() == &"papas", "a rejected use keeps the active effect")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), 2.0), "a rejected use keeps the remaining time")


func _test_effect_expires_after_its_duration() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(&"papas", 1)
	inventory.use(&"papas")

	inventory.advance_game_hours(1.5)
	_check(inventory.is_effect_active(), "the effect is active before its duration")
	_check(is_equal_approx(inventory.get_work_factor(), PAPAS_EFFECT.work_multiplier), "the bonus still applies before the duration")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), 0.5), "remaining time decreases with game hours")

	inventory.advance_game_hours(0.5)
	_check(not inventory.is_effect_active(), "the effect ends at its duration")
	_check(is_equal_approx(inventory.get_work_factor(), ConsumablesInventory.BASE_WORK_FACTOR), "the base work factor applies after the duration")
	_check(is_equal_approx(inventory.get_zone_factor(), ConsumablesInventory.BASE_ZONE_FACTOR), "the base zone factor applies after the duration")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), 0.0), "no time remains after expiry")
	_check(inventory.get_active_item_id() == &"", "no active item remains after expiry")


func _test_new_consumable_replaces_the_active_one() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(&"papas", 1)
	inventory.add(&"speedmin", 1)
	var ended: Array[StringName] = []
	inventory.effect_ended.connect(func(item_id: StringName) -> void: ended.append(item_id))

	inventory.use(&"papas")
	_check(inventory.use(&"speedmin"), "speedmin can replace papas")
	_check(inventory.get_active_item_id() == &"speedmin", "speedmin is the only active consumable")
	_check(ended == [&"papas"], "the replaced effect ends")
	_check(is_equal_approx(inventory.get_work_factor(), SPEEDMIN_EFFECT.work_multiplier), "speedmin work comes from ConsumableEffectData")
	_check(is_equal_approx(inventory.get_zone_factor(), 1.0), "speedmin does not widen the zone")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), SPEEDMIN_EFFECT.duration_game_minutes / 60.0), "speedmin duration comes from ConsumableEffectData")
	_check(inventory.get_count(&"papas") == 0, "the replaced consumable stays consumed")
	_check(inventory.get_count(&"speedmin") == 0, "the replacement consumes its own unit")


func _test_use_requests_the_instant_bar_deltas() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	var requests: Array[Dictionary] = []
	inventory.bar_deltas_requested.connect(
		func(deltas: Dictionary) -> void:
			requests.append(deltas)
	)
	inventory.add(&"papas", 1)
	inventory.add(&"speedmin", 1)

	_check(inventory.use(&"papas"), "papas is used")
	_check(requests.size() == 1, "one use requests one set of bar deltas")
	if requests.size() == 1:
		_check(_same_deltas(requests[0], {&"dopamine": PAPAS_EFFECT.dopamine_delta / 100.0, &"stress": PAPAS_EFFECT.stress_delta / 100.0}), "papas deltas match its data, got %s" % requests[0])
		_check(is_equal_approx(requests[0][&"dopamine"], PAPAS_EFFECT.dopamine_delta / 100.0), "the papas deltas come from ConsumableEffectData")

	_check(inventory.use(&"speedmin"), "speedmin replaces papas")
	_check(requests.size() == 2, "the replacing use requests its own deltas")
	if requests.size() == 2:
		_check(
			_same_deltas(requests[1], {&"dopamine": SPEEDMIN_EFFECT.dopamine_delta / 100.0, &"stress": SPEEDMIN_EFFECT.stress_delta / 100.0, &"sleep": SPEEDMIN_EFFECT.sleep_delta / 100.0}),
			"speedmin deltas match its data, got %s" % requests[1]
		)

	_check(not inventory.use(&"papas"), "an empty stack is refused")
	inventory.advance_game_hours(5.0)
	_check(requests.size() == 2, "a refused use and an expiry request no instant deltas")

	var vitals: VitalsState = VitalsState.new()
	vitals.set_bar_value(&"stress", 0.50)
	vitals.set_bar_value(&"dopamine", 0.50)
	var applied: ConsumablesInventory = _new_inventory()
	applied.bar_deltas_requested.connect(
		func(deltas: Dictionary) -> void:
			for bar_id: StringName in deltas:
				vitals.adjust_bar_value(bar_id, deltas[bar_id])
	)
	applied.add(&"papas", 1)
	applied.use(&"papas")
	_check(is_equal_approx(vitals.get_bar_value(&"stress"), 0.5 + PAPAS_EFFECT.stress_delta / 100.0), "the papas stress delta reaches VitalsState")
	_check(is_equal_approx(vitals.get_bar_value(&"dopamine"), 0.5 + PAPAS_EFFECT.dopamine_delta / 100.0), "the papas dopamine delta reaches VitalsState")


func _same_deltas(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.size() != expected.size():
		return false
	for bar_id: StringName in expected:
		if not actual.has(bar_id) or not is_equal_approx(actual[bar_id], expected[bar_id]):
			return false
	return true


func _test_speedmin_applies_stress_when_it_naturally_ends() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	var penalties: Array[float] = []
	inventory.stress_penalty_requested.connect(
		func(amount: float) -> void:
			penalties.append(amount)
	)
	inventory.add(&"speedmin", 1)
	inventory.use(&"speedmin")

	inventory.advance_game_hours(1.9)
	_check(penalties.is_empty(), "speedmin applies no stress before its duration")

	inventory.advance_game_hours(0.1)
	_check(penalties.size() == 1, "speedmin emits one stress penalty when it ends")
	if penalties.size() == 1:
		_check(is_equal_approx(penalties[0], SPEEDMIN_EFFECT.end_stress_delta / 100.0), "the end penalty comes from ConsumableEffectData")

	inventory.advance_game_hours(10.0)
	_check(penalties.size() == 1, "an ended speedmin never charges stress again")

	var replaced: ConsumablesInventory = _new_inventory()
	var replaced_penalties: Array[float] = []
	replaced.stress_penalty_requested.connect(
		func(amount: float) -> void:
			replaced_penalties.append(amount)
	)
	replaced.add(&"speedmin", 1)
	replaced.add(&"papas", 1)
	replaced.use(&"speedmin")
	replaced.use(&"papas")
	_check(replaced.get_active_item_id() == &"papas", "papas replaces an active speedmin")
	_check(replaced_penalties.is_empty(), "replacing speedmin before its duration skips the end penalty")


func _test_ten_days_without_food_charge_nothing() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(&"papas", 9)
	inventory.add(&"speedmin", 9)
	var events: Array[String] = []
	inventory.item_used.connect(
		func(_item_id: StringName, _remaining: int) -> void:
			events.append("used")
	)
	inventory.effect_started.connect(
		func(_item_id: StringName, _duration: float) -> void:
			events.append("started")
	)
	inventory.effect_ended.connect(
		func(_item_id: StringName) -> void:
			events.append("ended")
	)
	inventory.stress_penalty_requested.connect(
		func(_amount: float) -> void:
			events.append("stress")
	)

	for _day: int in range(10):
		inventory.advance_game_hours(24.0)

	_check(inventory.get_count(&"papas") == 9, "ten days do not consume papas")
	_check(inventory.get_count(&"speedmin") == 9, "ten days do not consume speedmin")
	_check(not inventory.is_effect_active(), "ten idle days activate no effect")
	_check(is_equal_approx(inventory.get_work_factor(), 1.0), "ten idle days apply no work bonus")
	_check(is_equal_approx(inventory.get_zone_factor(), 1.0), "ten idle days apply no zone bonus")
	_check(events.is_empty(), "ten days without buying food emit no charge and no punishment")


func _test_work_factor_reaches_vibecoding_rules() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	var contract: FakeContract = FakeContract.new()
	var session: VibecodingSession = VibecodingSession.new(_vibecoding_config(), null, inventory)
	_check(session.start(&"contract", &"station", contract, &"1", 1), "a vibecoding session starts with the inventory as attributes")

	inventory.add(&"papas", 1)
	_check(inventory.use(&"papas"), "papas is active for the session")
	var before: float = contract.remaining
	_check(session.attempt(0.5, 0), "the first hit resolves")
	_check(is_equal_approx(before - contract.remaining, 10.0 * PAPAS_EFFECT.work_multiplier), "a hit with papas scales work by its multiplier")

	inventory.advance_game_hours(2.0)
	before = contract.remaining
	_check(session.attempt(0.5, 1), "the hit after the duration resolves")
	_check(is_equal_approx(before - contract.remaining, 10.0), "a hit after the duration uses the base work factor")
	_check(session.finish(), "the session closes")


func _test_approved_effects_leave_the_zone_unchanged() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(&"speedmin", 1)
	inventory.use(&"speedmin")
	_check(is_equal_approx(inventory.get_zone_factor(), 1.0), "speedmin leaves the zone at its base width")
	inventory.advance_game_hours(SPEEDMIN_EFFECT.duration_game_minutes / 60.0)
	_check(is_equal_approx(inventory.get_zone_factor(), 1.0), "the base zone factor remains after the effect")


func _test_invalid_inputs_change_nothing() -> void:
	var inventory: ConsumablesInventory = _new_inventory()

	_check(not inventory.use(&"unknown"), "an unknown consumable cannot be used")
	_check(not inventory.use(&"papas"), "an empty stack cannot be used")
	_check(inventory.add(&"papas", 0) == 0, "zero units are rejected")
	_check(inventory.add(&"papas", -2) == 0, "negative units are rejected")
	_check(inventory.get_count(&"papas") == 0, "invalid adds store nothing")
	_check(inventory.get_price(&"unknown") == 0, "an unknown price reads as zero")

	inventory.add(&"papas", 1)
	inventory.use(&"papas")
	inventory.advance_game_hours(1.0)
	var remaining: float = inventory.get_remaining_game_hours()
	inventory.advance_game_hours(-1.0)
	_check(is_equal_approx(inventory.get_remaining_game_hours(), remaining), "negative time is rejected")
	inventory.advance_game_hours(NAN)
	_check(is_equal_approx(inventory.get_remaining_game_hours(), remaining), "non-finite time is rejected")
	_check(inventory.get_active_item_id() == &"papas", "invalid time keeps the active effect")


func _test_instances_are_independent() -> void:
	var first: ConsumablesInventory = _new_inventory()
	var second: ConsumablesInventory = _new_inventory()

	first.add(&"papas", 3)
	first.use(&"papas")

	_check(first.get_count(&"papas") == 2, "the first inventory consumes its own units")
	_check(second.get_count(&"papas") == 0, "the second inventory keeps its own units")
	_check(is_equal_approx(second.get_work_factor(), 1.0), "the second inventory keeps the base factor")


func _test_portions_come_from_balance_data() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	_check(SPEEDMIN.uses_per_unit == 5, "a Speedmin can holds 5 sip ticks in d2_speedmin.tres")
	_check(is_equal_approx(SPEEDMIN.hold_tick_seconds, 0.5), "a Speedmin sip tick lasts 0.5 s in d2_speedmin.tres")
	_check(is_zero_approx(PAPAS.hold_tick_seconds), "papas stay one portion per bite")
	_check(PAPAS.uses_per_unit == 5, "a papas packet holds 5 bites in d2_papas.tres")
	_check(inventory.get_portions(&"speedmin") == SPEEDMIN.uses_per_unit, "the inventory reads the sips from content")
	_check(inventory.get_portions(&"papas") == PAPAS.uses_per_unit, "the inventory reads the bites from content")


## Every sip or bite applies 1/N of the bar deltas and of the duration, and the N
## portions add up to exactly what a whole [method ConsumablesInventory.use] gives.
func _test_each_portion_applies_its_share() -> void:
	for shop_item: ShopItemData in [PAPAS, SPEEDMIN]:
		var item_id: StringName = shop_item.id
		var whole: ConsumablesInventory = _new_inventory()
		var whole_deltas: Array[Dictionary] = []
		whole.bar_deltas_requested.connect(func(deltas: Dictionary) -> void: whole_deltas.append(deltas))
		whole.add(item_id, 1)
		whole.use(item_id)
		var full_hours: float = whole.get_remaining_game_hours()

		var inventory: ConsumablesInventory = _new_inventory()
		var requests: Array[Dictionary] = []
		var events: Array[String] = []
		inventory.bar_deltas_requested.connect(func(deltas: Dictionary) -> void: requests.append(deltas))
		inventory.item_used.connect(func(_id: StringName, _left: int) -> void: events.append("used"))
		inventory.effect_started.connect(func(_id: StringName, _hours: float) -> void: events.append("started"))
		inventory.effect_ended.connect(func(_id: StringName) -> void: events.append("ended"))
		inventory.add(item_id, 2)
		var portions: int = inventory.get_portions(item_id)

		_check(inventory.open_unit(item_id), "%s: opening a unit succeeds" % item_id)
		_check(inventory.get_count(item_id) == 1, "%s: opening takes exactly one unit" % item_id)
		_check(not inventory.is_effect_active(), "%s: opening alone applies nothing" % item_id)
		_check(inventory.use_portion(item_id), "%s: the first portion is consumed" % item_id)
		_check(inventory.is_effect_active(), "%s: the first portion starts the effect" % item_id)
		_check(is_equal_approx(inventory.get_work_factor(), whole.get_work_factor()), "%s: the work factor applies from the first portion" % item_id)
		_check(is_equal_approx(inventory.get_remaining_game_hours(), full_hours / portions),
			"%s: the first portion grants 1/%d of the duration" % [item_id, portions])
		_check(requests.size() == 1 and _same_deltas(requests[0], _scaled(whole_deltas[0], 1.0 / portions)),
			"%s: the first portion requests 1/%d of the bar deltas" % [item_id, portions])
		for _portion: int in range(portions - 1):
			_check(inventory.use_portion(item_id), "%s: a later portion is consumed" % item_id)
		_check(requests.size() == portions, "%s: each portion requests its own deltas" % item_id)
		_check(_same_deltas(_summed(requests), whole_deltas[0]), "%s: the portions add up to the whole item" % item_id)
		_check(is_equal_approx(inventory.get_remaining_game_hours(), full_hours), "%s: the portions add up to the full duration" % item_id)
		_check(events == ["used", "started"], "%s: portions of one unit never restart the effect, got %s" % [item_id, events])
		_check(inventory.get_count(item_id) == 1, "%s: portions take no extra units" % item_id)


func _test_split_speedmin_crashes_once_in_total() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	var penalties: Array[float] = []
	inventory.stress_penalty_requested.connect(func(amount: float) -> void: penalties.append(amount))
	inventory.add(&"speedmin", 1)
	var portions: int = inventory.get_portions(&"speedmin")
	var full_penalty: float = SPEEDMIN_EFFECT.end_stress_delta / 100.0
	inventory.open_unit(&"speedmin")
	inventory.use_portion(&"speedmin")
	inventory.advance_game_hours(24.0)
	_check(penalties.size() == 1 and is_equal_approx(penalties[0], full_penalty / portions),
		"one expired sip crashes for its share only, got %s" % [penalties])
	for _sip: int in range(portions - 1):
		inventory.use_portion(&"speedmin")
	inventory.advance_game_hours(24.0)
	var total: float = 0.0
	for amount: float in penalties:
		total += amount
	_check(penalties.size() == 2 and is_equal_approx(total, full_penalty),
		"the whole can crashes for its full end penalty in total, got %s" % [penalties])


func _test_open_unit_and_portion_reject_invalid_use() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	_check(not inventory.open_unit(&"speedmin"), "an empty stack cannot be opened")
	_check(not inventory.open_unit(&"human"), "an unknown item cannot be opened")
	_check(not inventory.use_portion(&"human"), "an unknown item has no portions")
	_check(not inventory.is_effect_active(), "refused calls start nothing")


## A09-005: eating again while the effect has its whole duration left wastes the portion.
func _test_portion_is_refused_while_the_effect_is_full() -> void:
	var inventory: ConsumablesInventory = _new_inventory()
	var requests: Array[Dictionary] = []
	var refusals: Array[StringName] = []
	inventory.bar_deltas_requested.connect(func(deltas: Dictionary) -> void: requests.append(deltas))
	inventory.portion_refused.connect(func(_id: StringName, reason: StringName) -> void: refusals.append(reason))
	inventory.add(&"papas", 2)
	var portions: int = inventory.get_portions(&"papas")
	inventory.open_unit(&"papas")
	for _bite: int in range(portions):
		_check(inventory.use_portion(&"papas"), "the bites that fill the effect are accepted")
	_check(inventory.is_effect_full(&"papas"), "the effect is full after the whole unit")
	var remaining: float = inventory.get_remaining_game_hours()
	var requests_before: int = requests.size()

	_check(not inventory.use_portion(&"papas"), "a portion on a full effect is refused")
	_check(refusals == [ConsumablesInventory.REFUSAL_EFFECT_FULL], "the refusal reports effect_full, got %s" % [refusals])
	_check(requests.size() == requests_before, "the refused portion applies no bar deltas")
	_check(is_equal_approx(inventory.get_remaining_game_hours(), remaining), "the refused portion keeps the duration")
	_check(inventory.get_count(&"papas") == 1, "the refused portion keeps the inventory")

	inventory.advance_game_hours(0.1)
	_check(not inventory.is_effect_full(&"papas"), "the effect is no longer full once time passes")
	_check(inventory.use_portion(&"papas"), "the portion is accepted again after the effect dropped")
	_check(not inventory.is_effect_full(&"speedmin"), "another item is never full")


static func _scaled(deltas: Dictionary, factor: float) -> Dictionary:
	var scaled: Dictionary = {}
	for bar_id: StringName in deltas:
		scaled[bar_id] = deltas[bar_id] * factor
	return scaled


static func _summed(requests: Array[Dictionary]) -> Dictionary:
	var total: Dictionary = {}
	for deltas: Dictionary in requests:
		for bar_id: StringName in deltas:
			total[bar_id] = total.get(bar_id, 0.0) + deltas[bar_id]
	return total


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
