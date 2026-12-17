extends Control
## Short story cinematic: one animated low-poly 3D shot per subtitle of a
## CinematicScriptData (#194). Used by intro_cinematic.tscn (S01, #183) and
## aserrador_cinematic.tscn (S04, the tale that unlocks El Aserrador, #184). Same
## technique and look as the ending (ending_sequence.gd): the 3D sets live in a
## SubViewport (a stage script that extends ending_stage.gd), the subtitles and
## the advance hint are a 2D layer on top, a new set fades in from black and
## another shot of the same set is a cut. No particles.
## It only SHOWS the script it receives and reports when it starts and ends; R1
## decides what to do (lock the player, give control in the house, record that
## the scene was seen, #154).
## Public API: game/presentation/cinematics/README.md and
## docs/contracts/presentation_cinematics.md.
##
## Input lock: while is_playing() the view consumes EVERY input event in _input(),
## like the ending; R1 still disables the player controller (Input polling).

## The cinematic began (first frame). Input is consumed from now on.
signal cinematic_started(cinematic_id: StringName)
## A new subtitle and shot are on screen; beat_index counts from 0.
signal beat_changed(beat_index: int)
## The last subtitle and the final fade to black ended. The view stays on a black
## frame and stops consuming input; R1 hides it and hands control back.
signal cinematic_finished(cinematic_id: StringName)
## Emitted once at the end, right before cinematic_finished, when the scene
## unlocks a feature (unlocks_feature, e.g. &"aserrador"). R1 / #154 records the
## unlock; the view decides nothing.
signal unlock_requested(feature_id: StringName)

const EndingSequence := preload("res://game/presentation/cinematics/scripts/ending_sequence.gd")
const HoldSkipHint := preload("res://game/presentation/cinematics/scripts/hold_skip_hint.gd")

enum State { IDLE, PLAYING, FINISHING }

@export_group("Script")
## Id of the script this scene is made for (CinematicScriptData.id). Another id
## still plays, with a warning, because the shots are made for this one.
@export var cinematic_id: StringName = &""
## 3D shot of each subtitle, in order: "set_id:shot". The last subtitle always
## takes the last shot (the end of the story), whatever the number of subtitles.
## # PROVISIONAL (R5: planos de la cinemática)
@export var beat_shots: PackedStringArray = PackedStringArray()
## Feature this cinematic unlocks when it ends (unlock_requested); &"" for none.
@export var unlocks_feature: StringName = &""
## The cinematic plays once: after it finished, play_cinematic() refuses it until
## set_already_played(false). R1 restores the flag from the save with
## set_already_played() (#154 keeps the record per playthrough).
@export var play_once: bool = false

@export_group("Durations")
## Seconds each subtitle stays on screen. # PROVISIONAL (R5: ritmo de la cinemática)
@export var line_seconds: float = 6.0
## Fade-in from black when a new set starts. # PROVISIONAL (R5)
@export var fade_seconds: float = 0.35
## Fade to black after the last subtitle, before cinematic_finished. # PROVISIONAL (R5)
@export var final_fade_seconds: float = 1.0
## Scale the durations so the whole cinematic lasts the script's
## estimated_duration_seconds (when it is > 0). # PROVISIONAL (R5)
@export var fit_to_script_duration: bool = true

@export_group("Advance")
## Enter, Space, Esc and a left click jump to the next subtitle. The GDD does
## not say whether the story cinematics can be advanced.
## # PROVISIONAL (R5: ¿se pueden adelantar las cinemáticas?)
@export var allow_advance: bool = true:
	set(value):
		allow_advance = value
		if is_node_ready():
			_advance_hint.visible = value
## A beat ignores a tap during its first seconds, so a key that was already
## held does not skip it. # PROVISIONAL (R5)
@export var min_seconds_before_advance: float = 0.6
## Holding the advance key this long skips the rest of the story at once
## (the intro, the tale, and any other id played here). The hint fills with a
## lighter color over the same time. 0 disables it.
## # PROVISIONAL (R5)
@export var hold_skip_seconds: float = 1.0
## Still camera, no strong flicker.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_stage.reduce_motion = value

var _state: State = State.IDLE
var _beats: Array[Dictionary] = []
var _beat_index: int = -1
var _beat_elapsed: float = 0.0
var _finish_elapsed: float = 0.0
var _beat_fades: bool = true
var _playing_id: StringName = &""
var _already_played: bool = false
var _protagonist_female := false
var _hold := HoldSkipHint.new()

@onready var _stage: Node3D = %StageWorld
@onready var _subtitle_panel: Control = %SubtitlePanel
@onready var _subtitle: Label = %Subtitle
@onready var _advance_hint: Control = %AdvanceHint
@onready var _fade: ColorRect = %Fade
@onready var _viewport: SubViewport = get_node_or_null("Stage/Viewport") as SubViewport


func _ready() -> void:
	visible = false
	_advance_hint.visible = allow_advance
	_stage.reduce_motion = reduce_motion
	_hold.bind(self)
	_hold.apply_palette(_subtitle_panel, _subtitle)
	_hold.set_fill(0.0)


## Plays the cinematic with `script`: a CinematicScriptData resource (#194) or
## any Object / Dictionary with the same fields (id, subtitles,
## estimated_duration_seconds), read by name without the class. Returns false
## (and does nothing) if it is already playing or the script has no subtitles.
func play_cinematic(script: Variant) -> bool:
	if _state != State.IDLE:
		push_warning("StoryCinematic: play_cinematic() ignored, it is already playing.")
		return false
	if play_once and _already_played:
		push_warning("StoryCinematic: play_cinematic() ignored, this cinematic plays once and was already seen.")
		return false
	var lines := EndingSequence._strings(EndingSequence._field(script, "subtitles", []))
	if _protagonist_female:
		var female := EndingSequence._strings(EndingSequence._field(script, "subtitles_female", []))
		if female.size() == lines.size():
			lines = female
	if lines.is_empty():
		push_warning("StoryCinematic: the script has no subtitles.")
		return false
	if beat_shots.is_empty():
		push_warning("StoryCinematic: beat_shots is empty; nothing to film.")
		return false
	_playing_id = StringName(str(EndingSequence._field(script, "id", "")))
	if _playing_id == &"":
		_playing_id = cinematic_id
	elif cinematic_id != &"" and _playing_id != cinematic_id:
		push_warning("StoryCinematic: this scene is made for %s, got %s." % [cinematic_id, _playing_id])
	var estimated := float(EndingSequence._field(script, "estimated_duration_seconds", 0))
	_beats.clear()
	for i in lines.size():
		var shot := _shot_for(i, lines.size())
		_beats.append({"text": lines[i], "set": shot[0], "shot": shot[1], "seconds": line_seconds})
	var natural := get_total_duration()
	var fade := maxf(final_fade_seconds, 0.0)
	if fit_to_script_duration and estimated > fade and natural > fade:
		var factor := (estimated - fade) / (natural - fade)
		for beat in _beats:
			beat["seconds"] = float(beat["seconds"]) * factor
	if fit_to_script_duration:
		# The fit may squeeze a long line below a readable pace: the floor wins. With the
		# fit off the exported durations are used as set (the tests shrink them).
		for beat in _beats:
			beat["seconds"] = maxf(float(beat["seconds"]), EndingSequence.reading_seconds(String(beat["text"])))
	visible = true
	_set_stage_rendering(true)
	_hold.release()
	_state = State.PLAYING
	_fade.color.a = 1.0
	_enter_beat(0)
	cinematic_started.emit(_playing_id)
	beat_changed.emit(0)
	return true


## True from cinematic_started until cinematic_finished (input is consumed meanwhile).
func is_playing() -> bool:
	return _state != State.IDLE


## Jumps to the next subtitle (what a tap of Enter / Space does when
## allow_advance is on). On the last one it finishes and emits cinematic_finished.
func skip_beat() -> void:
	match _state:
		State.PLAYING:
			_next_beat()
		State.FINISHING:
			_finish()


## True once the cinematic finished (or R1 restored it from the save).
func has_played() -> bool:
	return _already_played


## Restores the "already seen" flag (R1, from the save). With play_once on, a
## seen cinematic does not play again.
func set_already_played(value: bool) -> void:
	_already_played = value


## Index of the subtitle on screen (-1 before the first play).
func get_beat_index() -> int:
	return _beat_index


## Subtitles of the current script.
func get_beat_count() -> int:
	return _beats.size()


## The subtitle on screen.
func get_subtitle_text() -> String:
	return _subtitle.text


## 3D set on screen (&"" when idle).
func get_current_set() -> StringName:
	if _state == State.IDLE or _beat_index < 0:
		return &""
	return _beats[_beat_index]["set"]


## Shot of the 3D set on screen (-1 when idle).
func get_current_shot() -> int:
	if _state == State.IDLE or _beat_index < 0:
		return -1
	return _beats[_beat_index]["shot"]


## Seconds the current script lasts, including the final fade.
func get_total_duration() -> float:
	var total := maxf(final_fade_seconds, 0.0)
	for beat in _beats:
		total += float(beat["seconds"])
	return total


## Same switch as the other R4 scenes: still camera, no strong flicker.
func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled


## Antialiasing and 3D scale of the stage. A SubViewport does not inherit them from the
## main view, so R1 passes the player's graphics options: [param msaa] is a Viewport.MSAA
## level and [param render_scale] goes from 0.5 to 1.0.
func set_render_quality(msaa: int, render_scale: float) -> void:
	if _viewport == null:
		return
	_viewport.msaa_3d = clampi(msaa, Viewport.MSAA_DISABLED, Viewport.MSAA_8X) as Viewport.MSAA
	_viewport.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)


## Injects R3's 3D models (`id -> PackedScene`), like EndingSequence: missing
## prop ids fall back to primitives, while people without a mannequin stay hidden
## and are reported in get_absent_ids(). Ids: get_model_ids(). The view never loads
## models by itself (R1 injects game/world/'s; the playground, the stand-ins).
func set_model_library(models: Dictionary) -> void:
	_stage.set_model_library(models)


## The protagonist's outfit on R3's modular rig (no character creator yet: R1
## passes the player's choice here). Keys: sex ("male" / "female"), top, bottom,
## hair, glasses (0 = none), shoes (0 barefoot, 1 sneakers, 2 dress shoes), skin (1-5),
## optional hair_color / top_color / bottom_color; missing keys keep the default (hoodie, blue jeans, curly
## hair, glasses, sneakers, skin 3). Call it before playing.
func set_protagonist_look(look: Dictionary, avatar_factory: Script = null) -> void:
	# A woman protagonist reads the script's subtitles_female when it has them.
	_protagonist_female = String(look.get("sex", "male")) == "female"
	_stage.set_avatar_factory(avatar_factory)
	_stage.set_protagonist_look(look)


## Model ids the sets of this cinematic know how to use.
func get_model_ids() -> PackedStringArray:
	return _stage.get_model_ids()


## Ids of people in the active set whose mannequin was not injected.
func get_absent_ids() -> PackedStringArray:
	return _stage.get_absent_ids()


func _input(event: InputEvent) -> void:
	if _state == State.IDLE:
		return
	if _hold.is_refocus_click(event):
		get_viewport().set_input_as_handled()
		return
	if allow_advance and HoldSkipHint.is_advance_event(event) and not event.is_echo():
		if event.is_pressed():
			_hold.press()
			if _state == State.FINISHING or _beat_elapsed >= min_seconds_before_advance:
				skip_beat()
		else:
			_hold.release()
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_playing():
		_hold.set_focus_paused(self, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_hold.set_focus_paused(self, false)


func _process(delta: float) -> void:
	_tick_hold_skip(delta)
	match _state:
		State.IDLE:
			pass
		State.PLAYING:
			_beat_elapsed += delta
			_fade.color.a = 1.0 - clampf(_beat_elapsed / fade_seconds, 0.0, 1.0) if _beat_fades else 0.0
			if _beat_elapsed >= float(_beats[_beat_index]["seconds"]):
				_next_beat()
		State.FINISHING:
			_finish_elapsed += delta
			_fade.color.a = clampf(_finish_elapsed / final_fade_seconds, 0.0, 1.0)
			if _finish_elapsed >= final_fade_seconds:
				_finish()


func _next_beat() -> void:
	if _beat_index + 1 < _beats.size():
		_enter_beat(_beat_index + 1)
		beat_changed.emit(_beat_index)
	elif final_fade_seconds > 0.0:
		_state = State.FINISHING
		_finish_elapsed = 0.0
	else:
		_finish()


func _enter_beat(index: int) -> void:
	var new_set: bool = index == 0 or _beats[index]["set"] != _beats[index - 1]["set"]
	_beat_index = index
	_beat_elapsed = 0.0
	var beat := _beats[index]
	_subtitle.text = beat["text"]
	_subtitle_panel.visible = not String(beat["text"]).is_empty()
	_stage.play_set(beat["set"], int(beat["shot"]), float(beat["seconds"]))
	_beat_fades = new_set and fade_seconds > 0.0
	_fade.color.a = 1.0 if _beat_fades else 0.0


func _finish() -> void:
	if _state == State.IDLE:
		return
	_state = State.IDLE
	_hold.release()
	_fade.color.a = 1.0
	_stage.stop()
	_set_stage_rendering(false)
	_already_played = true
	if unlocks_feature != &"":
		unlock_requested.emit(unlocks_feature)
	cinematic_finished.emit(_playing_id)


## The 3D stage renders only while the cinematic plays: a finished one stays on a black
## frame and must not keep updating its SubViewport (T-211, A13-008).
func _set_stage_rendering(on: bool) -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE if on else SubViewport.UPDATE_DISABLED


func _tick_hold_skip(delta: float) -> void:
	if _state == State.IDLE or not allow_advance:
		return
	if _hold.tick(delta, hold_skip_seconds):
		_finish()


## Width of the lighter fill across the whole advance hint, 0 to 1.
func get_hold_fill_ratio() -> float:
	return _hold.get_fill_ratio()


## [set, shot] of subtitle `index` out of `count` (the last one takes the last shot).
func _shot_for(index: int, count: int) -> Array:
	var n := beat_shots.size()
	var entry := beat_shots[n - 1] if index == count - 1 or n == 1 else beat_shots[mini(index, n - 2)]
	var parts := entry.split(":")
	return [StringName(parts[0].strip_edges()), int(parts[1]) if parts.size() > 1 else 0]
