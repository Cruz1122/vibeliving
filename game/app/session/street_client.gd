extends RefCounted
## Coordinates OfferBoard's daily street client (CON-007, OQ-08): spawns the
## client on the sidewalk between start_hour and end_hour through ClientVisits,
## routes E interaction to a real contract offer on the normal phone accept flow,
## and sends the visitor away once the window closes or the offer is resolved.

const ClientVisits := preload("res://game/app/session/client_visits.gd")
const SessionContent := preload("res://game/app/session/session_content.gd")

var visits := ClientVisits.new()
var _offer_id: StringName = &""
var _offer_day: int = 0


func on_client_of_day(
	info: Dictionary,
	content: SessionContent,
	place: StringName,
	world: Node,
	current_day: int,
	hour_float: float,
) -> void:
	var client_id: StringName = StringName(info.get("client_id", &""))
	var visit_day: int = int(info.get("day", 0))
	if client_id == &"" or visit_day < 1 or content == null:
		clear()
		return
	var profile := content.get_client(client_id)
	if profile == null:
		clear()
		return
	var start_hour: int = int(info.get("start_hour", 9))
	var end_hour: int = int(info.get("end_hour", 17))
	_offer_id = &""
	_offer_day = 0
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
	visits.clear()


## Registers (or reuses today's open) contract offer from the active street client.
func request_offer(
	target: Node,
	offers: OfferBoard,
	contracts: ContractsState,
	current_day: int,
) -> StringName:
	if not is_instance_valid(visits.visitor) or visits.visitor.is_leaving():
		return &""
	if target == null or target.get_parent() != visits.visitor:
		return &""
	if offers == null or contracts == null:
		return &""
	if _offer_id != &"" and _offer_day == current_day \
			and contracts.get_status(_offer_id) == ContractsState.STATUS_OFFER:
		return _offer_id
	var offer: Dictionary = offers.make_client_offer(visits.client_id, current_day)
	if offer.is_empty() or not contracts.add_offer(offer):
		return &""
	_offer_id = offer["id"]
	_offer_day = current_day
	return _offer_id


func on_offer_resolved(contract_id: StringName, world: Node) -> void:
	if contract_id == &"" or contract_id != _offer_id:
		return
	_offer_id = &""
	dismiss_to_street(world)


func dismiss_to_street(world: Node) -> void:
	if not is_instance_valid(visits.visitor):
		return
	if world == null or not visits.begin_exit(visits.street_exit_goals(world, visits.visitor.exit_anchor())):
		visits.clear()
