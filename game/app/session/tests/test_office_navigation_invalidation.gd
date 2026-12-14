extends SceneTree
## The cached office walk graphs (T-218: A20-002) are dropped by every session path that
## changes the walkable floor: placing and storing furniture, and the Startup upgrade.
## Selling a carried item changes no placed furniture, so it must keep them.
## Uses the real session with physical offices.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_navigation_invalidation.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://office_navigation_invalidation_%d.save" % OS.get_process_id()
	root.add_child(app)
	var flow := app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	app.presentation_mount.get_node(^"IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame

	var office := flow._world.get_node(^"StartupOffice") as Node3D
	# A table across the room blocks the straight line, so every request uses the graph.
	flow._world.mount_furniture(&"mesa_reuniones", office.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.5)))
	for _i in 3:
		await physics_frame
	var from := office.to_global(Vector3(-2.2, 0.115, 0.5))
	var to := office.to_global(Vector3(2.2, 0.115, 0.5))

	await _check_upgrade(flow, from, to)
	await _check_place_and_store(flow, office, from, to)
	await _check_sell(flow, office, from, to)

	app.free()
	await create_timer(0.5).timeout
	if _failures == 0:
		print("PASS test_office_navigation_invalidation")
	else:
		printerr("FAIL test_office_navigation_invalidation: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


## Buying Startup (the office upgrade) drops the graphs.
func _check_upgrade(flow: Node, from: Vector3, to: Vector3) -> void:
	flow.economy.credit(120000, &"office_navigation_test")
	_prime(flow, from, to)
	_check(_cached(flow) >= 1, "a request caches the floor graph")
	var builds := _builds(flow)
	flow._open_office(&"startup")
	_check(flow.progression.has_reached(&"startup"), "the Startup upgrade went through")
	_check(_cached(flow) == 0, "the office upgrade drops the cached graphs")
	_prime(flow, from, to)
	_check(_builds(flow) == builds + 1, "the next request after the upgrade builds exactly one graph (%d -> %d)" % [builds, _builds(flow)])
	await process_frame


## Placing and then storing a chair each drop the graphs.
func _check_place_and_store(flow: Node, office: Node3D, from: Vector3, to: Vector3) -> void:
	_prime(flow, from, to)
	var builds := _builds(flow)
	var chair := _place(flow, &"silla", Transform3D(Basis.IDENTITY, office.to_global(Vector3(1.0, 0.115, 1.5))))
	_check(_cached(flow) == 0, "placing furniture through the session drops the cached graphs")
	for _i in 3:
		await physics_frame
	_prime(flow, from, to)
	_check(_builds(flow) == builds + 1, "the request after placing builds exactly one graph (%d -> %d)" % [builds, _builds(flow)])
	builds = _builds(flow)
	_check(flow._store_furniture(chair), "the chair goes back to the inventory")
	_check(_cached(flow) == 0, "storing furniture drops the cached graphs")
	_prime(flow, from, to)
	_check(_builds(flow) == builds + 1, "the request after storing builds exactly one graph (%d -> %d)" % [builds, _builds(flow)])


## Selling needs a carried unit (a placed one is refused) and moves no furniture.
func _check_sell(flow: Node, office: Node3D, from: Vector3, to: Vector3) -> void:
	var placed := _place(flow, &"silla", Transform3D(Basis.IDENTITY, office.to_global(Vector3(-1.0, 0.115, 1.5))))
	flow._inventory.grant(&"silla")
	var carried: int = flow._inventory.available_units(&"silla").back()
	for _i in 3:
		await physics_frame
	_prime(flow, from, to)
	var builds := _builds(flow)
	_check(flow._inventory.sell(StringName(str(placed))) != &"", "a placed unit cannot be sold")
	flow._sell_item(StringName(str(carried)))
	_check(_cached(flow) >= 1 and _builds(flow) == builds, "selling a carried unit keeps the cached graphs")
	_prime(flow, from, to)
	_check(_builds(flow) == builds, "and the next request builds nothing")


func _prime(flow: Node, from: Vector3, to: Vector3) -> void:
	flow._world.meeting_walk(&"startup", from, to, RID())


func _cached(flow: Node) -> int:
	return int(flow._world.office_walk_graph_count())


func _builds(flow: Node) -> int:
	return int(flow._world.office_walk_graph_builds())


func _place(flow: Node, product: StringName, pose: Transform3D) -> int:
	flow._inventory.grant(product)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, pose)
	return unit


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
