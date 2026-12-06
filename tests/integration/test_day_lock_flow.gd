extends SceneTree
## 04:00 in the real main scene (#152): the clock stays frozen until sleep, the
## sleep bar reaches its effective capacity, vibecoding keeps adding work, and a
## locked save restores with the same rule. Also checks the ScrollTok speed-up.

const MAIN := preload("res://game/app/main.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

var _failures := 0
var _save_path := "user://day_lock_integration_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_scrolltok_curve()
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	var intro: Control = ui.get_node("IntroCinematic")
	for beat: int in range(intro.get_beat_count() + 1):
		intro.skip_beat()
	await process_frame
	var phone: Control = ui.get_node("Phone")
	_press_action(&"open_phone")
	_check(phone.visible, "the phone opens once the intro has finished")
	phone.contract_accept_requested.emit(INTRO_ID)
	_test_scrolltok_session(flow, phone)

	await _interact(app, &"computer")
	var computer: Control = ui.get_node("ComputerScreen")
	var hud: Control = ui.get_node("Hud")
	var vitals: VitalsState = app.get_player_vitals()
	var clock: GameClock = flow.session.clock
	_check(computer.is_session_running(), "the laptop starts a session before 04:00")
	# Everything from 03:59 to the hit after the lock runs without awaiting a
	# frame, so the clock crosses 04:00 only through the advance() below.
	clock.from_save({"day": 1, "elapsed": GameClock.REAL_SECONDS_PER_DAY - 1.0})
	_check(vitals.get_bar_value(&"sleep") < vitals.get_bar_capacity(&"sleep"), "sleep is below capacity before 04:00")
	var progress: float = computer.get_progress()
	computer.attempt_requested.emit(0.5)
	_check(not clock.is_locked() and computer.get_progress() > progress, "a hit just before 04:00 adds work")

	clock.advance(1.0)
	_check(clock.is_locked() and clock.get_hour() == 4 and clock.get_minute() == 0, "the clock freezes at 04:00")
	_check_sleep_at_capacity(vitals, hud, "at 04:00")
	_check(hud.is_lock_notice_visible(), "the HUD shows the 04:00 notice")
	_check(computer.is_session_running() and not computer.is_progress_blocked(), "the open session keeps running at 04:00")
	progress = computer.get_progress()
	computer.attempt_requested.emit(0.5)
	_check(computer.get_progress() > progress, "a hit just after 04:00 adds work")

	clock.advance(120.0)
	_check(clock.is_locked() and clock.get_hour() == 4 and clock.get_minute() == 0, "the clock stays at 04:00 until sleep")
	computer.computer_close_requested.emit()
	await _interact(app, &"computer")
	_check(computer.visible and computer.is_session_running(), "the laptop reopens a session at 04:00")
	_check(not computer.is_progress_blocked(), "the reopened session is not blocked")
	progress = computer.get_progress()
	computer.attempt_requested.emit(0.5)
	_check(computer.get_progress() > progress, "a reopened session at 04:00 adds work")
	computer.computer_close_requested.emit()

	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(75.0)
	_check(phone.get_current_app() == &"scrolltok" and is_equal_approx(clock.time_scale, 2.5),
		"ScrollTok can run and accelerate at 04:00")
	clock.advance(30.0)
	_check(clock.is_locked() and clock.get_hour() == 4 and clock.get_minute() == 0,
		"ScrollTok cannot advance the clock beyond 04:00")
	_check_sleep_at_capacity(vitals, hud, "after using ScrollTok at 04:00")
	phone.request_close()

	# A save written by a build that froze at 04:00 without filling the bar.
	vitals.set_bar_value(&"sleep", 0.3)
	_check(flow.session.save_service.save_now() == OK, "the locked day can be saved")
	app.free()

	app = _open_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	title = ui.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	hud = ui.get_node("Hud")
	vitals = app.get_player_vitals()
	_check(flow.session.clock.is_locked() and flow.session.clock.get_hour() == 4, "Continue restores the locked clock")
	_check_sleep_at_capacity(vitals, hud, "after Continue at 04:00")
	_check(hud.is_lock_notice_visible(), "Continue at 04:00 shows the notice")
	await _interact(app, &"computer")
	computer = ui.get_node("ComputerScreen")
	progress = computer.get_progress()
	computer.attempt_requested.emit(0.5)
	_check(computer.is_session_running() and computer.get_progress() > progress, "a restored 04:00 session adds work")
	computer.computer_close_requested.emit()
	await _interact(app, &"bed")
	await process_frame
	clock = flow.session.clock
	_check(clock.get_day() == 2 and clock.get_hour() == 8 and not clock.is_locked(), "sleeping at 04:00 wakes at 08:00 on day 2")
	_check(not hud.is_lock_notice_visible(), "waking up hides the 04:00 notice")
	_check(vitals.get_bar_value(&"sleep") < vitals.get_bar_capacity(&"sleep"), "sleeping lowers the full sleep bar")
	_test_scrolltok_phone_factor(app, flow, ui.get_node("Phone"))
	app.free()
	# Let the audio server release the session's playbacks before quitting.
	await create_timer(0.5).timeout

	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_day_lock_flow: 04:00 sleep at capacity, work continues, locked Continue, ScrollTok speed & phone factor")
	quit(0 if _failures == 0 else 1)


## The ScrollTok speed curve: 1x to 2.5x with a smoothstep over 75 real seconds.
func _test_scrolltok_curve() -> void:
	var vitals := VitalsState.new()
	var cycle := WellbeingCycle.new(vitals)
	var expected := {0.0: 1.0, 37.5: 1.75, 75.0: 2.5, 150.0: 2.5}
	var elapsed := 0.0
	for at: float in expected:
		var scale := cycle.scrolltok_tick(at - elapsed)
		elapsed = at
		_check(is_equal_approx(scale, expected[at]), "ScrollTok runs at %sx after %ss, got %s" % [expected[at], at, scale])
	cycle.stop_scrolltok()
	_check(is_equal_approx(cycle.scrolltok_tick(0.0), 1.0), "leaving ScrollTok restarts the curve at 1x")
	vitals.set_bar_value(&"dopamine", 0.0)
	cycle.scrolltok_tick(30.0, 1.5)
	_check(is_equal_approx(vitals.get_bar_value(&"dopamine"), 0.225), "ScrollTok multiplies dopamine pulse by phone factor")


## Buying a higher phone applies PhoneTierData.dopamine_factor during ScrollTok (#191).
func _test_scrolltok_phone_factor(app: AppRoot, flow: Node, phone: Control) -> void:
	var vitals: VitalsState = app.get_player_vitals()
	vitals.set_bar_value(&"dopamine", 0.0)
	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(30.0)
	_check(is_equal_approx(vitals.get_bar_value(&"dopamine"), 0.15), "level 1 phone grants 0.15 dopamine per 30s of ScrollTok")
	phone.request_close()

	flow.economy.credit(1000, &"phone_upgrade_fixture")
	_check(flow._inventory.purchase(&"ntronix", &"celular_nivel_2", &"freelancer") == &"", "buy level 2 phone at Ntronix")
	vitals.set_bar_value(&"dopamine", 0.0)
	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(30.0)
	var tier2: PhoneTierData = flow._active_phone_tier()
	_check(tier2 != null and tier2.level == 2, "active phone tier upgrades to level 2 after purchase")
	_check(is_equal_approx(vitals.get_bar_value(&"dopamine"), 0.15 * tier2.dopamine_factor),
		"level 2 phone multiplies ScrollTok dopamine by phone_level_2.tres dopamine_factor")
	phone.request_close()

	var original_factor: float = tier2.dopamine_factor
	tier2.dopamine_factor = 2.0
	vitals.set_bar_value(&"dopamine", 0.0)
	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(30.0)
	_check(is_equal_approx(vitals.get_bar_value(&"dopamine"), 0.30),
		"changing level 2 PhoneTierData.dopamine_factor changes ScrollTok dopamine immediately")
	tier2.dopamine_factor = original_factor
	phone.request_close()


## The main scene applies the curve to the clock and resets it on exit.
func _test_scrolltok_session(flow: Node, phone: Control) -> void:
	var clock: GameClock = flow.session.clock
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(18.75)
	var first_speed := clock.time_scale
	_check(first_speed > 1.0 and first_speed < 1.75, "ScrollTok speeds up during the first quarter")
	flow._process(18.75)
	_check(is_equal_approx(clock.time_scale, 1.75), "ScrollTok speeds the clock to 1.75x halfway")
	flow._process(18.75)
	_check(clock.time_scale > 1.75 and clock.time_scale < 2.5, "ScrollTok keeps speeding up after halfway")
	flow._process(18.75)
	_check(is_equal_approx(clock.time_scale, 2.5), "ScrollTok reaches 2.5x at 75 seconds")
	phone.request_close()
	_check(is_equal_approx(clock.time_scale, 1.0), "closing the phone returns the clock to 1x")
	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	flow._process(37.5)
	_check(is_equal_approx(clock.time_scale, 1.75), "a new ScrollTok session starts the ramp again")
	phone.request_close()
	_check(is_equal_approx(clock.time_scale, 1.0), "closing ScrollTok again returns the clock to 1x")


func _check_sleep_at_capacity(vitals: VitalsState, hud: Control, when: String) -> void:
	var capacity := vitals.get_bar_capacity(&"sleep")
	_check(is_equal_approx(vitals.get_bar_value(&"sleep"), capacity), "Vitals sleep is at capacity %s" % when)
	_check(is_equal_approx(hud.get_bar_value(&"sleep"), capacity), "the HUD sleep bar is full %s" % when)


func _open_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	return app


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_day_lock_flow: %s" % message)
