extends Control
## "El Aserrador" (GCD "Sawing meetings", Figure 5, team redesign of 2026-11-18).
## During a meeting the characters say sentences that end in "..." without their last
## word (always a software word). A thought bubble shows that word and the player
## interrupts by typing it letter by letter before the time runs out. A wrong letter
## or the timeout is a miss and the player blurts an unrelated word. It looks like
## first-person sawing: each letter is a saw stroke and each hit cuts one wood.
##
## It only shows the lines it receives, reads the typing, times each word and reports
## hits / misses. Consequences (price, quality, relationship) belong to R2; the lines
## to R5. Contract: docs/contracts/presentation_sawing.md (#23, proposed).
## Every value the design leaves open is an @export marked PROVISIONAL.

## A word ended: typed (hit), wrong letter or timeout (miss). In line order.
signal word_resolved(meeting_id: StringName, line_index: int, hit: bool)
## After the last line and the summary. hits + misses = number of valid lines.
signal meeting_finished(meeting_id: StringName, hits: int, misses: int)
## The player left (&"player") or R1 cancelled / restarted the meeting (&"system").
signal meeting_cancelled(meeting_id: StringName, reason: StringName)

enum Phase { IDLE, INTRO, SPEAK, TYPING, FEEDBACK, SUMMARY }

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PixelScene = preload("res://game/presentation/sawing/scripts/sawing_pixel_scene.gd")
const CONTEXTS: Array[StringName] = [&"project_meeting", &"daily"]
const SOFT_PIXEL: Shader = preload("res://game/presentation/sawing/shaders/soft_pixel.gdshader")
const ACCENTS: Dictionary[String, String] = {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "à": "a", "è": "e", "ì": "i", "ò": "o", "ù": "u"}
## What the player says on a miss when the line brings no blurt. Placeholder, not
## content. # PROVISIONAL (R5: blurts)
const BLURTS: PackedStringArray = ["¿Papaya?", "¡Calcetín!", "¿Pingüino?", "¡Mermelada!", "¿Trombón?", "¡Croqueta!", "¿Helicóptero?", "¡Lentejas!"]

## Fraction of the screen height used by the strip. # PROVISIONAL (R5: strip height)
@export_range(0.15, 0.5, 0.01) var strip_height_ratio: float = 0.26
## Seconds of "get ready" before the first line. # PROVISIONAL (R5: pacing)
@export var intro_seconds: float = 2.0
## Seconds a sentence takes to appear before the thought bubble. # PROVISIONAL (R5)
@export var speak_seconds: float = 1.2
## Seconds the hit / miss reaction stays before the next line. # PROVISIONAL (R5)
@export var feedback_seconds: float = 1.2
## Seconds of the summary before meeting_finished. # PROVISIONAL (R5)
@export var summary_seconds: float = 2.0
## Turns off sawdust, the falling log, the shake and the typing-in of sentences.
@export var reduce_motion: bool = false
## How much the pixel art is softened when scaled up (0 = hard pixels, 1 = blurry).
## The mockup looks softly upscaled. # PROVISIONAL (R5: art direction)
@export_range(0.0, 1.0, 0.05) var pixel_softness: float = 0.55

var _phase: Phase = Phase.IDLE
var _phase_time: float = 0.0
var _meeting_id: StringName = &""
var _context: StringName = &"project_meeting"
var _lines: Array[Dictionary] = []     # {speaker, text, word, target, blurt}
var _seconds_base: float = 1.5
var _seconds_per_letter: float = 0.45
var _index: int = 0
var _typed: int = 0
var _hits: int = 0
var _misses: int = 0
var _last_hit: bool = false
var _saw_side: float = 1.0
var _saw: float = 0.0
var _cut: float = 0.0
var _pixel_scale: int = 1

var _strip: Control
var _viewport: SubViewport
var _pixels: Node2D
var _view: TextureRect
var _ui: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh_ui()


# --- Public API (contract presentation_sawing.md) ------------------------------

## Starts a meeting. [param lines]: {speaker, text, word, blurt?} in order (R5
## content). Time per word = seconds_base + seconds_per_letter x letters (R2).
func start_meeting(meeting_id: StringName, context: StringName, lines: Array,
		seconds_base: float = 1.5, seconds_per_letter: float = 0.45) -> void:
	if meeting_id == &"":
		push_warning("SawingMinigame.start_meeting: empty meeting_id; not started.")
		return
	var valid: Array[Dictionary] = []
	for i in lines.size():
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
			"blurt": String(line.get("blurt", "")).strip_edges(),
		})
	if valid.is_empty():
		push_warning("SawingMinigame.start_meeting: no valid lines; not started.")
		return
	if is_running():
		cancel_meeting()
	if not CONTEXTS.has(context):
		push_warning("SawingMinigame.start_meeting: unknown context '%s'; using project_meeting." % context)
		context = &"project_meeting"
	if seconds_base < 0.0 or seconds_per_letter < 0.0:
		push_warning("SawingMinigame.start_meeting: negative times clamped to 0.")
	_seconds_base = maxf(seconds_base, 0.0)
	_seconds_per_letter = maxf(seconds_per_letter, 0.0)
	if _seconds_base == 0.0 and _seconds_per_letter == 0.0:
		push_warning("SawingMinigame.start_meeting: both times are 0; each word gets 0.5 s.")
		_seconds_base = 0.5
	_meeting_id = meeting_id
	_context = context
	_lines = valid
	_index = 0
	_typed = 0
	_hits = 0
	_misses = 0
	_set_phase(Phase.INTRO)
	_settle()


## Stops the running meeting: meeting_cancelled(id, &"system"). No effect when idle.
func cancel_meeting() -> void:
	_cancel(&"system")


func is_running() -> bool:
	return _phase != Phase.IDLE


## One typed character. Only counts while the thought bubble is up and before the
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
	_pixels.puff()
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


## Seconds allowed for the current word.
func get_word_seconds() -> float:
	if _lines.is_empty():
		return 0.0
	return _seconds_base + _seconds_per_letter * String(_lines[mini(_index, _lines.size() - 1)]["target"]).length()


## What the player said in the last reaction ("¡Deploy!" or the blurt).
func get_reaction_text() -> String:
	return (_ui["reaction_label"] as Label).text


func get_pixel_scale() -> int:
	return _pixel_scale


## Wood counter text and cut progress shown in the pixel HUD (tests, R1 checks).
func get_wood_text() -> String:
	return (_ui["woods"] as Label).text


func get_cut_progress() -> float:
	return _cut


# --- Flow ----------------------------------------------------------------------

func _process(delta: float) -> void:
	advance(delta)
	_saw = _saw_side if reduce_motion else move_toward(_saw, _saw_side if _phase == Phase.TYPING or _typed > 0 else 0.0, delta * 9.0)
	_pixels.saw = _saw
	_pixels.reduce_motion = reduce_motion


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
	if hit:
		_hits += 1
		_pixels.drop_log()
	else:
		_misses += 1
		_pixels.jam()
	var line: Dictionary = _lines[_index]
	(_ui["reaction_label"] as Label).text = ("¡%s!" % String(line["word"]).capitalize()) if hit else _blurt(line)
	_set_phase(Phase.FEEDBACK)
	word_resolved.emit(_meeting_id, _index, hit)


func _blurt(line: Dictionary) -> String:
	if not String(line["blurt"]).is_empty():
		return line["blurt"]
	return BLURTS[absi(hash(String(_meeting_id)) + _index) % BLURTS.size()]


func _cancel(reason: StringName) -> void:
	if _phase == Phase.IDLE:
		return
	var id: StringName = _meeting_id
	_set_phase(Phase.IDLE)
	meeting_cancelled.emit(id, reason)


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	if is_node_ready():
		_refresh_ui()


func _input(event: InputEvent) -> void:
	if _phase == Phase.IDLE or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel(&"player")   # PROVISIONAL (R5: can the player leave?)
		return
	if _phase == Phase.TYPING and event is InputEventKey and event.pressed and not event.echo:
		var code: int = (event as InputEventKey).unicode
		if code > 32:
			get_viewport().set_input_as_handled()
			type_letter(String.chr(code))


# --- View ----------------------------------------------------------------------

func _build() -> void:
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.anchor_left = 0.0
	_strip.anchor_right = 1.0
	_strip.anchor_top = 1.0 - strip_height_ratio
	_strip.anchor_bottom = 1.0
	_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	_strip.clip_contents = true
	add_child(_strip)
	_viewport = SubViewport.new()
	_viewport.name = "PixelViewport"
	_viewport.size = Vector2i(240, PixelScene.DESIGN_ROWS)
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_strip.add_child(_viewport)
	_pixels = PixelScene.new()
	_pixels.name = "PixelScene"
	_viewport.add_child(_pixels)
	var frame := ColorRect.new()
	frame.color = Palette.OUTLINE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(frame)
	_view = TextureRect.new()
	_view.name = "PixelView"
	_view.texture = _viewport.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var soft := ShaderMaterial.new()
	soft.shader = SOFT_PIXEL
	soft.set_shader_parameter(&"softness", pixel_softness)
	_view.material = soft
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_view)
	_strip.resized.connect(_layout_view)
	_layout_view.call_deferred()
	var top_line := ColorRect.new()
	top_line.color = Palette.OUTLINE
	top_line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_bottom = 6
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(top_line)

	# HUD row inside the strip, styled like the mockup: dark pills with a pink border
	# and a pixel log icon, the cut bar in the middle.
	var hud := HBoxContainer.new()
	hud.name = "Hud"
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_left = 20
	hud.offset_right = -20
	hud.offset_top = 12
	hud.offset_bottom = 62
	hud.add_theme_constant_override(&"separation", 24)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(hud)
	var title_pill := _hud_pill("TitlePill")
	var title_row: HBoxContainer = title_pill.get_child(0)
	var lead := _text_label(26, Palette.TEXT, true)
	lead.text = "Minijuego:"
	_outline(lead)
	title_row.add_child(lead)
	_ui["title"] = _text_label(26, PixelScene.YELLOW, true)
	(_ui["title"] as Label).text = "El Aserrador"
	_outline(_ui["title"])
	title_row.add_child(_ui["title"])
	hud.add_child(title_pill)
	var bar_box := CenterContainer.new()
	bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar_box)
	var bar := ProgressBar.new()
	bar.name = "CutProgress"
	bar.custom_minimum_size = Vector2(520, 30)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"background", _round_box(PixelScene.BAR_TRACK, 4, PixelScene.PILL_BORDER, 10))
	bar.add_theme_stylebox_override(&"fill", _round_box(PixelScene.BAR_FILL, 4, PixelScene.PILL_BORDER, 10))
	bar_box.add_child(bar)
	_ui["bar"] = bar
	var wood_pill := _hud_pill("WoodPill")
	_ui["woods"] = _text_label(26, Palette.TEXT, true)
	_outline(_ui["woods"])
	(wood_pill.get_child(0) as HBoxContainer).add_child(_ui["woods"])
	hud.add_child(wood_pill)

	# Bubbles above the strip, over the 3D view.
	_ui["speech"] = _bubble("SpeechBubble", Color(1, 1, 1, 0.97), Palette.OUTLINE)
	var speech: PanelContainer = _ui["speech"]
	speech.anchor_left = 0.05
	speech.anchor_right = 0.62
	var speech_box := VBoxContainer.new()
	speech_box.add_theme_constant_override(&"separation", 2)
	speech.add_child(speech_box)
	_ui["speaker"] = _text_label(22, Palette.OUTLINE, true)
	speech_box.add_child(_ui["speaker"])
	_ui["sentence"] = _text_label(30, Palette.OUTLINE, false)
	(_ui["sentence"] as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_box.add_child(_ui["sentence"])

	_ui["thought"] = _bubble("ThoughtBubble", Color(0.96, 0.94, 1.0, 0.98), Palette.OUTLINE)
	var thought: PanelContainer = _ui["thought"]
	thought.anchor_left = 0.64
	thought.anchor_right = 0.95
	var thought_box := VBoxContainer.new()
	thought_box.add_theme_constant_override(&"separation", 6)
	thought.add_child(thought_box)
	var hint := _text_label(18, Color(0.36, 0.3, 0.5), true)
	hint.text = "¡Interrumpe! Escribe:"
	thought_box.add_child(hint)
	_ui["word"] = RichTextLabel.new()
	var word: RichTextLabel = _ui["word"]
	word.name = "WordLabel"
	word.bbcode_enabled = true
	word.fit_content = true
	word.scroll_active = false
	word.autowrap_mode = TextServer.AUTOWRAP_OFF
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.add_theme_font_size_override(&"normal_font_size", 46)
	word.add_theme_font_override(&"normal_font", get_theme_font(&"font", &"BoldLabel"))
	word.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	word.add_theme_constant_override(&"outline_size", 10)
	thought_box.add_child(word)
	var timer := ProgressBar.new()
	timer.name = "WordTimer"
	timer.custom_minimum_size = Vector2(0, 16)
	timer.show_percentage = false
	timer.max_value = 1.0
	timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer.add_theme_stylebox_override(&"background", _round_box(Color(0.82, 0.78, 0.9), 3, Palette.OUTLINE, 8))
	timer.add_theme_stylebox_override(&"fill", _round_box(Palette.BRAND_YELLOW, 3, Palette.OUTLINE, 8))
	thought_box.add_child(timer)
	_ui["timer"] = timer
	_ui["thought_dots"] = _thought_dots()

	_ui["reaction"] = _bubble("ReactionBubble", Palette.BUTTON, Palette.OUTLINE)
	var reaction: PanelContainer = _ui["reaction"]
	reaction.anchor_left = 0.64
	reaction.anchor_right = 0.95
	_ui["reaction_label"] = _text_label(44, Palette.TEXT, true)
	var reaction_label: Label = _ui["reaction_label"]
	reaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reaction_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	reaction_label.add_theme_constant_override(&"outline_size", 12)
	reaction.add_child(reaction_label)

	_ui["banner"] = _text_label(64, Palette.BRAND_YELLOW, true)
	var banner: Label = _ui["banner"]
	banner.name = "Banner"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	banner.add_theme_constant_override(&"outline_size", 16)
	banner.anchor_left = 0.2
	banner.anchor_right = 0.8
	add_child(banner)
	_layout_overlays()
	resized.connect(_layout_overlays)


## Bubbles sit just above the strip; their vertical anchors follow the strip height.
func _layout_overlays() -> void:
	var top: float = 1.0 - strip_height_ratio
	for key in ["speech", "thought", "reaction"]:
		var bubble: Control = _ui[key]
		bubble.anchor_top = top
		bubble.anchor_bottom = top
		bubble.offset_bottom = -26
		bubble.offset_top = -26
		bubble.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var banner: Label = _ui["banner"]
	banner.anchor_top = top
	banner.anchor_bottom = top
	banner.offset_top = -120
	banner.offset_bottom = -30
	var dots: Control = _ui["thought_dots"]
	dots.anchor_left = 0.62
	dots.anchor_right = 0.62
	dots.anchor_top = top
	dots.anchor_bottom = top
	dots.offset_top = -30
	dots.offset_bottom = 0
	dots.offset_left = 0
	dots.offset_right = 60


func _layout_view() -> void:
	if _view == null or not is_instance_valid(_strip):
		return
	# Whole scale from the strip height; the viewport widens / grows so the pixel art
	# always fills the strip edge to edge (no side bars at any resolution).
	var factor: int = maxi(1, int(round(_strip.size.y / float(PixelScene.DESIGN_ROWS))))
	var cells := Vector2i(ceili(_strip.size.x / factor), maxi(ceili(_strip.size.y / factor), PixelScene.DESIGN_ROWS))
	if _viewport.size != cells:
		_viewport.size = cells
	_pixel_scale = factor
	(_view.material as ShaderMaterial).set_shader_parameter(&"source_size", Vector2(cells))
	(_view.material as ShaderMaterial).set_shader_parameter(&"softness", pixel_softness)
	_view.size = Vector2(cells * factor)
	_view.position = Vector2(0, floorf(_strip.size.y - _view.size.y))


func _refresh_ui() -> void:
	if _ui.is_empty():
		return
	var running: bool = _phase != Phase.IDLE
	var total: int = _lines.size()
	(_ui["woods"] as Label).text = "Maderas: %d/%d" % [_hits, total]
	var target_len: int = 0
	if running and _index < total:
		target_len = String(_lines[_index]["target"]).length()
	_cut = float(_typed) / target_len if target_len > 0 and _phase == Phase.TYPING else (1.0 if _phase == Phase.FEEDBACK and _last_hit else 0.0)
	_pixels.context = _context
	_pixels.cut = _cut
	(_ui["bar"] as ProgressBar).value = _cut
	_pixels.pile = _hits
	var speech: Control = _ui["speech"]
	var thought: Control = _ui["thought"]
	var reaction: PanelContainer = _ui["reaction"]
	var banner: Label = _ui["banner"]
	speech.visible = _phase in [Phase.SPEAK, Phase.TYPING, Phase.FEEDBACK]
	thought.visible = _phase == Phase.TYPING
	(_ui["thought_dots"] as Control).visible = thought.visible
	reaction.visible = _phase == Phase.FEEDBACK
	banner.visible = _phase == Phase.INTRO or _phase == Phase.SUMMARY or _phase == Phase.IDLE
	match _phase:
		Phase.IDLE:
			banner.text = ""
		Phase.INTRO:
			banner.text = "¡Reunión! Prepárate para interrumpir"
		Phase.SUMMARY:
			banner.text = "Aciertos: %d · Fallos: %d" % [_hits, _misses]
	if speech.visible:
		var line: Dictionary = _lines[_index]
		(_ui["speaker"] as Label).text = line["speaker"]
		var sentence: String = line["text"] + "…"
		var label: Label = _ui["sentence"]
		label.text = sentence
		if _phase == Phase.SPEAK and not reduce_motion and speak_seconds > 0.0:
			label.visible_ratio = clampf(_phase_time / (speak_seconds * 0.8), 0.0, 1.0)
		else:
			label.visible_ratio = 1.0
	if thought.visible:
		var word: String = String(_lines[_index]["word"]).to_upper()
		var done: String = word.left(_typed)
		var rest: String = word.substr(_typed)
		(_ui["word"] as RichTextLabel).text = "[color=#4CC35A]%s[/color][color=#1F192A]%s[/color]" % [done, rest]
		var timer: ProgressBar = _ui["timer"]
		timer.value = 1.0 - clampf(_phase_time / maxf(get_word_seconds(), 0.001), 0.0, 1.0)
	if reaction.visible:
		reaction.add_theme_stylebox_override(&"panel", _round_box(Palette.BUTTON if _last_hit else Palette.STRESS_CRITICAL, 5, Palette.OUTLINE, 26, 14, 22))


# --- Widgets --------------------------------------------------------------------

## Dark pill with the mockup's pink border and a pixel log icon; returns the pill,
## whose first child is the row to put labels in.
func _hud_pill(node_name: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = node_name
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override(&"panel", _round_box(PixelScene.PILL_BG, 4, PixelScene.PILL_BORDER, 12, 4, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	var icon := Control.new()
	icon.name = "LogIcon"
	icon.custom_minimum_size = Vector2(40, 36)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:   # pixel log, 4 px per pixel
		var u := 4.0
		var cells: Array = [
			[2, 1, 7, 6, PixelScene.INK], [3, 2, 5, 4, PixelScene.BARK], [3, 2, 5, 1, PixelScene.WOOD_DARK],
			[0, 2, 4, 6, PixelScene.INK], [1, 3, 2, 4, PixelScene.WOOD], [1, 4, 2, 2, PixelScene.RING],
		]
		for c in cells:
			icon.draw_rect(Rect2(c[0] * u, c[1] * u, c[2] * u, c[3] * u), c[4]))
	row.add_child(icon)
	return pill


func _outline(label: Label) -> void:
	label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	label.add_theme_constant_override(&"outline_size", 8)


func _bubble(node_name: String, bg: Color, border: Color) -> PanelContainer:
	var bubble := PanelContainer.new()
	bubble.name = node_name
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _round_box(bg, 5, border, 26, 14, 22)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 5)
	bubble.add_theme_stylebox_override(&"panel", style)
	add_child(bubble)
	return bubble


## Small circles between the strip and the thought bubble (comic "thinking" dots).
func _thought_dots() -> Control:
	var dots := Control.new()
	dots.name = "ThoughtDots"
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func() -> void:
		for d in [[Vector2(12, 26), 7.0], [Vector2(30, 14), 10.0], [Vector2(52, 2), 13.0]]:
			dots.draw_circle(d[0], d[1] + 4.0, Palette.OUTLINE)
			dots.draw_circle(d[0], d[1], Color(0.96, 0.94, 1.0)))
	add_child(dots)
	return dots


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
