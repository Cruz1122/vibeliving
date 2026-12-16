extends Control
## Pause menu, concept B (7/12): Continuar, Opciones, Título and Salir as
## the segments of one glass band (menu_ring.gd, weapon-wheel style) over the blurred
## game; the middle names the pointed entry. The concept's Guardar is
## left out on purpose: the game only saves when sleeping (no manual save, see
## tests/integration/test_day_lock_flow.gd). Título asks to go back to the title,
## Salir to close the game; both lose the current day. It does not pause
## the tree itself (R1 does); it runs with PROCESS_MODE_ALWAYS so it keeps working
## while the game is paused. Destructive actions ask before they discard the day.
## Options are embedded and their intents are forwarded.
## Public API: game/presentation/menus/README.md.

## The player wants to go back to the game (button, `pause`, ui_cancel or ui_back).
signal resume_requested()
## The player confirmed that they want to quit to the title screen.
signal quit_requested()
## The player confirmed that they want to go back to the title screen.
signal title_requested()
## The player confirmed that they want to restore the last saved game.
signal load_game_requested()
## Forwarded from the embedded options screen.
signal volume_change_requested(channel: StringName, value: float)
## Forwarded from the embedded options screen.
signal mouse_sensitivity_change_requested(value: float)
## Forwarded from the embedded options screen.
signal fov_change_requested(degrees: float)
## Forwarded from the embedded options screen.
signal subtitles_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal bar_values_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal ui_scale_change_requested(scale: float)
## Forwarded from the embedded options screen.
signal reduce_motion_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal invert_y_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal fullscreen_change_requested(enabled: bool)
## Forwarded from the embedded options screen.
signal vsync_change_requested(enabled: bool)

enum DestructiveAction { NONE, TITLE, QUIT, LOAD_GAME }

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const CONFIRM_PANEL = preload("res://game/presentation/menus/confirm_panel.tscn")
## Key hints along the bottom (concept B). The close keys come from the `pause` action of
## the InputMap, so a remapped key and the pad in use are shown as they are.
const ControlsRemap = preload("res://game/presentation/menus/scripts/controls_remap.gd")
const HINTS: Array = [[["Ratón"], "Apuntar"], [["Enter"], "Elegir"]]
const CLOSE_ACTION: StringName = &"pause"

## UIX-007: the game only saves when the protagonist sleeps. # PROVISIONAL (R5: copy)
const QUIT_WARNING := "El juego guarda al dormir. Si sales ahora, pierdes el progreso del día actual."
const CONFIRM_WARNING := "El juego guarda al dormir. Si continúas, pierdes el progreso del día actual."

var _motion_off: bool = false
var _open_tween: Tween
var _can_load_game: bool = false
var _confirm: Control
var _pending_action: DestructiveAction = DestructiveAction.NONE
var _pending_button: Button

@onready var _main: Control = $Center
@onready var _dim: ColorRect = $Dim
@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _options: Control = $OptionsMenu
@onready var _resume: Button = %ResumeButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit: Button = %QuitButton
@onready var _title_button: Button = %TitleButton
@onready var _load_game_button: Button = %LoadGameButton
@onready var _ring: Container = %Ring
@onready var _quit_warning: Label = %QuitWarning


func _ready() -> void:
	_confirm = CONFIRM_PANEL.instantiate()
	_confirm.name = "Confirm"
	_confirm.visible = false
	_confirm.reduce_motion = _motion_off
	add_child(_confirm)
	_confirm.accepted.connect(_on_confirmation_accepted)
	_confirm.cancelled.connect(_on_confirmation_cancelled)
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_options_button.pressed.connect(show_options)
	_title_button.pressed.connect(func() -> void: _ask_confirmation(DestructiveAction.TITLE, "Título", _title_button))
	_load_game_button.pressed.connect(_request_load_game)
	_sync_load_game_visibility()
	_quit.pressed.connect(func() -> void: _ask_confirmation(DestructiveAction.QUIT, "Salir", _quit))
	_title_button.focus_entered.connect(_highlight_quit_warning.bind(true))
	_title_button.focus_exited.connect(_highlight_quit_warning.bind(false))
	_load_game_button.focus_entered.connect(_highlight_quit_warning.bind(true))
	_load_game_button.focus_exited.connect(_highlight_quit_warning.bind(false))
	_quit.focus_entered.connect(_highlight_quit_warning.bind(true))
	_quit.focus_exited.connect(_highlight_quit_warning.bind(false))
	_quit_warning.text = QUIT_WARNING
	_highlight_quit_warning(false)
	_options.back_requested.connect(show_main)
	_options.volume_change_requested.connect(volume_change_requested.emit)
	_options.mouse_sensitivity_change_requested.connect(mouse_sensitivity_change_requested.emit)
	_options.fov_change_requested.connect(fov_change_requested.emit)
	_options.subtitles_change_requested.connect(subtitles_change_requested.emit)
	_options.bar_values_change_requested.connect(bar_values_change_requested.emit)
	_options.ui_scale_change_requested.connect(ui_scale_change_requested.emit)
	_options.reduce_motion_change_requested.connect(reduce_motion_change_requested.emit)
	_options.invert_y_change_requested.connect(invert_y_change_requested.emit)
	_options.fullscreen_change_requested.connect(fullscreen_change_requested.emit)
	_options.vsync_change_requested.connect(vsync_change_requested.emit)
	visibility_changed.connect(_on_visibility_changed)
	_add_key_hints()
	show_main()
	if visible:
		_play_entrance()


## Rebuilds the hint caps; the close keys follow the current `pause` bindings.
func _fill_key_hints(row: HBoxContainer) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var hints: Array = HINTS.duplicate()
	var close_keys: Array[String] = []
	var close_pad: Array[String] = []
	if InputMap.has_action(CLOSE_ACTION):
		for event: InputEvent in InputMap.action_get_events(CLOSE_ACTION):
			if event is InputEventKey and close_keys.is_empty():
				close_keys.append(ControlsRemap.describe(event))
			elif event is InputEventJoypadButton and close_pad.is_empty():
				close_pad.append(ControlsRemap.describe(event))
	hints.append([close_keys if not close_keys.is_empty() else ["Esc"], "Cerrar"])
	if not close_pad.is_empty():
		hints.append([close_pad, "Cerrar (mando)"])
	for hint: Array in hints:
		row.add_child(KeyCap.hint(hint[0], hint[1], 22))


func _add_key_hints() -> void:
	var row := HBoxContainer.new()
	row.name = "KeyHints"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 40)
	_fill_key_hints(row)
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	row.offset_left = 60
	row.offset_top = -80
	row.offset_bottom = -40
	_main.visibility_changed.connect(func() -> void:
		row.visible = _main.visible
		if row.visible:
			_fill_key_hints(row))


## Shows the main pause buttons (also called when the options screen goes back).
func show_main() -> void:
	var from_options: bool = _options.visible
	_options.hide()
	_main.show()
	if is_visible_in_tree():
		var target: Button = _resume
		if from_options:
			target = _options_button
		_focus_if_shown.call_deferred(target)


## Shows or hides the load action based on whether a saved run can be restored.
func set_can_load_game(enabled: bool) -> void:
	_can_load_game = enabled
	if is_node_ready():
		_sync_load_game_visibility()


func _sync_load_game_visibility() -> void:
	_load_game_button.visible = _can_load_game
	var buttons: Array[Button] = _ring.get_buttons()
	if buttons.is_empty():
		return
	var first: Button = buttons.front()
	var last: Button = buttons.back()
	if _can_load_game:
		last.focus_neighbor_bottom = last.get_path_to(_load_game_button)
		last.focus_next = last.get_path_to(_load_game_button)
		_load_game_button.focus_neighbor_top = _load_game_button.get_path_to(last)
		_load_game_button.focus_previous = _load_game_button.get_path_to(last)
		_load_game_button.focus_next = _load_game_button.get_path_to(first)
		first.focus_previous = first.get_path_to(_load_game_button)
	else:
		last.focus_neighbor_bottom = last.get_path_to(first)
		last.focus_next = last.get_path_to(first)
		first.focus_neighbor_top = first.get_path_to(last)
		first.focus_previous = first.get_path_to(last)
		if _load_game_button.has_focus():
			_focus_if_shown.call_deferred(_resume)


func _request_load_game() -> void:
	if _can_load_game:
		_ask_confirmation(DestructiveAction.LOAD_GAME, "Cargar partida", _load_game_button)


func _ask_confirmation(action: DestructiveAction, accept_text: String, source: Button) -> void:
	if _confirm.is_open():
		return
	_pending_action = action
	_pending_button = source
	_main.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_main.hide()  # Like the options: only the frosted game behind the question.
	_confirm.open(CONFIRM_WARNING, accept_text)


func _on_confirmation_accepted() -> void:
	var action := _pending_action
	_close_confirmation()
	match action:
		DestructiveAction.TITLE:
			title_requested.emit()
		DestructiveAction.QUIT:
			quit_requested.emit()
		DestructiveAction.LOAD_GAME:
			if _can_load_game:
				load_game_requested.emit()


func _on_confirmation_cancelled() -> void:
	var source := _pending_button
	_close_confirmation()
	if is_instance_valid(source) and source.is_visible_in_tree():
		source.grab_focus()


func _close_confirmation() -> void:
	if _confirm != null:
		_confirm.close()
	if is_node_ready():
		_main.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		if _confirm != null and _confirm.visible == false and not is_options_open():
			_main.show()
	_pending_action = DestructiveAction.NONE
	_pending_button = null


## Opens the embedded options screen.
func show_options() -> void:
	_options.back_closes_page = false
	_main.hide()
	_options.show()


## True while the options screen is open.
func is_options_open() -> bool:
	return _options.visible


## Forwarded to the options screen (no intent emitted).
func set_volume(channel: StringName, value: float) -> void:
	_options.set_volume(channel, value)


## Forwarded to the options screen (no intent emitted).
func set_mouse_sensitivity(value: float) -> void:
	_options.set_mouse_sensitivity(value)


## Forwarded to the options screen (no intent emitted).
func set_fov(degrees: float) -> void:
	_options.set_fov(degrees)


## Forwarded to the options screen (no intent emitted).
func set_subtitles(enabled: bool) -> void:
	_options.set_subtitles(enabled)


## Forwarded to the options screen (no intent emitted).
func set_bar_values(enabled: bool) -> void:
	_options.set_bar_values(enabled)


## Forwarded to the options screen (no intent emitted).
func set_ui_scale(factor: float) -> void:
	_options.set_ui_scale(factor)


## Forwarded to the options screen (no intent emitted).
func set_invert_y(enabled: bool) -> void:
	_options.set_invert_y(enabled)


## Forwarded to the options screen (no intent emitted).
func set_fullscreen(enabled: bool) -> void:
	_options.set_fullscreen(enabled)


## Forwarded to the options screen (no intent emitted).
func set_vsync(enabled: bool) -> void:
	_options.set_vsync(enabled)


## Shows the toggle state in the options (no intent emitted) and turns the pause
## animations off or on (entrance, header wave, button juice).
func set_reduce_motion(enabled: bool) -> void:
	_options.set_reduce_motion(enabled)
	_motion_off = enabled
	_confirm.reduce_motion = enabled
	_header.reduce_motion = enabled
	for button in [_resume, _options_button, _title_button, _load_game_button, _quit]:
		button.reduce_motion = enabled
	_ring.reduce_motion = enabled


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_options_open() or _confirm.is_open():
		return  # Open child panels handle their own back action.
	var wants_back: bool = event.is_action_pressed(&"ui_cancel")
	for action in [&"pause", &"ui_back"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			wants_back = true
	if wants_back:
		get_viewport().set_input_as_handled()
		resume_requested.emit()


## Deferred focus: the host may hide the menu (or free it) in the same frame it was
## shown or added, e.g. R1 mounts it and hides it at once on the title. Grabbing focus
## then would steal it from the visible title (its first Enter did nothing).
func _focus_if_shown(target: Control) -> void:
	if is_instance_valid(target) and target.is_visible_in_tree():
		target.grab_focus()


## The warning is always on screen (muted); selecting Salir brightens it.
func _highlight_quit_warning(on: bool) -> void:
	_quit_warning.add_theme_color_override(&"font_color", Palette.TEXT if on else Palette.TEXT_MUTED)


func _on_visibility_changed() -> void:
	_close_confirmation()
	if visible:
		_options.hide()
		show_main()
		_play_entrance()


func _play_entrance() -> void:
	# The game behind blurs in and the panel pops in with a small bounce.
	if _open_tween != null:
		_open_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	var blur := _dim.material as ShaderMaterial
	if _motion_off or not is_inside_tree():
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		blur.set_shader_parameter(&"fade", 1.0)
		return
	_panel.scale = Vector2(0.84, 0.84)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.25)
