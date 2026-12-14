extends SceneTree
## Reproducible balance probe for #198 (ECO-019, ECO-021).
##
## Runs the real domain modules, prints the five abuse attempts and the
## Freelancer/Enterprise daily comparison, and records the current behaviour.
## The written record is docs/qa/balance_abuse_log.md.
##
## The vibecoding scenarios (Enter spam, Freelancer income, the player's desk in
## the supervision comparison) drive the real AppRoot: the laptop is opened
## through the world interaction, the timing bar advances in fixed physics-rate
## steps, and Enter reaches the ComputerScreen as an `attempt` input action. The
## zone, the ramp, the state modifiers and the miss penalties are the ones the
## player gets. No scenario calls VibecodingSession.attempt() directly.
##
## This is a characterization test: if the game closes one of the abuses, the
## corresponding check fails and the record must be updated with the new result.

const SessionContentScript := preload("res://game/app/session/session_content.gd")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const MAIN := preload("res://game/app/app_root.tscn")
const TOOL_LEVEL_I := &"1"
const TOOL_LEVEL_IV := &"4"
const FRAME_SECONDS := 1.0 / 60.0
const ZONE_SEED := 20261207
## Contract templates carry the client and the title the computer screen shows;
## the generated id keeps the work, the price and the deadline of the scenario.
const TEMPLATE_ID := "freelancer_01_pedidos_contradictorios"
const INTRO_UNITS := 20.0
## Blind Enter mashing: one press every 4 frames (15 presses a second).
const MASH_PRESS_FRAMES := 4
const MASH_SECONDS := 30.0
const FROZEN_PRESSES := 120
## One game day of vibecoding, 8 game hours of real bar time (30 s each).
const FREELANCER_DAY_SECONDS := 8.0 * GameClock.REAL_SECONDS_PER_GAME_HOUR
const FREELANCER_DAYS := 5
const FREELANCER_PRICE_PER_UNIT := 1013.0 / 168.75
## The aimed player presses inside the middle 60 % of the zone; every fourth
## press is a deliberate miss, which gives the 75 % accuracy of the reference.
const AIM_CENTRAL_SHARE := 0.6
const AIM_PRESS_COOLDOWN_SECONDS := 0.25
const AIM_MISS_EVERY := 4
const ENTERPRISE_DAYS := 5
const ENTERPRISE_PRICE_PER_UNIT := 16.0
const ENTERPRISE_STATIONS := 15

var _failures := 0
var _baseline_bars: Dictionary[StringName, float] = {}
var _save_path := "user://balance_abuses_%d.save" % OS.get_process_id()
var _aimed_hits_per_day := 0.0
var _freelancer_net_per_day := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var content: RefCounted = SessionContentScript.new()
	var app := await _boot_game()
	await _test_enter_spam(app)
	_test_showers(content)
	_test_debt()
	_test_mass_acceptance(content)
	await _test_freelancer_income(app, content)
	_test_supervision()
	_test_enterprise_income()
	_test_no_work()
	app.free()
	await create_timer(0.5).timeout
	for suffix: String in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_balance_abuses: five abuse attempts and the growth comparison recorded")
	quit(0 if _failures == 0 else 1)


## Abuse 1: Enter pressed without aiming. Three real-input variants against the
## 20-unit introduction contract and a long contract: a press train in one
## crossing (the bar stands still), 15 presses a second over 30 s, and an aimed
## player over the same 30 s for the comparison.
func _test_enter_spam(app: AppRoot) -> void:
	var flow: Node = app.get_node("SessionFlow")
	var frozen := await _run_scenario(app, flow, "abuse_frozen", INTRO_UNITS, {
		"mode": "mash", "interval": 1, "seconds": 0.0, "max_presses": FROZEN_PRESSES, "freeze_in_zone": true,
	})
	print("ABUSE enter_spam (frozen bar): %d presses in one crossing -> %d hits, %.1f/%.0f work units, ready=%s" % [
		frozen["presses"], frozen["hits"], frozen["work"], INTRO_UNITS, frozen["ready"],
	])
	var mash := await _run_scenario(app, flow, "abuse_mash", 100000.0, {
		"mode": "mash", "interval": MASH_PRESS_FRAMES, "seconds": MASH_SECONDS,
	})
	var aimed := await _run_scenario(app, flow, "abuse_aimed", 100000.0, {
		"mode": "aim", "seconds": MASH_SECONDS,
	})
	var buffed := await _run_scenario(app, flow, "abuse_buff", 100000.0, {
		"mode": "mash", "interval": MASH_PRESS_FRAMES, "seconds": MASH_SECONDS, "buff": true,
	})
	print("ABUSE enter_spam (15 Hz mash under the buff, %.0f s): %d presses over %d crossings -> %d hits, %.1f work, quality %+.1f, stress %+.2f" % [
		MASH_SECONDS, buffed["presses"], buffed["crossings"], buffed["hits"], buffed["work"],
		buffed["quality_delta"], buffed["stress_delta"],
	])
	print("ABUSE enter_spam (15 Hz mash, %.0f s): %d presses, %d hits (%.1f %%), %.1f work, quality %+.1f, stress %+.2f" % [
		MASH_SECONDS, mash["presses"], mash["hits"], _percent(mash["hits"], mash["presses"]),
		mash["work"], mash["quality_delta"], mash["stress_delta"],
	])
	print("ABUSE enter_spam (aimed, 75 %% accuracy, %.0f s): %d presses, %d hits (%.1f %%), %.1f work, quality %+.1f, stress %+.2f" % [
		MASH_SECONDS, aimed["presses"], aimed["hits"], _percent(aimed["hits"], aimed["presses"]),
		aimed["work"], aimed["quality_delta"], aimed["stress_delta"],
	])
	_check(frozen["presses"] > 0 and mash["presses"] > 0, "the real Enter input reaches the vibecoding session")
	_check(frozen["hits"] <= 1, "a press train in one crossing hits at most once: the zone jumps away after every hit")
	_check(not frozen["ready"], "pressing in one crossing does not finish the introduction contract")
	_check(mash["quality_delta"] < 0.0 and mash["stress_delta"] > 0.0, "blind mashing pays for its misses in quality and stress")
	_check(buffed["hits"] <= buffed["crossings"], "under the buff, mashing resolves at most one hit per crossing")
	_check(buffed["hits"] > 0 and buffed["quality_delta"] >= 0.0 and buffed["stress_delta"] <= 0.0, "ignored buff presses cost no quality or stress")
	_check(mash["quality_delta"] < aimed["quality_delta"] and mash["stress_delta"] > aimed["stress_delta"], "blind mashing costs more quality and stress than aiming")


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
## The desk figure uses the hits a day measured through the real input path.
func _test_supervision() -> void:
	var away := _enterprise_day(1, false)
	var watched := _enterprise_day(1, true)
	var player_own: float = _player_work_per_day(TOOL_LEVEL_IV, 2.0) * ENTERPRISE_PRICE_PER_UNIT
	var watched_gain: float = (float(watched["work"]) - float(away["work"])) / float(ENTERPRISE_DAYS) * ENTERPRISE_PRICE_PER_UNIT
	print("ABUSE supervision: team work/day away=%.1f, watched=%.1f, gain=%.0f lucas/day, player desk=%.0f lucas/day" % [
		float(away["work"]) / float(ENTERPRISE_DAYS), float(watched["work"]) / float(ENTERPRISE_DAYS), watched_gain, player_own,
	])
	_check(watched["work"] > away["work"], "observing the whole room raises team work")
	# At the real sweep floor an aimed player lands ~370 hits a day, so the desk
	# out-earns the supervision gain; the 1.3 % edge of the old 90-hit model is gone.
	_check(watched_gain < player_own, "with the hits a day measured through real input, the player's own desk out-earns supervising 15 stations")


## Freelancer reference through the real input path: the starting laptop and
## tool, an aimed player at 75 % accuracy, and 8 game hours (240 s) of bar time
## a day. Every day opens a fresh contract, so the ramp restarts like it does
## in a run that finishes a contract a day.
func _test_freelancer_income(app: AppRoot, content: RefCounted) -> void:
	var flow: Node = app.get_node("SessionFlow")
	var config: Dictionary = content.vibecoding_config()
	var hits_total := 0
	var work_total := 0.0
	var hit_rates: Array[float] = []
	for day: int in range(1, FREELANCER_DAYS + 1):
		var result := await _run_scenario(app, flow, "sim_freelancer_%d" % day, 100000.0, {
			"mode": "aim", "seconds": FREELANCER_DAY_SECONDS,
		})
		hits_total += int(result["hits"])
		work_total += float(result["work"])
		hit_rates.append(_percent(result["hits"], result["presses"]))
	var hits_per_day := float(hits_total) / float(FREELANCER_DAYS)
	var work_per_day := work_total / float(FREELANCER_DAYS)
	var gross_per_day := work_per_day * FREELANCER_PRICE_PER_UNIT
	var net_per_day := gross_per_day - 150.0 / float(FREELANCER_DAYS)
	_aimed_hits_per_day = hits_per_day
	print("FREELANCER: hits/day=%.1f, work/day=%.2f, gross/day=%.0f, tool renewal=150/5 days, net/day=%.0f, accuracy=%.1f %%, hit work=%.2f" % [
		hits_per_day, work_per_day, gross_per_day, net_per_day, hit_rates[0], float(config["hit_work_units"]),
	])
	_check(hits_per_day > 0.0, "an aimed player lands hits through the real input path")
	_check(is_equal_approx(work_per_day, hits_per_day * float(config["hit_work_units"]) * float(config["tool_factors"][TOOL_LEVEL_I]) * float(config["team_factors"][1])), "the work per day is hits times the data-driven work per hit")
	_check(net_per_day < gross_per_day, "the tool renewal is a real cost")
	_freelancer_net_per_day = net_per_day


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
	_check(net_per_day > _freelancer_net_per_day, "automated Enterprise out-earns the Freelancer reference")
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
	return _aimed_hits_per_day * float(config["hit_work_units"]) * float(config["tool_factors"][tool_level]) * equipment


func _add_contract(contracts: ContractsState, id: StringName, work: float, price: int, deadline: int) -> void:
	contracts.add_offer({
		"id": id,
		"client_id": StringName("sim_client_%s" % id),
		"work_required": work,
		"agreed_price": price,
		"deadline_days": deadline,
	})


## Boots a new game through the title, the character creator and the intro, like
## a player does, and returns the app with the world ready.
func _boot_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow: Node = app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	for beat: int in range(intro.get_beat_count() + 1):
		intro.skip_beat()
	await process_frame
	# No random event may interrupt a scenario.
	flow.events.from_save({"last_day": 999, "active": []})
	# Every scenario starts from the vitals of a fresh run, not from the last one.
	for bar_id: StringName in AppRoot.CANONICAL_BARS:
		_baseline_bars[bar_id] = app.get_player_vitals().get_bar_value(bar_id)
	return app


## Runs one vibecoding scenario on a fresh contract of [param work] units:
## opens the laptop through the world, plays the bar in 1/60 s steps and sends
## Enter as the `attempt` input action. Returns presses, hits, work and the
## quality and stress movement. [param plan] keys: mode ("aim" or "mash"),
## seconds, interval (frames between mash presses), max_presses, freeze_in_zone,
## buff (start the elucubración buff first).
func _run_scenario(app: AppRoot, flow: Node, key: String, work: float, plan: Dictionary) -> Dictionary:
	var contract_id := StringName("sim:%s:d1:%s" % [TEMPLATE_ID, key])
	var data: ContractData = flow._content.get_contract(contract_id)
	flow.contracts.add_offer({
		"id": contract_id,
		"client_id": data.client_id,
		"work_required": work,
		"agreed_price": int(work * FREELANCER_PRICE_PER_UNIT),
		"deadline_days": 30,
	})
	flow.contracts.accept(contract_id, 1)
	for bar_id: StringName in _baseline_bars:
		app.get_player_vitals().set_bar_value(bar_id, _baseline_bars[bar_id])
	var quality_before: float = flow.contracts.get_quality(contract_id)
	var stress_before: float = app.get_player_vitals().get_bar_value(&"stress")
	# The zone placement is the only random input; a fixed seed makes the run repeat.
	flow._vibecoding._rng.seed = ZONE_SEED
	await _interact(app, &"computer")
	var computer: Control = app.presentation_mount.get_node("ComputerScreen")
	_check(computer.is_session_running(), "%s: the laptop starts a vibecoding session" % key)
	if plan.get("buff", false):
		# The shower forces the elucubración buff; the bar stays valid everywhere.
		_check(flow._wellbeing.shower(), "%s: the shower starts the elucubración buff" % key)
	var bar: Control = computer.get_node("%TimingBar")
	var cues: Dictionary = {"hit": 0, "miss": 0}
	var on_cue := func(cue: StringName) -> void:
		if cues.has(String(cue)):
			cues[String(cue)] += 1
	computer.feedback_cue_requested.connect(on_cue)
	var presses := 0
	var elapsed := 0.0
	var frames := 0
	var last_press := -INF
	var max_presses: int = plan.get("max_presses", 1 << 30)
	var seconds: float = plan["seconds"]
	if plan.get("freeze_in_zone", false):
		# Walk the bar into the zone, then stop advancing it: every press lands at
		# the same indicator position, in the same crossing.
		while computer.is_session_running() and not _in_zone(computer, bar, 1.0) and elapsed < 10.0:
			bar.advance(FRAME_SECONDS)
			elapsed += FRAME_SECONDS
		elapsed = 0.0
	while computer.is_session_running() and presses < max_presses:
		if not plan.get("freeze_in_zone", false):
			if elapsed >= seconds:
				break
			bar.advance(FRAME_SECONDS)
			elapsed += FRAME_SECONDS
		frames += 1
		var press := false
		if plan["mode"] == "mash":
			press = frames % int(plan["interval"]) == 0
		else:
			press = _aimed_press_due(computer, bar, presses, elapsed - last_press)
		if press:
			_press_attempt()
			presses += 1
			last_press = elapsed
	computer.feedback_cue_requested.disconnect(on_cue)
	var result := {
		"presses": presses,
		"hits": cues["hit"],
		"misses": cues["miss"],
		"work": flow.contracts.get_work_done(contract_id),
		"quality_delta": flow.contracts.get_quality(contract_id) - quality_before,
		"stress_delta": app.get_player_vitals().get_bar_value(&"stress") - stress_before,
		"ready": flow.contracts.get_status(contract_id) == ContractsState.STATUS_READY,
		"seconds": elapsed,
		"crossings": bar.get_crossing_index() + 1,
	}
	flow._wellbeing.advance_real_time(GameClock.REAL_SECONDS_PER_DAY)
	computer.computer_close_requested.emit()
	flow.contracts.cancel(contract_id)
	return result


## The aimed player waits until the indicator is inside the central share of the
## zone; every AIM_MISS_EVERY-th press goes to the far side of the bar instead.
func _aimed_press_due(computer: Control, bar: Control, presses: int, since_last: float) -> bool:
	if since_last < AIM_PRESS_COOLDOWN_SECONDS:
		return false
	var zone: Vector2 = computer.get_zone()
	var position: float = bar.get_indicator_position()
	if (presses + 1) % AIM_MISS_EVERY == 0:
		return absf(position - (zone.x + zone.y) * 0.5) > (zone.y - zone.x)
	return _in_zone(computer, bar, AIM_CENTRAL_SHARE)


func _in_zone(computer: Control, bar: Control, share: float) -> bool:
	var zone: Vector2 = computer.get_zone()
	var half := (zone.y - zone.x) * 0.5 * share
	return absf(bar.get_indicator_position() - (zone.x + zone.y) * 0.5) <= half


## Enter as the player presses it: the `attempt` action reaches the screen
## through the viewport, so the screen's own input handling decides.
func _press_attempt() -> void:
	var event := InputEventAction.new()
	event.action = &"attempt"
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player := app.world_mount.get_node("FpsController") as FpsController
	if player.is_lying():
		player.wake_up()
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	# Try each side because some objects sit against a wall.
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


func _percent(part: int, whole: int) -> float:
	return 100.0 * float(part) / float(maxi(whole, 1))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_balance_abuses: %s" % message)
