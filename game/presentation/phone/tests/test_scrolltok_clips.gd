extends SceneTree
## Headless tests for #188 in ScrollTok: local clips as animated low-poly 3D scenes,
## pixelated on purpose, visited in a shuffled order that never repeats a clip right away.
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_scrolltok_clips.gd

const APP_PATH := "res://game/presentation/phone/apps/scrolltok/scrolltok_app.tscn"
const ClipView = preload("res://game/presentation/phone/apps/scrolltok/scripts/scrolltok_clip_view.gd")

var _failures: int = 0


func _initialize() -> void:
	await _test_every_clip_is_3d()
	await _test_shuffle_without_repeats()
	await _test_frozen_when_stopped()
	await _test_video_mode_explains_refusal()
	await _test_swipe_reported_with_reduce_motion()
	_test_sources_are_local()
	if _failures == 0:
		print("test_scrolltok_clips: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_every_clip_is_3d() -> void:
	var app: Control = await _app(11)
	var view: Node = app.find_child("Clip3D", true, false)
	_check(view is SubViewportContainer, "the clip is a 3D view (SubViewportContainer), not a 2D drawing")
	var container := view as SubViewportContainer
	_check(container.stretch and container.stretch_shrink >= 3 and container.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "rendered at low resolution with nearest filtering: pixelated on purpose")
	var viewport: SubViewport = view.find_child("ClipViewport", true, false)
	_check(viewport != null and viewport.own_world_3d, "each feed has its own small 3D world")
	var ids: Array[StringName] = []
	for clip in app.CLIPS:
		ids.append(clip["glyph"])
	for id in ids:
		_check(ClipView.CLIP_IDS.has(id), "clip '%s' has a 3D scene" % id)
	app.set_active(true)
	for k in app.get_clip_count():
		var id: StringName = app.get_clip_id()
		_check(view.get_clip_id() == id and view.get_part_count() >= 3, "clip '%s' is built from 3D parts (%d)" % [id, view.get_part_count()])
		_check(_has_mesh(viewport), "clip '%s' has meshes" % id)
		app.next_clip()
		await process_frame
	_check(view.is_playing(), "the clip plays while the feed runs")
	app.get_parent().free()


func _test_shuffle_without_repeats() -> void:
	var app: Control = await _app(5)
	app.set_active(true)
	var count: int = app.get_clip_count()
	var seen: Array[int] = [app.get_clip_index()]
	var previous: int = app.get_clip_index()
	var repeats: int = 0
	var rounds_ok: bool = true
	for step in count * 6:
		app.next_clip()
		var index: int = app.get_clip_index()
		if index == previous:
			repeats += 1
		previous = index
		seen.append(index)
	_check(repeats == 0, "no clip comes back right away (%d repeats)" % repeats)
	# After the first clip, every round of `count` steps shows every clip once.
	for start in range(1, seen.size() - count + 1, count):
		var round_ids: Dictionary = {}
		for k in count:
			round_ids[seen[start + k]] = true
		if round_ids.size() != count:
			rounds_ok = false
	_check(rounds_ok, "the feed goes through the whole set before repeating one: %s" % str(seen))
	var other: Control = await _app(99)
	other.set_active(true)
	var order_a: Array[int] = []
	var order_b: Array[int] = []
	for step in count:
		app.next_clip()
		other.next_clip()
		order_a.append(app.get_clip_index())
		order_b.append(other.get_clip_index())
	_check(order_a != order_b or count < 3, "the order is shuffled (two seeds, two orders)")
	app.get_parent().free()
	other.get_parent().free()


## A swipe is reported (the m08 "desliza un video" task listens to it) in the 3D feed and
## with reduce_motion on: only the slide animation depends on the setting.
func _test_swipe_reported_with_reduce_motion() -> void:
	for reduced: bool in [false, true]:
		var app: Control = await _app(7)
		app.reduce_motion = reduced
		app.set_active(true)
		var swipes: Array[int] = [0]
		app.clip_swiped.connect(func(_forward: bool) -> void: swipes[0] += 1)
		app.next_clip()
		_check(swipes[0] == 1, "a swipe is reported with reduce_motion %s (got %d)" % [reduced, swipes[0]])
		app._next_clip(false)   # the feed's own timer
		_check(swipes[0] == 1, "the automatic advance is not a swipe (got %d)" % swipes[0])
		app.get_parent().free()


func _test_frozen_when_stopped() -> void:
	var app: Control = await _app(3)
	var view: Node = app.find_child("Clip3D", true, false)
	_check(not view.is_playing(), "stopped feed: the clip is a still frame")
	app.set_active(true)
	_check(view.is_playing(), "running feed: the clip moves")
	app.set_active(false)
	_check(not view.is_playing(), "stopped again: the clip freezes")
	app.get_parent().free()


## No internet content: the clip scripts load nothing outside the project.
func _test_video_mode_explains_refusal() -> void:
	var holder := Control.new()
	holder.size = Vector2(430, 860)
	root.add_child(holder)
	var app: Control = (load(APP_PATH) as PackedScene).instantiate()
	var streams: Array[VideoStream] = [VideoStreamTheora.new()]
	app.set_clip_streams(streams)
	holder.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	app.set_active(false)
	await process_frame
	var retry := app.find_child("StartButton", true, false) as Button
	var notice := app.find_child("UnavailableNotice", true, false) as Label
	_check(retry != null and retry.visible and retry.text == "Reintentar", "video mode shows a retry button when the feed is not running")
	_check(notice != null and notice.visible and not notice.text.is_empty(), "video mode explains why the screen is empty")
	var requests: Array[int] = [0]
	app.start_requested.connect(func() -> void: requests[0] += 1)
	retry.pressed.emit()
	_check(requests[0] == 1 and retry.disabled and retry.text == "Cargando…", "retry asks the domain to start again and waits")
	app.set_active(false)
	_check(retry.visible and not retry.disabled and retry.text == "Reintentar", "a second refusal offers the retry again")
	holder.free()


func _test_sources_are_local() -> void:
	for path in ["res://game/presentation/phone/apps/scrolltok/scripts/scrolltok_clip_view.gd", "res://game/presentation/phone/apps/scrolltok/scripts/scrolltok_app.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		_check(not source.contains("http") and not source.contains("HTTPRequest"), "%s uses no internet content" % path.get_file())
		_check(not source.contains("func _draw_glyph"), "%s draws no 2D clip art" % path.get_file())


func _app(seed_value: int) -> Control:
	var holder := Control.new()
	holder.size = Vector2(430, 860)
	root.add_child(holder)
	var app: Control = (load(APP_PATH) as PackedScene).instantiate()
	app.shuffle_seed = seed_value
	holder.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	return app


func _has_mesh(node: Node) -> bool:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).mesh != null:
			return true
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("  FAIL ", label)
