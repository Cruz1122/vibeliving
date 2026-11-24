extends Node2D
## First-person pixel-art view of "El Aserrador" (GCD Figure 5 and the team mockup):
## two hands on a two-handled saw cutting a log, a pixel forest behind and the pile
## of cut woods. Drawn with whole-pixel rects inside a SubViewport (BASE_SIZE) and
## scaled up with Nearest filtering by the minigame. Display only.

const BASE_SIZE := Vector2i(320, 54)
const INK := Color(0.122, 0.098, 0.165)        # 1F192A, the shared dark outline
const WOOD := Color(0.86, 0.47, 0.2)
const WOOD_DARK := Color(0.6, 0.28, 0.12)
const WOOD_RING := Color(0.98, 0.72, 0.42)
const STEEL := Color(0.86, 0.87, 0.92)
const STEEL_DARK := Color(0.55, 0.57, 0.64)
const HANDLE := Color(0.86, 0.16, 0.2)
const SKIN := Color(0.96, 0.62, 0.45)
const SLEEVE := Color(0.24, 0.22, 0.34)
const PINE := Color(0.13, 0.32, 0.25)
const PINE_DARK := Color(0.09, 0.22, 0.19)
const GRASS := Color(0.3, 0.5, 0.26)

## &"project_meeting" (morning sky) or &"daily" (dusk sky).
var context: StringName = &"project_meeting"
## Saw position in the stroke, -1..1 (the minigame eases it).
var saw: float = 0.0
## Progress of the current cut, 0..1 (letters typed / letters).
var cut: float = 0.0
## Whole woods already cut (pile on the right).
var pile: int = 0
## Turns off sawdust, the falling log and the jam shake.
var reduce_motion: bool = false

var _dust: Array[Dictionary] = []   # {pos, vel, life}
var _rng := RandomNumberGenerator.new()
var _drop: float = -1.0            # falling top half of the log, 0..1 (-1 = none)
var _jam: float = 0.0              # remaining shake seconds after a miss


func _process(delta: float) -> void:
	for p in _dust:
		p["vel"] += Vector2(0, 80) * delta
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
	_dust = _dust.filter(func(p: Dictionary) -> bool: return p["life"] > 0.0 and p["pos"].y < 54.0)
	if _drop >= 0.0:
		_drop += delta * 2.2
		if _drop >= 1.0:
			_drop = -1.0
	_jam = maxf(_jam - delta, 0.0)
	queue_redraw()


## Sawdust at the cut after a correct letter.
func puff() -> void:
	if reduce_motion:
		return
	for i in 4:
		_dust.append({"pos": Vector2(160 + _rng.randf_range(-14, 14), 27), "vel": Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-36, -10)), "life": 0.7})


## The top of the log falls off (a hit).
func drop_log() -> void:
	if not reduce_motion:
		_drop = 0.0


## The saw jams and shakes (a miss).
func jam() -> void:
	if not reduce_motion:
		_jam = 0.4


func is_log_falling() -> bool:
	return _drop >= 0.0


func _draw() -> void:
	_draw_forest()
	var shake: int = 0
	if _jam > 0.0:
		shake = 1 if int(_jam * 40.0) % 2 == 0 else -1
	_draw_pile()
	_draw_log(shake)
	_draw_saw(shake)
	for p in _dust:
		_rect(int(p["pos"].x), int(p["pos"].y), 1, 1, WOOD_RING)


func _draw_forest() -> void:
	var dusk: bool = context == &"daily"
	var sky_top: Color = Color(0.45, 0.4, 0.66) if dusk else Color(0.62, 0.6, 0.86)
	var sky_low: Color = Color(0.86, 0.52, 0.56) if dusk else Color(0.86, 0.78, 0.9)
	for y in 30:
		_rect(0, y, 320, 1, sky_top.lerp(sky_low, y / 30.0))
	# Pink clouds.
	for cl in [[40, 7], [228, 5], [286, 11]]:
		_rect(cl[0], cl[1], 14, 2, Color(0.96, 0.74, 0.82))
		_rect(cl[0] + 3, cl[1] - 2, 7, 2, Color(0.96, 0.74, 0.82))
	# Back row of pines, then a darker front row.
	for x in range(-4, 324, 13):
		_pine(x, 14 + (x * 7) % 5, PINE.lerp(sky_low, 0.35))
	for x in range(2, 324, 17):
		_pine(x, 18 + (x * 3) % 4, PINE_DARK if x % 2 else PINE)
	_rect(0, 38, 320, 16, GRASS)
	_rect(0, 38, 320, 1, PINE_DARK)


func _pine(x: int, top: int, color: Color) -> void:
	for row in range(0, 22, 2):
		var half: int = 1 + (row >> 1)
		_rect(x - half, top + row, half * 2 + 1, 2, color)
	_rect(x - 1, top + 22, 3, 4, WOOD_DARK)


## Stacked cut woods on the right (round ends showing).
func _draw_pile() -> void:
	var shown: int = mini(pile, 10)
	var placed: int = 0
	var row: int = 0
	while placed < shown:
		var in_row: int = maxi(4 - row, 1)
		for k in in_row:
			if placed >= shown:
				break
			var x: int = 262 + k * 11 + row * 5
			var y: int = 44 - row * 9
			_rect(x, y, 10, 9, INK)
			_rect(x + 1, y + 1, 8, 7, WOOD)
			_rect(x + 3, y + 3, 4, 3, WOOD_RING)
			placed += 1
		row += 1


## A thick standing log in the middle; the saw cuts it at y ~ 28. Its round top
## shows below the HUD row of the strip.
func _draw_log(shake: int) -> void:
	var cx: int = 160 + shake
	# Bottom half.
	_rect(cx - 21, 29, 42, 25, INK)
	_rect(cx - 20, 30, 40, 24, WOOD)
	_rect(cx - 20, 30, 5, 24, WOOD_DARK)
	_rect(cx + 12, 30, 4, 24, WOOD_RING)
	# Top half (falls away after a hit).
	var dy: int = 0
	var dx: int = 0
	if _drop >= 0.0:
		dy = int(_drop * _drop * 40.0)
		dx = int(_drop * 22.0)
	var x0: int = cx + dx
	_rect(x0 - 21, 15 + dy, 42, 13, INK)
	_rect(x0 - 20, 16 + dy, 40, 12, WOOD)
	_rect(x0 - 20, 16 + dy, 5, 12, WOOD_DARK)
	_rect(x0 + 12, 16 + dy, 4, 12, WOOD_RING)
	# Round top (end grain) with rings.
	_rect(x0 - 19, 12 + dy, 38, 5, INK)
	_rect(x0 - 18, 13 + dy, 36, 3, WOOD_RING)
	_rect(x0 - 11, 13 + dy, 22, 2, WOOD)
	_rect(x0 - 4, 13 + dy, 8, 1, WOOD_RING)
	# Cut groove: deeper from both sides as the word is typed.
	var depth: int = clampi(int(round(cut * 20.0)), 0, 20)
	if depth > 0 and _drop < 0.0:
		_rect(cx - 21, 28, depth, 2, INK)
		_rect(cx + 21 - depth, 28, depth, 2, INK)


## Two-handled saw across the log, held by two hands coming from the bottom.
func _draw_saw(shake: int) -> void:
	var off: int = int(round(saw * 12.0)) + shake
	var y: int = 25
	# Blade.
	_rect(110 + off, y, 100, 6, INK)
	_rect(111 + off, y + 1, 98, 3, STEEL)
	_rect(111 + off, y + 1, 98, 1, Color.WHITE)
	for t in range(112 + off, 208 + off, 3):
		_rect(t, y + 4, 2, 1, STEEL_DARK)
		_rect(t + 1, y + 5, 1, 1, INK)
	# Handles and hands (left and right).
	for side in [-1, 1]:
		var hx: int = (102 if side < 0 else 208) + off
		_rect(hx - 1, y - 6, 12, 16, INK)
		_rect(hx, y - 5, 10, 14, HANDLE)
		_rect(hx + 3, y - 2, 4, 8, INK)
		_draw_hand(hx + 5, y + 2, side)


func _draw_hand(x: int, y: int, side: int) -> void:
	# Fist over the handle.
	_rect(x - 6, y - 4, 13, 10, INK)
	_rect(x - 5, y - 3, 11, 8, SKIN)
	_rect(x - 5, y - 3, 11, 1, Color(1, 0.78, 0.62))
	for k in 3:
		_rect(x - 4 + k * 3, y + 1, 1, 3, Color(0.8, 0.46, 0.34))
	# Forearm going down to the screen corner.
	for i in 12:
		var ax: int = x - 3 + side * (i + 2)
		_rect(ax - 1, y + 6 + i * 2, 9, 3, INK)
		_rect(ax, y + 6 + i * 2, 7, 2, SLEEVE if i > 2 else SKIN)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)
