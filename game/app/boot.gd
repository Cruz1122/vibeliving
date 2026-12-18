extends Control
## Light first scene: the 3D opening (boot_intro.gd) plays while the game scene loads
## on a worker thread; then the tree switches to the game.
##
## There is no progress bar: load time varies from one computer to another. The
## intro plays its full choreography, then the logo idles (shining) for as long as
## the load still needs. Once both are done the intro fades to the background
## purple, that frame is drawn, and only then the game is mounted: its `_ready`
## blocks the main thread for a moment, and a plain purple frame hides that freeze.
## The title then plays its own entrance.

signal finished(scene: PackedScene)

const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "options"

## Scene the game really starts with. Tests point it at a small scene.
@export_file("*.tscn") var target_scene: String = "res://game/app/main.tscn"
## Mounts the target when it is ready. Tests turn it off to inspect the switch.
@export var auto_switch: bool = true
@export var reduce_motion: bool = false
## Loads on a thread. Off under the headless dummy renderer, like ModelWarmup: its mesh
## storage is not safe against a thread that creates meshes while the intro builds its own
## (the boot aborted now and then in CI).
var use_thread: bool = DisplayServer.get_name() != "headless"

@onready var _intro: Control = %Intro

var _loaded: PackedScene = null
## Loads the target with a plain blocking load. ResourceLoader.load_threaded_request()
## is not used: with scenes that share scripts and preloads (Godot 4.7.2) it leaks its
## load tokens at exit, and now and then it loses a dependency or crashes.
var _loader: Thread = null
## The player closed the window while the thread was still loading.
var _closing: bool = false
var _leaving: bool = false
var _done: bool = false


func _ready() -> void:
	_apply_saved_preferences()
	_apply_saved_volumes()
	_intro.set(&"reduce_motion", reduce_motion)
	_intro.set(&"sounds", true)
	_intro.connect(&"left", _on_intro_left)
	_intro.call(&"play")
	_request_load()


## Closing the window mid-load would tear the loader down under its thread. Some models
## need drawn frames to finish loading, so the boot keeps running, minimized, and quits
## as soon as the load ends.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _loader != null and not _closing:
		_closing = true
		get_window().mode = Window.MODE_MINIMIZED


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
	_take_loaded()


func _process(_delta: float) -> void:
	if _done or _leaving:
		return
	_poll_load()
	if _closing:
		if _loader == null:
			_done = true
			get_tree().quit()
		return
	if _loaded != null and _intro.call(&"is_settled"):
		_leaving = true
		_intro.call(&"leave")


## Takes the scene once the thread is done. Falls back to a blocking load on failure.
func _poll_load() -> void:
	if _loader == null or _loader.is_alive():
		return
	_take_loaded()
	if _loaded == null:
		push_error("Boot: threaded load of %s failed; loading it on the main thread." % target_scene)
		_loaded = load(target_scene) as PackedScene
	if _loaded == null:
		push_error("Boot: %s is not a scene." % target_scene)
		_done = true


## Joins the loader thread, waiting for it if it is still at work.
func _take_loaded() -> void:
	if _loader == null:
		return
	if _loader.is_alive():
		# Some models need the main thread while they load (the skinned mannequins), and a
		# bare join never serves it. Joining the load in flight through ResourceLoader does.
		if ResourceLoader.load_threaded_request(target_scene) == OK:
			ResourceLoader.load_threaded_get(target_scene)
	_loaded = _loader.wait_to_finish() as PackedScene
	_loader = null
	get_tree().auto_accept_quit = true


func _request_load() -> void:
	if target_scene.is_empty():
		return
	if not use_thread:
		_loaded = load(target_scene) as PackedScene
		if _loaded == null:
			push_error("Boot: %s is not a scene." % target_scene)
			_done = true
		return
	get_tree().auto_accept_quit = false  # see _notification
	_loader = Thread.new()
	var error := _loader.start(ResourceLoader.load.bind(target_scene))
	if error != OK:
		push_error("Boot: could not start loading %s (%s); loading it on the main thread." % [target_scene, error_string(error)])
		_loader = null
		get_tree().auto_accept_quit = true
		_loaded = load(target_scene) as PackedScene


func _on_intro_left() -> void:
	# Two frames: one to draw the purple, one so it reaches the screen before the freeze.
	await get_tree().process_frame
	await get_tree().process_frame
	_done = true
	finished.emit(_loaded)
	if auto_switch:
		get_tree().change_scene_to_packed(_loaded)


func is_loaded() -> bool:
	return _loaded != null


func is_done() -> bool:
	return _done


## The opening sounds before the AudioDirector exists, so the player's volumes go in here.
func _apply_saved_volumes() -> void:
	AudioBuses.ensure_buses()
	var preferences := PlayerPreferences.new(SETTINGS_PATH)
	for channel: StringName in [&"master", &"sfx"]:
		AudioBuses.set_channel_volume(channel, float(preferences.read(channel)))


## Reads the few saved options that matter before the game exists: reduced motion,
## and the window mode and size, so the window does not jump once the game mounts.
func _apply_saved_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	if bool(config.get_value(SETTINGS_SECTION, "reduce_motion", false)):
		reduce_motion = true
	if DisplayServer.get_name() == "headless":
		return
	if bool(config.get_value(SETTINGS_SECTION, "fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if not config.has_section_key(SETTINGS_SECTION, "window_size"):
		return
	var saved: Variant = config.get_value(SETTINGS_SECTION, "window_size")
	if saved is Vector2i and saved in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size_now: Vector2i = (saved as Vector2i).min(screen.size)
		DisplayServer.window_set_size(size_now)
		DisplayServer.window_set_position(screen.position + (screen.size - size_now) / 2)
