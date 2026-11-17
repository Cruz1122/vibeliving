extends Control
## Sawing minigame (GCD "Sawing meetings", Figure 5): a pixel-art strip at the bottom
## of the screen where the player and an opponent saw wood. It runs the visual race
## (countdown, input, opponent pace, wood count, timer, tie) and reports the result.
## It never decides what winning means: every value arrives in [method start_match]
## and the consequences belong to R2. Contract: docs/contracts/presentation_sawing.md
## (#23, proposed). Every value the GCD leaves open is an @export marked PROVISIONAL.
##
## Provisional input (replaceable, see [method saw_key]): alternate ui_left / ui_right
## (or left / right mouse clicks). Each alternation is one stroke; repeating the same
## side does nothing. When R1 adds dedicated `saw_*` actions, only
## [member left_action] / [member right_action] change.

## A side reached the goal or the time ran out. [param winner] is &"player",
## &"opponent" or &"tie". Woods are whole woods including head starts.
signal match_finished(match_id: StringName, winner: StringName, player_woods: int, opponent_woods: int)
## The player gave up (&"player") or R1 cancelled / restarted the match (&"system").
signal match_cancelled(match_id: StringName, reason: StringName)

enum Phase { IDLE, COUNTDOWN, RUNNING, RESULT }

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PixelScene = preload("res://game/presentation/sawing/scripts/sawing_pixel_scene.gd")
const CONTEXTS: Array[StringName] = [&"team_meeting", &"client_meeting"]

## Fraction of the screen height used by the strip. # PROVISIONAL (R5: strip height)
@export_range(0.2, 0.6, 0.01) var strip_height_ratio: float = 0.4
## Strokes needed for one wood at power 1. # PROVISIONAL (R5: difficulty)
@export var strokes_per_wood: int = 8
## Seconds of countdown before the race (not counted). # PROVISIONAL (R5: duration)
@export var countdown_seconds: float = 3.0
## Seconds the result stays on screen before the result signal. # PROVISIONAL (R5)
@export var result_seconds: float = 2.0
## Opponent pace wobble (± fraction, changes every second). # PROVISIONAL (R5: opponent behavior)
@export var opponent_wobble: float = 0.2
## Input actions for the two alternating strokes. # PROVISIONAL (R5: sawing controls)
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
## Turns off sawdust and the saw tween.
@export var reduce_motion: bool = false

var _phase: Phase = Phase.IDLE
var _match_id: StringName = &""
var _context: StringName = &"client_meeting"
var _labels: PackedStringArray = ["—", "—"]
var _power: float = 1.0
var _pace: float = 0.25
var _goal: int = 5
var _duration: float = 30.0
var _woods: Dictionary[StringName, float] = {&"player": 0.0, &"opponent": 0.0}
var _last_key: int = 0          # -1 left, 1 right, 0 none
var _phase_time: float = 0.0
var _elapsed: float = 0.0
var _rng := RandomNumberGenerator.new()
var _wobble_second: int = -1
var _wobble_factor: float = 1.0
var _winner: StringName = &""
var _player_saw: float = 0.0
var _player_saw_target: float = 0.0
var _opponent_saw_time: float = 0.0

var _viewport: SubViewport
var _pixels: Node2D
var _view: TextureRect
var _ui: Dictionary = {}


func _ready() -> void:
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0 - strip_height_ratio
	anchor_bottom = 1.0
	offset_left = 0
	offset_right = 0
	offset_top = 0
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build()
	resized.connect(_layout_view)
	_layout_view()
	_refresh_ui()


# --- Public API (contract presentation_sawing.md) ------------------------------

## Starts a race with the values R1 receives from R2. Starting while a match runs
## cancels the old one with &"system".
func start_match(match_id: StringName, context: StringName, player_label: String, opponent_label: String,
		player_head_start: float = 0.0, opponent_head_start: float = 0.0, player_power: float = 1.0,
		opponent_pace: float = 0.25, wood_goal: int = 5, duration_seconds: float = 30.0) -> void:
	if match_id == &"":
		push_warning("SawingMinigame.start_match: empty match_id; not started.")
		return
	if is_running():
		cancel_match()
	if not CONTEXTS.has(context):
		push_warning("SawingMinigame.start_match: unknown context '%s'; using client_meeting." % context)
		context = &"client_meeting"
	_match_id = match_id
	_context = context
	_labels = PackedStringArray([_or_dash(player_label), _or_dash(opponent_label)])
	_woods[&"player"] = _clamped(player_head_start, 0.0, "player_head_start")
	_woods[&"opponent"] = _clamped(opponent_head_start, 0.0, "opponent_head_start")
	_power = _clamped(player_power, 0.1, "player_power", true)
	_pace = _clamped(opponent_pace, 0.0, "opponent_pace")
	_duration = _clamped(duration_seconds, 0.0, "duration_seconds")
	if wood_goal < 1:
		push_warning("SawingMinigame.start_match: wood_goal %d clamped to 1." % wood_goal)
	_goal = maxi(wood_goal, 1)
	_rng.seed = hash(String(match_id))
	_wobble_second = -1
	_last_key = 0
	_elapsed = 0.0
	_winner = &""
	_player_saw_target = 0.0
	_set_phase(Phase.COUNTDOWN)


## Stops the running match. Emits match_cancelled(match_id, &"system"). No effect when idle.
func cancel_match() -> void:
	_cancel(&"system")


## true between start_match and the result / cancel signal.
func is_running() -> bool:
	return _phase != Phase.IDLE


## Woods cut so far by &"player" or &"opponent", including the partial wood.
func get_woods(side: StringName) -> float:
	return _woods.get(side, 0.0)


## Current phase name for tests and the playground: idle, countdown, running, result.
func get_phase_name() -> String:
	return ["idle", "countdown", "running", "result"][_phase]


## One press of the provisional input: left (true) or right (false). An alternation
## counts as one stroke; pressing the same side again does nothing. Ignored outside
## the race. Input events call this; tests and other input schemes can too.
func saw_key(left: bool) -> void:
	if _phase != Phase.RUNNING:
		return
	var key: int = -1 if left else 1
	if key == _last_key:
		return
	var first: bool = _last_key == 0
	_last_key = key
	_player_saw_target = float(key)
	if first:
		return  # The first press only grabs the saw.
	_woods[&"player"] += _power / float(maxi(strokes_per_wood, 1))
	_pixels.puff(&"player")
	_check_end(false)
	_refresh_ui()


# --- Race --------------------------------------------------------------------

func _process(delta: float) -> void:
	match _phase:
		Phase.COUNTDOWN:
			_phase_time += delta
			if _phase_time >= countdown_seconds:
				_set_phase(Phase.RUNNING)
				_check_end(false)  # A head start may already reach the goal.
		Phase.RUNNING:
			_phase_time += delta
			_elapsed += delta
			_advance_opponent(delta)
			_check_end(_duration > 0.0 and _elapsed >= _duration)
		Phase.RESULT:
			_phase_time += delta
			if _phase_time >= result_seconds:
				_finish()
	_animate(delta)
	_refresh_ui()


func _advance_opponent(delta: float) -> void:
	var second: int = int(_elapsed)
	if second != _wobble_second:
		_wobble_second = second
		_wobble_factor = 1.0 + _rng.randf_range(-opponent_wobble, opponent_wobble)
	var before: float = _woods[&"opponent"]
	_woods[&"opponent"] += _pace * _wobble_factor * delta
	_opponent_saw_time += delta * (2.0 + _pace * 12.0)
	if int(before * 8.0) != int(_woods[&"opponent"] * 8.0):
		_pixels.puff(&"opponent")


func _check_end(time_up: bool) -> void:
	if _phase != Phase.RUNNING:
		return
	var player: int = int(floor(_woods[&"player"] + 0.0001))
	var opponent: int = int(floor(_woods[&"opponent"] + 0.0001))
	var player_done: bool = player >= _goal
	var opponent_done: bool = opponent >= _goal
	if not (player_done or opponent_done or time_up):
		return
	if player_done and not opponent_done:
		_winner = &"player"
	elif opponent_done and not player_done:
		_winner = &"opponent"
	elif player == opponent:
		_winner = &"tie"   # Partial woods do not break a tie. # PROVISIONAL (R5: ties)
	else:
		_winner = &"player" if player > opponent else &"opponent"
	_set_phase(Phase.RESULT)
	if result_seconds <= 0.0:
		_finish()


func _finish() -> void:
	var id: StringName = _match_id
	var woods: Array[int] = [_whole(&"player"), _whole(&"opponent")]
	var winner: StringName = _winner
	_set_phase(Phase.IDLE)
	match_finished.emit(id, winner, woods[0], woods[1])


func _cancel(reason: StringName) -> void:
	if _phase == Phase.IDLE:
		return
	var id: StringName = _match_id
	_set_phase(Phase.IDLE)
	match_cancelled.emit(id, reason)


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	if is_node_ready():
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.IDLE or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel(&"player")  # PROVISIONAL (R5: can the player give up?)
	elif _action_pressed(event, left_action):
		get_viewport().set_input_as_handled()
		saw_key(true)
	elif _action_pressed(event, right_action):
		get_viewport().set_input_as_handled()
		saw_key(false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			saw_key(true)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			saw_key(false)
			accept_event()


func _action_pressed(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action, false, true)


# --- View --------------------------------------------------------------------

func _build() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "PixelViewport"
	_viewport.size = PixelScene.BASE_SIZE
	_viewport.transparent_bg = false
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_pixels = PixelScene.new()
	_pixels.name = "PixelScene"
	_viewport.add_child(_pixels)

	var frame := Panel.new()
	frame.name = "Frame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_box := StyleBoxFlat.new()
	frame_box.bg_color = Palette.OUTLINE
	frame.add_theme_stylebox_override(&"panel", frame_box)
	add_child(frame)
	_view = TextureRect.new()
	_view.name = "PixelView"
	_view.texture = _viewport.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	var top_line := ColorRect.new()
	top_line.color = Palette.BRAND_YELLOW
	top_line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_bottom = 6
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_line)

	var hud := MarginContainer.new()
	hud.name = "Hud"
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		hud.add_theme_constant_override("margin_" + side, 28)
	hud.add_theme_constant_override(&"margin_top", 16)
	add_child(hud)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 24)
	hud.add_child(row)
	row.add_child(_side_panel(&"player", Palette.BRAND_YELLOW))
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_theme_constant_override(&"separation", 0)
	row.add_child(center)
	_ui["timer"] = _label("Timer", 40, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_ui["timer"])
	_ui["hint"] = _label("Hint", 22, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_ui["hint"])
	row.add_child(_side_panel(&"opponent", Palette.TEXT_MUTED))

	_ui["banner"] = _label("Banner", 72, Palette.BRAND_YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	var banner: Label = _ui["banner"]
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.add_theme_constant_override(&"outline_size", 18)
	add_child(banner)


func _side_panel(side: StringName, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "%sPanel" % String(side).capitalize()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.HUD_PANEL, 0.88)
	box.set_border_width_all(4)
	box.border_color = Palette.OUTLINE
	box.set_corner_radius_all(16)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 10
	box.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	var name_label := _label("Name", 26, accent, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_label)
	var count := _label("Count", 26, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	top.add_child(count)
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.custom_minimum_size = Vector2(0, 22)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.TRACK
	track.set_border_width_all(3)
	track.border_color = Palette.OUTLINE
	track.set_corner_radius_all(11)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Palette.BRAND_YELLOW if side == &"player" else Palette.BUTTON
	fill.set_border_width_all(3)
	fill.border_color = Palette.OUTLINE
	fill.set_corner_radius_all(11)
	bar.add_theme_stylebox_override(&"background", track)
	bar.add_theme_stylebox_override(&"fill", fill)
	column.add_child(bar)
	_ui[String(side) + "_name"] = name_label
	_ui[String(side) + "_count"] = count
	_ui[String(side) + "_bar"] = bar
	return panel


func _label(node_name: String, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.theme_type_variation = &"BoldLabel"
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	label.add_theme_constant_override(&"outline_size", 10)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Integer scale of the pixel view, centered; the dark frame fills the rest.
func _layout_view() -> void:
	if _view == null:
		return
	var base := Vector2(PixelScene.BASE_SIZE)
	var factor: int = maxi(1, int(floor(minf(size.x / base.x, size.y / base.y))))
	_view.size = base * factor
	_view.position = ((size - _view.size) * 0.5).floor()


## Current integer scale of the pixel art (tests).
func get_pixel_scale() -> int:
	return int(_view.size.x / PixelScene.BASE_SIZE.x) if _view != null else 0


func _animate(delta: float) -> void:
	if reduce_motion:
		_player_saw = _player_saw_target
	else:
		_player_saw = move_toward(_player_saw, _player_saw_target, delta * 14.0)
	_pixels.reduce_motion = reduce_motion
	_pixels.context = _context
	_pixels.player_cut = fposmod(_woods[&"player"], 1.0)
	_pixels.opponent_cut = fposmod(_woods[&"opponent"], 1.0)
	_pixels.player_pile = _whole(&"player")
	_pixels.opponent_pile = _whole(&"opponent")
	_pixels.player_saw = _player_saw
	_pixels.opponent_saw = sin(_opponent_saw_time) if _phase == Phase.RUNNING else 0.0


func _refresh_ui() -> void:
	if _ui.is_empty():
		return
	for side in [&"player", &"opponent"]:
		var key: String = String(side)
		(_ui[key + "_name"] as Label).text = _labels[0 if side == &"player" else 1]
		(_ui[key + "_count"] as Label).text = "Maderas: %d/%d" % [mini(_whole(side), _goal), _goal]
		var bar: ProgressBar = _ui[key + "_bar"]
		bar.max_value = _goal
		bar.value = minf(_woods[side], _goal)
	var timer: Label = _ui["timer"]
	var hint: Label = _ui["hint"]
	var banner: Label = _ui["banner"]
	banner.visible = _phase == Phase.COUNTDOWN or _phase == Phase.RESULT
	match _phase:
		Phase.IDLE:
			timer.text = "Reunión de aserrado"
			hint.text = "Esperando una partida…"
		Phase.COUNTDOWN:
			timer.text = _clock(_duration)
			hint.text = "Alterna ← → (o clic izq./der.) para aserrar"
			banner.text = str(int(ceil(countdown_seconds - _phase_time)))
		Phase.RUNNING:
			timer.text = _clock(maxf(_duration - _elapsed, 0.0)) if _duration > 0.0 else "Sin límite"
			hint.text = "¡Asierra! ← →   ·   Esc: rendirse"
		Phase.RESULT:
			hint.text = ""
			banner.text = {&"player": "¡Ganaste!", &"opponent": "Perdiste", &"tie": "Empate"}.get(_winner, "")


func _clock(seconds: float) -> String:
	var total: int = int(ceil(seconds))
	return "%d:%02d" % [floori(total / 60.0), total % 60] if seconds > 0.0 else "0:00"


func _whole(side: StringName) -> int:
	return int(floor(_woods[side] + 0.0001))


func _or_dash(text: String) -> String:
	return text if not text.strip_edges().is_empty() else "—"


func _clamped(value: float, minimum: float, label: String, strict: bool = false) -> float:
	if value < minimum or (strict and value <= 0.0):
		push_warning("SawingMinigame.start_match: %s %s clamped to %s." % [label, value, minimum])
		return minimum
	return value
