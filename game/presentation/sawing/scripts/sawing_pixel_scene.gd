extends Node2D
## First-person pixel-art strip of "El Aserrador", composed like the team mockup:
## HUD row on top (title pill, cut bar, wood counter), a dense pixel forest, a
## standing log with its rounded top above a chunky two-handled saw, two hands that
## come from the bottom corners and grip the red D handles, sawdust chips and a
## pile of lying logs on the right.
##
## Drawn with whole pixels inside a SubViewport about DESIGN_ROWS tall; the minigame
## picks a whole scale factor from the strip height and widens the viewport so the
## art always fills the strip edge to edge. Everything is laid out from the bottom
## and from the center / right, so any width works. Display only.

const DESIGN_ROWS := 40
## Outline and shadow color: a warm dark brown, softer than the UI's near-black,
## like the mockup's pixel art.
const INK := Color(0.25, 0.12, 0.12)
const PILL_BG := Color(0.17, 0.12, 0.19, 0.92)
const PILL_BORDER := Color(0.93, 0.55, 0.58)
const YELLOW := Color(1.0, 0.86, 0.25)
const TEXT := Color(1.0, 0.97, 0.94)
const BAR_FILL := Color(0.55, 0.8, 0.22)
const BAR_FILL_LIGHT := Color(0.72, 0.9, 0.36)
const BAR_TRACK := Color(0.2, 0.14, 0.2)
const SKY_TOP := Color(0.56, 0.5, 0.74)
const SKY_LOW := Color(0.86, 0.66, 0.74)
const CLOUD := Color(0.95, 0.76, 0.8)
const TREE_FAR := Color(0.36, 0.42, 0.45)
const TREE_MID := Color(0.2, 0.3, 0.27)
const TREE_NEAR := Color(0.13, 0.22, 0.19)
const TRUNK := Color(0.28, 0.18, 0.15)
const GROUND := Color(0.42, 0.38, 0.2)
const GROUND_DARK := Color(0.36, 0.26, 0.15)
const WOOD := Color(0.88, 0.47, 0.18)
const WOOD_LIGHT := Color(0.98, 0.64, 0.3)
const WOOD_DARK := Color(0.66, 0.3, 0.12)
const BARK := Color(0.5, 0.24, 0.11)
const RING := Color(1.0, 0.76, 0.45)
const STEEL := Color(0.86, 0.82, 0.86)
const STEEL_LIGHT := Color(0.97, 0.95, 0.97)
const STEEL_DARK := Color(0.55, 0.5, 0.58)
const HANDLE := Color(0.86, 0.13, 0.17)
const HANDLE_LIGHT := Color(0.98, 0.33, 0.33)
const HANDLE_DARK := Color(0.55, 0.06, 0.1)
const SKIN := Color(0.97, 0.6, 0.42)
const SKIN_LIGHT := Color(1.0, 0.74, 0.56)
const SKIN_SHADE := Color(0.82, 0.44, 0.3)
const SLEEVE := Color(0.32, 0.18, 0.2)
const SLEEVE_LIGHT := Color(0.44, 0.26, 0.28)
## Logs always lying in the pile (decoration); each hit adds one more on top.
const BASE_PILE := 6

## &"project_meeting" (afternoon sky) or &"daily" (dusk sky).
var context: StringName = &"project_meeting"
## Saw position in the stroke, -1..1 (the minigame eases it).
var saw: float = 0.0
## Progress of the current cut, 0..1 (letters typed / letters). Fills the bar.
var cut: float = 0.0
## Whole woods cut in this meeting (logs added to the pile).
var pile: int = 0
## Turns off sawdust, the flying log and the jam shake.
var reduce_motion: bool = false

var _dust: Array[Dictionary] = []   # {pos, vel, life}
var _rng := RandomNumberGenerator.new()
var _fly: float = -1.0             # a cut log flying to the pile, 0..1 (-1 = none)
var _jam: float = 0.0              # remaining shake seconds after a miss
var _W: int = 240
var _H: int = DESIGN_ROWS
var _oy: int = 0                   # vertical offset: the design is bottom-anchored


func _ready() -> void:
	pass


func _process(delta: float) -> void:
	for p in _dust:
		p["vel"] += Vector2(0, 70) * delta
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
	_dust = _dust.filter(func(p: Dictionary) -> bool: return p["life"] > 0.0)
	if _fly >= 0.0:
		_fly += delta * 2.0
		if _fly >= 1.0:
			_fly = -1.0
	_jam = maxf(_jam - delta, 0.0)
	queue_redraw()


## Sawdust chips flying off both sides of the cut (a correct letter).
func puff() -> void:
	if reduce_motion:
		return
	var cx: float = _W * 0.5 + saw * 4.0
	for i in 6:
		var dir: float = -1.0 if i % 2 == 0 else 1.0
		_dust.append({"pos": Vector2(cx + dir * 10.0, _oy + 26.0), "vel": Vector2(dir * _rng.randf_range(14, 34), _rng.randf_range(-34, -12)), "life": 0.7})


## A cut log flies to the pile (a hit).
func drop_log() -> void:
	if not reduce_motion:
		_fly = 0.0
	puff()


## The saw jams and shakes (a miss).
func jam() -> void:
	if not reduce_motion:
		_jam = 0.4


func is_log_falling() -> bool:
	return _fly >= 0.0


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	_W = int(view.x)
	_H = int(view.y)
	_oy = _H - DESIGN_ROWS
	_draw_background()
	_draw_pile()
	var shake: int = 0
	if _jam > 0.0:
		shake = 1 if int(_jam * 40.0) % 2 == 0 else -1
	var cx: int = (_W >> 1) + shake
	var off: int = int(round(saw * 4.0)) + shake
	_draw_log_back(cx)
	_draw_saw(cx + off)
	_draw_log_front(cx)
	_draw_hands(cx + off)
	for p in _dust:
		_rect(int(p["pos"].x), int(p["pos"].y), 2, 2, WOOD_LIGHT if int(p["life"] * 10.0) % 2 else WOOD)
	if _fly >= 0.0:
		var start := Vector2(cx, _oy + 22)
		var target := Vector2(_W - 50, _oy + 24)
		var at: Vector2 = start.lerp(target, _fly) + Vector2(0, -sin(_fly * PI) * 10.0)
		_lying_log(int(at.x), int(at.y), 14)


# --- Background ------------------------------------------------------------------

func _draw_background() -> void:
	var dusk: bool = context == &"daily"
	var top: Color = SKY_TOP.darkened(0.25) if dusk else SKY_TOP
	var low: Color = SKY_LOW.lerp(Color(0.95, 0.5, 0.42), 0.4) if dusk else SKY_LOW
	for y in _H:
		_rect(0, y, _W, 1, top.lerp(low, clampf(float(y - _oy) / 26.0, 0.0, 1.0)))
	for k in range(0, _W, 70):   # pink clouds
		var cx: int = k + 20 + (k * 13) % 30
		var cy: int = _oy + 9 + (k * 7) % 4
		_rect(cx, cy, 10, 1, CLOUD)
		_rect(cx + 2, cy - 1, 5, 1, CLOUD)
	# Three tree layers, far to near, with uneven heights so it reads as a forest.
	_rect(0, _oy + 22, _W, 8, TREE_MID)   # forest floor: no sky between trunks
	for x in range(-6, _W + 6, 6):
		_pine(x, _oy + 9 + _noise(x, 5), 14, TREE_FAR.lerp(low, 0.3))
	for x in range(-3, _W + 6, 9):
		_pine(x, _oy + 6 + _noise(x + 3, 6), 19, TREE_MID)
	for x in range(4, _W + 6, 19):
		_pine(x, _oy + 3 + _noise(x + 7, 6), 24, TREE_NEAR)
		_rect(x, _oy + 26, 2, 5, TRUNK)
	# Ground, darker toward the player.
	_rect(0, _oy + 29, _W, _H - _oy - 29, GROUND)
	_rect(0, _oy + 35, _W, _H - _oy - 35, GROUND_DARK)
	for x in range(3, _W, 9):
		_rect(x, _oy + 30 + _noise(x, 4), 2, 1, GROUND_DARK)


func _pine(x: int, top: int, height: int, color: Color) -> void:
	for row in height:
		var half: int = 1 + int(row * 0.4)
		if row % 4 == 3:
			half -= 1   # ragged layers of branches
		_rect(x - half, top + row, half * 2 + 1, 1, color)


func _noise(x: int, span: int) -> int:
	return absi((x * 7919 + 13) % 97) % span


# --- Log, saw and hands ----------------------------------------------------------------

## The far part of the standing log: its rounded top above the blade.
func _draw_log_back(cx: int) -> void:
	var y0: int = _oy + 13
	for row in 12:   # dome, wider row by row
		var half: int = int(round(12.0 * sqrt(1.0 - pow(1.0 - row / 11.0, 2.0)))) + 1
		_rect(cx - half - 1, y0 + row, half * 2 + 2, 1, INK)
		_rect(cx - half, y0 + row, half * 2, 1, WOOD)
		if row > 1:
			_rect(cx - half, y0 + row, 2, 1, WOOD_DARK)
			_rect(cx + half - 3, y0 + row, 2, 1, WOOD_LIGHT)
	for x in [cx - 7, cx + 6]:   # a couple of bark grooves
		_rect(x, y0 + 6, 1, 5, BARK)
	for chip in [[-15, 2], [13, 0], [17, 5], [-13, 7], [9, -3], [-8, -2]]:   # chips in the air
		_rect(cx + chip[0], y0 + chip[1], 2, 2, WOOD if chip[0] % 2 else WOOD_LIGHT)
	# Round highlight on the top, like the mockup's lit dome.
	_rect(cx - 5, y0 + 2, 8, 1, WOOD_LIGHT)
	_rect(cx - 7, y0 + 3, 4, 1, WOOD_LIGHT)
	_rect(cx - 2, y0 + 1, 4, 1, RING)


## The near part of the log below the blade, flaring at the base, with chips.
func _draw_log_front(cx: int) -> void:
	var y0: int = _oy + 28
	for row in _H - y0:
		var half: int = 13 + int(row / 2.5)
		_rect(cx - half - 1, y0 + row, half * 2 + 2, 1, INK)
		_rect(cx - half, y0 + row, half * 2, 1, WOOD)
		_rect(cx - half, y0 + row, 3, 1, WOOD_DARK)
		_rect(cx + half - 4, y0 + row, 3, 1, WOOD_LIGHT)
	# Cut face just under the blade: rings show more as the cut gets deeper.
	var depth: int = int(round(cut * 10.0))
	_rect(cx - 13, y0, 26, 1, INK)
	if depth > 0:
		_rect(cx - depth, y0 + 1, depth * 2, 2, RING)
		_rect(cx - (depth >> 1), y0 + 1, depth, 1, WOOD_LIGHT)
	for x in [cx - 8, cx + 7]:
		_rect(x, y0 + 4, 1, 6, BARK)
	# Chips piled at the base.
	for k in 7:
		var x: int = cx - 16 + k * 5 + (k % 2)
		_rect(x, _H - 2 - (k % 3), 2, 1, WOOD_LIGHT)


## Thick blade with big teeth and tall red D handles centered on it (mockup).
func _draw_saw(cx: int) -> void:
	var y: int = _oy + 22
	var left: int = cx - 28
	var right: int = cx + 28
	_rect(left, y - 1, right - left, 9, INK)
	_rect(left + 1, y, right - left - 2, 7, STEEL)
	_rect(left + 1, y, right - left - 2, 1, STEEL_LIGHT)
	_rect(left + 1, y + 5, right - left - 2, 1, STEEL_DARK)
	for t in range(left + 1, right - 2, 4):   # big teeth
		_rect(t, y + 8, 3, 1, INK)
		_rect(t + 1, y + 9, 1, 1, INK)
		_rect(t, y + 7, 3, 1, STEEL_DARK)
	for hx in [left - 10, right]:
		_rect(hx - 1, y - 6, 12, 20, INK)
		_rect(hx, y - 5, 10, 18, HANDLE)
		_rect(hx, y - 5, 10, 1, HANDLE_LIGHT)
		_rect(hx, y - 5, 1, 18, HANDLE_LIGHT)
		_rect(hx + 9, y - 5, 1, 18, HANDLE_DARK)
		_rect(hx, y + 12, 10, 1, HANDLE_DARK)
		_rect(hx + 3, y - 2, 4, 12, INK)   # the hole of the D


## Two hands entering from the sides like the mockup: the forearm rises from the
## bottom corner, the back of the hand stays outside the handle and only the thumb
## goes into the hole of the D to hold the saw.
func _draw_hands(cx: int) -> void:
	var y: int = _oy + 22
	for side in [-1, 1]:
		var s: float = float(side)
		var grip := Vector2((cx - 33.0) if side < 0 else (cx + 33.0), y + 4.0)   # center of the D hole
		var at := func(dx: float, dy: float) -> Vector2: return grip + Vector2(dx * s, dy)
		# Forearm from the wrist down to the bottom corner, then the sleeve.
		var w1: Vector2 = at.call(11.0, 6.0)
		var w2: Vector2 = at.call(16.0, 0.0)
		var b1 := Vector2(grip.x + 22.0 * s, _H + 1.0)
		var b2 := Vector2(grip.x + 38.0 * s, _H + 1.0)
		_facet(PackedVector2Array([w1, w2, b2, b1]), SKIN_SHADE)
		var c1: Vector2 = w1.lerp(b1, 0.5)
		var c2: Vector2 = w2.lerp(b2, 0.5)
		_facet(PackedVector2Array([c1, c2, b2 + Vector2(2 * s, 1), b1 + Vector2(-1 * s, 1)]), SLEEVE)
		draw_colored_polygon(PackedVector2Array([c1, c2, c2 + Vector2(0, 1.5), c1 + Vector2(0, 1.5)]), SLEEVE_LIGHT)
		# Hand: a flat-shaded wedge pointing at the handle, thumb tip in the hole.
		var hand := PackedVector2Array([at.call(-1.0, -2.0), at.call(5.0, -5.0), at.call(13.0, -4.0), at.call(17.0, 1.0), at.call(13.0, 7.0), at.call(4.0, 5.0), at.call(-1.0, 2.0)])
		_facet(hand, SKIN)
		draw_colored_polygon(PackedVector2Array([at.call(-1.0, -2.0), at.call(5.0, -5.0), at.call(13.0, -4.0), at.call(9.0, -1.0), at.call(1.0, -1.0)]), SKIN_LIGHT)
		draw_colored_polygon(PackedVector2Array([at.call(4.0, 5.0), at.call(-1.0, 2.0), at.call(1.0, 1.0), at.call(9.0, 3.0), at.call(13.0, 7.0)]), SKIN_SHADE)
		draw_line(at.call(6.0, -3.0), at.call(11.0, 2.0), SKIN_SHADE, 1.0)   # knuckle crease


# --- Pile --------------------------------------------------------------------------

## Logs lying in a 3-2-1 pyramid on the right, round ends with rings facing the saw.
func _draw_pile() -> void:
	var count: int = BASE_PILE + mini(pile, 4)
	var x0: int = _W - 58
	var placed: int = 0
	var row: int = 0
	while placed < count and row < 4:
		var in_row: int = maxi(3 - row, 1) if row < 3 else 1
		if row == 0:
			in_row = 3 + mini(maxi(count - 6, 0), 1)
		for k in in_row:
			if placed >= count:
				break
			_lying_log(x0 + k * 11 + row * 5, _oy + 34 - row * 9, 36)
			placed += 1
		row += 1


## A log lying on its side: bark body going right, round end grain on the left.
func _lying_log(x: int, y: int, length: int) -> void:
	_rect(x, y - 5, length, 11, INK)
	_rect(x + 1, y - 4, length - 2, 9, BARK)
	_rect(x + 1, y - 4, length - 2, 2, WOOD_DARK)
	_rect(x + 4, y + 2, length - 8, 1, Color(0.4, 0.18, 0.08))
	var c := Vector2(x + 1, y + 0.5)
	draw_circle(c, 6.0, INK)
	draw_circle(c, 5.0, WOOD)
	draw_circle(c, 3.6, RING)
	draw_circle(c, 2.2, WOOD)
	draw_circle(c, 1.0, WOOD_DARK)


# --- Helpers -------------------------------------------------------------------------

## Filled polygon with a 1-pixel dark outline (drawn as an expanded copy).
func _facet(points: PackedVector2Array, fill: Color) -> void:
	var center := Vector2.ZERO
	for pt in points:
		center += pt
	center /= float(points.size())
	var outline := PackedVector2Array()
	for pt in points:
		outline.append(pt + (pt - center).normalized() * 1.2)
	draw_colored_polygon(outline, INK)
	draw_colored_polygon(points, fill)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)
