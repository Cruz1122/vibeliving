extends SceneTree
## T-211 (A13-003, A13-008): while a fullscreen story or ending cinematic covers the
## screen the main viewport skips 3D, and it gets back exactly what it had when the
## cinematic ends or is skipped. The cinematic's own SubViewport renders only while it
## plays.
## Run: godot --headless --path . -s res://tests/integration/test_cinematic_world_render.gd

const MAIN := preload("res://game/app/main.tscn")
const RunMilestones := preload("res://game/app/session/run_milestones.gd")

var _failures := 0
var _save_path := "user://cinematic_world_render_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.physical_displays = false
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	# Not the defaults, so a stage that ignores the player's options is noticed.
	flow._preferences.set_value(&"msaa", Viewport.MSAA_4X)
	flow._preferences.set_value(&"render_scale", 0.75)
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	_check(not root.disable_3d or ui.get_node_or_null("CharacterCreator") != null, "setup: the session starts")
	(ui.get_node("CharacterCreator") as Control).confirm()
	await process_frame

	# The intro follows the creator, which also hides 3D: its leftover restore must not
	# switch the world back on under the intro, nor leave it off afterwards.
	var intro: Control = ui.get_node_or_null("IntroCinematic")
	_check(intro != null and intro.is_playing(), "the intro plays after the creator")
	if intro != null:
		_check_sharpness(intro, "intro")
		_check(intro.find_child("HemBand", true, false) != null, "intro: the seated protagonist's top ends in a waistband on the lap")
		await process_frame
		_check(flow._audio.get_active_layers().is_empty(), "intro: the sound of the house waits")
		_check_story_music(flow, intro, "intro")
		_check(root.disable_3d, "intro: the main view skips 3D while it plays")
		_check(_stage(intro).render_target_update_mode == SubViewport.UPDATE_WHEN_PARENT_VISIBLE, "intro: its stage renders while it plays")
		intro.final_fade_seconds = 0.0
		while intro.is_playing():
			intro.skip_beat()
		_check(_stage(intro).render_target_update_mode == SubViewport.UPDATE_DISABLED, "intro: its stage stops rendering when it ends")
		await process_frame
		_check(not root.disable_3d, "intro: skipping it restores the main 3D view")
		_check(not flow._audio.get_active_layers().is_empty(), "intro: the sound of the house comes back")

	# The tale is skipped by holding the key, the way a player does.
	flow._play_story(RunMilestones.SCENE_ASERRADOR, flow.ASERRADOR_SCRIPT, "AserradorCinematic", PackedStringArray(), flow.ASERRADOR)
	await process_frame
	var tale: Control = ui.get_node_or_null("AserradorCinematic")
	_check(tale != null and tale.is_playing() and root.disable_3d, "tale: the main view skips 3D while it plays")
	if tale != null:
		_check_sharpness(tale, "tale")
		_check_story_music(flow, tale, "tale")
		tale.min_seconds_before_advance = 0.0
		tale.hold_skip_seconds = 0.05
		root.push_input(_key(KEY_ENTER, true))
		await create_timer(0.15).timeout
		root.push_input(_key(KEY_ENTER, false))
		# The flow frees the finished cinematic, so a freed one also means it ended.
		_check(not is_instance_valid(tale) or not tale.is_playing(), "tale: holding the key skips it")
		await process_frame
		_check(not root.disable_3d, "tale: skipping it restores the main 3D view")

	# A world that was already not rendering stays that way after a cinematic.
	root.disable_3d = true
	flow._play_story(RunMilestones.SCENE_ASERRADOR, flow.ASERRADOR_SCRIPT, "AserradorCinematic", PackedStringArray(), flow.ASERRADOR)
	await process_frame
	var again: Control = ui.get_node_or_null("AserradorCinematic")
	if again != null:
		again.final_fade_seconds = 0.0
		while again.is_playing():
			again.skip_beat()
	await process_frame
	_check(root.disable_3d, "a view that was already off is restored as it was")
	root.disable_3d = false

	# The ending: holding the key goes to the credits, which still cover the world.
	flow._ending_complete = false
	flow._play_ending()
	await process_frame
	var ending: Control = flow._ending
	_check(ending != null and ending.is_playing() and root.disable_3d, "ending: the main view skips 3D while it plays")
	if ending != null:
		_check_sharpness(ending, "ending")
		_check(_stage(ending).render_target_update_mode == SubViewport.UPDATE_WHEN_PARENT_VISIBLE, "ending: its stage renders while it plays")
		ending.min_seconds_before_advance = 0.0
		ending.hold_skip_seconds = 0.05
		root.push_input(_key(KEY_ENTER, true))
		await create_timer(0.15).timeout
		root.push_input(_key(KEY_ENTER, false))
		_check(ending.is_playing() and ending.get_current_screen() == &"credits" and root.disable_3d, "ending: holding the key reaches the credits, still covering the world")
		# The scene reload that follows a finished ending is not part of this test.
		flow._ending_complete = true
		ending.final_fade_seconds = 0.0
		while ending.is_playing():
			ending.skip_beat()
		_check(_stage(ending).render_target_update_mode == SubViewport.UPDATE_DISABLED, "ending: its stage stops rendering when it ends")
		_check(not root.disable_3d, "ending: finishing it restores the main 3D view")

	app.free()
	_test_reading_pace_of_the_real_scripts()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_cinematic_world_render")
	quit(0 if _failures == 0 else 1)


## T-331 (A13-011): the real scripts, fitted to their estimated duration, keep every
## subtitle on screen for max(3 s, characters / 14).
func _test_reading_pace_of_the_real_scripts() -> void:
	var scenes := {
		"intro": ["res://game/presentation/cinematics/intro_cinematic.tscn", load("res://game/content/narrative/intro_script.tres")],
		"tale": ["res://game/presentation/cinematics/aserrador_cinematic.tscn", load("res://game/content/narrative/aserrador_story_script.tres")],
	}
	for key: String in scenes:
		var story: Control = (load(scenes[key][0]) as PackedScene).instantiate()
		root.add_child(story)
		story.play_cinematic(scenes[key][1])
		for i in story.get_beat_count():
			var text := String(story._beats[i]["text"])
			var seconds: float = story._beats[i]["seconds"]
			_check(seconds >= maxf(3.0, text.length() / 14.0) - 0.001, "%s subtitle %d lasts long enough (%.1f s, %d characters)" % [key, i, seconds, text.length()])
			_check(text.length() / seconds <= 17.0, "%s subtitle %d is not above 17 characters per second" % [key, i])
		story.free()
	var ending: Control = (load("res://game/presentation/cinematics/ending_sequence.tscn") as PackedScene).instantiate()
	root.add_child(ending)
	ending.play_ending(load("res://game/content/narrative/ending_admiria_d2.tres"))
	for i in ending.get_beat_count():
		var text := String(ending._beats[i]["text"])
		var seconds: float = ending._beats[i]["seconds"]
		_check(seconds >= maxf(3.0, text.length() / 14.0) - 0.001, "ending beat %d lasts long enough (%.1f s, %d characters)" % [i, seconds, text.length()])
	ending.free()


## Every subtitle of the real script has its loop, and the one on screen is playing.
func _check_story_music(flow: Node, story: Control, label: String) -> void:
	var loops: Array = flow._audio.AudioCatalog.STORY_BEATS.get(story.cinematic_id, [])
	_check(loops.size() == story.get_beat_count(), "%s: a loop for each subtitle (%d of %d)" % [label, loops.size(), story.get_beat_count()])
	story.skip_beat()
	_check(flow._audio.get_current_music() == loops[story.get_beat_index()], "%s: the music follows the subtitle" % label)


## The stage draws one pixel per screen pixel (never a shrunken picture stretched back)
## with the player's antialiasing and 3D scale, as the game itself does.
func _check_sharpness(cinematic: Control, label: String) -> void:
	var container := cinematic.get_node("Stage") as SubViewportContainer
	var stage := _stage(cinematic)
	_check(container.stretch and container.stretch_shrink == 1, "%s: its stage renders at full resolution" % label)
	_check(container.has_method(&"get_pixel_scale"), "%s: its stage follows the real size of the window" % label)
	_check(Vector2(stage.size).is_equal_approx(container.size), "%s: its stage has the size it is shown at (%s for %s)" % [label, stage.size, container.size])
	_check(stage.msaa_3d == Viewport.MSAA_4X, "%s: its stage uses the player's antialiasing" % label)
	_check(is_equal_approx(stage.scaling_3d_scale, 0.75), "%s: its stage uses the player's 3D scale" % label)
	var camera := stage.get_camera_3d()
	_check(camera != null and not camera.is_physics_interpolated(), "%s: its camera moves every frame, out of physics interpolation" % label)


func _stage(cinematic: Control) -> SubViewport:
	return cinematic.get_node("Stage/Viewport") as SubViewport


func _key(physical: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.pressed = pressed
	return event


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
