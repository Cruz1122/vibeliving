extends Control
## Prueba aislada de la franja pixel (`sawing_strip.tscn`).
##
## Abre en la POSE FIJA de comparación con el mock: progreso 43 %, «Maderas: 0/5»,
## sierra centrada, aserrín pintado y sin animación. Es la única pose válida para
## `r4-kit/sawing_reference/compare_strip.py`.
##
## M alterna al modo interactivo: ← → (o clic izquierdo/derecho) dan golpes de
## sierra, sale aserrín, avanza la barra y al llenarse suma una madera: el tronco se
## parte y entra otro. X muestra la reacción de fallo (sierra atascada en rojo y
## grieta). Esa cuenta de golpes es solo de esta demo; la regla real la decide R5 (R5-09).

const POSE_PROGRESS := 0.43
const POSE_GOAL := 5

## Abre directamente en modo interactivo en vez de la pose fija.
@export var start_interactive: bool = false
## Golpes para cortar una madera en la demo. # PROVISIONAL (R5-09: controles del aserrado)
@export_range(1, 30, 1) var strokes_per_wood: int = 8
## Ventaja inicial que se pasa a la franja (la calcula R2). # PROVISIONAL (R5-09)
@export var initial_advantage: float = 0.0
## Ritmo del oponente que se pasa a la franja, en maderas/s. # PROVISIONAL (R5-09)
@export var opponent_rhythm: float = 0.0

var _interactive: bool = false

@onready var _strip: Control = $SawingStrip
@onready var _info: Label = $Info


func _ready() -> void:
	_strip.stroke_input.connect(_on_stroke_input)
	_strip.match_finished.connect(_on_match_finished)
	_strip.match_cancelled.connect(_on_match_cancelled)
	_set_interactive(start_interactive)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_M:
		_set_interactive(not _interactive)
		accept_event()
		return
	if _interactive and key and key.pressed and not key.echo and key.keycode == KEY_X:
		_strip.play_jam()   # demo of a miss; in the game the logic decides it
		accept_event()
		return
	var click := event as InputEventMouseButton
	if _interactive and click and click.pressed:
		if click.button_index == MOUSE_BUTTON_LEFT:
			_on_stroke_input(-1)
		elif click.button_index == MOUSE_BUTTON_RIGHT:
			_on_stroke_input(1)


func _set_interactive(on: bool) -> void:
	_interactive = on
	_strip.configure(POSE_PROGRESS if not on else 0.0, 0, POSE_GOAL, initial_advantage, opponent_rhythm)
	_strip.reset_log()
	_strip.show_still_pose()
	if on:
		_info.text = "Modo interactivo: ← → o clic izquierdo/derecho para aserrar · X: fallo de muestra · Esc cancela · M vuelve a la pose fija"
	else:
		_info.text = "Pose fija de comparación (43 %, 0/5) · M: modo interactivo"


func _on_stroke_input(direction: int) -> void:
	if not _interactive:
		return
	_strip.play_stroke(direction)
	var progress: float = _strip.get_progress() + 1.0 / strokes_per_wood
	var woods: int = _strip.get_woods()
	if progress >= 0.999:
		progress = 0.0
		woods += 1
		_strip.play_log_break()
	_strip.set_woods(woods)
	_strip.set_progress(progress)
	if woods >= _strip.get_goal():
		# Demo: el playground decide aquí por su cuenta; en el juego lo decide la lógica (R2/R5).
		_strip.report_result(&"player", woods, 0)


func _on_match_finished(winner: StringName, player_woods: int, opponent_woods: int) -> void:
	_info.text = "match_finished(%s, %d, %d) · M reinicia" % [winner, player_woods, opponent_woods]
	_interactive = false


func _on_match_cancelled(reason: StringName) -> void:
	_info.text = "match_cancelled(%s) · M reinicia" % reason
	_interactive = false
