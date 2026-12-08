extends SubViewport
## Silent video texture shared by the employees in view.

const MEDIA := preload("res://game/world/first_person/scrolltok/scrolltok_feed.gd")
const SWIPE_SECONDS := 0.28

var _videos: Array[VideoStreamPlayer] = []
var _front := 0
var _elapsed := 0.0
var _index := -1
var _swipe: Tween


func _ready() -> void:
	size = Vector2i(90, 160)
	render_target_update_mode = UPDATE_DISABLED
	for index in 2:
		var player := VideoStreamPlayer.new()
		player.expand = true
		player.loop = true
		player.volume_db = -80.0
		player.size = Vector2(size)
		player.position.y = size.y * index
		add_child(player)
		_videos.append(player)
	set_process(false)


func set_active(active: bool) -> void:
	if active == is_processing():
		return
	set_process(active)
	render_target_update_mode = UPDATE_ALWAYS if active else UPDATE_DISABLED
	if active and _index < 0:
		_play(_videos[_front])
	for player in _videos:
		player.paused = not active
	if _swipe != null and _swipe.is_valid():
		if active:
			_swipe.play()
		else:
			_swipe.pause()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 5.0:
		return
	_elapsed = 0.0
	var previous := _videos[_front]
	_front = 1 - _front
	var next := _videos[_front]
	next.position.y = size.y
	_play(next)
	_swipe = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD)
	_swipe.tween_property(previous, ^"position:y", -float(size.y), SWIPE_SECONDS)
	_swipe.tween_property(next, ^"position:y", 0.0, SWIPE_SECONDS)
	_swipe.chain().tween_callback(previous.stop)


func _play(player: VideoStreamPlayer) -> void:
	_index = posmod(_index + 13, MEDIA.CLIPS.size())
	player.stream = MEDIA.CLIPS[_index]
	player.play()
