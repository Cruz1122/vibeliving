extends SceneTree
## Headless unit test for daily project meetings (#162, ASE-023..ASE-025).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/meetings/tests/test_daily_meetings.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const DailyMeetingsScript: GDScript = preload("res://game/gameplay/meetings/daily_meetings.gd")
const BANK: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")

const PROJECT_A: StringName = &"project_a"
const PROJECT_B: StringName = &"project_b"
const CLIENT_A: StringName = &"client_a"
const CLIENT_B: StringName = &"client_b"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _generated_events: Array = []
var _changed_events: Array = []
var _delegated_events: Array = []


## Minimal CompanyState double: the board only calls `get_employees()`.
class FakeCompany extends RefCounted:
	var employees: Array[Dictionary] = []

	func get_employees() -> Array[Dictionary]:
		return employees


func _initialize() -> void:
	_test_startup_publishes_one_meeting_per_project()
	_test_freelancer_publishes_none()
	_test_attending_needs_a_pending_meeting()
	_test_skipping_penalizes_once_and_improves_nothing()
	_test_expiry_penalizes_once()
	_test_delegation_resolves_with_the_social_skill()
	_test_delegation_needs_enterprise_and_a_known_employee()
	_test_a_new_day_expires_the_previous_pending_meetings()
	_test_a_failed_team_gathering_leaves_the_board_unchanged()
	_test_the_team_daily_lists_every_pending_project()
	_test_a_team_daily_without_projects_is_recorded_once_attended()
	_test_a_crews_attend_leaves_the_rest_of_the_team_daily_open()

	if _failures == 0:
		print("PASS test_daily_meetings")
	else:
		printerr("FAIL test_daily_meetings: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_contracts() -> ContractsState:
	var contracts: ContractsState = ContractsStateScript.new({
		"sawing_unlock_day": 3,
		"starting_quality": 80.0,
	})
	_add_project(contracts, PROJECT_A, CLIENT_A, 100.0, 1000)
	_add_project(contracts, PROJECT_B, CLIENT_B, 100.0, 2000)
	return contracts


func _add_project(
	contracts: ContractsState,
	project_id: StringName,
	client_id: StringName,
	work_required: float,
	price: int,
) -> void:
	contracts.add_offer({
		"id": project_id,
		"client_id": client_id,
		"work_required": work_required,
		"agreed_price": price,
		"deadline_days": 3,
		"quality_expected": 80.0,
	})
	contracts.accept(project_id, 1)


func _new_board(
	contracts: ContractsState,
	stage: StringName,
	company: FakeCompany = null,
) -> DailyMeetings:
	_generated_events.clear()
	_changed_events.clear()
	_delegated_events.clear()
	var board: DailyMeetings = DailyMeetingsScript.new(contracts, company, BANK)
	board.set_stage(stage)
	board.meetings_generated.connect(func(day: int, meetings: Array) -> void:
		_generated_events.append([day, meetings.size()])
	)
	board.meeting_changed.connect(func(meeting_id: StringName, state: StringName) -> void:
		_changed_events.append([meeting_id, state])
	)
	board.meeting_delegated.connect(func(
		meeting_id: StringName, employee_id: StringName, result: StringName, hits: int, misses: int
	) -> void:
		_delegated_events.append([meeting_id, employee_id, result, hits, misses])
	)
	return board


func _pending_ids(board: DailyMeetings) -> Array[StringName]:
	var ids: Array[StringName] = []
	for meeting: DailyMeetings.DailyMeeting in board.get_pending_meetings():
		ids.append(meeting.get_id())
	return ids


func _pending_id_for(board: DailyMeetings, project_id: StringName) -> StringName:
	for meeting: DailyMeetings.DailyMeeting in board.get_pending_meetings():
		if meeting.get_project_id() == project_id:
			return meeting.get_id()
	return &""


func _test_startup_publishes_one_meeting_per_project() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)

	board.advance_hour(1, 9)
	var pending: Array[DailyMeetings.DailyMeeting] = board.get_pending_meetings()
	var projects: Array[StringName] = []
	for meeting: DailyMeetings.DailyMeeting in pending:
		projects.append(meeting.get_project_id())
	_check(board.is_configured(), "the board is configured")
	_check(pending.size() == 2, "Startup with 2 active projects publishes 2 pending meetings")
	_check(projects.has(PROJECT_A) and projects.has(PROJECT_B), "the two meetings belong to the two active projects")
	_check(pending[0].get_id() != pending[1].get_id(), "each meeting has its own id")
	_check(pending[0].is_pending() and pending[0].get_state() == DailyMeetingsScript.STATE_PENDING, "new meetings are pending")
	_check(_generated_events == [[1, 2]], "the 09:00 reading emits the published meetings once")

	board.advance_hour(1, 9)
	_check(board.get_pending_meetings().size() == 2, "repeating 09:00 publishes no duplicates")
	_check(_generated_events.size() == 1, "repeating 09:00 emits no second publication")
	board.advance_hour(1, 12)
	_check(board.get_pending_meetings().size() == 2, "the meetings stay pending before 13:00")

	board.advance_hour(1, 13)
	_check(board.get_pending_meetings().is_empty(), "the 13:00 reading expires the pending meetings")
	_check(contracts.get_quality(PROJECT_A) == 77.0, "expiry costs 3 quality on project A")
	_check(contracts.get_quality(PROJECT_B) == 77.0, "expiry costs 3 quality on project B")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "expiry costs 1 esteem on client A")
	_check(contracts.get_client_esteem(PROJECT_B) == 49.0, "expiry costs 1 esteem on client B")


func _test_freelancer_publishes_none() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_FREELANCER)

	board.advance_hour(1, 9)
	_check(board.get_meetings().is_empty(), "a Freelancer day publishes no daily meetings")
	board.advance_hour(1, 13)
	_check(contracts.get_quality(PROJECT_A) == 80.0, "a Freelancer day costs no quality")
	_check(contracts.get_client_esteem(PROJECT_A) == 50.0, "a Freelancer day costs no esteem")

	board.set_stage(DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 10)
	_check(board.get_meetings().is_empty(), "buying Startup after 09:00 does not publish meetings that day")
	board.advance_hour(2, 9)
	_check(board.get_pending_meetings().size() == 2, "the next day publishes the two Startup meetings")


func _test_attending_needs_a_pending_meeting() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)

	_check(not board.attend(&"missing"), "with no pending event, no meeting starts")
	board.advance_hour(1, 9)
	var meeting_id: StringName = _pending_id_for(board, PROJECT_A)
	_check(board.attend(meeting_id), "a pending meeting can be attended")
	_check(board.get_meeting(meeting_id).get_state() == DailyMeetingsScript.STATE_ATTENDED, "attending changes the state")
	_check(not board.attend(meeting_id), "an attended meeting cannot start twice")
	_check(contracts.get_quality(PROJECT_A) == 80.0, "attending does not change the project by itself")
	_check(contracts.get_client_esteem(PROJECT_A) == 50.0, "attending does not change the esteem by itself")
	_check(_changed_events == [[meeting_id, DailyMeetingsScript.STATE_ATTENDED]], "attending emits once")


func _test_skipping_penalizes_once_and_improves_nothing() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)
	var meeting_id: StringName = _pending_id_for(board, PROJECT_A)

	_check(board.skip(meeting_id), "a pending meeting can be skipped")
	_check(board.get_meeting(meeting_id).get_state() == DailyMeetingsScript.STATE_SKIPPED, "skipping changes the state")
	_check(contracts.get_quality(PROJECT_A) == 77.0, "skipping costs 3 quality")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "skipping costs 1 esteem")
	_check(contracts.get_work_required(PROJECT_A) == 100.0, "skipping changes no work")
	_check(contracts.get_agreed_price(PROJECT_A) == 1000, "skipping changes no price")
	_check(contracts.get_deadline_day(PROJECT_A) == 4, "skipping changes no deadline")
	_check(contracts.get_quality(PROJECT_B) == 80.0, "skipping one project leaves the other untouched")
	_check(contracts.get_client_esteem(PROJECT_B) == 50.0, "skipping one client leaves the other untouched")

	_check(not board.skip(meeting_id), "a skipped meeting cannot be skipped twice")
	_check(contracts.get_quality(PROJECT_A) == 77.0, "a second skip applies no quality")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "a second skip applies no esteem")
	_check(not board.attend(meeting_id), "a skipped meeting cannot be attended")


func _test_expiry_penalizes_once() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)
	var meeting_id: StringName = _pending_id_for(board, PROJECT_A)

	board.advance_hour(1, 13)
	_check(board.get_meeting(meeting_id).get_state() == DailyMeetingsScript.STATE_EXPIRED, "the due hour expires the meeting")
	_check(contracts.get_quality(PROJECT_A) == 77.0, "expiry costs 3 quality")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "expiry costs 1 esteem")
	board.advance_hour(1, 13)
	_check(contracts.get_quality(PROJECT_A) == 77.0, "repeating the due hour applies no second penalty")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "repeating the due hour keeps the esteem")
	_check(board.expire_pending() == 0, "no pending meeting remains to expire")


func _test_delegation_resolves_with_the_social_skill() -> void:
	var contracts: ContractsState = _new_contracts()
	var company: FakeCompany = FakeCompany.new()
	company.employees = [
		{
			"id": &"employee_social",
			"display_name": "Coordinadora",
			"attributes": {&"social": 1.0},
		},
		{
			"id": &"employee_absent",
			"display_name": "Coordinador distraído",
			"attributes": {&"social": 0.0},
		},
	]
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_ENTERPRISE, company)
	board.advance_hour(1, 9)
	var perfect_id: StringName = _pending_id_for(board, PROJECT_A)
	var missed_id: StringName = _pending_id_for(board, PROJECT_B)

	var perfect: DailyMeetings.DelegateOutcome = board.delegate(perfect_id, &"employee_social", 0)
	_check(perfect != null, "Enterprise delegates a pending meeting")
	_check(perfect.get_result() == AserradorRules.RESULT_PERFECT, "social 1.0 hits every phrase")
	_check(perfect.get_hits() == 3 and perfect.get_misses() == 0, "the delegated meeting reports 3 hits")
	_check(board.get_meeting(perfect_id).get_state() == DailyMeetingsScript.STATE_DELEGATED, "the meeting ends delegated")
	_check(contracts.get_work_required(PROJECT_A) == 75.0, "the daily work phrase applies to that project")
	_check(contracts.get_quality(PROJECT_A) == 85.0, "the daily quality phrase applies to that project")
	_check(contracts.get_deadline_day(PROJECT_A) == 5, "the daily deadline phrase applies to that project")
	_check(contracts.get_deadline_hour(PROJECT_A) == 92 + 8, "the favorable deadline phrase adds its 8 hours")
	_check(contracts.get_agreed_price(PROJECT_A) == 1000, "daily phrases never touch the price")
	_check(contracts.get_work_required(PROJECT_B) == 100.0, "the other project keeps its work")
	_check(contracts.get_quality(PROJECT_B) == 80.0, "the other project keeps its quality")
	_check(_delegated_events.size() == 1, "delegation emits one event")

	var missed: DailyMeetings.DelegateOutcome = board.delegate(missed_id, &"employee_absent", 0)
	_check(missed != null, "the second meeting is also delegated")
	_check(is_equal_approx(DailyMeetingsScript._social_of({"attributes": {&"social": 85}}), 0.85),
		"a social attribute on the 0-100 scale is a probability")
	_check(is_equal_approx(DailyMeetingsScript._social_of({"attributes": {&"social": 1.0}}), 1.0),
		"a social probability already in range stays")
	_check(missed.get_result() == AserradorRules.RESULT_FAILED, "social 0.0 misses every phrase")
	_check(missed.get_hits() == 0 and missed.get_misses() == 3, "the delegated meeting reports 3 misses")
	_check(contracts.get_work_required(PROJECT_B) == 125.0, "the missed work phrase applies to that project")
	_check(contracts.get_quality(PROJECT_B) == 75.0, "the missed quality phrase applies to that project")
	# T-523: a missed deadline phrase takes its 8 hours, no longer a whole day.
	_check(contracts.get_deadline_hour(PROJECT_B) == 92 - 8, "the missed deadline phrase takes its 8 hours")
	_check(contracts.get_deadline_day(PROJECT_B) == 4, "and the deadline stays on the same day")
	_check(contracts.get_agreed_price(PROJECT_B) == 2000, "the missed daily phrases keep the price")
	_check(contracts.get_status(PROJECT_B) == ContractsState.STATUS_ACTIVE, "a failed daily never loses the project")
	_check(board.delegate(perfect_id, &"employee_social", 0) == null, "an already delegated meeting cannot be delegated twice")


func _test_delegation_needs_enterprise_and_a_known_employee() -> void:
	var contracts: ContractsState = _new_contracts()
	var company: FakeCompany = FakeCompany.new()
	company.employees = [{"id": &"employee_social", "attributes": {&"social": 0.5}}]
	var startup: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP, company)
	startup.advance_hour(1, 9)
	var meeting_id: StringName = startup.get_pending_meetings()[0].get_id()
	_check(startup.delegate(meeting_id, &"employee_social") == null, "Startup cannot delegate")
	_check(startup.get_meeting(meeting_id).get_state() == DailyMeetingsScript.STATE_PENDING, "a refused delegation leaves the meeting pending")

	var enterprise: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_ENTERPRISE, company)
	enterprise.advance_hour(1, 9)
	_check(enterprise.delegate(meeting_id, &"unknown_employee") == null, "an unknown employee cannot receive the meeting")
	_check(enterprise.get_meeting(meeting_id) != null, "the known meeting still exists")
	_check(enterprise.delegate(&"missing", &"employee_social") == null, "an unknown meeting cannot be delegated")
	var outcome: DailyMeetings.DelegateOutcome = enterprise.delegate(meeting_id, &"employee_social", 2)
	_check(outcome != null, "the known employee receives the meeting")
	_check(outcome.get_employee_id() == &"employee_social", "the outcome names the employee")


func _test_a_new_day_expires_the_previous_pending_meetings() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)
	var old_id: StringName = board.get_pending_meetings()[0].get_id()

	board.advance_hour(2, 9)
	_check(board.get_meeting(old_id) == null, "the previous day's meetings leave the board")
	_check(contracts.get_quality(PROJECT_A) == 77.0, "the leftover meeting still costs 3 quality")
	_check(contracts.get_client_esteem(PROJECT_A) == 49.0, "the leftover meeting still costs 1 esteem")
	_check(board.get_pending_meetings().size() == 2, "the new day publishes its own two meetings")


func _test_a_failed_team_gathering_leaves_the_board_unchanged() -> void:
	var contracts: ContractsState = _new_contracts()
	contracts.mark_lost(PROJECT_A)
	contracts.mark_lost(PROJECT_B)
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)
	var before := board.to_save()

	var meeting := board.team_meeting(1, 10)
	_check(meeting != null, "a team with no open project can still sit down for a daily")
	_check(board.to_save() == before, "asking for the team daily creates no meeting")
	_check(board.get_meetings().is_empty() and _changed_events.is_empty(), "a failed gathering leaves no phantom meeting or event")
	board.advance_hour(1, 13)
	_check(board.get_meetings().is_empty() and _changed_events.is_empty(), "nothing expires at 13:00 after a failed gathering")


func _test_the_team_daily_lists_every_pending_project() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)

	var projects: Array[StringName] = board.get_team_project_ids(1)
	_check(projects.size() == 2 and projects.has(PROJECT_A) and projects.has(PROJECT_B),
		"the team daily covers both pending projects")
	_check(board.team_meeting(1, 10).get_project_id() == projects[0], "the table daily opens on the first project")
	board.attend_team(1)
	_check(board.get_pending_meetings().is_empty(), "the team daily attends every pending project")
	_check(board.get_team_project_ids(1).is_empty(), "an attended project is no longer listed")
	_check(board.is_team_meeting_done(1), "the team daily is done once every project was attended")
	_check(board.team_meeting(1, 11) == null, "a second team daily the same day is refused")


func _test_a_team_daily_without_projects_is_recorded_once_attended() -> void:
	var contracts: ContractsState = _new_contracts()
	contracts.mark_lost(PROJECT_A)
	contracts.mark_lost(PROJECT_B)
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)
	_check(not board.is_team_meeting_done(1), "nothing was attended yet")

	board.attend_team(1)
	var team_id := StringName("daily_team_1")
	_check(board.get_meeting(team_id) != null and board.get_meeting(team_id).get_state() == DailyMeetingsScript.STATE_ATTENDED,
		"attending the team creates the synthetic meeting already attended")
	_check(_changed_events == [[team_id, DailyMeetingsScript.STATE_ATTENDED]], "the synthetic meeting is announced once, attended")
	_check(board.is_team_meeting_done(1) and board.team_meeting(1, 11) == null, "the +25 % daily cannot be repeated that day")
	board.attend_team(1)
	_check(board.get_meetings().size() == 1, "attending again adds nothing")
	var other := _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	_check(other.from_save(board.to_save()) and other.is_team_meeting_done(1), "the attended synthetic meeting survives a save")


func _test_a_crews_attend_leaves_the_rest_of_the_team_daily_open() -> void:
	var contracts: ContractsState = _new_contracts()
	var board: DailyMeetings = _new_board(contracts, DailyMeetingsScript.STAGE_STARTUP)
	board.advance_hour(1, 9)

	board.attend(_pending_id_for(board, PROJECT_A))
	_check(not board.is_team_meeting_done(1), "attending one Crews card does not finish the team daily")
	var meeting := board.team_meeting(1, 10)
	_check(meeting != null and meeting.get_project_id() == PROJECT_B, "the table daily still serves the project left pending")
	_check(board.get_team_project_ids(1) == ([PROJECT_B] as Array[StringName]), "only the pending project is listed")
	board.attend_team(1)
	_check(board.is_team_meeting_done(1) and board.team_meeting(1, 11) == null, "the table daily then closes the day")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
