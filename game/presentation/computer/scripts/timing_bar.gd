extends Control
## Timing bar of the vibecoding screen (GDD 1.1.0 p. 17-18, figure 4): an indicator
## that crosses the bar, the target zone and the mark of the last attempt.
## It only paints: the zone is received and the bar never compares it with the
## indicator.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## Result marks: same at every tool level, they sit on the dark dock. Palette only:
## the action green for a hit, plain text for a miss (the shape tells them apart).
const MARK_COLORS: Dictionary[StringName, Color] = {
	&"pending": Palette.TEXT_MUTED,
	&"hit": Palette.ACCENT,
	&"miss": Palette.TEXT,
}

const BORDER := 4.0
const INDICATOR_WIDTH := 10.0
## How much the indicator sticks out of the bar, above and below.
const INDICATOR_OVERHANG := 8.0
const LABEL_FONT_SIZE := UiTokens.BODY
## Room above the bar for the name of the zone, and below for the mark.
const LABEL_ROOM := UiTokens.SPACE_6 + UiTokens.SPACE_3 + 0.0
const MARK_ROOM := UiTokens.SPACE_6 + UiTokens.SPACE_2 + 0.0
## Space at each side so the indicator is whole at positions 0 and 1.
const SIDE_ROOM := UiTokens.SPACE_4 + 0.0
## Label of the bar while elucubration makes the whole bar valid.
const ELUCUBRATION_TEXT := "Elucubración: toda la barra vale"
## Psychosis decoy: painted like the zone, unnamed, and flickering between these
## strengths. Two unrelated rates keep the flicker from settling into a rhythm.
## # PROVISIONAL (R5: decoy flicker)
const DECOY_ALPHA_HIGH := 0.85
const DECOY_ALPHA_LOW := 0.15
const DECOY_FLICKER_RATES := Vector2(7.3, 2.9)
## Strength of the decoy while the flicker is off (reduce motion): still visible,
## never as solid as the real zone.
const DECOY_STEADY_ALPHA := 0.5
const RuminationLiquid = preload("res://game/presentation/computer/scripts/rumination_liquid.gd")
## A hit under elucubration flashes the bar white and fades in this many seconds.
const HIT_FLASH_SECONDS := 0.35
## Seconds the zone takes to swell into the rumination bar (and to shrink back).
## # PROVISIONAL (R4: elucubration transform)
const TRANSFORM_SECONDS := 0.6

## Seconds the indicator takes to cross the bar once (GDD, approved). The session
## shortens it through set_crossing_seconds(): the value here is only the start.
@export_range(0.1, 10.0, 0.05, "or_greater") var crossing_seconds: float = 2.0
## The indicator bounces at each end; false starts every crossing at the left.
## # PROVISIONAL (R5: back-and-forth movement, proposed in the GDD)
@export var back_and_forth: bool = true
## The psychosis decoy flickers; off for reduce motion, when it stays steady.
@export var decoy_flicker: bool = true
## Under elucubration the rumination liquid moves and a hit flashes; off for reduce
## motion, when the liquid stands still and a hit only marks the bar.
@export var elucubration_motion: bool = true:
	set(value):
		elucubration_motion = value
		if _liquid != null:
			_liquid.motion = value

## Crossings travelled since the session started. One absolute number, so the
## movement does not depend on how the time is split into deltas.
var _travel: float = 0.0
var _running: bool = false
var _zone_width: float = 0.0
var _zone_center: float = 0.5
## Width on screen: slides to _zone_width after a change (display only).
var _shown_width: float = 0.0
var _zone_tween: Tween
## While true the whole bar is painted as valid (elucubration).
var _elucubration: bool = false
## Psychosis decoy, 0 width while there is none. Only painted: R2 already judges
## an attempt inside it as a miss.
var _decoy_width: float = 0.0
var _decoy_center: float = 0.5
## Seconds of decoy flicker, advanced with the indicator.
var _decoy_clock: float = 0.0
## Strength (0-1) of the white flash of the last elucubration hit.
var _hit_flash: float = 0.0
## Under elucubration the whole bar is the HUD rumination bar (its own track and rim).
var _liquid: ColorRect
## 0 = normal bar, 1 = the rumination bar; tweened between them.
var _blend: float = 0.0
var _blend_tween: Tween
var _mark_position: float = 0.0
var _mark_state: StringName = &""
## Colors of the bar, see TIMING in tool_styles.gd.
var _style: Dictionary[StringName, Color] = ToolStyles.TIMING


## Colors of the tool level. Changes nothing of the session.
func set_style(style: Dictionary[StringName, Color]) -> void:
	_style = style
	queue_redraw()


func get_style() -> Dictionary[StringName, Color]:
	return _style


## Starts over: indicator at the left end, no mark, no attempt used.
func reset() -> void:
	_travel = 0.0
	_mark_state = &""
	queue_redraw()


## Sweep speed received from the session. Every hit shortens it; the domain owns
## the ramp and its floor, so the bar only paints. Invalid values are ignored.
func set_crossing_seconds(seconds: float) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		push_warning("TimingBar.set_crossing_seconds: invalid value %s ignored." % seconds)
		return
	crossing_seconds = seconds
	queue_redraw()


## Dims the bar while no session runs.
func set_running(running: bool) -> void:
	_running = running
	queue_redraw()


## Moves the indicator. Any split of the same time ends in the same place.
func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or crossing_seconds <= 0.0:
		return
	_travel += delta / crossing_seconds
	_decoy_clock += delta
	_hit_flash = maxf(_hit_flash - delta / HIT_FLASH_SECONDS, 0.0)
	queue_redraw()


## Uses an attempt wherever the indicator is. Every press counts: the session has
## no one-attempt-per-crossing limit, so this always returns true.
func try_attempt() -> bool:
	_mark_position = get_indicator_position()
	_mark_state = &"pending"
	queue_redraw()
	return true


## Paints the received result on the mark of the last attempt.
func show_result(hit: bool) -> void:
	if _mark_state == &"":
		return
	_mark_state = &"hit" if hit else &"miss"
	if hit and _elucubration and elucubration_motion:
		_hit_flash = 1.0
		if _liquid != null:
			_liquid.slosh()
	queue_redraw()


## Forgets an attempt that will not get a result.
func drop_pending() -> void:
	if _mark_state == &"pending":
		_mark_state = &""
		queue_redraw()


## Received zone. A change of width slides for [param seconds] around the same
## center; 0 s, no zone before or no zone after change it at once.
func set_zone(width: float, center: float, seconds: float = 0.0) -> void:
	# Under elucubration the whole bar is painted: the new width shows when it ends.
	var animate: bool = seconds > 0.0 and _shown_width > 0.0 and width > 0.0 and not _elucubration \
			and not is_equal_approx(width, _shown_width) and is_inside_tree()
	_zone_width = width
	_zone_center = center
	_stop_slide()
	if animate:
		_zone_tween = create_tween()
		_zone_tween.tween_method(_set_shown_width, _shown_width, width, seconds) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_shown_width = width
	queue_redraw()


## Start and end of the received zone, 0.0-1.0. The part outside the bar is cut.
func get_zone() -> Vector2:
	return _interval(_zone_width)


## Received psychosis decoy. A width of 0 removes it.
func set_decoy(width: float, center: float) -> void:
	_decoy_width = clampf(width, 0.0, 1.0)
	_decoy_center = clampf(center, 0.0, 1.0)
	queue_redraw()


## Start and end of the decoy, 0.0-1.0; zero length while there is none.
func get_decoy() -> Vector2:
	if _decoy_width <= 0.0:
		return Vector2.ZERO
	return _interval_at(_decoy_width, _decoy_center)


## Strength the decoy is painted with now, 0.0-1.0.
func get_decoy_alpha() -> float:
	if not decoy_flicker:
		return DECOY_STEADY_ALPHA
	var wave: float = sin(_decoy_clock * DECOY_FLICKER_RATES.x) + sin(_decoy_clock * DECOY_FLICKER_RATES.y)
	return DECOY_ALPHA_HIGH if wave >= 0.0 else DECOY_ALPHA_LOW


## Start and end of what is painted now: the received zone, the width in the middle
## of a slide, or the whole bar while elucubration is active.
func get_painted_zone() -> Vector2:
	return Vector2(0.0, 1.0) if _elucubration else _interval(_shown_width)


## True while a change of width is sliding.
func is_zone_animating() -> bool:
	return _zone_tween != null and _zone_tween.is_running()


## Elucubration: the whole bar is painted as valid with its own color and label.
## Only a look: the result of the attempt is still decided by R2.
func set_elucubration(active: bool) -> void:
	if active == _elucubration:
		return
	_elucubration = active
	if active:
		_stop_slide()
		_shown_width = _zone_width
	if _blend_tween != null:
		_blend_tween.kill()
		_blend_tween = null
	var target: float = 1.0 if active else 0.0
	if not elucubration_motion or not is_inside_tree():
		_set_blend(target)
		return
	# The zone swells into the rumination bar and lands with a flash; leaving, the
	# liquid shrinks back into the zone. The surface jolts at both ends of the swell.
	_blend_tween = create_tween()
	_blend_tween.tween_method(_set_blend, _blend, target, TRANSFORM_SECONDS * absf(target - _blend)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if active:
		_blend_tween.tween_callback(func() -> void:
			_hit_flash = 1.0
			_liquid.slosh())


## How far the bar has turned into the rumination bar: 0 normal, 1 transformed.
func get_elucubration_blend() -> float:
	return _blend


func _set_blend(value: float) -> void:
	var starting: bool = _blend <= 0.0 and value > 0.0
	_blend = value
	_sync_liquid()
	if starting and _liquid != null:
		_liquid.slosh()
	queue_redraw()


func is_elucubration() -> bool:
	return _elucubration


## Strength (0-1) of the white flash of the last elucubration hit.
func get_hit_flash() -> float:
	return _hit_flash


## The rumination liquid laid over the bar under elucubration (null before the first).
func get_liquid() -> ColorRect:
	return _liquid


func _sync_liquid() -> void:
	if _liquid == null:
		if _blend <= 0.0:
			return
		_liquid = RuminationLiquid.new()
		_liquid.name = "RuminationLiquid"
		# Drawn under this node's own _draw, so the indicator and the mark stay on top.
		_liquid.show_behind_parent = true
		add_child(_liquid, false, Node.INTERNAL_MODE_FRONT)
	_liquid.visible = _blend > 0.0
	_liquid.motion = elucubration_motion
	_liquid.modulate.a = smoothstep(0.0, 0.35, _blend)
	# The liquid grows out of the normal zone until it is the whole plate.
	var plate: Rect2 = _plate_rect()
	var zone: Rect2 = _normal_zone_rect()
	var from := Rect2(zone.position.x, plate.position.y, zone.size.x, plate.size.y)
	_liquid.position = from.position.lerp(plate.position, _blend)
	_liquid.size = from.size.lerp(plate.size, _blend)


func _plate_rect() -> Rect2:
	var side: float = INDICATOR_WIDTH * 0.5 + BORDER
	return get_track_rect().grow_individual(side, BORDER, side, BORDER)


## The zone the bar shows outside elucubration, in local pixels.
func _normal_zone_rect() -> Rect2:
	var track: Rect2 = get_track_rect()
	var zone: Vector2 = _interval(_shown_width)
	return Rect2(track.position.x + zone.x * track.size.x, track.position.y, (zone.y - zone.x) * track.size.x, track.size.y)


## Fill of the zone now: the tool color, or the elucubration color.
func get_zone_color() -> Color:
	return ToolStyles.TIMING_ELUCUBRATION[&"zone"] if _elucubration else _style[&"zone"]


## Dark edge of the indicator and of the mark: darker under elucubration, so the
## indicator reads over the violet bar.
func get_outline_color() -> Color:
	return ToolStyles.TIMING_ELUCUBRATION[&"indicator_outline"] if _elucubration else _style[&"indicator_outline"]


func _stop_slide() -> void:
	if _zone_tween != null:
		_zone_tween.kill()
		_zone_tween = null


func _set_shown_width(width: float) -> void:
	_shown_width = width
	queue_redraw()


func _interval(width: float) -> Vector2:
	return _interval_at(width, _zone_center)


func _interval_at(width: float, center: float) -> Vector2:
	var half: float = width * 0.5
	return Vector2(clampf(center - half, 0.0, 1.0), clampf(center + half, 0.0, 1.0))


## 0.0 left end, 1.0 right end.
func get_indicator_position() -> float:
	return pingpong(_travel, 1.0) if back_and_forth else fposmod(_travel, 1.0)


## Crossings completed since the session started.
func get_crossing_index() -> int:
	return floori(_travel)


func get_mark_position() -> float:
	return _mark_position


## &"" (none), &"pending", &"hit" or &"miss".
func get_mark_state() -> StringName:
	return _mark_state


## Text over the zone: the zone is named, not only colored. It reads the received
## width at once, while the painted one is still sliding.
func get_zone_text() -> String:
	if _elucubration:
		return ELUCUBRATION_TEXT
	return "Zona de acierto: %d %%" % roundi(_zone_width * 100.0) if _zone_width > 0.0 else ""


## Rectangle that stands for positions 0.0-1.0, in local pixels.
func get_track_rect() -> Rect2:
	return Rect2(SIDE_ROOM, LABEL_ROOM, maxf(size.x - SIDE_ROOM * 2.0, 1.0), maxf(size.y - LABEL_ROOM - MARK_ROOM, 1.0))


func get_zone_rect() -> Rect2:
	var track: Rect2 = get_track_rect()
	var zone: Vector2 = get_painted_zone()
	return Rect2(track.position.x + zone.x * track.size.x, track.position.y, (zone.y - zone.x) * track.size.x, track.size.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _liquid != null:
		_sync_liquid()


func _draw() -> void:
	var track: Rect2 = get_track_rect()
	# The indicator at 0 and 1 is whole, so the plate sticks out half of it.
	var plate: Rect2 = _plate_rect()
	# The normal plate dissolves while the rumination bar behind it takes over.
	var fade := Color(1, 1, 1, 1.0 - _blend)
	if _blend < 1.0:
		draw_rect(plate, _style[&"border"] * fade)
		draw_rect(plate.grow(-BORDER), _style[&"track"] * fade)
	_draw_decoy(track)
	_draw_zone(track)
	_draw_mark(track)
	_draw_indicator(track)


func _draw_zone(track: Rect2) -> void:
	var zone: Rect2 = get_zone_rect()
	if zone.size.x <= 0.0:
		return
	var colors: Dictionary[StringName, Color] = ToolStyles.TIMING_ELUCUBRATION if _elucubration else _style
	# One flat rectangle with its two edges, nothing that changes with time. It fades
	# while the rumination liquid behind this node swells out of it, and the liquid
	# needs no edges: the whole bar is the zone.
	if _blend < 1.0:
		var normal: Rect2 = _normal_zone_rect()
		var fade := Color(1, 1, 1, 1.0 - _blend)
		var zone_color: Color = _style[&"zone"] if _running else _style[&"zone"].darkened(0.45)
		draw_rect(normal, zone_color * fade)
		for x in [normal.position.x, normal.end.x]:
			draw_line(Vector2(x, track.position.y - BORDER), Vector2(x, track.end.y + BORDER), _style[&"zone_edge"] * fade, 3.0)
	if _blend > 0.0:
		_draw_hit_flash(_plate_rect().grow(-BORDER))
	var font: Font = get_theme_font(&"font", &"Button")
	var text: String = get_zone_text()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x
	var x: float = clampf(zone.get_center().x - width * 0.5, 0.0, maxf(size.x - width, 0.0))
	draw_string(font, Vector2(x, LABEL_ROOM - UiTokens.SPACE_4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, colors[&"label"])


## Same flat fill and edges as the zone, at the flicker strength, with no name.
## Hidden under elucubration, which paints the whole bar.
## The white flash of an elucubration hit, over the rumination liquid.
func _draw_hit_flash(zone: Rect2) -> void:
	if _hit_flash > 0.0:
		draw_rect(zone, Color(1, 1, 1, 0.45 * _hit_flash))
		draw_rect(zone.grow(3.0 * _hit_flash), Color(1, 1, 1, 0.8 * _hit_flash), false, 3.0)


func _draw_decoy(track: Rect2) -> void:
	var decoy: Vector2 = get_decoy()
	if decoy.y <= decoy.x or _elucubration:
		return
	var rect := Rect2(track.position.x + decoy.x * track.size.x, track.position.y, (decoy.y - decoy.x) * track.size.x, track.size.y)
	var alpha: float = get_decoy_alpha()
	var fill: Color = _style[&"zone"] if _running else _style[&"zone"].darkened(0.45)
	draw_rect(rect, Color(fill, fill.a * alpha))
	var edge: Color = _style[&"zone_edge"]
	for x in [rect.position.x, rect.end.x]:
		draw_line(Vector2(x, track.position.y - BORDER), Vector2(x, track.end.y + BORDER), Color(edge, edge.a * alpha), 3.0)


func _draw_indicator(track: Rect2) -> void:
	var x: float = track.position.x + get_indicator_position() * track.size.x
	var spent: bool = not _running
	var body := Rect2(x - INDICATOR_WIDTH * 0.5, track.position.y, INDICATOR_WIDTH, track.size.y)
	body = body.grow_individual(0.0, INDICATOR_OVERHANG, 0.0, INDICATOR_OVERHANG)
	draw_rect(body.grow_individual(3.0, 2.0, 3.0, 2.0), get_outline_color())
	draw_rect(body, _style[&"indicator_spent"] if spent else _style[&"indicator"])


## The shape changes with the result, not only the color.
func _draw_mark(track: Rect2) -> void:
	if _mark_state == &"":
		return
	var color: Color = MARK_COLORS[_mark_state]
	var x: float = track.position.x + _mark_position * track.size.x
	var c := Vector2(x, track.end.y + BORDER + MARK_ROOM * 0.5)
	draw_line(Vector2(x, track.position.y), Vector2(x, track.end.y), get_outline_color(), 8.0)
	draw_line(Vector2(x, track.position.y), Vector2(x, track.end.y), color, 4.0)
	match _mark_state:
		&"hit":
			draw_polyline(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(-3, 9), c + Vector2(12, -10)]), color, 5.0, true)
		&"miss":
			draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), color, 5.0, true)
			draw_line(c + Vector2(-9, 9), c + Vector2(9, -9), color, 5.0, true)
		_:
			draw_circle(c, 6.0, color, true, -1.0, true)
