extends SceneTree
## Small run state that lives outside the domain providers survives a save and a
## Continue (A16-018, A20-014): the LinkedOut name and headline, and the D2
## shelf units sold out until the next restock. A v1.0.0 save, which has
## neither, loads with the defaults.
##
##   godot --headless --path . -s res://tests/integration/test_small_state_round_trip.gd

const MAIN := preload("res://game/app/main.tscn")
const FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"
const PROFILE_NAME := "Ana Pérez"
const PROFILE_HEADLINE := "Vibecoder en pausa"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://small_state_%d_%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.copy_absolute(FIXTURE, path) != OK:
		printerr("FAIL test_small_state_round_trip: cannot copy the v1.0.0 fixture")
		quit(1)
		return
	var app := _continue(path)
	var flow: Node = app.get_node("SessionFlow")
	var phone: Control = flow._phone
	var stock: Array = flow._world._d2_stock
	_check(phone.get_linkedout_profile_text() == PackedStringArray(["", ""]), "v1.0.0: the profile text defaults to empty")
	_check(stock.all(_on_shelf), "v1.0.0: every D2 unit is on the shelf")
	# Two units the player can buy now, one from each end of the shelves (the
	# shop tutorial may still lock some products).
	var buyable: Array[int] = []
	for index: int in stock.size():
		if stock[index].can_interact():
			buyable.append(index)
	_check(buyable.size() >= 2, "at least two D2 units can be bought")
	var sold_units: Array[int] = []
	if buyable.size() >= 2:
		sold_units = [buyable.front(), buyable.back()]

	phone.linkedout_profile_submitted.emit(PROFILE_NAME, PROFILE_HEADLINE)
	_check(flow._milestones.profile_submitted, "sending the profile records it")
	for index: int in sold_units:
		flow._buy_display_product(stock[index])
		_check(not _on_shelf(stock[index]), "D2 unit %d is sold out after buying it" % index)
	var next_restock: int = flow._world._next_d2_restock
	flow.session.clock.sleep()
	await process_frame
	await process_frame
	_check(flow.session.clock.get_day() == 4, "sleeping saves day 4")
	_check(next_restock > 4, "day 4 does not restock D2 yet")
	app.free()

	app = _continue(path)
	flow = app.get_node("SessionFlow")
	stock = flow._world._d2_stock
	_check(flow.session.clock.get_day() == 4, "Continue restores day 4")
	_check(
		flow._phone.get_linkedout_profile_text() == PackedStringArray([PROFILE_NAME, PROFILE_HEADLINE]),
		"Continue restores the LinkedOut name and headline"
	)
	for index: int in stock.size():
		var expected := not sold_units.has(index)
		_check(_on_shelf(stock[index]) == expected, "D2 unit %d is %s after Continue" % [index, "available" if expected else "sold out"])
	_check(flow._world._next_d2_restock == next_restock, "Continue restores the next D2 restock day")
	while flow.session.clock.get_day() < next_restock:
		flow.session.clock.sleep()
		await process_frame
		await process_frame
	_check(stock.all(_on_shelf), "the restock day refills the restored shelves")
	app.free()

	for suffix: String in ["", SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(path + suffix)
	if _failures == 0:
		print("PASS test_small_state_round_trip")
	quit(0 if _failures == 0 else 1)


## A sold-out unit is hidden until the restock (its interaction may also be
## locked by the shop tutorial, so that is not the signal).
func _on_shelf(unit: Node) -> bool:
	return (unit.get_parent() as Node3D).visible


func _continue(path: String) -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	return app


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_small_state_round_trip: %s" % message)
