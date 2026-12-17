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

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "options"

## Scene the game really starts with. Tests point it at a small scene.
@export_file("*.tscn") var target_scene: String = "res://game/app/main.tscn"
## Mounts the target when it is ready. Tests turn it off to inspect the switch.
@export var auto_switch: bool = true
@export var reduce_motion: bool = false

@onready var _intro: Control = %Intro

var _loaded: PackedScene = null
var _requested: bool = false
var _leaving: bool = false
var _done: bool = false


func _ready() -> void:
	_apply_saved_preferences()
	_intro.set(&"reduce_motion", reduce_motion)
	_intro.connect(&"left", _on_intro_left)
	_intro.call(&"play")
	_request_load()


## Closing the window mid-load would tear the loader down under its worker thread
## (errors on exit). Waiting for the load to end keeps the exit clean.
func _exit_tree() -> void:
	if _requested and _loaded == null and not _done:
		_loaded = ResourceLoader.load_threaded_get(target_scene) as PackedScene


func _process(_delta: float) -> void:
	if _done or _leaving:
		return
	_poll_load()
	if _loaded != null and _intro.call(&"is_settled"):
		_leaving = true
		_intro.call(&"leave")


## Polls the threaded load. Falls back to a blocking load on failure.
func _poll_load() -> void:
	if _loaded != null or not _requested:
		return
	match ResourceLoader.load_threaded_get_status(target_scene):
		ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = ResourceLoader.load_threaded_get(target_scene) as PackedScene
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_:
			push_error("Boot: threaded load of %s failed; loading it on the main thread." % target_scene)
			_loaded = load(target_scene) as PackedScene
	if _loaded == null:
		push_error("Boot: %s is not a scene." % target_scene)
		_done = true


func _request_load() -> void:
	if target_scene.is_empty():
		return
	var error := ResourceLoader.load_threaded_request(target_scene, "", true)
	if error != OK:
		push_error("Boot: could not request %s (%s); loading it on the main thread." % [target_scene, error_string(error)])
		_loaded = load(target_scene) as PackedScene
	_requested = true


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
