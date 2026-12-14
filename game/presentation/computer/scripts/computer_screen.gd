extends Control
## Vibecoding screen: the "Torre de control" dashboard, the timing bar, and the progress
## and quality of the active contract. It paints the state it receives and emits intents;
## it never decides if an attempt is a hit nor computes work or quality.
## Contract: docs/contracts/presentation_computer.md (status: proposed).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const TimingBar = preload("res://game/presentation/computer/scripts/timing_bar.gd")
const RuminationLiquid = preload("res://game/presentation/computer/scripts/rumination_liquid.gd")
const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")
const GradientPanel = preload("res://game/presentation/computer/scripts/gradient_panel.gd")
const ToolIcon = preload("res://game/presentation/computer/scripts/tool_icon.gd")

## The player pressed Enter with the indicator at [param indicator_position] (0.0 left
## end, 1.0 right end) during crossing [param crossing_index] of the bar. Every press
## is emitted; the session decides which ones count (one per crossing under the
## elucubración buff).
signal attempt_requested(indicator_position: float, crossing_index: int)
## The player wants to leave the station (E, Escape or the button).
signal computer_close_requested()
## The player chose a project from the multi-project picker before starting a session.
signal project_selected(contract_id: StringName)
## Sound hook: a result was shown. [param cue] is &"hit" or &"miss". No audio is
## approved yet, so the screen plays nothing by itself.
signal feedback_cue_requested(cue: StringName)

## Logical size of the monitor (16:10). # PROVISIONAL (R5: screen size)
const SCREEN_SIZE := Vector2(1600, 1000)
const UNKNOWN_TEXT := "—"
const HINT_RUNNING := "cuando el indicador cruce la zona de acierto"
const HINT_ELUCUBRATION := "en cualquier punto: con la elucubración toda la barra vale"
const HINT_STOPPED := "Sesión detenida"
const HINT_NO_ZONE := "Preparando la sesión…"
const HINT_NO_CONTRACT := "No hay ningún proyecto activo: acepta uno en el celular"
const HINT_PICK_PROJECT := "Elige un proyecto para empezar"
const HINT_BLOCKED := "Son las 04:00: debes dormir para seguir trabajando"
const RESULT_TEXTS: Dictionary[StringName, String] = {
	&"": "",
	&"pending": "…",
	&"hit": "¡Acierto!",
	&"miss": "Fallo",
}
## Fonts tried, in order, for the terminal look of level II. System fonts: nothing is
## shipped; if none is installed the default font is used.
const TERMINAL_FONTS: PackedStringArray = ["Consolas", "Cascadia Mono", "DejaVu Sans Mono", "Liberation Mono", "Menlo", "Courier New", "monospace"]
const RESULT_COLORS: Dictionary[StringName, Color] = {
	&"": Palette.TEXT_MUTED,
	&"pending": Palette.TEXT_MUTED,
	&"hit": Palette.ACCENT,
	&"miss": Palette.TEXT,
}

## Seconds of the progress and quality animation. # PROVISIONAL (R5: progress animation)
@export var progress_duration: float = 0.35
## Seconds the flash of a result stays. # PROVISIONAL (R5: feedback duration)
@export var flash_seconds: float = 0.35
## Seconds a new zone width takes to slide from the old one. Off with reduce_motion.
## # PROVISIONAL (R5: zone resize animation)
@export var zone_resize_seconds: float = 0.25
## Accessibility: no fades, no screen tint and no sliding bars. The indicator still
## moves because it is the game, and every result keeps its frame, text and mark.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		# A live toggle from Options must calm a decoy already on the bar.
		if is_node_ready():
			_apply_decoy()
			_bar.elucubration_motion = not value
			_progress_liquid.motion = not value

var _tool_level: int = 0
var _applied_tool_level: int = -1
var _progress: float = 0.0
## The progress bar drawn as the HUD rumination bar while the buff lasts.
var _progress_liquid: ColorRect = RuminationLiquid.new()
var _progress_look: float = 0.0
var _progress_look_tween: Tween
## Negative while no quality was received.
var _quality: float = -1.0
var _zone_width: float = 0.0
## Until R2 sends one. # PROVISIONAL (R5: zone position)
var _zone_center: float = 0.5
## Psychosis decoy received from R2; 0 width while there is none.
var _decoy_width: float = 0.0
var _decoy_center: float = 0.5
## 0.0 while no sweep time was received; the bar keeps its own default then.
var _crossing_seconds: float = 0.0
var _elucubration: bool = false
var _contract_id: StringName = &""
var _client_name: String = ""
var _contract_title: String = ""
var _deadline_label: String = ""
var _session_active: bool = false
var _stop_reason: String = ""
var _blocked: bool = false
var _block_message: String = ""
var _feedback: StringName = &""
## ENTER hand: the drawn node, the tween of the last press and how many presses it showed.
var _enter_hand: Control
var _hand_tween: Tween
var _hand_presses: int = 0
## Frame in which the screen was shown: the key that opened it must not close it.
var _shown_frame: int = -1
var _bars_tween: Tween
var _flash_tween: Tween
var _terminal_theme: Theme
var _project_choices: Array[Dictionary] = []
var _project_picker_host: CenterContainer
var _project_picker: PanelContainer
var _project_list: VBoxContainer

@onready var _monitor: Control = %Monitor
@onready var _title_bar: GradientPanel = %TitleBar
@onready var _tool_icon: ToolIcon = %ToolIcon
@onready var _tool_name: Label = %ToolLabel
@onready var _dock: PanelContainer = %Dock
@onready var _contract_header: Label = %ContractLabel
@onready var _close_button: Button = %CloseButton
@onready var _app: PanelContainer = %ControlTowerApp
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _progress_value: Label = %ProgressValue
@onready var _quality_bar: ProgressBar = %QualityBar
@onready var _quality_value: Label = %QualityValue
@onready var _enter_key: Control = %EnterKey
@onready var _hint: Label = %HintLabel
@onready var _result: Label = %ResultLabel
@onready var _bar: Control = %TimingBar
@onready var _flash: Panel = %Flash
@onready var _stack: VBoxContainer = %MetersInset.get_parent()
@onready var _meters: HBoxContainer = %Meters
@onready var _texts: HBoxContainer = %Texts

## Height of the row under the bar (ENTER, hint, result): the same with or without the
## ENTER key, so the dock never jumps. (#178)
const TEXT_ROW_HEIGHT := UiTokens.SPACE_6 + UiTokens.SPACE_3
const METER_HEIGHT := UiTokens.SPACE_5
const VALUE_WIDTH := 112
const RESULT_WIDTH := 220
## Inner corner of the dock: the monitor frame radius minus its border.
const DOCK_RADIUS := UiTokens.RADIUS_L - UiTokens.BORDER
## The hand that presses ENTER (ART-002): its drawn size, how far it moves toward the
## key and the seconds of the push and the release. # PROVISIONAL (R5: hand timing)
const HAND_SIZE := Vector2(28.0, 22.0)
const HAND_PRESS_DISTANCE := 8.0
const HAND_PRESS_SECONDS := 0.05
const HAND_RELEASE_SECONDS := 0.09


func _ready() -> void:
	_shown_frame = Engine.get_process_frames()
	_build_enter_hand()
	_build_project_picker()
	_close_button.pressed.connect(func() -> void: computer_close_requested.emit())
	_flash.hide()
	_title_bar.set_content_margins(UiTokens.SPACE_4, 0, UiTokens.SPACE_3, 0)
	_apply_layout()
	_apply_tool()
	_bar.set_zone(_zone_width, _zone_center)
	_apply_decoy()
	if _crossing_seconds > 0.0:
		_bar.set_crossing_seconds(_crossing_seconds)
	_bar.set_elucubration(_elucubration)
	_progress_liquid.name = "ProgressLiquid"
	_progress_liquid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_progress_liquid.motion = not reduce_motion
	_progress_bar.add_child(_progress_liquid, false, Node.INTERNAL_MODE_FRONT)
	_progress_bar.value_changed.connect(_sync_progress_liquid.unbind(1))
	_apply_contract()
	_apply_values(true)
	_sync_progress_liquid()
	_sync_progress_look()
	_apply_project_choices()
	_apply_session()
	_apply_feedback()
	if _session_active:
		_release_focus()


func _process(delta: float) -> void:
	if is_session_running() and is_visible_in_tree():
		_bar.advance(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_visible_in_tree():
		_shown_frame = Engine.get_process_frames()
		if _session_active:
			_release_focus()
		else:
			_focus_project_picker(&"")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _is_leave(event) and Engine.get_process_frames() != _shown_frame:
		get_viewport().set_input_as_handled()
		computer_close_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _is_enter(event):
		if not is_session_running():
			return
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			_attempt()
	elif _is_leave(event):
		get_viewport().set_input_as_handled()
		if Engine.get_process_frames() != _shown_frame:
			computer_close_requested.emit()


# --- State in ----------------------------------------------------------------

## Width of the target zone as a share of the bar (0.0-1.0). Received, never computed:
## difficulty, stress and tool already applied. Until the first call no session runs.
func set_zone(width: float) -> void:
	if is_nan(width):
		push_warning("ComputerScreen.set_zone: NaN ignored.")
		return
	_zone_width = clampf(width, 0.0, 1.0)
	if is_node_ready():
		var slide: bool = not reduce_motion and is_visible_in_tree()
		_bar.set_zone(_zone_width, _zone_center, zone_resize_seconds if slide else 0.0)
		_apply_session()


## Middle of the target zone (0.0-1.0). It stays there until the next call.
func set_zone_center(center: float) -> void:
	if is_nan(center):
		push_warning("ComputerScreen.set_zone_center: NaN ignored.")
		return
	_zone_center = clampf(center, 0.0, 1.0)
	if is_node_ready():
		_bar.set_zone(_zone_width, _zone_center)


## Psychosis decoy (from R2): a second zone of [param width] around [param center]
## that flickers and never counts. R2 already judges an attempt inside it as a
## miss; the screen only paints it. A width of 0 removes it, whatever the center.
## With reduce_motion it stays still at half strength.
func set_decoy_zone(width: float, center: float) -> void:
	if is_nan(width) or (width > 0.0 and is_nan(center)):
		push_warning("ComputerScreen.set_decoy_zone: NaN ignored.")
		return
	_decoy_width = clampf(width, 0.0, 1.0)
	if _decoy_width > 0.0:
		_decoy_center = clampf(center, 0.0, 1.0)
	if is_node_ready():
		_apply_decoy()


## Start and end of the received decoy, 0.0-1.0; zero length while there is none.
func get_decoy_zone() -> Vector2:
	return _bar.get_decoy() if is_node_ready() else Vector2.ZERO


## Seconds one sweep of the bar takes now, received from the session after each
## attempt. The domain owns the ramp and its floor; the screen only forwards it.
func set_crossing_seconds(seconds: float) -> void:
	if is_nan(seconds):
		push_warning("ComputerScreen.set_crossing_seconds: NaN ignored.")
		return
	_crossing_seconds = seconds
	if is_node_ready():
		_bar.set_crossing_seconds(seconds)


## Start and end of the received zone, 0.0-1.0 (the painted one may still be
## sliding, or be the whole bar while elucubration is active).
func get_zone() -> Vector2:
	return _bar.get_zone() if is_node_ready() else Vector2.ZERO


## Elucubration of the player (from R2): while active the whole bar is painted as
## valid, with the elucubration color and its own label. Only a look: Enter keeps
## emitting the position and R2 decides the hit. The received zone is kept.
func set_elucubration_active(active: bool) -> void:
	if active == _elucubration:
		return
	_elucubration = active
	if is_node_ready():
		_bar.set_elucubration(active)
		_sync_progress_look()
		_apply_session()


func is_elucubration_active() -> bool:
	return _elucubration


## Opens or closes the session. Opening puts the indicator at the left end and needs an
## active contract. [param reason] is shown while it is closed ("" = generic text).
## Repeating the current value changes nothing.
func set_session_active(active: bool, reason: String = "") -> void:
	var starting: bool = active and not _session_active and _contract_id != &""
	_stop_reason = reason
	_session_active = starting or (active and _session_active)
	if not is_node_ready():
		return
	if starting:
		_feedback = &""
		_bar.reset()
		_apply_feedback()
		_release_focus()
	elif not _session_active:
		_drop_pending()
	_apply_session()


## The 04:00 limit (GDD table 14): while blocked the indicator stops, Enter does nothing
## and the screen asks to sleep. The session stays as it was. [param message] replaces
## the default text.
func set_progress_blocked(blocked: bool, message: String = "") -> void:
	_blocked = blocked
	_block_message = message
	if is_node_ready():
		if blocked:
			_drop_pending()
		_apply_session()


## True while the 04:00 limit is shown.
func is_progress_blocked() -> bool:
	return _blocked


## True while the indicator moves and Enter counts (session, contract, zone, no block).
func is_session_running() -> bool:
	return _session_active and _zone_width > 0.0 and not _blocked


## Result of the last attempt, decided by R2. Paints it and emits the sound hook.
func show_attempt_result(hit: bool) -> void:
	if not is_node_ready() or not is_visible_in_tree():
		return
	_feedback = &"hit" if hit else &"miss"
	_bar.show_result(hit)
	_apply_feedback()
	_play_flash()
	feedback_cue_requested.emit(_feedback)


## &"" (none), &"pending" (attempt without result yet), &"hit" or &"miss".
func get_feedback() -> StringName:
	return _feedback


## Work done on the active contract, 0.0-1.0. NaN is ignored with a warning.
func set_progress(value: float) -> void:
	if is_nan(value):
		push_warning("ComputerScreen.set_progress: NaN ignored.")
		return
	_progress = clampf(value, 0.0, 1.0)
	if is_node_ready():
		_apply_values()


func get_progress() -> float:
	return _progress


## Quality of the active contract, 0.0-1.0. NaN is ignored with a warning.
func set_quality(value: float) -> void:
	if is_nan(value):
		push_warning("ComputerScreen.set_quality: NaN ignored.")
		return
	_quality = clampf(value, 0.0, 1.0)
	if is_node_ready():
		_apply_values()


## Last accepted quality, or -1.0 before the first one.
func get_quality() -> float:
	return _quality


## Active contract, shown in the header. [param deadline_label] comes formatted.
func set_contract(contract_id: StringName, client_name: String, title: String, deadline_label: String) -> void:
	if contract_id == &"":
		clear_contract()
		return
	# Work and quality belong to one contract. The first contract keeps what the
	# owner set before it (the screen may be fed before it is ready).
	if _contract_id != &"" and contract_id != _contract_id:
		_reset_values()
	_contract_id = contract_id
	_client_name = client_name
	_contract_title = title
	_deadline_label = deadline_label
	if is_node_ready():
		_apply_contract()
		_apply_values()
		_apply_project_choices()
		_apply_session()


## No active contract: values hidden, empty dashboard and session closed.
func clear_contract() -> void:
	_contract_id = &""
	_client_name = ""
	_contract_title = ""
	_deadline_label = ""
	_project_choices.clear()
	_reset_values()
	_session_active = false
	_stop_reason = ""
	if is_node_ready():
		_drop_pending()
		_apply_contract()
		_apply_values()
		_apply_project_choices()
		_apply_session()


## Workable projects offered when more than one is open (active or late with work left).
## Each dictionary uses {id, client, title, deadline, progress, late}. Picking a button
## only emits [signal project_selected]; the consumer owns which contract starts.
func set_project_choices(projects: Array) -> void:
	var previous := _project_choices
	_project_choices = []
	for raw: Variant in projects:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		var id := StringName(str(entry.get("id", &"")))
		if id == &"":
			continue
		_project_choices.append({
			"id": id,
			"client": str(entry.get("client", "")),
			"title": str(entry.get("title", "")),
			"deadline": str(entry.get("deadline", "")),
			"progress": clampf(float(entry.get("progress", 0.0)), 0.0, 1.0),
			"late": bool(entry.get("late", false)),
		})
	# The consumer re-pushes the list on every clock tick (T-524); an unchanged list
	# must not rebuild the buttons and drop the focus the player is holding.
	if is_node_ready() and _project_choices != previous:
		_apply_project_choices()
		_apply_session()


func get_project_choices() -> Array[Dictionary]:
	return _project_choices.duplicate(true)


## True while more than one workable project is offered and no contract is active yet.
func is_project_picker_visible() -> bool:
	return _project_choices.size() > 1 and _contract_id == &"" and not _session_active


func _reset_values() -> void:
	_progress = 0.0
	_quality = -1.0


func get_contract_id() -> StringName:
	return _contract_id


## Tool look 0-3 (clamped with a warning). Repaints the same nodes: the session, the
## values, the monitor frame and the layout stay as they were. See tool_styles.gd.
func set_tool_level(level: int) -> void:
	if level < 0 or level >= ToolStyles.LEVELS.size():
		push_warning("ComputerScreen.set_tool_level: %d clamped to 0-3." % level)
	var clamped: int = clampi(level, 0, ToolStyles.LEVELS.size() - 1)
	if clamped == _tool_level and (not is_node_ready() or _applied_tool_level == clamped):
		return
	_tool_level = clamped
	if is_node_ready():
		_apply_tool()


func get_tool_level() -> int:
	return _tool_level


# --- Internals ---------------------------------------------------------------

func _apply_decoy() -> void:
	_bar.decoy_flicker = not reduce_motion
	_bar.elucubration_motion = not reduce_motion
	_bar.set_decoy(_decoy_width, _decoy_center)


func _attempt() -> void:
	if not _bar.try_attempt():
		return
	_feedback = &"pending"
	_apply_feedback()
	_press_enter_hand()
	# Last statement: the consumer may answer or close the session inside the signal.
	attempt_requested.emit(_bar.get_indicator_position(), _bar.get_crossing_index())


## Enter is the only input of the minigame (VIB-003), so "ui_accept" and "ui_confirm"
## do not work here: they also accept Space. The dedicated `attempt` action is Enter only.
func _is_enter(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null and (key.ctrl_pressed or key.alt_pressed or key.meta_pressed):
		return false
	return event.is_action_pressed(&"attempt")


## The interact key (E) or Escape. The left click stays free for the interface.
func _is_leave(event: InputEvent) -> bool:
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		return true
	if InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back"):
		return true
	return event.is_action_pressed(&"ui_cancel")


## A focused control elsewhere would receive Enter before this screen.
func _release_focus() -> void:
	if is_inside_tree() and is_visible_in_tree():
		get_viewport().gui_release_focus()


## True while the hand is moving toward ENTER or back.
func is_hand_pressing() -> bool:
	return _hand_tween != null and _hand_tween.is_running()


## Presses the hand has shown since the screen was built (one per attempt).
func get_hand_press_count() -> int:
	return _hand_presses


## The session ignored the last press, so no result will come: clears the pending
## mark and text. A press that already has a result keeps it.
func discard_pending_attempt() -> void:
	_drop_pending()


func _drop_pending() -> void:
	_bar.drop_pending()
	if _feedback == &"pending":
		_feedback = &""
		_apply_feedback()


## A hand beside ENTER, drawn in code so it follows the palette. It sits in a slot of the
## ENTER row, so showing it never moves the row.
func _build_enter_hand() -> void:
	var slot := Control.new()
	slot.name = &"EnterHandSlot"
	slot.custom_minimum_size = HAND_SIZE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.visible = false
	_enter_hand = Control.new()
	_enter_hand.name = &"EnterHand"
	_enter_hand.size = HAND_SIZE
	_enter_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enter_hand.draw.connect(_draw_enter_hand)
	slot.add_child(_enter_hand)
	_enter_key.add_sibling(slot)
	_enter_hand.unique_name_in_owner = true
	_enter_hand.owner = self


## Index finger pointing at the key (left), palm and thumb behind it.
func _draw_enter_hand() -> void:
	var fill := Palette.TEXT_MUTED
	var edge := Palette.PANEL_BORDER
	for part: Rect2 in [Rect2(0, 7, 14, 6), Rect2(11, 3, 17, 16), Rect2(13, 17, 9, 5)]:
		_enter_hand.draw_rect(part, fill)
		_enter_hand.draw_rect(part, edge, false, 1.0)


func _press_enter_hand() -> void:
	_hand_presses += 1
	if _hand_tween != null:
		_hand_tween.kill()
	_enter_hand.position = Vector2.ZERO
	if reduce_motion or not is_inside_tree():
		return
	_hand_tween = create_tween()
	_hand_tween.tween_property(_enter_hand, "position:x", -HAND_PRESS_DISTANCE, HAND_PRESS_SECONDS)
	_hand_tween.tween_property(_enter_hand, "position:x", 0.0, HAND_RELEASE_SECONDS)


func _apply_tool() -> void:
	_applied_tool_level = _tool_level
	var tool: Dictionary = ToolStyles.LEVELS[_tool_level]
	_tool_name.text = tool["name"]
	_tool_icon.level = _tool_level
	_title_bar.set_fill(PackedColorArray([tool["chrome"]]))
	var dock := StyleBoxFlat.new()
	dock.bg_color = tool["dock"]
	dock.content_margin_left = UiTokens.SPACE_5
	dock.content_margin_right = UiTokens.SPACE_5
	dock.content_margin_top = UiTokens.SPACE_4
	dock.content_margin_bottom = UiTokens.SPACE_4
	dock.corner_radius_bottom_left = DOCK_RADIUS
	dock.corner_radius_bottom_right = DOCK_RADIUS
	var line: Color = tool["dock_line"]
	if line.a > 0.0:
		dock.border_color = line
		dock.border_width_top = UiTokens.BORDER
	_dock.add_theme_stylebox_override(&"panel", dock)
	_bar.set_style(tool["timing"])
	_app.set_style(tool["dashboard"], tool["look"])
	_monitor.theme = _get_terminal_theme() if tool["mono"] else null


## Bottom strip (#178): one gap scale, the meters and the text row aligned with the
## track of the timing bar, every row the same height on its own.
func _apply_layout() -> void:
	_stack.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	_meters.add_theme_constant_override(&"separation", UiTokens.SPACE_6)
	_texts.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_texts.custom_minimum_size.y = TEXT_ROW_HEIGHT
	for inset: MarginContainer in [%MetersInset, %TextsInset]:
		inset.add_theme_constant_override(&"margin_left", int(TimingBar.SIDE_ROOM))
		inset.add_theme_constant_override(&"margin_right", int(TimingBar.SIDE_ROOM))
	for bar: ProgressBar in [_progress_bar, _quality_bar]:
		bar.custom_minimum_size.y = METER_HEIGHT
		(bar.get_parent() as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
		bar.add_theme_stylebox_override(&"background", _meter_box(Palette.TRACK, true))
		bar.add_theme_stylebox_override(&"fill", _meter_box(Palette.ACCENT if bar == _progress_bar else Palette.TEXT_MUTED, false))
	for value: Label in [_progress_value, _quality_value]:
		value.custom_minimum_size.x = VALUE_WIDTH
		value.add_theme_font_size_override(&"font_size", FontSizes.bold(UiTokens.SUBTITLE))
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for title: Label in [_progress_bar.get_parent().get_child(0), _quality_bar.get_parent().get_child(0)]:
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var key := UiTokens.box(Palette.PANEL_BORDER, UiTokens.RADIUS_M, UiTokens.SPACE_4, UiTokens.SPACE_1)
	key.set_border_width_all(UiTokens.BORDER)
	key.border_color = Palette.TEXT_MUTED
	_enter_key.add_theme_stylebox_override(&"panel", key)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# The result sits in the row, same height and center line as ENTER and the hint.
	_result.custom_minimum_size = Vector2(RESULT_WIDTH, 0)
	_result.size_flags_vertical = Control.SIZE_FILL
	_result.add_theme_font_size_override(&"font_size", FontSizes.bold(UiTokens.SUBTITLE))


## Plain meter: track with the hairline panel border, flat fill, the bar radius.
func _meter_box(color: Color, track: bool) -> StyleBoxFlat:
	var box := UiTokens.box(color, UiTokens.RADIUS_L, 0, 0)
	if track:
		box.set_border_width_all(UiTokens.BORDER)
		box.border_color = Palette.PANEL_BORDER
	return box


## Monospaced fonts for the whole monitor (terminal look). Built once.
func _get_terminal_theme() -> Theme:
	if _terminal_theme == null:
		var mono := SystemFont.new()
		mono.font_names = TERMINAL_FONTS
		var bold := FontVariation.new()
		bold.base_font = mono
		bold.variation_embolden = 0.7
		_terminal_theme = Theme.new()
		_terminal_theme.default_font = mono
		for type in [&"BoldLabel", &"Button"]:
			_terminal_theme.set_font(&"font", type, bold)
	return _terminal_theme


func _apply_contract() -> void:
	_app.set_client(_client_name)
	if _contract_id == &"":
		_contract_header.text = "Sin proyecto activo"
		return
	var parts: PackedStringArray = []
	for text in [_client_name, _contract_title, "" if _deadline_label.is_empty() else "Entrega: %s" % _deadline_label]:
		if not text.is_empty():
			parts.append(text)
	_contract_header.text = " — ".join(parts)


func _apply_values(instant: bool = false) -> void:
	var known: bool = _contract_id != &""
	var progress: float = _progress if known else 0.0
	var quality: float = maxf(_quality, 0.0) if known else 0.0
	_progress_value.text = _progress_text(_progress) if known else UNKNOWN_TEXT
	_quality_value.text = _quality_text(_quality) if known and _quality >= 0.0 else UNKNOWN_TEXT
	_app.set_reveal(progress)
	if _bars_tween != null:
		_bars_tween.kill()
	if instant or reduce_motion or progress_duration <= 0.0 or not is_inside_tree():
		_progress_bar.value = progress
		_quality_bar.value = quality
		return
	_bars_tween = create_tween().set_parallel()
	_bars_tween.tween_property(_progress_bar, "value", progress, progress_duration)
	_bars_tween.tween_property(_quality_bar, "value", quality, progress_duration)


## Under elucubration only the liquid shows: the bar's own green would tint its glass.
## The change crossfades with the timing bar transform, and the liquid rises to the
## progress on the way in.
func _sync_progress_look() -> void:
	if _progress_look_tween != null:
		_progress_look_tween.kill()
		_progress_look_tween = null
	var target: float = 1.0 if _elucubration else 0.0
	if is_equal_approx(_progress_look, target) or reduce_motion or not is_inside_tree():
		_set_progress_look(target)
		return
	_progress_look_tween = create_tween()
	_progress_look_tween.tween_method(_set_progress_look, _progress_look, target, TimingBar.TRANSFORM_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _set_progress_look(blend: float) -> void:
	_progress_look = blend
	_progress_liquid.visible = blend > 0.0
	_progress_liquid.modulate.a = blend
	_progress_bar.self_modulate.a = 1.0 - blend
	_sync_progress_liquid()


func _sync_progress_liquid() -> void:
	var span: float = _progress_bar.max_value - _progress_bar.min_value
	var ratio: float = (_progress_bar.value - _progress_bar.min_value) / span if span > 0.0 else 0.0
	_progress_liquid.value = ratio * _progress_look


## Whole percent. "100%" only when the work is complete.
func _progress_text(value: float) -> String:
	return "%d%%" % (100 if value >= 1.0 else mini(roundi(value * 100.0), 99))


## One decimal when needed: a single miss can change less than one point.
func _quality_text(value: float) -> String:
	var tenths: int = roundi(value * 1000.0)
	if tenths % 10 == 0:
		return "%d%%" % floori(tenths / 10.0)
	return "%d,%d%%" % [floori(tenths / 10.0), tenths % 10]


func _apply_session() -> void:
	_bar.set_running(is_session_running())
	_enter_key.visible = is_session_running()
	_enter_hand.get_parent().visible = is_session_running()
	if _project_picker_host != null:
		_project_picker_host.visible = is_project_picker_visible()
	if _blocked:
		_hint.text = _block_message if not _block_message.is_empty() else HINT_BLOCKED
	elif is_session_running():
		_hint.text = HINT_ELUCUBRATION if _elucubration else HINT_RUNNING
	elif is_project_picker_visible():
		_hint.text = _stop_reason if not _stop_reason.is_empty() else HINT_PICK_PROJECT
	elif _contract_id == &"":
		_hint.text = HINT_NO_CONTRACT
	elif _session_active:
		_hint.text = HINT_NO_ZONE
	else:
		_hint.text = _stop_reason if not _stop_reason.is_empty() else HINT_STOPPED


func _build_project_picker() -> void:
	_project_picker_host = CenterContainer.new()
	_project_picker_host.name = &"ProjectPickerHost"
	_project_picker_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_project_picker_host.visible = false
	_project_picker_host.mouse_filter = Control.MOUSE_FILTER_STOP
	_monitor.add_child(_project_picker_host)
	_monitor.move_child(_project_picker_host, _flash.get_index())

	_project_picker = PanelContainer.new()
	_project_picker.name = &"ProjectPicker"
	_project_picker.custom_minimum_size = Vector2(760, 0)
	var panel_box := UiTokens.box(Palette.PANEL, UiTokens.RADIUS_L, UiTokens.SPACE_5, UiTokens.SPACE_4)
	panel_box.set_border_width_all(UiTokens.BORDER)
	panel_box.border_color = Palette.PANEL_BORDER
	_project_picker.add_theme_stylebox_override(&"panel", panel_box)
	_project_picker_host.add_child(_project_picker)
	_project_picker.unique_name_in_owner = true
	_project_picker.owner = self

	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_project_picker.add_child(column)

	var heading := Label.new()
	heading.text = "Elige un proyecto para vibecodear"
	heading.theme_type_variation = &"BoldLabel"
	heading.add_theme_color_override(&"font_color", Palette.TEXT)
	heading.add_theme_font_size_override(&"font_size", FontSizes.bold(UiTokens.SUBTITLE))
	column.add_child(heading)

	var subheading := Label.new()
	subheading.text = "Selecciona el contrato que quieres trabajar en esta sesión."
	subheading.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	column.add_child(subheading)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_project_list = VBoxContainer.new()
	_project_list.name = &"ProjectList"
	_project_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_list.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	scroll.add_child(_project_list)
	_project_list.unique_name_in_owner = true
	_project_list.owner = self


func _apply_project_choices() -> void:
	if _project_picker_host == null or _project_list == null:
		return
	var focused_id := _focused_project_id()
	for child: Node in _project_list.get_children():
		_project_list.remove_child(child)
		child.queue_free()
	var show_picker := is_project_picker_visible()
	_project_picker_host.visible = show_picker
	if not show_picker:
		return
	var normal := _picker_button_box(Palette.BACKGROUND, Palette.PANEL_BORDER)
	var hover := _picker_button_box(Palette.PANEL_BORDER, Palette.ACCENT)
	var pressed := _picker_button_box(Palette.BUTTON_PRESSED, Palette.ACCENT)
	var focus := _picker_button_box(Palette.BACKGROUND, Palette.ACCENT)
	focus.set_border_width_all(UiTokens.BORDER * 2)
	for entry: Dictionary in _project_choices:
		var button := Button.new()
		var contract_id: StringName = entry["id"]
		button.text = _project_choice_caption(entry)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Focusable so ui_up/ui_down/ui_accept (keyboard and gamepad) work. Enter is
		# safe here: no session runs while the picker is up, so `attempt` is inert.
		button.focus_mode = Control.FOCUS_ALL
		button.set_meta(&"contract_id", contract_id)
		button.custom_minimum_size = Vector2(0, 56)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_color_override(&"font_color", Palette.TEXT)
		button.add_theme_color_override(&"font_hover_color", Palette.TEXT)
		button.add_theme_color_override(&"font_pressed_color", Palette.BACKGROUND)
		button.add_theme_stylebox_override(&"normal", normal)
		button.add_theme_stylebox_override(&"hover", hover)
		button.add_theme_stylebox_override(&"pressed", pressed)
		button.add_theme_stylebox_override(&"focus", focus)
		button.pressed.connect(func() -> void: project_selected.emit(contract_id))
		_project_list.add_child(button)
	_focus_project_picker(focused_id)


func _focused_project_id() -> StringName:
	if _project_list == null or not is_inside_tree():
		return &""
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control != null and owner_control.get_parent() == _project_list and owner_control.has_meta(&"contract_id"):
		return owner_control.get_meta(&"contract_id")
	return &""


## Puts the keyboard/gamepad focus on [param preferred_id]'s row, or the first row.
func _focus_project_picker(preferred_id: StringName) -> void:
	if _project_list == null or not is_project_picker_visible() or not is_visible_in_tree():
		return
	var first: Button
	for child: Node in _project_list.get_children():
		var button := child as Button
		if button == null or button.is_queued_for_deletion():
			continue
		if first == null:
			first = button
		if preferred_id != &"" and button.get_meta(&"contract_id", &"") == preferred_id:
			button.grab_focus()
			return
	if first != null:
		first.grab_focus()


func _picker_button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := UiTokens.box(fill, UiTokens.RADIUS_M, UiTokens.SPACE_4, UiTokens.SPACE_2)
	box.set_border_width_all(UiTokens.BORDER)
	box.border_color = border
	return box


func _project_choice_caption(entry: Dictionary) -> String:
	var parts: PackedStringArray = []
	var client: String = entry.get("client", "")
	var title: String = entry.get("title", "")
	var header := "%s — %s" % [client, title] if not client.is_empty() and not title.is_empty() else (title if not title.is_empty() else client)
	if not header.is_empty():
		parts.append(header)
	parts.append(_progress_text(float(entry.get("progress", 0.0))))
	if bool(entry.get("late", false)):
		parts.append("Atrasado")
	var deadline: String = entry.get("deadline", "")
	if not deadline.is_empty():
		parts.append("Entrega: %s" % deadline)
	return " · ".join(parts)


func _apply_feedback() -> void:
	_result.text = RESULT_TEXTS[_feedback]
	_result.add_theme_color_override(&"font_color", RESULT_COLORS[_feedback])


## Hit: thin green frame (the action green) and a soft tint. Miss: thick frame of the
## muted text color, no tint. The result text and the mark (check or cross) tell them
## apart without color.
func _play_flash() -> void:
	var hit: bool = _feedback == &"hit"
	var color: Color = Palette.ACCENT if hit else Palette.TEXT_MUTED
	var box := StyleBoxFlat.new()
	box.draw_center = hit and not reduce_motion
	box.bg_color = Color(color, 0.14)  # PROVISIONAL (R5: flash intensity)
	box.border_color = color
	box.set_border_width_all(UiTokens.SPACE_2 if hit else UiTokens.SPACE_4)
	box.set_corner_radius_all(UiTokens.RADIUS_L + UiTokens.BORDER)
	_flash.add_theme_stylebox_override(&"panel", box)
	_flash.modulate.a = 1.0
	_flash.show()
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	if reduce_motion:
		_flash_tween.tween_interval(maxf(flash_seconds, 0.01))
	else:
		_flash_tween.tween_property(_flash, "modulate:a", 0.0, maxf(flash_seconds, 0.01))
	_flash_tween.tween_callback(_flash.hide)
