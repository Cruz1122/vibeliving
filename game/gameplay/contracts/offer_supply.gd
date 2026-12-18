class_name OfferSupply
extends RefCounted
## Stage-aware contract offer supply cadence (X-D5, BAL-D3).
##
## Owns how many offers are published at day start or after a Freelancer
## delivery, without depending on UI, session nodes or mission state. The caller
## passes the current stage and whether the tutorial one-contract cap is active.

const DEFAULT_CONFIG: Dictionary = {
	"freelancer_open_limit": 3,
	"tutorial_open_limit": 1,
	"first_board_day": 2,
}

## Statuses that count toward the tutorial one-contract cap. LATE is excluded
## so an overdue contract can never softlock the onboarding flow (X-D5).
const TUTORIAL_OPEN_STATUSES: Array[StringName] = [
	ContractsState.STATUS_OFFER,
	ContractsState.STATUS_NEGOTIATION,
	ContractsState.STATUS_ACTIVE,
	ContractsState.STATUS_READY,
]

## Statuses that count toward the Freelancer open limit once m06 is completed.
const FREELANCER_OPEN_STATUSES: Array[StringName] = [
	ContractsState.STATUS_OFFER,
	ContractsState.STATUS_NEGOTIATION,
	ContractsState.STATUS_ACTIVE,
	ContractsState.STATUS_READY,
	ContractsState.STATUS_LATE,
]

const MAX_ROLL_ATTEMPTS: int = 4

var _config: Dictionary = {}


func _init(config: Dictionary = {}) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)


func get_freelancer_open_limit(tutorial_cap_active: bool = false) -> int:
	var key: String = "tutorial_open_limit" if tutorial_cap_active else "freelancer_open_limit"
	return maxi(0, int(_config.get(key, DEFAULT_CONFIG[key])))


## Counts open Freelancer contracts according to the active cap rule.
func count_open_freelancer(contracts: ContractsState, tutorial_cap_active: bool = false) -> int:
	if contracts == null:
		return 0
	var statuses: Array[StringName] = TUTORIAL_OPEN_STATUSES if tutorial_cap_active else FREELANCER_OPEN_STATUSES
	var total: int = 0
	for status: StringName in statuses:
		total += contracts.get_ids_with_status(status).size()
	return total


## Returns how many offers should be published now for [param stage] on [param day].
func slots_to_publish(
	contracts: ContractsState,
	board: OfferBoard,
	day: int,
	stage: StringName,
	tutorial_cap_active: bool = false,
) -> int:
	if contracts == null or board == null or day < int(_config.get("first_board_day", 2)):
		return 0
	if stage == OfferBoard.STAGE_FREELANCER:
		var limit: int = get_freelancer_open_limit(tutorial_cap_active)
		return maxi(0, limit - count_open_freelancer(contracts, tutorial_cap_active))
	var daily_limit: int = board.get_offers_per_day(stage)
	var waiting_offers: int = contracts.get_ids_with_status(ContractsState.STATUS_OFFER).size()
	return maxi(0, daily_limit - waiting_offers)


## Rolls and registers offers up to [method slots_to_publish]. Returns the
## accepted offer definitions in publication order.
func publish(
	contracts: ContractsState,
	board: OfferBoard,
	day: int,
	stage: StringName,
	tutorial_cap_active: bool = false,
	seed: int = 0,
) -> Array[Dictionary]:
	if contracts != null and board != null and day >= int(_config.get("first_board_day", 2)):
		# The street client of the day does not depend on a free slot (CON-007): with a
		# full board they still show up, and the slot is checked when the player talks to them.
		board.ensure_client_of_day(day, seed)
	var slots: int = slots_to_publish(contracts, board, day, stage, tutorial_cap_active)
	if slots <= 0:
		return []
	var published: Array[Dictionary] = []
	for _attempt: int in range(MAX_ROLL_ATTEMPTS):
		if published.size() >= slots:
			break
		var rolled: Array[Dictionary] = board.roll_day(day, 0, seed)
		if rolled.is_empty():
			break
		for offer: Dictionary in rolled:
			if published.size() >= slots:
				break
			if contracts.add_offer(offer):
				published.append(offer)
	return published
