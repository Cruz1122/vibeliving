extends SceneTree

const MAIN := preload("res://game/app/app_root.tscn")
const RunMilestones = preload("res://game/app/session/run_milestones.gd")

var _failures := 0
var _save_path := "user://debug_console_test_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_registry_unit()
	await _test_live_console_and_commands()
	DirAccess.remove_absolute(_save_path)
	if _failures > 0:
		push_error("test_debug_console: %d failure(s)" % _failures)
		quit(1)
		return
	print("test_debug_console: OK")
	quit(0)


func _test_registry_unit() -> void:
	var reg := DebugCommandRegistry.new()
	var captured: Array[String] = []
	var registered := reg.register_spec({
		"name": "ping",
		"aliases": ["p"],
		"category": "test",
		"usage": "ping <msg>",
		"summary": "Echoes a message.",
		"handler": func(args: PackedStringArray) -> Dictionary:
			captured.append(" ".join(args))
			return DebugCommandRegistry.ok("pong:" + " ".join(args)),
		"completer": func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["hola", "mundo"]),
	})
	_check(registered, "register_spec registers custom command")
	_check(reg.has_command("ping") and reg.has_command("p"), "command and alias resolve")

	var res := reg.execute("p \"hola mundo\"")
	_check(bool(res["ok"]) and res["output"] == "pong:hola mundo", "quoted argument parsed through alias")
	_check(captured.size() == 1 and captured[0] == "hola mundo", "handler received exact tokenized arg")

	var unknown := reg.execute("does_not_exist")
	_check(not bool(unknown["ok"]), "unknown command returns error")

	var comp_cmd := reg.complete("pi")
	_check(comp_cmd.size() == 1 and comp_cmd[0] == "ping", "command name autocomplete works")
	var comp_arg := reg.complete("ping ho")
	_check(comp_arg.size() == 1 and comp_arg[0] == "ping hola", "argument autocomplete works")

	var pred_cmd := reg.predict("pi")
	_check(pred_cmd.size() == 1 and pred_cmd[0]["insert"] == "ping", "predict matches command prefix")
	var pred_sub := reg.predict("ping ndo")
	_check(pred_sub.size() == 1 and pred_sub[0]["insert"] == "ping mundo", "predict matches argument substring")

	# Currency parser (lukas & palos)
	_check(_lukas("5000") == 5000, "parse_lukas plain integer")
	_check(_lukas("-80") == -80, "parse_lukas negative integer")
	_check(_lukas("5p") == 5000, "parse_lukas 5p == 5000")
	_check(_lukas("1,5p") == 1500, "parse_lukas 1,5p == 1500")
	_check(_lukas("2.25palos") == 2250, "parse_lukas 2.25palos == 2250")
	_check(_lukas("200lukas") == 200, "parse_lukas 200lukas == 200")
	_check(not bool(DebugCommandRegistry.parse_lukas("abc")["ok"]), "parse_lukas rejects non-number")

	# Toggle key detection
	var bar_key := InputEventKey.new()
	bar_key.pressed = true
	bar_key.unicode = ord("|")
	bar_key.keycode = KEY_BAR
	_check(DebugConsole.is_toggle_key(bar_key), "| key triggers toggle")

	var quoteleft_key := InputEventKey.new()
	quoteleft_key.pressed = true
	quoteleft_key.physical_keycode = KEY_QUOTELEFT
	_check(DebugConsole.is_toggle_key(quoteleft_key), "physical key left of 1 triggers toggle")

	var a_key := InputEventKey.new()
	a_key.pressed = true
	a_key.keycode = KEY_A
	a_key.unicode = ord("a")
	_check(not DebugConsole.is_toggle_key(a_key), "regular letter does not trigger toggle")


func _test_live_console_and_commands() -> void:
	DirAccess.remove_absolute(_save_path)
	var app := MAIN.instantiate()
	app.save_path = _save_path
	root.add_child(app)
	await process_frame

	var flow := app.get_node("SessionFlow")
	var console: DebugConsole = flow.get_debug_console()
	_check(console != null, "SessionFlow mounts DebugConsole")
	_check(not console.is_open(), "DebugConsole starts closed")

	# Toggle via | key event
	var bar_key := InputEventKey.new()
	bar_key.pressed = true
	bar_key.unicode = ord("|")
	bar_key.keycode = KEY_BAR
	root.push_input(bar_key)
	await process_frame
	_check(console.is_open(), "pressing | opens DebugConsole")

	# Jump straight into live world from title
	var r_play := console.execute("play")
	_check(bool(r_play["ok"]), "play command succeeds from title")
	await process_frame
	_check(flow._view == flow.View.WORLD, "play enters View.WORLD")
	_check(not flow._player.input_enabled, "player input stays disabled while console is open")

	# Money commands (lukas and palos)
	var r_set := console.execute("set_money 4999")
	_check(bool(r_set["ok"]) and flow.economy.get_balance() == 4999, "set_money sets exact balance")
	var r_add := console.execute("money 5p")
	_check(bool(r_add["ok"]) and flow.economy.get_balance() == 9999, "money 5p adds 5000 lukas")
	var r_sub := console.execute("lukas -999")
	_check(bool(r_sub["ok"]) and flow.economy.get_balance() == 9000, "alias lukas subtracts negative delta")

	# Stage command
	var r_stage := console.execute("stage startup")
	_check(bool(r_stage["ok"]) and flow.progression.get_stage() == CompanyProgression.STAGE_STARTUP, "stage startup promotes directly")
	_check(flow._company_doors[&"startup"].open, "stage startup opens Startup door")
	_check(not flow._company_doors[&"enterprise"].open, "stage startup keeps Enterprise door closed")

	# Give + items commands
	var r_items := console.execute("items computer")
	_check(bool(r_items["ok"]) and String(r_items["output"]).contains("computer_basic_laptop"), "items filter lists laptops")
	var r_give := console.execute("give computer_basic_laptop 2")
	_check(bool(r_give["ok"]) and flow._inventory.count_owned(&"computer_basic_laptop") == 2, "give grants items by id without charging")
	_check(flow.economy.get_balance() == 9000, "give does not change balance")

	# Station + hire + tool + distract
	var r_station := console.execute("station startup")
	_check(bool(r_station["ok"]) and flow.company.get_stations().size() == 2, "station places a Startup station")
	var r_hire := console.execute("hire")
	_check(bool(r_hire["ok"]) and flow.company.get_employees().size() == 1, "hire hires a candidate into free station")
	var r_tool := console.execute("tool all 3")
	_check(bool(r_tool["ok"]) and flow.company.get_tool_tier(&"computer") == 3, "tool updates station tiers")
	var r_dist := console.execute("distract on")
	_check(bool(r_dist["ok"]), "distract on succeeds")

	# Contracts: accept, assign, complete, deliver
	var r_acc := console.execute("accept first")
	_check(bool(r_acc["ok"]), "accept first accepts intro offer")
	var active_ids: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	_check(active_ids.size() == 1, "one active contract after accept")
	var r_assign := console.execute("assign all %s" % active_ids[0])
	_check(bool(r_assign["ok"]), "assign all binds employee to active contract")
	var r_comp := console.execute("complete all")
	_check(bool(r_comp["ok"]) and flow.contracts.get_status(active_ids[0]) == ContractsState.STATUS_READY, "complete marks contract ready")
	var balance_before_deliver: int = flow.economy.get_balance()
	var r_del := console.execute("deliver all")
	_check(bool(r_del["ok"]) and flow.economy.get_balance() > balance_before_deliver, "deliver pays out contract")

	# Time commands
	var day_before: int = flow.session.clock.get_day()
	var r_day := console.execute("day 2")
	_check(bool(r_day["ok"]) and flow.session.clock.get_day() == day_before + 2, "day 2 advances two days")
	var r_hour := console.execute("hour 3")
	_check(bool(r_hour["ok"]) and flow.session.clock.get_hour() == GameClock.WAKE_HOUR + 3, "hour 3 advances 3 hours")

	# Vitals + teleport + room + status + help
	var r_vit := console.execute("vitals stress 50")
	_check(bool(r_vit["ok"]) and is_equal_approx(app.get_player_vitals().get_bar_value(&"stress"), 0.5), "vitals sets stress to 50%")
	var r_full := console.execute("vitals full")
	_check(bool(r_full["ok"]) and is_equal_approx(app.get_player_vitals().get_bar_value(&"stress"), 0.0), "vitals full resets stress to 0%")
	var r_psy_on := console.execute("psychosis on")
	_check(bool(r_psy_on["ok"]) and flow._wellbeing.is_psychotic(), "psychosis on makes the player psychotic")
	_check(flow._hallucinations.is_active() and flow.hud.is_psychosis_active(), "psychosis on shows the hallucinations and stops the eyelids at once")
	var r_psy_off := console.execute("psychosis off")
	_check(bool(r_psy_off["ok"]) and not flow._wellbeing.is_psychotic(), "psychosis off clears it")
	_check(not flow._hallucinations.is_active() and not flow.hud.is_psychosis_active(), "psychosis off hides the hallucinations at once")
	_check(not bool(console.execute("psychosis maybe")["ok"]), "psychosis rejects other arguments")
	console.execute("vitals full")
	var r_tp := console.execute("tp startup")
	_check(bool(r_tp["ok"]) and flow._player.global_position.z < 0.0, "tp startup moves player in front of Startup")
	var r_room := console.execute("room startup_floor_1")
	_check(bool(r_room["ok"]) and flow.company.get_player_room() == &"startup_floor_1", "room sets player room")
	var r_status := console.execute("status")
	_check(bool(r_status["ok"]) and String(r_status["output"]).contains("startup"), "status prints current stage")
	var r_help := console.execute("help")
	_check(bool(r_help["ok"]) and String(r_help["output"]).contains("money"), "help lists commands")

	# Close with Escape restores player input
	var esc_key := InputEventKey.new()
	esc_key.pressed = true
	esc_key.keycode = KEY_ESCAPE
	root.push_input(esc_key)
	await process_frame
	_check(not console.is_open(), "Esc closes DebugConsole")
	_check(flow._player.input_enabled, "closing DebugConsole restores player input in WORLD")

	var r_meeting := console.execute("meeting")
	_check(bool(r_meeting["ok"]), "meeting schedules tomorrow's agenda: %s" % r_meeting["output"])
	_check(flow._view == flow.View.WORLD, "meeting leaves the player in the world")
	_check(not is_instance_valid(flow._sawing), "meeting does not open the sawing minigame")
	_check(flow.session.clock.get_hour() == 22, "meeting parks the clock at 22:00 so the player can sleep")
	_check(flow.daily_meetings.get_pending_meetings().size() == 1, "meeting lists tomorrow's reunion")
	_check(flow._phone.get_daily_meetings().size() == 1, "meeting shows the reunion on the phone")
	_check(int(flow.daily_meetings.get_pending_meetings()[0].get_day()) == flow.session.clock.get_day() + 1, "the reunion is for the next morning")
	_check(flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size() == 1, "meeting leaves one active project")
	_check(flow.progression.get_stage() == CompanyProgression.STAGE_STARTUP, "meeting keeps Startup so 09:00 can publish")

	var r_visit := console.execute("visit")
	_check(bool(r_visit["ok"]), "visit schedules a physical client: %s" % r_visit["output"])
	_check(String(r_visit["output"]).contains("oficina de Startup"), "startup visit is at the office")
	_check(flow._world.get_node_or_null("ClientVisitor") == null, "the client waits until the visit morning")
	_check(bool(console.execute("day")["ok"]), "sleep reaches the visit morning")
	var visitor := flow._world.get_node_or_null("ClientVisitor") as Node3D
	var office := flow._world.get_node_or_null("StartupOffice") as Node3D
	while visitor == null and flow.session.clock.get_hour_float() < 8.99:
		var step := minf(0.2, (8.99 - flow.session.clock.get_hour_float()) * GameClock.REAL_SECONDS_PER_GAME_HOUR)
		if step <= 0.0:
			break
		flow.session.clock.advance(step)
		flow._advance_client_visit()
		visitor = flow._world.get_node_or_null("ClientVisitor") as Node3D
	_check(visitor != null and office != null, "the client sets out in time to arrive at 09:00")
	if visitor != null and office != null:
		_check(not bool(visitor.call(&"has_reached")), "the client is still walking when they appear")
		_check(is_equal_approx(float(visitor.call(&"get_speed")), 1.25), "the client walks at normal speed")
		var left := float(visitor.call(&"remaining_distance"))
		var due := (9.0 - float(flow.session.clock.get_hour_float())) * GameClock.REAL_SECONDS_PER_GAME_HOUR * 1.25
		_check(absf(left - due) < 1.5, "the sidewalk left is exactly the walk until 09:00 (left %.2f m, due %.2f m at %.3f, scale %.2f)" % [left, due, flow.session.clock.get_hour_float(), flow.session.clock.time_scale])
		var started := visitor.global_position
		visitor.call(&"advance", 0.2)
		_check(visitor.global_position.distance_to(started) < 0.4, "a step does not teleport the client")
		var reached := bool(visitor.call(&"has_reached"))
		var steps := int(ceili(left / 1.25 / 0.2)) + 40
		for _step: int in steps:
			if reached:
				break
			var before := visitor.global_position
			visitor.call(&"advance", 0.2)
			reached = bool(visitor.call(&"has_reached"))
			if not reached:
				_check(visitor.global_position.distance_to(before) < 0.4, "the client keeps walking instead of jumping")
		_check(reached, "the client reaches the door by walking")
		_check(visitor.global_position.distance_to(office.global_position) < started.distance_to(office.global_position), "the walk ends closer to Startup")
		_check(String(flow._visit_setup()["line"]).contains("dejar aquí"), "without a table and chairs the client complains")
		var exit_path: PackedVector3Array = flow._client_visits.exit_goals(flow._world, visitor.global_position)
		_check(flow._client_visits.begin_exit(exit_path), "the client leaves on foot when the visit ends")
		var walked := 0.0
		for _exit_step: int in 250:
			if not is_instance_valid(visitor) or not bool(visitor.call(&"is_leaving")):
				break
			var before := visitor.global_position
			visitor.call(&"advance", 0.2)
			if is_instance_valid(visitor):
				walked += visitor.global_position.distance_to(before)
		await process_frame
		_check(not is_instance_valid(visitor) and walked > 2.0, "the client walks away and then disappears (walked %.2f)" % walked)

	var r_furnish := console.execute("furnish all")
	_check(not bool(r_furnish["ok"]) and String(r_furnish["output"]).contains("no puede colocar"), "the street world cannot mount the meeting set: %s" % r_furnish["output"])
	_check(not bool(console.execute("furnish luna")["ok"]), "furnish rejects an unknown building")
	_check(not bool(console.execute("furnish casa")["ok"]), "furnish does not place the meeting set in the house")

	if not console.is_open():
		console.open()
	var r_tale := console.execute("aserrador")
	_check(bool(r_tale["ok"]), "aserrador plays the tale: %s" % r_tale["output"])
	_check(flow._view == flow.View.CINEMATIC, "aserrador switches to the cinematic view")
	_check(is_instance_valid(flow._cinematic) and flow._cinematic.is_playing(), "the tale cinematic is playing")
	_check(flow._cinematic_scene == RunMilestones.SCENE_ASERRADOR, "the tale is the aserrador scene")
	_check(not console.is_open(), "aserrador closes the console so the tale is on screen")

	app.queue_free()
	await process_frame


func _lukas(token: String) -> int:
	var res := DebugCommandRegistry.parse_lukas(token)
	return int(res["value"]) if bool(res["ok"]) else -999999


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % label)
