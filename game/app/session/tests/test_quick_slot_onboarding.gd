extends SceneTree
## Quick-slot onboarding in the real session (T-314: A18-001).
##
## - Selecting an empty quick slot flashes a prompt explaining how to assign an item.
## - Buying a quick-capable carried product not yet in the hotbar assigns it to the first
##   free quick slot and flashes which slot it landed in.
## - Buying another unit of an already-assigned product does not duplicate or move it.
## - Placeable furniture does not take a quick slot on purchase, and a full hotbar is never
##   overwritten.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_quick_slot_onboarding.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0
var _flow: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = "user://quick_slot_onboarding_%d.save" % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_flow = app.get_node(^"SessionFlow")
	_flow._player.set_physics_process(false)

	var slots: Array[StringName] = _flow.hud.get_quick_slot_ids()
	_check(_flow._inventory.quick_items() == [&"", &"", &"", &""], "new game starts with an empty hotbar")

	# Pressing an empty quick slot explains how to open the inventory to assign an item.
	_flow._on_quick_slot(slots[0])
	_check(_flow._prompt.visible and _flow._prompt.text.contains("Ranura vacía") and _flow._prompt.text.contains("inventario"),
		"selecting an empty quick slot explains how to assign (got '%s')" % _flow._prompt.text)

	# A new game keeps the tutorial shops locked, and Speedmin is the one product still on sale.
	# Its purchase is the player's first one, so it must already land in the first free slot.
	_flow.economy.credit(50000, &"quick_slot_test")
	_check(_flow._tutorial_shops_locked(), "a new game starts with the tutorial shops locked")
	_check(_flow._purchase_item(&"d2", &"speedmin") == &"", "buying speedmin with the shops locked succeeds")
	_check(_flow._inventory.quick_items()[0] == &"speedmin",
		"the first purchase of a new game is auto-assigned to slot 1 (got %s)" % [_flow._inventory.quick_items()])
	_check(_flow._prompt.text.contains("Speedmin") and _flow._prompt.text.contains("1"),
		"the locked-shops auto-assign flashes the item name and slot number (got '%s')" % _flow._prompt.text)

	# Unlock shops (post-m03 gameplay).
	_flow.preview_all_shop_items = true

	# Buying Papas takes the next free slot (index 1) and says which slot.
	_check(_flow._purchase_item(&"d2", &"papas") == &"", "buying papas succeeds")
	_check(_flow._inventory.quick_items()[1] == &"papas",
		"buying papas auto-assigns it to the first free quick slot (got %s)" % [_flow._inventory.quick_items()])
	_check(_flow._prompt.text.contains("Papas") and _flow._prompt.text.contains("2"),
		"auto-assign flashes the item name and slot number (got '%s')" % _flow._prompt.text)

	# Buying a second bag does not duplicate or move it.
	_flow._prompt.text = ""
	_check(_flow._purchase_item(&"d2", &"papas") == &"", "buying a second papas succeeds")
	_check(_flow._inventory.quick_items() == [&"speedmin", &"papas", &"", &""],
		"a product already in the hotbar is not duplicated (%s)" % [_flow._inventory.quick_items()])

	# Buying furniture does not consume a quick slot.
	_check(_flow._purchase_item(&"ntronix", &"silla") == &"", "buying a chair succeeds")
	_check(_flow._inventory.quick_items() == [&"speedmin", &"papas", &"", &""],
		"placeable furniture does not clutter quick slots (%s)" % [_flow._inventory.quick_items()])

	# Buying a vaper takes slot 3 (index 2).
	_check(_flow._purchase_item(&"ntronix", &"vaper_nivel_1") == &"", "buying vaper_nivel_1 succeeds")
	_check(_flow._inventory.quick_items()[2] == &"vaper_nivel_1",
		"buying vaper_nivel_1 auto-assigns it to slot 3 (got %s)" % [_flow._inventory.quick_items()])

	# Fill slot 4 and verify a full hotbar is never overwritten.
	_flow._assign_quick_item(3, &"phone")
	_check(_flow._purchase_item(&"ntronix", &"vaper_nivel_2") == &"", "buying vaper_nivel_2 succeeds")
	_check(_flow._inventory.quick_items() == [&"speedmin", &"papas", &"vaper_nivel_1", &"phone"],
		"a full hotbar is left unchanged on purchase (%s)" % [_flow._inventory.quick_items()])

	DirAccess.remove_absolute(ProjectSettings.globalize_path(app.save_path))
	if _failures == 0:
		print("PASS test_quick_slot_onboarding")
	else:
		printerr("FAIL test_quick_slot_onboarding: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
