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
const INK := Color(0.122, 0.098, 0.165)          # 1F192A, the shared dark outline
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
const GROUND := Color(0.29, 0.36, 0.2)
const GROUND_DARK := Color(0.22, 0.25, 0.15)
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
		_rect(int(p["pos"].x), int(p["pos"].y), 1, 1, WOOD_LIGHT if int(p["life"] * 10.0) % 2 else WOOD)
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
	for x in range(-6, _W + 6, 7):
		_pine(x, _oy + 13 + _noise(x, 5), 9, TREE_FAR.lerp(low, 0.3))
	for x in range(-3, _W + 6, 11):
		_pine(x, _oy + 12 + _noise(x + 3, 6), 12, TREE_MID)
	for x in range(4, _W + 6, 23):
		_pine(x, _oy + 9 + _noise(x + 7, 7), 16, TREE_NEAR)
		_rect(x, _oy + 25, 2, 6, TRUNK)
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


## Chunky blade with big teeth and big red D handles at both ends.
func _draw_saw(cx: int) -> void:
	var y: int = _oy + 24
	var left: int = cx - 28
	var right: int = cx + 28
	_rect(left, y - 1, right - left, 7, INK)
	_rect(left + 1, y, right - left - 2, 5, STEEL)
	_rect(left + 1, y, right - left - 2, 1, STEEL_LIGHT)
	_rect(left + 1, y + 4, right - left - 2, 1, STEEL_DARK)
	for t in range(left + 1, right - 2, 4):   # big teeth
		_rect(t, y + 6, 3, 1, INK)
		_rect(t + 1, y + 7, 1, 1, INK)
		_rect(t, y + 5, 3, 1, STEEL)
	for hx in [left - 9, right]:
		_rect(hx - 1, y - 8, 11, 20, INK)
		_rect(hx, y - 7, 9, 18, HANDLE)
		_rect(hx, y - 7, 9, 1, HANDLE_LIGHT)
		_rect(hx, y - 7, 1, 18, HANDLE_LIGHT)
		_rect(hx + 8, y - 7, 1, 18, HANDLE_DARK)
		_rect(hx + 3, y - 3, 3, 10, INK)   # the hole of the D


## Two big hands from the bottom corners, wrapped around the outer side of each
## handle (back of the hand toward the player, fingers over the grip, thumb on top).
func _draw_hands(cx: int) -> void:
	for side in [-1, 1]:
		var s: float = float(side)
		var grip := Vector2(cx - 33.5 if side < 0 else cx + 32.5, _oy + 26)   # handle center
		var c := grip + Vector2(s * 8.0, 5.0)                                   # fist center (outside, low)
		# Forearm and sleeve down to the bottom edge, leaning outward.
		var wrist := c + Vector2(s * 3.0, 6.0)
		# Polygons always end below the strip's bottom edge, never above their top.
		var arm_bottom: float = maxf(_H + 1.0, wrist.y + 4.0) - wrist.y
		_facet(PackedVector2Array([wrist + Vector2(-6 * s, -1), wrist + Vector2(6 * s, -2), wrist + Vector2(15 * s, arm_bottom), wrist + Vector2(-1 * s, arm_bottom)]), SKIN_SHADE)
		var cuff := wrist + Vector2(s * 3.0, minf(6.0, _H - wrist.y - 1.0))
		var sleeve_bottom: float = maxf(_H + 2.0, cuff.y + 4.0) - cuff.y
		_facet(PackedVector2Array([cuff + Vector2(-8 * s, 0), cuff + Vector2(8 * s, -1), cuff + Vector2(20 * s, sleeve_bottom), cuff + Vector2(-3 * s, sleeve_bottom)]), SLEEVE)
		draw_colored_polygon(PackedVector2Array([cuff + Vector2(-8 * s, 0), cuff + Vector2(8 * s, -1), cuff + Vector2(8 * s, 1), cuff + Vector2(-8 * s, 2)]), SLEEVE_LIGHT)
		# Back of the hand (big, flat-shaded).
		var back := PackedVector2Array([c + Vector2(-7 * s, -8), c + Vector2(4 * s, -9), c + Vector2(10 * s, -4), c + Vector2(10 * s, 5), c + Vector2(5 * s, 10), c + Vector2(-6 * s, 9), c + Vector2(-9 * s, 2)])
		_facet(back, SKIN)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-7 * s, -8), c + Vector2(4 * s, -9), c + Vector2(10 * s, -4), c + Vector2(-2 * s, -2)]), SKIN_LIGHT)
		draw_colored_polygon(PackedVector2Array([c + Vector2(10 * s, 5), c + Vector2(5 * s, 10), c + Vector2(-6 * s, 9), c + Vector2(0, 4)]), SKIN_SHADE)
		# Four fingers wrapped over the front of the grip.
		for k in 3:   # over the lower part of the grip; the red D shows above
			var fy: int = int(grip.y) + k * 4
			var fx: int = int(grip.x) - 4
			_rect(fx - 1, fy - 1, 10, 5, INK)
			_rect(fx, fy, 8, 3, SKIN)
			_rect(fx, fy, 8, 1, SKIN_LIGHT)
			_rect(fx + (0 if side > 0 else 6), fy, 2, 3, SKIN_SHADE)   # knuckle side
		# Thumb over the top of the handle.
		_facet(PackedVector2Array([c + Vector2(-3 * s, -8), c + Vector2(-11 * s, -7), c + Vector2(-12 * s, -4), c + Vector2(-5 * s, -4)]), SKIN_LIGHT)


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
