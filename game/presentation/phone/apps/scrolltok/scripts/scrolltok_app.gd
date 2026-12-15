extends Control
## ScrollTok: the distraction feed (GCD). A vertical feed of local clips: small animated
## low-poly 3D scenes rendered pixelated on purpose (scrolltok_clip_view.gd, #188), under
## the feed's own overlay (tabs, side column, caption). The feed goes through every clip
## in a shuffled order and never shows the same clip twice in a row.
## Stopped: a dimmed clip and a big "Empezar a scrollear" button that asks to start.
## Running (only after the domain calls set_active(true)): clips auto-advance, the
## wheel / arrow keys / drag go to the next one. There is no stop button: leaving
## the app (Atrás / Inicio / Cerrar) is what stops it, handled by the phone.
## No effects here: dopamine and resistance are R2's. The phone forwards the
## signals as scrolltok_start_requested / scrolltok_stop_requested (contract #12).

## The player wants to start scrolling.
signal start_requested()
signal clip_swiped(forward: bool)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const ClipView = preload("res://game/presentation/phone/apps/scrolltok/scripts/scrolltok_clip_view.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const PINK := Color(1.0, 0.247, 0.51)
## The local clips: caption, author, two gradient colors, the 3D scene id ("glyph", see
## scrolltok_clip_view.gd) and the counters of the side column (likes, comments, saves,
## shares), already formatted.
## Original satirical filler, not final content. # PROVISIONAL (R5: ScrollTok content)
const CLIPS: Array[Dictionary] = [
	{"caption": "POV: le pides a la IA que arregle un bug y crea tres", "author": "@vibecoder_404", "a": Color(1.0, 0.435, 0.682), "b": Color(0.961, 0.635, 0.039), "glyph": &"bug", "likes": "1,2 M", "comments": "8.431", "saves": "96 k", "shares": "41 k"},
	{"caption": "Tutorial: centrar un div (parte 47)", "author": "@css_sufrido", "a": Color(0.184, 0.502, 0.929), "b": Color(0.247, 0.816, 1.0), "glyph": &"div", "likes": "88 k", "comments": "2.107", "saves": "31 k", "shares": "5.290"},
	{"caption": "Mi gato revisa mis pull requests", "author": "@michi_dev", "a": Color(0.635, 0.349, 0.969), "b": Color(1.0, 0.435, 0.682), "glyph": &"cat", "likes": "3,4 M", "comments": "27 k", "saves": "210 k", "shares": "118 k"},
	{"caption": "Un día de vibecoder: 9 h de prompts, 0 líneas", "author": "@prompt_bro", "a": Color(0.298, 0.765, 0.353), "b": Color(0.247, 0.816, 1.0), "glyph": &"laptop", "likes": "420 k", "comments": "5.966", "saves": "44 k", "shares": "19 k"},
	{"caption": "Si tu app no tiene IA, ¿es una app?", "author": "@startup_guru", "a": Color(1.0, 0.776, 0.161), "b": Color(0.941, 0.227, 0.227), "glyph": &"rocket", "likes": "12 k", "comments": "3.012", "saves": "870", "shares": "1.404"},
	{"caption": "ASMR: teclado mecánico a las 3 a. m.", "author": "@insomnio_fm", "a": Color(0.24, 0.18, 0.62), "b": Color(0.635, 0.349, 0.969), "glyph": &"keys", "likes": "640 k", "comments": "4.388", "saves": "152 k", "shares": "23 k"},
]
## Order of the counters in the side column, top to bottom (under the avatar).
const SIDE_ACTIONS: Array[StringName] = [&"likes", &"comments", &"saves", &"shares"]

## Seconds each clip plays before the feed moves on by itself. # PROVISIONAL (R5)
@export var clip_seconds: float = 5.0
## Seconds of the slide between clips.
@export var slide_time: float = 0.25
## Turns off the slide, the progress animation and the clip animation.
@export var reduce_motion: bool = false
## Seed of the shuffled clip order; 0 = a new order every session. # PROVISIONAL (R5)
@export var shuffle_seed: int = 0

var _active: bool = false
var _start_pending: bool = false
var _index: int = 0
var _clip_time: float = 0.0
var _slide: float = 0.0   # 1 -> 0 while the new clip slides up
var _press_at := Vector2(-1, -1)
var _disc_angle: float = 0.0   # the music disc spins while the feed runs

var _order: Array[int] = []   # clips still to show in this round of the shuffle
var _rng := RandomNumberGenerator.new()
var _backdrop: ColorRect
var _clips: ClipView
var _card: Control
var _progress: ProgressBar
var _start: Button
var _notice: Label   # video mode: why the screen is empty while the feed is not running
var _media: Array[VideoStream] = []
var _media_bag: Array[VideoStream] = []
var _media_history: Array[VideoStream] = []
var _media_position := 0
var _video: VideoStreamPlayer
var _outgoing_frame: TextureRect
var _media_scroll: Tween
var _media_posts: Dictionary = {}
var _media_reactions: Dictionary = {}
var _comment_panel: PanelContainer
var _comment_list: RichTextLabel
var _comment_input: LineEdit
var _last_video_tap := -1
var _heart_bursts: Array[Vector3] = []

const MEDIA_SCROLL_TIME := 0.37
const MEDIA_ACTIONS: Array[StringName] = [&"likes", &"comments", &"saves"]
const DOUBLE_TAP_MS := 330
const HEART_SECONDS := 0.82


func set_clip_streams(streams: Array[VideoStream], posts: Dictionary = {}, reactions: Dictionary = {}) -> void:
	_media = streams.duplicate()
	_media_posts = posts
	_media_reactions = reactions


func _ready() -> void:
	clip_contents = true
	if shuffle_seed != 0:
		_rng.seed = shuffle_seed
	else:
		_rng.randomize()
	# Behind the clip: the previous clip's color while the new one slides up.
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_clips = ClipView.new()
	_clips.name = "Clip3D"
	_clips.reduce_motion = reduce_motion
	_clips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clips)
	_show_clip()
	_card = Control.new()
	_card.name = "Card"
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	if not _media.is_empty():
		_video = VideoStreamPlayer.new()
		_video.expand = true
		_video.volume_db = -12.0
		_video.buffering_msec = 180
		_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_video.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_video.finished.connect(_restart_media)
		add_child(_video)
		_video.hide()
		_outgoing_frame = TextureRect.new()
		_outgoing_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_outgoing_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_outgoing_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_outgoing_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(_outgoing_frame)
		_outgoing_frame.hide()
		move_child(_card, -1)
		_make_comments()
	_progress = ProgressBar.new()
	_progress.name = "ClipProgress"
	_progress.show_percentage = false
	_progress.max_value = 1.0
	# Thin bar on the bottom edge, as in the real feed.
	_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_progress.offset_left = 0
	_progress.offset_right = 0
	_progress.offset_top = -4
	_progress.offset_bottom = 0
	_progress.custom_minimum_size = Vector2(0, 4)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.25)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.WHITE
	_progress.add_theme_stylebox_override(&"background", bg)
	_progress.add_theme_stylebox_override(&"fill", fill)
	add_child(_progress)
	_start = _make_button("StartButton", "Empezar a scrollear", Palette.BRAND_YELLOW, Palette.OUTLINE)
	_start.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_start.custom_minimum_size = Vector2(320, 76)
	_start.offset_left = -160
	_start.offset_right = 160
	_start.offset_top = -38
	_start.offset_bottom = 38
	_start.pressed.connect(_on_start_pressed)
	add_child(_start)
	_notice = Label.new()
	_notice.name = "UnavailableNotice"
	_notice.text = "ScrollTok no carga ahora. Prueba de nuevo."
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.offset_left = -160
	_notice.offset_right = 160
	_notice.offset_top = -140
	_notice.offset_bottom = -52
	_notice.add_theme_color_override(&"font_color", Color.WHITE)
	_notice.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	add_child(_notice)
	_refresh()


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Shows the feed running (true) or stopped (false), as the domain says.
func set_active(active: bool) -> void:
	var changed := active != _active
	if active and not _active:
		_clip_time = 0.0
	_active = active
	_start_pending = false
	if is_node_ready():
		_refresh()
		if is_instance_valid(_video) and changed:
			if active:
				if _media_history.is_empty():
					_media_history.append(_draw_media())
				_play_media()
			else:
				_clear_video_taps()
				_end_media_scroll()
				_video.stop()
				_comment_panel.hide()


func is_feed_running() -> bool:
	return _active


func get_clip_index() -> int:
	return _index if _media_history.is_empty() else _media.find(_media_history[_media_position])


## Scene id of the current clip (`&"bug"`, `&"div"`, ...).
func get_clip_id() -> StringName:
	if is_instance_valid(_video):
		return StringName(_media_id())
	return CLIPS[_index]["glyph"]


func get_clip_count() -> int:
	return CLIPS.size() if _media.is_empty() else _media.size()


## Counters shown in the side column for the current clip (display text only).
func get_clip_counters() -> Dictionary:
	if is_instance_valid(_video):
		var reaction: Dictionary = _media_reactions.get(_media_id(), {})
		var comments: Array = reaction.get("comments", [])
		return {
			&"likes": str(int(reaction.get("likes", false))),
			&"comments": str(comments.size()),
			&"saves": str(int(reaction.get("saves", false))),
		}
	var counters: Dictionary = {}
	for key in SIDE_ACTIONS:
		counters[key] = CLIPS[_index][key]
	return counters


## Goes to the next clip (only while running). A call from outside is the player's
## swipe and is reported with clip_swiped; the feed's own timer advances silently.
func next_clip() -> void:
	_next_clip(true)


func _next_clip(by_player: bool) -> void:
	if not _active:
		return
	if is_instance_valid(_video):
		_shift_media(1, by_player)
		return
	_backdrop.color = CLIPS[_index]["b"]
	_index = _next_index()
	_clip_time = 0.0
	_slide = 0.0 if reduce_motion else 1.0
	_show_clip()
	_refresh()
	if by_player:
		clip_swiped.emit(true)


func previous_clip() -> void:
	if _active and is_instance_valid(_video):
		_shift_media(-1)


func _shift_media(direction: int, by_player: bool = true) -> void:
	if _comment_panel.visible or (_media_scroll != null and _media_scroll.is_running()) or _media_position + direction < 0:
		return
	_clear_video_taps()
	if not reduce_motion and DisplayServer.get_name() != "headless":
		var texture := _video.get_video_texture()
		var frame: Image = texture.get_image() if texture != null else null
		if frame != null and not frame.is_empty():
			_outgoing_frame.texture = ImageTexture.create_from_image(frame)
			_outgoing_frame.show()
	_media_position += direction
	if _media_position == _media_history.size():
		_media_history.append(_draw_media())
	_play_media()
	# Reported with or without motion: the m08 swipe task listens to it. Only the slide
	# below (and the hand animation the session plays) depends on reduce_motion.
	if by_player:
		clip_swiped.emit(direction > 0)
	if not reduce_motion:
		_slide_media(0.0, direction)
		_media_scroll = create_tween()
		_media_scroll.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_media_scroll.tween_method(_slide_media.bind(direction), 0.0, 1.0, MEDIA_SCROLL_TIME)
		_media_scroll.finished.connect(_end_media_scroll)


func _slide_media(progress: float, direction: int) -> void:
	var offset := float(direction) * size.y
	_video.offset_top = (1.0 - progress) * offset
	_video.offset_bottom = _video.offset_top
	_outgoing_frame.offset_top = -progress * offset
	_outgoing_frame.offset_bottom = _outgoing_frame.offset_top
	_card.offset_top = _video.offset_top
	_card.offset_bottom = _video.offset_top


func _end_media_scroll() -> void:
	if _media_scroll != null:
		_media_scroll.kill()
		_media_scroll = null
	_slide_media(1.0, 1)
	_outgoing_frame.hide()
	_outgoing_frame.texture = null


func _draw_media() -> VideoStream:
	if _media_bag.is_empty():
		_media_bag = _media.duplicate()
		_media_bag.shuffle()
	var gap := mini(10, _media.size() - 1)
	var recent := _media_history.slice(maxi(0, _media_history.size() - gap))
	for index in range(_media_bag.size() - 1, -1, -1):
		if not recent.has(_media_bag[index]):
			return _media_bag.pop_at(index)
	return _media_bag.pop_back()


func _play_media() -> void:
	_video.stop()
	_video.stream = _media_history[_media_position]
	_video.play()
	_card.queue_redraw()


func _restart_media() -> void:
	if _active:
		_play_media()


## Shuffle bag: every clip once per round, in a random order, and the first of a new
## round is never the clip just shown.
func _next_index() -> int:
	if _order.is_empty():
		for k in CLIPS.size():
			if k != _index:
				_order.append(k)
		_shuffle(_order)
		_order.append(_index)   # the current clip comes back last, never right away
		if _order.size() > 2:
			# Move the current clip to a random place that is not the first one.
			var spot: int = _rng.randi_range(1, _order.size() - 1)
			_order.insert(spot, _order.pop_back())
	return _order.pop_front()


func _shuffle(values: Array[int]) -> void:
	for k in range(values.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, k)
		var swap: int = values[k]
		values[k] = values[j]
		values[j] = swap


func _show_clip() -> void:
	var clip: Dictionary = CLIPS[_index]
	_clips.show_clip(clip["glyph"], clip["a"], clip["b"])


func _process(delta: float) -> void:
	if not _heart_bursts.is_empty():
		for index in range(_heart_bursts.size() - 1, -1, -1):
			_heart_bursts[index].z += delta
			if _heart_bursts[index].z >= HEART_SECONDS:
				_heart_bursts.remove_at(index)
		_card.queue_redraw()
	if not _active or is_instance_valid(_video):
		return
	if _slide > 0.0:
		_slide = maxf(_slide - delta / maxf(slide_time, 0.01), 0.0)
		_place_clip()
		_card.queue_redraw()
	if not reduce_motion:
		_disc_angle = fmod(_disc_angle + delta * TAU / 4.0, TAU)   # one turn every 4 s
		_card.queue_redraw()
	_clip_time += delta
	if not reduce_motion:
		_progress.value = clampf(_clip_time / maxf(clip_seconds, 0.1), 0.0, 1.0)
	if clip_seconds > 0.0 and _clip_time >= clip_seconds:
		_next_clip(false)


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed(&"quick_wheel_down"):
		next_clip()
		accept_event()
	elif event.is_action_pressed(&"quick_wheel_up") and is_instance_valid(_video):
		previous_clip()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
		elif _press_at.y >= 0.0:
			var dy: float = _press_at.y - event.position.y
			if dy > 60.0:
				_last_video_tap = -1
				next_clip()
			elif dy < -60.0:
				_last_video_tap = -1
				previous_clip()
			elif is_instance_valid(_video) and _press_at.distance_to(event.position) < 22.0 \
					and Rect2(Vector2.ZERO, size).has_point(event.position):
				_tap_video(event.position)
			_press_at = Vector2(-1, -1)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if _active and is_visible_in_tree() and event.is_action_pressed(&"ui_down"):
		next_clip()
		get_viewport().set_input_as_handled()
	elif _active and is_visible_in_tree() and is_instance_valid(_video) and event.is_action_pressed(&"ui_up"):
		previous_clip()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	if _active or _start_pending:
		return
	_start_pending = true
	_refresh()
	start_requested.emit()


func _place_clip() -> void:
	var offset: float = _slide * size.y
	_clips.offset_top = offset
	_clips.offset_bottom = offset


func _refresh() -> void:
	var live_media := _active and is_instance_valid(_video)
	_clips.set_playing(_active and not live_media)
	_clips.visible = not is_instance_valid(_video)
	if is_instance_valid(_video):
		_video.visible = live_media
		_backdrop.color = Color.BLACK
	_place_clip()
	# Video mode opens the feed by itself, so a stopped feed means the domain refused
	# (outage event, feed stopped): say so and offer a retry instead of a black screen.
	var video_mode := is_instance_valid(_video)
	_start.visible = not _active
	_start.disabled = _start_pending
	_start.text = "Cargando…" if _start_pending else ("Reintentar" if video_mode else "Empezar a scrollear")
	_notice.visible = video_mode and not _active and not _start_pending
	_progress.visible = _active and not live_media
	_progress.value = 0.0 if reduce_motion else clampf(_clip_time / maxf(clip_seconds, 0.1), 0.0, 1.0)
	focus_mode = Control.FOCUS_ALL if _active else Control.FOCUS_NONE
	if not _active and is_visible_in_tree():
		_focus_start.call_deferred()
	_card.queue_redraw()


func _focus_start() -> void:
	if is_instance_valid(_start) and _start.is_visible_in_tree():
		_start.grab_focus()


func _make_button(node_name: String, label: String, bg: Color, fg: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = bg.lightened(0.12) if state == &"hover" else (bg.darkened(0.15) if state == &"pressed" else bg)
		if state == &"disabled":
			box.bg_color.a *= 0.6
		box.set_corner_radius_all(UiTokens.RADIUS_L)
		box.set_border_width_all(UiTokens.BORDER)
		box.border_color = Palette.OUTLINE
		box.content_margin_left = UiTokens.SPACE_4
		box.content_margin_right = UiTokens.SPACE_4
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override(&"focus", FocusRing.ring(20))
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		button.add_theme_color_override(color_name, fg)
	button.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	return button


# --- Clip drawing -------------------------------------------------------------

func _draw_card() -> void:
	var r := Rect2(Vector2.ZERO, _card.size)
	if is_instance_valid(_video):
		if _active and _video.stream != null:
			_draw_media_card(r)
		return
	var offset: float = _slide * r.size.y
	if offset > 0.0:
		var previous: int = (_index - 1 + CLIPS.size()) % CLIPS.size()
		_draw_clip(CLIPS[previous], r, offset - r.size.y)
	_draw_clip(CLIPS[_index], r, offset)
	_draw_tabs(r)
	if not _active:
		_card.draw_rect(r, Color(0.05, 0.04, 0.08, 0.55))


func _media_id() -> String:
	return _video.stream.resource_path.get_file().get_basename() if _video.stream != null else ""


func _media_action_center(index: int) -> Vector2:
	return Vector2(size.x - 44.0, size.y - 228.0 + index * 71.0)


func _draw_media_card(r: Rect2) -> void:
	var dark := Color(0.04, 0.025, 0.06, 0.76)
	_card.draw_polygon(
		PackedVector2Array([Vector2(0, r.size.y - 182), r.size - Vector2(0, 182), r.size, Vector2(0, r.size.y)]),
		PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, dark, dark]))
	_text(Vector2(r.size.x * 0.5, 48), "Para ti", 24, HORIZONTAL_ALIGNMENT_CENTER, true)
	var post: Array = _media_posts.get(_media_id(), [])
	if post.size() == 2:
		_text(Vector2(23, r.size.y - 105), post[0], 26, HORIZONTAL_ALIGNMENT_LEFT, true)
		_text(Vector2(23, r.size.y - 66), post[1], 22, HORIZONTAL_ALIGNMENT_LEFT, false, r.size.x - 115)
	var reaction: Dictionary = _media_reactions.get(_media_id(), {})
	var heart_at := _media_action_center(0)
	var comment_at := _media_action_center(1)
	var bookmark_at := _media_action_center(2)
	_heart(heart_at, 20, PINK if reaction.get("likes", false) else Color.WHITE)
	_comment_icon(comment_at, 17)
	_bookmark_icon(bookmark_at, 17, Palette.BRAND_YELLOW if reaction.get("saves", false) else Color.WHITE)
	var labels := ["Me gusta", "Comentar", "Favorito"]
	for index in labels.size():
		_text(_media_action_center(index) + Vector2(0, 40), labels[index], 15, HORIZONTAL_ALIGNMENT_CENTER)
	for burst in _heart_bursts:
		var progress := burst.z / HEART_SECONDS
		var fill := Color(PINK, 1.0 - smoothstep(0.58, 1.0, progress))
		var point := Vector2(burst.x, burst.y)
		if reduce_motion:
			_heart(point, 44, fill)
		else:
			var pop := lerpf(0.65, 1.0, smoothstep(0.0, 0.23, progress))
			_heart(point - Vector2(0, 45 * progress), 48 * pop, fill)
			for side in [-1.0, 1.0]:
				_heart(point + Vector2(side * (27 + 44 * progress), -68 * progress),
					17 * pop, Color(fill.lightened(0.22), fill.a * 0.82))


func _tap_video(point: Vector2) -> void:
	if _media_scroll != null or _comment_panel.visible:
		return
	if _tap_media_action(point):
		_last_video_tap = -1
		return
	var now := Time.get_ticks_msec()
	if _last_video_tap >= 0 and now - _last_video_tap <= DOUBLE_TAP_MS:
		var reaction: Dictionary = _media_reactions.get_or_add(_media_id(), {})
		reaction[&"likes"] = true
		if _heart_bursts.size() >= 5:
			_heart_bursts.pop_front()
		_heart_bursts.append(Vector3(point.x, point.y, 0))
		_card.queue_redraw()
	_last_video_tap = now


func _clear_video_taps() -> void:
	_press_at = Vector2(-1, -1)
	_last_video_tap = -1
	_heart_bursts.clear()
	_card.queue_redraw()


func _tap_media_action(point: Vector2) -> bool:
	for index in MEDIA_ACTIONS.size():
		var center := _media_action_center(index)
		if not Rect2(center - Vector2(34, 26), Vector2(68, 65)).has_point(point):
			continue
		var key := MEDIA_ACTIONS[index]
		if key == &"comments":
			_comment_input.clear()
			_refresh_comments()
			_comment_panel.show()
		else:
			var reaction: Dictionary = _media_reactions.get_or_add(_media_id(), {})
			reaction[key] = not reaction.get(key, false)
			_card.queue_redraw()
		return true
	return false


func _make_comments() -> void:
	_comment_panel = PanelContainer.new()
	_comment_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_comment_panel.offset_top = -350
	var style := StyleBoxFlat.new()
	style.bg_color = Color("201a29")
	style.set_corner_radius_all(20)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 16)
	_comment_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_comment_panel)
	var column := VBoxContainer.new()
	_comment_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Comentarios"
	title.add_theme_font_size_override(&"font_size", 26)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Cerrar"
	close.pressed.connect(_comment_panel.hide)
	header.add_child(close)
	_comment_list = RichTextLabel.new()
	_comment_list.size_flags_vertical = SIZE_EXPAND_FILL
	_comment_list.add_theme_font_size_override(&"normal_font_size", 20)
	column.add_child(_comment_list)
	var row := HBoxContainer.new()
	column.add_child(row)
	_comment_input = LineEdit.new()
	_comment_input.placeholder_text = "Escribe un comentario"
	_comment_input.max_length = 160
	_comment_input.size_flags_horizontal = SIZE_EXPAND_FILL
	_comment_input.text_submitted.connect(_post_comment)
	row.add_child(_comment_input)
	var send := Button.new()
	send.text = "Enviar"
	send.pressed.connect(func() -> void: _post_comment(_comment_input.text))
	row.add_child(send)
	_comment_panel.hide()


func _refresh_comments() -> void:
	var reaction: Dictionary = _media_reactions.get(_media_id(), {})
	var comments: Array = reaction.get("comments", [])
	_comment_list.text = "Todavía no hay comentarios." if comments.is_empty() else "\n\n".join(comments)


func _post_comment(value: String) -> void:
	var comment := value.strip_edges()
	if comment.is_empty():
		return
	var reaction: Dictionary = _media_reactions.get_or_add(_media_id(), {})
	var comments: Array = reaction.get_or_add("comments", [])
	comments.push_front(comment)
	_comment_input.clear()
	_refresh_comments()


## "Siguiendo | Para ti" at the top, fixed while the clips slide under it.
func _draw_tabs(r: Rect2) -> void:
	var font_size := 20
	var regular: Font = get_theme_font(&"font", &"Label")
	var bold: Font = get_theme_font(&"font", &"BoldLabel")
	var w_follow: float = regular.get_string_size("Siguiendo", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var w_for_you: float = bold.get_string_size("Para ti", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gap := 18.0
	var x0: float = (r.size.x - (w_follow + gap + w_for_you)) * 0.5
	var baseline := 46.0
	_text(Vector2(x0, baseline), "Siguiendo", font_size, HORIZONTAL_ALIGNMENT_LEFT, false, -1.0, Color(0.84, 0.82, 0.88), 4)
	var x1: float = x0 + w_follow + gap
	_text(Vector2(x1, baseline), "Para ti", font_size, HORIZONTAL_ALIGNMENT_LEFT, true, -1.0, Color.WHITE, 4)
	var underline := Rect2(Vector2(x1 + w_for_you * 0.5 - 14.0, baseline + 8.0), Vector2(28, 4))
	_card.draw_rect(underline.grow(2.0), Palette.OUTLINE)
	_card.draw_rect(underline, Color.WHITE)


func _draw_clip(clip: Dictionary, r: Rect2, dy: float) -> void:
	# The picture itself is the 3D clip under this overlay (Clip3D).
	# Side column, anchored to the bottom like the real feed: avatar, like, comments,
	# save, share and the spinning sound disc. Icons are white with dark outlines.
	var x: float = r.size.x - 38.0
	var disc_y: float = dy + r.size.y - 50.0
	var step := 78.0
	_draw_disc(Vector2(x, disc_y), clip)
	for k in SIDE_ACTIONS.size():
		var key: StringName = SIDE_ACTIONS[SIDE_ACTIONS.size() - 1 - k]   # bottom-up
		var icon := Vector2(x, disc_y - step * (k + 1) - 8.0)
		match key:
			&"likes":
				_heart(icon + Vector2(0, -2), 20.0, Color.WHITE)
			&"comments":
				_comment_icon(icon, 17.0)
			&"saves":
				_bookmark_icon(icon, 16.0)
			&"shares":
				_share_icon(icon, 18.0)
		_text(icon + Vector2(0, 44), clip[key], 16, HORIZONTAL_ALIGNMENT_CENTER, true, -1.0, Color.WHITE, 4)
	_draw_avatar(Vector2(x, disc_y - step * (SIDE_ACTIONS.size() + 1) - 18.0), clip)
	# Author, caption and the sound line, bottom left.
	var bottom_y: float = dy + r.size.y
	var text_width: float = r.size.x - 104.0
	_text(Vector2(16, bottom_y - 112), clip["author"], 22, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(Vector2(16, bottom_y - 80), clip["caption"], 19, HORIZONTAL_ALIGNMENT_LEFT, false, text_width)
	_note_icon(Vector2(24, bottom_y - 28), 9.0)
	_text(Vector2(38, bottom_y - 22), "sonido original · %s" % clip["author"], 17, HORIZONTAL_ALIGNMENT_LEFT, false, -1.0, Color.WHITE, 4)


func _draw_avatar(c: Vector2, clip: Dictionary) -> void:
	var radius := 24.0
	_card.draw_circle(c, radius + 6.0, Palette.OUTLINE)
	_card.draw_circle(c, radius + 3.0, Color.WHITE)
	_card.draw_circle(c, radius, (clip["a"] as Color).darkened(0.15))
	var author: String = clip["author"]
	var initial: String = author.substr(1, 1).to_upper()
	_text(c + Vector2(0, 9), initial, 26, HORIZONTAL_ALIGNMENT_CENTER, true, -1.0, Color.WHITE, 4)
	# Red "+" badge (follow) on the lower edge.
	var b := c + Vector2(0, radius + 2.0)
	_card.draw_circle(b, 12.0, Palette.OUTLINE)
	_card.draw_circle(b, 9.5, PINK)
	_card.draw_rect(Rect2(b - Vector2(5, 1.5), Vector2(10, 3)), Color.WHITE)
	_card.draw_rect(Rect2(b - Vector2(1.5, 5), Vector2(3, 10)), Color.WHITE)


func _comment_icon(c: Vector2, s: float) -> void:
	var bubble := PackedVector2Array()
	for k in 28:
		var a: float = TAU * k / 28.0
		bubble.append(c + Vector2(cos(a) * s * 1.1, sin(a) * s * 0.95))
	var tail := PackedVector2Array([c + Vector2(-s * 0.7, s * 0.45), c + Vector2(-s * 0.1, s * 0.85), c + Vector2(-s * 0.95, s * 1.25)])
	var merged: Array[PackedVector2Array] = Geometry2D.merge_polygons(bubble, tail)
	_outlined_polygon(merged[0] if merged.size() > 0 else bubble, Color.WHITE)
	for k in 3:
		_card.draw_circle(c + Vector2((k - 1) * s * 0.5, 0), s * 0.15, Palette.OUTLINE)


func _bookmark_icon(c: Vector2, s: float, fill: Color = Color.WHITE) -> void:
	_outlined_polygon(PackedVector2Array([
		c + Vector2(-s * 0.7, -s), c + Vector2(s * 0.7, -s), c + Vector2(s * 0.7, s),
		c + Vector2(0, s * 0.45), c + Vector2(-s * 0.7, s)]), fill)


func _share_icon(c: Vector2, s: float) -> void:
	# Curved arrow pointing right (head on the right, tail curling down-left).
	_outlined_polygon(PackedVector2Array([
		c + Vector2(s, -s * 0.15), c + Vector2(s * 0.1, s * 0.5), c + Vector2(s * 0.1, s * 0.14),
		c + Vector2(-s * 0.35, s * 0.2), c + Vector2(-s * 0.9, s * 0.7), c + Vector2(-s * 0.75, s * 0.02),
		c + Vector2(-s * 0.35, -s * 0.36), c + Vector2(s * 0.1, -s * 0.42), c + Vector2(s * 0.1, -s * 0.8)]), Color.WHITE)


func _note_icon(c: Vector2, s: float) -> void:
	for pass_i in 2:
		var grow: float = 2.5 if pass_i == 0 else 0.0
		var color: Color = Palette.OUTLINE if pass_i == 0 else Color.WHITE
		_card.draw_circle(c + Vector2(-s * 0.35, s * 0.55), s * 0.42 + grow, color)
		_card.draw_rect(Rect2(c + Vector2(-grow, -s * 0.9 - grow), Vector2(s * 0.22 + grow * 2.0, s * 1.5 + grow * 2.0)), color)
		_card.draw_rect(Rect2(c + Vector2(-grow, -s * 0.9 - grow), Vector2(s * 0.75 + grow * 2.0, s * 0.3 + grow * 2.0)), color)


## The sound disc, spinning while the feed runs.
func _draw_disc(c: Vector2, clip: Dictionary) -> void:
	_card.draw_circle(c, 24.0, Palette.OUTLINE)
	_card.draw_circle(c, 21.0, Color(0.13, 0.13, 0.16))
	for radius in [17.0, 13.0]:
		_card.draw_arc(c, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 1.5, true)
	_card.draw_arc(c, 17.0, _disc_angle, _disc_angle + 1.1, 12, Color(1, 1, 1, 0.45), 3.0, true)
	_card.draw_circle(c, 8.0, clip["a"])
	_card.draw_circle(c, 2.5, Palette.OUTLINE)


func _outlined_polygon(points: PackedVector2Array, fill: Color, outline: float = 4.0) -> void:
	for grown in Geometry2D.offset_polygon(points, outline, Geometry2D.JOIN_ROUND):
		_card.draw_colored_polygon(grown, Color(Palette.OUTLINE, fill.a))
	_card.draw_colored_polygon(points, fill)


func _text(pos: Vector2, value: String, font_size: int, align: HorizontalAlignment, bold: bool = false, width: float = -1.0, color: Color = Color.WHITE, outline: int = 6) -> void:
	var font: Font = get_theme_font(&"font", &"BoldLabel" if bold else &"Label")
	var w: float = width
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = 120.0
		p.x -= 60.0
	var outline_color := Color(Palette.OUTLINE, color.a)
	if width > 0.0:
		_card.draw_multiline_string_outline(font, p, value, align, w, font_size, 2, outline, outline_color)
		_card.draw_multiline_string(font, p, value, align, w, font_size, 2, color)
	else:
		_card.draw_string_outline(font, p, value, align, w, font_size, outline, outline_color)
		_card.draw_string(font, p, value, align, w, font_size, color)


## One polygon (classic heart curve), so a white fill shows no seams.
func _heart(c: Vector2, s: float, fill: Color = PINK) -> void:
	var k: float = s / 17.0
	var points := PackedVector2Array()
	for i in 40:
		var t: float = TAU * i / 40.0
		var x: float = 16.0 * pow(sin(t), 3)
		var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(c + Vector2(x, y + 2.5) * k)
	_outlined_polygon(points, fill)
