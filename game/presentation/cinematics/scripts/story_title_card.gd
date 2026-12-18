extends Control
## A painted title card on black ("Unos meses antes…") between the character
## creator and the intro, so the jump from the player's room to BuroSoft reads as
## a flashback instead of a cut. A yellow brush stroke paints in from the left,
## the words fade in over it, and both fade back to black, where the intro fades
## in. Any key or click skips it. With reduce motion the card just shows and goes.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The card has been shown (or skipped) and the screen is black again.
signal finished()

const PAINT_SECONDS := 0.7
const TEXT_DELAY := 0.3
const TEXT_SECONDS := 0.5
const HOLD_SECONDS := 1.8
const FADE_SECONDS := 0.7
const STILL_SECONDS := 2.4
## Skipping is ignored this long after the card appears, so the key that started
## it does not also skip it.
const SKIP_GUARD := 0.15
## Height of the brush stroke, as a share of the screen height.
const STROKE_HEIGHT := 0.15

@export var text := "Unos meses antes…"
var reduce_motion := false

var _clip: Control
var _stroke: Polygon2D
var _label: Label
var _tween: Tween
var _shown_at := 0
var _done := false
var _painted := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.name = "Black"
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_clip = Control.new()
	_clip.name = "Paint"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_stroke = Polygon2D.new()
	_stroke.name = "Stroke"
	_stroke.color = Palette.BRAND_YELLOW
	_clip.add_child(_stroke)
	_label = Label.new()
	_label.name = "Words"
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_color_override(&"font_color", Palette.OUTLINE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	resized.connect(_layout)
	_layout()


## Paints the card in, holds it and fades it out; emits finished at the end.
func play() -> void:
	_done = false
	_shown_at = Time.get_ticks_msec()
	_label.text = text
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if reduce_motion:
		_set_paint(1.0)
		_label.modulate.a = 1.0
		_tween.tween_interval(STILL_SECONDS)
		_tween.tween_callback(_finish)
		return
	_set_paint(0.0)
	_label.modulate.a = 0.0
	_clip.modulate.a = 1.0
	_tween.tween_method(_set_paint, 0.0, 1.0, PAINT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_label, "modulate:a", 1.0, TEXT_SECONDS).set_delay(TEXT_DELAY)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(_clip, "modulate:a", 0.0, FADE_SECONDS).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_label, "modulate:a", 0.0, FADE_SECONDS).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_finish)


## Ends the card at once (black screen) and emits finished.
func skip() -> void:
	if _tween != null:
		_tween.kill()
	_clip.modulate.a = 0.0
	_label.modulate.a = 0.0
	_finish()


func is_finished() -> bool:
	return _done


func _gui_input(event: InputEvent) -> void:
	_try_skip(event)


func _unhandled_input(event: InputEvent) -> void:
	_try_skip(event)


func _try_skip(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	var press := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
		and event.is_pressed() and not event.is_echo()
	if not press or Time.get_ticks_msec() - _shown_at < SKIP_GUARD * 1000.0:
		return
	get_viewport().set_input_as_handled()
	skip()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


## How much of the stroke is painted, 0..1 from the left.
func _set_paint(amount: float) -> void:
	_painted = clampf(amount, 0.0, 1.0)
	_clip.size.x = _stroke_width() * _painted


func _stroke_width() -> float:
	return clampf(size.x * 0.62, 280.0, 1100.0)


## The stroke and the words keep their share of the screen when it is resized.
func _layout() -> void:
	var width := _stroke_width()
	var height := maxf(size.y * STROKE_HEIGHT, 56.0)
	var origin := Vector2((size.x - width) * 0.5, (size.y - height) * 0.5)
	_clip.position = origin
	_clip.size = Vector2(width * _painted, height)
	_stroke.polygon = _brush(width, height)
	_label.position = origin
	_label.size = Vector2(width, height)
	_label.add_theme_font_size_override(&"font_size", int(height * 0.46))


## A brush stroke [param width] x [param height]: ragged top and bottom edges and
## dry, tapered ends. Seeded, so it looks the same every time.
static func _brush(width: float, height: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4127
	var steps := 28
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		var x := t * width
		# The ends narrow like a brush lifting off the paper.
		var lift := minf(smoothstep(0.0, 0.08, t), smoothstep(1.0, 0.9, t))
		var half := height * 0.5 * lerpf(0.55, 1.0, lift)
		top.append(Vector2(x, height * 0.5 - half + rng.randf_range(-0.05, 0.07) * height))
		bottom.append(Vector2(x, height * 0.5 + half + rng.randf_range(-0.07, 0.05) * height))
	var points := top
	bottom.reverse()
	points.append_array(bottom)
	return points
