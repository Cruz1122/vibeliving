extends SceneTree
## Headless test for the consumables save section (#158, #207, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/consumables/tests/test_consumables_save.gd

const ConsumablesInventoryScript: GDScript = preload("res://game/gameplay/consumables/consumables_inventory.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const PAPAS: ShopItemData = preload("res://game/content/balance/shop/d2_papas.tres")
const SPEEDMIN: ShopItemData = preload("res://game/content/balance/shop/d2_speedmin.tres")

const SPEEDMIN_EFFECT: ConsumableEffectData = preload("res://game/content/balance/leisure/consumables/consumable_speedmin.tres")

const SECTION_ID: StringName = &"consumables"
const ELAPSED_HOURS: float = 0.5

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0
var _stress_penalties: Array[float] = []


func _initialize() -> void:
	_test_round_trip_restores_units_and_the_active_effect()
	_test_restored_effect_ends_on_time_with_its_penalty()
	_test_inventory_without_effect_round_trips()
	_test_malformed_sections_are_rejected()
	_test_round_trip_through_save_service()
	_test_half_drunk_can_keeps_its_share_of_the_crash()
	_test_saves_without_the_accrued_crash_still_load()

	if _failures == 0:
		print("PASS test_consumables_save")
	else:
		printerr("FAIL test_consumables_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_round_trip_restores_units_and_the_active_effect() -> void:
	var original: ConsumablesInventory = _played_inventory()
	var saved: Dictionary = original.to_save()
	var restored: ConsumablesInventory = _watched_inventory()

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_count(PAPAS.id) == 3, "the papas units come back")
	_check(restored.get_count(SPEEDMIN.id) == 1, "the Speedmin left after one use comes back")
	_check(restored.get_active_item_id() == SPEEDMIN.id, "Speedmin is still active")
	_check(is_equal_approx(restored.get_remaining_game_hours(), original.get_remaining_game_hours()), "the time left comes back")
	_check(is_equal_approx(restored.get_work_factor(), original.get_work_factor()), "the work factor comes back from content")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring neither starts nor ends an effect")


func _test_restored_effect_ends_on_time_with_its_penalty() -> void:
	var original: ConsumablesInventory = _played_inventory()
	var remaining: float = original.get_remaining_game_hours()
	var restored: ConsumablesInventory = _watched_inventory()
	restored.from_save(original.to_save())

	restored.advance_game_hours(remaining - 0.25)
	_check(restored.is_effect_active(), "the effect is still active before its saved time left")
	restored.advance_game_hours(0.25)
	_check(not restored.is_effect_active(), "the effect ends when its saved time left runs out")
	_check(is_equal_approx(restored.get_work_factor(), ConsumablesInventory.BASE_WORK_FACTOR), "the base factor applies again")
	_check(_stress_penalties.size() == 1 and _stress_penalties[0] > 0.0, "the Speedmin crash still applies once")


func _test_inventory_without_effect_round_trips() -> void:
	var original: ConsumablesInventory = _new_inventory()
	original.add(PAPAS.id, 2)
	var restored: ConsumablesInventory = _played_inventory()
	_emissions = 0

	_check(restored.from_save(original.to_save()), "an inventory without effect is accepted")
	_check(not restored.is_effect_active(), "loading it clears the previous effect")
	_check(restored.get_count(SPEEDMIN.id) == 0, "loading it replaces the previous units")
	_check(_emissions == 0, "clearing the effect on load emits nothing")


func _test_malformed_sections_are_rejected() -> void:
	var valid: Dictionary = _played_inventory().to_save()
	var duration: float = _speedmin_duration_hours()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": _with(valid, "zone_factor", 1.0),
		"unknown item": _with(valid, "units", {&"human": 1}),
		"String item id": _with(valid, "units", {String(PAPAS.id): 1}),
		"more than nine units": _with(valid, "units", {PAPAS.id: 10}),
		"negative units": _with(valid, "units", {PAPAS.id: -1}),
		"float units": _with(valid, "units", {PAPAS.id: 1.0}),
		"unknown active item": _with(valid, "active_item", &"human"),
		"time left over the duration": _with(valid, "remaining_game_hours", duration + 0.5),
		"active without time left": _with(valid, "remaining_game_hours", 0.0),
		"time left without effect": _with(valid, "active_item", &""),
		"int time left": _with(valid, "remaining_game_hours", 1),
		"negative crash": _with(valid, "stress_penalty", -0.01),
		"crash over the item": _with(valid, "stress_penalty", 1.0),
		"int crash": _with(valid, "stress_penalty", 0),
		"crash without effect": _with(_new_inventory().to_save(), "stress_penalty", 0.05),
	}
	for label: String in cases:
		var inventory: ConsumablesInventory = _watched_inventory()
		inventory.from_save(valid)
		var before: PackedByteArray = var_to_bytes(inventory.to_save())
		_check(not inventory.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(inventory.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var original: ConsumablesInventory = _played_inventory()
	var save_path: String = "user://test_consumables_save_%d.save" % OS.get_process_id()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: ConsumablesInventory = _watched_inventory()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same inventory")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


func _test_half_drunk_can_keeps_its_share_of_the_crash() -> void:
	var original: ConsumablesInventory = _new_inventory()
	original.add(SPEEDMIN.id, 1)
	original.open_unit(SPEEDMIN.id)
	original.use_portion(SPEEDMIN.id)
	original.use_portion(SPEEDMIN.id)
	var restored: ConsumablesInventory = _watched_inventory()
	_check(restored.from_save(original.to_save()), "a half-drunk can loads")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the half-drunk can round-trips byte-identical")
	restored.advance_game_hours(24.0)
	var expected: float = SPEEDMIN_EFFECT.end_stress_delta / 100.0 * 2.0 / SPEEDMIN.uses_per_unit
	_check(_stress_penalties.size() == 1 and is_equal_approx(_stress_penalties[0], expected),
		"two saved sips crash for two sips only, got %s" % [_stress_penalties])


func _test_saves_without_the_accrued_crash_still_load() -> void:
	var legacy: Dictionary = _played_inventory().to_save()
	legacy.erase("stress_penalty")
	var restored: ConsumablesInventory = _watched_inventory()
	_check(restored.from_save(legacy), "a save from before per-sip crashes loads")
	restored.advance_game_hours(24.0)
	_check(_stress_penalties.size() == 1 and is_equal_approx(_stress_penalties[0], SPEEDMIN_EFFECT.end_stress_delta / 100.0),
		"a legacy active Speedmin keeps its full crash")


# --- Fixtures ---


## Three papas, one Speedmin left, and a Speedmin effect half an hour in.
func _played_inventory() -> ConsumablesInventory:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(PAPAS.id, 3)
	inventory.add(SPEEDMIN.id, 2)
	_check(inventory.use(SPEEDMIN.id), "setup: Speedmin is used")
	inventory.advance_game_hours(ELAPSED_HOURS)
	return inventory


func _new_inventory() -> ConsumablesInventory:
	var catalog: Array[ShopItemData] = [PAPAS, SPEEDMIN]
	return ConsumablesInventoryScript.new(catalog)


func _watched_inventory() -> ConsumablesInventory:
	_emissions = 0
	_stress_penalties.clear()
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.item_used.connect(func(_id: StringName, _units: int) -> void: _emissions += 1)
	inventory.effect_started.connect(func(_id: StringName, _hours: float) -> void: _emissions += 1)
	inventory.effect_ended.connect(func(_id: StringName) -> void: _emissions += 1)
	inventory.bar_deltas_requested.connect(func(_deltas: Dictionary) -> void: _emissions += 1)
	inventory.stress_penalty_requested.connect(func(amount: float) -> void: _stress_penalties.append(amount))
	return inventory


func _speedmin_duration_hours() -> float:
	var inventory: ConsumablesInventory = _new_inventory()
	inventory.add(SPEEDMIN.id, 1)
	inventory.use(SPEEDMIN.id)
	return inventory.get_remaining_game_hours()


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
