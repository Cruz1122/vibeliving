extends SceneTree
## Content test for the full mission chain. Run:
##   godot --headless --path . -s res://game/content/missions/tests/test_mission_chain.gd

const CHAIN_PATH := "res://game/content/missions/mission_chain.tres"
const EXPECTED_MISSIONS := 12
## The chain follows the real play order: intro loop, first meeting, phone,
## Startup and Enterprise. The ids kept their old names where the save needed it.
const EXPECTED_ORDER: Array[StringName] = [
	&"m01_first_steps", &"m02_phone_unemployment", &"m04_dashboard_nobody_asked",
	&"m05_sleep_for_the_weak", &"m03_basic_consumerism", &"m07_home_showroom",
	&"m06_boss_does_not_love_you", &"m08_dopamine_express", &"m09_startup_pretend",
	&"m10_people_pretending", &"m12_better_tools_same_vices",
	&"m13_enterprise_top_floor",
]
const SPOILERS: PackedStringArray = [
	"admiria", "14 días", "14 dias", "catorce", "epílogo", "epilogo",
	"créditos", "creditos", "cuenta regresiva",
]

const PhoneAppCatalog = preload("res://game/core/phone/phone_app_catalog.gd")
## Tasks that introduce a mechanic and must explain it (T-512 plus the M01 inventory step).
const BRIEFED: Array[Array] = [
	[&"m01_first_steps", &"inventory"], [&"m03_basic_consumerism", &"read_bars"],
	[&"m04_dashboard_nobody_asked", &"hit"], [&"m06_boss_does_not_love_you", &"start"],
	[&"m07_home_showroom", &"meeting_chairs"], [&"m09_startup_pretend", &"station"],
	[&"m09_startup_pretend", &"hire"], [&"m10_people_pretending", &"assign"],
	[&"m10_people_pretending", &"daily"], [&"m12_better_tools_same_vices", &"project"],
	[&"m13_enterprise_top_floor", &"policy"],
]
## Highlights the session resolves: the four HUD bars, the quick access bar and
## the reticle (something in the world or on the phone).
const BRIEFING_TARGETS: Array[StringName] = [
	&"dopamine", &"rumination", &"sleep", &"stress", &"quick_access", &"reticle",
]
const COORDINATOR_PATH := "res://game/content/balance/employees/employee_coordinador_reuniones.tres"
const SHOP_DIR := "res://game/content/balance/shop/"
const STARTUP_CONTRACT_DIR := "res://game/content/contracts/startup/"
const OPENVIBE_PATH := "res://game/content/balance/tools/tool_tier_2_openvibe.tres"

var _failures := 0


func _initialize() -> void:
	var chain: MissionChainData = load(CHAIN_PATH) as MissionChainData
	_check(chain != null, "the mission chain loads")
	if chain == null:
		_finish()
		return
	_check(chain.missions.size() == EXPECTED_MISSIONS,
		"the chain has %d missions (got %d)" % [EXPECTED_MISSIONS, chain.missions.size()])
	var ids: Dictionary[StringName, bool] = {}
	for mission: MissionData in chain.missions:
		_check(mission != null, "every mission is a MissionData")
		if mission == null:
			continue
		_check(not mission.id.is_empty(), "mission id is not empty")
		_check(not ids.has(mission.id), "mission id '%s' is unique" % mission.id)
		ids[mission.id] = true
		_check(not mission.title.is_empty(), "%s has a title" % mission.id)
		_check(not mission.tasks.is_empty(), "%s has tasks" % mission.id)
		_check(not _has_spoiler(mission.title), "%s title has no ending spoiler" % mission.id)
		var task_ids: Dictionary[StringName, bool] = {}
		for task: MissionTaskData in mission.tasks:
			_check(task != null and not task.id.is_empty(), "%s: every task has an id" % mission.id)
			if task == null:
				continue
			_check(not task_ids.has(task.id), "%s: task id '%s' is unique" % [mission.id, task.id])
			task_ids[task.id] = true
			_check(not task.text.is_empty(), "%s/%s has text" % [mission.id, task.id])
			_check(not task.fact.is_empty(), "%s/%s has a fact" % [mission.id, task.id])
			_check(task.target > 0.0, "%s/%s target is positive" % [mission.id, task.id])
			_check(not _has_spoiler(task.text), "%s/%s has no ending spoiler" % [mission.id, task.id])
			for action: StringName in task.key_actions:
				_check(InputMap.has_action(action), "%s/%s uses real InputMap action '%s'" % [mission.id, task.id, action])
	var order: Array[StringName] = []
	for mission: MissionData in chain.missions:
		order.append(mission.id)
	_check(order == EXPECTED_ORDER, "the chain follows the play order")
	_check(ids.has(&"m01_first_steps") and ids.has(&"m03_basic_consumerism")
		and ids.has(&"m13_enterprise_top_floor"),
		"the tutorial, consumable and final missions are present")
	_check(_task_fact(chain, &"m02_phone_unemployment", &"messages") == &"state:app:chateo",
		"the first offer lives in Mensajes, not Crews")
	_check(_task_fact(chain, &"m10_people_pretending", &"team_view") == &"state:team_view_open",
		"the team task waits for the Equipo view of Crews, not for the app")
	_check(_task_fact(chain, &"m07_home_showroom", &"offer") == &"state:contract_negotiation",
		"the second offer waits for its meeting")
	_check(_task_facts(chain, &"m03_basic_consumerism") == [
			&"event:read_vitals_bars", &"state:view_inventory",
			&"state:focus_product:speedmin", &"state:inventory:speedmin",
			&"state:quick_item:speedmin", &"state:selected_quick_item:speedmin",
			&"event:consumable:speedmin",
		], "M03 explains the bars, opens the inventory, then buys, checks, selects and consumes Speedmin in order")
	_check(_task_keys(chain, &"m03_basic_consumerism", &"open_inventory") == [&"inventory"],
		"opening the inventory shows the inventory keycap")
	_check(_task_fact(chain, &"m05_sleep_for_the_weak", &"sleep_after_delivery") == &"event:tutorial_sleep",
		"the tutorial sleep task waits for the bed action")
	_check(_task_fact(chain, &"m07_home_showroom", &"sleep_before_meeting") == &"event:meeting_prep_sleep",
		"the booked meeting sleep task waits for the bed action")
	_check(_task_fact(chain, &"m07_home_showroom", &"meeting_chairs") == &"state:meeting_chairs"
		and _task_target(chain, &"m07_home_showroom", &"meeting_chairs") == 2.0,
		"the chair task counts chairs that serve the best table, out of two")
	_check(_task_fact(chain, &"m07_home_showroom", &"meeting_ready") == &"state:meeting_ready",
		"the setup task waits for the shared meeting-ready predicate")
	_check(_task_keys(chain, &"m07_home_showroom", &"meeting_chairs") == [&"interact", &"use_item"],
		"the chair task shows the pick up and place keys")
	for gone: StringName in [&"chair_one", &"chair_two", &"table"]:
		_check(_task_fact(chain, &"m07_home_showroom", gone) == &"",
			"the v1.0 task id %s is retired so latched v1.0 progress cannot complete the new goals" % gone)
	_check(not _task_text(chain, &"m07_home_showroom", &"meeting_chairs").contains("(")
		and _task_text(chain, &"m07_home_showroom", &"meeting_chairs").contains("sillas"),
		"the chair copy names the furniture and leaves the counter to the tracker")
	_check(_task_fact(chain, &"m06_boss_does_not_love_you", &"start") == &"event:meeting_started",
		"sitting down starts the client meeting")
	_check(_task_fact(chain, &"m06_boss_does_not_love_you", &"finish") == &"event:meeting_finished",
		"the first negotiation completes when the meeting ends, whatever its result (TUT-008)")
	_check(chain.missions[6].tasks.size() == 2, "m06 only asks for the meeting and its result")
	for forbidden: StringName in [&"state:inventory:pouf", &"state:placed:wastestation",
			&"state:inventory:vaper_nivel_1", &"event:vaper", &"event:arcade_play"]:
		for mission: MissionData in chain.missions:
			for task: MissionTaskData in mission.tasks:
				_check(task.fact != forbidden, "%s does not block on optional leisure '%s'" % [mission.id, forbidden])
	_check(chain.missions[0].tasks[0].text == "Muévete con", "the UTF-8 copy survives the .tres")
	_check_actionable_copy(chain)
	_check_inventory_intro(chain)
	_check_costs_and_milestones(chain)
	_check_m10_order(chain)
	_check_m13_coordinator(chain)
	_check_review_copy(chain)
	_check_retired_ids(chain)
	_check_fact_names(chain)
	_check_completable_in_order(chain)
	_check_briefings(chain)
	_finish()


## Tasks that introduce a mechanic explain it in a 1 to 3 step briefing that
## highlights something the session can find (T-512, TUT-001..010).
func _check_briefings(chain: MissionChainData) -> void:
	for entry: Array in BRIEFED:
		var task := _find_task(chain, entry[0], entry[1])
		_check(task != null, "%s/%s exists" % entry)
		if task == null:
			continue
		var steps: Array[Dictionary] = task.briefing_steps
		_check(steps.size() >= 1 and steps.size() <= (4 if entry[1] == &"read_bars" else 3),
			"%s/%s has a short briefing (%d steps)" % [entry[0], entry[1], steps.size()])
		for step: Dictionary in steps:
			_check(BRIEFING_TARGETS.has(step.get("target", &"")),
				"%s/%s highlights a known target ('%s')" % [entry[0], entry[1], step.get("target", &"")])
			var body := String(step.get("body", ""))
			_check(not String(step.get("title", "")).is_empty() and body.length() > 40,
				"%s/%s has a title and an explanation" % entry)
			_check(not body.contains("Chateo") and not body.to_lower().contains(" the "),
				"%s/%s is Spanish copy with current app names" % entry)
			_check(step.get("accent") is Color, "%s/%s step has an accent colour" % entry)
		_check((task.get("briefing_only") == true) == (entry[1] == &"read_bars"),
			"%s/%s: only the bars briefing completes its task when read" % entry)
	var inventory := _find_task(chain, &"m01_first_steps", &"inventory")
	var teaches_quick := false
	for step: Dictionary in inventory.briefing_steps if inventory != null else []:
		teaches_quick = teaches_quick or (step.get("target") == &"quick_access"
			and String(step.get("body", "")).contains("acceso rápido"))
	_check(teaches_quick, "the inventory briefing shows the quick access bar and how to assign to it")
	for mission: MissionData in chain.missions:
		for task: MissionTaskData in mission.tasks:
			for step: Dictionary in task.briefing_steps:
				var body := String(step.get("body", ""))
				if body.contains("Equipo") or body.contains("Candidatos") or body.contains("Políticas"):
					_check(not body.contains("Mensajes →"), "%s/%s routes team screens through Crews" % [mission.id, task.id])


## Every task names its action, and its keycaps follow a "con" or a colon, since
## the tracker draws them after the text.
func _check_actionable_copy(chain: MissionChainData) -> void:
	var app_names: Dictionary = PhoneAppCatalog.APP_NAMES
	for mission: MissionData in chain.missions:
		for task: MissionTaskData in mission.tasks:
			var where := "%s/%s" % [mission.id, task.id]
			_check(not task.text.contains("Chateo"), "%s does not name the retired app Chateo" % where)
			if not task.key_actions.is_empty():
				var text := task.text.strip_edges()
				_check(text.ends_with(" con") or text.ends_with(":"),
					"%s ends with 'con' or ':' before its keycaps ('%s')" % [where, text])
			if String(task.fact).begins_with("state:app:"):
				var app_id := StringName(String(task.fact).trim_prefix("state:app:"))
				_check(app_names.has(app_id) and task.text.contains(app_names[app_id]),
					"%s names the app its fact opens" % where)
			for retired: String in ["caja del empleado", "Instala una estación"]:
				_check(not task.text.contains(retired), "%s drops the misleading '%s'" % [where, retired])
			for team_word: String in ["Equipo", "Candidatos", "Reuniones", "Delegar", "política"]:
				if task.text.contains(team_word) and String(task.fact) != "state:team_view_open" \
						and task.text.contains("Mensajes"):
					_check(false, "%s sends team work to Mensajes instead of Crews" % where)
	_check(_task_keys(chain, &"m01_first_steps", &"move") == [&"move_forward", &"move_left", &"move_backward", &"move_right"],
		"movement keycaps read W A S D")
	_check(_task_text(chain, &"m03_basic_consumerism", &"read_bars").begins_with("Lee"),
		"the bars task is an action, not a label")
	_check(_task_text(chain, &"m03_basic_consumerism", &"focus").contains("D2")
		and _task_text(chain, &"m03_basic_consumerism", &"focus").contains("calle"),
		"the Speedmin task says where D2 is")
	_check(_task_text(chain, &"m03_basic_consumerism", &"assign").contains("acceso rápido"),
		"the assign task names the quick access bar")
	_check(_task_text(chain, &"m06_boss_does_not_love_you", &"start").contains("09:00"),
		"the meeting task says when the client comes")


## The player starts with only the phone: before the first purchase, the chain
## teaches opening the inventory, where items go to the quick access bar.
func _check_inventory_intro(chain: MissionChainData) -> void:
	var task := _find_task(chain, &"m01_first_steps", &"inventory")
	_check(task != null, "M01 has an inventory step")
	if task == null:
		return
	_check(task.key_actions == [&"inventory"] and InputMap.has_action(&"inventory"),
		"the inventory step shows the real inventory keycap")
	_check(task.fact == &"state:view_inventory" and task.target == 1.0,
		"the inventory step completes when the inventory view opens")
	_check(task.text.contains("inventario") and task.text.contains("acceso rápido"),
		"the inventory step teaches where quick slots are assigned")
	var first_purchase := _mission_index(chain, &"m03_basic_consumerism")
	_check(_mission_index(chain, &"m01_first_steps") < first_purchase, "the inventory step comes before the first purchase")
	var again := _find_task(chain, &"m03_basic_consumerism", &"open_inventory")
	_check(again != null and not again.latch,
		"opening the inventory in M01 does not pre-complete the Speedmin inventory task")


func _check_costs_and_milestones(chain: MissionChainData) -> void:
	for mission: MissionData in chain.missions:
		for task: MissionTaskData in mission.tasks:
			_check(task.fact not in [&"state:stage", &"state:tool_tier"],
				"%s/%s uses a 0/1 milestone instead of an index counter" % [mission.id, task.id])
	for entry: Array in [[&"m09_startup_pretend", &"save_startup", &"buy_startup", &"startup", 5000.0],
			[&"m13_enterprise_top_floor", &"save_enterprise", &"buy_enterprise", &"enterprise", 100000.0]]:
		var save := _find_task(chain, entry[0], entry[1])
		var buy := _find_task(chain, entry[0], entry[2])
		_check(save != null and buy != null, "%s has a savings task before its purchase" % entry[0])
		if save == null or buy == null:
			continue
		_check(save.fact == StringName("state:stage_funds:%s" % entry[3]) and save.target == entry[4]
			and save.unit == "lucas" and not save.latch, "%s shows live lucas toward the fee" % entry[0])
		_check(float(CompanyProgression.STAGE_FEES[entry[3]]) == entry[4], "%s target equals the real fee" % entry[0])
		_check(buy.fact == StringName("state:stage_at_least:%s" % entry[3]) and buy.target == 1.0,
			"%s purchase is a 0/1 milestone" % entry[0])
		var tasks: Array[MissionTaskData] = _mission(chain, entry[0]).tasks
		_check(tasks.find(save) < tasks.find(buy), "%s saving comes before buying" % entry[0])
	var tool := _find_task(chain, &"m12_better_tools_same_vices", &"tool_ii")
	_check(tool != null and tool.fact == &"state:tool_tier_at_least:2" and tool.target == 1.0,
		"the OpenVibe task is a 0/1 milestone")


func _check_m10_order(chain: MissionChainData) -> void:
	var ids: Array[StringName] = []
	for task: MissionTaskData in _mission(chain, &"m10_people_pretending").tasks:
		ids.append(task.id)
	for id: StringName in [&"seat", &"project", &"assign", &"fund", &"team_view"]:
		_check(ids.has(id), "M10 has the '%s' task" % id)
	_check(ids.find(&"seat") < ids.find(&"assign") and ids.find(&"project") < ids.find(&"assign"),
		"M10 seats an employee and gets a project before assigning it")
	_check(ids.find(&"assign") < ids.find(&"fund"), "M10 funds the pay box of the assigned employee")
	_check(_find_task(chain, &"m10_people_pretending", &"seat").fact == &"state:seated_employees"
		and _find_task(chain, &"m10_people_pretending", &"fund").fact == &"state:pay_box_funded"
		and _find_task(chain, &"m10_people_pretending", &"project").fact == &"state:development_projects",
		"M10 reads the seat, pay box and project facts")
	_check(_task_text(chain, &"m10_people_pretending", &"fund").contains("Caja de nómina"),
		"the deposit names the Caja de nómina")
	for id: StringName in [&"seat", &"project", &"team_view"]:
		var task := _find_task(chain, &"m10_people_pretending", id)
		_check(task != null and not task.latch, "M10 '%s' follows the live state" % id)


func _check_m13_coordinator(chain: MissionChainData) -> void:
	var archetype: EmployeeArchetypeData = load(COORDINATOR_PATH)
	_check(archetype != null and _task_text(chain, &"m13_enterprise_top_floor", &"coordinator").contains(archetype.display_name),
		"the coordinator task names the candidate as the card shows it")
	var ids: Array[StringName] = []
	for task: MissionTaskData in _mission(chain, &"m13_enterprise_top_floor").tasks:
		ids.append(task.id)
	_check(ids.find(&"delegate") == ids.find(&"coordinator") + 1, "delegating comes right after hiring the coordinator")
	for id: StringName in [&"policy", &"coordinator", &"delegate"]:
		_check(_task_text(chain, &"m13_enterprise_top_floor", id).contains("Crews"), "m13 %s points to Crews" % id)


## P-34 review: copy that must match what the game really does and costs.
func _check_review_copy(chain: MissionChainData) -> void:
	var door := _task_text(chain, &"m01_first_steps", &"interact")
	_check(door.contains("puerta") and not door.contains("cama"),
		"the first interaction names the door: interacting with the bed starts sleep and skips the day")
	var m03: Array[StringName] = []
	for task: MissionTaskData in _mission(chain, &"m03_basic_consumerism").tasks:
		m03.append(task.id)
	_check(m03.find(&"open_inventory") < m03.find(&"buy"),
		"opening the inventory comes before the purchase, so auto-assign cannot leave it pending")
	_check(_task_keys(chain, &"m03_basic_consumerism", &"assign").is_empty()
		and _task_text(chain, &"m03_basic_consumerism", &"assign").begins_with("Comprueba"),
		"the Speedmin is auto-assigned on purchase, so the assign task only asks to check it")
	_check(_task_text(chain, &"m08_dopamine_express", &"swipe").contains("rueda"),
		"the swipe task names its input")
	for id: StringName in [&"scrolltok", &"stopify"]:
		_check(_task_keys(chain, &"m08_dopamine_express", id) == [&"open_phone"],
			"m08 %s shows the phone key" % id)
	var seat := _task_text(chain, &"m10_people_pretending", &"seat")
	_check(seat.contains("Asigna") and seat.contains("empleado") and not seat.contains("elígelo"),
		"the seat task says the desk is assigned to the employee")
	_check(_task_text(chain, &"m13_enterprise_top_floor", &"coordinator").contains("puesto libre"),
		"hiring the coordinator needs a free workstation")
	_check_costs_match_data(chain)


## Prices in the copy are the shop and tool prices, and one Startup contract
## pays for the cheapest station right after the 5.000 lucas fee emptied the wallet.
func _check_costs_match_data(chain: MissionChainData) -> void:
	var desk := _shop_price(&"escritorio")
	var chair := _shop_price(&"silla")
	var computer := _cheapest_computer_price()
	_check(desk > 0 and chair > 0 and computer > 0, "the desk, chair and a computer are sold at Ntronix")
	var station := _task_text(chain, &"m09_startup_pretend", &"station")
	_check(station.contains("Ntronix") and station.contains("escritorio (%d lucas)" % desk)
		and station.contains("silla (%d)" % chair), "the station task says where and for how much desk and chair are bought")
	_check(_task_text(chain, &"m09_startup_pretend", &"computer").contains("desde %d lucas" % computer),
		"the computer task names the cheapest computer price")
	var tool: ToolTierData = load(OPENVIBE_PATH)
	_check(tool != null and _task_text(chain, &"m12_better_tools_same_vices", &"tool_ii").contains("%d lucas" % tool.price_per_5_days),
		"the OpenVibe task names its install price")
	var cheapest_contract := 0
	for file: String in DirAccess.get_files_at(STARTUP_CONTRACT_DIR):
		if file.ends_with(".tres"):
			var contract: ContractData = load(STARTUP_CONTRACT_DIR + file)
			if contract != null and contract.stage == &"startup":
				cheapest_contract = contract.base_price if cheapest_contract == 0 else mini(cheapest_contract, contract.base_price)
	_check(cheapest_contract >= desk + chair + computer,
		"one Startup contract (%d) pays the cheapest station (%d) after the fee" % [cheapest_contract, desk + chair + computer])


func _shop_price(item_id: StringName) -> int:
	for item: ShopItemData in _shop_items():
		if item.id == item_id:
			return item.price
	return 0


func _cheapest_computer_price() -> int:
	var best := 0
	for item: ShopItemData in _shop_items():
		if item.category == &"computer" and (best == 0 or item.price < best):
			best = item.price
	return best


func _shop_items() -> Array[ShopItemData]:
	var items: Array[ShopItemData] = []
	for file: String in DirAccess.get_files_at(SHOP_DIR):
		if file.ends_with(".tres"):
			var item: ShopItemData = load(SHOP_DIR + file) as ShopItemData
			if item != null and item.shop_id == &"ntronix":
				items.append(item)
	return items


## Tasks whose fact or target changed take a new id, so latched v1.0 progress
## never completes a reworded task.
func _check_retired_ids(chain: MissionChainData) -> void:
	for entry: Array in [[&"m06_boss_does_not_love_you", &"win"], [&"m09_startup_pretend", &"startup"],
			[&"m10_people_pretending", &"team"], [&"m12_better_tools_same_vices", &"tool"],
			[&"m13_enterprise_top_floor", &"enterprise"]]:
		_check(_find_task(chain, entry[0], entry[1]) == null, "%s retires the v1.0 task id '%s'" % entry)


## Every `state:*` fact of the chain is one MissionManager knows.
func _check_fact_names(chain: MissionChainData) -> void:
	var manager := MissionManager.new()
	manager.bind({})
	for mission: MissionData in chain.missions:
		for task: MissionTaskData in mission.tasks:
			if String(task.fact).begins_with("state:"):
				manager.get_fact(task.fact)
	var warned: Dictionary = manager.get("_warned_facts")
	_check(warned.is_empty(), "every state fact of the chain is known (unknown: %s)" % [warned.keys()])
	manager.free()


## Completing each task in order walks the whole chain.
func _check_completable_in_order(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	state.start_new(0.0)
	var facts: Dictionary[StringName, float] = {}
	var reader := func(fact: StringName) -> float: return facts.get(fact, 0.0)
	var now := 0.0
	for mission: MissionData in chain.missions:
		_check(state.get_active_mission_id() == mission.id, "the chain reaches %s in order" % mission.id)
		for task: MissionTaskData in mission.tasks:
			if String(task.fact).begins_with("event:"):
				state.report(task.fact, task.target)
			else:
				facts[task.fact] = task.target
			now += 0.1
			state.evaluate(reader, now)
			_check(state.get_task_progress(mission.id, task.id) >= task.target, "%s/%s completes" % [mission.id, task.id])
		now += 1.0
		state.evaluate(reader, now)
	_check(state.is_chain_finished(), "the whole chain can be finished in order")


func _find_task(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> MissionTaskData:
	var mission := _mission(chain, mission_id)
	if mission != null:
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task
	return null


func _mission(chain: MissionChainData, mission_id: StringName) -> MissionData:
	for mission: MissionData in chain.missions:
		if mission.id == mission_id:
			return mission
	return null


func _mission_index(chain: MissionChainData, mission_id: StringName) -> int:
	for i in chain.missions.size():
		if chain.missions[i].id == mission_id:
			return i
	return -1


func _task_fact(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> StringName:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.fact
	return &""


func _task_target(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> float:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.target
	return 0.0


func _task_text(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> String:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.text
	return ""


func _task_facts(chain: MissionChainData, mission_id: StringName) -> Array[StringName]:
	var facts: Array[StringName] = []
	for mission: MissionData in chain.missions:
		if mission.id == mission_id:
			for task: MissionTaskData in mission.tasks:
				facts.append(task.fact)
	return facts


func _task_keys(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> Array[StringName]:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.key_actions
	return []


func _has_spoiler(text: String) -> bool:
	var lower := text.to_lower()
	for word: String in SPOILERS:
		if lower.contains(word):
			return true
	return false


func _finish() -> void:
	if _failures == 0:
		print("PASS test_mission_chain")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_chain: %s" % message)
