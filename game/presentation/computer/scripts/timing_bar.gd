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
## Elucubration only: distance between the diagonal stripes of the bar, and their width.
const HATCH_SPACING := 14.0
const HATCH_WIDTH := 3.0
## Label of the bar while elucubration makes the whole bar valid.
const ELUCUBRATION_TEXT := "Elucubración: toda la barra vale"

## Seconds the indicator takes to cross the bar once (GDD, approved).
@export_range(0.1, 10.0, 0.05, "or_greater") var crossing_seconds: float = 2.0
## The indicator bounces at each end; false starts every crossing at the left.
## # PROVISIONAL (R5: back-and-forth movement, proposed in the GDD)
@export var back_and_forth: bool = true
## Extra presses in the same crossing do nothing.
## # PROVISIONAL (R5: one attempt per crossing, proposed in the GDD)
@export_range(1, 10) var attempts_per_crossing: int = 1

## Crossings travelled since the session started. One absolute number, so the
## movement does not depend on how the time is split into deltas.
var _travel: float = 0.0
var _attempt_crossing: int = -1
var _attempts_used: int = 0
var _running: bool = false
var _zone_width: float = 0.0
var _zone_center: float = 0.5
## Width on screen: slides to _zone_width after a change (display only).
var _shown_width: float = 0.0
var _zone_tween: Tween
## While true the whole bar is painted as valid (elucubration).
var _elucubration: bool = false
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


## Starts over: indicator at the left end, no mark, attempt available.
func reset() -> void:
	_travel = 0.0
	_attempt_crossing = -1
	_attempts_used = 0
	_mark_state = &""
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
	queue_redraw()


## Uses an attempt of the current crossing. [code]false[/code] if none is left.
func try_attempt() -> bool:
	if is_attempt_spent():
		return false
	if get_crossing_index() != _attempt_crossing:
		_attempt_crossing = get_crossing_index()
		_attempts_used = 0
	_attempts_used += 1
	_mark_position = get_indicator_position()
	_mark_state = &"pending"
	queue_redraw()
	return true


## True when the current crossing has no attempts left.
func is_attempt_spent() -> bool:
	return get_crossing_index() == _attempt_crossing and _attempts_used >= attempts_per_crossing


## Paints the received result on the mark of the last attempt.
func show_result(hit: bool) -> void:
	if _mark_state == &"":
		return
	_mark_state = &"hit" if hit else &"miss"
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
	_elucubration = active
	if active:
		_stop_slide()
		_shown_width = _zone_width
	queue_redraw()


func is_elucubration() -> bool:
	return _elucubration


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
	var half: float = width * 0.5
	return Vector2(clampf(_zone_center - half, 0.0, 1.0), clampf(_zone_center + half, 0.0, 1.0))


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


func _draw() -> void:
	var track: Rect2 = get_track_rect()
	# The indicator at 0 and 1 is whole, so the plate sticks out half of it.
	var side: float = INDICATOR_WIDTH * 0.5 + BORDER
	var plate: Rect2 = track.grow_individual(side, BORDER, side, BORDER)
	draw_rect(plate, _style[&"border"])
	draw_rect(plate.grow(-BORDER), _style[&"track"])
	_draw_zone(track)
	_draw_mark(track)
	_draw_indicator(track)


## Diagonal stripes, as pairs of points (start, end), cut at the sides of the painted
## zone. Only under elucubration (violet with stripes, decision of the team); the normal
## zone is one flat green with no pattern (comment of 2/12), so it returns nothing then.
func get_zone_hatch() -> PackedVector2Array:
	var segments := PackedVector2Array()
	if not _elucubration:
		return segments
	var zone: Rect2 = get_zone_rect()
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		return segments
	var h: float = zone.size.y
	# Each stripe rises 45 degrees: from (x, bottom) to (x + h, top).
	var x: float = zone.position.x - h + fposmod(zone.position.x, HATCH_SPACING)
	while x < zone.end.x:
		var t0: float = clampf((zone.position.x - x) / h, 0.0, 1.0)
		var t1: float = clampf((zone.end.x - x) / h, 0.0, 1.0)
		if t1 > t0:
			segments.append(Vector2(x + t0 * h, zone.end.y - t0 * h))
			segments.append(Vector2(x + t1 * h, zone.end.y - t1 * h))
		x += HATCH_SPACING
	return segments


func _draw_zone(track: Rect2) -> void:
	var zone: Rect2 = get_zone_rect()
	if zone.size.x <= 0.0:
		return
	var colors: Dictionary[StringName, Color] = ToolStyles.TIMING_ELUCUBRATION if _elucubration else _style
	var zone_color: Color = colors[&"zone"]
	# One flat rectangle: no gradient, nothing that changes with time. Stripes only
	# under elucubration.
	draw_rect(zone, zone_color if _running else zone_color.darkened(0.45))
	var hatch: PackedVector2Array = get_zone_hatch()
	if not hatch.is_empty():
		var hatch_color: Color = ToolStyles.TIMING_ELUCUBRATION[&"hatch"]
		draw_multiline(hatch, hatch_color if _running else hatch_color.darkened(0.45), HATCH_WIDTH)
	for x in [zone.position.x, zone.end.x]:
		draw_line(Vector2(x, track.position.y - BORDER), Vector2(x, track.end.y + BORDER), _style[&"zone_edge"], 3.0)
	var font: Font = get_theme_font(&"font", &"Button")
	var text: String = get_zone_text()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x
	var x: float = clampf(zone.get_center().x - width * 0.5, 0.0, maxf(size.x - width, 0.0))
	draw_string(font, Vector2(x, LABEL_ROOM - UiTokens.SPACE_4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, colors[&"label"])


func _draw_indicator(track: Rect2) -> void:
	var x: float = track.position.x + get_indicator_position() * track.size.x
	var spent: bool = not _running or is_attempt_spent()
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
