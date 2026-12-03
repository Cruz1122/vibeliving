extends VideoStreamPlayer

const CLIPS: Array[VideoStream] = [
	preload("res://game/world/first_person/scrolltok/sahur_echo.ogv"),
	preload("res://game/world/first_person/scrolltok/rap_cappuccino.ogv"),
	preload("res://game/world/first_person/scrolltok/meme_67_cartoon.ogv"),
	preload("res://game/world/first_person/scrolltok/meme_67_gesture.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_hades.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_laugh.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_meme.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_sing.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_01.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_02.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_03.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_04.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_05.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_06.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_07.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_08.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_09.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_10.ogv"),
]
const SCREEN_SHADER := preload("res://game/world/first_person/scrolltok/phone_screen.gdshader")
const REPEAT_GAP := 10

var _screen: MeshInstance3D
var _screen_material := ShaderMaterial.new()
var _remaining: Array[VideoStream]
var _history: Array[VideoStream]
var _post_index := 0
var _scroll_step := 1
var _swapped := false


func _ready() -> void:
	finished.connect(_play_current)


func open_on(screen: MeshInstance3D) -> void:
	_screen = screen
	_screen_material.shader = SCREEN_SHADER
	_screen_material.set_shader_parameter("slide", 0.0)
	_screen.material_override = _screen_material
	if _history.is_empty():
		_history.append(_draw_next())
	_play_current()


func close_feed() -> void:
	stop()
	if is_instance_valid(_screen):
		_screen.material_override = null
	_screen = null


func begin_scroll(forward: bool) -> bool:
	if not forward and _post_index == 0:
		return false
	_scroll_step = 1 if forward else -1
	_swapped = false
	return true


func update_scroll(progress: float) -> void:
	if progress >= 0.5 and not _swapped:
		_post_index += _scroll_step
		if _post_index == _history.size():
			_history.append(_draw_next())
		_play_current()
		_swapped = true
	var slide := progress * 2.0 - (2.0 if _swapped else 0.0)
	_screen_material.set_shader_parameter("slide", slide * _scroll_step)


func _play_current() -> void:
	if not is_instance_valid(_screen):
		return
	stop()
	stream = _history[_post_index]
	play()
	_screen_material.set_shader_parameter("video_frame", get_video_texture())


func _draw_next() -> VideoStream:
	var recent := _history.slice(maxi(0, _history.size() - REPEAT_GAP))
	var previous_series := "" if recent.is_empty() else _series(recent.back())
	if _remaining.is_empty():
		_remaining = CLIPS.duplicate()
		_remaining.shuffle()
	# A clip skipped at the start of a round stays available for later in the round.
	var next_index := -1
	for index in range(_remaining.size() - 1, -1, -1):
		var candidate := _remaining[index]
		if recent.has(candidate):
			continue
		if _series(candidate) != previous_series:
			return _remaining.pop_at(index)
		if next_index < 0:
			next_index = index
	assert(next_index >= 0, "The shuffled feed needs more clips than its repeat gap.")
	return _remaining.pop_at(next_index)


func _series(clip: VideoStream) -> String:
	var name := clip.resource_path.get_file()
	return "meme_67" if name.begins_with("meme_67_") else name
