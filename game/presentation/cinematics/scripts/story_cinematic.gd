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
## Enter / Space (ui_confirm, ui_accept) jump to the next subtitle. The GDD does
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
## Holding Enter / Space this long skips the rest of the story at once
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
var _advance_down: bool = false
var _advance_held_for: float = 0.0

@onready var _stage: Node3D = %StageWorld
@onready var _subtitle_panel: Control = %SubtitlePanel
@onready var _subtitle: Label = %Subtitle
@onready var _advance_hint: Control = %AdvanceHint
@onready var _hold_clip: Control = get_node_or_null("%HoldClip")
@onready var _hold_wipe: Control = get_node_or_null("%HoldWipe")
@onready var _hold_fill: Panel = get_node_or_null("%HoldFill") as Panel
@onready var _advance_label: Label = get_node_or_null("%AdvanceHint/LabelMargin/Label") as Label
@onready var _dark_clip: Control = get_node_or_null("%DarkClip")
@onready var _dark_label: Label = get_node_or_null("%LabelDark") as Label
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	visible = false
	_advance_hint.visible = allow_advance
	_stage.reduce_motion = reduce_motion
	_apply_interface_palette()
	_style_hold_fill()
	_set_hold_fill(0.0)


## The interface over the sets (subtitles, advance hint) takes its colors from the
## shared palette at runtime, so a change of the theme reaches it without editing
## the scene. The 3D sets keep their own colors.
func _apply_interface_palette() -> void:
	for panel: Control in [_subtitle_panel, _advance_hint]:
		var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		if box == null:
			continue
		box = box.duplicate() as StyleBoxFlat
		box.bg_color = Color(EndingSequence.Palette.PANEL, box.bg_color.a)
		box.border_color = EndingSequence.Palette.PANEL_BORDER
		# The hold fill is a child of this panel. Padding here would shrink it
		# into an inset bar; the label keeps its own margin.
		if panel == _advance_hint:
			box.content_margin_left = 0
			box.content_margin_top = 0
			box.content_margin_right = 0
			box.content_margin_bottom = 0
		panel.add_theme_stylebox_override(&"panel", box)
	_subtitle.add_theme_color_override(&"font_color", EndingSequence.Palette.TEXT)


## Plays the cinematic with `script`: a CinematicScriptData resource (#194) or
## any Object / Dictionary with the same fields (id, subtitles,
## estimated_duration_seconds), read by name without the class. Returns false
## (and does nothing) if it is already playing or the script has no subtitles.
var _protagonist_female := false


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
	visible = true
	_release_advance()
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
	if allow_advance and _is_advance_key(event) and not event.is_echo():
		if event.is_pressed():
			_advance_down = true
			_advance_held_for = 0.0
			if _state == State.FINISHING or _beat_elapsed >= min_seconds_before_advance:
				skip_beat()
		else:
			_release_advance()
	get_viewport().set_input_as_handled()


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
	_release_advance()
	_fade.color.a = 1.0
	_stage.stop()
	_already_played = true
	if unlocks_feature != &"":
		unlock_requested.emit(unlocks_feature)
	cinematic_finished.emit(_playing_id)


func _tick_hold_skip(delta: float) -> void:
	if not _advance_down or _state == State.IDLE or not allow_advance:
		return
	if hold_skip_seconds <= 0.0:
		return
	_advance_held_for += delta
	_set_hold_fill(_advance_held_for / hold_skip_seconds)
	if _advance_held_for >= hold_skip_seconds:
		_release_advance()
		_finish()


func _release_advance() -> void:
	_advance_down = false
	_advance_held_for = 0.0
	_set_hold_fill(0.0)


## Width of the lighter fill across the whole advance hint, 0 to 1.
func get_hold_fill_ratio() -> float:
	if _hold_clip == null or _hold_wipe == null or _hold_clip.size.x <= 1.0:
		return 0.0
	return clampf(_hold_wipe.size.x / _hold_clip.size.x, 0.0, 1.0)


func _style_hold_fill() -> void:
	var source := _advance_hint.get_theme_stylebox(&"panel") as StyleBoxFlat
	if source == null or _hold_fill == null:
		return
	var box := StyleBoxFlat.new()
	var radius := maxi(source.get_corner_radius(CORNER_TOP_LEFT) - source.border_width_left, 0)
	box.set_corner_radius_all(radius)
	box.bg_color = EndingSequence.Palette.TEXT_MUTED
	_hold_fill.add_theme_stylebox_override(&"panel", box)
	if _dark_label != null:
		_dark_label.add_theme_color_override(&"font_color", Color(source.bg_color.r, source.bg_color.g, source.bg_color.b))


func _set_hold_fill(ratio: float) -> void:
	if _hold_clip == null or _hold_wipe == null or _hold_fill == null:
		return
	var full := _hold_clip.size
	var width := full.x * clampf(ratio, 0.0, 1.0)
	_hold_wipe.position = Vector2.ZERO
	_hold_wipe.size = Vector2(width, full.y)
	_hold_fill.position = Vector2.ZERO
	_hold_fill.size = full
	_hold_wipe.visible = width >= 1.0
	_sync_covered_text(width)


func _sync_covered_text(fill_width: float) -> void:
	if _dark_clip == null or _dark_label == null or _advance_label == null or _hold_clip == null:
		return
	_dark_label.text = _advance_label.text
	_dark_label.position = Vector2.ZERO
	_dark_label.size = _advance_label.size
	var text_origin := _advance_label.global_position.x - _hold_clip.global_position.x
	var covered := clampf(fill_width - text_origin, 0.0, _advance_label.size.x)
	_dark_clip.position = Vector2.ZERO
	_dark_clip.size = Vector2(covered, _advance_label.size.y)


## [set, shot] of subtitle `index` out of `count` (the last one takes the last shot).
func _shot_for(index: int, count: int) -> Array:
	var n := beat_shots.size()
	var entry := beat_shots[n - 1] if index == count - 1 or n == 1 else beat_shots[mini(index, n - 2)]
	var parts := entry.split(":")
	return [StringName(parts[0].strip_edges()), int(parts[1]) if parts.size() > 1 else 0]


func _is_advance_key(event: InputEvent) -> bool:
	for action: StringName in [&"ui_confirm", &"ui_accept"]:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false
