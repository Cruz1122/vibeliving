extends SceneTree
## Headless test of the sound effects (#185, #25): buses, volumes, one sound per cue,
## every effect through SFX, distinct sounds, and no sound without its action.
## Run: godot --headless --path . -s res://game/presentation/audio/tests/test_audio_sfx.gd

const DirectorScene: PackedScene = preload("res://game/presentation/audio/audio_director.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/audio/audio_playground.tscn")
const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const WavInfo = preload("res://game/presentation/audio/tests/wav_info.gd")

## Cues the issue names (AUD-003, ART-005, ART-008, #25).
const REQUIRED_CUES: Array[StringName] = [
	&"hit", &"miss", &"purchase", &"notification", &"ui_click", &"ui_error",
	&"step", &"use_object", &"sit", &"stand", &"button_press",
	&"saw_cut", &"saw_jam", &"saw_victory", &"saw_defeat",
	&"message_sent", &"message_received", &"linkedout_notification",
]
## Short interface sounds (AUD-003): longest SFX in seconds. # PROVISIONAL (R5)
## Doors that open and close, and El Aserrador's cut with its bells, need up to ~2.4 s.
const MAX_SFX_SECONDS := 2.5
## Phone-app cues (parodies of the real apps' sounds) -> longest length in seconds.
const PHONE_APP_CUES: Dictionary[StringName, float] = {
	&"message_sent": 0.3,
	&"message_received": 0.4,
	&"linkedout_notification": 0.7,
}
## How far (dB) a phone-app cue may sit from the Crews notification once its gain_db is
## applied, measured on the loudest 50 ms. # PROVISIONAL (R5: mix)
const PHONE_LOUDNESS_TOLERANCE_DB := 3.0


class FakeComputer:
	extends Node
	signal feedback_cue_requested(cue: StringName)
	signal attempt_requested(indicator_position: float)


class FakeSawing:
	extends Node
	signal word_resolved(meeting_id: StringName, line_index: int, hit: bool)
	signal meeting_finished(meeting_id: StringName, hits: int, misses: int)


class FakeAvatar:
	extends Node
	signal interaction_triggered(interactable_id: StringName, interaction_kind: StringName, target: Node)


var _failures: int = 0


func _initialize() -> void:
	await _test_buses_and_volumes()
	await _test_positional_cues_reuse_a_pool()
	await _test_positional_steal_takes_the_oldest()
	await _test_every_cue_has_a_sound()
	_test_distinct_sounds()
	_test_phone_app_cues()
	await _test_no_sound_without_action()
	await _test_bindings()
	await _test_playground()
	# Let the audio thread drop the playbacks of the freed players before quitting; quitting
	# right away sometimes reports "resources still in use at exit" (headless dummy driver).
	await create_timer(0.5).timeout
	if _failures == 0:
		print("PASS test_audio_sfx")
	quit(1 if _failures > 0 else 0)


func _make_director() -> Node:
	var director: Node = DirectorScene.instantiate()
	root.add_child(director)
	return director


func _test_buses_and_volumes() -> void:
	var director := _make_director()
	await process_frame
	_check(AudioBuses.has_all_buses(), "all buses exist")
	for bus in [&"Music", &"Ambience", &"SFX", &"Crews", &"Voices"]:
		_check(AudioServer.get_bus_index(bus) > 0, "bus %s exists" % bus)
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Crews")) == &"SFX", "Crews sends to SFX")
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"SFX")) == &"Master", "SFX sends to Master")
	var count_before: int = AudioServer.bus_count
	AudioBuses.ensure_buses()
	_check(AudioServer.bus_count == count_before, "ensure_buses is idempotent")

	var applied: int = director.apply_volumes({&"master": 0.5, "sfx": 0.0, &"crews": 0.25, &"music": 1.0})
	_check(applied == 4, "four channels applied (String keys too)")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)), "master at 50 % in dB")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "sfx 0.0 mutes the bus")
	_check(absf(director.get_channel_volume(&"crews") - 0.25) < 0.001, "crews reads 0.25")
	_check(director.get_channel_volume(&"sfx") == 0.0, "muted sfx reads 0.0")
	_check(absf(director.get_channel_volume(&"music") - 1.0) < 0.001, "music untouched by crews")
	director.set_channel_volume(&"sfx", 2.0)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "sfx unmuted")
	_check(absf(director.get_channel_volume(&"sfx") - 1.0) < 0.001, "values above 1 are clamped")
	_check(not director.set_channel_volume(&"nope", 0.5), "unknown channel refused")
	_check(not director.set_channel_volume(&"music", NAN), "NaN refused")
	_check(absf(director.get_channel_volume(&"music") - 1.0) < 0.001, "NaN left music as it was")
	director.apply_volumes({&"master": 1.0, &"sfx": 1.0, &"crews": 1.0})
	director.queue_free()
	await process_frame


## T-229 (A17-005): positioned cues reuse a small pool of players instead of a node per cue.
func _test_positional_cues_reuse_a_pool() -> void:
	var director := _make_director()
	await process_frame
	for i in 50:
		_check(director.play_cue(&"door", Vector3(float(i), 0.0, 0.0)), "positioned cue %d plays" % i)
	var spatial: Array[Node] = director.find_children("*", "AudioStreamPlayer3D", false, false)
	_check(spatial.size() <= director.POSITIONAL_POOL_SIZE, "50 positioned cues use at most %d players (%d)" % [director.POSITIONAL_POOL_SIZE, spatial.size()])
	_check(director.get_positional_pool_size() == spatial.size(), "the pool is the set of players")
	_check(director.get_play_count(&"door") == 50, "every cue is counted")
	var last: AudioStreamPlayer3D = spatial[0]
	_check(last.bus == director.get_cue_bus(&"door") and last.stream != null, "a pooled player carries the cue bus and stream")
	director.queue_free()
	await process_frame


## Review fix (T-229): with the pool full, the steal takes the cue that started first. A
## cue that has just started (here: the one that took a freed player) must survive it.
func _test_positional_steal_takes_the_oldest() -> void:
	var director := _make_director()
	await process_frame
	var size: int = director.POSITIONAL_POOL_SIZE
	for i in size:
		director.play_cue(&"door", Vector3(float(i), 0.0, 0.0))
	var pool: Array[Node] = director.find_children("*", "AudioStreamPlayer3D", false, false)
	_check(pool.size() == size, "the pool is full (%d of %d)" % [pool.size(), size])
	var freed: AudioStreamPlayer3D = pool[0]
	freed.stop()
	director.play_cue(&"door", Vector3(100.0, 0.0, 0.0))
	_check(freed.playing and freed.global_position.x == 100.0, "the new cue took the freed player")
	director.play_cue(&"door", Vector3(200.0, 0.0, 0.0))
	_check(freed.playing and freed.global_position.x == 100.0, "a steal never cuts the cue that just started")
	var stolen: AudioStreamPlayer3D = null
	for player: AudioStreamPlayer3D in pool:
		if player.global_position.x == 200.0:
			stolen = player
	_check(stolen != null and stolen != freed, "the steal reused one of the older players")
	_check(stolen == pool[1], "the oldest running cue (second started, the first one was freed) is the one stolen")
	director.queue_free()
	await process_frame


func _test_every_cue_has_a_sound() -> void:
	var director := _make_director()
	await process_frame
	for cue in REQUIRED_CUES:
		_check(director.has_cue(cue), "cue %s exists" % cue)
	for cue: StringName in director.get_cue_ids():
		var players: Array = director.get_cue_players(cue)
		_check(not players.is_empty(), "%s has players" % cue)
		for player: AudioStreamPlayer in players:
			_check(player.stream is AudioStreamWAV, "%s has a WAV stream" % player.name)
			if player.stream != null:
				var seconds: float = player.stream.get_length()
				_check(seconds > 0.02 and seconds <= MAX_SFX_SECONDS, "%s lasts %.2f s (short)" % [player.name, seconds])
			_check(AudioBuses.bus_reaches(player.bus, &"SFX"), "%s leaves through SFX (bus %s)" % [player.name, player.bus])
			_check(player.bus == director.get_cue_bus(cue), "%s on its catalog bus" % player.name)
	_check(director.get_cue_bus(&"notification") == &"Crews", "Crews notifications on the Crews bus")
	_check(director.get_cue_players(&"step").size() >= 3, "steps have variants")
	director.queue_free()
	await process_frame


## Hit, miss, purchase and notification must sound different (AUD-003): compare length,
## brightness (zero crossings per second) and where the loudest moment is.
func _test_distinct_sounds() -> void:
	var cues: Array[StringName] = [&"hit", &"miss", &"purchase", &"notification", &"ui_error", &"ui_click"]
	var features: Dictionary = {}
	for cue in cues:
		var info: WavInfo = WavInfo.read(AudioCatalog.cue_paths(cue)[0])
		_check(info.ok, "%s parses as 16-bit PCM WAV" % cue)
		features[cue] = info
	for i in cues.size():
		for j in range(i + 1, cues.size()):
			var a: WavInfo = features[cues[i]]
			var b: WavInfo = features[cues[j]]
			var d_len: float = absf(a.seconds - b.seconds)
			var d_zcr: float = absf(a.zero_crossings_per_second - b.zero_crossings_per_second) / maxf(a.zero_crossings_per_second, b.zero_crossings_per_second)
			_check(d_len > 0.08 or d_zcr > 0.15, "%s and %s differ (Δt %.2f s, Δzcr %.0f %%)" % [cues[i], cues[j], d_len, d_zcr * 100.0])


## Mensajes, LinkedOut and ScrollTok cues: short, not clipped, through SFX, about as loud
## as the Crews notification, and different from it and from each other.
func _test_phone_app_cues() -> void:
	var reference: WavInfo = WavInfo.read(AudioCatalog.cue_paths(&"notification")[0], true)
	var reference_db: float = reference.loudest_window_db + float(AudioCatalog.CUES[&"notification"]["gain_db"])
	var infos: Dictionary = {&"notification": reference}
	for cue: StringName in PHONE_APP_CUES:
		_check(AudioCatalog.CUES.has(cue), "%s is in the catalog" % cue)
		if not AudioCatalog.CUES.has(cue):
			continue
		_check(AudioCatalog.CUES[cue]["bus"] == &"SFX", "%s goes through SFX (not the Crews channel)" % cue)
		var paths: PackedStringArray = AudioCatalog.cue_paths(cue)
		_check(paths.size() == 1 and FileAccess.file_exists(paths[0]), "%s has its file" % cue)
		if paths.is_empty():
			continue
		var info: WavInfo = WavInfo.read(paths[0], true)
		_check(info.ok, "%s parses as 16-bit PCM WAV" % cue)
		_check(info.seconds >= 0.05 and info.seconds <= PHONE_APP_CUES[cue], "%s lasts %.2f s (at most %.2f)" % [cue, info.seconds, PHONE_APP_CUES[cue]])
		_check(info.peak > 0.5 and info.peak <= 0.9, "%s peaks at %.2f, without clipping" % [cue, info.peak])
		var level: float = info.loudest_window_db + float(AudioCatalog.CUES[cue]["gain_db"])
		_check(absf(level - reference_db) <= PHONE_LOUDNESS_TOLERANCE_DB, "%s plays at %.1f dB, like the Crews notification (%.1f dB)" % [cue, level, reference_db])
		infos[cue] = info
	var ids: Array = infos.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: WavInfo = infos[ids[i]]
			var b: WavInfo = infos[ids[j]]
			var d_len: float = absf(a.seconds - b.seconds)
			var d_zcr: float = absf(a.zero_crossings_per_second - b.zero_crossings_per_second) / maxf(a.zero_crossings_per_second, b.zero_crossings_per_second)
			_check(d_len > 0.08 or d_zcr > 0.15, "%s and %s differ (Δt %.2f s, Δzcr %.0f %%)" % [ids[i], ids[j], d_len, d_zcr * 100.0])


func _test_no_sound_without_action() -> void:
	var director := _make_director()
	await process_frame
	await process_frame
	for cue: StringName in director.get_cue_ids():
		_check(director.get_play_count(cue) == 0, "%s silent at start" % cue)
		for player: AudioStreamPlayer in director.get_cue_players(cue):
			_check(not player.playing and not player.autoplay, "%s not playing on its own" % player.name)
	_check(director.get_last_cue() == &"", "nothing played yet")

	_check(not director.play_cue(&"does_not_exist"), "unknown cue plays nothing")
	_check(director.play_cue(&"hit") and director.get_play_count(&"hit") == 1, "play_cue plays")
	_check(director.get_last_cue() == &"hit", "last cue recorded")

	director.set_notifications_muted(true)
	_check(not director.play_cue(&"notification"), "muted Crews: no chime")
	_check(director.get_play_count(&"notification") == 0, "muted chime not counted")
	_check(director.play_cue(&"purchase"), "other sounds go on while Crews is muted")
	director.set_notifications_muted(false)
	_check(director.play_cue(&"notification"), "unmuted chime plays")

	director.notify_walked(0.0)
	director.notify_walked(-3.0)
	director.notify_walked(NAN)
	_check(director.get_play_count(&"step") == 0, "no step without walking")
	director.notify_walked(director.step_distance * 0.5)
	_check(director.get_play_count(&"step") == 0, "half a step is silent")
	director.notify_walked(director.step_distance * 0.6)
	_check(director.get_play_count(&"step") == 1, "a full step sounds once")
	director.notify_walked(director.step_distance * 2.0)
	_check(director.get_play_count(&"step") == 3, "two more steps")
	# T-332 (A17-004): a long delta is a hitch or a teleport, so it plays at most two steps and
	# does not leave a debt of steps for the next call.
	director.notify_walked(director.step_distance * 4.0)
	_check(director.get_play_count(&"step") == 5, "a 4-step delta plays two steps, not four (%d)" % director.get_play_count(&"step"))
	director.notify_walked(director.step_distance * 0.1)
	_check(director.get_play_count(&"step") == 5, "the dropped steps are not paid back later")
	director.reset_steps()
	director.notify_walked(director.step_distance * 0.9)
	_check(director.get_play_count(&"step") == 5, "reset_steps drops the partial step")

	_check(not director.play_interaction(&"inspect"), "a kind without sound is silent")
	_check(director.play_interaction(&"portal") and director.get_last_cue() == &"door", "a portal sounds like a door")
	_check(director.play_interaction(&"workstation") and director.get_last_cue() == &"sit", "workstation sits")
	_check(director.play_interaction(&"stand") and director.get_last_cue() == &"stand", "stand plays stand")
	_check(director.play_interaction(&"consumable") and director.get_last_cue() == &"use_object", "consumable uses")
	director.play_purchase_result(true)
	_check(director.get_last_cue() == &"purchase", "accepted purchase rings")
	director.play_purchase_result(false)
	_check(director.get_last_cue() == &"ui_error", "refused purchase errors")
	director.queue_free()
	await process_frame


func _test_bindings() -> void:
	var director := _make_director()
	var computer := FakeComputer.new()
	var sawing := FakeSawing.new()
	var avatar := FakeAvatar.new()
	var holder := Control.new()
	for node in [computer, sawing, avatar, holder]:
		root.add_child(node)
	var b1 := Button.new()
	var b2 := CheckButton.new()
	holder.add_child(b1)
	b1.add_child(b2)
	holder.add_child(Label.new())
	await process_frame

	_check(director.bind_computer(computer), "computer bound")
	_check(director.bind_computer(computer), "binding twice is harmless")
	_check(director.bind_sawing(sawing), "sawing bound")
	_check(director.bind_avatar(avatar), "avatar bound")
	_check(not director.bind_computer(RefCounted.new()), "a node without the signals is refused")
	_check(not director.bind_sawing(null), "null refused")
	_check(director.bind_buttons(holder) == 2, "two buttons bound")
	_check(director.get_last_cue() == &"", "binding plays nothing")

	computer.feedback_cue_requested.emit(&"hit")
	_check(director.get_play_count(&"hit") == 1, "computer hit -> hit (once, even bound twice)")
	computer.feedback_cue_requested.emit(&"miss")
	_check(director.get_play_count(&"miss") == 1, "computer miss -> miss")
	computer.attempt_requested.emit(0.5, VibecodingSession.NO_CROSSING)
	_check(director.get_play_count(&"button_press") == 1, "attempt -> button")

	sawing.word_resolved.emit(&"m1", 0, true)
	_check(director.get_play_count(&"saw_cut") == 1, "word hit -> cut")
	sawing.word_resolved.emit(&"m1", 1, false)
	_check(director.get_play_count(&"saw_jam") == 1, "word miss -> jam")
	sawing.meeting_finished.emit(&"m1", 2, 1)
	_check(director.get_play_count(&"saw_victory") == 1, "2 of 3 -> victory")
	sawing.meeting_finished.emit(&"m2", 2, 3)
	_check(director.get_play_count(&"saw_defeat") == 1, "2 of 5 -> defeat")
	director.sawing_result_by_majority = false
	sawing.meeting_finished.emit(&"m3", 3, 0)
	_check(director.get_play_count(&"saw_victory") == 1, "majority off: R1 decides, nothing plays")

	avatar.interaction_triggered.emit(&"desk", &"workstation", avatar)
	_check(director.get_play_count(&"sit") == 1, "avatar sits")
	avatar.interaction_triggered.emit(&"stand", &"stand", avatar)
	_check(director.get_play_count(&"stand") == 1, "avatar stands")
	avatar.interaction_triggered.emit(&"poster", &"inspect", avatar)
	_check(director.get_last_cue() == &"stand", "a kind without sound stays silent")

	b1.pressed.emit()
	b2.pressed.emit()
	_check(director.get_play_count(&"ui_click") == 2, "each button press clicks")

	for node in [computer, sawing, avatar, holder, director]:
		node.queue_free()
	await process_frame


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
		for cue: StringName in AudioCatalog.CUES:
			if not AudioCatalog.GROUPS.has(AudioCatalog.CUES[cue]["group"]):
				continue  # the extra doors live in the sound board, not the playground
			var button: Button = playground.get_cue_button(cue)
			_check(button != null, "playground has a button for %s" % cue)
			if button == null:
				continue
			_check(bounds.encloses(button.get_global_rect()), "%s button inside %s" % [cue, size])
			if size == Vector2(1920, 1080):
				var before: int = director.get_play_count(cue)
				button.pressed.emit()
				_check(director.get_play_count(cue) == before + 1, "%s button plays it" % cue)
		_check(playground.get_log_text() != "", "log shows the last sound")
		frame.queue_free()
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
