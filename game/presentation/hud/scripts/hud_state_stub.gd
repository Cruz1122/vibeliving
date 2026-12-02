extends Node
## Simulated balance, clock and quick access for the HUD playground and tests (#136).
## It mirrors the published names of GameClock (docs/contracts/core_clock.md, #109) and
## EconomyState.balance_changed (#115); the quick access half has no domain owner yet.
## It holds values set by hand and applies no rules: no prices, no effects, no real time.
## Delete it once the real modules can be connected.

signal balance_changed(balance: int)
signal hour_changed(hour: int)
signal day_changed(day: int)
signal day_locked
signal quick_slot_count_changed(slot_id: StringName, count: int)
signal quick_slot_selected(slot_id: StringName)

const MINUTES_PER_HOUR: int = 60
const HOURS_PER_DAY: int = 24
const WAKE_HOUR: int = 8
## Minutes from 08:00 to 04:00, as in GameClock.
const DAY_MINUTES: int = 20 * MINUTES_PER_HOUR

var balance: int = -80
var selected_slot: StringName = &"phone"
var counts: Dictionary[StringName, int] = {&"papas": 3, &"speedmin": 1, &"human": 0}
var _day: int = 1
var _minutes: int = 0


func simulate_balance(value: int) -> void:
	balance = value
	balance_changed.emit(balance)


## Moves the clock to [param minutes] after 08:00, like GameClock.advance() would.
func simulate_minutes(minutes: int) -> void:
	var was_locked: bool = is_locked()
	_minutes = clampi(minutes, 0, DAY_MINUTES)
	hour_changed.emit(get_hour())
	if is_locked() and not was_locked:
		day_locked.emit()


func sleep() -> void:
	_day += 1
	_minutes = 0
	day_changed.emit(_day)


func get_day() -> int:
	return _day


func get_hour() -> int:
	return (WAKE_HOUR + floori(_minutes / float(MINUTES_PER_HOUR))) % HOURS_PER_DAY


func get_minute() -> int:
	return _minutes % MINUTES_PER_HOUR


func get_minutes_awake() -> int:
	return _minutes


func is_locked() -> bool:
	return _minutes >= DAY_MINUTES


func simulate_count(slot_id: StringName, count: int) -> void:
	counts[slot_id] = maxi(count, 0)
	quick_slot_count_changed.emit(slot_id, counts[slot_id])


## Accepts every selection request, like R1 answering the HUD intent.
func select_slot(slot_id: StringName) -> void:
	selected_slot = slot_id
	quick_slot_selected.emit(slot_id)
