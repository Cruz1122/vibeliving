extends Control
## Ending sequence (#139): S10 fictional Admiria newscast -> S11 montage from the
## stalled office to the protagonist working at D2 -> credits. Every moment is an
## animated low-poly 3D set (scripts/ending_stage.gd, same style as the title-menu
## room) in its own SubViewport; the texts are a 2D layer on top.
## Every beat has a subtitle. It only SHOWS the script it receives and reports
## when it starts and ends; R1 decides what to do (lock the player, return to the
## title menu, mark the save as finished).
## Public API: game/presentation/cinematics/README.md and
## docs/contracts/presentation_cinematics.md.
##
## Input lock: while is_playing() the view consumes EVERY input event in _input()
## (keys, mouse, gamepad), so nothing reaches the GUI below or _unhandled_input()
## of the world. Godot delivers _input() to the last nodes in the tree first, so R1
## mounts this scene last in PresentationMount. Code that polls the Input singleton
## (Input.is_action_pressed) is NOT stopped by this: R1 disables the player
## controller between ending_started and ending_finished.

## The sequence began (first frame of the news). Input is consumed from now on.
signal ending_started()
## The last credits beat and the final fade to black ended. The view stays on a
## black frame and stops consuming input; R1 returns to the title menu.
signal ending_finished()
## A new beat is on screen. screen_id is &"news", &"montage" or &"credits";
## beat_index counts from 0 across the whole sequence.
signal beat_changed(screen_id: StringName, beat_index: int)

const SCREEN_NEWS := &"news"
const SCREEN_MONTAGE := &"montage"
const SCREEN_CREDITS := &"credits"

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const HoldSkipHint := preload("res://game/presentation/cinematics/scripts/hold_skip_hint.gd")
## Reading pace of a subtitle: every beat lasts at least [constant MIN_BEAT_SECONDS] and
## its characters over [constant READING_CHARS_PER_SECOND] seconds (T-331, A13-011).
const MIN_BEAT_SECONDS: float = 3.0
const READING_CHARS_PER_SECOND: float = 14.0

enum State { IDLE, PLAYING, FINISHING }

@export_group("Durations")
## Seconds each news line stays on screen. # PROVISIONAL (R5: ritmo de la noticia)
@export var news_line_seconds: float = 6.0
## Seconds each montage still stays on screen. # PROVISIONAL (R5: ritmo del montaje, NAR-014)
@export var montage_line_seconds: float = 6.5
## Seconds the credits stay on screen. # PROVISIONAL (R5: duración de los créditos)
@export var credits_seconds: float = 14.0
## Fade-in from black at the start of every beat. # PROVISIONAL (R5)
@export var fade_seconds: float = 0.35
## The first shot rises slowly out of the black the title card left.
@export var opening_fade_seconds: float = 1.4
## Fade to black after the credits, before ending_finished. # PROVISIONAL (R5)
@export var final_fade_seconds: float = 1.0
## Scale the durations above so the whole sequence lasts the script's
## estimated_duration_seconds (when it is > 0). # PROVISIONAL (R5)
@export var fit_to_script_duration: bool = true

@export_group("Advance")
## Enter, Space, Esc and a left click jump to the next beat. Neither the GDD
## nor the requirements say whether the ending can be advanced.
## # PROVISIONAL (R5: ¿se puede adelantar la secuencia final?)
@export var allow_advance: bool = true:
	set(value):
		allow_advance = value
		if is_node_ready():
			_advance_hint.visible = value
## A beat ignores a tap during its first seconds, so a key that was already
## held in the game does not skip the news. # PROVISIONAL (R5)
@export var min_seconds_before_advance: float = 0.6
## Holding the advance key this long jumps to the credits (and, on the credits, ends the
## sequence). The hint fills with a lighter color over the same time. 0 disables it.
## # PROVISIONAL (R5)
@export var hold_skip_seconds: float = 1.0

@export_group("Montage")
## 3D set for each montage line, in order. The LAST montage line always uses the
## last set (the protagonist behind the D2 register), whatever the number of
## lines. Ids: see ending_stage.gd SETS. # PROVISIONAL (R5: planos del montaje, NAR-014)
@export var montage_stills: Array[StringName] = [
	&"office_error", &"office_no_code", &"building_silent", &"d2_storefront", &"d2_register",
]
## Ticker speed on the news screen, in pixels per second.
@export var ticker_speed: float = 140.0
## Still camera, no strong flicker, static ticker.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_stage.reduce_motion = value
			_credits_title.reduce_motion = value

var _state: State = State.IDLE
var _beats: Array[Dictionary] = []
var _beat_index: int = -1
var _beat_elapsed: float = 0.0
var _finish_elapsed: float = 0.0
var _ticker_offset: float = 0.0
var _beat_fades: bool = true
var _hold := HoldSkipHint.new()

@onready var _news_screen: Control = %NewsScreen
@onready var _montage_screen: Control = %MontageScreen
@onready var _credits_screen: Control = %CreditsScreen
@onready var _stage: Node3D = %StageWorld
@onready var _headline: Label = %Headline
@onready var _ticker_label: Label = %TickerLabel
@onready var _location_chip: Control = %LocationChip
@onready var _location_label: Label = %LocationLabel
@onready var _credits_list: VBoxContainer = %CreditsList
## The game's logo (the title menu's TitleLogo) over the credits.
@onready var _credits_title: Control = %CreditsTitle
@onready var _subtitle_panel: Control = %SubtitlePanel
@onready var _subtitle: Label = %Subtitle
@onready var _advance_hint: Control = %AdvanceHint
@onready var _fade: ColorRect = %Fade
@onready var _viewport: SubViewport = get_node_or_null("Stage/Viewport") as SubViewport


func _ready() -> void:
	visible = false
	_advance_hint.visible = allow_advance
	_stage.reduce_motion = reduce_motion
	_credits_title.reduce_motion = reduce_motion
	_hold.bind(self)
	_hold.apply_palette(_subtitle_panel, _subtitle)
	_hold.set_fill(0.0)
	_show_screen(&"")


## Plays the whole ending with `script`: an EndingScriptData resource (#148) or
## any Object / Dictionary with the same fields (news_headline, news_lines,
## montage_lines, epilogue_location, credits_entries [{area, handle, role}],
## disclaimer, estimated_duration_seconds). The fields are read by name; the
## class is not needed. Returns false (and does nothing) if a sequence is already
## playing or the script has no news_headline.
func play_ending(script: Variant) -> bool:
	if _state != State.IDLE:
		push_warning("EndingSequence: play_ending() ignored, the ending is already playing.")
		return false
	var headline := str(_field(script, "news_headline", "")).strip_edges()
	if headline.is_empty():
		push_warning("EndingSequence: the ending script has no news_headline.")
		return false
	var news_lines := _strings(_field(script, "news_lines", []))
	var montage_lines := _strings(_field(script, "montage_lines", []))
	var location := str(_field(script, "epilogue_location", "")).strip_edges()
	var disclaimer := str(_field(script, "disclaimer", "")).strip_edges()
	var credits: Variant = _field(script, "credits_entries", [])
	var estimated := float(_field(script, "estimated_duration_seconds", 0))
	if news_lines.is_empty():
		news_lines.append(headline)
	if montage_lines.is_empty():
		push_warning("EndingSequence: the ending script has no montage_lines; the montage is skipped.")

	_beats.clear()
	for i in news_lines.size():
		# News shots: 0 the firing (stamp), 1 the bubble bursting, 2+ the crash. A
		# single news line gets the bursting shot so the chart still collapses.
		var shot := 1 if news_lines.size() == 1 else mini(i, 2)
		_beats.append({"screen": SCREEN_NEWS, "text": news_lines[i], "still": &"news_studio", "shot": shot,
			"seconds": news_line_seconds})
	for i in montage_lines.size():
		_beats.append({"screen": SCREEN_MONTAGE, "text": montage_lines[i],
			"still": _still_for(i, montage_lines.size()), "shot": 0, "seconds": montage_line_seconds})
	_beats.append({"screen": SCREEN_CREDITS, "text": disclaimer, "still": &"credits_night", "shot": 0,
		"seconds": credits_seconds})
	var natural := get_total_duration()
	if fit_to_script_duration and estimated > 0.0 and natural > 0.0:
		var factor := (estimated - maxf(final_fade_seconds, 0.0)) / (natural - maxf(final_fade_seconds, 0.0))
		if factor > 0.0:
			for beat in _beats:
				beat["seconds"] = float(beat["seconds"]) * factor
	if fit_to_script_duration:
		# The fit may squeeze a long line below a readable pace: the floor wins. With the
		# fit off the exported durations are used as set (the tests shrink them).
		for beat in _beats:
			beat["seconds"] = maxf(float(beat["seconds"]), reading_seconds(String(beat["text"])))

	_headline.text = headline
	_ticker_label.text = ("ÚLTIMA HORA  •  %s  •  " % headline.to_upper()).repeat(2)
	_ticker_offset = 0.0
	_location_label.text = location
	_stage.location_label = location if not location.is_empty() else "D2"
	_fill_credits(credits)

	visible = true
	_set_stage_rendering(true)
	_hold.release()
	_state = State.PLAYING
	_fade.color.a = 1.0
	_enter_beat(0)
	ending_started.emit()
	beat_changed.emit(_beats[0]["screen"], 0)
	return true


## True from ending_started until ending_finished (input is consumed meanwhile).
func is_playing() -> bool:
	return _state != State.IDLE


## Jumps to the next beat (what Enter / Space do when allow_advance is on).
## On the last beat it finishes the sequence and emits ending_finished.
func skip_beat() -> void:
	match _state:
		State.PLAYING:
			_next_beat()
		State.FINISHING:
			_finish()


## &"news", &"montage", &"credits", or &"" when idle.
func get_current_screen() -> StringName:
	if _state == State.IDLE or _beat_index < 0:
		return &""
	return _beats[_beat_index]["screen"]


## Index of the beat on screen (-1 before the first play).
func get_beat_index() -> int:
	return _beat_index


## Beats of the current script: one per news line, one per montage line, one for the credits.
func get_beat_count() -> int:
	return _beats.size()


## The subtitle on screen.
func get_subtitle_text() -> String:
	return _subtitle.text


## 3D set of the current montage beat (&"" outside the montage): one of
## ending_stage.gd SETS.
func get_current_still() -> StringName:
	if get_current_screen() != SCREEN_MONTAGE:
		return &""
	return _beats[_beat_index]["still"]


## Seconds the current script lasts, including the final fade.
func get_total_duration() -> float:
	var total := maxf(final_fade_seconds, 0.0)
	for beat in _beats:
		total += float(beat["seconds"])
	return total


## Same switch as the other R4 scenes: still camera, no strong flicker, static
## ticker.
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


## Injects R3's 3D models: `models` maps a model id (String or StringName) to a
## PackedScene. Ids used: see get_model_ids() (protagonist, anchor, employee_*,
## customer_f, d2, three_story_luxury_building, cash_register, stocked_shelf_d2,
## double_sided_gondola_shelf_d2, chest_cooler_d2, computer_desk, office_chair,
## monitor, laptop, ...). Missing prop ids fall back to Godot primitives; people
## without an injected mannequin stay hidden and are reported in get_absent_ids().
## The view never loads models by itself: in the game R1 injects the
## real ones from game/world/; the playground and the tests inject the stand-ins
## of game/presentation/_models/. Call it before play_ending(); sets that are
## not on screen are rebuilt with the new models the next time they show.
func set_model_library(models: Dictionary) -> void:
	_stage.set_model_library(models)


## The protagonist's outfit on R3's modular rig (no character creator yet: R1
## passes the player's choice here). Keys: sex ("male" / "female"), top, bottom,
## hair, glasses (0 = none), shoes (0 barefoot, 1 sneakers, 2 dress shoes), skin (1-5),
## optional hair_color / top_color / bottom_color; missing keys keep the default (hoodie, blue jeans, curly
## hair, glasses, sneakers, skin 3). Call it before playing.
func set_protagonist_look(look: Dictionary, avatar_factory: Script = null) -> void:
	_stage.set_avatar_factory(avatar_factory)
	_stage.set_protagonist_look(look)


## Model ids the sets know how to use (any other id is ignored).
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
		State.PLAYING:
			_beat_elapsed += delta
			var rise := opening_fade_seconds if _beat_index == 0 else fade_seconds
			_fade.color.a = 1.0 - smoothstep(0.0, maxf(rise, 0.001), _beat_elapsed) if _beat_fades else 0.0
			_animate(delta)
			if _beat_elapsed >= float(_beats[_beat_index]["seconds"]):
				_next_beat()
		State.FINISHING:
			_finish_elapsed += delta
			_fade.color.a = clampf(_finish_elapsed / final_fade_seconds, 0.0, 1.0)
			if _finish_elapsed >= final_fade_seconds:
				_finish()


func _animate(delta: float) -> void:
	var beat := _beats[_beat_index]
	if beat["screen"] == SCREEN_NEWS and not reduce_motion:
		var loop := _ticker_label.get_minimum_size().x * 0.5
		if loop > 0.0:
			_ticker_offset = fposmod(_ticker_offset + ticker_speed * delta, loop)
			_ticker_label.position.x = -_ticker_offset


func _next_beat() -> void:
	if _beat_index + 1 < _beats.size():
		_enter_beat(_beat_index + 1)
		beat_changed.emit(_beats[_beat_index]["screen"], _beat_index)
	elif final_fade_seconds > 0.0:
		_state = State.FINISHING
		_finish_elapsed = 0.0
	else:
		_finish()


func _enter_beat(index: int) -> void:
	var new_set: bool = index == 0 or _beats[index]["still"] != _beats[index - 1]["still"]
	_beat_index = index
	_beat_elapsed = 0.0
	var beat := _beats[index]
	_show_screen(beat["screen"])
	_subtitle.text = beat["text"]
	_subtitle_panel.visible = not String(beat["text"]).is_empty()
	_stage.play_set(beat["still"], int(beat["shot"]), float(beat["seconds"]))
	if beat["screen"] == SCREEN_MONTAGE:
		_location_chip.visible = String(beat["still"]).begins_with("d2") and not _location_label.text.is_empty()
	# A new set fades in from black; another shot of the same set is a cut.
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
	ending_finished.emit()


## The 3D stage renders only while the cinematic plays: a finished one stays on a black
## frame and must not keep updating its SubViewport (T-211, A13-008).
func _set_stage_rendering(on: bool) -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE if on else SubViewport.UPDATE_DISABLED


func _tick_hold_skip(delta: float) -> void:
	if _state == State.IDLE or not allow_advance:
		return
	if _hold.tick(delta, hold_skip_seconds):
		_skip_to_credits()


## A long hold leaves the news and the montage for the credits; on the credits (or the
## final fade) it ends the sequence. It never finishes the game from the news (T-331).
func _skip_to_credits() -> void:
	if _state == State.FINISHING or get_current_screen() == SCREEN_CREDITS:
		_finish()
		return
	_enter_beat(_beats.size() - 1)
	beat_changed.emit(SCREEN_CREDITS, _beat_index)


func get_hold_fill_ratio() -> float:
	return _hold.get_fill_ratio()


## Seconds a subtitle needs to be read: at least MIN_BEAT_SECONDS, longer for long lines.
static func reading_seconds(text: String) -> float:
	return maxf(MIN_BEAT_SECONDS, text.length() / READING_CHARS_PER_SECOND)


func _show_screen(screen_id: StringName) -> void:
	_news_screen.visible = screen_id == SCREEN_NEWS
	_montage_screen.visible = screen_id == SCREEN_MONTAGE
	_credits_screen.visible = screen_id == SCREEN_CREDITS


func _still_for(index: int, count: int) -> StringName:
	if montage_stills.is_empty():
		return &"d2_register"
	if index == count - 1:
		return montage_stills.back()
	return montage_stills[mini(index, montage_stills.size() - 2) if montage_stills.size() > 1 else 0]


func _fill_credits(entries: Variant) -> void:
	for child in _credits_list.get_children():
		_credits_list.remove_child(child)
		child.queue_free()
	if not (entries is Array):
		return
	for entry: Variant in entries:
		var handle := str(_field(entry, "handle", "")).strip_edges()
		if handle.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 40)
		var left := VBoxContainer.new()
		left.custom_minimum_size.x = 600.0
		left.add_theme_constant_override(&"separation", 0)
		var handle_label := Label.new()
		handle_label.theme_type_variation = &"BoldLabel"
		handle_label.text = handle
		handle_label.add_theme_font_size_override(&"font_size", 38)
		var role_label := Label.new()
		role_label.text = str(_field(entry, "role", ""))
		role_label.add_theme_font_size_override(&"font_size", 26)
		role_label.add_theme_color_override(&"font_color", Palette.TEXT)
		left.add_child(handle_label)
		left.add_child(role_label)
		var area := Label.new()
		area.text = str(_field(entry, "area", ""))
		area.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		area.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		area.add_theme_font_size_override(&"font_size", 26)
		area.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
		row.add_child(left)
		row.add_child(area)
		_credits_list.add_child(row)


## Reads `key` from a Dictionary or from an Object property, without needing its class.
static func _field(source: Variant, key: String, default: Variant) -> Variant:
	var value: Variant = null
	if source is Dictionary:
		value = (source as Dictionary).get(key, (source as Dictionary).get(StringName(key)))
	elif source is Object and is_instance_valid(source) and key in (source as Object):
		value = (source as Object).get(key)
	return default if value == null else value


static func _strings(value: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if value is PackedStringArray or value is Array:
		for item: Variant in value:
			var text := str(item).strip_edges()
			if not text.is_empty():
				out.append(text)
	return out
