extends SceneTree

const APP := preload("res://game/presentation/phone/apps/scrolltok/scrolltok_app.tscn")
const MEDIA := preload("res://game/world/first_person/scrolltok/scrolltok_feed.gd")
const VIDEO_POINT := Vector2(190, 350)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var streams := MEDIA.shared_streams()
	var ids: Array[String] = []
	for clip in streams:
		ids.append(clip.resource_path.get_file().get_basename())
	assert(ids.size() == 40)
	for index in range(1, 41):
		var id := "tiktok_%02d" % index
		assert(ids.count(id) == 1 and MEDIA.SHARED_POSTS[id].size() == 2)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(430, 860)
	root.add_child(viewport)
	var app := APP.instantiate()
	app.reduce_motion = true
	app.set_clip_streams(streams, MEDIA.SHARED_POSTS)
	viewport.add_child(app)
	await process_frame
	app.set_active(true)

	_click(viewport, VIDEO_POINT)
	assert(_likes(app) == "0" and app._heart_bursts.is_empty())
	_click(viewport, VIDEO_POINT)
	assert(_likes(app) == "1" and app._heart_bursts.size() == 1)
	_click(viewport, VIDEO_POINT)
	assert(_likes(app) == "1" and app._heart_bursts.size() == 2)
	var liked_post: StringName = app.get_clip_id()
	await create_timer(app.HEART_SECONDS + 0.1).timeout
	assert(app._heart_bursts.is_empty() and _likes(app) == "1")

	_click(viewport, VIDEO_POINT)
	_push(viewport, VIDEO_POINT, MOUSE_BUTTON_WHEEL_DOWN, true)
	assert(app.get_clip_id() != liked_post and _likes(app) == "0")
	_click(viewport, VIDEO_POINT)
	assert(app._heart_bursts.is_empty() and _likes(app) == "0")
	_push(viewport, VIDEO_POINT, MOUSE_BUTTON_WHEEL_UP, true)
	assert(app.get_clip_id() == liked_post and _likes(app) == "1")

	_click(viewport, app._media_action_center(0))
	assert(_likes(app) == "0" and app._heart_bursts.is_empty())
	_click(viewport, app._media_action_center(1))
	assert(app._comment_panel.visible and _likes(app) == "0")
	app._comment_panel.hide()
	var first_round := {app.get_clip_id(): true}
	var recent: Array[StringName] = [app.get_clip_id()]
	for step in range(1, streams.size() * 3):
		_push(viewport, VIDEO_POINT, MOUSE_BUTTON_WHEEL_DOWN, true)
		var id: StringName = app.get_clip_id()
		assert(id not in recent)
		if step < streams.size():
			first_round[id] = true
		recent.append(id)
		if recent.size() > MEDIA.REPEAT_GAP:
			recent.pop_front()
	assert(first_round.size() == streams.size())
	viewport.queue_free()
	await process_frame
	print("PASS: %d distinct posts, ten-post spacing, taps, clip history and side actions" % ids.size())
	quit()


func _click(viewport: SubViewport, point: Vector2) -> void:
	for pressed in [true, false]:
		_push(viewport, point, MOUSE_BUTTON_LEFT, pressed)


func _push(viewport: SubViewport, point: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.global_position = point
	event.pressed = pressed
	viewport.push_input(event, true)


func _likes(app: Control) -> String:
	return app.get_clip_counters()[&"likes"]
