extends Control
## Title screen (GCD mockup, with life): a living 3D background, the curved
## animated "VibeLiving" logo with floating tool tiles, the green "Haz clic para
## comenzar" button with a pulse and a shine, and the slogan.
## Once R1 passes the state of the save (set_save_status), the start button gives way
## to the entries "Cargar partida", "Nueva partida", "Opciones" and "Salir" (UIX-002). The menu never reads files.
## On start it emits the intent and plays an exit transition: the menu flies
## toward the camera and fades, revealing the game behind it.
## Public API: game/presentation/menus/README.md.

## The player wants to start: start button, a click anywhere, or ui_accept / ui_confirm.
## Emitted once per title session (call reset_title() to show the title again), and
## only while R1 has not passed a save status. With a status, the title emits
## new_game_requested() or continue_requested() instead, never both nor this one.
signal start_requested()
## The player wants a new game (already confirmed when it would replace a save).
## Emitted once per title session.
signal new_game_requested()
## The player wants to load the save. Emitted once per title session.
signal continue_requested()
## The player wants to close the game.
signal quit_requested()
## The player opened Créditos. The title shows the panel itself and nothing leaves the
## title: R1 listens only to refresh the contributors (set_credits) or play a cue.
signal credits_requested()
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
## The exit transition ended; R1 can hide or free the title now.
signal exit_transition_finished()
## The player picked save space `slot` (0, 1 or 2). R1 answers with
## set_save_status() for that space; New game and Continue then act on it.
signal slot_selected(slot: int)

const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")

const BACKGROUND_MODES: Array[StringName] = [&"builtin_room", &"live_game"]

## Save states, with the names of SaveService.Status (docs/contracts/core_save.md).
## PROVISIONAL (R1: the contract of #111 is still in PR #206)
const SAVE_STATUSES: Array[StringName] = [&"NO_SAVE", &"READY", &"FINISHED", &"CORRUPT", &"INCOMPATIBLE"]

## Notice shown for each state that has one. # PROVISIONAL (R5: copy)
const NOTICES: Dictionary[StringName, String] = {
	&"CORRUPT": "El archivo de guardado está dañado y no se puede cargar.\nPuedes empezar una partida nueva, que lo reemplazará.",
	&"INCOMPATIBLE": "La partida guardada es de otra versión del juego.\nPuedes empezar una partida nueva, que la reemplazará.",
}
## Question asked before a new game replaces a save. CORRUPT has none: there is
## nothing to load and its notice already says so. # PROVISIONAL (R5: copy)
const CONFIRMATIONS: Dictionary[StringName, String] = {
	&"READY": "Ya tienes una partida guardada. Si empiezas una nueva, la reemplazará y no podrás recuperarla.",
	&"FINISHED": "Tu partida terminada sigue guardada. Si empiezas una nueva, la reemplazará y no podrás recuperarla.",
	&"INCOMPATIBLE": "La partida de otra versión sigue guardada. Si empiezas una nueva, la reemplazará y no podrás recuperarla.",
}
const CONFIRM_ACCEPT_TEXT := "Empezar de nuevo"  # PROVISIONAL (R5: copy)
## Question asked before Salir closes the game (the pause asks too). # PROVISIONAL (R5: copy)
const QUIT_CONFIRMATION := "Vas a cerrar VibeLiving. Lo que guardaste al dormir te espera cuando vuelvas."
const QUIT_ACCEPT_TEXT := "Salir"
## What the open confirmation is about.
enum Pending { NONE, NEW_GAME, QUIT }

## "builtin_room": the menu's own low-poly bedroom (until the game can be shown).
## "live_game": no own background; the already loaded game (rendered by R1 behind
## the presentation layer) is the background, so the exit reveals the real place
## where the player is. # PROVISIONAL (R1/R3: enable when the live world is ready)
@export_enum("builtin_room", "live_game") var background_mode: String = "builtin_room":
	set(value):
		if not BACKGROUND_MODES.has(StringName(value)):
			push_warning("TitleMenu: unknown background mode '%s'." % value)
			return
		background_mode = value
		if is_node_ready():
			_apply_background_mode()
## Turns off every movement on the title (3D camera drift, logo wave and shine,
## floating tiles, button pulse and shine, intro, parallax; the exit becomes a
## short fade without zoom).
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_apply_reduce_motion()
## Seconds per pulse of the start button. # PROVISIONAL (R5: title animation)
@export var pulse_period: float = 1.8
## Extra scale at the top of the pulse. # PROVISIONAL (R5: title animation)
@export var pulse_amount: float = 0.035
## Seconds between shine sweeps on the button. # PROVISIONAL (R5: title animation)
@export var button_shine_period: float = 3.2
## Pixels the UI leans away from the mouse (the 3D room leans toward it).
@export var parallax_pixels: float = 10.0
## Seconds of the exit transition (zoom toward the camera + fade). # PROVISIONAL (R5)
@export var exit_duration: float = 0.9
## Final scale of the menu at the end of the exit zoom. # PROVISIONAL (R5)
@export var exit_zoom: float = 2.2

var _time: float = 0.0
var _intro: Tween
var _exit: Tween
var _exiting: bool = false
var _save_status: StringName = &""  # &"" = R1 has not passed one

@onready var _start_button: Button = %StartButton
@onready var _room: Node3D = %TitleRoom
@onready var _room_viewport: SubViewport = $Scene3D/Viewport
@onready var _scene3d: Control = $Scene3D
@onready var _vignette: Control = $Vignette
@onready var _logo: Control = %Logo
@onready var _center: Control = $Center
@onready var _shine: ColorRect = %ButtonShine
@onready var _slogan: Label = $Center/Stack/Slogan
@onready var _notice: Control = %Notice
@onready var _notice_gap: Control = %NoticeGap
@onready var _notice_text: Label = %NoticeText
@onready var _entries: Control = %Entries
@onready var _continue_button: Button = %ContinueButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _options_button: Button = %OptionsButton
@onready var _credits_button: Button = %CreditsButton
@onready var _quit_button: Button = %QuitButton
@onready var _options: Control = $OptionsMenu
@onready var _confirm: Control = %Confirm
var _pending: Pending = Pending.NONE
## The three save spaces, built in _ready() over the entries (see _build_slots()).
var _slot_buttons: Array[Button] = []
var _selected_slot: int = 0
var _slot_statuses := PackedStringArray()
var _slot_picker: VBoxContainer
@onready var _credits: Control = %Credits
@onready var _icons: Array[Node] = $Center/Stack/Icons.get_children()


func _ready() -> void:
	_continue_button.text = "Cargar partida"
	_start_button.pressed.connect(_request_start)
	_continue_button.pressed.connect(_open_slot_picker)
	_new_game_button.pressed.connect(_request_new_game)
	_options_button.pressed.connect(_show_options)
	_quit_button.pressed.connect(_request_quit)
	_options.back_requested.connect(_on_options_back)
	_credits_button.pressed.connect(_show_credits)
	_credits.back_requested.connect(_on_credits_back)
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
	_confirm.accepted.connect(_on_confirm_accepted)
	_confirm.cancelled.connect(_on_confirm_cancelled)
	_start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	MenuStyle.soften_button(_start_button)
	_make_start_opaque()
	_start_button.resized.connect(_on_button_resized)
	_on_button_resized()
	_apply_background_mode()
	_apply_reduce_motion()
	_build_slots()
	_apply_save_status()
	if not reduce_motion:
		_play_intro()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready():
		_sync_room_activity()


func _process(delta: float) -> void:
	if reduce_motion or _exiting:
		return
	_time += delta
	if pulse_period > 0.0:
		var s: float = 1.0 + pulse_amount * (0.5 + 0.5 * sin(_time / pulse_period * TAU))
		_start_button.scale = Vector2(s, s)
	if button_shine_period > 0.0:
		var cycle: float = fmod(_time, button_shine_period) / 0.9
		(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", cycle * 1.5 - 0.25 if cycle <= 1.0 else -1.0)
	var half: Vector2 = size * 0.5
	if half.x > 0.0 and half.y > 0.0:
		var mouse: Vector2 = ((get_local_mouse_position() - half) / half).clamp(Vector2(-1, -1), Vector2(1, 1))
		_room.set_parallax(mouse)
		_center.position = _center.position.lerp(-mouse * parallax_pixels, clampf(delta * 3.0, 0.0, 1.0))


## Turns the decorative motion on or off (for R1, from the options intent).
func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled


## Selects the background: &"builtin_room" or &"live_game".
func set_background_mode(mode: StringName) -> void:
	background_mode = String(mode)


func get_background_mode() -> StringName:
	return StringName(background_mode)


## Shows the entries for the state of the save: the name of a SaveService.Status, for
## example set_save_status(SaveService.Status.find_key(save_service.get_status())).
## It emits nothing. Unknown states are ignored. After a failed load, pass &"CORRUPT"
## and call reset_title(): it also works inside continue_requested.
func set_save_status(status: StringName) -> void:
	if not SAVE_STATUSES.has(status):
		push_warning("TitleMenu: unknown save status '%s'." % status)
		return
	_save_status = status
	if is_node_ready():
		_apply_save_status()


## Number of save spaces on the title.
const SLOT_COUNT := 3
const JUICY_BUTTON := preload("res://game/presentation/menus/scripts/juicy_button.gd")


## Texts of the save spaces, one per space (for example "Vacío" or "Día 4"). It emits nothing.
func set_slot_summaries(summaries: PackedStringArray) -> void:
	for i in mini(summaries.size(), _slot_buttons.size()):
		_slot_buttons[i].text = "Espacio %d\n%s" % [i + 1, summaries[i]]


## Save status of each space (SaveService.Status keys such as "READY" or "NO_SAVE"):
## "Cargar partida" shows while one of them can be loaded, and its spaces list only those.
func set_slot_statuses(statuses: PackedStringArray) -> void:
	_slot_statuses = statuses
	if is_node_ready():
		_apply_save_status()


## True while the load menu with the save spaces is open.
func is_slot_picker_open() -> bool:
	return _slot_picker != null and _slot_picker.visible


## Marks space `slot` as the chosen one without emitting slot_selected.
func set_selected_slot(slot: int) -> void:
	_selected_slot = clampi(slot, 0, SLOT_COUNT - 1)


func get_selected_slot() -> int:
	return _selected_slot


## Save status shown, or &"" while R1 has not passed one.
func get_save_status() -> StringName:
	return _save_status


## True while the title asks before replacing a save.
func is_confirm_open() -> bool:
	return _confirm.is_open()


## True while the options screen is open.
func is_options_open() -> bool:
	return _options.visible


## Contributors listed by Créditos: Dictionaries with `role`, `handle` and `area`, for
## example the `credits_entries` of the ending script. It emits nothing.
func set_credits(entries: Array) -> void:
	_credits.set_entries(entries)


## True while the credits panel is open.
func is_credits_open() -> bool:
	return _credits.is_open()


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


## Antialiasing and 3D scale of the room behind the menu. Its SubViewport does not inherit
## them from the main view, so R1 passes the player's graphics options.
func set_render_quality(msaa: int, render_scale: float) -> void:
	_room_viewport.msaa_3d = clampi(msaa, Viewport.MSAA_DISABLED, Viewport.MSAA_8X) as Viewport.MSAA
	_room_viewport.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)


## True while the exit transition runs (and after it, until reset_title()).
func is_exiting() -> bool:
	return _exiting


## Shows the title again from scratch (for example after "Salir" in the pause menu).
func reset_title() -> void:
	if _exit != null:
		_exit.kill()
	_exiting = false
	_center.scale = Vector2.ONE
	_center.modulate.a = 1.0
	_vignette.modulate.a = 1.0
	_scene3d.modulate.a = 1.0
	_room.push = 0.0
	_close_confirm()
	_options.hide()
	_credits.close()
	if _slot_picker != null:
		_slot_picker.hide()
	_entries.visible = _has_entries()
	_center.show()
	show()
	_focus_default.call_deferred()
	if not reduce_motion:
		_play_intro()


func _gui_input(event: InputEvent) -> void:
	if _has_entries():
		return  # Each entry means something different: a stray click picks none.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_request_start()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_confirm_open() or is_options_open() or is_credits_open():
		return
	if is_slot_picker_open() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_slot_picker()
		return
	if event.is_action_pressed(&"ui_accept") or (InputMap.has_action(&"ui_confirm") and event.is_action_pressed(&"ui_confirm")):
		get_viewport().set_input_as_handled()
		if not _has_entries():
			_request_start()
		elif not _owns_focus():
			_focus_default()  # Buttons leave ui_accept unhandled: only when none is selected.


func _request_start() -> void:
	_leave(start_requested)


func _request_continue() -> void:
	_leave(continue_requested)


func _request_new_game() -> void:
	if _exiting:
		return
	# A new game takes the first free space, so it never overwrites a saved one; with
	# every space in use it asks before replacing the selected one.
	if not _slot_statuses.is_empty() and _slot_status(_selected_slot) != &"NO_SAVE":
		for i in SLOT_COUNT:
			if _slot_status(i) == &"NO_SAVE":
				_selected_slot = i
				slot_selected.emit(i)
				break
	if CONFIRMATIONS.has(_save_status):
		_ask(Pending.NEW_GAME, CONFIRMATIONS[_save_status], CONFIRM_ACCEPT_TEXT)
	else:
		_leave(new_game_requested)


func _ask(pending: Pending, message: String, accept_text: String) -> void:
	_pending = pending
	_lock_entries(true)
	_center.hide()  # Like the options: only the room behind the question.
	_confirm.open(message, accept_text)


func _on_confirm_accepted() -> void:
	var pending := _pending
	_close_confirm()
	match pending:
		Pending.NEW_GAME:
			_leave(new_game_requested)
		Pending.QUIT:
			if not _exiting:
				quit_requested.emit()


func _on_confirm_cancelled() -> void:
	var source: Button = _quit_button if _pending == Pending.QUIT else _new_game_button
	_close_confirm()
	source.grab_focus()


func _close_confirm() -> void:
	_pending = Pending.NONE
	_confirm.close()
	_center.show()
	_lock_entries(false)


func _show_options() -> void:
	if _exiting:
		return
	_lock_entries(true)
	_center.hide()  # Only the room behind the options: the logo looked odd under them.
	_options.show()


func _on_options_back() -> void:
	_options.hide()
	_center.show()
	_lock_entries(false)
	_options_button.grab_focus()


func _show_credits() -> void:
	if _exiting:
		return
	_lock_entries(true)
	_center.hide()  # The credits roll over the 3D room alone, like the options.
	_credits.open()
	credits_requested.emit()


func _on_credits_back() -> void:
	_credits.close()
	_center.show()
	_lock_entries(false)
	_credits_button.grab_focus()


func _request_quit() -> void:
	if not _exiting:
		_ask(Pending.QUIT, QUIT_CONFIRMATION, QUIT_ACCEPT_TEXT)


## Keeps the keyboard inside the screen on top (confirmation or options).
func _lock_entries(locked: bool) -> void:
	_center.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED


## Emits [param intent] and leaves the title, once per title session.
func _leave(intent: Signal) -> void:
	if _exiting:
		return  # A double click must not start the game twice.
	_exiting = true
	intent.emit()
	if _exiting:  # reset_title() inside the signal (a failed load) keeps the title.
		_play_exit()


## A row of three toggle buttons above the start button: the save spaces.
## The load menu: hidden until "Cargar partida", it lists the three save spaces (only
## the saved ones can be picked) and a back button, in place of the entries.
func _build_slots() -> void:
	_slot_picker = VBoxContainer.new()
	_slot_picker.name = "SlotPicker"
	_slot_picker.visible = false
	_slot_picker.alignment = BoxContainer.ALIGNMENT_CENTER
	_slot_picker.add_theme_constant_override(&"separation", 14)
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	_slot_picker.add_child(row)
	for i in SLOT_COUNT:
		var button := JUICY_BUTTON.new() as Button
		button.name = "Slot%d" % (i + 1)
		button.custom_minimum_size = Vector2(224, 96)
		button.add_theme_font_size_override(&"font_size", 28)
		button.text = "Espacio %d\nVacío" % (i + 1)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.disabled = _slot_status(i) != &"READY"
		button.pressed.connect(_load_slot.bind(i))
		row.add_child(button)
		_slot_buttons.append(button)
	var back := JUICY_BUTTON.new() as Button
	back.name = "SlotsBack"
	back.set(&"secondary", true)
	back.custom_minimum_size = Vector2(300, 72)
	back.add_theme_font_size_override(&"font_size", 32)
	back.text = "Volver"
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close_slot_picker)
	_slot_picker.add_child(back)
	var stack := _entries.get_parent()
	stack.add_child(_slot_picker)
	stack.move_child(_slot_picker, _entries.get_index() + 1)


func _slot_status(slot: int) -> StringName:
	if slot < _slot_statuses.size():
		return StringName(_slot_statuses[slot])
	return _save_status if slot == _selected_slot else &"NO_SAVE"


func _any_loadable() -> bool:
	for i in SLOT_COUNT:
		if _slot_status(i) == &"READY":
			return true
	return false


func _open_slot_picker() -> void:
	if _exiting:
		return
	_entries.hide()
	_slot_picker.show()
	for button in _slot_buttons:
		if not button.disabled:
			button.grab_focus()
			return


func _close_slot_picker() -> void:
	if _slot_picker == null or not _slot_picker.visible:
		return
	_slot_picker.hide()
	_entries.visible = _has_entries()
	_continue_button.grab_focus()


func _load_slot(slot: int) -> void:
	if _exiting or _slot_status(slot) != &"READY":
		return
	_selected_slot = slot
	slot_selected.emit(slot)
	_request_continue()


func _has_entries() -> bool:
	return _save_status != &""


func _apply_save_status() -> void:
	_close_confirm()
	_lock_entries(is_options_open() or is_credits_open())
	_start_button.visible = not _has_entries()
	_entries.visible = _has_entries()
	for i in _slot_buttons.size():
		_slot_buttons[i].disabled = _slot_status(i) != &"READY"
	_continue_button.visible = _any_loadable()
	if _slot_picker != null and _slot_picker.visible:
		_entries.hide()
	_notice.visible = NOTICES.has(_save_status)
	_notice_gap.visible = _notice.visible
	_notice_text.text = NOTICES.get(_save_status, "")
	_focus_default.call_deferred()


func _owns_focus() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused != null and is_ancestor_of(focused)


func _focus_default() -> void:
	if _exiting or is_confirm_open() or is_options_open() or is_credits_open() or not is_visible_in_tree():
		return
	if not _has_entries():
		_start_button.grab_focus()
	elif is_slot_picker_open():
		_open_slot_picker()
	elif _continue_button.visible:
		_continue_button.grab_focus()
	else:
		_new_game_button.grab_focus()


func _play_exit() -> void:
	if _intro != null:
		_intro.kill()
	_center.pivot_offset = _center.size * 0.5
	_exit = create_tween().set_parallel(true)
	if reduce_motion:
		_exit.tween_property(_center, "modulate:a", 0.0, 0.25)
		_exit.tween_property(_vignette, "modulate:a", 0.0, 0.25)
	else:
		# The menu flies toward the camera and fades; the background pushes in.
		_exit.tween_property(_center, "scale", Vector2(exit_zoom, exit_zoom), exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_exit.tween_property(_center, "modulate:a", 0.0, exit_duration * 0.8).set_delay(exit_duration * 0.2)
		_exit.tween_property(_vignette, "modulate:a", 0.0, exit_duration)
		if background_mode == "builtin_room":
			_room.push_in(exit_duration)
	if background_mode == "builtin_room":
		# The built-in room is only a stand-in for the game: fade it out at the end.
		if reduce_motion:
			_exit.tween_property(_scene3d, "modulate:a", 0.0, 0.25)
		else:
			_exit.tween_property(_scene3d, "modulate:a", 0.0, exit_duration * 0.5).set_delay(exit_duration * 0.5)
	_exit.chain().tween_callback(func() -> void: exit_transition_finished.emit())


func _apply_background_mode() -> void:
	var builtin: bool = background_mode == "builtin_room"
	_scene3d.visible = builtin
	_sync_room_activity()
	# Over the live game the vignette is lighter so the real place reads through.
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"strength", 0.75 if builtin else 0.55)


## The 3D room renders and the title animates only while the title can be seen over
## its own room. The game hides the title for the whole session (and the live game
## background has no room), so a running room would repaint its whole target and run
## its camera, lights and dust for nothing (A14-001).
func _sync_room_activity() -> void:
	var on_screen: bool = is_visible_in_tree()
	var room_active: bool = on_screen and background_mode == "builtin_room"
	_room_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if room_active else SubViewport.UPDATE_DISABLED
	_room.process_mode = Node.PROCESS_MODE_INHERIT if room_active else Node.PROCESS_MODE_DISABLED
	set_process(on_screen)


func _apply_reduce_motion() -> void:
	if reduce_motion and _intro != null:
		_intro.kill()
	_room.reduce_motion = reduce_motion
	_logo.reduce_motion = reduce_motion
	_continue_button.reduce_motion = reduce_motion
	_new_game_button.reduce_motion = reduce_motion
	_options_button.reduce_motion = reduce_motion
	_credits_button.reduce_motion = reduce_motion
	_credits.reduce_motion = reduce_motion
	_quit_button.reduce_motion = reduce_motion
	_options.set_reduce_motion(reduce_motion)
	_confirm.reduce_motion = reduce_motion
	for icon in _icons:
		icon.reduce_motion = reduce_motion
		icon.pop = 1.0
	if reduce_motion and not _exiting:
		_start_button.scale = Vector2.ONE
		_center.position = Vector2.ZERO
		_center.modulate.a = 1.0
		_logo.scale = Vector2.ONE
		(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", -1.0)


func _play_intro() -> void:
	# Logo drops in with a bounce, tiles pop one by one.
	_center.modulate.a = 0.0
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(0.7, 0.7)
	for icon in _icons:
		icon.pop = 0.0
	_intro = create_tween()
	_intro.tween_property(_center, "modulate:a", 1.0, 0.35)
	_intro.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _icons.size():
		_intro.parallel().tween_property(_icons[i], "pop", 1.0, 0.45).set_delay(0.25 + i * 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_button_resized() -> void:
	_start_button.pivot_offset = _start_button.size * 0.5
	(_shine.material as ShaderMaterial).set_shader_parameter(&"rect_size", _start_button.size)
	_fit_slogan_to_button()


## The slogan is as wide as the start button.
func _fit_slogan_to_button() -> void:
	var font: Font = _slogan.get_theme_font(&"font")
	var base_size: int = 40
	var width: float = font.get_string_size(_slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
	if width <= 0.0 or _start_button.size.x <= 0.0:
		return
	var fitted: int = int(floor(base_size * _start_button.size.x / width))
	_slogan.add_theme_font_size_override(&"font_size", clampi(fitted, 18, 64))


## The start button sits over the bright room, so its glass is nearly solid to stay readable.
func _make_start_opaque() -> void:
	const START_ALPHA := {&"normal": 0.88, &"hover": 0.94, &"pressed": 0.97}
	for state: StringName in START_ALPHA:
		var box := _start_button.get_theme_stylebox(state) as StyleBoxFlat
		if box == null:
			continue
		var solid := box.duplicate() as StyleBoxFlat
		solid.bg_color.a = START_ALPHA[state]
		_start_button.add_theme_stylebox_override(state, solid)
