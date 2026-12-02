extends SceneTree
## Headless test: tutorial_help.tscn driven by the R1 stand-in (stubs/tutorial_flow_stub.gd)
## the way R1 will wire it (#110, #154). Covers the day-1 helps of #142.
## Run: godot --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_flow.gd

const HelpScene: PackedScene = preload("res://game/presentation/tutorial/tutorial_help.tscn")
const TextsStub = preload("res://game/presentation/tutorial/stubs/tutorial_texts_stub.gd")
const FlowStub = preload("res://game/presentation/tutorial/stubs/tutorial_flow_stub.gd")
const PlaygroundScene: PackedScene = preload("res://game/presentation/tutorial/tutorial_playground.tscn")
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]

var _failures: int = 0
var _shown: Array[StringName] = []


func _initialize() -> void:
	await _test_day_one()
	await _test_dismiss_does_not_block_the_flow()
	await _test_save_and_load()
	await _test_every_rule_has_a_text()
	for container_size in SIZES:
		await _test_playground(container_size)
	if _failures == 0:
		print("PASS test_tutorial_flow")
	quit(1 if _failures > 0 else 0)


## Builds the view and the stub, wired as R1 would wire them.
func _make() -> Array:
	var frame := Control.new()
	frame.size = Vector2(1920, 1080)
	root.add_child(frame)
	var view: Control = HelpScene.instantiate()
	view.appear_duration = 0.0
	view.completed_hold = 0.0
	frame.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.set_help_texts(TextsStub.entries())
	var flow: Node = FlowStub.new()
	frame.add_child(flow)
	flow.show_requested.connect(func(id: StringName, _context: StringName) -> void: view.show_help(id))
	flow.complete_requested.connect(view.complete_help)
	flow.hide_requested.connect(view.hide_help)
	view.help_dismissed.connect(flow.on_help_closed)
	view.help_completed.connect(flow.on_help_closed)
	view.help_hidden.connect(flow.on_help_hidden)
	_shown.clear()
	view.help_shown.connect(func(id: StringName) -> void: _shown.append(id))
	await process_frame
	return [frame, view, flow]


func _test_day_one() -> void:
	var made: Array = await _make()
	var view: Control = made[1]
	var flow: Node = made[2]
	flow.notify_event(&"game_started")
	_check(view.get_current_help() == &"step_01_movement_phone", "a new game shows step 1 (moverse y celular)")
	flow.notify_event(&"game_started")
	flow.notify_event(&"phone_opened")
	_check(view.is_help_done(&"step_01_movement_phone"), "opening the phone completes step 1 (TUT-002)")
	_check(view.get_current_help() == &"tip_pause_and_close", "then the help to close screens shows")
	flow.notify_event(&"phone_closed")
	flow.notify_event(&"offer_received")
	_check(view.get_current_help() == &"tip_contracts_balance", "an offer shows the contracts help (aceptar)")
	flow.notify_event(&"contract_accepted")
	_check(view.get_current_help() == &"step_03_contract_laptop", "accepting shows step 3 (portátil, Enter)")
	flow.notify_event(&"interact_prompt_shown")
	flow.notify_event(&"interacted")
	_check(view.is_help_done(&"tip_world_interact"), "sitting down with E completes the interact help")
	flow.notify_event(&"first_attempt")
	_check(view.is_help_done(&"step_03_contract_laptop"), "the first Enter completes step 3 (TUT-004)")
	_check(view.get_current_help() == &"step_04_complete_deliver", "then step 4 (entregar) shows")
	flow.notify_event(&"contract_delivered")
	_check(view.get_current_help() == &"step_06_sleep_days", "delivering shows the sleep help")
	flow.notify_event(&"slept")
	_check(not view.is_help_visible(), "sleeping completes the last help of day 1")
	for id in _shown:
		_check(_shown.count(id) == 1, "%s appeared once" % id)
	for id: StringName in [&"step_01_movement_phone", &"tip_pause_and_close", &"tip_contracts_balance", &"step_03_contract_laptop", &"step_04_complete_deliver", &"step_06_sleep_days"]:
		_check(_shown.has(id), "%s was shown on day 1" % id)
	made[0].free()


func _test_dismiss_does_not_block_the_flow() -> void:
	var made: Array = await _make()
	var view: Control = made[1]
	var flow: Node = made[2]
	flow.notify_event(&"game_started")
	view.request_dismiss()
	_check(not view.is_help_visible(), "the player can close step 1 before doing it")
	flow.notify_event(&"phone_opened")
	_check(view.get_current_help() == &"tip_pause_and_close", "the next help still shows after a dismissal")
	_check(_shown.count(&"step_01_movement_phone") == 1, "a dismissed step does not come back")
	made[0].free()


func _test_save_and_load() -> void:
	var made: Array = await _make()
	var flow: Node = made[2]
	flow.notify_event(&"game_started")
	flow.notify_event(&"phone_opened")
	flow.notify_event(&"phone_closed")
	var save: Dictionary = flow.to_save()
	made[0].free()
	var loaded: Array = await _make()
	var view: Control = loaded[1]
	var new_flow: Node = loaded[2]
	new_flow.load_save(save)
	view.set_done_helps(new_flow.get_done())  # what R1 does after loading (#154)
	new_flow.notify_event(&"game_started")
	new_flow.notify_event(&"phone_opened")
	_check(_shown.is_empty(), "after loading, the helps already done do not show again (%s)" % [_shown])
	new_flow.notify_event(&"offer_received")
	_check(view.get_current_help() == &"tip_contracts_balance", "after loading, the pending helps still show")
	loaded[0].free()


func _test_every_rule_has_a_text() -> void:
	var ids: Array = TextsStub.entries().map(func(e: Dictionary) -> StringName: return e.id)
	for rule: Dictionary in FlowStub.RULES:
		_check(ids.has(rule.id), "rule %s has a text in the catalog copy" % rule.id)


## Every help the flow can show, previewed in the playground with its stand-in target.
func _test_playground(container_size: Vector2) -> void:
	var frame := Control.new()
	frame.size = container_size
	root.add_child(frame)
	var playground: Control = PlaygroundScene.instantiate()
	playground.show_controls = false
	frame.add_child(playground)
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	var help: Control = playground.get_node("TutorialHelp")
	help.appear_duration = 0.0
	var bounds := Rect2(Vector2.ZERO, container_size)
	for rule: Dictionary in FlowStub.RULES:
		playground.preview_help(rule.id)
		for i in 3:
			await process_frame
		var tag: String = "%s at %dx%d" % [rule.id, int(container_size.x), int(container_size.y)]
		_check(help.get_current_help() == rule.id, "playground shows %s" % tag)
		_check(bounds.encloses(help.get_card_rect()), "card inside the screen: %s" % tag)
		_check(help.is_text_fully_visible(), "no text cut: %s" % tag)
		for target: Rect2 in help.get_target_rects():
			_check(not help.get_card_rect().intersects(target), "card does not cover the target: %s" % tag)
		if not (playground.targets_for(rule.context) as Array).is_empty():
			_check(help.get_target_rects().size() >= 1, "the stand-in target is found: %s" % tag)
		help.hide_help()
	frame.free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: %s" % message)
