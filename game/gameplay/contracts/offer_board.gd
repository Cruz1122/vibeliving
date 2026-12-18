class_name OfferBoard
extends RefCounted
## Daily contract offers weighted by client esteem (#165).
##
## The board publishes up to 3 offers per day in Freelancer and Startup and up to
## 4 in Enterprise, picking clients by their own esteem: a happier client offers
## more often. It also publishes at most one client of the day, available from
## 09:00 to 17:00, and reports the aggregate reputation for display.
##
## The module does not own the client catalog (#193, stubbed until it lands), the
## contract catalog (#145) or the esteem values (they live in [ClientRelations]).
## It never gates offers by tool level, team level or the number of active
## projects. Client data is injected; every number comes from the config.

## Emitted after a day rolls, with the published offers.
signal offers_rolled(day: int, offers: Array)

## Emitted when the client of the day is published.
signal client_of_day_changed(client: Dictionary)

const STAGE_FREELANCER: StringName = &"freelancer"
const STAGE_STARTUP: StringName = &"startup"
const STAGE_ENTERPRISE: StringName = &"enterprise"

const WARNING_PREFIX: String = "OfferBoard"
const EMPTY_ID: StringName = &""

## Catalog fields that would gate an offer by equipment. The board never
## publishes them, because no card allows a tool or team requirement.
const STRIPPED_REQUIREMENTS: Array[StringName] = [
	&"required_tool_level", &"required_team_level",
]

const DEFAULT_CONFIG: Dictionary = {
	"offers_per_day": {
		STAGE_FREELANCER: 3,
		STAGE_STARTUP: 3,
		STAGE_ENTERPRISE: 4,
	},
	"client_of_day_start_hour": 9,
	"client_of_day_end_hour": 17,
}

var _clients: Array[Dictionary] = []
var _relations: ClientRelations
var _config: Dictionary = {}
var _is_configured: bool = false
var _stage: StringName = STAGE_FREELANCER
var _expected_client_count: int = 0
## Offer indexes per day and outreach answers; the session shares a saved one.
var _ledger: OfferLedger = OfferLedger.new()


## [param clients] is the client catalog: each entry needs `id`, `display_name`,
## `catalog`, `conditions`, `availability` and may carry an initial `esteem`.
func _init(clients: Array, relations: ClientRelations, config: Dictionary = {}) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_relations = relations
	_expected_client_count = clients.size()
	_clients = _parse_clients(clients)
	_is_configured = _validate()


func is_configured() -> bool:
	return _is_configured


## Shares [param ledger] (offer indexes, outreach answers and the client of the day)
## so they survive a new board (stage change) and a reload of the same day.
func use_ledger(ledger: OfferLedger) -> void:
	if ledger != null:
		_ledger = ledger


## Moves the board to one of the three documented stages.
func set_stage(stage: StringName) -> bool:
	if stage != STAGE_FREELANCER and stage != STAGE_STARTUP and stage != STAGE_ENTERPRISE:
		push_warning("%s: unknown stage '%s'" % [WARNING_PREFIX, stage])
		return false
	_stage = stage
	return true


func get_stage() -> StringName:
	return _stage


## Configured daily offer count for [param stage] (or the current stage when empty).
func get_offers_per_day(stage: StringName = EMPTY_ID) -> int:
	var target: StringName = _stage if stage == EMPTY_ID else stage
	return maxi(0, int(_config["offers_per_day"].get(target, 0)))


## Fame is a display flag that turns on with Enterprise.
func is_fame_active() -> bool:
	return _stage == STAGE_ENTERPRISE


## Rolls one game day. [param active_projects] is accepted for the caller's
## convenience and never blocks an offer: ten active projects still receive the
## full daily board. [param seed] makes the roll reproducible in tests.
func roll_day(day: int, active_projects: int = 0, seed: int = 0) -> Array[Dictionary]:
	if not _is_configured or day < 1:
		return []
	var candidates := _candidates_on(day)

	var offers: Array[Dictionary] = []
	var limit: int = get_offers_per_day(_stage)
	if not candidates.is_empty():
		var start_index: int = _ledger.take_indexes(day, limit)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(seed) * 1000003 + day + start_index * 7919
		for index: int in range(limit):
			var client: Dictionary = _pick_weighted(candidates, rng)
			offers.append(_make_offer(client, day, start_index + index, rng))
		_publish_client_of_day(candidates, rng, day)

	offers_rolled.emit(day, offers)
	return offers


## Makes sure [param day] has its client of the day, whether or not offers were rolled
## (a full board skips [method roll_day], and the street client does not depend on a
## free slot, CON-007). Returns today's client, or {} when nobody can offer.
func ensure_client_of_day(day: int, seed: int = 0) -> Dictionary:
	if not _is_configured or day < 1:
		return {}
	if int(_ledger.get_client_of_day().get("day", 0)) != day:
		var candidates := _candidates_on(day)
		if candidates.is_empty():
			return {}
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(seed) * 1000003 + day * 7919 + 101
		_publish_client_of_day(candidates, rng, day)
	return get_client_of_day()


## The answer to the player's outreach to [param client_id] on [param day] (OQ-08): an
## offer from the client's catalog, with a chance equal to its esteem out of 100, or an
## empty dictionary for a decline. A client off this board, one that cannot offer, or
## one that already answered today declines. [param seed] makes the roll reproducible.
func answer_outreach(client_id: StringName, day: int, seed: int = 0) -> Dictionary:
	if not _is_configured or day < 1 or _ledger.answered_outreach_on(client_id, day):
		return {}
	var client: Dictionary = {}
	for entry: Dictionary in _clients:
		if entry["id"] == client_id:
			client = entry
	if client.is_empty() or not _relations.can_offer(client_id):
		return {}
	_ledger.record_outreach(client_id, day)
	var index: int = _ledger.take_indexes(day, 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(seed) * 1000003 + day + index * 7919 + hash(client_id)
	if rng.randf() * 100.0 >= _relations.get_esteem(client_id):
		return {}
	return _make_offer(client, day, index, rng)


## Generates one contract offer directly from [param client_id]'s catalog on [param day]
## (CON-007, OQ-08 street client of the day). Shares the per-day offer ledger so ids stay
## unique. Returns an empty dictionary when the board is unconfigured or the client is
## unknown or ineligible to offer.
func make_client_offer(client_id: StringName, day: int, seed: int = 0) -> Dictionary:
	if not _is_configured or day < 1:
		return {}
	var client: Dictionary = {}
	for entry: Dictionary in _clients:
		if entry["id"] == client_id:
			client = entry
			break
	if client.is_empty() or not _relations.can_offer(client_id):
		return {}
	var index: int = _ledger.take_indexes(day, 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(seed) * 1000003 + day + index * 7919 + hash(client_id)
	return _make_offer(client, day, index, rng)


func get_clients() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for client: Dictionary in _clients:
		copy.append(client.duplicate(true))
	return copy


func get_client_of_day() -> Dictionary:
	return _ledger.get_client_of_day()


## Aggregate reputation for display only; the offer weight is per client.
func get_reputation() -> float:
	return _relations.get_reputation()


func _parse_clients(clients: Array) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	for entry: Variant in clients:
		if not (entry is Dictionary) or not _is_valid_client(entry):
			continue
		var client: Dictionary = entry.duplicate(true)
		if _relations != null and not _relations.has_client(client["id"]):
			_relations.register_client(client["id"], float(client.get("esteem", -1.0)))
		parsed.append(client)
	return parsed


func _is_valid_client(entry: Dictionary) -> bool:
	if not entry.has_all(["id", "display_name", "catalog", "conditions", "availability"]):
		return false
	if StringName(entry["id"]) == EMPTY_ID:
		return false
	if String(entry["display_name"]).is_empty():
		return false
	if not (entry["catalog"] is Array) or entry["catalog"].is_empty():
		return false
	for item: Variant in entry["catalog"]:
		if not (item is Dictionary):
			return false
	if not (entry["conditions"] is Dictionary):
		return false
	if not (entry["availability"] is Array):
		return false
	return true


func _validate() -> bool:
	if _relations == null:
		push_warning("%s: the board needs client relations" % WARNING_PREFIX)
		return false
	if _clients.is_empty() or _clients.size() != _expected_client_count:
		push_warning("%s: every client needs identity, catalog, conditions and availability" % WARNING_PREFIX)
		return false
	var seen: Dictionary[StringName, bool] = {}
	for client: Dictionary in _clients:
		var client_id: StringName = client["id"]
		if seen.has(client_id):
			push_warning("%s: duplicate client '%s'" % [WARNING_PREFIX, client_id])
			return false
		seen[client_id] = true
	for stage: StringName in [STAGE_FREELANCER, STAGE_STARTUP, STAGE_ENTERPRISE]:
		if not _config["offers_per_day"].has(stage) or int(_config["offers_per_day"][stage]) < 0:
			push_warning("%s: offers_per_day needs a non-negative count for '%s'" % [WARNING_PREFIX, stage])
			return false
	var start_hour: int = int(_config["client_of_day_start_hour"])
	var end_hour: int = int(_config["client_of_day_end_hour"])
	if start_hour < 0 or end_hour > 23 or start_hour >= end_hour:
		push_warning("%s: client of the day hours must be a valid range" % WARNING_PREFIX)
		return false
	return true


func _is_available(client: Dictionary, day: int) -> bool:
	var availability: Array = client["availability"]
	if availability.is_empty():
		return true
	return availability.has(day)


func _pick_weighted(candidates: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for client: Dictionary in candidates:
		total += maxf(_relations.get_esteem(client["id"]), 0.0)
	if total <= 0.0:
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	var roll: float = rng.randf_range(0.0, total)
	for client: Dictionary in candidates:
		roll -= maxf(_relations.get_esteem(client["id"]), 0.0)
		if roll <= 0.0:
			return client
	return candidates[candidates.size() - 1]


func _make_offer(client: Dictionary, day: int, index: int, rng: RandomNumberGenerator) -> Dictionary:
	var catalog: Array = client["catalog"]
	var base: Dictionary = catalog[rng.randi_range(0, catalog.size() - 1)]
	var offer: Dictionary = base.duplicate(true)
	for key: StringName in STRIPPED_REQUIREMENTS:
		offer.erase(key)
	var client_id: StringName = client["id"]
	offer["client_id"] = client_id
	offer["source_day"] = day
	offer["id"] = StringName("%s:%s:%d:%d" % [client_id, StringName(base.get("id", &"contract")), day, index])
	return offer


func _candidates_on(day: int) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for client: Dictionary in _clients:
		if _relations.can_offer(client["id"]) and _is_available(client, day):
			candidates.append(client)
	return candidates


## One client per day: a second roll on the same day (a Freelancer delivery
## tops the board up mid-day) keeps the client the player may already be talking to.
func _publish_client_of_day(candidates: Array[Dictionary], rng: RandomNumberGenerator, day: int) -> void:
	if int(_ledger.get_client_of_day().get("day", 0)) == day:
		return
	_ledger.set_client_of_day(_choose_client_of_day(candidates, rng, day))
	client_of_day_changed.emit(_ledger.get_client_of_day())


func _choose_client_of_day(candidates: Array[Dictionary], rng: RandomNumberGenerator, day: int) -> Dictionary:
	var client: Dictionary = _pick_weighted(candidates, rng)
	return {
		"client_id": client["id"],
		"display_name": client["display_name"],
		"day": day,
		"start_hour": int(_config["client_of_day_start_hour"]),
		"end_hour": int(_config["client_of_day_end_hour"]),
	}
