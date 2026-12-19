extends SceneTree
## Headless tests for the ending sequence (#139): Admiria news -> D2 montage -> credits.
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_ending_sequence.gd

const SCENE_PATH := "res://game/presentation/cinematics/ending_sequence.tscn"
const PLAYGROUND_PATH := "res://game/presentation/cinematics/cinematics_playground.tscn"
const StubScript := preload("res://game/presentation/cinematics/scripts/ending_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const CinematicTestSupport := preload("res://game/presentation/cinematics/tests/cinematic_test_support.gd")
const SETS_IN_ORDER: Array[StringName] = [&"news_studio", &"news_studio", &"news_studio", &"office_error",
	&"office_no_code", &"building_silent", &"d2_storefront", &"d2_register", &"credits_night"]
## R3's models every set must instance when they are injected.
const MODELS_PER_SET := {
	&"news_studio": ["anchor"],
	&"office_error": ["employee_m1", "employee_m2", "employee_f1", "employee_f2", "protagonist", "computer_desk", "office_chair", "monitor"],
	&"office_no_code": ["protagonist", "computer_desk", "office_chair", "monitor", "employee_f1"],
	&"building_silent": ["three_story_luxury_building"],
	&"d2_storefront": ["d2", "protagonist"],
	&"d2_register": ["d2", "cash_register", "stocked_shelf_d2", "double_sided_gondola_shelf_d2", "chest_cooler_d2", "customer_f", "protagonist", "speedmin", "potato_chips"],
	&"credits_night": ["d2", "protagonist"],
}
## People expected in each ending set (hidden and reported in get_absent_ids() without mannequins).
const PEOPLE_PER_SET := {
	&"news_studio": ["anchor"],
	&"office_error": ["employee_m1", "employee_m2", "employee_f1", "employee_f2", "protagonist"],
	&"office_no_code": ["protagonist", "employee_f1"],
	&"building_silent": [],
	&"d2_storefront": ["protagonist"],
	&"d2_register": ["customer_f", "protagonist"],
	&"credits_night": ["protagonist"],
}

## Real people and companies that must never appear on screen (NAR-020).
const REAL_NAMES: PackedStringArray = [
	"nvidia", "jensen", "huang", "openai", "altman", "chatgpt", "google", "alphabet", "gemini",
	"microsoft", "copilot", "meta", "zuckerberg", "amazon", "bezos", "apple", "anthropic",
	"claude", "musk", "tesla", "xai", "cursor", "github", "intel", "amd",
]

var _failures: int = 0


func _initialize() -> void:
	await process_frame  # root enters the tree after _initialize starts; _ready needs it
	_test_idle_and_invalid()
	await _test_full_sequence_from_dictionary()
	await _test_object_script_and_skip()
	await _test_input_is_consumed()
	await _test_advance_rules()
	await _test_hold_skips_the_rest_of_the_ending()
	await _test_click_escape_and_hint()
	await _test_focus_loss_pauses()
	await _test_focus_return_guards()
	_test_reading_floor()
	_test_durations_fit_script()
	await _test_no_real_names()
	_test_public_api_unchanged()
	await _test_each_moment_has_its_3d_set()
	await _test_camera_moves_unless_reduce_motion()
	for host_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		await _test_layout(host_size)
	await _test_playground_returns_to_title()
	_test_view_never_loads_models()
	await _test_injection_ignores_bad_entries()
	await _test_fallback_without_models()
	await _test_every_set_instances_its_models()
	await _test_injection_rebuilds_built_sets()
	await _test_admiria_logo()
	await _test_brand_logos()
	await _test_feet_on_the_ground()
	await _test_everyone_wears_shoes()
	await _test_interface_palette()
	if _failures == 0:
		print("test_ending_sequence: all checks passed")
	quit(0 if _failures == 0 else 1)


func _new_sequence(parent: Node = root, with_mannequins: bool = true) -> Control:
	var seq: Control = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(seq)
	if with_mannequins:
		CinematicTestSupport.inject_mannequins(seq)
	return seq


func _make_fast(seq: Control) -> void:
	seq.fit_to_script_duration = false
	seq.news_line_seconds = 0.04
	seq.montage_line_seconds = 0.04
	seq.credits_seconds = 0.04
	seq.fade_seconds = 0.01
	seq.final_fade_seconds = 0.02
	seq.min_seconds_before_advance = 0.0


func _stub_dict() -> Dictionary:
	return StubScript.new().to_dictionary()


func _test_idle_and_invalid() -> void:
	var seq := _new_sequence()
	_check(not seq.is_playing(), "a new sequence is idle")
	_check(not seq.visible, "an idle sequence is hidden")
	_check(seq.get_current_screen() == &"", "no screen while idle")
	_check(not seq.play_ending({}), "an empty script is rejected")
	_check(not seq.play_ending(null), "a null script is rejected")
	_check(not seq.play_ending({"news_headline": "   "}), "a blank headline is rejected")
	_check(not seq.is_playing() and not seq.visible, "a rejected script leaves the view idle and hidden")
	seq.free()


func _test_full_sequence_from_dictionary() -> void:
	var seq := _new_sequence()
	_make_fast(seq)
	var script := _stub_dict()
	var started: Array[int] = [0]
	var finished: Array[int] = [0]
	var beats: Array[Dictionary] = []
	seq.ending_started.connect(func() -> void: started[0] += 1)
	seq.ending_finished.connect(func() -> void: finished[0] += 1)
	seq.beat_changed.connect(func(screen_id: StringName, index: int) -> void:
		beats.append({
			"screen": screen_id, "index": index, "subtitle": seq.get_subtitle_text(),
			"still": seq.get_current_still(), "location": seq.get_node("%LocationLabel").text,
			"location_visible": seq.get_node("%LocationChip").is_visible_in_tree(),
		}))

	_check(seq.play_ending(script), "play_ending accepts the script as a Dictionary")
	_check(seq.is_playing() and seq.visible, "the sequence is visible and playing")
	_check(started[0] == 1, "ending_started is emitted once")
	_check(not seq.play_ending(script), "a second play_ending while playing is refused")
	_check(started[0] == 1, "a refused play does not emit ending_started again")

	# Quality: the news names the firing, its fictional cause and the collapse.
	var headline: String = seq.get_node("%Headline").text
	_check(headline == script["news_headline"], "the headline is the script headline")
	_check(headline.contains("Admiria") and headline.contains("destituye") and headline.contains("infidelidad") \
		and headline.contains("se desploma"), "the headline names the firing, the infidelity and the collapse")
	_check(seq.get_current_screen() == &"news", "the sequence starts on the news screen")

	await _wait_until(func() -> bool: return finished[0] > 0, 20.0)
	_check(finished[0] == 1, "ending_finished is emitted once at the end")
	_check(not seq.is_playing(), "the sequence is not playing after the end")

	var news_lines: PackedStringArray = script["news_lines"]
	var montage_lines: PackedStringArray = script["montage_lines"]
	_check(beats.size() == news_lines.size() + montage_lines.size() + 1, "one beat per news line, per montage line, plus credits")
	var order: Array[StringName] = []
	for b: Dictionary in beats:
		order.append(b["screen"])
	_check(order.slice(0, 3) == [&"news", &"news", &"news"], "news comes first")
	_check(order.slice(3, 8).all(func(s: StringName) -> bool: return s == &"montage"), "the montage follows the news")
	_check(order.back() == &"credits", "the credits close the sequence")
	# Quality: every screen has subtitles.
	_check(beats.all(func(b: Dictionary) -> bool: return not String(b["subtitle"]).strip_edges().is_empty()), "every beat shows a subtitle")
	for i in news_lines.size():
		_check(beats[i]["subtitle"] == news_lines[i], "news beat %d subtitles the news line" % i)
	for i in montage_lines.size():
		_check(beats[3 + i]["subtitle"] == montage_lines[i], "montage beat %d subtitles the montage line" % i)
	_check(beats.back()["subtitle"] == script["disclaimer"], "the credits subtitle is the fiction disclaimer")
	# Quality: the montage goes from the stalled office to the protagonist at D2.
	_check(String(beats[3]["still"]).begins_with("office"), "the montage opens in the stalled office")
	var last_montage: Dictionary = beats[3 + montage_lines.size() - 1]
	_check(last_montage["still"] == &"d2_register", "the epilogue ends with the protagonist behind the D2 register")
	_check(last_montage["location_visible"] and last_montage["location"] == script["epilogue_location"], "the D2 chip shows epilogue_location")
	_check(not beats[3]["location_visible"], "the location chip is hidden in the office")
	# Credits list the five members with handle and role.
	var list: Node = seq.get_node("%CreditsList")
	_check(list.get_child_count() == 5, "the credits list the five members")
	var credits_text := _all_text(list)
	for entry: Dictionary in script["credits_entries"]:
		_check(credits_text.contains(entry["handle"]) and credits_text.contains(entry["role"]) \
			and credits_text.contains(entry["area"]), "credits show %s with role and area" % entry["handle"])
	seq.free()


func _test_object_script_and_skip() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.final_fade_seconds = 0.0
	var finished: Array[int] = [0]
	seq.ending_finished.connect(func() -> void: finished[0] += 1)
	var stub := StubScript.new()
	_check(seq.play_ending(stub), "play_ending accepts an object with the EndingScriptData fields")
	_check(seq.get_node("%Headline").text == stub.news_headline, "object fields are read without the class")
	var count: int = seq.get_beat_count()
	_check(count == 9, "the stub script has 9 beats (3 news, 5 montage, credits)")
	for i in count - 1:
		seq.skip_beat()
	_check(seq.get_current_screen() == &"credits", "skip_beat reaches the credits")
	seq.skip_beat()
	_check(finished[0] == 1 and not seq.is_playing(), "skipping the last beat finishes the sequence")
	_check(seq.play_ending(stub), "the sequence can be played again after it finished")
	_check(seq.get_beat_index() == 0 and seq.get_current_screen() == &"news", "a replay starts from the news")
	seq.free()


func _probe() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar keys: int = 0\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventKey and e.pressed:\n\t\tkeys += 1\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	return node


func _key(physical: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.keycode = physical
	ev.pressed = pressed
	return ev


func _test_input_is_consumed() -> void:
	var world := _probe()
	root.add_child(world)
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_W))
	root.push_input(_key(KEY_ESCAPE))
	_check(world.keys == 0, "movement and pause keys do not reach the world while the ending plays")
	var before: int = seq.get_beat_index()
	root.push_input(_key(KEY_ENTER))
	_check(seq.get_beat_index() == before + 1, "Enter advances one beat")
	root.push_input(_key(KEY_SPACE))
	_check(seq.get_beat_index() == before + 2, "Space advances one beat")
	_check(world.keys == 0, "the advance keys are consumed too")
	var echo := _key(KEY_ENTER)
	echo.echo = true
	root.push_input(echo)
	_check(seq.get_beat_index() == before + 2, "a held key (echo) does not advance")
	seq.final_fade_seconds = 0.0
	while seq.is_playing():
		seq.skip_beat()
	root.push_input(_key(KEY_W))
	_check(world.keys == 1, "after the ending, input reaches the world again")
	seq.free()
	world.free()


func _test_advance_rules() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 30.0
	seq.play_ending(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_ENTER))
	_check(seq.get_beat_index() == 0, "Enter right after a beat starts does not skip it (min_seconds_before_advance)")
	seq.min_seconds_before_advance = 0.0
	seq.allow_advance = false
	root.push_input(_key(KEY_ENTER))
	_check(seq.get_beat_index() == 0, "with allow_advance off Enter does nothing")
	_check(not seq.get_node("%AdvanceHint").visible, "the advance hint hides when advancing is off")
	seq.allow_advance = true
	_check(seq.get_node("%AdvanceHint").visible, "the advance hint shows when advancing is on")
	seq.free()


func _test_hold_skips_the_rest_of_the_ending() -> void:
	var seq := _new_sequence()
	_check(is_equal_approx(seq.hold_skip_seconds, 1.0), "holding the key for about 1 second skips the ending")
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.hold_skip_seconds = 1.0
	var finished := [0]
	seq.ending_finished.connect(func() -> void: finished[0] += 1)
	seq.play_ending(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_SPACE))
	_check(seq.get_beat_index() == 1, "a tap still advances one beat of the ending")
	await create_timer(0.4).timeout
	var filled: float = seq.get_hold_fill_ratio()
	_check(filled > 0.25 and filled < 0.7, "the ending hint fills while the key is held (%.2f)" % filled)
	var hint_box: Control = seq.get_node("%AdvanceHint")
	var fill: Control = seq.get_node("%HoldFill")
	_check(absf(fill.size.x - hint_box.size.x) <= 2.0 and absf(fill.size.y - hint_box.size.y) <= 2.0,
		"the hold fill covers the whole ending hint (%.1f x %.1f of %.1f x %.1f)" % [
			fill.size.x, fill.size.y, hint_box.size.x, hint_box.size.y])
	_check(fill.global_position.distance_to(hint_box.global_position) <= 2.0, "the hold fill starts at the hint's edge")
	root.push_input(_key(KEY_SPACE, false))
	await process_frame
	_check(is_zero_approx(seq.get_hold_fill_ratio()), "releasing clears the ending hint fill")
	_check(seq.is_playing() and seq.get_beat_index() == 1, "releasing before the hold keeps that beat")
	seq.hold_skip_seconds = 0.05
	root.push_input(_key(KEY_ENTER))
	await create_timer(0.12).timeout
	_check(seq.is_playing() and seq.get_current_screen() == &"credits", "holding Enter jumps to the credits")
	_check(finished[0] == 0, "holding Enter does not end the game from the news or the montage")
	root.push_input(_key(KEY_ENTER, false))
	root.push_input(_key(KEY_ENTER))
	await create_timer(0.12).timeout
	_check(not seq.is_playing(), "holding Enter on the credits ends the ending")
	_check(finished[0] == 1, "the ending finishes once")
	root.push_input(_key(KEY_ENTER, false))
	seq.free()


## T-331 (A13-010): a left click and Esc advance like Enter and Space, and the hint names
## the keys the actions really have.
func _test_click_escape_and_hint() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	_check(seq.get_beat_index() == 1, "a left click advances one beat")
	var released := click.duplicate() as InputEventMouseButton
	released.pressed = false
	root.push_input(released)
	root.push_input(_key(KEY_ESCAPE))
	_check(seq.get_beat_index() == 2, "Esc advances one beat")
	root.push_input(_key(KEY_ESCAPE, false))
	var label: Label = seq.get_node("%AdvanceHint/LabelMargin/Label")
	for word: String in ["Clic", "Enter", "Espacio", "Esc"]:
		_check(label.text.contains(word), "the hint names %s (%s)" % [word, label.text])
	_check((seq.get_node("%LabelDark") as Label).text == label.text, "the covered copy of the hint says the same")
	seq.free()


## T-331 (A13-009): the ending waits while the window has no focus.
func _test_focus_loss_pauses() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.play_ending(_stub_dict())
	await process_frame
	await process_frame
	seq.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var frozen: float = seq._beat_elapsed
	_check(not seq.can_process(), "losing the focus pauses the ending")
	for _i in 4:
		await process_frame
	_check(is_equal_approx(seq._beat_elapsed, frozen), "the beat timer does not run without focus")
	seq.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(seq.can_process(), "getting the focus back resumes the ending")
	await process_frame
	await process_frame
	_check(seq._beat_elapsed > frozen, "the beat timer runs again")
	seq.free()


## Review fix (T-331): a key held when the focus left is released with it, and the click that
## brings the window back is not an advance.
func _test_focus_return_guards() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.hold_skip_seconds = 0.2
	seq.play_ending(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_ENTER))
	var beat: int = seq.get_beat_index()
	_check(seq._hold.is_down(), "the advance key starts a hold")
	seq.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not seq._hold.is_down(), "losing the focus releases the hold")
	root.push_input(_key(KEY_ENTER, false))
	seq.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for _i in 30:
		await process_frame
	_check(seq.is_playing() and seq.get_beat_index() == beat, "the hold does not complete after the refocus with no key held")
	_check(is_zero_approx(seq.get_hold_fill_ratio()), "the hold fill stays empty after the refocus")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	_check(seq.get_beat_index() == beat, "the click that refocuses the window does not advance")
	var released := click.duplicate() as InputEventMouseButton
	released.pressed = false
	root.push_input(released)
	await create_timer(0.4).timeout
	root.push_input(click)
	_check(seq.get_beat_index() == beat + 1, "a click after the guard advances again")
	root.push_input(released)
	seq.free()


## T-331 (A13-011): fitting the ending to a short estimate never leaves a subtitle below
## max(3 s, characters / 14).
func _test_reading_floor() -> void:
	var seq := _new_sequence()
	var script := _stub_dict()
	script["estimated_duration_seconds"] = 20
	var long_line := "Una línea larga de noticia que tarda en leerse porque dice muchas cosas seguidas sin respirar nunca más."
	script["news_lines"] = [long_line, "Corta."]
	seq.play_ending(script)
	for i in seq.get_beat_count():
		var text := String(seq._beats[i]["text"])
		var seconds: float = seq._beats[i]["seconds"]
		_check(seconds >= maxf(3.0, text.length() / 14.0) - 0.001, "ending beat %d lasts long enough (%.1f s for %d characters)" % [i, seconds, text.length()])
	_check(float(seq._beats[0]["seconds"]) >= long_line.length() / 14.0 - 0.001, "the long news line gets its reading time")
	seq.free()


func _test_durations_fit_script() -> void:
	var seq := _new_sequence()
	var script := _stub_dict()
	seq.play_ending(script)
	var total: float = seq.get_total_duration()
	# T-331: the reading floor (max(3 s, characters / 14) per beat) may stretch a long line, never shorten the whole.
	_check(total >= float(script["estimated_duration_seconds"]) - 0.5 and total < float(script["estimated_duration_seconds"]) * 1.35,
		"the total duration matches estimated_duration_seconds, plus the reading floor of its long lines (%.1f s)" % total)
	seq.free()
	seq = _new_sequence()
	seq.fit_to_script_duration = false
	seq.play_ending(script)
	var natural: float = seq.get_total_duration()
	_check(absf(natural - float(script["estimated_duration_seconds"])) < 3.0,
		"the default per-screen durations already add up to about the estimate (%.1f s)" % natural)
	seq.free()


func _test_no_real_names() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	var seen := ""
	for i in seq.get_beat_count():
		await process_frame
		seen += " " + _all_text(seq) + " " + " ".join(seq.get_node("%StageWorld").get_painted_texts())
		seq.skip_beat()
	var words := seen.to_lower()
	var found: PackedStringArray = []
	for name in REAL_NAMES:
		var re := RegEx.create_from_string("\\b" + name + "\\b")
		if re.search(words) != null:
			found.append(name)
	_check(found.is_empty(), "no real person or company appears on screen (found: %s)" % ", ".join(found))
	_check(words.contains("admiria"), "the fictional Admiria is named")
	_check(words.contains("destituido") and words.contains("speedmin") and words.contains("cerrado"), "the words painted in the 3D sets were captured (news, building and D2)")
	seq.free()


func _test_public_api_unchanged() -> void:
	var seq := _new_sequence()
	for method in ["play_ending", "is_playing", "skip_beat", "get_current_screen", "get_beat_index",
			"get_beat_count", "get_subtitle_text", "get_current_still", "get_total_duration", "set_reduce_motion"]:
		_check(seq.has_method(method), "public method %s() is still there" % method)
	for signal_name in ["ending_started", "ending_finished", "beat_changed"]:
		_check(seq.has_signal(signal_name), "public signal %s is still there" % signal_name)
	_check(not ResourceLoader.exists("res://game/presentation/cinematics/scripts/ending_still.gd"),
		"the flat 2D stills (ending_still.gd) are gone")
	seq.free()


func _test_each_moment_has_its_3d_set() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	var stage: Node3D = seq.get_node("%StageWorld")
	var viewport := stage.get_viewport()
	_check(viewport is SubViewport and (viewport as SubViewport).own_world_3d,
		"the sets live in their own 3D world inside a SubViewport")
	seq.play_ending(_stub_dict())
	var expected: Array[StringName] = [&"news_studio", &"news_studio", &"news_studio", &"office_error",
		&"office_no_code", &"building_silent", &"d2_storefront", &"d2_register", &"credits_night"]
	var montage_sets: Array[StringName] = [&"office_error", &"office_no_code", &"d2_storefront", &"d2_register"]
	var looks: Dictionary = {}
	for i in expected.size():
		await process_frame
		var id: StringName = stage.get_set_id()
		_check(id == expected[i], "beat %d shows the 3D set %s (got %s)" % [i, expected[i], id])
		var on_montage: bool = seq.get_current_screen() == &"montage"
		_check(seq.get_current_still() == (id if on_montage else &""), "beat %d: get_current_still() names the set on the montage" % i)
		var active: Node3D = stage.get_active_set()
		_check(active != null and active.visible and _count_meshes(active) >= 60,
			"set %s is a full low-poly scene built from primitives (%d meshes)" % [id, _count_meshes(active) if active else 0])
		var visible_sets := 0
		for child in stage.get_children():
			if child is Node3D and child.has_meta(&"set_id") and (child as Node3D).visible:
				visible_sets += 1
		_check(visible_sets == 1, "only the active set is visible (%d)" % visible_sets)
		var camera := viewport.get_camera_3d()
		_check(camera != null and camera.current, "set %s is filmed by a current Camera3D" % id)
		var look: Dictionary = stage.get_protagonist_look()
		if id in montage_sets:
			_check(not look.is_empty(), "the protagonist appears in %s" % id)
			looks[id] = look
		if id == &"news_studio":
			_check(stage.get_actor_count() >= 1, "the newscast has a low-poly anchor")
			_check(stage.get_painted_texts().has("BURBUJA DE LA IA") and stage.get_painted_texts().has("DESTITUIDO"),
				"the news screen shows the AI bubble chart and the DESTITUIDO stamp")
		if id == &"office_error":
			_check(stage.get_actor_count() >= 5, "the stalled office has several employees")
		if id == &"d2_register":
			_check(stage.get_painted_texts().has("TOTAL"), "the register shows TOTAL")
		if id == &"building_silent":
			_check(stage.get_painted_texts().has("CERRADO"), "the building gets the CERRADO sign")
		seq.skip_beat()
	# Quality: the protagonist is recognizable in every shot (same colors), with the green apron at D2.
	var first: Dictionary = looks.get(&"office_error", {})
	for id: StringName in looks:
		var look: Dictionary = looks[id]
		_check(look.get("skin") == first.get("skin") and look.get("hair") == first.get("hair")
			and look.get("hoodie") == first.get("hoodie") and look.get("glasses") == first.get("glasses"),
			"the protagonist keeps the same colors in %s" % id)
		_check(bool(look.get("apron", false)) == String(id).begins_with("d2"), "the green apron appears only at D2 (%s)" % id)
	seq.free()


func _test_camera_moves_unless_reduce_motion() -> void:
	for reduce: bool in [false, true]:
		var seq := _new_sequence()
		seq.fit_to_script_duration = false
		seq.min_seconds_before_advance = 0.0
		seq.set_reduce_motion(reduce)
		seq.play_ending(_stub_dict())
		var stage: Node3D = seq.get_node("%StageWorld")
		var tag := "reduce_motion" if reduce else "normal motion"
		for skips in [0, 3, 2, 3]:
			for k in skips:
				seq.skip_beat()
			await process_frame
			var camera := stage.get_viewport().get_camera_3d()
			var before := camera.global_transform
			var pulse_before: float = stage.get_pulse_value()
			await create_timer(0.35).timeout
			var after := camera.global_transform
			var moved := not before.is_equal_approx(after)
			var id: StringName = stage.get_set_id()
			if reduce:
				_check(not moved, "%s: the camera stays still in %s" % [tag, id])
				_check(is_equal_approx(stage.get_pulse_value(), 1.0) and is_equal_approx(pulse_before, 1.0),
					"%s: no flicker in %s" % [tag, id])
				_check(not stage.is_emitting_particles(), "%s: no particles in %s" % [tag, id])
			else:
				_check(moved, "%s: the camera moves in %s" % [tag, id])
		seq.free()


func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		count += _count_meshes(child)
	return count


func _test_layout(host_size: Vector2) -> void:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	var seq := _new_sequence(host)
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	var tag := "%dx%d" % [host_size.x, host_size.y]
	var host_rect := Rect2(Vector2.ZERO, host_size)
	await process_frame
	await process_frame
	_check(seq.get_global_rect().size == host_size, "%s: the sequence fills its container" % tag)
	var subtitle: Control = seq.get_node("%SubtitlePanel")
	var lower: Control = seq.get_node("%LowerThird")
	_check(host_rect.encloses(subtitle.get_global_rect()), "%s: news subtitle inside the screen" % tag)
	_check(host_rect.encloses(lower.get_global_rect()), "%s: headline block inside the screen" % tag)
	_check(lower.get_global_rect().end.y <= subtitle.get_global_rect().position.y, "%s: headline above the subtitle" % tag)
	_check(seq.get_node("%Headline").get_line_count() <= 2, "%s: headline fits in two lines" % tag)
	for i in 3:
		seq.skip_beat()
	await process_frame
	await process_frame
	_check(seq.get_node("%Stage").get_global_rect().size == host_size, "%s: the 3D stage fills the screen" % tag)
	_check(host_rect.encloses(subtitle.get_global_rect()), "%s: montage subtitle inside the screen" % tag)
	while seq.get_current_screen() != &"credits":
		seq.skip_beat()
	await process_frame
	await process_frame
	var box: Control = seq.get_node("%CreditsBox")
	_check(host_rect.encloses(box.get_global_rect()), "%s: credits inside the screen" % tag)
	_check(box.get_global_rect().end.y <= subtitle.get_global_rect().position.y, "%s: credits above the disclaimer" % tag)
	_check(host_rect.encloses(subtitle.get_global_rect()), "%s: disclaimer inside the screen" % tag)
	var prev_bottom := -1.0
	for entry: Control in seq.get_node("%CreditsList").get_children():
		var r := entry.get_global_rect()
		_check(r.position.y >= prev_bottom, "%s: credit entries do not overlap" % tag)
		prev_bottom = r.end.y
	_check(_min_font_size(seq) >= 24, "%s: no text under 24 px" % tag)
	host.free()


func _test_playground_returns_to_title() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var seq: Control = playground.get_node("%EndingSequence")
	_make_fast(seq)
	var title: Control = playground.get_node("%TitleMock")
	_check(title.visible and not seq.visible, "the playground starts on the mock title menu")
	playground.get_node("%PlayButton").pressed.emit()
	_check(seq.is_playing() and not title.visible, "the play button runs the full sequence")
	root.push_input(_key(KEY_W))
	await _wait_until(func() -> bool: return not seq.is_playing(), 20.0)
	await process_frame
	# Quality: at the end of the credits the game returns to the title menu.
	_check(title.visible and not seq.visible, "after the credits the playground is back on the title menu")
	_check(playground.get_world_keys() == 0, "the mock world received no key during the ending")
	playground.free()


func _test_view_never_loads_models() -> void:
	for path in ["res://game/presentation/cinematics/ending_sequence.tscn",
			"res://game/presentation/cinematics/scripts/ending_sequence.gd",
			"res://game/presentation/cinematics/scripts/ending_stage.gd"]:
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("res://game/presentation/_models") and not text.contains("res://game/" + "world/") and not text.contains("model_library_stub.gd\")"),
			"%s does not load models by itself (they are injected)" % path.get_file())
	var seq := _new_sequence()
	var ids: PackedStringArray = seq.get_model_ids()
	for id in ["protagonist", "anchor", "employee_m1", "employee_m2", "employee_f1", "employee_f2", "customer_f", "d2",
			"three_story_luxury_building", "cash_register", "stocked_shelf_d2", "double_sided_gondola_shelf_d2",
			"chest_cooler_d2", "computer_desk", "office_chair", "monitor", "laptop"]:
		_check(ids.has(id), "get_model_ids() lists %s" % id)
	seq.free()


func _test_injection_ignores_bad_entries() -> void:
	var seq := _new_sequence()
	var lib := ModelLibraryStub.load_all(PackedStringArray(["anchor"]))
	lib["not_a_model"] = lib["anchor"]
	lib[&"protagonist"] = "not a scene"
	seq.set_model_library(lib)
	var stage: Node3D = seq.get_node("%StageWorld")
	_check(stage.get_injected_model_ids() == PackedStringArray(["anchor"]),
		"set_model_library keeps known ids with a PackedScene only (StringName keys too)")
	seq.free()


## Walks the whole sequence and returns, per beat, what the stage shows.
func _walk(seq: Control) -> Array[Dictionary]:
	var stage: Node3D = seq.get_node("%StageWorld")
	var out: Array[Dictionary] = []
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		await process_frame
		var active: Node3D = stage.get_active_set()
		var particles := 0
		for node in active.find_children("*", "", true, false):
			if node is CPUParticles3D or node is GPUParticles3D or node is CPUParticles2D or node is GPUParticles2D:
				particles += 1
		out.append({"id": stage.get_set_id(), "models": stage.get_model_instances(), "actors": stage.get_actor_count(),
			"rigged": stage.get_rigged_actors(), "absent": stage.get_absent_ids(), "view_absent": seq.get_absent_ids(),
			"absent_hidden": CinematicTestSupport.absent_roots_are_hidden(stage),
			"look": stage.get_protagonist_look(), "particles": particles,
			"emitting": stage.is_emitting_particles(), "texts": stage.get_painted_texts(), "meshes": _count_meshes(active)})
		seq.skip_beat()
	while seq.is_playing():
		seq.skip_beat()
	return out


func _test_fallback_without_models() -> void:
	var seq := _new_sequence(root, false)
	seq.set_model_library({})
	var beats := await _walk(seq)
	for b: Dictionary in beats:
		_check((b["models"] as PackedStringArray).is_empty(), "no models injected: %s has no model instances" % b["id"])
		var absent: PackedStringArray = b["absent"]
		var expected_people: Array = PEOPLE_PER_SET[b["id"]]
		var missing_from_absent: PackedStringArray = []
		for id: String in expected_people:
			if not absent.has(id):
				missing_from_absent.append(id)
		_check(missing_from_absent.is_empty() and absent.size() == expected_people.size(),
			"no mannequins: %s records absent people in get_absent_ids() (got %s, missing: %s)" % [b["id"], str(absent), ", ".join(missing_from_absent)])
		_check(b["view_absent"] == absent, "ending view get_absent_ids() matches stage on %s" % b["id"])
		_check(bool(b["absent_hidden"]), "no mannequins: %s hides every absent actor root" % b["id"])
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (primitives)" % b["id"])
		_check(int(b["meshes"]) >= 60, "fallback %s is still a full scene (%d meshes)" % [b["id"], b["meshes"]])
	_check(beats[3]["actors"] >= 5 and beats[0]["actors"] >= 1, "the sets still register their people (hidden without mannequins)")
	seq.free()


func _test_every_set_instances_its_models() -> void:
	var seq := _new_sequence()
	seq.set_model_library(ModelLibraryStub.load_all())
	var beats := await _walk(seq)
	for b: Dictionary in beats:
		var models: PackedStringArray = b["models"]
		var missing: PackedStringArray = []
		for id: String in MODELS_PER_SET[b["id"]]:
			if not models.has(id):
				missing.append(id)
		_check(missing.is_empty(), "%s instances R3's models (missing: %s)" % [b["id"], ", ".join(missing)])
		_check((b["absent"] as PackedStringArray).is_empty(), "%s has no absent people when mannequins are injected" % b["id"])
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (models)" % b["id"])
		for actor: Dictionary in b["rigged"]:
			var skeleton: Skeleton3D = actor["skeleton"]
			var clip: StringName = actor["clip"]
			var resting: StringName = &"Sentarse" if actor["seated"] else &"Reposo"
			var on_phone: StringName = &"CelularSentado" if actor["seated"] else &"CelularParado"
			_check(clip == resting or clip == on_phone,
				"%s in %s plays %s" % [actor["id"], b["id"], clip])
			# Nobody floats or sinks: the feet stay on the floor.
			var lowest := INF
			for foot in ["foot.L", "foot.R"]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin
				lowest = minf(lowest, at.y - (actor["root"] as Node3D).global_position.y)
			_check(lowest > -0.05 and lowest < 0.2, "%s in %s has its feet on the floor (%.2f m)" % [actor["id"], b["id"], lowest])
	# The protagonist is protagonist.glb in every montage shot and the credits, apron only at D2.
	for b: Dictionary in beats.slice(3):
		if b["id"] == &"building_silent":
			continue  # the building shot has nobody in it
		var look: Dictionary = b["look"]
		_check(look.get("model", false), "the protagonist is protagonist.glb in %s" % b["id"])
		_check(bool(look.get("apron", false)) == (String(b["id"]).begins_with("d2") or b["id"] == &"credits_night"),
			"the D2 apron appears only at the D2 (%s)" % b["id"])
	_check((beats[0]["rigged"] as Array).size() == 1 and beats[0]["rigged"][0]["id"] == "anchor", "the newscast anchor is anchor.glb")
	_check((beats[7]["texts"] as PackedStringArray).has("TOTAL"), "the register with models still shows TOTAL")
	_check((beats[5]["texts"] as PackedStringArray).has("CERRADO"), "the building model still gets CERRADO")
	# Per-bone gestures on top of the clip: the anchor's head and the hero's arm move.
	_check(seq.play_ending(_stub_dict()), "the sequence with models can be replayed")
	await process_frame
	var stage: Node3D = seq.get_node("%StageWorld")
	var anchor: Skeleton3D = stage.get_rigged_actors()[0]["skeleton"]
	var head := anchor.find_bone("head")
	var forearm := anchor.find_bone("forearm.R")
	var before := [anchor.get_bone_pose_rotation(head), anchor.get_bone_pose_rotation(forearm)]
	await create_timer(0.4).timeout
	_check(not anchor.get_bone_pose_rotation(head).is_equal_approx(before[0]), "the anchor moves the head while talking")
	_check(not anchor.get_bone_pose_rotation(forearm).is_equal_approx(before[1]), "the anchor gestures with the arm")
	seq.free()


func _test_injection_rebuilds_built_sets() -> void:
	var seq := _new_sequence(root, false)
	seq.fit_to_script_duration = false
	seq.play_ending(_stub_dict())
	await process_frame
	var stage: Node3D = seq.get_node("%StageWorld")
	seq.skip_beat()
	seq.skip_beat()
	seq.skip_beat()  # office_error, built without models
	await process_frame
	_check(stage.get_model_instances().is_empty(), "a set built before the injection has no models")
	_check(stage.get_absent_ids().has("protagonist"), "before injection the missing protagonist is reported in get_absent_ids()")
	seq.set_model_library(ModelLibraryStub.load_all(PackedStringArray(["anchor"])))
	while seq.is_playing():
		seq.skip_beat()
	seq.play_ending(_stub_dict())
	await process_frame
	_check(stage.get_model_instances().has("anchor"), "after set_model_library the newscast is rebuilt with anchor.glb")
	_check(stage.get_absent_ids().is_empty(), "after injecting anchor the newscast has no absent ids")
	seq.free()


## Camilo's comment (2/12): the fictional Admiria logo is a clearer parody of a
## big chip maker (green, an eye made of concentric curves, a wide uppercase
## wordmark) but with its own design and never the real name.
func _test_admiria_logo() -> void:
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.play_ending(_stub_dict())
	await process_frame
	var stage: Node3D = seq.get_node("%StageWorld")
	var logo: Node3D = stage.get_active_set().find_child("AdmiriaLogo", true, false)
	_check(logo != null, "the news set has the Admiria logo")
	if logo == null:
		seq.free()
		return
	var green := Color("76b900")
	var tile := logo.get_node_or_null("Tile") as MeshInstance3D
	var tile_mat := tile.material_override as StandardMaterial3D if tile else null
	var tile_color: Color = tile_mat.emission if tile_mat and tile_mat.emission_enabled else (tile_mat.albedo_color if tile_mat else Color.BLACK)
	_check(tile != null and absf(tile_color.r - green.r) < 0.03 and absf(tile_color.g - green.g) < 0.03 and absf(tile_color.b - green.b) < 0.03,
		"the logo plate is the characteristic green #76B900 (got %s)" % (tile_color.to_html(false) if tile else "none"))
	var arcs: Array[Node] = logo.find_children("EyeArc*", "MeshInstance3D", true, false)
	var radii: Array[float] = []
	var rings: Array[Vector3] = []
	for arc in arcs:
		radii.append(float(arc.get_meta(&"radius")) if arc.has_meta(&"radius") else 0.0)
		if arc.has_meta(&"ring"):
			rings.append((arc as Node3D).position)
	var centers_match := rings.size() >= 2
	for center in rings:
		if center.distance_to(rings[0]) > 0.001:
			centers_match = false
	var distinct := {}
	for r in radii:
		distinct[snappedf(r, 0.01)] = true
	_check(arcs.size() >= 4 and distinct.size() >= 3, "the symbol is an eye of curves with several radii (%d arcs, %d radii)" % [arcs.size(), distinct.size()])
	_check(centers_match, "the iris rings are concentric")
	_check(logo.find_child("Pupil", true, false) is MeshInstance3D, "the eye has a pupil")
	var words: Array[Node] = logo.find_children("*", "Label3D", true, false)
	_check(words.size() == 1 and (words[0] as Label3D).text == "ADMIRIA", "the only word of the logo is the uppercase wordmark ADMIRIA")
	if words.size() == 1:
		var word := words[0] as Label3D
		_check(word.scale.x / word.scale.y >= 1.2, "the wordmark uses wide letters (x stretch %.2f)" % (word.scale.x / word.scale.y))
	for node in logo.find_children("*", "", true, false):
		_check(not (node is CanvasItem), "the logo is 3D, not a 2D drawing (%s)" % node.name)
	for text in stage.get_painted_texts():
		_check(not text.to_lower().contains("nvidia"), "no painted text names the real company (%s)" % text)
	seq.free()


## The interface over the cinematics (subtitles, advance hint, credits) uses the
## short palette: brand purple panels, thin borders, no thick dark outlines, no
## extra accent colors. The 3D sets keep their own colors.
func _test_interface_palette() -> void:
	var palette := preload("res://game/presentation/theme/scripts/palette.gd")
	var seq := _new_sequence()
	seq.fit_to_script_duration = false
	seq.min_seconds_before_advance = 0.0
	seq.play_ending(_stub_dict())
	await process_frame
	for panel_name in ["%SubtitlePanel", "%AdvanceHint"]:
		var box := (seq.get_node(panel_name) as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
		_check(box != null and box.bg_color.r == palette.PANEL.r and box.bg_color.g == palette.PANEL.g and box.bg_color.b == palette.PANEL.b,
			"%s uses the PANEL color" % panel_name)
		_check(box != null and box.border_color == palette.PANEL_BORDER and box.border_width_top >= 1 and box.border_width_top <= 2,
			"%s has a thin PANEL_BORDER edge" % panel_name)
	var subtitle: Label = seq.get_node("%Subtitle")
	_check(subtitle.get_theme_constant(&"outline_size") == 0, "the subtitle has no dark outline")
	_check(subtitle.get_theme_color(&"font_color") == palette.TEXT, "the subtitle text is TEXT")
	while seq.get_current_screen() != &"credits":
		seq.skip_beat()
	await process_frame
	var allowed: Array[Color] = [palette.TEXT, palette.TEXT_MUTED]
	for label: Node in seq.get_node("%CreditsScreen").find_children("*", "Label", true, false):
		var color := (label as Label).get_theme_color(&"font_color")
		_check(label.get_theme_constant(&"outline_size") == 0, "credits text %s has no dark outline" % (label as Label).text.left(20))
		_check(color in allowed, "credits text %s is TEXT or TEXT_MUTED (got %s)" % [(label as Label).text.left(20), color.to_html(false)])
	# The credits title is the game's own logo, the one of the title menu (Camilo, 2/12).
	var title := seq.get_node("%CreditsTitle") as Control
	_check(title != null and title.get_script() == preload("res://game/presentation/menus/scripts/title_logo.gd"),
		"the credits title is the title menu's VibeLiving logo (title_logo.gd)")
	if title != null:
		_check(title.first_word + title.second_word == "VibeLiving" and title.second_color == palette.BRAND_YELLOW,
			"the credits logo reads Vibe + yellow Living (brand rule)")
		_check(title.is_visible_in_tree() and title.size.x > 400.0, "the credits logo is on screen (%s)" % title.size)
	seq.free()


## Camilo's comment (2/12): the ending uses the brands' own logos. The D2 logo is
## the one of R3's model (blue plate with chamfered corners, white border, white
## "D", yellow "2"): a copy of the model's meshes when it is injected, the same
## outlines in primitives otherwise. Speedmin follows its can (speedmin.blend and
## the MECANICAS video): lemon yellow, "SPEEDMIN" in charcoal capitals, the bolt.
func _test_brand_logos() -> void:
	var seq := _new_sequence()
	var stage: Node3D = seq.get_node("%StageWorld")
	var blue := Color("215bd3")
	var yellow := Color("ffe510")
	var lemon := Color("fac721")
	for id: StringName in [&"d2_storefront", &"credits_night", &"d2_register"]:
		stage.play_set(id)
		await process_frame
		var logo := stage.get_active_set().find_child("D2Logo", true, false) as Node3D
		_check(logo != null and logo.is_visible_in_tree(), "%s without models shows the D2 logo in primitives" % id)
		if logo == null:
			continue
		for part in ["Plate", "Edge", "Border", "BorderInside", "LetterD", "LetterDCounter", "LetterTwo"]:
			var mesh := logo.get_node_or_null(part) as MeshInstance3D
			_check(mesh != null and mesh.mesh != null and mesh.mesh.get_faces().size() >= 9,
				"%s: the D2 logo has its %s (a triangulated low-poly shape)" % [id, part])
		_check(_near(_color_of(logo, "Plate"), blue) and _near(_color_of(logo, "LetterDCounter"), blue), "%s: D2 plate blue #215BD3" % id)
		_check(_near(_color_of(logo, "LetterD"), Color("f3f8fc")) and _near(_color_of(logo, "Border"), Color("f3f8fc")), "%s: white D and border" % id)
		_check(_near(_color_of(logo, "LetterTwo"), yellow), "%s: yellow 2 #FFE510" % id)
		for node in logo.find_children("*", "", true, false):
			_check(not (node is CanvasItem) and not (node is Label3D), "%s: the D2 logo is 3D shapes, not text or 2D (%s)" % [id, node.name])
		if id == &"d2_register":
			_check(stage.get_active_set().find_children("*SpeedminCan*", "Node3D", true, false).size() >= 3,
				"the register without models passes Speedmin cans (belt and hand)")
			continue
		var poster := stage.get_active_set().find_child("SpeedminPoster", true, false) as Node3D
		_check(poster != null, "%s has the Speedmin poster" % id)
		if poster != null:
			var word := poster.find_child("SpeedminWord", true, false) as Label3D
			_check(word != null and word.text == "SPEEDMIN" and _near(word.modulate, Color("171a1f")), "%s: SPEEDMIN in charcoal capitals" % id)
			var bolt := poster.find_child("Bolt", true, false) as MeshInstance3D
			_check(bolt != null and bolt.mesh.get_faces().size() >= 24, "%s: the poster has the lightning bolt of the can" % id)
			var sheet_colors: Array[Color] = []
			for child in poster.get_children():
				if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
					sheet_colors.append(((child as MeshInstance3D).material_override as StandardMaterial3D).albedo_color)
			_check(sheet_colors.any(func(c: Color) -> bool: return _near(c, lemon)), "%s: the poster is Speedmin lemon yellow" % id)
	# Another shop name: the logo gives way to the label, and comes back for D2.
	stage.play_set(&"d2_storefront")
	stage.location_label = "Tienda Ara"
	var store_logo := stage.get_active_set().find_child("D2Logo", true, false) as Node3D
	_check(not store_logo.visible and stage.get_painted_texts().has("Tienda Ara"), "another shop name hides the D2 logo and shows the name")
	stage.location_label = "D2"
	_check(store_logo.visible, "the D2 logo comes back for D2")
	# With R3's models: the facade shows the model's own logo (nothing drawn over
	# it) and the hanging sign inside is a copy of the model's logo meshes.
	stage.stop()
	seq.set_model_library(ModelLibraryStub.load_all())
	stage.play_set(&"d2_storefront")
	await process_frame
	_check(stage.get_active_set().find_child("D2Logo", true, false) == null, "with d2.glb the facade keeps the model's own logo")
	_check(stage.get_active_set().find_child("SpeedminPoster", true, false) != null, "with d2.glb the window still has the Speedmin poster")
	stage.play_set(&"d2_register")
	await process_frame
	var copy := stage.get_active_set().find_child("D2Logo", true, false) as Node3D
	var copied := 0
	if copy != null:
		for node in copy.get_children():
			if String(node.name).contains("Logo D2"):
				copied += 1
	_check(copy != null and copied >= 3 and copy.get_node_or_null("LetterD") == null,
		"with d2.glb the hanging sign is a copy of the model's logo (%d meshes)" % copied)
	seq.free()


## User's check (2/12): nobody stands or walks below the floor, road or
## sidewalk. With R3's models, every rigged person of every set keeps its soles
## (foot bone minus its rest height) at most 2 cm under the highest floor-like
## surface (wide and thin mesh) under each foot, over ten samples of the shot.
func _test_feet_on_the_ground() -> void:
	var seq := _new_sequence()
	seq.set_model_library(ModelLibraryStub.load_all())
	var stage: Node3D = seq.get_node("%StageWorld")
	for id: StringName in [&"news_studio", &"office_error", &"office_no_code", &"building_silent",
			&"d2_storefront", &"d2_register", &"credits_night"]:
		stage.play_set(id, 0, 2.0)
		var worst := INF
		var who := ""
		for sample in 10:
			await process_frame
			await process_frame
			for actor: Dictionary in stage.get_rigged_actors():
				var gap := _sole_gap(stage.get_active_set(), actor)
				if gap < worst:
					worst = gap
					who = actor["id"]
		_check(worst == INF or worst >= -0.02, "%s: feet never below the ground (worst %s %.3f m)" % [id, who, worst])
	seq.free()


## User's check (6/12): nobody of the ending walks barefoot: the shoes_N mesh is
## shown, the bare skin feet hidden and the sneakers' off-white canvas tinted.
func _test_everyone_wears_shoes() -> void:
	var seq := _new_sequence()
	seq.set_model_library(ModelLibraryStub.load_all())
	var stage: Node3D = seq.get_node("%StageWorld")
	for id: StringName in [&"news_studio", &"office_error", &"office_no_code", &"building_silent",
			&"d2_storefront", &"d2_register", &"credits_night"]:
		stage.play_set(id, 0, 2.0)
		await process_frame
		for actor: Dictionary in stage.get_rigged_actors():
			var label := "%s in %s" % [actor.get("id", "?"), id]
			var shod := false
			for node in (actor["root"] as Node).find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				var name := String(mesh.name)
				if name == "skin_shoes":
					_check(not mesh.visible, "%s: no bare skin feet" % label)
				elif name.begins_with("shoes_") and mesh.visible:
					shod = true
			_check(shod, "%s wears visible shoes" % label)
	seq.free()


## Lowest (sole - surface under it) of both feet of a rigged actor; INF if no surface.
static func _sole_gap(set_root: Node3D, actor: Dictionary) -> float:
	var skeleton: Skeleton3D = actor["skeleton"]
	var actor_root: Node = actor["root"]
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("foot.L")).origin.y
	var worst := INF
	for bone in ["foot.L", "foot.R"]:
		var sole := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin
		sole.y -= rest * skeleton.global_transform.basis.get_scale().y
		var ground := -INF
		for node in set_root.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh == null or not mesh.is_visible_in_tree() or actor_root.is_ancestor_of(mesh):
				continue
			var box := mesh.global_transform * mesh.mesh.get_aabb()
			if box.size.x < 0.8 or box.size.z < 0.8 or box.size.y > 0.6:
				continue  # only floor-like surfaces: floors, rugs, sidewalks, roads
			if sole.x < box.position.x or sole.x > box.end.x or sole.z < box.position.z or sole.z > box.end.z:
				continue
			if box.end.y <= sole.y + 0.45:
				ground = maxf(ground, box.end.y)
		if ground > -INF:
			worst = minf(worst, sole.y - ground)
	return worst


func _color_of(root: Node, part: String) -> Color:
	var mesh := root.get_node_or_null(part) as MeshInstance3D
	var mat := mesh.material_override as StandardMaterial3D if mesh else null
	if mat == null:
		return Color.BLACK
	return mat.emission if mat.emission_enabled else mat.albedo_color


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.03 and absf(a.g - b.g) < 0.03 and absf(a.b - b.b) < 0.03


func _wait_until(condition: Callable, timeout_seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - start < int(timeout_seconds * 1000.0):
		await process_frame


func _all_text(node: Node) -> String:
	var out := ""
	if node is Label and (node as Label).is_visible_in_tree():
		out += (node as Label).text + "\n"
	if node is Button and (node as Button).is_visible_in_tree():
		out += (node as Button).text + "\n"
	for child in node.get_children():
		out += _all_text(child)
	return out


func _min_font_size(node: Node) -> int:
	var smallest := 9999
	if node is Label and (node as Label).is_visible_in_tree() and not (node as Label).text.is_empty():
		smallest = (node as Label).get_theme_font_size(&"font_size")
	for child in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  - ", label)
	else:
		_failures += 1
		printerr("  FAIL - ", label)
