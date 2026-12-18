extends SceneTree
## Headless integration test for task B: five chips bites, one throw, and the
## Speedmin can. Drives the real SessionFlow, HUD and viewmodel.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_consumable_throw_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")

var _failures: int = 0
var _save_path := "user://consumable_throw_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	flow.economy.credit(1000, &"consumable_fixture")
	_check(flow._inventory.purchase(&"d2", &"papas", &"freelancer") == &"", "buy a chips packet")
	_check(flow._inventory.purchase(&"d2", &"speedmin", &"freelancer") == &"", "buy a Speedmin can")
	# New games start with an empty hotbar, so each slot the test presses gets its item first.
	_check((ui.get_node("Hud") as Control).get_quick_slot_ids() == [&"phone", &"vaper", &"papas", &"speedmin"],
		"the quick slots keep their order")
	flow._assign_quick_item(2, &"papas")
	flow._assign_quick_item(3, &"speedmin")
	flow._refresh_quick_inventory()

	_test_chips(flow, ui)
	_test_speedmin(flow, ui)
	_test_pause_during_throw(flow, ui)
	_test_slot_switch_during_throw(flow, ui)

	# Let the audio director release active loops and one-shot playbacks before teardown.
	_stop_audio(app)
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_consumable_throw_flow: five bites, one throw, count drops after the throw; Speedmin throws after its last sip")
	quit(0 if _failures == 0 else 1)


func _test_chips(flow: Node, ui: Node) -> void:
	var hud: Control = ui.get_node("Hud")
	var view: CanvasLayer = flow._viewmodel
	hud.quick_slot_select_requested.emit(&"papas")
	_check(view.get_equipped_item() == &"potato_chips", "the papas slot equips the packet")
	var animation := _animation(view)
	animation.advance(animation.get_animation(&"equip").length + 0.03)

	_check(view.use_equipped(), "the sealed packet opens")
	animation.advance(animation.get_animation(&"open").length + 0.03)
	_check(animation.current_animation == &"use", "opening the packet takes the first bite")
	for bite in 5:
		if bite > 0:
			_check(view.use_equipped(), "bite %d starts" % [bite + 1])
			_check(animation.current_animation == &"use", "bite %d plays the use clip" % [bite + 1])
		animation.advance(animation.get_animation(&"use").length + 0.03)
		if bite < 4:
			_check(flow._inventory.count_owned(&"papas") == 1, "bite %d keeps the packet" % [bite + 1])
			_check(hud.get_quick_slot_count(&"papas") == 1, "the HUD still shows one packet after bite %d" % [bite + 1])
			_check(animation.current_animation == &"idle", "bite %d returns to idle" % [bite + 1])
		else:
			_check(animation.current_animation == view.THROW_CLIP, "the fifth bite starts the throw")
			_check(flow._inventory.count_owned(&"papas") == 1, "the packet stays owned during the throw")
			_check(hud.get_quick_slot_count(&"papas") == 1, "the HUD count stays one during the throw")
	_check(animation.get_animation(view.THROW_CLIP).length > 0.3, "the throw clip has a visible duration")
	_check_item_flight(view, animation)
	animation.advance(animation.get_animation(view.THROW_CLIP).length + 0.03)
	_check(flow._inventory.count_owned(&"papas") == 0, "the empty packet leaves the inventory after the throw")
	_check(hud.get_quick_slot_count(&"papas") == 0, "the HUD count drops after the throw")
	_check(view.get_equipped_item() == &"hands", "the viewmodel returns to hands")
	_check(hud.get_selected_quick_slot() == &"", "the papas slot is released")


func _test_speedmin(flow: Node, ui: Node) -> void:
	var hud: Control = ui.get_node("Hud")
	var view: CanvasLayer = flow._viewmodel
	hud.quick_slot_select_requested.emit(&"speedmin")
	_check(view.get_equipped_item() == &"speedmin", "the Speedmin slot equips the can")
	var animation := _animation(view)
	animation.advance(animation.get_animation(&"equip").length + 0.03)
	var tick: float = flow._inventory.hold_tick_seconds(&"speedmin")
	var sips: int = flow._inventory.max_uses(&"speedmin")
	_check(is_equal_approx(tick, 0.5) and sips == 5, "a can holds 5 ticks of 0.5 s, got %d x %s" % [sips, tick])
	var requests: Array[Dictionary] = []
	flow.consumables.bar_deltas_requested.connect(func(deltas: Dictionary) -> void: requests.append(deltas))

	# Holding 1.2 s in the drinking pose completes two ticks; the partial third
	# tick is lost on release.
	_hold_drink(flow, view, animation, 1.2)
	_check(requests.size() == 2, "holding 1.2 s applies 2 sips, got %d" % requests.size())
	_check(flow.consumables.is_effect_active(), "the first tick starts the Speedmin effect")
	_check(flow._inventory.get_remaining_uses(&"speedmin") == 3, "the can keeps 3 ticks")
	animation.advance(animation.get_animation(&"use").length + 0.03)
	_check(requests.size() == 2, "releasing mid-tick applies nothing more")
	_check(animation.current_animation != view.THROW_CLIP, "a can with ticks left is kept")
	_check(view.get_equipped_item() == &"speedmin", "the can stays in hand")

	# Resuming continues from the 3 ticks left and stops by itself at the limit.
	_hold_drink(flow, view, animation, 5.0)
	_check(requests.size() == sips, "the can never gives more than %d ticks, got %d" % [sips, requests.size()])
	_check(not view._holding, "the empty can stops the drinking hold")
	animation.advance(animation.get_animation(&"use").length + 0.03)
	_check(animation.current_animation == view.THROW_CLIP, "the last tick starts the throw")
	_check(flow._inventory.count_owned(&"speedmin") == 1, "the can stays owned during the throw")
	_check(hud.get_quick_slot_count(&"speedmin") == 1, "the HUD keeps the can during the throw")
	_check_item_flight(view, animation)
	animation.advance(animation.get_animation(view.THROW_CLIP).length + 0.03)
	_check(flow._inventory.count_owned(&"speedmin") == 0, "the empty can leaves the inventory after the throw")
	_check(hud.get_quick_slot_count(&"speedmin") == 0, "the HUD drops the can after the throw")
	_check(view.get_equipped_item() == &"hands", "the viewmodel returns to hands after the can")


## Presses use, lifts the can to the drinking pose, holds it [param seconds]
## more in 0.1 s frames and releases, the way the real input drives it.
func _hold_drink(flow: Node, view: CanvasLayer, animation: AnimationPlayer, seconds: float) -> void:
	flow._use_selected_item(true)
	_check(view._holding, "pressing use holds the can")
	while view._holding and animation.current_animation_position < view.HOLD_START:
		view._process(0.02)
	var frames := roundi(seconds / 0.1)
	for _frame: int in frames:
		if not view._holding:
			break
		view._process(0.1)
	flow._use_selected_item(false)


func _check_item_flight(view: CanvasLayer, animation: AnimationPlayer) -> void:
	var item := view.find_child("held_item", true, false) as Node3D
	animation.seek(view.THROW_RELEASE - 0.02, true)
	view._process(0.0)
	_check(not item.top_level, "the item stays in the hand through the wind-up")
	animation.seek(view.THROW_RELEASE, true)
	view._process(0.0)
	var released := item.global_transform
	_check(item.top_level, "the item leaves the wrist at release")
	animation.seek(view.THROW_RELEASE + 0.25, true)
	view._process(0.0)
	_check(item.global_position.distance_to(released.origin) > 0.5, "the item travels after release")
	_check(not item.global_basis.is_equal_approx(released.basis), "the item tumbles after release")
	_check(item.global_basis.get_scale().is_equal_approx(released.basis.get_scale()),
		"the item keeps its size in flight")


func _test_pause_during_throw(flow: Node, ui: Node) -> void:
	var hud: Control = ui.get_node("Hud")
	var view: CanvasLayer = flow._viewmodel
	flow._inventory.purchase(&"d2", &"papas", &"freelancer")
	flow._refresh_quick_inventory()
	for _bite in 4:
		flow._inventory.use_consumable(&"papas")
	var animation := _reach_empty_chips_throw(hud, view)
	_check(view.is_throwing(), "the fifth bite is throwing")
	flow._set_view(flow.View.PAUSE)
	_check(not view.is_throwing(), "leaving the world ends the throw")
	_check(flow._inventory.count_owned(&"papas") == 0, "the empty packet is discarded on the view change")
	_check(hud.get_quick_slot_count(&"papas") == 0, "the HUD drops the packet on the view change")
	_check(view.get_equipped_item() == &"hands", "the viewmodel goes to hands when paused")
	flow._set_view(flow.View.WORLD)
	_check(view.get_equipped_item() == &"hands", "resuming does not re-equip the empty packet")
	_check(animation.get_animation(view.THROW_CLIP).length > 0.3, "the interrupted throw clip existed")


func _test_slot_switch_during_throw(flow: Node, ui: Node) -> void:
	var hud: Control = ui.get_node("Hud")
	var view: CanvasLayer = flow._viewmodel
	flow._inventory.purchase(&"d2", &"papas", &"freelancer")
	flow._inventory.purchase(&"d2", &"papas", &"freelancer")
	flow._refresh_quick_inventory()
	for _bite in 4:
		flow._inventory.use_consumable(&"papas")
	_reach_empty_chips_throw(hud, view)
	_check(flow._inventory.count_owned(&"papas") == 2, "both packets are owned during the throw")
	hud.quick_slot_select_requested.emit(&"papas")
	_check(not view.is_throwing(), "selecting a slot ends the throw")
	_check(flow._inventory.count_owned(&"papas") == 1, "only the empty packet is discarded")
	_check(view.get_equipped_item() == &"potato_chips", "the second packet is equipped")
	var model := view.get_node("Rig/ModelMount").get_child(0)
	_check(model.find_child("bag_seal").visible, "the second packet is sealed")


## Pre-consumes four bites, equips the packet and advances open+use so the next
## use animation empties it and starts the throw.
func _reach_empty_chips_throw(hud: Control, view: CanvasLayer) -> AnimationPlayer:
	hud.quick_slot_select_requested.emit(&"papas")
	var animation := _animation(view)
	animation.advance(animation.get_animation(&"equip").length + 0.03)
	view.use_equipped()
	animation.advance(animation.get_animation(&"open").length + 0.03)
	animation.advance(animation.get_animation(&"use").length + 0.03)
	return animation


func _animation(view: CanvasLayer) -> AnimationPlayer:
	var mount := view.get_node("Rig/ModelMount")
	return mount.get_child(0).find_child("AnimationPlayer", true, false) as AnimationPlayer


func _stop_audio(app: AppRoot) -> void:
	for player: Node in app.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
	for player: Node in app.find_children("*", "AudioStreamPlayer3D", true, false):
		(player as AudioStreamPlayer3D).stop()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL test_consumable_throw_flow: %s" % message)
