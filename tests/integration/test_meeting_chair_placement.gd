extends SceneTree
## Acceptance test for the reported chair/table placement bug, through the real placement
## path (SessionFlow._start_furnishing -> FurniturePlacement preview -> confirmation).
##
## In each office the player places the meeting table right ahead, then stands across from
## it, looks at the table and drops two chairs beside it without rotating them. Both chairs
## must face the table, so the shared meeting rule accepts them and the meeting is ready.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_meeting_chair_placement.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const MeetingFurniture := preload("res://game/app/session/meeting_furniture.gd")
const OFFICES := {&"startup": ^"StartupOffice", &"enterprise": ^"EnterpriseOffice"}
## How far behind each spot the player stands, looking straight at it (-z).
const TABLE_STAND_BACK := 1.4
const CHAIR_STAND_BACK := 1.55
## Seats beside the table's long +z side; the table is 1.18 m deep.
const SEATS: Array[Vector3] = [Vector3(-0.6, 0.0, 1.05), Vector3(0.6, 0.0, 1.05)]
const SEAT_NUDGES: Array[float] = [0.0, 0.15, 0.3]

var _failures := 0
var _flow: Node
var _player: FpsController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.save_path = "user://meeting_chair_placement_%d.save" % OS.get_process_id()
	root.add_child(app)
	_flow = app.get_node(^"SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_player = _flow._player as FpsController
	_player.set_physics_process(false)
	_player.global_rotation.y = 0.0
	for place: StringName in OFFICES:
		await _check_office(place)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(app.save_path))
	if _failures == 0:
		print("PASS test_meeting_chair_placement")
	else:
		printerr("FAIL test_meeting_chair_placement: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_office(place: StringName) -> void:
	var building := _flow._world.get_node(OFFICES[place]) as Node3D
	var centre := building.to_global(Vector3(0.0, 0.12, 0.0))
	var ahead: Array[Vector3] = []
	for distance: float in [0.0, -0.6, 0.6]:
		for side: float in [0.0, -0.8, 0.8]:
			ahead.append(centre + Vector3(side, 0.0, distance))
	var table := await _place(&"mesa_reuniones", ahead, TABLE_STAND_BACK)
	_check(table != null, "%s: the meeting table can be placed ahead of the player" % place)
	if table == null:
		return
	var table_at := table.global_position
	var chairs: Array[Node3D] = []
	for seat: Vector3 in SEATS:
		var spots: Array[Vector3] = []
		for nudge: float in SEAT_NUDGES:
			spots.append(table_at + seat + Vector3(0.0, 0.0, nudge))
		var chair := await _place(&"silla", spots, CHAIR_STAND_BACK)
		_check(chair != null, "%s: a chair fits beside the table" % place)
		if chair == null:
			continue
		chairs.append(chair)
		var verdict: StringName = MeetingFurniture.chair_verdict(_flow._world, table, chair)
		_check(verdict == MeetingFurniture.SERVES,
			"%s: a chair dropped while looking at the table serves it (got %s)" % [place, verdict])
	var setup: Dictionary = MeetingFurniture.assess(
		_flow._world, _flow._placed_furniture, _flow._inventory, place, 2, false, _flow._reserved_chairs())
	_check(bool(setup["ready"]), "%s: the meeting is ready without rotating any chair (%s)" % [place, setup["hint"]])


## Places [param product] through the real preview at the first spot it shows green. For
## each spot the player stands [param back] metres behind it (+z) and looks at it, facing
## -z: towards the table when the chairs are placed.
func _place(product: StringName, spots: Array[Vector3], back: float) -> Node3D:
	var placed_before: int = _flow._placed_furniture.size()
	_flow._inventory.grant(product)
	_flow._start_furnishing(product)
	var placement: Node3D = _flow._furniture_placement
	for spot: Vector3 in spots:
		_player.global_position = spot + Vector3(0.0, 0.0, back)
		_player.global_rotation.y = 0.0
		await physics_frame
		_aim_at(spot)
		await physics_frame
		await physics_frame
		if placement.valid:
			placement.request_confirmation()
			await physics_frame
			await physics_frame
			break
	if _flow._placed_furniture.size() == placed_before:
		_flow._cancel_furnishing()
		return null
	var units: Array = _flow._placed_furniture.keys()
	return _flow._placed_furniture[units[units.size() - 1]] as Node3D


## Turns only the head towards [param point], so the body yaw (the chair's view yaw) stays.
func _aim_at(point: Vector3) -> void:
	var direction := _player._head.global_position.direction_to(point)
	_player._head.rotation.x = asin(direction.y)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
