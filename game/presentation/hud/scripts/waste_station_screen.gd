extends Control
## WasteStation (#188, GDD tabla 17 "WasteStation · Consola adquirida · Actividad
## recreativa", A12): the full-screen leisure activity that opens when the player uses
## the placed console. The showroom holds the cabinet catalog; choosing a cartridge
## opens that cabinet's own main menu (Jugar, Créditos, Volver) and only Jugar asks
## for a session. The score is only for fun: the dopamine and the faster clock of a
## session are R2's rules (#160). The screen only asks: "Jugar" emits
## session_start_requested and waits for set_session_active(true); "Salir" or Esc
## during a session emits session_end_requested. With the TV catalog the domain's
## answer returns to that cabinet's menu (Volver -> catalog -> Esc closes); without
## the catalog (playground) it also emits close_requested right away.
## The console model arrives by injection (set_model_library); without it a primitive
## stand-in is shown. Public API: docs/contracts/presentation_hud.md.

## The player pressed "Jugar" in a cabinet menu.
signal session_start_requested()
## The player leaves while a session is on (before close_requested).
signal session_end_requested()
## The player leaves the activity (Salir or Esc in the catalog).
signal close_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const ArcadeMenu = preload("res://game/presentation/hud/arcade/arcade_menu.gd")
const ArcadeHud = preload("res://game/presentation/hud/arcade/arcade_hud.gd")
const BootIntro = preload("res://game/presentation/hud/arcade/ws_boot_intro.gd")
const MODEL_ID: StringName = &"waste_station"
const VIEW_CATALOG := &"catalog"
const VIEW_MENU := &"menu"
const VIEW_CREDITS := &"credits"
const VIEW_PLAYING := &"playing"
const CONSOLE_WHITE := Color(0.93, 0.93, 0.96)
const ROOM := Color(0.2, 0.145, 0.31)
## Cartridge scripts by index. They are loaded with `load()` on first use, not
## preloaded: compiling the five game scripts was ~0.18 s of the boot-time scene
## load (T-233), paid for cabinets nobody opened.
const CARTRIDGE_SCRIPTS: Array[String] = [
	"res://game/presentation/hud/arcade/taco_subway_runner.gd",
	"res://game/presentation/hud/arcade/waste_arena_iso.gd",
	"res://game/presentation/hud/arcade/waste_orbit_game.gd",
	"res://game/presentation/hud/arcade/waste_fog_game.gd",
	"res://game/presentation/hud/arcade/waste_doom_game.gd",
]
const GAME_NAMES: Array[String] = Cabinet.TITLES
const CARTRIDGE_TACO := 0
const CARTRIDGE_ARENA := 1
const CARTRIDGE_ORBIT := 2
const CARTRIDGE_FOG := 3
const CARTRIDGE_DOOM := 4

## Turns off the console spin and the camera bob (the games still run: it is the activity).
@export var reduce_motion: bool = false:
	set(value):
		if reduce_motion == value:
			return
		reduce_motion = value
		if is_instance_valid(_tv_catalog):
			_tv_catalog.reduce_motion = reduce_motion

var _session_active: bool = false
var _start_pending: bool = false
var _time: float = 0.0
var _hud_timer: float = 0.0
var _models: Dictionary = {}
var _view: StringName = VIEW_CATALOG
var _menu_cartridge: int = -1
var _doom_mouse_captured: bool = false

var _viewport: SubViewport
var _camera: Camera3D
var _sun: DirectionalLight3D
var _showroom: Node3D
var _console_holder: Node3D
var _hud
var _menu
var _status: Label
var _score_label: Label
var _hint: Label
var _exit: Button
var _cartridges: OptionButton
var _cartridge := 0
## Cartridge modules, built on first use (T-233): each one builds its whole 3D
## scene in `_ready`, which cost ~0.2 s at boot for cabinets nobody opened.
## Reading a property below builds the module; use `_built_module()` to look
## without building.
var _modules: Array[Node3D] = [null, null, null, null, null]
var _taco:
	get:
		return _module(CARTRIDGE_TACO)
var _arena:
	get:
		return _module(CARTRIDGE_ARENA)
var _orbit_game:
	get:
		return _module(CARTRIDGE_ORBIT)
var _fog_game:
	get:
		return _module(CARTRIDGE_FOG)
var _doom:
	get:
		return _module(CARTRIDGE_DOOM)
var _tv_catalog: Control
var _boot_intro: Control



func enable_tv_catalog() -> void:
	if is_instance_valid(_tv_catalog):
		return
	if not is_node_ready():
		enable_tv_catalog.call_deferred()
		return
	_tv_catalog = preload("res://game/presentation/hud/arcade/tv_catalog.gd").new()
	_tv_catalog.name = "TVCatalog"
	add_child(_tv_catalog)
	_tv_catalog.selected.connect(_open_menu)
	_tv_catalog.credits_requested.connect(_open_catalog_credits)
	_tv_catalog.reduce_motion = reduce_motion
	_tv_catalog.index = _cartridge
	_menu_cartridge = -1
	_view = VIEW_CATALOG
	_refresh()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # a full-screen activity: it takes the input
	focus_mode = Control.FOCUS_ALL
	_build_view()
	_build_ui()
	_place_console()
	# Without the TV catalog (playgrounds, legacy mounts) the cabinet menu is the
	# first screen, so Jugar is still one click away.
	if not is_instance_valid(_tv_catalog):
		_open_menu(_cartridges.selected)
	_refresh()


## The console was just switched on (not a return from the pause): plays the 3D
## power-on intro with the boot chime, then shows the catalog. Building the screen at
## startup stays silent. Any key, button or click skips the intro.
func power_on() -> void:
	_end_boot_intro()
	_play_boot()
	_boot_intro = BootIntro.new()
	_boot_intro.name = "BootIntro"
	_boot_intro.reduce_motion = reduce_motion
	_boot_intro.finished.connect(_end_boot_intro)
	add_child(_boot_intro)
	_boot_intro.play()


## True while the power-on intro covers the screen.
func is_booting() -> bool:
	return is_instance_valid(_boot_intro)


func _end_boot_intro() -> void:
	if not is_instance_valid(_boot_intro):
		return
	var intro := _boot_intro
	_boot_intro = null
	remove_child(intro)
	intro.queue_free()


## The module for cartridge [param index], built and mounted on first request.
func _module(index: int) -> Node3D:
	var built := _modules[index]
	if built != null:
		return built
	var module := (load(CARTRIDGE_SCRIPTS[index]) as GDScript).new() as Node3D
	match index:
		CARTRIDGE_TACO:
			module.name = "TacoExpress"
		CARTRIDGE_DOOM:
			module.name = "InfernalResources"
	# Hidden before it enters the tree, as the eager boot did for these three;
	# the others hide themselves in `_ready` and show on `start()`.
	if index in [CARTRIDGE_TACO, CARTRIDGE_ARENA, CARTRIDGE_DOOM]:
		module.hide()
	_modules[index] = module
	_viewport.add_child(module)
	return module


## The module when it was already built, otherwise null. Never builds.
func _built_module(index: int) -> Node3D:
	return _modules[index]


## True once cartridge [param index] has been built (first session start or a
## direct module access). Lets tests and tooling check the lazy boot.
func is_cartridge_built(index: int) -> bool:
	return index >= 0 and index < _modules.size() and _modules[index] != null


# --- Public API -------------------------------------------------------------------

## Injects 3D models by id (`&"waste_station"`: PackedScene of the console, from R3).
## A missing or null model shows the primitive stand-in. Can be called before _ready.
func set_model_library(models: Dictionary) -> void:
	_models = models.duplicate()
	if is_node_ready():
		_place_console()


func has_console_model() -> bool:
	return _models.get(MODEL_ID) is PackedScene


## The domain's answer: a session is on (true) or off (false). Ends the "Cargando…" wait.
## Ending a session returns to that cabinet's menu: the player can replay, read the
## credits, or press Volver to reach the catalog.
func set_session_active(active: bool) -> void:
	var starting := active and not _session_active
	if starting:
		_cartridge = _cartridges.selected
		_cartridges.select(_cartridge)
		_menu_cartridge = _cartridge
	if not active and _session_active:
		# Only a cartridge that was built can be running.
		for module: Node3D in _modules:
			if module != null:
				module.call(&"stop")
		if _built_module(CARTRIDGE_TACO) != null:
			_taco.hide()
		_release_doom_mouse()
		_restore_sun()
		_menu_cartridge = _cartridge
		if is_instance_valid(_menu):
			_menu.set_cartridge(_cartridge)
			_menu.show_menu()
	_session_active = active
	_start_pending = false
	if is_node_ready():
		if is_instance_valid(_menu):
			_menu.set_play_pending(false)
		_view = VIEW_PLAYING if active else (VIEW_MENU if _menu_cartridge >= 0 else _view)
		_refresh()
		if starting:
			_start_cartridge()
		_sync_doom_mouse()


func is_session_active() -> bool:
	return _session_active


func is_start_pending() -> bool:
	return _start_pending


## Current screen state: `catalog`, `menu`, `credits` or `playing`.
func get_screen_state() -> StringName:
	return _view


## Alias used by the research notes and older tooling.
func get_view() -> StringName:
	return _view


## Cartridge whose menu or session is open, or -1 in the catalog.
func get_menu_cartridge() -> int:
	return _menu_cartridge


## Opens the per-game main menu (catalog card click or Enter). Ignored while a
## session or a start request is in flight so the public call cannot desync them.
func open_menu(index: int) -> void:
	if _session_active or _start_pending:
		return
	_open_menu(index)


## Shows the credits of the open cabinet menu.
func open_credits() -> void:
	_on_credits_pressed()


## Back: credits -> menu, menu -> catalog. In the catalog it closes the activity.
func back() -> void:
	match _view:
		VIEW_CREDITS:
			_close_credits()
		VIEW_MENU:
			_back_to_catalog()
		_:
			_on_exit_pressed()


## Obstacles jumped in this session (display only).
func get_score() -> int:
	if _cartridge == 0 and is_cartridge_built(CARTRIDGE_TACO):
		return _taco.get_score()
	return 0


func get_bumps() -> int:
	if _cartridge == 0 and is_cartridge_built(CARTRIDGE_TACO):
		return 1 if _taco.is_game_over() else 0
	return 0


func get_runner_height() -> float:
	if _cartridge == 0 and is_cartridge_built(CARTRIDGE_TACO):
		return _taco.get_height()
	return 0.0


## Cartridge module under the shared screen (tests and debug tooling). Null until
## that cartridge has been built (see `is_cartridge_built`); reading never builds.
func get_cartridge_module() -> Node3D:
	return _built_module(clampi(_cartridge, 0, CARTRIDGE_DOOM))


## Makes the runner jump (only while a session is on and the runner is on the road).
func jump() -> void:
	if not _session_active:
		return
	match _cartridge:
		0:
			_taco.jump()
		1:
			_arena.jump()
		2:
			_orbit_game.jump()


## Pulso Verde melee swing (cartridge 1). No effect on other cabinets.
func attack() -> void:
	if not _session_active:
		return
	if _cartridge == 1:
		_arena.attack()


## Starts an Órbita Neón dash (cartridge 2). No effect before level 3.
func dash() -> void:
	if not _session_active:
		return
	if _cartridge == 2:
		_orbit_game.dash()


## Starts the Taco Express slide (cartridge 0).
func slide() -> void:
	if not _session_active:
		return
	if _cartridge == 0:
		_taco.slide()


## Changes the Taco Express lane (cartridge 0): -1 left, +1 right.
func change_lane(direction: int) -> void:
	if not _session_active:
		return
	if _cartridge == 0:
		_taco.change_lane(direction)


## Advances the game by [param delta] seconds. Called every frame; tests call it too.
func step(delta: float) -> void:
	_time += delta
	if not reduce_motion and _console_holder != null:
		_console_holder.rotation.y = _time * 0.5
	if not _session_active:
		return
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
	if _cartridge != 4:
		direction += Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	direction = direction.limit_length()
	match _cartridge:
		0:
			_taco.step(delta, direction)
		3:
			_fog_game.step(delta, direction)
		2:
			_orbit_game.step(delta, direction)
		1:
			_arena.step(delta, direction)
		_:
			_doom.step(delta, direction)
	_hud_timer += delta
	if _hud_timer >= 0.15:
		_hud_timer = 0.0
		_update_score()   # the 3D status line does not reformat every frame


# --- Input and buttons ------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_sync_doom_mouse()
	step(delta)
	if not reduce_motion and _camera != null and _view != VIEW_PLAYING:
		_camera.position.y = _camera_height() + sin(_time * 0.8) * 0.03


## Mouse look for Infernal Resources. `_input` receives every motion, including
## motion with no button held. `_gui_input` only receives a drag.
func _input(event: InputEvent) -> void:
	if _view != VIEW_PLAYING or _cartridge != 4 or not _doom_look_active():
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_doom.look(motion.relative.x * 0.0026, -motion.relative.y * 0.0022)
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _view != VIEW_PLAYING:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed and _cartridge == 4:
			if _doom_look_active():
				_doom.use()
			accept_event()
			return
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed and _cartridge == 4:
			if _doom.is_credits_visible():
				# Mouse players need a way back from the diegetic credits screen.
				_doom.show_credits(false)
			elif _doom.is_victory() or _doom.is_game_over():
				# The victory/game-over text advertises "clic: créditos".
				_doom.show_credits(true)
			else:
				_doom.shoot()
			accept_event()
			return
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			if _cartridge == 0:
				jump()
			elif _cartridge == 1:
				attack()
			accept_event()


## True while Infernal Resources is being played, not on its end screens.
func _doom_look_active() -> bool:
	return (
		is_instance_valid(_built_module(CARTRIDGE_DOOM))
		and _doom.is_started()
		and not _doom.is_credits_visible()
		and not _doom.is_victory()
		and not _doom.is_game_over()
	)


## Captures the mouse for the whole Infernal Resources run, and gives it back
## on the end screens and when the session closes.
func _sync_doom_mouse() -> void:
	var capture := _session_active and _view == VIEW_PLAYING and _cartridge == 4 and _doom_look_active()
	if capture:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_doom_mouse_captured = true
	elif _doom_mouse_captured:
		_release_doom_mouse()


func _release_doom_mouse() -> void:
	if _doom_mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_doom_mouse_captured = false


func _exit_tree() -> void:
	_release_doom_mouse()
	var boot := get_node_or_null("BootSound") as AudioStreamPlayer
	if boot != null:
		boot.stop()
		boot.stream = null


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if is_booting():
		# The intro eats every key and button: the first press skips it, and nothing
		# reaches the catalog behind it until it is gone.
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
			get_viewport().set_input_as_handled()
			if event.is_pressed() and not event.is_echo():
				_boot_intro.skip()
		return
	var back := _is_back_event(event)
	match _view:
		VIEW_CATALOG:
			if is_instance_valid(_tv_catalog) and _tv_catalog.navigate(event):
				get_viewport().set_input_as_handled()
				return
			if back:
				get_viewport().set_input_as_handled()
				_on_exit_pressed()
		VIEW_CREDITS:
			if back:
				get_viewport().set_input_as_handled()
				_close_credits()
				return
			# Keep Enter/Space working even if a mouse click released the focus
			# from "Volver al menú": the credits back path must never be dead.
			if is_instance_valid(_menu) and _menu.navigate(event):
				get_viewport().set_input_as_handled()
		VIEW_MENU:
			if back:
				get_viewport().set_input_as_handled()
				# The start request is already emitted; while it is pending the screen
				# waits for the domain answer instead of abandoning it silently. The
				# domain can refuse with set_session_active(false), which re-enables
				# the menu (see test_arcade_menus).
				if not _start_pending:
					_back_to_catalog()
				return
			if is_instance_valid(_menu) and _menu.navigate(event):
				get_viewport().set_input_as_handled()
		VIEW_PLAYING:
			if back:
				get_viewport().set_input_as_handled()
				if _cartridge == 4 and _doom.is_credits_visible():
					# Back closes the in-game credits before it leaves the session.
					_doom.show_credits(false)
					return
				_on_exit_pressed()
				return
			if event is InputEventKey and event.pressed and not event.echo:
				var key_event := event as InputEventKey
				var key_code: int = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
				if _handle_play_key(key_code):
					get_viewport().set_input_as_handled()
					return
			if event.is_action_pressed(&"ui_accept"):
				get_viewport().set_input_as_handled()
				_accept_in_play()


## Keyboard routing per cartridge while a session runs. Returns true when used.
func _handle_play_key(key: int) -> bool:
	if key == KEY_R:
		_restart_cartridge()
		return true
	match _cartridge:
		0:
			match key:
				KEY_SPACE, KEY_UP, KEY_W:
					_taco.jump()
				KEY_S, KEY_DOWN:
					_taco.slide()
				KEY_A, KEY_LEFT:
					_taco.change_lane(-1)
				KEY_D, KEY_RIGHT:
					_taco.change_lane(1)
				_:
					return false
		2:
			match key:
				KEY_SHIFT:
					_orbit_game.dash()
				_:
					return false
		4:
			match key:
				KEY_SPACE:
					_doom.jump()
				KEY_ENTER, KEY_KP_ENTER:
					if _doom.is_victory() or _doom.is_game_over():
						_doom.show_credits(not _doom.is_credits_visible())
					else:
						_doom.shoot()
				KEY_C:
					if _doom.is_victory() or _doom.is_game_over():
						_doom.show_credits(not _doom.is_credits_visible())
					else:
						return false
				KEY_E:
					_doom.use()
				KEY_1:
					_doom.set_weapon(0)
				KEY_2:
					_doom.set_weapon(1)
				_:
					return false
		_:
			return false
	return true


## Enter/space fallback for mouse-less test harnesses and gamepads.
func _accept_in_play() -> void:
	if _cartridge == 0:
		_taco.jump()
	elif _cartridge == 4:
		# Victory and game over both expose the satirical credits; Enter
		# toggles them instead of firing a weapon that cannot shoot.
		if _doom.is_victory() or _doom.is_game_over():
			_doom.show_credits(not _doom.is_credits_visible())
		else:
			_doom.shoot()
	else:
		jump()


func _restart_cartridge() -> void:
	match _cartridge:
		0:
			_taco.restart()
			_update_score()
		4:
			_doom.restart()
			_update_score()
		_:
			_start_cartridge()


func _is_back_event(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back"))


## Bottom hint line. Doom swaps it for the modal actions so the shared chrome
## never says "disparar" while the credits or the contract screens are open.
func _hint_text() -> String:
	if _session_active and _cartridge == 4:
		if _doom.is_credits_visible():
			return "Enter/C/clic: volver · Esc: cerrar créditos"
		if _doom.is_victory() or _doom.is_game_over():
			return "R: reiniciar · C/Enter/clic: créditos · Esc: salir"
	return Cabinet.hint(_cartridge)


func _on_play_pressed() -> void:
	if _session_active or _start_pending:
		return
	if _view != VIEW_MENU:
		return
	if _menu_cartridge < 0:
		_open_menu(_cartridges.selected)
	_cartridge = _menu_cartridge
	_cartridges.select(_cartridge)
	_start_pending = true
	_menu.set_play_pending(true)
	_refresh()
	session_start_requested.emit()


func _on_credits_pressed() -> void:
	if _view != VIEW_MENU or _menu_cartridge < 0 or _start_pending:
		return
	_menu.show_credits()
	_view = VIEW_CREDITS
	_refresh()


func _close_credits() -> void:
	if _view != VIEW_CREDITS:
		return
	_menu.show_menu()
	_view = VIEW_MENU
	_refresh()


func _open_menu(index: int) -> void:
	_cartridge = clampi(index, 0, GAME_NAMES.size() - 1)
	_menu_cartridge = _cartridge
	_cartridges.select(_cartridge)
	_menu.set_cartridge(_cartridge)
	_menu.show_menu()
	_view = VIEW_MENU
	if is_instance_valid(_tv_catalog):
		_tv_catalog.index = _cartridge
		_tv_catalog.queue_redraw()
	_refresh()


## Catalog "Créditos" button: opens that cabinet's menu and shows its credits.
func _open_catalog_credits(index: int) -> void:
	_open_menu(index)
	_on_credits_pressed()


func _back_to_catalog() -> void:
	if _view != VIEW_MENU or _start_pending:
		return
	if not is_instance_valid(_tv_catalog):
		_on_exit_pressed()
		return
	_menu_cartridge = -1
	_view = VIEW_CATALOG
	_tv_catalog.index = _cartridge
	_tv_catalog.queue_redraw()
	_refresh()


func _on_exit_pressed() -> void:
	if _session_active:
		session_end_requested.emit()
		if is_instance_valid(_tv_catalog):
			return
	elif _start_pending:
		_start_pending = false
		_menu.set_play_pending(false)
		_refresh()
	close_requested.emit()


func _refresh() -> void:
	if not is_node_ready():
		return
	if _view != VIEW_CATALOG and is_booting():
		_end_boot_intro()  # The player (or a test) opened something else: no intro over it.
	var catalog_visible := _view == VIEW_CATALOG and is_instance_valid(_tv_catalog)
	if is_instance_valid(_tv_catalog):
		_tv_catalog.visible = catalog_visible
	_menu.visible = _view == VIEW_MENU or _view == VIEW_CREDITS
	_hud.visible = _view == VIEW_PLAYING
	_showroom.visible = _view != VIEW_PLAYING
	if _built_module(CARTRIDGE_TACO) != null:
		_taco.visible = _view == VIEW_PLAYING and _cartridge == 0
	if _view != VIEW_PLAYING and _built_module(CARTRIDGE_DOOM) != null:
		_doom.hide()
	_cartridges.visible = false
	if _view != VIEW_PLAYING:
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_camera.fov = 50.0
		_camera.position = Vector3(0, _camera_height(), 4.2)
		_camera.look_at(Vector3(0, 0.9, 0))
	_hud.set_cartridge(_cartridge)
	_status.text = Cabinet.kicker(_cartridge) if _view == VIEW_PLAYING and _cartridge != 4 else ""
	_hint.text = _hint_text()
	# The Doom HUD is diegetic: the generic chrome only keeps title/hint/exit.
	var doom_hud := _cartridge == 4
	_hud.status_label.visible = not doom_hud
	_hud.score_label.visible = not doom_hud
	_hud.set_texts(Cabinet.styled_title(_cartridge), _status.text, "", _hint.text)
	_update_score()
	if is_visible_in_tree():
		_focus_later.call_deferred()


func _update_score() -> void:
	if _score_label == null:
		return
	# The score line only shows while playing, and a session builds its cartridge
	# first; an unbuilt cartridge has nothing to report.
	if _built_module(_cartridge) == null:
		_score_label.text = ""
		_hint.text = _hint_text()
		_hud.set_texts(Cabinet.styled_title(_cartridge), _status.text, _score_label.text, _hint.text)
		return
	match _cartridge:
		# 56 keeps the three real crash lines and their "R reintentar" segment;
		# the HUD auto-fit then handles the actual pixel width.
		0: _score_label.text = _compact_status(_taco.status(), 56)
		2: _score_label.text = _compact_status(_orbit_game.status(), 46)
		3: _score_label.text = _compact_status(_fog_game.status(), 56 if not _fog_game.result.is_empty() else 46)
		4: _score_label.text = ""
		_: _score_label.text = _arena.status()
	_hint.text = _hint_text()
	_hud.set_texts(Cabinet.styled_title(_cartridge), _status.text, _score_label.text, _hint.text)


## Keeps the HUD line inside its frame: whole status segments only, never a
## mid-word cut. The full status stays available on the game nodes.
func _compact_status(status: String, max_chars: int) -> String:
	if status.length() <= max_chars:
		return status
	var segments := status.split(" · ")
	var result := ""
	for segment in segments:
		var candidate := segment if result.is_empty() else result + " · " + segment
		if candidate.length() > max_chars:
			break
		result = candidate
	return result if not result.is_empty() else status.left(max_chars)


func _start_cartridge() -> void:
	_hud_timer = 0.0
	match _cartridge:
		0:
			_sun.visible = true
			_taco.show()
			_taco.start(_camera)
		1:
			_sun.visible = true
			_arena.start(_camera)
		2:
			_sun.visible = true
			_orbit_game.start(_camera)
		3:
			_sun.visible = true
			_fog_game.start(_camera)
		_:
			# Doom brings its own hell sun and room lights; the showroom sun would
			# double every shadow.
			_sun.visible = false
			_doom.start(_camera)
	_update_score()


## Restores the shared showroom directional light after a Doom session.
func _restore_sun() -> void:
	if _sun != null:
		_sun.visible = true


func _focus_later() -> void:
	if _view == VIEW_MENU and _menu.play_button.is_visible_in_tree() and not _menu.play_button.disabled:
		_menu.play_button.grab_focus()
	elif _view == VIEW_CREDITS and _menu.credits_back_button.is_visible_in_tree():
		_menu.credits_back_button.grab_focus()
	elif is_visible_in_tree():
		grab_focus()


func _camera_height() -> float:
	return 1.6 if _view == VIEW_PLAYING else 1.5



# --- 3D ------------------------------------------------------------------------------

func _build_view() -> void:
	var container := SubViewportContainer.new()
	container.name = "View3D"
	container.stretch = true
	container.stretch_shrink = 2   # chunky low-poly look, cheap to render
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.name = "WasteViewport"
	_viewport.own_world_3d = true
	container.add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.06, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.33, 0.7)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "ShowroomSun"
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 1.0
	_viewport.add_child(sun)
	_sun = sun
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_viewport.add_child(_camera)
	_build_showroom()


func _build_showroom() -> void:
	_showroom = Node3D.new()
	_showroom.name = "Showroom"
	_viewport.add_child(_showroom)
	_box(Vector3(14, 0.1, 8), Vector3(0, -0.05, -1), ROOM.darkened(0.2), _showroom)
	_box(Vector3(14, 6, 0.1), Vector3(0, 3, -3), ROOM, _showroom)
	# TV on the wall with its screen glowing, and a low stand under the console.
	var tv := _box(Vector3(2.8, 1.6, 0.12), Vector3(0, 2.4, -2.9), Color(0.08, 0.08, 0.1), _showroom)
	var screen := _box(Vector3(2.6, 1.4, 0.02), Vector3(0, 0, 0.07), Color(0.25, 0.8, 0.95), tv)
	var mat := screen.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.6, 0.9)
	mat.emission_energy_multiplier = 0.8
	_box(Vector3(2.2, 0.45, 1.0), Vector3(0, 0.22, 0), Color(0.478, 0.29, 0.227), _showroom)
	_console_holder = Node3D.new()
	_console_holder.name = "Console"
	_console_holder.position = Vector3(0, 0.45, 0)
	_showroom.add_child(_console_holder)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.2, 2.2, 1.5)
	lamp.light_color = Color(1.0, 0.85, 0.55)
	lamp.light_energy = 1.4
	lamp.omni_range = 6.0
	_showroom.add_child(lamp)


## Puts the injected console (fitted to 1.4 units high, standing on the stand) or the
## primitive stand-in on the stand.
func _place_console() -> void:
	for child in _console_holder.get_children():
		_console_holder.remove_child(child)
		child.queue_free()
	var model: Node3D
	if has_console_model():
		var instance: Node = (_models[MODEL_ID] as PackedScene).instantiate()
		if instance is Node3D:
			model = instance
		else:
			instance.free()
	if model == null:
		model = _stand_in_console()
	model.name = "Model"
	var fit := Node3D.new()
	fit.name = "Fit"
	_console_holder.add_child(fit)
	fit.add_child(model)
	var box: AABB = _bounds(model)
	if box.size.length() > 0.0:
		var factor: float = 1.4 / maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.6)
		fit.scale = Vector3.ONE * factor
		fit.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * factor


## White taco-shaped console made of primitives (until R1 injects R3's model).
func _stand_in_console() -> Node3D:
	var console := Node3D.new()
	var shell := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 0.5
	mesh.radial_segments = 10
	shell.mesh = mesh
	shell.rotation.x = PI * 0.5
	shell.position = Vector3(0, 0.7, 0)
	shell.material_override = _material(CONSOLE_WHITE)
	console.add_child(shell)
	_box(Vector3(1.5, 0.12, 0.6), Vector3(0, 0.06, 0), CONSOLE_WHITE.darkened(0.1), console)
	_box(Vector3(0.3, 0.06, 0.02), Vector3(0, 0.75, 0.26), Palette.BRAND_YELLOW, console)
	return console


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inverse: Transform3D = node.global_transform.affine_inverse() if node.is_inside_tree() else Transform3D.IDENTITY
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var local: Transform3D = (inverse * mesh_node.global_transform) if node.is_inside_tree() else _relative_transform(node, mesh_node)
		var b: AABB = local * mesh_node.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _relative_transform(ancestor: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			t = (current as Node3D).transform * t
		current = current.get_parent()
	return t


func _box(box_size: Vector3, pos: Vector3, color: Color, parent: Node) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color)
	parent.add_child(node)
	return node


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat


# --- 2D overlay --------------------------------------------------------------------

func _build_ui() -> void:
	_hud = ArcadeHud.new()
	_hud.name = "Overlay"
	add_child(_hud)
	_hud.exit_pressed.connect(_on_exit_pressed)
	_status = _hud.status_label
	_score_label = _hud.score_label
	_hint = _hud.hint_label
	_exit = _hud.exit_button
	_menu = ArcadeMenu.new()
	_menu.name = "Menu"
	add_child(_menu)
	_menu.play_pressed.connect(_on_play_pressed)
	_menu.credits_pressed.connect(_on_credits_pressed)
	_menu.back_pressed.connect(_back_to_catalog)
	_menu.credits_back_pressed.connect(_close_credits)
	# Kept as a hidden developer/legacy selector: the catalog is the visible one.
	_cartridges = OptionButton.new()
	_cartridges.name = "Cartridges"
	_cartridges.add_theme_font_size_override(&"font_size", 25)
	for title: String in GAME_NAMES:
		_cartridges.add_item(title)
	_cartridges.visible = false
	add_child(_cartridges)
	_hud.visible = false
	_menu.visible = false


## Console boot chime (exclusive to the Waste Station), played by power_on().
func _play_boot() -> void:
	var boot := get_node_or_null(^"BootSound") as AudioStreamPlayer
	if boot == null:
		boot = AudioStreamPlayer.new()
		boot.name = "BootSound"
		boot.stream = preload("res://game/presentation/hud/arcade/sounds/ws_boot.wav")
		boot.volume_db = -8.0
		boot.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(boot)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		boot.play()
