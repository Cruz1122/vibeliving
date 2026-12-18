extends Control
## "El Aserrador" (GCD "Sawing meetings", Figure 5, team redesign of 2026-11-18).
## During a meeting the characters say sentences that end in "..." without their last
## word (always a software word). The letters of that word appear one at a time,
## fading in at scattered spots over the screen: typing one reveals the next. The
## player interrupts by typing them all before the time runs out. A wrong letter
## or the timeout is a miss and the player blurts an unrelated word. It looks like
## first-person sawing: each letter is a saw stroke and each hit cuts one wood.
##
## It only shows the lines it receives, reads the typing, times each word and reports
## hits / misses. Consequences (price, quality, relationship) and who wins belong to
## R2; the lines to R5. How many phrases and the seconds per phrase arrive in
## start_meeting (GDD 1.1.0, Tabla 15: normal 3 x 8 s, recovery 5 x 5 s; #140).
## Contract: docs/contracts/presentation_sawing.md (#23, agreed).
## Every value the design leaves open is an @export marked PROVISIONAL.
##
## Screen (#180, GDD 1.1.0 ASE-005/006 with the team decision of 1/12: no letter
## boxes, the letters stay scattered). Minimal on purpose (user decision of 2/12:
## the less information on screen, the better): above the strip only the subtitle of
## every spoken line (who speaks and the unfinished sentence, completed with the
## letters as they are typed; later the interlocutors' reaction) with one thin time
## bar under it, plus the scattered letters. The people at the table are the 3D
## characters, which already show who speaks and react. After each answer there is a
## pause and the view asks for a reaction (#173).
##
## The bottom strip is the pixel-art view `sawing_strip.tscn` (mockup art, #107):
## every correct letter is a saw stroke, the bar shows how much of the word is typed
## and every hit adds a wood to the pile. During the pause the log shows the answer
## (team feedback of 1/12): a hit splits it and a new log comes in; a miss jams the
## saw (red blade, bounce) and leaves a crack. This script only feeds it state and
## drives those reactions with its own clock (advance), so they never decide anything.

## A word ended: typed (hit), wrong letter or timeout (miss). In line order.
signal word_resolved(meeting_id: StringName, line_index: int, hit: bool)
## After the last line and the summary. hits + misses = number of valid lines.
signal meeting_finished(meeting_id: StringName, hits: int, misses: int)
## The player left (&"player") or R1 cancelled / restarted the meeting (&"system").
signal meeting_cancelled(meeting_id: StringName, reason: StringName)
## After each answer, right after word_resolved: asks for the interlocutors'
## reaction. R1 plays it on the 3D characters (#173, play_reaction) and may send its
## subtitle back with show_reaction(). The pause lasts feedback_seconds either way.
signal reaction_requested(meeting_id: StringName, line_index: int, hit: bool)

enum Phase { IDLE, INTRO, SPEAK, TYPING, FEEDBACK, SUMMARY }

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const StripScene = preload("res://game/presentation/sawing/sawing_strip.tscn")
const CONTEXTS: Array[StringName] = [&"project_meeting", &"daily"]
const ACCENTS: Dictionary[String, String] = {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "à": "a", "è": "e", "ì": "i", "ò": "o", "ù": "u"}
## Where letters may appear, as fractions of the screen. The bottom limit is set
## above the bubbles (see _letter_bottom). The top-left corner is kept free for the
## four-bar HUD. # PROVISIONAL (R5: letter layout)
const LETTER_LEFT := 0.06
const LETTER_RIGHT := 0.94
const LETTER_TOP := 0.07
const HUD_CORNER := Vector2(0.34, 0.26)
## Minimum gap between letters of the same word (fractions of the screen).
const LETTER_GAP := Vector2(0.09, 0.12)
## Space kept free above the strip for the dialogue (subtitle and time bar), as a
## fraction of the screen height. # PROVISIONAL (R5: letter layout)
const LETTER_ABOVE_STRIP := 0.30
## Name of the player in the subtitles and among the interlocutors.
const PLAYER_NAME := "Tú"
## Subtitle of a reaction that comes without words (ids of #173). Placeholder text,
## not content. # PROVISIONAL (R5: reaction captions)
const REACTION_CAPTIONS: Dictionary[StringName, String] = {
	&"awkward_silence": "(Silencio incómodo)",
	&"looks": "(Se miran entre ellos)",
	&"question": "(Te miran esperando una explicación)",
	&"indifferent": "(Sigue como si nada)",
}
## Text sizes of the design guide (#178): SUBTITLE for speaker and sentence
## (BODY would be 16 px at 1280x720, under the 18 px minimum of the tests).
const FONT_SMALL := UiTokens.SUBTITLE
const FONT_SENTENCE := UiTokens.SUBTITLE
## Height of the thin time bar under the subtitle, in px at 1080p. # PROVISIONAL (R5)
const TIME_BAR_HEIGHT := 10
## Typed letters and the completed word in the subtitle: dark green (5:1 on white),
## bold and underlined, so they do not depend on colour alone.
## Typed letters in the subtitle: the one green of the UI (Palette.ACCENT).
const TYPED_INK := "#4cc35a"
## Part of the pause the log reaction may take, so it ends (new log / saw free) a moment
## before the next sentence.
const STRIP_REACTION_SHARE := 0.9

## Fraction of the screen height used by the strip: 240/901 as in the mockup, which
## gives the pixel art an exact x4 scale at 1080p. # PROVISIONAL (R5: strip height)
@export_range(0.15, 0.5, 0.001) var strip_height_ratio: float = 0.267
## Seconds of "get ready" before the first line. # PROVISIONAL (R5: pacing)
@export var intro_seconds: float = 2.0
## Seconds a sentence takes to appear before the first letter. # PROVISIONAL (R5)
@export var speak_seconds: float = 1.2
## Seconds each letter takes to fade in. It can be typed right away. # PROVISIONAL (R5)
@export_range(0.0, 1.0, 0.01) var letter_fade_seconds: float = 0.3
## Seconds a typed letter takes to fade out and disappear. # PROVISIONAL (R5)
@export_range(0.0, 2.0, 0.01) var letter_erase_seconds: float = 0.6
## Pause after each answer, before the next line: the completed sentence and the interlocutors'
## reaction are shown. # PROVISIONAL (R5: pacing)
@export var feedback_seconds: float = 2.0
## Moment of the pause when the reaction's subtitle replaces the completed sentence.
## A reaction never shows if this is not below feedback_seconds. # PROVISIONAL (R5)
@export var reaction_delay_seconds: float = 0.8
## Seconds of the summary before meeting_finished. # PROVISIONAL (R5)
@export var summary_seconds: float = 2.0
## Turns off the saw strokes, sawdust, letter fades and the typing-in of sentences.
## The log still shows hits (split) and misses (red blade, crack), without motion.
@export var reduce_motion: bool = false
## Number of successful phrases in a first-time negotiation after which the typing
## prompt hides automatically (T-307 / A15-008).
@export_range(1, 10, 1) var tutorial_hint_hits: int = 2

var _player_can_leave: bool = false
var _first_time_hint: bool = false
var _phase: Phase = Phase.IDLE
var _phase_time: float = 0.0
var _meeting_id: StringName = &""
var _context: StringName = &"project_meeting"
var _lines: Array[Dictionary] = []     # {speaker, text, word, target, letters, display, blurt}
var _seconds_per_phrase: float = 0.0   # set by start_meeting (R2 via R1)
var _index: int = 0
var _typed: int = 0
var _hits: int = 0
var _misses: int = 0
var _last_hit: bool = false
var _saw_side: int = 1
var _cut: float = 0.0
var _interlocutors := PackedStringArray()   # speakers at the table, once, and the player
var _reaction: Dictionary = {}             # {speaker, text} of the reaction to this answer
var _answer: String = ""                   # what the player said in the last answer (not shown)

var _strip: Control   # sawing_strip.tscn
var _ui: Dictionary = {}
var _letter_line: int = -1                 # line whose letters are on screen
var _letter_tokens: Array[PanelContainer] = []
var _letter_spots: Array[Vector2] = []     # centers, fractions of the screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh_ui()


# --- Public API (contract presentation_sawing.md) ------------------------------

## Starts a meeting. [param lines]: {speaker, text, word, blurt?} in order (R5
## content); the first [param phrase_count] valid ones are played. Every phrase gets
## [param seconds_per_phrase] seconds, whatever its length (R2 via R1).
func start_meeting(meeting_id: StringName, context: StringName, lines: Array,
		phrase_count: int, seconds_per_phrase: float) -> void:
	if meeting_id == &"":
		push_warning("SawingMinigame.start_meeting: empty meeting_id; not started.")
		return
	if phrase_count < 1:
		push_warning("SawingMinigame.start_meeting: phrase_count %d < 1; not started." % phrase_count)
		return
	if not seconds_per_phrase > 0.0:
		push_warning("SawingMinigame.start_meeting: seconds_per_phrase %s <= 0; not started." % seconds_per_phrase)
		return
	var valid: Array[Dictionary] = []
	for i in lines.size():
		if valid.size() >= phrase_count:
			break
		if not lines[i] is Dictionary:
			push_warning("SawingMinigame.start_meeting: line %d is not a Dictionary; skipped." % i)
			continue
		var line: Dictionary = lines[i]
		var word: String = String(line.get("word", "")).strip_edges()
		var target: String = normalize(word)
		if target.is_empty():
			push_warning("SawingMinigame.start_meeting: line %d has no word; skipped." % i)
			continue
		valid.append({
			"speaker": _or_dash(String(line.get("speaker", ""))),
			"text": _or_dash(String(line.get("text", "")).strip_edges().trim_suffix("…").trim_suffix("...")),
			"word": word,
			"target": target,
			"letters": _word_letters(word),
			"display": _display_letters(word),
			"blurt": String(line.get("blurt", "")).strip_edges(),
			"failure_response": String(line.get("failure_response", "")).strip_edges(),
			"seconds": maxf(float(line.get("seconds", 0.0)), 0.0),
		})
	if valid.is_empty():
		push_warning("SawingMinigame.start_meeting: no valid lines; not started.")
		return
	if valid.size() < phrase_count:
		push_warning("SawingMinigame.start_meeting: %d phrases asked, only %d valid lines; playing those." % [phrase_count, valid.size()])
	if is_running():
		cancel_meeting()
	if not CONTEXTS.has(context):
		push_warning("SawingMinigame.start_meeting: unknown context '%s'; using project_meeting." % context)
		context = &"project_meeting"
	_seconds_per_phrase = seconds_per_phrase
	_meeting_id = meeting_id
	_context = context
	_lines = valid
	_reaction = {}
	_interlocutors = PackedStringArray()
	for line in valid:
		var who: String = line["speaker"]
		if who != "—" and not _interlocutors.has(who):
			_interlocutors.append(who)
	_interlocutors.append(PLAYER_NAME)
	_answer = ""
	_index = 0
	_typed = 0
	_hits = 0
	_misses = 0
	_strip.reset_log()
	_set_phase(Phase.INTRO)
	_settle()


## Controls whether ui_cancel lets the player leave the meeting (default false
## per ASE-002 / GDD-D2; R1 enables it explicitly for meeting types that allow leaving).
## Even when false, ui_cancel is still consumed while a meeting runs.
func set_player_can_leave(enabled: bool) -> void:
	_player_can_leave = enabled


func is_player_can_leave() -> bool:
	return _player_can_leave


## Enables or disables the first-time typing prompt ('Escribe la palabra que falta'
## plus missing word length). Automatically hides after [member tutorial_hint_hits]
## successful phrases in the meeting (T-307 / A15-008).
func set_first_time_hint(enabled: bool) -> void:
	_first_time_hint = enabled
	if is_node_ready():
		_refresh_ui()


func is_first_time_hint_enabled() -> bool:
	return _first_time_hint


## Stops the running meeting: meeting_cancelled(id, &"system"). No effect when idle.
func cancel_meeting() -> void:
	_cancel(&"system")


## Subtitle of the interlocutors' reaction to answer [param line_index] (#173 plays
## the animation): [param text] if given, else a caption for [param reaction_id]. It
## shows during the pause, after reaction_delay_seconds. Ignored unless it is about
## the answer on screen.
func show_reaction(meeting_id: StringName, line_index: int, reaction_id: StringName, text: String = "") -> void:
	if _phase != Phase.FEEDBACK or meeting_id != _meeting_id or line_index != _index:
		return
	var caption: String = text.strip_edges()
	if caption.is_empty():
		if bool(_reaction.get("from_line", false)) and not String(_reaction.get("text", "")).is_empty():
			return
		caption = REACTION_CAPTIONS.get(reaction_id, "(Reacciona)")
	_reaction = {"speaker": _lines[_index]["speaker"], "text": caption, "from_line": false}
	_refresh_ui()


func is_running() -> bool:
	return _phase != Phase.IDLE


## One typed character. Only counts while the letters are up and before the
## deadline. Case and accents are ignored; characters that are not letters or digits
## are ignored too. A wrong letter is an immediate miss.
func type_letter(letter: String) -> void:
	if _phase != Phase.TYPING or letter.is_empty():
		return
	var key: String = normalize(letter)
	if key.is_empty():
		return
	var target: String = _lines[_index]["target"]
	if key[0] != target[_typed]:
		_resolve(false)
		return
	_typed += 1
	_saw_side = -_saw_side
	_strip.play_stroke(_saw_side)
	if _typed >= target.length():
		_resolve(true)
	_refresh_ui()


## Moves the meeting forward by [param seconds], splitting the step at every phase
## boundary, so the result never depends on how the time is divided into frames.
func advance(seconds: float) -> void:
	var left: float = seconds
	var guard: int = 0
	while _phase != Phase.IDLE and guard < 1000:
		guard += 1
		var remaining: float = _phase_duration() - _phase_time
		if remaining <= 0.0:
			_end_phase()
			continue
		if left <= 0.0:
			break
		var step: float = minf(left, remaining)
		_phase_time += step
		left -= step
	_refresh_ui()


## Lower case, accents removed, only letters and digits.
static func normalize(text: String) -> String:
	var out: String = ""
	for ch in text.to_lower():
		var c: String = ACCENTS.get(ch, ch)
		if c == "ñ" or (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out


## The word's letters as written, one per letter that counts for typing, so index i
## matches normalize(word)[i].
static func _word_letters(word: String) -> PackedStringArray:
	var out := PackedStringArray()
	for ch in word:
		if not normalize(ch).is_empty():
			out.append(ch)
	return out


## The scattered letters: upper case, accents kept.
static func _display_letters(word: String) -> PackedStringArray:
	var out := PackedStringArray()
	for ch in _word_letters(word):
		out.append(ch.to_upper())
	return out


# --- Read-only state for R1 and tests --------------------------------------------

func get_phase_name() -> String:
	return ["idle", "intro", "speak", "typing", "feedback", "summary"][_phase]


func get_line_index() -> int:
	return _index


func get_typed_count() -> int:
	return _typed


func get_hits() -> int:
	return _hits


func get_misses() -> int:
	return _misses


## Seconds allowed for the active phrase: per-line "seconds" if supplied by R2/R1
## (X-D4 length tier), otherwise the meeting's seconds_per_phrase.
func get_word_seconds() -> float:
	if not is_running():
		return 0.0
	if _index >= 0 and _index < _lines.size():
		var line_seconds: float = float(_lines[_index].get("seconds", 0.0))
		if line_seconds > 0.0:
			return line_seconds
	return _seconds_per_phrase


## Seconds left on the current phrase's clock (the full time until typing starts).
func get_time_left() -> float:
	if _phase == Phase.TYPING:
		return maxf(get_word_seconds() - _phase_time, 0.0)
	return get_word_seconds()


## What the player said in the last answer ("¡Deploy!" or the blurt). Data only: the
## answer is no longer shown on screen (minimal screen, 2/12); the 3D characters react.
func get_reaction_text() -> String:
	return _answer


## Interlocutor's reaction subtitle for the current feedback pause (team-written
## failure_response on a miss, or the text sent via show_reaction). Empty if none.
func get_interlocutor_reaction_text() -> String:
	return String(_reaction.get("text", "")) if _phase == Phase.FEEDBACK else ""


## Who says the player's answer ("Tú"). Data only, like get_reaction_text().
func get_reaction_speaker() -> String:
	return PLAYER_NAME


## Subtitle on screen: who speaks and what (plain text, without markup).
func get_subtitle_speaker() -> String:
	return (_ui["speaker"] as Label).text


func get_subtitle_text() -> String:
	return (_ui["sentence"] as RichTextLabel).get_parsed_text()


## Everyone at the table, once, in order of appearance, and the player last. Data
## for R1 (who sits at the table); the view no longer shows them as chips.
func get_interlocutors() -> PackedStringArray:
	return _interlocutors.duplicate()


## Who is speaking now (R1 makes that 3D character speak); "" when nobody is.
func get_active_speaker() -> String:
	match _phase:
		Phase.SPEAK, Phase.TYPING:
			return _lines[_index]["speaker"]
		Phase.FEEDBACK:
			return _reaction["speaker"] if _reaction_showing() else PLAYER_NAME
	return ""


## Wood counter text and cut progress shown in the strip HUD (tests, R1 checks).
func get_wood_text() -> String:
	return _strip.get_wood_text()


func is_wood_counter_visible() -> bool:
	return _strip.is_wood_counter_visible()


func get_typing_prompt_text() -> String:
	var prompt: Label = _ui.get("prompt")
	return prompt.text if prompt != null and prompt.visible else ""


func get_cut_progress() -> float:
	return _cut


## Letters on screen right now, in order: the next one and the typed ones that have
## not finished fading out.
func get_shown_letters() -> String:
	var out: String = ""
	for token in _letter_tokens:
		if token.visible:
			out += (token.get_child(0) as Label).text
	return out


## Centers of every letter shown so far for this word (erased ones too), as
## fractions of the screen (0-1).
func get_letter_spots() -> Array[Vector2]:
	return _letter_spots.duplicate()


# --- Flow ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if _phase == Phase.IDLE:
		return  # Between meetings there is nothing to move or refresh (A15-005).
	advance(delta)
	_strip.reduce_motion = reduce_motion


func _phase_duration() -> float:
	match _phase:
		Phase.INTRO:
			return intro_seconds
		Phase.SPEAK:
			return speak_seconds
		Phase.TYPING:
			return get_word_seconds()
		Phase.FEEDBACK:
			return feedback_seconds
		Phase.SUMMARY:
			return summary_seconds
	return 0.0


func _end_phase() -> void:
	match _phase:
		Phase.INTRO:
			_set_phase(Phase.SPEAK)
		Phase.SPEAK:
			_typed = 0
			_set_phase(Phase.TYPING)
		Phase.TYPING:
			_resolve(false)   # time is up
		Phase.FEEDBACK:
			_strip.finish_reaction()
			_index += 1
			_typed = 0
			_set_phase(Phase.SPEAK if _index < _lines.size() else Phase.SUMMARY)
		Phase.SUMMARY:
			var id: StringName = _meeting_id
			_set_phase(Phase.IDLE)
			meeting_finished.emit(id, _hits, _misses)


## Runs zero-length phases right away (tests set the pacing to 0).
func _settle() -> void:
	advance(0.0)


func _resolve(hit: bool) -> void:
	_last_hit = hit
	_strip.reduce_motion = reduce_motion
	if hit:
		_hits += 1   # the strip adds a wood to the pile in _refresh_ui
		_strip.play_log_break(feedback_seconds * STRIP_REACTION_SHARE)   # the log splits, a new one comes in
	else:
		_misses += 1
		_strip.play_jam(feedback_seconds * STRIP_REACTION_SHARE)   # the saw jams: the cut is lost
	var line: Dictionary = _lines[_index]
	_answer = ("¡%s!" % String(line["word"]).capitalize()) if hit else _blurt(line)
	_reaction = {}
	if not hit and not String(line.get("failure_response", "")).is_empty():
		_reaction = {"speaker": line["speaker"], "text": String(line["failure_response"]), "from_line": true}
	_set_phase(Phase.FEEDBACK)
	var id: StringName = _meeting_id
	var index: int = _index
	word_resolved.emit(id, index, hit)
	if _phase == Phase.FEEDBACK and _meeting_id == id and _index == index:
		reaction_requested.emit(id, index, hit)


func _blurt(line: Dictionary) -> String:
	var blurt: String = String(line.get("blurt", "")).strip_edges()
	if not blurt.is_empty():
		return blurt
	push_warning("SawingMinigame: line %d missing authored blurt (ASE-007)." % _index)
	return "…"


func _cancel(reason: StringName) -> void:
	if _phase == Phase.IDLE:
		return
	var id: StringName = _meeting_id
	_strip.finish_reaction()
	_set_phase(Phase.IDLE)
	meeting_cancelled.emit(id, reason)


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	if is_node_ready():
		_refresh_ui()


## During a meeting every key event is consumed so Space, Enter, Tab, WASD and E
## never reach the game (ASE-011). Printable keys go to the word; held-key echoes
## are ignored.
func _input(event: InputEvent) -> void:
	if _phase == Phase.IDLE or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _player_can_leave:
			_cancel(&"player")
		return
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if key.unicode <= 32:
		return
	if key.pressed and not key.echo:
		type_letter(String.chr(key.unicode))


# --- View ----------------------------------------------------------------------

func _build() -> void:
	# Pixel-art strip of the mockup (panels, cut bar, wood counter, saw and log).
	# This script reads the typing itself, so the strip's own arrow keys and Esc are off.
	_strip = StripScene.instantiate()
	_strip.name = "Strip"
	_strip.strip_height_ratio = strip_height_ratio
	_strip.read_keyboard = false
	_strip.cancel_with_escape = false
	_strip.reduce_motion = reduce_motion
	_strip.reaction_self_timed = false   # advance() drives the log reactions (seek_reaction)
	add_child(_strip)
	_strip.set_title("El Aserrador")

	# The word's letters appear here one at a time, scattered over the 3D view.
	var field := Control.new()
	field.name = "LetterField"
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	_ui["letters"] = field

	# Dialogue above the strip, bottom left: the subtitle of the line being said and,
	# under it, the phrase's thin time bar. Nothing else (minimal screen, 2/12).
	var dialogue := VBoxContainer.new()
	dialogue.name = "Dialogue"
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.anchor_left = 0.04
	dialogue.anchor_right = 0.62
	dialogue.alignment = BoxContainer.ALIGNMENT_END
	dialogue.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(dialogue)
	_ui["dialogue"] = dialogue

	var prompt := _text_label(FONT_SMALL, Palette.TEXT_MUTED, true)
	prompt.name = "TypingPrompt"
	prompt.visible = false
	dialogue.add_child(prompt)
	_ui["prompt"] = prompt

	_ui["speech"] = _bubble("SpeechBubble", Palette.PANEL, Palette.PANEL_BORDER, dialogue)
	var speech: PanelContainer = _ui["speech"]
	var speech_box := VBoxContainer.new()
	speech_box.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	speech.add_child(speech_box)
	_ui["speaker"] = _text_label(FONT_SMALL, Palette.TEXT_MUTED, true)
	speech_box.add_child(_ui["speaker"])
	var sentence := RichTextLabel.new()
	sentence.name = "Sentence"
	sentence.bbcode_enabled = true
	sentence.fit_content = true
	sentence.scroll_active = false
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sentence.add_theme_font_size_override(&"normal_font_size", FONT_SENTENCE)
	sentence.add_theme_font_size_override(&"bold_font_size", FONT_SENTENCE)
	sentence.add_theme_color_override(&"default_color", Palette.TEXT)
	sentence.add_theme_font_override(&"bold_font", get_theme_font(&"font", &"BoldLabel"))
	speech_box.add_child(sentence)
	_ui["sentence"] = sentence

	# Under the subtitle, the phrase's thin time bar: the one green on the dark rail.
	# Its slot keeps its height while the bar is hidden, so the subtitle never jumps.
	var slot := Control.new()
	slot.name = "TimeSlot"
	slot.custom_minimum_size = Vector2(0, TIME_BAR_HEIGHT)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(slot)
	var timer := ProgressBar.new()
	timer.name = "WordTimer"
	timer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer.show_percentage = false
	timer.max_value = 1.0
	timer.step = 0.0
	timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer.add_theme_stylebox_override(&"background", _round_box(Palette.BACKGROUND, UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_L))
	timer.add_theme_stylebox_override(&"fill", _round_box(Palette.ACCENT, UiTokens.BORDER_THIN, Palette.ACCENT, UiTokens.RADIUS_L))
	slot.add_child(timer)
	_ui["timer"] = timer

	_ui["banner"] = _text_label(64, Palette.TEXT, true)
	var banner: Label = _ui["banner"]
	banner.name = "Banner"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	banner.add_theme_constant_override(&"outline_size", 4)
	banner.anchor_left = 0.2
	banner.anchor_right = 0.8
	add_child(banner)
	_layout_overlays()
	resized.connect(_layout_overlays)


## The dialogue sits just above the strip and grows upwards; its vertical anchors
## follow the strip height.
func _layout_overlays() -> void:
	var top: float = 1.0 - strip_height_ratio
	var panel: Control = _ui["dialogue"]
	panel.anchor_top = top
	panel.anchor_bottom = top
	panel.offset_bottom = -UiTokens.SPACE_5
	panel.offset_top = -UiTokens.SPACE_5
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var banner: Label = _ui["banner"]
	banner.anchor_top = top
	banner.anchor_bottom = top
	banner.offset_top = -120
	banner.offset_bottom = -30


func _refresh_ui() -> void:
	if _ui.is_empty():
		return
	var running: bool = _phase != Phase.IDLE
	var total: int = _lines.size()
	var target_len: int = 0
	if running and _index < total:
		target_len = String(_lines[_index]["target"]).length()
	_cut = float(_typed) / target_len if target_len > 0 and _phase == Phase.TYPING else (1.0 if _phase == Phase.FEEDBACK and _last_hit else 0.0)
	_strip.set_wood_counter_visible(running)
	if running:
		_strip.set_woods(_hits, total)
	_strip.set_progress(_cut)
	if _phase == Phase.FEEDBACK:
		_strip.seek_reaction(_phase_time)
	var dialogue: Control = _ui["dialogue"]
	var timer: ProgressBar = _ui["timer"]
	var banner: Label = _ui["banner"]
	dialogue.visible = _phase in [Phase.SPEAK, Phase.TYPING, Phase.FEEDBACK]
	timer.visible = _phase == Phase.TYPING
	_sync_letters()
	# Minimal screen (user, 2/12): no "get ready" banner and no summary text. The intro
	# phase keeps its pause before the first line; the 3D room is the only thing shown.
	banner.visible = false
	banner.text = ""
	if dialogue.visible:
		_refresh_subtitle()
	var prompt: Label = _ui["prompt"]
	var show_prompt: bool = _first_time_hint and _phase == Phase.TYPING and _hits < tutorial_hint_hits and target_len > 0
	prompt.visible = show_prompt
	prompt.text = "Escribe la palabra que falta (%d %s)" % [target_len, "letra" if target_len == 1 else "letras"] if show_prompt else ""
	if timer.visible:
		var total_seconds: float = maxf(_phase_duration(), 0.001)
		timer.value = clampf(get_time_left() / total_seconds, 0.0, 1.0)


## The subtitle shows the line being said: the sentence (completed with the typed
## letters, or with the word on a hit) and, later in the pause, the reaction.
func _refresh_subtitle() -> void:
	var line: Dictionary = _lines[_index]
	var speaker: String = line["speaker"]
	var bbcode: String
	if _reaction_showing():
		speaker = _reaction["speaker"]
		bbcode = _bb(_reaction["text"])
	elif _phase == Phase.FEEDBACK and not _last_hit and _phase_time < reaction_delay_seconds and not _answer.is_empty():
		speaker = PLAYER_NAME
		bbcode = _bb(_answer)
	else:
		var said: String = ""
		var ending: String = "…"
		if _phase == Phase.FEEDBACK and _last_hit:
			said = String(line["word"])
			ending = ""
		elif _phase != Phase.SPEAK:
			said = "".join((line["letters"] as PackedStringArray).slice(0, _typed))
		bbcode = _bb(line["text"])
		if not said.is_empty():
			bbcode += " [b][u][color=%s]%s[/color][/u][/b]" % [TYPED_INK, _bb(said)]
		bbcode += ending
	(_ui["speaker"] as Label).text = speaker
	var label: RichTextLabel = _ui["sentence"]
	if label.text != bbcode:
		label.text = bbcode
	if _phase == Phase.SPEAK and not reduce_motion and speak_seconds > 0.0:
		label.visible_ratio = clampf(_phase_time / (speak_seconds * 0.8), 0.0, 1.0)
	else:
		label.visible_ratio = 1.0


func _reaction_showing() -> bool:
	return _phase == Phase.FEEDBACK and not _reaction.is_empty() and _phase_time >= reaction_delay_seconds


## Escapes BBCode in received text (R5 lines may contain "[").
static func _bb(text: String) -> String:
	return text.replace("[", "[lb]")


# --- Scattered letters ------------------------------------------------------------

## Keeps the letters on screen in step with the state: the next letter, while the
## typed ones fade out and disappear; on a miss the expected letter turns red.
## Called every frame, so it only changes what differs.
func _sync_letters() -> void:
	var showing: bool = _phase == Phase.TYPING or _phase == Phase.FEEDBACK
	if not showing or _letter_line != _index:
		_clear_letters()
	if not showing:
		return
	_letter_line = _index
	var letters: PackedStringArray = _lines[_index]["display"]
	if _phase == Phase.TYPING:
		while _letter_tokens.size() < mini(_typed + 1, letters.size()):
			_add_letter(letters[_letter_tokens.size()])
	for i in _letter_tokens.size():
		var state: StringName = &"typed"
		if _phase == Phase.TYPING and i == _typed:
			state = &"next"
		elif _phase == Phase.FEEDBACK and not _last_hit and i == _typed:
			state = &"wrong"
		_set_letter_state(_letter_tokens[i], state)


func _add_letter(letter: String) -> void:
	var token := PanelContainer.new()
	token.name = "Letter%d" % _letter_tokens.size()
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := _text_label(64, Palette.OUTLINE, true)
	label.text = letter
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(56, 0)
	token.add_child(label)
	var spot: Vector2 = _letter_spot(_letter_tokens.size())
	token.anchor_left = spot.x
	token.anchor_right = spot.x
	token.anchor_top = spot.y
	token.anchor_bottom = spot.y
	token.grow_horizontal = Control.GROW_DIRECTION_BOTH
	token.grow_vertical = Control.GROW_DIRECTION_BOTH
	(_ui["letters"] as Control).add_child(token)
	_letter_tokens.append(token)
	_letter_spots.append(spot)
	if reduce_motion or letter_fade_seconds <= 0.0:
		return
	token.modulate.a = 0.0
	_fade_letter(token, 1.0, letter_fade_seconds)


## Fades a letter to [param alpha], stopping any fade it already had.
func _fade_letter(token: PanelContainer, alpha: float, seconds: float) -> void:
	if token.has_meta(&"fade"):
		var old: Tween = token.get_meta(&"fade")
		if old and old.is_valid():
			old.kill()
		token.remove_meta(&"fade")
	if reduce_motion or seconds <= 0.0:
		token.modulate.a = alpha
		return
	var tween := token.create_tween()
	tween.tween_property(token, ^"modulate:a", alpha, seconds)
	token.set_meta(&"fade", tween)


## Turns green, fades out and disappears. Purely visual: typing never waits for it.
func _erase_letter(token: PanelContainer) -> void:
	_fade_letter(token, 0.0, letter_erase_seconds)
	if token.has_meta(&"fade"):
		(token.get_meta(&"fade") as Tween).tween_callback(token.hide)
	else:
		token.hide()


## Deterministic 32-bit FNV-1a hash (stable across launches unlike String.hash()).
static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for b: int in text.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xffffffff
	return h


## A spot for letter [param i] of the current word: same meeting, line and letter
## always give the same spot. It keeps away from the other letters of the word,
## the HUD corner and the bubbles above the strip.
func _letter_spot(i: int) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = _stable_hash("%s|%d|%d" % [_meeting_id, _index, i])
	var bottom: float = _letter_bottom()
	var fallback := Vector2(0.5, (LETTER_TOP + bottom) * 0.5)
	for attempt in 40:
		var p := Vector2(rng.randf_range(LETTER_LEFT, LETTER_RIGHT), rng.randf_range(LETTER_TOP, bottom))
		if p.x < HUD_CORNER.x and p.y < HUD_CORNER.y:
			continue
		var clear: bool = true
		for q in _letter_spots:
			if absf(p.x - q.x) < LETTER_GAP.x and absf(p.y - q.y) < LETTER_GAP.y:
				clear = false
				break
		if clear:
			return p
		fallback = p
	return fallback


## Lowest center for a letter: above the dialogue (subtitle and time bar). Kept as
## decided on 1/12, so the letters keep their area.
func _letter_bottom() -> float:
	return maxf(LETTER_TOP + 0.1, 1.0 - strip_height_ratio - LETTER_ABOVE_STRIP)


func _set_letter_state(token: PanelContainer, state: StringName) -> void:
	if token.get_meta(&"state", &"") == state:
		return
	token.set_meta(&"state", state)
	var label: Label = token.get_child(0)
	var bg: Color = Color(0.96, 0.94, 1.0)
	var ink: Color = Palette.OUTLINE
	if state == &"typed":
		bg = Palette.BUTTON
		ink = Palette.TEXT
	elif state == &"wrong":
		bg = Palette.STRESS_CRITICAL
		ink = Palette.TEXT
	var style := _round_box(bg, 5, Palette.OUTLINE, 22, 4, 16)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 5)
	token.add_theme_stylebox_override(&"panel", style)
	label.add_theme_color_override(&"font_color", ink)
	if state == &"typed":
		_erase_letter(token)
	elif state != &"next":
		_fade_letter(token, 1.0, 0.0)


func _clear_letters() -> void:
	for token in _letter_tokens:
		token.queue_free()
	_letter_tokens.clear()
	_letter_spots.clear()
	_letter_line = -1


# --- Widgets --------------------------------------------------------------------

func _bubble(node_name: String, bg: Color, border: Color, parent: Node = null) -> PanelContainer:
	var bubble := PanelContainer.new()
	bubble.name = node_name
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _round_box(bg, UiTokens.BORDER, border, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_5)
	bubble.add_theme_stylebox_override(&"panel", style)
	(parent if parent else self).add_child(bubble)
	return bubble


func _text_label(font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _round_box(bg: Color, border: int, border_color: Color, radius: int, pad_v: int = 0, pad_h: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_border_width_all(border)
	box.border_color = border_color
	box.set_corner_radius_all(radius)
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.anti_aliasing = true
	return box


func _or_dash(text: String) -> String:
	return text if not text.strip_edges().is_empty() else "—"
