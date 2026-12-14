extends "res://game/app/model_playtest.gd"
## Quick office scenario: runs the model playtest and leaves the Startup office
## ready to receive work — the company already owns Startup, one employee is
## hired at a desk with its chair and laptop, seated at it, payroll covered for
## today, and one active contract waits in Crews to be assigned.
##
## Run this scene directly (F6) instead of walking through the title, the intro,
## the purchase of Startup and the hiring flow.

const Mannequin := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

## Room volume of the Startup ground floor, in the office's local space.
const DESK_LOCAL := Vector3(-1.0, 0.12, 1.55)
const CHAIR_OFFSET := Vector3(0.0, 0.0, 0.75)
const PLAYER_LOCAL := Vector3(0.6, 0.12, 2.85)
const PLAYER_LOOK := {"sex": "female", "top": 2, "bottom": 1, "hair": 2, "skin": 3}


func _save_file() -> String:
	return "user://office_playtest.save"


func _after_play_start() -> void:
	_build_office_setup.call_deferred()


func _build_office_setup() -> void:
	await get_tree().process_frame
	var flow := _playtest_flow
	if not is_instance_valid(flow) or not is_instance_valid(flow._player):
		push_error("office_playtest: the session did not mount a player")
		return
	_skip_character_creation(flow)
	_unlock_startup(flow)
	_start_workday(flow)
	var desk := _place_desk_pc_and_chair(flow)
	if desk == 0:
		push_error("office_playtest: could not place the desk, laptop and chair")
		return
	_seat_one_employee(flow, desk)
	_add_active_contract(flow)
	_move_player_to_office(flow)


## Employees work from WORK_START_MINUTE (09:00) while the run wakes at 08:00, so the
## scene moves the clock to the start of the workday: otherwise the seated worker
## is off shift and walks out of the desk.
func _start_workday(flow: Node) -> void:
	var clock: GameClock = flow.session.clock
	var missing: int = CompanyState.WORK_START_MINUTE - (clock.get_hour() * 60 + clock.get_minute())
	if missing > 0 and clock.time_scale > 0.0:
		clock.advance(missing / 60.0 * GameClock.REAL_SECONDS_PER_GAME_HOUR / clock.time_scale)


## The model playtest keeps the character creator open on a new run. The scene
## skips it with the same look the creator would confirm.
func _skip_character_creation(flow: Node) -> void:
	if is_instance_valid(flow._creator):
		flow._confirm_look(Mannequin.normalize(PLAYER_LOOK))


func _unlock_startup(flow: Node) -> void:
	flow.progression.from_save({
		CompanyProgression.KEY_STAGE: CompanyProgression.STAGE_STARTUP,
		CompanyProgression.KEY_ENTERPRISE_DAY: CompanyProgression.NO_DAY,
		CompanyProgression.KEY_ENDING_TRIGGERED: false,
	})
	flow._configure_stage()
	flow._sync_doors()


## Places desk, laptop on it and a chair in front, then reports the desk's
## furniture unit so [method _seat_one_employee] can reserve its station.
func _place_desk_pc_and_chair(flow: Node) -> int:
	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk_at := startup.to_global(DESK_LOCAL)
	var desk := _place(flow, &"escritorio", desk_at)
	if desk == 0:
		return 0
	var desk_model: Node3D = flow._placed_furniture[desk]
	var top: float = flow._world._bounds(desk_model).end.y
	var laptop := _place(flow, &"computer_desktop",
		desk_model.to_global(Vector3(-0.05, top + 0.02, 0.02)))
	var chair := _place(flow, &"silla_gaming", desk_at + CHAIR_OFFSET)
	if laptop == 0 or chair == 0:
		return 0
	flow._refresh_office_layout()
	return desk


## Hires the first development candidate into the desk's station, pays today's
## salary and fast-forwards the walk so the worker is already seated.
func _seat_one_employee(flow: Node, desk: int) -> void:
	var station: StringName = flow._office_station_id(desk)
	if not flow._office_ready.has(station):
		push_error("office_playtest: the desk is not a ready station")
		return
	var developers: Array = flow.company.get_candidates().filter(
		func(entry: Dictionary) -> bool: return entry.role == CompanyState.ROLE_DEVELOPMENT)
	if developers.is_empty():
		push_error("office_playtest: no development candidate today")
		return
	var employee_id: StringName = flow.company.hire(developers[0].id)
	if employee_id == &"" or not flow.company.assign_workstation(employee_id, station):
		push_error("office_playtest: could not seat the new employee")
		return
	flow._sync_office_team()
	var employees: Array = flow.company.get_employees()
	for employee: Dictionary in employees:
		if employee.get("id") == employee_id:
			# Payroll for today: `can_work` needs the box settled on the current day.
			flow.company.deposit_pay(employee_id, int(employee.get("salary", 0)))
			break
	var marker: Node3D = flow._office_markers.get(desk)
	if marker == null:
		return
	var worker := marker.get_node_or_null(^"SeatedEmployee")
	if worker != null:
		_seat_now(flow, worker)


## Compresses the walk-in the worker would do on screen: opens the staff door,
## steps the actor through its own `_process` and leaves it processing normally.
func _seat_now(flow: Node, worker: Node3D) -> void:
	var door: Node3D = flow._world.office_entrance(&"startup")
	if door._motion != null:
		door._motion.kill()
	door._apply(1.0)
	worker.set_process(false)
	worker.update_shift(true, false, false)
	for frame in 250:
		worker._process(0.16)
	worker.set_process(true)


## One normal offer from the Startup board, accepted, so Crews has a project to
## assign to the seated worker.
func _add_active_contract(flow: Node) -> void:
	var day: int = flow.session.clock.get_day()
	var rolled: Array = flow._offers.roll_day(day)
	for definition: Dictionary in rolled:
		if not flow.contracts.add_offer(definition):
			continue
		if flow.contracts.accept(definition["id"], day):
			return


func _move_player_to_office(flow: Node) -> void:
	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var spawn: Vector3 = startup.to_global(PLAYER_LOCAL)
	var desk: Vector3 = startup.to_global(DESK_LOCAL)
	var facing := desk - spawn
	facing.y = 0.0
	var yaw := atan2(-facing.x, -facing.z)
	flow._player.reset_pose(Transform3D(Basis(Vector3.UP, yaw), spawn))


func _place(flow: Node, product: StringName, origin: Vector3) -> int:
	if flow._inventory.grant(product) != 1:
		return 0
	var units: Array = flow._inventory.available_units(product)
	if units.is_empty():
		return 0
	var unit: int = units.back()
	flow._confirm_furniture(unit, Transform3D(Basis.IDENTITY, origin))
	return unit if flow._placed_furniture.has(unit) else 0
