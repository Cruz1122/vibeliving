extends Control
## First-person adaptive reticle (SECTION F). The composition root mounts it on the HUD
## and drives two states from the interaction raycast:
## [br]- NEUTRAL: a small dot with a faint ring when no [WorldInteractable] is focused.
## [br]- FOCUSED: an expanded ring with an optional focus label.
## The reticle is hidden outside [code]View.WORLD[/code]; it only renders the state it
## receives and keeps the existing [code]interactable_focused[/code]/[code]unfocused[/code]
## signals and the center prompt untouched.
## Drawing uses fixed primitives and the label text only changes when the focus changes,
## so a steady frame allocates nothing in this script.

## State of the reticle. Tests read it through [method get_state].
enum State { NEUTRAL, FOCUSED }

## Radius of the dot at the center, and of the rings around it, in pixels.
const DOT_RADIUS: float = 2.5
const NEUTRAL_RING_RADIUS: float = 5.5
const FOCUSED_RING_RADIUS: float = 14.0
const RING_WIDTH: float = 2.5
const NEUTRAL_RING_WIDTH: float = 1.5
## Segments of the ring: fixed, so drawing never grows an array per frame.
const RING_SEGMENTS: int = 48
## How fast the ring grows or shrinks between states, in pixels per second.
const TRANSITION_SPEED: float = 90.0

const NEUTRAL_COLOR := Color(1.0, 1.0, 1.0, 0.72)
const FOCUSED_COLOR := Color(0.72, 0.93, 1.0, 0.98)
## Dark edge drawn under the dot and the rings so the pale reticle still reads on a bright
## wall or sky (A12-011). [constant OUTLINE_PX] extra pixels on each side.
const OUTLINE_COLOR := Color(0.04, 0.03, 0.08, 0.6)
const OUTLINE_PX: float = 1.5

@export var show_focus_label := true

@onready var _label: Label = $FocusLabel

var _state: State = State.NEUTRAL
var _ring_radius: float = NEUTRAL_RING_RADIUS
var _target_radius: float = NEUTRAL_RING_RADIUS
var _prompt_text: String = ""
var _redraws: int = 0


func _ready() -> void:
	_label.text = ""
	_label.hide()
	resized.connect(_request_redraw)
	_request_redraw()


func _process(delta: float) -> void:
	if not visible or is_equal_approx(_ring_radius, _target_radius):
		return
	_ring_radius = move_toward(_ring_radius, _target_radius, TRANSITION_SPEED * delta)
	_request_redraw()


## Shows the neutral state: a dot with a faint ring and no label.
func show_neutral() -> void:
	_apply_state(State.NEUTRAL, "")


## Expands the ring and stores [param prompt_text] for the optional label.
func show_focused(prompt_text: String) -> void:
	_apply_state(State.FOCUSED, prompt_text)


func get_state() -> State:
	return _state


func is_focused() -> bool:
	return _state == State.FOCUSED


## Focus text, or an empty string while neutral.
func get_prompt_text() -> String:
	return _prompt_text


func get_ring_radius() -> float:
	return _ring_radius


## Radius the ring is growing or shrinking towards.
func get_target_ring_radius() -> float:
	return _target_radius


## True when the label above the ring is visible.
func is_label_visible() -> bool:
	return _label.visible


## How many times the reticle asked for a redraw. A steady state stops redrawing, so
## tests use a delta of 0 across frames as the no-per-frame-work proxy.
func get_redraw_count() -> int:
	return _redraws


func _request_redraw() -> void:
	_redraws += 1
	queue_redraw()


func _apply_state(state: State, prompt_text: String) -> void:
	var state_changed := state != _state
	_state = state
	_target_radius = FOCUSED_RING_RADIUS if state == State.FOCUSED else NEUTRAL_RING_RADIUS
	# A hidden reticle does not animate: snap the ring so coming back never flashes the
	# previous state's radius before the new one is drawn.
	if not visible:
		_ring_radius = _target_radius
	if state == State.FOCUSED:
		if _prompt_text != prompt_text:
			_prompt_text = prompt_text
			_label.text = prompt_text
		_label.visible = show_focus_label
	else:
		_prompt_text = ""
		_label.text = ""
		_label.hide()
	if state_changed:
		_request_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	for stroke: Dictionary in get_strokes():
		if stroke["width"] <= 0.0:
			draw_circle(center, stroke["radius"], stroke["color"])
		else:
			draw_arc(center, stroke["radius"], 0.0, TAU, RING_SEGMENTS, stroke["color"], stroke["width"], true)


## What _draw paints, in order: {radius, width, color} (width 0 = a filled dot). The dark
## outline of the dot and of the ring come first, so each light stroke sits on its own.
func get_strokes() -> Array[Dictionary]:
	var focused := _state == State.FOCUSED
	var color: Color = FOCUSED_COLOR if focused else NEUTRAL_COLOR
	var ring_color := color
	var ring_width: float = RING_WIDTH
	if not focused:
		ring_color.a = color.a * 0.45
		ring_width = NEUTRAL_RING_WIDTH
	return [
		{"radius": DOT_RADIUS + OUTLINE_PX, "width": 0.0, "color": OUTLINE_COLOR},
		{"radius": _ring_radius, "width": ring_width + 2.0 * OUTLINE_PX, "color": OUTLINE_COLOR},
		{"radius": DOT_RADIUS, "width": 0.0, "color": color},
		{"radius": _ring_radius, "width": ring_width, "color": ring_color},
	]
