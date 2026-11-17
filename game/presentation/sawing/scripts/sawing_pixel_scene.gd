extends Node2D
## Low-resolution pixel-art view of the sawing race (GCD Figure 5), drawn with
## whole-pixel rects inside a SubViewport (BASE_SIZE) and scaled up with Nearest
## filtering by the minigame. Display only: the minigame pushes the state each frame.

const BASE_SIZE := Vector2i(320, 72)
const INK := Color(0.122, 0.098, 0.165)        # 1F192A, the shared dark outline
const WOOD := Color(0.73, 0.47, 0.24)
const WOOD_DARK := Color(0.52, 0.31, 0.15)
const WOOD_RING := Color(0.92, 0.72, 0.45)
const STEEL := Color(0.82, 0.84, 0.9)
const SKIN := Color(0.96, 0.76, 0.6)
const YELLOW := Color(1.0, 0.776, 0.161)       # FFC629
const GREEN := Color(0.298, 0.765, 0.353)      # 4CC35A
const SLEEP_BLUE := Color(0.184, 0.502, 0.929)

## &"team_meeting" or &"client_meeting".
var context: StringName = &"client_meeting"
## Partial progress (0..1) of the wood each side is cutting now.
var player_cut: float = 0.0
var opponent_cut: float = 0.0
## Whole woods already cut (pile next to each sawhorse).
var player_pile: int = 0
var opponent_pile: int = 0
## Saw position in the stroke, -1..1.
var player_saw: float = 0.0
var opponent_saw: float = 0.0
## Turns off sawdust.
var reduce_motion: bool = false

var _dust: Array[Dictionary] = []   # {pos: Vector2, vel: Vector2, life: float}
var _rng := RandomNumberGenerator.new()
var _blink: float = 0.0


func _process(delta: float) -> void:
	_blink += delta
	for p in _dust:
		p["vel"] += Vector2(0, 60) * delta
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
	_dust = _dust.filter(func(p: Dictionary) -> bool: return p["life"] > 0.0 and p["pos"].y < 64.0)
	queue_redraw()


## A puff of sawdust at a side's cut (&"player" or &"opponent").
func puff(side: StringName) -> void:
	if reduce_motion:
		return
	var x: float = 92.0 if side == &"player" else 228.0
	for i in 3:
		_dust.append({"pos": Vector2(x, 46), "vel": Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-30, -8)), "life": 0.6})


func _draw() -> void:
	if context == &"team_meeting":
		_draw_team_room()
	else:
		_draw_client_room()
	# Floor.
	_rect(0, 60, 320, 12, Color(0.36, 0.25, 0.2))
	_rect(0, 60, 320, 1, INK)
	for x in range(6, 320, 24):
		_rect(x, 64, 10, 1, Color(0.3, 0.2, 0.16))
	_draw_station(92, player_cut, player_pile, player_saw, true)
	_draw_station(228, opponent_cut, opponent_pile, opponent_saw, false)
	for p in _dust:
		_rect(int(p["pos"].x), int(p["pos"].y), 1, 1, WOOD_RING)


func _draw_team_room() -> void:
	_rect(0, 0, 320, 60, Color(0.18, 0.137, 0.251))
	# Projected app (center).
	_rect(126, 6, 68, 30, INK)
	_rect(127, 7, 66, 28, Color(0.95, 0.95, 1.0))
	_rect(127, 7, 66, 4, Color(0.635, 0.349, 0.969))
	_rect(131, 14, 26, 3, GREEN)
	_rect(131, 19, 40, 2, Color(0.6, 0.6, 0.7))
	_rect(131, 23, 34, 2, Color(0.6, 0.6, 0.7))
	_rect(173, 14, 16, 16, YELLOW)
	_rect(159, 36, 2, 6, INK)
	# Sleeping employees at the back (heads on the desk) with blinking Z.
	for x in [24, 274]:
		_rect(x - 10, 40, 30, 3, INK)
		_rect(x - 9, 41, 28, 2, Color(0.5, 0.36, 0.26))
		_rect(x - 2, 33, 9, 7, INK)
		_rect(x - 1, 34, 7, 6, SKIN)
		_rect(x - 1, 34, 7, 2, Color(0.3, 0.2, 0.15))
		if int(_blink * 1.5 + x) % 2 == 0:
			_z(x + 9, 26)


func _draw_client_room() -> void:
	_rect(0, 0, 320, 60, Color(0.26, 0.24, 0.36))
	# Window with the city.
	_rect(124, 5, 72, 34, INK)
	_rect(125, 6, 70, 32, Color(0.53, 0.78, 0.98))
	for b in [[128, 20, 10], [140, 14, 8], [150, 24, 12], [164, 10, 9], [175, 18, 14]]:
		_rect(b[0], 6 + b[1], b[2], 32 - b[1], Color(0.36, 0.42, 0.6))
		for wy in range(8 + b[1], 36, 4):
			_rect(b[0] + 2, wy, 2, 1, YELLOW)
	_rect(159, 6, 2, 32, INK)
	# Company logo on the wall.
	_rect(26, 12, 22, 12, INK)
	_rect(27, 13, 20, 10, YELLOW)
	_rect(31, 16, 12, 4, INK)
	# Plant.
	_rect(282, 46, 10, 10, INK)
	_rect(283, 47, 8, 9, Color(0.75, 0.4, 0.26))
	_rect(280, 36, 4, 10, GREEN)
	_rect(286, 32, 4, 14, GREEN)
	_rect(290, 38, 4, 8, GREEN)


## A sawhorse with a log, its sawyer and the pile of cut woods.
func _draw_station(cx: int, cut: float, pile: int, saw: float, is_player: bool) -> void:
	# Sawhorse legs.
	for dx in [-14, 10]:
		_rect(cx + dx, 50, 3, 10, INK)
		_rect(cx + dx + 1, 50, 1, 10, WOOD_DARK)
	# Log (outlined), cut notch deepens with progress.
	_rect(cx - 20, 41, 40, 10, INK)
	_rect(cx - 19, 42, 38, 8, WOOD)
	_rect(cx - 19, 42, 38, 2, WOOD_RING)
	_rect(cx + 17, 42, 2, 8, WOOD_RING)
	var depth: int = clampi(int(round(cut * 8.0)), 0, 8)
	if depth > 0:
		_rect(cx - 1, 42, 2, depth, INK)
	# Saw: blade across the cut, moving with the stroke.
	var sx: int = cx - 2 + int(round(saw * 5.0))
	var sy: int = 38 + (depth >> 1)
	_rect(sx - 8, sy, 18, 4, INK)
	_rect(sx - 7, sy + 1, 16, 2, STEEL)
	for t in range(sx - 7, sx + 9, 2):
		_rect(t, sy + 3, 1, 1, INK)
	var hx: int = sx + 10 if is_player else sx - 14
	_rect(hx, sy - 1, 5, 6, INK)
	_rect(hx + 1, sy, 3, 4, WOOD_DARK)
	# Sawyer next to the handle.
	var px: int = cx + 24 if is_player else cx - 36
	_draw_person(px, is_player)
	# Pile of cut woods.
	var pile_x: int = cx - 40 if is_player else cx + 30
	for i in mini(pile, 8):
		var row: int = i >> 2
		var col: int = i % 4
		_rect(pile_x + col * 5 - row * 2, 55 - row * 4, 5, 5, INK)
		_rect(pile_x + col * 5 - row * 2 + 1, 56 - row * 4, 3, 3, WOOD_RING)


func _draw_person(x: int, is_player: bool) -> void:
	var shirt: Color = GREEN if is_player else (Color(0.42, 0.42, 0.5) if context == &"client_meeting" else Color(0.635, 0.349, 0.969))
	var hair: Color = Color(0.3, 0.2, 0.15) if is_player else Color(0.15, 0.12, 0.12)
	_rect(x, 24, 12, 36, INK)
	_rect(x + 1, 25, 10, 9, SKIN)
	_rect(x + 1, 25, 10, 3, hair)
	_rect(x + (7 if is_player else 3), 29, 2, 2, INK)  # eye
	_rect(x + 1, 35, 10, 14, shirt)
	if not is_player and context == &"client_meeting":
		_rect(x + 5, 35, 2, 9, YELLOW)  # the client's tie
	_rect(x + 1, 49, 10, 10, Color(0.2, 0.2, 0.28))
	_rect(x + 5, 49, 1, 10, INK)
	# Arm toward the saw handle.
	var arm_x: int = x - 6 if is_player else x + 12
	_rect(arm_x, 36, 6, 4, INK)
	_rect(arm_x + 1, 37, 4, 2, shirt)


func _z(x: int, y: int) -> void:
	_rect(x, y, 5, 1, SLEEP_BLUE)
	_rect(x + 3, y + 1, 1, 1, SLEEP_BLUE)
	_rect(x + 2, y + 2, 1, 1, SLEEP_BLUE)
	_rect(x + 1, y + 3, 1, 1, SLEEP_BLUE)
	_rect(x, y + 4, 5, 1, SLEEP_BLUE)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)
