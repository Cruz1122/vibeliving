extends Node
## Plays the game's sounds (#185, #25). It never decides anything: a sound plays only
## when a method below is called or a bound signal arrives (AUD-004), so there is no
## feedback without its cause. R1 instances audio_director.tscn once (no autoload),
## calls bind_* with the scenes it composes and forwards the volume preferences.
## Contract: README.md of this folder (proposed).

const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")

## A cue was played (after the action that caused it). For logs and tests.
signal cue_played(cue: StringName)
## Stopify started, paused, changed or stopped a song (-1 = none). R1 forwards it to
## phone.set_stopify_state(track_index, playing).
signal stopify_state_changed(track_index: int, playing: bool)
## A character started a line (always, subtitles on or off). The characters have no voice
## sounds (removed 2026-12-08): a line is only its subtitle and its duration.
signal line_spoken(speaker: String, text: String, seconds: float)
## Show this subtitle for [param seconds] (only while subtitles are on). Empty text means
## "clear the subtitle" (sent when subtitles are turned off). Connect a subtitle_bar here.
signal subtitle_requested(speaker: String, text: String, seconds: float)

## A vocalization blip of a line sounded (speaker, index of the syllable). For tests.
signal voice_blip_played(speaker: String, index: int)

const SILENT_DB := -60.0
## Footsteps one walk notification may play. A bigger delta is a teleport or a hitch, not
## a run of steps, so the rest of the distance is dropped.
const MAX_STEPS_PER_NOTIFICATION := 2
## Positioned cues share this many players; a new cue past it takes the oldest one.
const POSITIONAL_POOL_SIZE := 8
const POSITIONAL_MAX_DISTANCE := 14.0
## Vocalization blips: the base pitch, how many semitones a speaker or a syllable can move
## it, and the loudness on the Voices bus. # PROVISIONAL (R5: mix)
const BLIP_BASE_HZ := 220.0
const BLIP_RATE := 22050
const BLIP_SECONDS := 0.07
const BLIP_DB := -14.0
const BLIP_SPEAKER_SEMITONES := 8
const BLIP_SYLLABLE_SEMITONES := 4

## Metres walked per footstep. # PROVISIONAL (R5: step length; R1 sends the distance)
@export var step_distance: float = 0.75
## Voices a cue can play at once. # PROVISIONAL (R5: mix)
@export var max_polyphony: int = 4
## On meeting_finished of El Aserrador, play the victory when hits > misses (GDD 1.1.0
## p. 18-19: normal wins with 2 of 3, recovery with 3 of 5). Off: R1 calls
## play_meeting_result with R2's verdict. # PROVISIONAL (R2: who wins a meeting)
@export var sawing_result_by_majority: bool = true
## Seconds of the cross-fade when the place, the stage or the music changes.
## # PROVISIONAL (R5: transitions)
@export var fade_seconds: float = 1.5
## Working employees at which the office sounds fullest (ART-014). # PROVISIONAL (R5)
@export var full_density_employees: int = 12
## Working employees from which a second keyboard layer joins. # PROVISIONAL (R5)
@export var second_keys_layer_from: int = 4
## Keyboard layers with one employee and at full density, in dB over their catalog gain.
## One employee already types 6 dB above the quiet room tone (A17-008).
## # PROVISIONAL (R5: office mix)
@export var keys_quiet_db: float = -2.0
@export var keys_full_db: float = 0.0
## Computer fans with an empty and a full office, in dB over their catalog gain.
@export var fans_quiet_db: float = -4.0
@export var fans_full_db: float = 0.0
## How long a line stays: seconds per chunk of characters, with limits. # PROVISIONAL (R5)
@export var syllable_interval: float = 0.12
@export var chars_per_syllable: int = 6
@export var min_syllables: int = 2
@export var max_syllables: int = 14

var _players: Dictionary[StringName, Array] = {}   # cue -> Array[AudioStreamPlayer]
var _next_variant: Dictionary[StringName, int] = {}
var _play_counts: Dictionary[StringName, int] = {}
var _last_cue: StringName = &""
var _notifications_muted: bool = false
var _walked: float = 0.0

var _place: StringName = &""
var _stage: StringName = &"freelancer"
var _employees: int = 0
var _phone_level: int = 1
var _loop_players: Dictionary[StringName, AudioStreamPlayer] = {}
var _layers: Dictionary[StringName, float] = {}   # ambience layer -> target dB
var _music: StringName = &""                       # music the place / stage asks for
var _night: bool = false                           # 18:00-5:59: places use music_night
var _clock: Object                                 # anything with get_hour() (GameClock)
var _clock_wait: float = 0.0
var _fades: Dictionary[AudioStreamPlayer, Tween] = {}
var _stopify: AudioStreamPlayer
var _song: int = -1
var _song_playing: bool = false

var _positional_pool: Array[AudioStreamPlayer3D] = []
## Start order of each positional player: the steal takes the lowest, so a new cue is
## never the one that gets cut.
var _positional_started: Dictionary[AudioStreamPlayer3D, int] = {}
var _positional_serial: int = 0
var _voice_player: AudioStreamPlayer
var _blip_streams: Dictionary[int, AudioStreamWAV] = {}
var _blip_speaker: String = ""
var _blips_left: int = 0
var _blip_index: int = 0
var _blip_clock: float = 0.0
var _blips_played: int = 0

var _subtitles_enabled: bool = true
var _sawing: WeakRef
var _saw_key: String = ""


func _exit_tree() -> void:
	for tween: Tween in _fades.values():
		if is_instance_valid(tween):
			tween.kill()
	_fades.clear()
	# Release playbacks before the AudioServer tears down; an active playback can
	# outlive the scene and the headless validator reports its stream as leaked.
	for list: Array in _players.values():
		_release_players(list)
	for player: AudioStreamPlayer in _loop_players.values():
		_release_player(player)
	_release_player(_stopify)
	_release_player(_voice_player)
	for player: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null


func _release_players(list: Array) -> void:
	for player: AudioStreamPlayer in list:
		_release_player(player)


func _release_player(player: AudioStreamPlayer) -> void:
	if is_instance_valid(player):
		player.stop()
		player.stream = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # clicks in the pause menu still sound
	AudioBuses.ensure_buses()
	for cue: StringName in AudioCatalog.CUES:
		var entry: Dictionary = AudioCatalog.CUES[cue]
		var list: Array = []
		for path in AudioCatalog.cue_paths(cue):
			var player := AudioStreamPlayer.new()
			player.name = "%s_%d" % [cue, list.size() + 1]
			player.stream = load(path)
			player.bus = entry["bus"]
			player.volume_db = entry["gain_db"]
			player.max_polyphony = max_polyphony
			add_child(player)
			list.append(player)
		_players[cue] = list
		_next_variant[cue] = 0
		_play_counts[cue] = 0
	_stopify = AudioStreamPlayer.new()
	_stopify.name = "Stopify"
	_stopify.bus = &"Music"
	add_child(_stopify)
	_stopify.finished.connect(_on_song_finished)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "Voice"
	_voice_player.bus = &"Voices"
	_voice_player.volume_db = BLIP_DB
	_voice_player.max_polyphony = max_polyphony
	add_child(_voice_player)


## Back in the tree after being taken out (R1 re-parenting it): the loops that were
## skipped while outside start again.
func _enter_tree() -> void:
	if is_node_ready():
		_refresh_soundscape.call_deferred()


func _process(delta: float) -> void:
	_poll_sawing()
	_process_blips(delta)
	_poll_clock(delta)


# ---------------------------------------------------------------- lines and subtitles

## [param speaker] says [param text]: line_spoken and, if subtitles are on and
## [param show_subtitle], subtitle_requested. A non-empty line also plays one short
## stylized blip per syllable on the Voices bus for as long as the line lasts (AST-041);
## the blips are generated, there is no voice file. Returns the seconds the line lasts
## (longer text, longer line).
func speak(speaker: String, text: String, show_subtitle: bool = true) -> float:
	if speaker.strip_edges().is_empty():
		push_warning("AudioDirector: a line without speaker is ignored.")
		return 0.0
	var count: int = clampi(ceili(text.length() / float(maxi(chars_per_syllable, 1))), min_syllables, max_syllables)
	var seconds: float = count * syllable_interval + 0.2
	line_spoken.emit(speaker, text, seconds)
	if show_subtitle and _subtitles_enabled:
		subtitle_requested.emit(speaker, text, seconds)
	stop_voices()
	if not text.strip_edges().is_empty():
		_blip_speaker = speaker
		_blips_left = count
		_blip_index = 0
		_blip_clock = 0.0
	return seconds


## Subtitles on or off (options of #177; R1 forwards subtitles_change_requested). Off
## clears the subtitle on screen.
func set_subtitles_enabled(enabled: bool) -> void:
	_subtitles_enabled = enabled
	if not enabled:
		subtitle_requested.emit("", "", 0.0)


func is_subtitles_enabled() -> bool:
	return _subtitles_enabled


## Silences the vocalization of the line that is playing (a new line, a skipped cinematic).
func stop_voices() -> void:
	_blips_left = 0
	if is_instance_valid(_voice_player):
		_voice_player.stop()


## Syllable blips still to play for the current line (tests).
func get_pending_blips() -> int:
	return _blips_left


## Blips played since the scene started (tests).
func get_blip_count() -> int:
	return _blips_played


func _process_blips(delta: float) -> void:
	if _blips_left <= 0:
		return
	_blip_clock -= delta
	if _blip_clock > 0.0:
		return
	_blip_clock += maxf(syllable_interval, 0.02)
	_play_blip(_blip_speaker, _blip_index)
	_blip_index += 1
	_blips_left -= 1


func _play_blip(speaker: String, index: int) -> void:
	if not is_inside_tree() or not is_instance_valid(_voice_player):
		return
	# The same speaker keeps a pitch of their own; syllables wander a few semitones around it.
	var semitones: int = (hash(speaker) & 0x7fffffff) % (BLIP_SPEAKER_SEMITONES + 1)
	semitones += ((index * 7) % (BLIP_SYLLABLE_SEMITONES * 2 + 1)) - BLIP_SYLLABLE_SEMITONES
	_voice_player.stream = _blip_stream(semitones)
	_voice_player.play()
	_blips_played += 1
	voice_blip_played.emit(speaker, index)


## A short decaying triangle wave, cached per semitone. Procedural so the game ships no
## voice recording (and no licence to track).
func _blip_stream(semitones: int) -> AudioStreamWAV:
	if _blip_streams.has(semitones):
		return _blip_streams[semitones]
	var hz: float = BLIP_BASE_HZ * pow(2.0, semitones / 12.0)
	var samples: int = int(BLIP_RATE * BLIP_SECONDS)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var phase: float = fposmod(hz * i / BLIP_RATE, 1.0)
		var triangle: float = 4.0 * absf(phase - 0.5) - 1.0
		var envelope: float = minf(i / 80.0, 1.0) * (1.0 - float(i) / samples)
		data.encode_s16(i * 2, int(triangle * envelope * 0.6 * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = BLIP_RATE
	stream.stereo = false
	stream.data = data
	_blip_streams[semitones] = stream
	return stream


## El Aserrador has no "line started" signal: watch its read-only state (bound by
## bind_sawing). A new line, the answer and the reaction are reported with line_spoken;
## the screen shows its own subtitles.
func _poll_sawing() -> void:
	var node: Object = _sawing.get_ref() if _sawing != null else null
	if node == null:
		return
	var phase: String = node.call(&"get_phase_name")
	var speaker: String = node.call(&"get_active_speaker")
	var key: String = "%s|%d|%s" % [phase, node.call(&"get_line_index"), speaker]
	if key == _saw_key:
		return
	_saw_key = key
	if speaker.is_empty():
		return
	if phase == "speak":
		speak(speaker, str(node.call(&"get_subtitle_text")) if node.has_method(&"get_subtitle_text") else "", false)
	elif phase == "feedback":
		var text: String = ""
		if speaker == AudioCatalog.PLAYER_SPEAKER and node.has_method(&"get_reaction_text"):
			text = str(node.call(&"get_reaction_text"))
		elif node.has_method(&"get_interlocutor_reaction_text"):
			text = str(node.call(&"get_interlocutor_reaction_text"))
		elif node.has_method(&"get_subtitle_text"):
			text = str(node.call(&"get_subtitle_text"))
		speak(speaker, text, false)


# ---------------------------------------------------------------- sound effects

## Plays [param cue]. False (and nothing plays) for an unknown cue, or for the Crews
## notification while notifications are muted.
func play_cue(cue: StringName, world_position: Variant = null) -> bool:
	if not _players.has(cue):
		push_warning("AudioDirector: unknown cue '%s'." % cue)
		return false
	if cue == &"notification" and _notifications_muted:
		return false
	if not is_inside_tree():
		return false  # Out of the tree (e.g. R1 is freeing the scene): nothing can sound.
	var list: Array = _players[cue]
	var index: int = _next_variant[cue]
	_next_variant[cue] = (index + 1) % list.size()
	var player := list[index] as AudioStreamPlayer
	if world_position is Vector3:
		var spatial: AudioStreamPlayer3D = _next_positional_player()
		spatial.stream = player.stream
		spatial.bus = player.bus
		spatial.volume_db = player.volume_db
		spatial.global_position = world_position
		spatial.play()
	else:
		player.play()
	_play_counts[cue] += 1
	_last_cue = cue
	cue_played.emit(cue)
	return true


## A free player from the positional pool, or the oldest one when all are busy. The pool
## grows up to POSITIONAL_POOL_SIZE and is then reused, so a burst of positioned cues
## never allocates a node per cue (A17-005).
func _next_positional_player() -> AudioStreamPlayer3D:
	for player: AudioStreamPlayer3D in _positional_pool:
		if not player.playing:
			return _mark_positional_start(player)
	if _positional_pool.size() < POSITIONAL_POOL_SIZE:
		var created := AudioStreamPlayer3D.new()
		created.name = "Positional_%d" % (_positional_pool.size() + 1)
		created.max_distance = POSITIONAL_MAX_DISTANCE
		add_child(created)
		_positional_pool.append(created)
		return _mark_positional_start(created)
	var oldest: AudioStreamPlayer3D = _positional_pool[0]
	for player: AudioStreamPlayer3D in _positional_pool:
		if _positional_started.get(player, 0) < _positional_started.get(oldest, 0):
			oldest = player
	return _mark_positional_start(oldest)


func _mark_positional_start(player: AudioStreamPlayer3D) -> AudioStreamPlayer3D:
	_positional_serial += 1
	_positional_started[player] = _positional_serial
	return player


## Players in the positional pool (tests).
func get_positional_pool_size() -> int:
	return _positional_pool.size()


func has_cue(cue: StringName) -> bool:
	return AudioCatalog.CUES.has(cue)


## Every known cue, in catalog order.
func get_cue_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(AudioCatalog.CUES.keys())
	return out


## Bus a cue plays on (&"" if unknown).
func get_cue_bus(cue: StringName) -> StringName:
	return AudioCatalog.CUES[cue]["bus"] if AudioCatalog.CUES.has(cue) else &""


## The players of a cue (one per variant). Read-only use (tests).
func get_cue_players(cue: StringName) -> Array:
	return _players.get(cue, []).duplicate()


## Times a cue played since the scene started (tests, playground).
func get_play_count(cue: StringName) -> int:
	return _play_counts.get(cue, 0)


func get_last_cue() -> StringName:
	return _last_cue


## Crews notifications off (the phone's mute, decided by R1/R2). Other sounds go on.
func set_notifications_muted(muted: bool) -> void:
	_notifications_muted = muted


func is_notifications_muted() -> bool:
	return _notifications_muted


## R1 sends the distance the avatar walked since the last call (metres, >= 0). A step
## sounds each step_distance metres. Standing still or a jump without moving: silence.
func notify_walked(distance: float) -> void:
	if is_nan(distance) or distance <= 0.0 or step_distance <= 0.0:
		return
	_walked += distance
	var steps: int = 0
	while _walked >= step_distance and steps < MAX_STEPS_PER_NOTIFICATION:
		_walked -= step_distance
		play_cue(&"step")
		steps += 1
	if _walked >= step_distance:
		_walked = fmod(_walked, step_distance)   # a hitch or a teleport is not a run of steps


## Forgets the partial step (after a teleport, a door or sitting down).
func reset_steps() -> void:
	_walked = 0.0


## The avatar used something of [param interaction_kind] (#44). Sits for workstations and
## seats, the use sound for objects. Kinds without a sound: false, silence.
func play_interaction(interaction_kind: StringName) -> bool:
	if not AudioCatalog.INTERACTION_CUES.has(interaction_kind):
		return false
	return play_cue(AudioCatalog.INTERACTION_CUES[interaction_kind])


## A purchase was answered by R2: the register when accepted, the error notice when not.
## Call it with shop.show_purchase_result, never on the purchase_requested intent.
func play_purchase_result(accepted: bool) -> bool:
	return play_cue(&"purchase" if accepted else &"ui_error")


## El Aserrador meeting result decided by R2.
func play_meeting_result(won: bool) -> bool:
	return play_cue(&"saw_victory" if won else &"saw_defeat")


# ---------------------------------------------------------------- ambience and music (#186)

## Where the player is (ids of AudioCatalog.PLACES: home, street, parking, office, d2,
## ntronix; R1 sends them, # PROVISIONAL). &"" silences the soundscape (menus).
## Unknown id: warning, false, nothing changes.
func set_place(place_id: StringName) -> bool:
	if place_id != &"" and not AudioCatalog.PLACES.has(place_id):
		push_warning("AudioDirector: unknown place '%s'." % place_id)
		return false
	_place = place_id
	_refresh_soundscape()
	return true


## Seconds between two reads of the followed clock (follow_clock).
const CLOCK_POLL_SECONDS := 1.0


## True from 18:00 to 5:59, the hours the places play their night music.
static func is_night_hour(hour: int) -> bool:
	return hour >= 18 or hour < 6


## Hour of the game (0-23): home and street switch between their day and night music.
## Returns true when that changed the time of day.
func set_time_of_day(hour: int) -> bool:
	var night := is_night_hour(hour)
	if night == _night:
		return false
	_night = night
	_refresh_soundscape()
	return true


## Reads the hour from [param clock] (anything with get_hour(), the GameClock) every
## CLOCK_POLL_SECONDS. Dormir moves the clock to the morning without hour_changed, so
## the director keeps up with it by itself. null stops following.
func follow_clock(clock: Object) -> void:
	_clock = clock
	_clock_wait = 0.0
	if clock != null and clock.has_method(&"get_hour"):
		set_time_of_day(int(clock.call(&"get_hour")))


func _poll_clock(delta: float) -> void:
	if _clock == null:
		return
	if not is_instance_valid(_clock):
		_clock = null
		return
	_clock_wait -= delta
	if _clock_wait > 0.0:
		return
	_clock_wait = CLOCK_POLL_SECONDS
	set_time_of_day(int(_clock.call(&"get_hour")))


## Stage of the run: freelancer, startup, enterprise, or ending for the final sequence.
func set_stage(stage_id: StringName) -> bool:
	if not AudioCatalog.STAGES.has(stage_id):
		push_warning("AudioDirector: unknown stage '%s'." % stage_id)
		return false
	_stage = stage_id
	_refresh_soundscape()
	return true


## Employees working right now (R2 counts them). The office ambience gets denser with
## them: louder keyboards, a second keyboard layer and more computer fans.
func set_working_employees(count: int) -> void:
	_employees = maxi(count, 0)
	_refresh_soundscape()


func get_place() -> StringName:
	return _place


func get_stage() -> StringName:
	return _stage


func get_working_employees() -> int:
	return _employees


## 0.0 (nobody working) to 1.0 (full_density_employees or more).
func get_office_density() -> float:
	if full_density_employees <= 0:
		return 1.0 if _employees > 0 else 0.0
	return clampf(float(_employees) / full_density_employees, 0.0, 1.0)


## Ambience loops on now, sorted.
func get_active_layers() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_layers.keys())
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## Target volume of an ambience layer in dB (SILENT_DB when off).
func get_layer_db(layer_id: StringName) -> float:
	return _layers.get(layer_id, SILENT_DB)


## Music the place and stage ask for (&"" none). It yields while Stopify plays.
func get_current_music() -> StringName:
	return _music


## True while a Stopify song covers the place music.
func is_music_yielding() -> bool:
	return _song_playing


## The player of a loop (created on first use). Read-only use (tests).
func get_loop_player(loop_id: StringName) -> AudioStreamPlayer:
	return _loop_player(loop_id)


## Phone level (1 = basic). Better phones list the extra songs that exist.
## # PROVISIONAL (R5: which level unlocks which song)
func set_phone_level(level: int) -> void:
	_phone_level = maxi(level, 1)
	if _song >= get_stopify_titles().size():
		stop_stopify()


## Titles Stopify lists with the current phone; R1 passes them to phone.set_stopify_tracks.
func get_stopify_titles() -> PackedStringArray:
	var out := PackedStringArray()
	for song in AudioCatalog.SONGS:
		if song["min_phone_level"] <= _phone_level:
			out.append(song["title"])
	return out


## Plays song [param track_index] of get_stopify_titles(); the same song while paused
## resumes it. Out of range: warning, false.
func play_stopify(track_index: int) -> bool:
	if track_index < 0 or track_index >= get_stopify_titles().size():
		push_warning("AudioDirector: Stopify track %d is not available." % track_index)
		return false
	if track_index == _song and _song_playing and not _stopify.stream_paused:
		return true   # already playing it: keep the position instead of restarting
	if track_index == _song and _stopify.stream_paused:
		_stopify.stream_paused = false
	else:
		_stopify.stream_paused = false
		_stopify.stream = load(AudioCatalog.ASSETS_DIR + AudioCatalog.SONGS[track_index]["file"])
		_play(_stopify)
	_song = track_index
	_song_playing = true
	_apply_music()
	stopify_state_changed.emit(_song, true)
	return true


## Pauses the song; the place music comes back.
func pause_stopify() -> void:
	if not _song_playing:
		return
	_stopify.stream_paused = true
	_song_playing = false
	_apply_music()
	stopify_state_changed.emit(_song, false)


func stop_stopify() -> void:
	_stopify.stop()
	_stopify.stream_paused = false
	var had_song: bool = _song >= 0
	_song = -1
	_song_playing = false
	_apply_music()
	if had_song:
		stopify_state_changed.emit(-1, false)


## {track, playing, titles}.
func get_stopify_state() -> Dictionary:
	return {"track": _song, "playing": _song_playing, "titles": get_stopify_titles()}


func _on_song_finished() -> void:
	var count: int = get_stopify_titles().size()
	if _song_playing and count > 0:
		play_stopify((_song + 1) % count)


func _refresh_soundscape() -> void:
	var layers: Dictionary[StringName, float] = {}
	var music: StringName = &""
	if _stage == &"ending":
		var ending: Dictionary = AudioCatalog.STAGES[&"ending"]
		for id: StringName in ending["ambience"]:
			layers[id] = _gain(id)
		music = ending["music"]
	elif AudioCatalog.PLACES.has(_place):
		var place: Dictionary = AudioCatalog.PLACES[_place]
		var stage: Dictionary = AudioCatalog.STAGES[_stage]
		for id: StringName in place["ambience"]:
			layers[id] = _gain(id)
		if _place == &"office":
			music = stage.get("office_music", &"")
		else:
			music = place.get("music_night", place["music"]) if _night else place["music"]
		if place["office"]:
			for id: StringName in stage.get("office_ambience", []):
				layers[id] = _gain(id)
			var density: float = get_office_density()
			if _employees >= 1:  # quiet room tone alone until someone starts typing
				layers[&"amb_office_active"] = _gain(&"amb_office_active") + lerpf(keys_quiet_db, keys_full_db, density)
			if _employees >= second_keys_layer_from:
				layers[&"amb_keys_b"] = _gain(&"amb_keys_b") + lerpf(keys_quiet_db, keys_full_db, density)
			if layers.has(&"amb_fan"):
				layers[&"amb_fan"] = _gain(&"amb_fan") + lerpf(fans_quiet_db, fans_full_db, density)
	for id: StringName in _layers:
		if not layers.has(id):
			_fade(_loop_player(id), SILENT_DB, false)
	for id: StringName in layers:
		_fade(_loop_player(id), layers[id], true)
	_layers = layers
	_music = music
	_apply_music()


func _apply_music() -> void:
	for id: StringName in AudioCatalog.LOOPS:
		if AudioCatalog.LOOPS[id]["bus"] != &"Music":
			continue
		var wanted: bool = id == _music and not _song_playing
		if wanted:
			_fade(_loop_player(id), _gain(id), true)
		elif _loop_players.has(id) and _loop_players[id].playing:
			_fade(_loop_players[id], SILENT_DB, false)


func _gain(loop_id: StringName) -> float:
	return AudioCatalog.LOOPS[loop_id]["gain_db"]


func _loop_player(loop_id: StringName) -> AudioStreamPlayer:
	if _loop_players.has(loop_id):
		return _loop_players[loop_id]
	if not AudioCatalog.LOOPS.has(loop_id):
		return null
	var entry: Dictionary = AudioCatalog.LOOPS[loop_id]
	var player := AudioStreamPlayer.new()
	player.name = String(loop_id)
	player.stream = load(AudioCatalog.ASSETS_DIR + entry["file"])
	player.bus = entry["bus"]
	player.volume_db = SILENT_DB
	add_child(player)
	_loop_players[loop_id] = player
	return player


## Starts [param player] only while it is inside the tree. R1 may still call set_place
## while it frees the scene (a room's body_exited fires after this node left the
## tree), and play() there logs "Playback can only happen when a node is inside the
## scene tree". The state is kept; _enter_tree resumes the loops if it comes back.
func _play(player: AudioStreamPlayer) -> bool:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return false
	player.play()
	return true


## Fades [param player] to [param target_db]; keep = false fades out and stops it.
func _fade(player: AudioStreamPlayer, target_db: float, keep: bool) -> void:
	if player == null:
		return
	if _fades.has(player):
		_fades[player].kill()
		_fades.erase(player)
	var instant: bool = fade_seconds <= 0.0 or not is_inside_tree()
	if keep and not player.playing:
		player.volume_db = target_db if instant else SILENT_DB
		_play(player)
	if instant:
		player.volume_db = target_db if keep else SILENT_DB
		if not keep:
			player.stop()
		return
	var tween: Tween = player.create_tween()
	tween.tween_property(player, "volume_db", target_db if keep else SILENT_DB, fade_seconds)
	if not keep:
		tween.tween_callback(player.stop)
	_fades[player] = tween
	# A finished fade drops its entry. A newer fade kills this tween first, so `finished` never
	# fires for a replaced one and cannot erase the newer entry.
	tween.finished.connect(_drop_fade.bind(player), CONNECT_ONE_SHOT)


func _drop_fade(player: AudioStreamPlayer) -> void:
	_fades.erase(player)


# ---------------------------------------------------------------- volumes (stub of #153)

## Linear 0.0-1.0 per channel: master, music, ambience, sfx, crews, voices. Returns the
## channels applied. Unknown channels and NaN are skipped with a warning.
func apply_volumes(volumes: Dictionary) -> int:
	var applied: int = 0
	for channel in volumes:
		if AudioBuses.set_channel_volume(StringName(channel), float(volumes[channel])):
			applied += 1
	return applied


## Same as one entry of apply_volumes. Connect options_menu.volume_change_requested here.
func set_channel_volume(channel: StringName, value: float) -> bool:
	return AudioBuses.set_channel_volume(channel, value)


func get_channel_volume(channel: StringName) -> float:
	return AudioBuses.get_channel_volume(channel)


# ---------------------------------------------------------------- binding (duck typing)

## Computer screen (#141): feedback_cue_requested(&"hit"/&"miss") plays it and
## attempt_requested plays the button. False when the node has neither signal.
func bind_computer(node: Object) -> bool:
	var bound: bool = _connect(node, &"feedback_cue_requested", _on_computer_cue)
	return _connect(node, &"attempt_requested", _on_attempt) or bound


## El Aserrador (#180): word_resolved plays the cut or the jam; meeting_finished plays the
## result when sawing_result_by_majority is on.
func bind_sawing(node: Object) -> bool:
	if node != null and node.has_method(&"get_phase_name") and node.has_method(&"get_active_speaker") \
			and node.has_method(&"get_line_index"):
		_sawing = weakref(node)
		_saw_key = ""
	var bound: bool = _connect(node, &"word_resolved", _on_word_resolved)
	return _connect(node, &"meeting_finished", _on_meeting_finished) or bound


## FPS controller (#44): interaction_triggered plays play_interaction(kind).
func bind_avatar(node: Object) -> bool:
	return _connect(node, &"interaction_triggered", _on_interaction)


## Phone (#16): stopify_play_requested plays the song and stopify_pause_requested pauses
## it. R1 still sends the titles and forwards stopify_state_changed to the phone.
func bind_phone(node: Object) -> bool:
	var bound: bool = _connect(node, &"stopify_play_requested", play_stopify)
	return _connect(node, &"stopify_pause_requested", pause_stopify) or bound


## Every BaseButton under [param root] (included) clicks when pressed. Returns how many
## were bound. Buttons added later need another call.
func bind_buttons(root: Node) -> int:
	var count: int = 0
	if root == null:
		return 0
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is BaseButton and _connect(node, &"pressed", _on_button_pressed):
			count += 1
		pending.append_array(node.get_children())
	return count


func _connect(node: Object, signal_name: StringName, callable: Callable) -> bool:
	if node == null or not node.has_signal(signal_name):
		return false
	if not node.is_connected(signal_name, callable):
		node.connect(signal_name, callable)
	return true


func _on_computer_cue(cue: StringName) -> void:
	play_cue(cue)


func _on_attempt(_indicator_position: float, _crossing_index: int = 0) -> void:
	play_cue(&"button_press")


func _on_word_resolved(_meeting_id: StringName, _line_index: int, hit: bool) -> void:
	play_cue(&"saw_cut" if hit else &"saw_jam")


func _on_meeting_finished(_meeting_id: StringName, hits: int, misses: int) -> void:
	if sawing_result_by_majority:
		play_meeting_result(hits > misses)


func _on_interaction(_interactable_id: StringName, interaction_kind: StringName, _target: Node) -> void:
	play_interaction(interaction_kind)


func _on_button_pressed() -> void:
	play_cue(&"ui_click")
