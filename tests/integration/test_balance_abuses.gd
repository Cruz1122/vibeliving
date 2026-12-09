extends SceneTree
## Reproducible balance probe for #198 (ECO-019, ECO-021).
##
## Runs the real domain modules, prints the five abuse attempts and the
## Freelancer/Enterprise daily comparison, and records the current behaviour.
## The written record is docs/qa/balance_abuse_log.md.
##
## This is a characterization test: if the game closes one of the abuses, the
## corresponding check fails and the record must be updated with the new result.

const SessionContentScript := preload("res://game/app/session/session_content.gd")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const TOOL_LEVEL_II := &"2"
const TOOL_LEVEL_IV := &"4"
const ENTER_SPAM_ATTEMPTS := 120
const FREELANCER_DAYS := 5
const ENTERPRISE_DAYS := 5
const FREELANCER_HITS_PER_DAY := 90
const ENTERPRISE_PRICE_PER_UNIT := 16.0
const ENTERPRISE_STATIONS := 15

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var content: RefCounted = SessionContentScript.new()
	_test_enter_spam()
	_test_showers(content)
	_test_debt()
	_test_mass_acceptance(content)
	_test_supervision()
	_test_freelancer_income(content)
	_test_enterprise_income()
	_test_no_work()
	if _failures == 0:
		print("PASS test_balance_abuses: five abuse attempts and the growth comparison recorded")
	quit(0 if _failures == 0 else 1)


## Abuse 1: every Enter press in one crossing adds work (VIB-008 expects one
## valid attempt per crossing).
func _test_enter_spam() -> void:
	var economy := EconomyState.new(0)
	var contracts := ContractsState.new()
	_add_contract(contracts, &"abuse_enter_spam", 20.0, 200, 3)
	contracts.accept(&"abuse_enter_spam", 1)
	var attributes := ProtagonistAttributes.new()
	var session := VibecodingSession.new(_freelancer_config(), null, attributes)
	_check(session.start(&"abuse_enter_spam", &"abuse_station", contracts.create_view(&"abuse_enter_spam"), &"1", 1), "the spam session starts")
	var presses := 0
	while session.is_active() and presses < ENTER_SPAM_ATTEMPTS:
		session.attempt(session.get_zone_center())
		presses += 1
	var work := contracts.get_work_done(&"abuse_enter_spam")
	print("ABUSE enter_spam: %d presses in one crossing -> %.1f/20 work units, status=%s" % [presses, work, contracts.get_status(&"abuse_enter_spam")])
	_check(presses == 20 and is_equal_approx(work, 20.0), "Enter spam currently finishes the 20-unit contract in one crossing")
	_check(contracts.get_status(&"abuse_enter_spam") == ContractsState.STATUS_READY, "the spam contract becomes ready without waiting for a crossing")


## Abuse 2: the shower is sold, but the current build has no interaction that
## could be restarted. WEL-011 already defines the cap once it lands.
func _test_showers(content: RefCounted) -> void:
	var economy := EconomyState.new(1000)
	var inventory := ShopInventory.new(economy, content.shop_catalog())
	var result := inventory.purchase(&"ntronix", &"ducha", &"freelancer")
	print("ABUSE showers: purchase=%s, owned=%d, balance=%d, interaction=%s" % [
		result if not result.is_empty() else "ok",
		inventory.count_owned(&"ducha"),
		economy.get_balance(),
		"absent",
	])
	_check(result.is_empty() and inventory.count_owned(&"ducha") == 1 and economy.get_balance() == 500, "the shower is a real 500-luca purchase")
	var flow_probe: Node = SessionFlowScript.new()
	var script: Script = flow_probe.get_script()
	var shower_methods: Array[String] = []
	for method: Dictionary in script.get_script_method_list():
		if "shower" in String(method["name"]).to_lower():
			shower_methods.append(String(method["name"]))
	flow_probe.free()
	_check(shower_methods.is_empty(), "SessionFlow exposes no shower interaction to spam")


## Abuse 3: debt never blocks the run and never earns free money. A voluntary
## purchase still needs the full price, while an obligation can go negative.
func _test_debt() -> void:
	var economy := EconomyState.new(-80)
	_check(not economy.try_purchase(500, &"debt_shower"), "a 500-luca shower is refused at -80")
	_check(economy.charge_obligation(550, &"debt_salary"), "an obligation can push the balance below zero")
	_check(economy.get_balance() == -630, "the debt is exactly -630, with no interest")
	_check(not economy.try_purchase(500, &"debt_shower_retry"), "the purchase stays refused while the balance is negative")
	economy.charge_obligation(1000000, &"debt_overflow_probe")
	_check(economy.get_balance() == -1000630, "a very large obligation is exact and never overflows")
	print("ABUSE debt: -80 -> -630 after a 550 salary; 500 purchase refused; no interest, no bankruptcy")
	_check(not economy.try_purchase(1, &"debt_last_luca"), "debt does not become purchasing power")


## Abuse 4: the offer board publishes three offers a day and the contract state
## accepts every one. Nothing expires them at the end of the day.
func _test_mass_acceptance(content: RefCounted) -> void:
	var relations := ClientRelations.new()
	var board := OfferBoard.new(content.clients_for_stage(&"freelancer"), relations, {})
	board.set_stage(OfferBoard.STAGE_FREELANCER)
	var contracts := ContractsState.new()
	var accepted_ids: Array[StringName] = []
	for day: int in range(1, 6):
		for offer: Dictionary in board.roll_day(day, 0, 42):
			if contracts.add_offer(offer) and contracts.accept(offer["id"], day):
				accepted_ids.append(offer["id"])
	var active := contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size()
	var total_work := 0.0
	var total_price := 0
	for contract_id: StringName in accepted_ids:
		total_work += contracts.get_work_required(contract_id)
		total_price += contracts.get_agreed_price(contract_id)
	for day: int in range(6, 12):
		contracts.advance_day(day)
	var late := contracts.get_ids_with_status(ContractsState.STATUS_LATE).size()
	print("ABUSE mass_acceptance: %d offers (%.0f work, %d lucas), %d active, %d late; player capacity 5 days=%.0f work" % [
		accepted_ids.size(), total_work, total_price, active, late, 168.75 * 5.0,
	])
	_check(accepted_ids.size() == 15 and active == 15, "the board and the contract state accept 15 offers in 5 days with no cap")
	_check(total_work > 168.75 * 5.0, "the mass-accepted backlog exceeds what the player can work in 5 days")
	_check(late == 15, "every mass-accepted offer turns late when its deadline passes")


## Abuse 5: standing in the room observes every employee at once, so a large
## team gains more from the 1.1 factor than the player can earn at their own desk.
func _test_supervision() -> void:
	var away := _enterprise_day(1, false)
	var watched := _enterprise_day(1, true)
	var player_own: float = _player_work_per_day(TOOL_LEVEL_IV, 2.0) * ENTERPRISE_PRICE_PER_UNIT
	var watched_gain: float = (float(watched["work"]) - float(away["work"])) / float(ENTERPRISE_DAYS) * ENTERPRISE_PRICE_PER_UNIT
	print("ABUSE supervision: team work/day away=%.1f, watched=%.1f, gain=%.0f lucas/day, player desk=%.0f lucas/day" % [
		float(away["work"]) / float(ENTERPRISE_DAYS), float(watched["work"]) / float(ENTERPRISE_DAYS), watched_gain, player_own,
	])
	_check(watched["work"] > away["work"], "observing the whole room raises team work")
	_check(watched_gain > player_own, "with 15 stations in one room, supervising pays more than the player's own desk at the current equipment model")


## Freelancer reference: 75 % accuracy, 8 game hours, tool II and a desktop
## computer. 120 attempts a day, 90 hits of 1.875 work units.
func _test_freelancer_income(content: RefCounted) -> void:
	var config: Dictionary = content.vibecoding_config()
	config["team_factors"] = {1: 1.25}
	var economy := EconomyState.new(0)
	var contracts := ContractsState.new()
	var attributes := ProtagonistAttributes.new()
	var attributes_work := 0.0
	for day: int in range(1, FREELANCER_DAYS + 1):
		var contract_id := StringName("sim_freelancer_%d" % day)
		_add_contract(contracts, contract_id, 168.75, 1013, 2)
		contracts.accept(contract_id, day)
		var session := VibecodingSession.new(config, null, attributes)
		_check(session.start(contract_id, &"sim_freelancer_station", contracts.create_view(contract_id), TOOL_LEVEL_II, 1), "the Freelancer session starts")
		for attempt: int in range(ENTER_SPAM_ATTEMPTS):
			if not session.is_active():
				break
			session.attempt(session.get_zone_center() if attempt % 4 != 3 else _outside_zone(session))
		attributes_work = contracts.get_work_done(contract_id)
		_check(is_equal_approx(attributes_work, 168.75), "a Freelancer day produces 168.75 work units")
		_check(contracts.deliver(contract_id, economy), "the Freelancer contract pays on time")
	var gross := economy.get_balance()
	economy.try_purchase(150, &"sim_freelancer_tool_renewal")
	var net := economy.get_balance()
	print("FREELANCER: work/day=%.2f, gross/day=%.2f, tool renewal=150/5 days, net/day=%.2f" % [
		attributes_work, float(gross) / float(FREELANCER_DAYS), float(net) / float(FREELANCER_DAYS),
	])
	_check(gross == 5065, "five Freelancer days pay 5,065 lucas at the data-driven 1.875 work per hit")
	_check(net < gross, "the tool renewal is a real cost")


func _test_enterprise_income() -> void:
	var away := _enterprise_day(1, false)
	var gross_per_day: float = float(away["work"]) / float(ENTERPRISE_DAYS) * ENTERPRISE_PRICE_PER_UNIT
	var costs_per_day: float = (float(away["payroll"]) + float(away["renewals"])) / float(ENTERPRISE_DAYS)
	var net_per_day: float = gross_per_day - costs_per_day
	print("ENTERPRISE: work/day=%.1f, gross/day=%.0f, payroll/day=%.0f, renewals/day=%.0f, net/day=%.0f" % [
		float(away["work"]) / float(ENTERPRISE_DAYS), gross_per_day, float(away["payroll"]) / float(ENTERPRISE_DAYS),
		float(away["renewals"]) / float(ENTERPRISE_DAYS), net_per_day,
	])
	_check(away["work"] > 0.0, "the automated team produces work without the player")
	_check(net_per_day > 1012.0, "automated Enterprise out-earns the Freelancer reference")
	_check(away["payroll"] == 22500 and away["renewals"] == 15000, "five days charge 22,500 payroll and 15,000 renewals once")


## A run with no work and no staff never earns anything.
func _test_no_work() -> void:
	var economy := EconomyState.new(-80)
	var progression := CompanyProgression.new(economy)
	var contracts := ContractsState.new()
	var company := CompanyState.new(economy, progression, contracts, func(_chance: float) -> bool: return false)
	for day: int in range(2, 7):
		company.advance_day(day)
	print("NO WORK: 5 days without touching anything -> balance=%d, contracts=%d" % [economy.get_balance(), contracts.get_contract_ids().size()])
	_check(economy.get_balance() == -80, "five idle days leave the starting balance untouched")
	_check(contracts.get_contract_ids().is_empty(), "an idle run delivers nothing")


## Runs five 09:00-19:00 days with the reference 15-station, 15-employee team.
## Returns the work, the payroll and the renewals charged by the real modules.
func _enterprise_day(stage_day: int, observed: bool) -> Dictionary:
	var economy := EconomyState.new(200000)
	var progression := CompanyProgression.new(economy)
	_check(progression.try_promote(&"startup", stage_day), "the simulation buys Startup")
	_check(progression.try_promote(&"enterprise", stage_day), "the simulation buys Enterprise")
	var contracts := ContractsState.new()
	_add_contract(contracts, &"sim_enterprise", 1000000.0, 16000000, 30)
	contracts.accept(&"sim_enterprise", stage_day)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var company := CompanyState.new(economy, progression, contracts, func(chance: float) -> bool: return rng.randf() < chance)
	_check(company.from_save(_enterprise_save()), "the simulation loads 15 stations and the reference team")
	if observed:
		company.set_player_room(&"office")
	var before := economy.get_balance()
	for day: int in range(stage_day, stage_day + ENTERPRISE_DAYS):
		for hour: int in range(10, 20):
			company.advance_hour(hour)
		company.advance_day(day + 1)
	var work := contracts.get_work_done(&"sim_enterprise")
	var payroll := 0
	var renewals := 0
	for movement: StringName in economy.to_save()["applied_ids"]:
		if String(movement).begins_with("company_payroll_"):
			payroll += 4500
		elif String(movement).begins_with("company_renewal_"):
			renewals += 80 if String(movement).ends_with("_base") else 920
	return {
		"work": work,
		"balance_delta": economy.get_balance() - before,
		"payroll": payroll,
		"renewals": renewals,
	}


func _enterprise_save() -> Dictionary:
	var stations: Dictionary[StringName, Dictionary] = {}
	var employees: Dictionary[StringName, Dictionary] = {}
	var station_ids: Array[StringName] = []
	for index: int in range(ENTERPRISE_STATIONS):
		var station_id := StringName("sim_station_%d" % index)
		station_ids.append(station_id)
		stations[station_id] = {"room": &"office", "tier": 4, "renewal_day": 6, "player": false}
	var mix: Array[Dictionary] = []
	for index: int in range(5):
		mix.append({"name": "Junior %d" % index, "level": &"junior", "salary": 150, "rate": 4.0, "productivity": 0.55, "discipline": 0.75, "scrolltok": 0.35})
	for index: int in range(4):
		mix.append({"name": "Coordinador %d" % index, "level": &"intermediate", "salary": 300, "rate": 6.0, "productivity": 0.6, "discipline": 0.7, "scrolltok": 0.3})
	for index: int in range(3):
		mix.append({"name": "Experto %d" % index, "level": &"intermediate", "salary": 300, "rate": 6.0, "productivity": 0.5, "discipline": 0.25, "scrolltok": 0.85})
	for index: int in range(3):
		mix.append({"name": "Senior %d" % index, "level": &"senior", "salary": 550, "rate": 9.0, "productivity": 0.9, "discipline": 0.6, "scrolltok": 0.4})
	for index: int in range(mix.size()):
		var employee_id := StringName("sim_employee_%d" % index)
		var record: Dictionary = mix[index].duplicate()
		record["station"] = station_ids[index]
		record["project"] = &"sim_enterprise"
		record["distracted"] = false
		employees[employee_id] = record
	var hired: Array[StringName] = []
	return {
		"day": 1,
		"stations": stations,
		"employees": employees,
		"hired_today": hired,
		"next_employee": mix.size() + 1,
		"tool_purchases": 0,
		"negative_days": 0,
	}


func _freelancer_config() -> Dictionary:
	var content: RefCounted = SessionContentScript.new()
	return content.vibecoding_config()


func _player_work_per_day(tool_level: StringName, equipment: float) -> float:
	var config := _freelancer_config()
	return float(FREELANCER_HITS_PER_DAY) * float(config["hit_work_units"]) * float(config["tool_factors"][tool_level]) * equipment


func _add_contract(contracts: ContractsState, id: StringName, work: float, price: int, deadline: int) -> void:
	contracts.add_offer({
		"id": id,
		"client_id": StringName("sim_client_%s" % id),
		"work_required": work,
		"agreed_price": price,
		"deadline_days": deadline,
	})


## The end of the bar farther from the zone: a sure miss now that the zone
## moves after every hit (19_state_modifiers.md, section 4).
func _outside_zone(session: VibecodingSession) -> float:
	return 1.0 if session.get_zone_center() < 0.5 else 0.0


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_balance_abuses: %s" % message)
