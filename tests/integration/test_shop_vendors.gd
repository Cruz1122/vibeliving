extends SceneTree
## Integration test: each shop has its named vendor standing behind the counter
## in a fresh Freelancer run, before the player buys, hires or unlocks anything.
##
## "Locked state" here means the start of a new run: Freelancer stage, no
## hired employees, and the shop catalog filtered by stage (the
## preview_all_shop_items flag stays off). Nothing in the session gates the
## vendors; this test keeps it that way.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_shop_vendors.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const CATALOG: CharactersCatalogData = preload("res://game/content/characters/characters_catalog.tres")
const SHOPS := {
	&"shop_d2": {"interior": ^"D2/d2/Interior", "shop": &"d2", "counter": ^"cash_register"},
	&"shop_ntronix": {"interior": ^"Ntronix/ntronix/Interior", "shop": &"ntronix", "counter": ^"display_case"},
}

var _failures := 0
var _save_path := "user://shop_vendors_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	if intro != null:
		intro.cinematic_finished.emit(&"intro_resignation")
	# Let the deferred static batch run, so the check covers the map as played.
	for _frame in 6:
		await process_frame

	_check(not flow.preview_all_shop_items, "the run uses the stage-filtered catalog")
	_check(flow.progression.get_stage() == &"freelancer", "the run starts locked at Freelancer")
	_check(flow.company.get_employees().is_empty(), "nobody is hired yet")
	for shop_id: StringName in SHOPS:
		_check_vendor(flow._world, shop_id, SHOPS[shop_id])

	app.free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures == 0:
		print("PASS test_shop_vendors: both shops are attended by their catalog vendor in a locked run.")
		quit(0)
		return
	push_error("FAIL test_shop_vendors: %d checks failed" % _failures)
	quit(1)


func _check_vendor(world: Node3D, shop_id: StringName, entry: Dictionary) -> void:
	var interior := world.get_node_or_null(entry["interior"]) as Node3D
	var clerk := interior.get_node_or_null(^"ShopClerk") as Node3D if interior != null else null
	var player := world.get_tree().get_first_node_in_group(&"player") as Node3D
	var saved_position := player.global_position if player != null else Vector3.ZERO
	if player != null and interior != null:
		# Stand inside the shop so per-building interior culling exposes its vendor,
		# matching real play instead of inspecting Ntronix from inside the house.
		player.global_position = interior.to_global(Vector3(0.0, 0.05, 1.0))
		if world.has_method(&"refresh_interior_culling"):
			world.call(&"refresh_interior_culling")
	_check(clerk != null and clerk.is_visible_in_tree(), "%s has a visible vendor" % shop_id)
	if clerk != null:
		var profile: VendorProfileData = null
		for vendor: VendorProfileData in CATALOG.vendors:
			if vendor.shop_id == entry["shop"]:
				profile = vendor
		_check(profile != null and clerk.get_meta(&"vendor_id", &"") == profile.id
			and clerk.get_meta(&"display_name", "") == profile.display_name,
			"%s is attended by its catalog vendor (%s)" % [shop_id, clerk.get_meta(&"display_name", "?")])
		var meshes := clerk.find_children("*", "MeshInstance3D", true, false).filter(
			func(mesh: MeshInstance3D) -> bool: return mesh.is_visible_in_tree())
		_check(meshes.size() >= 4, "%s vendor keeps its body and clothes after batching" % shop_id)
		var attention := clerk.get_node_or_null(^"Attention")
		_check(attention != null and attention.has_method(&"hold_for_conversation"),
			"%s vendor turns toward the player while talking" % shop_id)
		var counter := interior.get_node_or_null(entry["counter"]) as Node3D
		_check(counter != null and clerk.position.distance_to(counter.position) < 1.5,
			"%s vendor stands at the counter" % shop_id)
	if player != null:
		player.global_position = saved_position
		if world.has_method(&"refresh_interior_culling"):
			world.call(&"refresh_interior_culling")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_shop_vendors: %s" % message)
