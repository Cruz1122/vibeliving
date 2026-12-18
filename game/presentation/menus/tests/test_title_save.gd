extends SceneTree
## Headless tests for Continue and the save states of the title menu (#208).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_title_save.gd

const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PLAYGROUND_PATH := "res://game/presentation/menus/menus_playground.tscn"
const SCRIPTS_DIR := "res://game/presentation/menus/scripts"
## Same names as SaveService.Status (docs/contracts/core_save.md, PR #206).
const STATUSES: Array[StringName] = [&"NO_SAVE", &"READY", &"FINISHED", &"CORRUPT", &"INCOMPATIBLE"]
const LAYOUT_SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]

var _failures: int = 0
var _events: Array[String] = []


func _initialize() -> void:
	await _test_without_status()
	await _test_no_save()
	await _test_ready_continue()
	await _test_ready_new_game()
	await _test_finished()
	await _test_quit_confirmation()
	await _test_damaged(&"CORRUPT")
	await _test_damaged(&"INCOMPATIBLE")
	await _test_failed_load()
	await _test_status_changes()
	await _test_layout()
	await _test_playground()
	_test_reads_no_files()
	if _failures == 0:
		print("test_title_save: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_without_status() -> void:
	var title: Control = await _spawn_title(&"")
	_check(title.get_save_status() == &"", "before R1 passes a status there is none")
	_check(title.get_node("%StartButton").is_visible_in_tree(), "without status the start button is shown as before")
	_check(not title.get_node("%Entries").visible and not title.get_node("%Notice").visible, "without status there are no save entries nor notice")
	title.get_node("%StartButton").pressed.emit()
	_check(_events == ["start"], "without status only start_requested is emitted")
	title.free()


func _test_no_save() -> void:
	var title: Control = await _spawn_title(&"NO_SAVE")
	_check(not title.get_node("%ContinueButton").visible, "NO_SAVE hides Cargar partida")
	_check(title.get_node("%NewGameButton").is_visible_in_tree(), "NO_SAVE shows Nueva partida")
	_check(not title.get_node("%StartButton").visible, "with a status the start button gives way to the entries")
	_check(not title.get_node("%Notice").visible, "NO_SAVE shows no notice")
	_check(title.get_node("%NewGameButton").has_focus(), "NO_SAVE focuses Nueva partida")
	_click(Vector2(30, 30))
	await process_frame
	_check(_events.is_empty() and not title.is_exiting(), "with entries a click on the background starts nothing")
	title.get_node("%NewGameButton").release_focus()
	_push_key(KEY_ENTER)
	await process_frame
	_check(_events.is_empty() and title.get_node("%NewGameButton").has_focus(), "Enter with nothing selected only selects the default entry")
	_push_key(KEY_ENTER)
	_push_key(KEY_ENTER)
	await process_frame
	_check(_events == ["new"], "Nueva partida without a save starts at once, only once, and without start_requested")
	_check(title.is_exiting() and not title.is_confirm_open(), "NO_SAVE needs no confirmation")
	title.free()


func _test_ready_continue() -> void:
	var title: Control = await _spawn_title(&"READY")
	var button: Button = title.get_node("%ContinueButton")
	_check(button.is_visible_in_tree() and button.text == "Cargar partida", "READY shows Cargar partida")
	_check(title.get_node("%NewGameButton").is_visible_in_tree(), "READY also shows Nueva partida")
	_check(button.has_focus(), "READY focuses Cargar partida")
	_check(not title.get_node("%Notice").visible, "READY shows no notice")
	var slot: Button = title.get_node("Center/Stack/SlotPicker/Slots/Slot1")
	_check(not title.is_slot_picker_open() and not slot.is_visible_in_tree(), "the save spaces stay hidden until Cargar partida")
	_push_key(KEY_ENTER)
	await process_frame
	_check(title.is_slot_picker_open() and slot.has_focus() and _events.is_empty(),
		"Cargar partida opens the save spaces and selects the saved one, loading nothing yet")
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(not title.is_slot_picker_open() and button.has_focus(), "Esc closes the save spaces back on Cargar partida")
	button.pressed.emit()
	await process_frame
	_push_key(KEY_ENTER)
	_push_key(KEY_ENTER, true)
	_push_key(KEY_ENTER)
	_push_key(KEY_SPACE)
	await process_frame
	_push_key(KEY_ENTER)
	title.get_node("%NewGameButton").pressed.emit()
	await process_frame
	_check(_events == ["continue"], "repeated Enter (echo included) emits continue_requested once and nothing else")
	_check(title.is_exiting() and not title.is_confirm_open(), "Cargar partida starts the exit transition")
	await create_timer(title.exit_duration + 0.2).timeout
	_check(_events == ["continue", "exit"], "exit_transition_finished follows")
	_push_key(KEY_ENTER)
	await process_frame
	_check(_events == ["continue", "exit"], "Enter after the transition does nothing")
	title.reset_title()
	await process_frame
	await process_frame
	_check(button.has_focus() and not title.is_slot_picker_open(), "reset_title focuses Cargar partida again")
	_events.clear()
	button.pressed.emit()
	await process_frame
	_click(slot.get_global_rect().get_center(), true)
	await process_frame
	_check(_events == ["continue"], "a double click emits continue_requested once")
	title.free()


func _test_ready_new_game() -> void:
	var title: Control = await _spawn_title(&"READY")
	var new_game: Button = title.get_node("%NewGameButton")
	var confirm: Control = title.get_node("%Confirm")
	new_game.pressed.emit()
	_check(title.is_confirm_open() and _events.is_empty(), "READY: Nueva partida asks before replacing the save")
	_check(confirm.get_node("%CancelButton").has_focus(), "the confirmation focuses Cancelar (the safe answer)")
	await process_frame
	_check(confirm.get_node("%CancelButton").has_focus(), "Cancelar keeps the focus once the panel is laid out")
	_check(confirm.get_node("%Message").text == "Ya tienes una partida guardada." and confirm.get_node("%Detail").text.begins_with("Si empiezas una nueva"), "the fact is the bold line and the consequence the calmer one under it")
	_check(confirm.get_node("%AcceptButton").danger, "Empezar de nuevo is the coral (destructive) answer")
	_check(confirm.get_node("%CancelButton").secondary, "Cancelar is the glass button of the options (Volver)")
	_check(confirm.get_node("%Panel").self_modulate.a == 0.0, "the question floats on the glass like the options, with no dark block")
	_check(not title.get_node("Center").visible, "the title logo and entries hide behind the question, like under the options")
	_check(title.get_node("%ContinueButton").get_focus_mode_with_override() == Control.FOCUS_NONE, "the entries behind cannot take the focus")
	confirm.get_node("%CancelButton").pressed.emit()
	await process_frame
	_check(not title.is_confirm_open() and _events.is_empty() and new_game.has_focus(), "Cancelar goes back to the entries without emitting")
	_check(title.get_node("Center").visible, "cancelling brings the title back")
	new_game.pressed.emit()
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_confirm_open() and _events.is_empty(), "ui_cancel closes the confirmation without emitting")
	new_game.grab_focus()
	_push_key(KEY_ENTER)
	_check(title.is_confirm_open(), "Enter on Nueva partida opens the confirmation, not Continuar")
	_push_key(KEY_ENTER)
	_check(not title.is_confirm_open() and new_game.has_focus(), "Enter on Cancelar goes back")
	for i in 4:
		_push_key(KEY_ENTER, i > 0)
	_push_key(KEY_ENTER)
	_push_key(KEY_ENTER)
	await process_frame
	_check(_events.is_empty(), "holding or repeating Enter never accepts the confirmation")
	if not title.is_confirm_open():
		new_game.pressed.emit()
	_click(Vector2(30, 30))
	await process_frame
	_check(_events.is_empty() and title.is_confirm_open(), "a click outside the confirmation starts nothing")
	confirm.get_node("%CancelButton").grab_focus()
	_push_key(KEY_RIGHT)
	_check(confirm.get_node("%AcceptButton").has_focus(), "the keyboard reaches the accept button")
	for i in 3:
		_push_key(KEY_ENTER)
	_check(_events == ["new"], "accepting emits new_game_requested once")
	_check(not title.is_confirm_open() and title.is_exiting(), "accepting closes the confirmation and starts the exit")
	title.free()


## Salir on the title asks first, like the pause does: a stray click or Enter must not
## close the game.
func _test_quit_confirmation() -> void:
	var title: Control = await _spawn_title(&"READY")
	var quits: Array[int] = [0]
	title.quit_requested.connect(func() -> void: quits[0] += 1)
	var quit_button: Button = title.get_node("%QuitButton")
	var confirm: Control = title.get_node("%Confirm")
	quit_button.pressed.emit()
	_check(title.is_confirm_open() and quits[0] == 0, "Salir asks before closing the game")
	_check(confirm.get_node("%CancelButton").has_focus(), "the quit question focuses Cancelar")
	_check(confirm.get_node("%AcceptButton").text == "Salir" and confirm.get_text().contains("cerrar"), "the quit question says the game closes")
	confirm.get_node("%CancelButton").pressed.emit()
	await process_frame
	_check(not title.is_confirm_open() and quits[0] == 0 and quit_button.has_focus(), "Cancelar goes back to Salir without closing")
	quit_button.pressed.emit()
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_confirm_open() and quits[0] == 0, "ui_cancel closes the quit question")
	quit_button.pressed.emit()
	confirm.get_node("%AcceptButton").pressed.emit()
	_check(quits[0] == 1 and _events.is_empty(), "accepting emits quit_requested once and starts no game")
	title.free()
	# The new-game question still starts a game after a quit question was cancelled.
	title = await _spawn_title(&"READY")
	title.get_node("%QuitButton").pressed.emit()
	title.get_node("%Confirm").get_node("%CancelButton").pressed.emit()
	title.get_node("%NewGameButton").pressed.emit()
	title.get_node("%Confirm").get_node("%AcceptButton").pressed.emit()
	_check(_events == ["new"], "after cancelling Salir, Nueva partida still asks and starts a game")
	title.free()


func _test_finished() -> void:
	var title: Control = await _spawn_title(&"FINISHED")
	_check(not title.get_node("%ContinueButton").visible, "FINISHED (after the credits) hides Cargar partida")
	_check(title.get_node("%NewGameButton").has_focus(), "FINISHED focuses Nueva partida")
	title.get_node("%NewGameButton").pressed.emit()
	_check(title.is_confirm_open() and _events.is_empty(), "FINISHED asks before replacing the finished run")
	_check(title.get_node("%Confirm").get_node("%Message").text.contains("terminada"), "the question names the finished run")
	title.get_node("%Confirm").get_node("%AcceptButton").pressed.emit()
	_check(_events == ["new"], "FINISHED emits new_game_requested only after the confirmation")
	title.free()


func _test_damaged(status: StringName) -> void:
	var title: Control = await _spawn_title(status)
	var notice: Label = title.get_node("%NoticeText")
	_check(notice.is_visible_in_tree() and not notice.text.is_empty(), "%s shows a notice" % status)
	_check(notice.text.contains("dañad" if status == &"CORRUPT" else "versión"), "%s: the notice says what happened" % status)
	_check(notice.text.contains("partida nueva"), "%s: the notice offers a new game" % status)
	_check(not title.get_node("%ContinueButton").visible, "%s hides Cargar partida" % status)
	_check(title.get_node("%NewGameButton").is_visible_in_tree() and title.get_node("%NewGameButton").has_focus(), "%s offers Nueva partida" % status)
	title.get_node("%NewGameButton").pressed.emit()
	if status == &"INCOMPATIBLE":
		_check(title.is_confirm_open() and _events.is_empty(), "INCOMPATIBLE: the file is intact, so replacing it is confirmed")
		title.get_node("%Confirm").get_node("%AcceptButton").pressed.emit()
	_check(_events == ["new"], "%s emits new_game_requested" % status)
	title.free()


## core_save.md: after a failed load the menu stays, warns and offers a new game.
func _test_failed_load() -> void:
	var title: Control = await _spawn_title(&"READY")
	title.continue_requested.connect(func() -> void:
		title.set_save_status(&"CORRUPT")
		title.reset_title())
	title.get_node("%ContinueButton").pressed.emit()
	(title.get_node("Center/Stack/SlotPicker/Slots/Slot1") as Button).pressed.emit()
	await create_timer(title.exit_duration + 0.4).timeout
	_check(_events == ["continue"], "a load that fails inside the signal plays no exit transition")
	_check(not title.is_exiting() and title.get_node("%Notice").is_visible_in_tree(), "the menu stays and warns")
	_check(title.get_node("Center").modulate.a > 0.9, "the menu is still readable")
	title.free()


func _test_status_changes() -> void:
	var title: Control = await _spawn_title(&"READY")
	for status in STATUSES:
		title.set_save_status(status)
		_check(title.get_save_status() == status and title.get_node("%ContinueButton").visible == (status == &"READY"), "Cargar partida is shown only with READY (%s)" % status)
	title.set_save_status(&"READY")
	title.get_node("%NewGameButton").pressed.emit()
	title.set_save_status(&"NO_SAVE")
	_check(not title.is_confirm_open(), "a status change closes a pending confirmation")
	title.set_save_status(&"HAUNTED")
	_check(title.get_save_status() == &"NO_SAVE", "an unknown status is ignored")
	var from_enum: Variant = {"READY": 1}.find_key(1)  # what R1 gets from SaveService.Status.find_key()
	title.set_save_status(from_enum)
	_check(title.get_save_status() == &"READY", "the name of the SaveService enum works as is")
	_check(_events.is_empty(), "set_save_status never emits")
	title.set_reduce_motion(true)
	_check(title.get_node("%ContinueButton").reduce_motion and title.get_node("%Confirm").reduce_motion, "reduce motion reaches the entries and the confirmation")
	title.free()
	# Status set before the scene enters the tree.
	var early: Control = (load(TITLE_PATH) as PackedScene).instantiate()
	early.set_save_status(&"READY")
	root.add_child(early)
	await process_frame
	_check(early.get_node("%ContinueButton").is_visible_in_tree(), "the status can be set before entering the tree")
	early.free()


func _test_layout() -> void:
	for container_size in LAYOUT_SIZES:
		for status in STATUSES:
			var holder := Control.new()
			holder.size = container_size
			root.add_child(holder)
			var title: Control = (load(TITLE_PATH) as PackedScene).instantiate()
			title.reduce_motion = true
			holder.add_child(title)
			title.set_save_status(status)
			await process_frame
			await process_frame
			var bounds := Rect2(Vector2.ZERO, container_size)
			var stack: Control = title.get_node("Center/Stack")
			_check(bounds.encloses(stack.get_global_rect()), "%s fits in %s" % [status, container_size])
			var slogan: Label = title.get_node("Center/Stack/Slogan")
			var font_px: int = slogan.get_theme_font_size(&"font_size")
			var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
			var entries_width: float = title.get_node("%Entries").size.x
			_check(absf(slogan_width - entries_width) <= entries_width * 0.06, "%s: the slogan is as wide as the entries in %s" % [status, container_size])
			if status == &"FINISHED":
				title.get_node("%NewGameButton").pressed.emit()
				await process_frame
				var panel: Control = title.get_node("%Confirm").get_node("%Panel")
				_check(bounds.encloses(panel.get_global_rect()), "the confirmation fits in %s" % container_size)
			holder.free()


func _test_playground() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var selector: OptionButton = playground.get_node("%SaveStatusSelector")
	_check(selector.item_count == STATUSES.size() + 1, "the playground selector has every status plus 'none'")
	for i in STATUSES.size():
		selector.select(i + 1)
		selector.item_selected.emit(i + 1)
		_check(playground.get_node("TitleMenu").get_save_status() == STATUSES[i], "the selector passes %s" % STATUSES[i])
	playground.free()


func _test_reads_no_files() -> void:
	var checked: int = 0
	for file_name in DirAccess.get_files_at(SCRIPTS_DIR):
		if not file_name.ends_with(".gd"):
			continue
		checked += 1
		var source: String = FileAccess.get_file_as_string("%s/%s" % [SCRIPTS_DIR, file_name])
		_check(not (source.contains("FileAccess") or source.contains("DirAccess") or source.contains("ConfigFile") or source.contains("user://")), "%s reads no files" % file_name)
	_check(checked > 0, "the scripts folder was scanned")


func _spawn_title(status: StringName) -> Control:
	_events.clear()
	var title: Control = (load(TITLE_PATH) as PackedScene).instantiate()
	root.add_child(title)
	title.start_requested.connect(func() -> void: _events.append("start"))
	title.new_game_requested.connect(func() -> void: _events.append("new"))
	title.continue_requested.connect(func() -> void: _events.append("continue"))
	title.exit_transition_finished.connect(func() -> void: _events.append("exit"))
	if status != &"":
		title.set_save_status(status)
	await process_frame
	await process_frame
	return title


func _push_key(key: Key, echo: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		event.echo = echo and pressed
		root.push_input(event)


func _push_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _click(at: Vector2, double: bool = false) -> void:
	for i in (2 if double else 1):
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.double_click = pressed and i == 1
			event.position = at
			event.global_position = at
			root.push_input(event, true)  # local coordinates: the headless window is 64x64


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
