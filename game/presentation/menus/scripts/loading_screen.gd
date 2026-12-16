extends CanvasLayer
## Startup loading screen. It covers the screen while R1 builds the run after the
## title, so the world setup never shows a black frame. It owns its fade, the shown
## progress and the status text; R1 decides when it starts, the phase it is in and
## when it finishes. Public API: game/presentation/menus/README.md.
##
## «Obra en construcción»: a low-poly 3D house (loading_site.gd) gains one block per
## real stage done ([method set_stage]), above a glass bar with "Etapa i de n". The
## bar is honest: it never runs ahead of the progress reported to it.

enum State { IDLE, LOADING, FINISHING }

## Longest frame step the animation accepts: the world build stalls the main
## thread for one long frame, whose delta would otherwise end a fade in one step.
const MAX_STEP := 1.0 / 30.0
const REDUCED_FADE := 0.25
const FINISH_CLIMB_SECONDS := 0.25
const LoadingSite = preload("res://game/presentation/menus/scripts/loading_site.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Pause after each stage so its block is seen landing (none with reduced motion).
const STAGE_PAUSE := 0.3

@export var fade_in_seconds: float = 0.35  # PROVISIONAL (R5: menu animation)
@export var fade_out_seconds: float = 0.45  # PROVISIONAL (R5: menu animation)
## Seconds the full bar stays before the fade-out. # PROVISIONAL (R5)
@export var hold_seconds: float = 0.2
## Seconds the shown bar takes to travel 0 → 100. It never passes the progress
## reported so far, stops at 99 until finish_loading, and the screen leaves only once
## it actually reads 100.
## # PROVISIONAL (R5: menu animation)
@export var climb_seconds: float = 2.4

var _state := State.IDLE
var _progress := 0.0
var _shown := 0.0
var _fade_in := 0.35
var _hold := 0.0
var _reduce_motion := false
var _finish_requested := false
var _finish_status := "Listo"

@onready var _root: Control = $Root
@onready var _status: Label = %Status
@onready var _bar: ProgressBar = %Bar
@onready var _stage: Label = %Stage
@onready var _stack: Control = %Stack

var _site: SubViewportContainer


func _ready() -> void:
	_root.modulate.a = 0.0
	visible = false
	set_process(false)
	_site = LoadingSite.new()
	_site.name = "Site"
	_stack.add_child(_site)
	_stack.move_child(_site, 0)
	_site.set_process(false)
	_style_bar()


## Shows the screen at 0 % with [param status] and fades it in over
## [param fade_seconds] (negative: fade_in_seconds). A restart keeps the opacity.
func start_loading(status: String, fade_seconds: float = -1.0) -> void:
	_state = State.LOADING
	_progress = 0.0
	_shown = 0.0
	_finish_requested = false
	_finish_status = "Listo"
	_fade_in = fade_in_seconds if fade_seconds < 0.0 else fade_seconds
	if _reduce_motion:
		_fade_in = minf(_fade_in, REDUCED_FADE)
	_status.text = status
	_stage.text = ""
	_site.set_built(0)
	_site.set_process(true)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	set_process(true)
	_draw_progress()


## Records [param progress] (0-100) and the phase text. The shown bar keeps
## climbing on its own and never goes backwards. Ignored unless loading.
func set_progress(progress: float, status: String = "") -> void:
	if _state != State.LOADING:
		return
	_progress = maxf(_progress, clampf(progress, 0.0, 100.0))
	if not status.is_empty():
		_status.text = status
	_draw_progress()


## Real stage [param index] (0-based) of [param count] starts: the bar may rise up to
## the share already done, the house shows one block per finished stage, and the
## stage line reads "Etapa i de n" over [param status]. Ignored unless loading.
func set_stage(index: int, count: int, status: String) -> void:
	if _state != State.LOADING or count <= 0:
		return
	_stage.text = "Etapa %d de %d" % [clampi(index + 1, 1, count), count]
	set_progress(100.0 * clampi(index, 0, count) / count, status)


## Seconds the run waits after a stage so its block is seen landing.
func get_stage_pause() -> float:
	return 0.0 if _reduce_motion else STAGE_PAUSE


## Blocks of the house standing now (tests).
func get_built_blocks() -> int:
	return _site.get_built()


func get_stage_text() -> String:
	return _stage.text


## Lets the bar reach 100. The hold and the fade start only when the shown
## value gets there. No-op when not loading.
func finish_loading(status: String = "Listo") -> void:
	if _state != State.LOADING:
		return
	_finish_requested = true
	_finish_status = status
	_progress = 100.0
	_draw_progress()
	_complete_if_full()


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled
	if _site != null:
		_site.reduce_motion = enabled
	_draw_progress()


func is_loading() -> bool:
	return _state != State.IDLE


func get_progress() -> float:
	return _progress


func get_shown_progress() -> float:
	return _shown


func get_status_text() -> String:
	return _status.text


func _process(delta: float) -> void:
	var step := minf(delta, MAX_STEP)
	_advance_shown(step)
	if _state == State.LOADING:
		_root.modulate.a = 1.0 if _fade_in <= 0.0 else minf(1.0, _root.modulate.a + step / _fade_in)
		_complete_if_full()
	elif _state == State.FINISHING:
		if _hold > 0.0:
			_hold -= step
		else:
			var fade := minf(fade_out_seconds, REDUCED_FADE) if _reduce_motion else fade_out_seconds
			_root.modulate.a = maxf(0.0, _root.modulate.a - step / maxf(fade, 0.001))
			if _root.modulate.a <= 0.0:
				_state = State.IDLE
				visible = false
				set_process(false)
				_site.set_process(false)
	_draw_progress()


## Climbs toward 100. The last point waits for finish_loading, so a phase at
## 100 on paper cannot dismiss the screen before the load is actually done.
func _advance_shown(step: float) -> void:
	if _reduce_motion:
		_shown = 100.0 if _finish_requested else minf(_progress, 99.0)
		return
	var cap := 100.0 if _finish_requested else minf(_progress, 99.0)
	var rate := 100.0 / (FINISH_CLIMB_SECONDS if _finish_requested else maxf(climb_seconds, 0.05))
	_shown = minf(cap, _shown + rate * step)


func _complete_if_full() -> void:
	if _state != State.LOADING or not _finish_requested or _shown < 100.0:
		return
	if not _reduce_motion and not _site.is_settled():
		return  # the last blocks are still landing: the house finishes first
	_state = State.FINISHING
	_hold = hold_seconds
	_status.text = _finish_status
	_stage.text = ""
	# The game below takes the mouse once the bar has really filled.
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw_progress() -> void:
	if _reduce_motion:
		_advance_shown(0.0)
	if is_node_ready():
		_bar.value = _shown
		# One block per real stage done: the reported progress, not the shown climb.
		var count: int = _site.get_piece_count()
		_site.set_built(count if _finish_requested else floori(_progress / 100.0 * count + 0.001), _finish_requested)


## Glass bar in the creator's pill language: a translucent dark track with a light rim
## and a calm green fill.
func _style_bar() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(Palette.TRACK, 0.42)
	track.set_corner_radius_all(16)
	track.corner_detail = 8
	track.anti_aliasing = true
	track.set_border_width_all(UiTokens.BORDER)
	track.border_color = Color(Palette.TEXT_MUTED, 0.65)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Palette.BUTTON.lerp(Palette.TEXT_MUTED, 0.25)
	fill.set_corner_radius_all(16)
	fill.corner_detail = 8
	fill.anti_aliasing = true
	fill.set_expand_margin_all(-3.0)
	_bar.add_theme_stylebox_override(&"background", track)
	_bar.add_theme_stylebox_override(&"fill", fill)
	_bar.show_percentage = false
