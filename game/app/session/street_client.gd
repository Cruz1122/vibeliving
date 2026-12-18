extends RefCounted
## Coordinates OfferBoard's daily street client (CON-007, OQ-08): spawns the
## client on the sidewalk between start_hour and end_hour through ClientVisits,
## routes E interaction to a real contract offer on the normal phone accept flow,
## and sends the visitor away once the window closes or the offer is resolved.
##
## One client per day, one offer per client. The offer takes a slot from
## OfferSupply like any phone offer: the caller passes how many are free, and with
## none the client still stands on the street but has nothing to give until a slot
## frees. The encounter lives in the shared OfferLedger, so a reload or a stage
## change neither respawns a client who already left nor lets them offer twice.

const ClientVisits := preload("res://game/app/session/client_visits.gd")
const SessionContent := preload("res://game/app/session/session_content.gd")

const LINE_FULL := "Veo que ya tienes bastantes proyectos abiertos. Termina alguno y vuelve a hablarme."
const LINE_ALREADY_OFFERED := "Ya te dije lo que tenía para hoy."

var visits := ClientVisits.new()
var _ledger: OfferLedger
## The day whose client was already scheduled: a repeated signal for it is ignored.
var _scheduled_day: int = 0
var _offer_id: StringName = &""
var _offer_day: int = 0
var _done_day: int = 0


func _init(ledger: OfferLedger = null) -> void:
	_ledger = ledger if ledger != null else OfferLedger.new()


## Schedules the client of the day. The board announces the same client again when a
## Freelancer delivery tops the offers up mid-day: that must not dismiss the client
## the player is looking at, so a day is scheduled once. [param force] re-schedules
## it anyway, which a reload or a stage change needs (the visitor or the board is new).
func on_client_of_day(
	info: Dictionary,
	content: SessionContent,
	place: StringName,
	world: Node,
	current_day: int,
	hour_float: float,
	force: bool = false,
) -> void:
	var client_id: StringName = StringName(info.get("client_id", &""))
	var visit_day: int = int(info.get("day", 0))
	if client_id == &"" or visit_day < 1 or content == null:
		clear()
		return
	if visit_day == _scheduled_day and not force:
		return
	var profile := content.get_client(client_id)
	if profile == null:
		clear()
		return
	var start_hour: int = int(info.get("start_hour", 9))
	var end_hour: int = int(info.get("end_hour", 17))
	_load_encounter(visit_day)
	_scheduled_day = visit_day
	if _done_day == visit_day:
		visits.clear()
		return
	visits.schedule_street(visit_day, profile, place, start_hour, end_hour)
	tick(world, current_day, hour_float)


func tick(world: Node, current_day: int, hour_float: float) -> void:
	var change := visits.tick_street(world, current_day, hour_float)
	if change == "leave":
		dismiss_to_street(world)


func on_day(current_day: int, world: Node) -> void:
	if _offer_day != current_day:
		_offer_id = &""
		_offer_day = 0
	visits.on_day(current_day, world)


func clear() -> void:
	_offer_id = &""
	_offer_day = 0
	_done_day = 0
	_scheduled_day = 0
	visits.clear()


## Registers (or reuses today's open) contract offer from the active street client.
## [param open_slots] is what [OfferSupply] allows now; with none the client has
## nothing to give (see [method refusal_line]). Nothing is consumed in that case, so
## talking again once a slot frees works.
func request_offer(
	target: Node,
	offers: OfferBoard,
	contracts: ContractsState,
	current_day: int,
	open_slots: int,
) -> StringName:
	if not is_talking_to(target) or offers == null or contracts == null:
		return &""
	if _offer_id != &"" and _offer_day == current_day \
			and contracts.get_status(_offer_id) == ContractsState.STATUS_OFFER:
		return _offer_id
	if _offer_id != &"" or _done_day == current_day or open_slots <= 0:
		return &""
	var offer: Dictionary = offers.make_client_offer(visits.client_id, current_day)
	if offer.is_empty() or not contracts.add_offer(offer):
		return &""
	_offer_id = offer["id"]
	_offer_day = current_day
	_ledger.record_street_encounter(current_day, _offer_id, false)
	return _offer_id


## True when [param target] is the street client that is on the street and can talk.
func is_talking_to(target: Node) -> bool:
	return target != null and is_instance_valid(visits.visitor) and not visits.visitor.is_leaving() \
		and target.get_parent() == visits.visitor


## What the client says when [method request_offer] returned nothing for [param target]
## ("" when the target is not the street client).
func refusal_line(target: Node) -> String:
	if not is_talking_to(target):
		return ""
	return LINE_ALREADY_OFFERED if _offer_id != &"" else LINE_FULL


func on_offer_resolved(contract_id: StringName, world: Node) -> void:
	if contract_id == &"" or contract_id != _offer_id:
		return
	_done_day = _offer_day
	_ledger.record_street_encounter(_offer_day, &"", true)
	_offer_id = &""
	dismiss_to_street(world)


func dismiss_to_street(world: Node) -> void:
	if not is_instance_valid(visits.visitor):
		visits.clear()
		return
	if world == null or not visits.begin_exit(visits.street_exit_goals(world, visits.visitor.exit_anchor())):
		visits.clear()


func _load_encounter(day: int) -> void:
	var saved := _ledger.get_street_encounter(day)
	_offer_id = StringName(saved.get("offer_id", &""))
	_offer_day = day if _offer_id != &"" else 0
	_done_day = day if bool(saved.get("done", false)) else 0
