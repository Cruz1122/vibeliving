extends SceneTree
## team_changed fires only when a minute of work changes what a team view can
## show (T-220: A06-013).
## Run: godot --headless --path . -s res://game/gameplay/company/tests/test_team_changed_rate.gd

const OFFICE: StringName = &"startup_office"
const PROJECT: StringName = &"project_rate"

var _failures := 0
var _emissions := 0


func _initialize() -> void:
	var fees: int = CompanyProgression.STAGE_FEES[&"startup"]
	var economy := EconomyState.new(100000 + fees)
	var progression := CompanyProgression.new(economy)
	progression.try_promote(&"startup", 1)
	var contracts := ContractsState.new()
	var company := CompanyState.new(economy, progression, contracts)
	company.add_station(&"desk_1", OFFICE)
	company.change_tool(&"desk_1", 1)
	var junior: StringName = &""
	for candidate: Dictionary in company.get_candidates():
		if candidate["level"] == &"junior":
			junior = company.hire(candidate["id"])
			break
	_check(junior != &"", "setup: a junior is hired")
	company.set_player_room(OFFICE)
	company.team_changed.connect(func() -> void: _emissions += 1)

	company.advance_work_to(10 * 60)
	_check(_emissions == 1, "the shift start changes the junior's status once (got %d)" % _emissions)
	_emissions = 0
	for minute in range(10 * 60 + 1, 10 * 60 + 11):
		company.advance_work_to(minute)
	_check(_emissions == 0, "ten minutes without a project change nothing a view shows (got %d)" % _emissions)

	contracts.add_offer({
		"id": PROJECT, "client_id": &"client_a", "work_required": 1000.0,
		"agreed_price": 2400, "deadline_days": 6,
	})
	contracts.accept(PROJECT, 1)
	_check(company.assign(junior, PROJECT), "setup: the junior gets the project")
	_emissions = 0
	for minute in range(10 * 60 + 11, 10 * 60 + 21):
		company.advance_work_to(minute)
	_check(_emissions == 10, "each minute of real work is shown (got %d)" % _emissions)

	# Finished elsewhere: the next idle minute still announces the junior's new status.
	contracts.add_work(PROJECT, 10000.0)
	_emissions = 0
	company.advance_work_to(10 * 60 + 21)
	_check(_emissions == 1, "a project finished outside the minute is announced once (got %d)" % _emissions)
	company.advance_work_to(10 * 60 + 22)
	_check(_emissions == 1, "and only once (got %d)" % _emissions)

	if _failures == 0:
		print("PASS test_team_changed_rate")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
