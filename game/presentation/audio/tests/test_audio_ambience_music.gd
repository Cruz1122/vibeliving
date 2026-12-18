extends SceneTree
## Headless test of ambience and music (#186): a loop per place, distinct music in two
## shops, office density with the working employees, Enterprise without a change of
## music, the ending's own soundscape, and the Stopify songs by phone level.
## Run: godot --headless --path . -s res://game/presentation/audio/tests/test_audio_ambience_music.gd

const DirectorScene: PackedScene = preload("res://game/presentation/audio/audio_director.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/audio/audio_playground.tscn")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")


class FakePhone:
	extends Node
	signal stopify_play_requested(track_index: int)
	signal stopify_pause_requested()


var _failures: int = 0
var _states: Array = []


func _initialize() -> void:
	_test_catalog()
	await _test_places()
	await _test_office_density()
	await _test_stages()
	await _test_day_and_night()
	await _test_stopify()
	await _test_cinematic()
	await _test_fades()
	await _test_out_of_tree()
	await _test_playground()
	await _wait_for_audio_mix()
	if _failures == 0:
		print("PASS test_audio_ambience_music")
	quit(1 if _failures > 0 else 0)


func _wait_for_audio_mix() -> void:
	var previous_time_to_mix := AudioServer.get_time_to_next_mix()
	while true:
		await process_frame
		var time_to_mix := AudioServer.get_time_to_next_mix()
		if time_to_mix > previous_time_to_mix:
			return
		previous_time_to_mix = time_to_mix


func _make_director() -> Node:
	var director: Node = DirectorScene.instantiate()
	director.fade_seconds = 0.0
	root.add_child(director)
	return director


func _test_catalog() -> void:
	for id: StringName in AudioCatalog.LOOPS:
		var entry: Dictionary = AudioCatalog.LOOPS[id]
		var stream: AudioStreamWAV = load(AudioCatalog.ASSETS_DIR + entry["file"])
		_check(stream != null, "%s loads" % id)
		if stream != null:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops by itself (smpl chunk)" % id)
		_check(AudioBuses.CHANNEL_BUSES.values().has(entry["bus"]), "%s on a known bus" % id)
	for song in AudioCatalog.SONGS:
		var stream: AudioStreamWAV = load(AudioCatalog.ASSETS_DIR + song["file"])
		_check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s ends (no loop)" % song["file"])
		_check(stream != null and stream.get_length() >= 15.0, "%s lasts at least 15 s" % song["file"])
	# AUD-002: street sounds, steps, doors, computers and chimes exist.
	_check(AudioCatalog.LOOPS.has(&"amb_street"), "street ambience exists")
	_check(AudioCatalog.CUES.has(&"step"), "steps exist")
	_check(AudioCatalog.CUES.has(&"door"), "doors exist")
	_check(AudioCatalog.LOOPS.has(&"amb_fan"), "computers exist")
	_check(AudioCatalog.CUES.has(&"notification"), "chimes exist")
	# AUD-001: at least two shops with their own music.
	var d2: StringName = AudioCatalog.PLACES[&"d2"]["music"]
	var ntronix: StringName = AudioCatalog.PLACES[&"ntronix"]["music"]
	_check(d2 != &"" and ntronix != &"" and d2 != ntronix, "D2 and Ntronix have distinct music")
	_check(AudioCatalog.LOOPS[d2]["file"] != AudioCatalog.LOOPS[ntronix]["file"], "and distinct files")
	_check(AudioCatalog.LOOPS[&"mus_enterprise"].get("mood") == &"bright", "Enterprise music marked bright (no threat)")


func _test_places() -> void:
	var director := _make_director()
	await process_frame
	_check(director.get_active_layers().is_empty() and director.get_current_music() == &"", "silent before a place")
	_check(director.set_place(&"street"), "street accepted")
	_check(director.get_active_layers() == [&"amb_street"], "street: its loop")
	_check(director.get_current_music() == &"mus_street_day", "street: its daytime music")
	_check(director.get_loop_player(&"mus_street_day").bus == &"Music", "zone music on the Music bus (the Música slider)")
	_check(director.get_loop_player(&"amb_street").bus == &"Ambience", "ambience on the Ambience bus")
	director.set_stage(&"startup")
	director.set_place(&"office")
	var office: Array[StringName] = director.get_active_layers()
	_check(office.has(&"amb_office") and office.has(&"amb_fan"), "office: its own loop and computers")
	_check(not office.has(&"amb_street"), "the street loop stopped in the office")
	_check(director.get_layer_db(&"amb_street") == director.SILENT_DB, "street loop silent")
	director.set_place(&"home")
	_check(director.get_active_layers().has(&"amb_home"), "home: domestic ambience")
	director.set_place(&"d2")
	_check(director.get_current_music() == &"mus_d2", "D2 plays its jingle")
	_check(director.get_loop_player(&"mus_d2").bus == &"Music", "music on the Music bus")
	director.set_place(&"ntronix")
	_check(director.get_current_music() == &"mus_ntronix", "Ntronix plays its music")
	_check(director.get_layer_db(&"mus_d2") == director.SILENT_DB, "D2 music is not an ambience layer")
	_check(not director.set_place(&"moon"), "unknown place refused")
	_check(director.get_place() == &"ntronix", "unknown place changed nothing")
	director.set_place(&"")
	_check(director.get_active_layers().is_empty() and director.get_current_music() == &"", "empty place: silence")
	director.queue_free()
	await process_frame


func _test_office_density() -> void:
	var director := _make_director()
	await process_frame
	director.set_stage(&"startup")
	director.set_place(&"office")
	_check(not director.get_active_layers().has(&"amb_office_active"), "quiet office (no typing layer) with nobody working")
	var previous_keys: float = director.SILENT_DB
	var previous_fan: float = director.get_layer_db(&"amb_fan")
	var previous_count: int = 0
	for count in [1, 2, 4, 8, 12]:
		director.set_working_employees(count)
		var keys: float = director.get_layer_db(&"amb_office_active")
		var fan: float = director.get_layer_db(&"amb_fan")
		_check(keys > previous_keys, "keyboards louder at %d employees (%.1f dB)" % [count, keys])
		_check(fan > previous_fan, "fans louder at %d employees" % count)
		_check(director.get_active_layers().size() >= previous_count, "never fewer layers")
		previous_keys = keys
		previous_fan = fan
		previous_count = director.get_active_layers().size()
	# T-422 (A17-008): one typing employee is already clearly above the quiet room tone.
	director.set_working_employees(1)
	var room_floor: float = director.get_layer_db(&"amb_office")
	var one_employee: float = director.get_layer_db(&"amb_office_active")
	_check(one_employee >= room_floor + 6.0, "one employee types at least 6 dB over the quiet room (%.1f vs %.1f dB)" % [one_employee, room_floor])
	director.set_working_employees(12)
	_check(director.get_active_layers().has(&"amb_keys_b"), "second keyboard layer at full office")
	director.set_working_employees(2)
	_check(not director.get_active_layers().has(&"amb_keys_b"), "second layer leaves with fewer people")
	director.set_working_employees(-5)
	_check(director.get_working_employees() == 0 and director.get_office_density() == 0.0, "negative count clamped")
	director.set_place(&"street")
	director.set_working_employees(10)
	_check(director.get_active_layers() == [&"amb_street"], "employees do not change the street")
	director.queue_free()
	await process_frame


func _test_stages() -> void:
	var director := _make_director()
	await process_frame
	director.set_place(&"office")
	director.set_stage(&"freelancer")
	_check(director.get_current_music() == &"mus_freelancer", "freelancer office: its focus beat")
	director.set_stage(&"startup")
	_check(director.get_current_music() == &"mus_startup", "startup office: lo-fi")
	director.set_stage(&"enterprise")
	_check(director.get_current_music() == &"mus_enterprise", "enterprise office: corporate music")
	director.set_place(&"startup_office")
	_check(director.get_current_music() == &"mus_startup", "visiting Startup later still plays its own theme")
	director.set_place(&"enterprise_office")
	_check(director.get_current_music() == &"mus_enterprise", "the physical Enterprise office plays its own theme")
	_check(director.get_active_layers().has(&"amb_corporate"), "the physical Enterprise office has corporate ventilation")
	director.set_place(&"office")
	_check(director.get_active_layers().has(&"amb_office") and not director.get_active_layers().has(&"amb_corporate"), "enterprise: same office ambience as the other stages")
	for count in [0, 5, 30]:
		director.set_working_employees(count)
		_check(director.get_current_music() == &"mus_enterprise", "enterprise music unchanged at %d employees" % count)
	_check(not director.set_stage(&"doom"), "unknown stage refused")
	director.set_stage(&"ending")
	_check(director.get_active_layers() == [&"amb_ending"], "ending: its own ambience only")
	_check(director.get_current_music() == &"mus_ending", "ending: closing music")
	director.set_place(&"street")
	_check(director.get_current_music() == &"mus_ending", "the ending keeps its music anywhere")
	_check(AudioCatalog.LOOPS[&"mus_ending"]["file"] != AudioCatalog.LOOPS[&"mus_enterprise"]["file"], "closing music is its own")
	director.queue_free()
	await process_frame


## Home and street change their music with the real day: 6:00-17:59 day, 18:00-5:59
## night. Dormir emits no hour_changed, so the director also follows the clock itself.
func _test_day_and_night() -> void:
	var director := _make_director()
	await process_frame
	for hour in [0, 5, 18, 23]:
		_check(director.is_night_hour(hour), "%d:00 is night" % hour)
	for hour in [6, 12, 17]:
		_check(not director.is_night_hour(hour), "%d:00 is day" % hour)
	director.set_place(&"home")
	director.set_time_of_day(10)
	_check(director.get_current_music() == &"mus_home_day", "home by day plays its day music")
	director.set_time_of_day(18)
	_check(director.get_current_music() == &"mus_home_night", "at 18:00 home switches to its night music")
	director.set_place(&"street")
	_check(director.get_current_music() == &"mus_street_night", "the street at night plays its night music")
	director.set_place(&"parking")
	_check(director.get_current_music() == &"mus_street_night", "the parking shares the street music")
	director.set_place(&"d2")
	_check(director.get_current_music() == &"mus_d2", "shops keep their jingle at night")
	director.set_place(&"office")
	director.set_stage(&"freelancer")
	_check(director.get_current_music() == &"mus_freelancer", "the freelancer office keeps its beat at night")
	for id: StringName in [&"mus_home_day", &"mus_home_night", &"mus_street_day", &"mus_street_night", &"mus_freelancer"]:
		_check(AudioCatalog.LOOPS[id]["bus"] == &"Music" and ResourceLoader.exists(AudioCatalog.ASSETS_DIR + AudioCatalog.LOOPS[id]["file"]), "%s ships on the Music bus" % id)

	var clock := FakeClock.new()
	clock.hour = 23
	director.set_place(&"home")
	director.follow_clock(clock)
	await create_timer(director.CLOCK_POLL_SECONDS + 0.2).timeout
	_check(director.get_current_music() == &"mus_home_night", "the director reads the hour from the clock")
	clock.hour = 7  # Dormir jumps to the morning without hour_changed.
	await create_timer(director.CLOCK_POLL_SECONDS + 0.2).timeout
	_check(director.get_current_music() == &"mus_home_day", "after sleeping the morning music comes back by itself")
	director.queue_free()
	await process_frame


class FakeClock extends RefCounted:
	var hour: int = 0

	func get_hour() -> int:
		return hour


func _test_stopify() -> void:
	var director := _make_director()
	var phone := FakePhone.new()
	root.add_child(phone)
	await process_frame
	director.stopify_state_changed.connect(func(track: int, playing: bool) -> void: _states.append([track, playing]))
	_check(director.get_stopify_titles().size() == 5, "basic phone: the five songs")
	director.set_phone_level(2)
	_check(director.get_stopify_titles().size() == 6, "level 2 phone: one extra song")
	director.set_phone_level(3)
	_check(director.get_stopify_titles().size() == 7, "level 3 phone: every song")
	director.set_phone_level(1)
	_check(not director.play_stopify(5), "an extra song is not playable on a basic phone")
	_check(_states.is_empty(), "nothing plays on its own")

	director.set_place(&"d2")
	_check(director.bind_phone(phone), "phone bound")
	phone.stopify_play_requested.emit(2)
	_check(director.get_stopify_state()["track"] == 2 and director.is_music_yielding(), "song 3 plays, shop music yields")
	_check(_states.back() == [2, true], "state forwarded for the phone")
	var player: AudioStreamPlayer = director.get_node("Stopify")
	_check(player.bus == &"Music" and player.stream != null, "Stopify on the Music bus with a song")
	phone.stopify_pause_requested.emit()
	_check(not director.is_music_yielding() and _states.back() == [2, false], "pause brings the shop music back")
	_check(player.stream_paused, "song paused, not lost")
	director.play_stopify(2)
	_check(not player.stream_paused and director.get_stopify_state()["playing"], "same song resumes")
	# T-332 (A17-007): choosing the song that is already playing keeps it going.
	var stream_before: AudioStream = player.stream
	var states_before: int = _states.size()
	_check(director.play_stopify(2), "choosing the playing song succeeds")
	_check(player.stream == stream_before and player.playing and _states.size() == states_before,
		"the song already playing keeps its stream and position (no reload, no new state)")
	director.set_phone_level(3)
	director.play_stopify(6)
	director.set_phone_level(1)
	_check(director.get_stopify_state()["track"] == -1 and _states.back() == [-1, false], "a lower phone stops an extra song")
	director.queue_free()
	phone.queue_free()
	await process_frame


## An animation only has its own music: the place and the phone's song wait, and come back after it.
## The ending keeps the sound made for it.
func _test_cinematic() -> void:
	var director: Node = DirectorScene.instantiate()
	director.fade_seconds = 0.0
	root.add_child(director)
	await process_frame
	director.set_place(&"home")
	var layers: Array = director.get_active_layers()
	var music: StringName = director.get_current_music()
	director.play_stopify(0)
	var song: AudioStreamPlayer = director.get_node("Stopify")
	director.set_cinematic(true)
	director.set_place(&"street")  # the session keeps telling where the player is
	_check(director.get_active_layers().is_empty(), "animation: no ambience")
	_check(song.stream_paused, "animation: the phone's song waits")
	for player: AudioStreamPlayer in director.find_children("*", "AudioStreamPlayer", true, false):
		_check(player == song or not player.playing, "animation: %s is silent" % player.name)
	await _check_story_music(director)
	director.set_place(&"home")
	director.set_cinematic(false)
	_check(director.get_active_layers() == layers and not song.stream_paused, "after it the place and the song come back")
	director.stop_stopify()
	_check(director.get_current_music() == music and director.get_loop_player(music).playing, "and so does the music")
	director.play_stopify(0)
	director.set_cinematic(true)
	director.set_stage(&"ending")
	_check(director.get_active_layers() == ([&"amb_ending"] as Array[StringName]) and director.get_loop_player(&"mus_ending").playing, "the ending keeps its own sound, even with a song on the phone")
	director.queue_free()
	await process_frame


## Each subtitle has the loop of its feeling, one at a time, and the next goes on where it was.
func _check_story_music(director: Node) -> void:
	_check(not director.play_story_beat(&"unknown", 0), "an animation without music stays silent")
	for id: StringName in AudioCatalog.STORY_BEATS:
		var loops: Array = AudioCatalog.STORY_BEATS[id]
		for beat in loops.size():
			_check(director.play_story_beat(id, beat), "%s: music at %d" % [id, beat])
			_check(director.get_current_music() == loops[beat] and director.get_loop_player(loops[beat]).playing, "%s: %s plays at %d" % [id, loops[beat], beat])
			var sounding := 0
			for loop: StringName in AudioCatalog.LOOPS:
				if director.get_loop_player(loop) != null and director.get_loop_player(loop).playing:
					sounding += 1
			_check(sounding == 1, "%s: one loop at a time at %d (%d)" % [id, beat, sounding])
	await process_frame


func _test_fades() -> void:
	var director: Node = DirectorScene.instantiate()
	director.fade_seconds = 0.2
	root.add_child(director)
	await process_frame
	director.set_place(&"street")
	var street: AudioStreamPlayer = director.get_loop_player(&"amb_street")
	_check(street.volume_db < director.get_layer_db(&"amb_street"), "fades in from silence")
	await create_timer(0.4).timeout
	_check(absf(street.volume_db - director.get_layer_db(&"amb_street")) < 0.5, "reaches its level")
	director.set_place(&"office")
	await create_timer(0.4).timeout
	_check(not street.playing, "the street loop stops after fading out")
	_check(director._fades.is_empty(), "finished fades are dropped (got %d left)" % director._fades.size())
	director.queue_free()
	await process_frame


## Regression (integrated game): R1 frees the world after this node left the tree, and
## a room's body_exited still calls set_place. Nothing may call play() out of the tree
## ("Playback can only happen when a node is inside the scene tree"); the soundscape
## state is kept and resumes if the director comes back.
func _test_out_of_tree() -> void:
	var holder := Node.new()
	root.add_child(holder)
	var world := Node.new()  # Before the director, like WorldMount before SessionFlow.
	holder.add_child(world)
	var director: Node = DirectorScene.instantiate()
	director.fade_seconds = 0.2
	holder.add_child(director)
	await process_frame
	director.set_place(&"office")
	holder.remove_child(director)
	_check(director.set_place(&"street"), "set_place out of the tree is accepted")
	_check(director.get_place() == &"street" and director.get_active_layers() == [&"amb_street"], "out of the tree the state still follows R1")
	_check(not director.get_loop_player(&"amb_street").playing, "out of the tree no loop starts playing")
	_check(not director.play_cue(&"door"), "out of the tree a cue does not play")
	director.set_place(&"home")
	holder.add_child(director)
	await process_frame
	await process_frame
	_check(director.get_loop_player(&"amb_home").playing, "back in the tree the active loop plays")
	# Freed while a room reports the player leaving (the order seen in the main scene).
	world.tree_exiting.connect(func() -> void: director.set_place(&"street"))
	holder.queue_free()
	await process_frame
	await process_frame
	_check(not is_instance_valid(director), "the director is freed with its parent without errors")


func _test_playground() -> void:
	for size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var frame := Control.new()
		frame.size = size
		root.add_child(frame)
		var playground: Control = PlaygroundScene.instantiate()
		frame.add_child(playground)
		playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		var director: Node = playground.get_director()
		var bounds := Rect2(Vector2.ZERO, size)
		var names: Array[String] = []
		for id: StringName in AudioCatalog.PLACES:
			names.append("Place_%s" % id)
		for id: StringName in AudioCatalog.STAGES:
			names.append("Stage_%s" % id)
		for i in AudioCatalog.SONGS.size():
			names.append("Song_%d" % i)
		names.append("Employees")
		for node_name in names:
			var control: Control = playground.find_child(node_name, true, false)
			_check(control != null, "playground has %s" % node_name)
			if control != null:
				_check(bounds.encloses(control.get_global_rect()), "%s inside %s" % [node_name, size])
		if size == Vector2(1920, 1080):
			(playground.find_child("Place_d2", true, false) as Button).pressed.emit()
			_check(director.get_current_music() == &"mus_d2", "place button sets the place")
			(playground.find_child("Stage_enterprise", true, false) as Button).pressed.emit()
			_check(director.get_stage() == &"enterprise", "stage button sets the stage")
			(playground.find_child("Employees", true, false) as Range).value = 8
			_check(director.get_working_employees() == 8, "slider sets the employees")
			(playground.find_child("Song_0", true, false) as Button).pressed.emit()
			_check(director.get_stopify_state()["track"] == 0, "song button plays it")
		frame.queue_free()
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
