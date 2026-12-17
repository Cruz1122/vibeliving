extends Control
## The creator's speaker: up to three sound waves that grow and shrink with the
## master volume, a pulse through them when it goes up, and a cross that pops in
## (with a quarter turn) where the waves were when it reaches 0 %.

const SIDE := 32.0
## The icon fills this share of its button, inside the button's circle.
const ICON_SHARE := 0.5
const INK := Color(1.0, 1.0, 1.0, 0.95)
const WAVES := 3
const LEVEL_SECONDS := 0.22
const CROSS_SECONDS := 0.32
const PULSE_SECONDS := 0.36

## Snaps every change (reduce motion).
var reduce_motion := false

var _level := 0.8
## What is drawn: the shown level, the cross (0..1) and the pulse (1 -> 0).
var _shown := 0.8
var _cross := 0.0
var _pulse := 0.0
var _tween: Tween
var _cross_tween: Tween
var _pulse_tween: Tween
## Where the cross is heading (a slider drag sends many levels in a row: each one
## must not cut the cross's own animation short).
var _cross_target := 0.0


func _init() -> void:
	name = "SpeakerIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * SIDE


func get_level() -> float:
	return _level


func is_muted() -> bool:
	return _level <= 0.0


## The cross's drawn amount, 0 (none) to 1 (fully in) (for tests).
func get_cross() -> float:
	return _cross


## Shows [param value] (0..1); animated unless [param animate] is false or motion is reduced.
func set_level(value: float, animate := true) -> void:
	value = clampf(value, 0.0, 1.0)
	var rising := value > _level
	_level = value
	var cross_to := 1.0 if is_muted() else 0.0
	if _tween != null:
		_tween.kill()
	if not animate or reduce_motion or not is_inside_tree():
		if _cross_tween != null:
			_cross_tween.kill()
		_shown = _level
		_cross = cross_to
		_cross_target = cross_to
		_pulse = 0.0
		queue_redraw()
		return
	_tween = create_tween()
	_tween.tween_method(_set_shown, _shown, _level, LEVEL_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if cross_to != _cross_target:
		# The cross pops in with a bounce, or shrinks away as the waves return.
		_cross_target = cross_to
		if _cross_tween != null:
			_cross_tween.kill()
		_cross_tween = create_tween()
		_cross_tween.tween_method(_set_cross, _cross, cross_to, CROSS_SECONDS) \
			.set_trans(Tween.TRANS_BACK if cross_to > 0.0 else Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT if cross_to > 0.0 else Tween.EASE_IN)
	if rising and not is_muted():
		if _pulse_tween != null:
			_pulse_tween.kill()
		_pulse = 1.0
		_pulse_tween = create_tween()
		_pulse_tween.tween_method(_set_pulse, 1.0, 0.0, PULSE_SECONDS)


func _set_shown(value: float) -> void:
	_shown = value
	queue_redraw()


func _set_cross(value: float) -> void:
	_cross = value
	queue_redraw()


func _set_pulse(value: float) -> void:
	_pulse = value
	queue_redraw()


func _draw() -> void:
	var unit := minf(size.x, size.y) * ICON_SHARE / SIDE
	var origin := (size - Vector2.ONE * SIDE * unit) * 0.5
	var at := func(x: float, y: float) -> Vector2: return origin + Vector2(x, y) * unit
	# The speaker: a box and its cone.
	draw_colored_polygon(PackedVector2Array([at.call(4.0, 12.5), at.call(9.0, 12.5), at.call(15.5, 6.5),
		at.call(15.5, 25.5), at.call(9.0, 19.5), at.call(4.0, 19.5)]), INK)
	var center: Vector2 = at.call(15.0, 16.0)
	# Waves: each one appears over its third of the level, swelling with the pulse.
	var waves := 1.0 - _cross
	for i in WAVES:
		var amount := clampf(_shown * WAVES - float(i), 0.0, 1.0) * waves
		if amount <= 0.01:
			continue
		var swell := 1.0 + 0.18 * _pulse * (1.0 - float(i) / WAVES)
		var radius := (4.5 + 4.2 * float(i)) * unit * lerpf(0.7, 1.0, amount) * swell
		draw_arc(center, radius, -0.85, 0.85, 12, Color(INK, INK.a * amount), 2.2 * unit, true)
	if _cross <= 0.01:
		return
	# The cross, beside the cone: it grows from its centre and turns a quarter in.
	var mid: Vector2 = at.call(24.0, 16.0)
	var arm := 4.6 * unit * _cross
	var turn := (1.0 - minf(_cross, 1.0)) * PI * 0.5
	for k in 2:
		var direction := Vector2.from_angle(PI * 0.25 + PI * 0.5 * k + turn)
		draw_line(mid - direction * arm, mid + direction * arm, Color(INK, INK.a * clampf(_cross, 0.0, 1.0)), 2.6 * unit, true)
