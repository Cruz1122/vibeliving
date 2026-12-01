extends Control
## Timing bar of the vibecoding screen (GDD 1.1.0 p. 17-18, figure 4): an indicator
## that crosses the bar, the target zone and the mark of the last attempt.
## It only paints: the zone is received and the bar never compares it with the
## indicator.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

# Same colors at every tool level, over an opaque dock, so the bar always reads (#141).
const TRACK_COLOR := Palette.TRACK
const BORDER_COLOR := Palette.BAR_BORDER
const ZONE_COLOR := Palette.BUTTON
const INDICATOR_COLOR := Palette.TEXT
const INDICATOR_OUTLINE := Palette.OUTLINE
## Indicator once the attempt of the current crossing was used.
const INDICATOR_SPENT_COLOR := Color(0.557, 0.533, 0.62)
const MARK_COLORS: Dictionary[StringName, Color] = {
	&"pending": Palette.TEXT_MUTED,
	&"hit": Palette.BRAND_YELLOW,
	&"miss": Color(1.0, 0.478, 0.478),
}

const BORDER := 4.0
const INDICATOR_WIDTH := 10.0
## How much the indicator sticks out of the bar, above and below.
const INDICATOR_OVERHANG := 8.0
const LABEL_FONT_SIZE := 24
## Room above the bar for the name of the zone, and below for the mark.
const LABEL_ROOM := 44.0
const MARK_ROOM := 40.0
## Space at each side so the indicator is whole at positions 0 and 1.
const SIDE_ROOM := 14.0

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
var _mark_position: float = 0.0
var _mark_state: StringName = &""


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


func set_zone(width: float, center: float) -> void:
	_zone_width = width
	_zone_center = center
	queue_redraw()


## Start and end of the painted zone, 0.0-1.0. The part outside the bar is cut.
func get_zone() -> Vector2:
	var half: float = _zone_width * 0.5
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


## Text over the zone: the zone is named, not only colored.
func get_zone_text() -> String:
	return "Zona de acierto: %d %%" % roundi(_zone_width * 100.0) if _zone_width > 0.0 else ""


## Rectangle that stands for positions 0.0-1.0, in local pixels.
func get_track_rect() -> Rect2:
	return Rect2(SIDE_ROOM, LABEL_ROOM, maxf(size.x - SIDE_ROOM * 2.0, 1.0), maxf(size.y - LABEL_ROOM - MARK_ROOM, 1.0))


func get_zone_rect() -> Rect2:
	var track: Rect2 = get_track_rect()
	var zone: Vector2 = get_zone()
	return Rect2(track.position.x + zone.x * track.size.x, track.position.y, (zone.y - zone.x) * track.size.x, track.size.y)


func _draw() -> void:
	var track: Rect2 = get_track_rect()
	# The indicator at 0 and 1 is whole, so the plate sticks out half of it.
	var side: float = INDICATOR_WIDTH * 0.5 + BORDER
	var plate: Rect2 = track.grow_individual(side, BORDER, side, BORDER)
	draw_rect(plate, BORDER_COLOR)
	draw_rect(plate.grow(-BORDER), TRACK_COLOR)
	_draw_zone(track)
	_draw_mark(track)
	_draw_indicator(track)


func _draw_zone(track: Rect2) -> void:
	var zone: Rect2 = get_zone_rect()
	if zone.size.x <= 0.0:
		return
	draw_rect(zone, ZONE_COLOR if _running else ZONE_COLOR.darkened(0.45))
	for x in [zone.position.x, zone.end.x]:
		draw_line(Vector2(x, track.position.y - BORDER), Vector2(x, track.end.y + BORDER), Palette.TEXT, 3.0)
	var font: Font = get_theme_font(&"font", &"Button")
	var text: String = get_zone_text()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x
	var x: float = clampf(zone.get_center().x - width * 0.5, 0.0, maxf(size.x - width, 0.0))
	draw_string(font, Vector2(x, LABEL_ROOM - 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, Palette.TEXT)


func _draw_indicator(track: Rect2) -> void:
	var x: float = track.position.x + get_indicator_position() * track.size.x
	var spent: bool = not _running or is_attempt_spent()
	var body := Rect2(x - INDICATOR_WIDTH * 0.5, track.position.y, INDICATOR_WIDTH, track.size.y)
	body = body.grow_individual(0.0, INDICATOR_OVERHANG, 0.0, INDICATOR_OVERHANG)
	draw_rect(body.grow_individual(3.0, 2.0, 3.0, 2.0), INDICATOR_OUTLINE)
	draw_rect(body, INDICATOR_SPENT_COLOR if spent else INDICATOR_COLOR)


## The shape changes with the result, not only the color.
func _draw_mark(track: Rect2) -> void:
	if _mark_state == &"":
		return
	var color: Color = MARK_COLORS[_mark_state]
	var x: float = track.position.x + _mark_position * track.size.x
	var c := Vector2(x, track.end.y + BORDER + MARK_ROOM * 0.5)
	draw_line(Vector2(x, track.position.y), Vector2(x, track.end.y), INDICATOR_OUTLINE, 8.0)
	draw_line(Vector2(x, track.position.y), Vector2(x, track.end.y), color, 4.0)
	match _mark_state:
		&"hit":
			draw_polyline(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(-3, 9), c + Vector2(12, -10)]), color, 5.0, true)
		&"miss":
			draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), color, 5.0, true)
			draw_line(c + Vector2(-9, 9), c + Vector2(9, -9), color, 5.0, true)
		_:
			draw_circle(c, 6.0, color, true, -1.0, true)
