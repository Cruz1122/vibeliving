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
const BARK := Color(0.36, 0.2, 0.11)
const BARK_DARK := Color(0.24, 0.13, 0.08)
const BARK_LIGHT := Color(0.52, 0.31, 0.17)
const SKIN_LIGHT := Color(1.0, 0.77, 0.6)
const SKIN_SHADE := Color(0.84, 0.49, 0.35)
const SKIN_DEEP := Color(0.62, 0.32, 0.24)
const SLEEVE_LIGHT := Color(0.36, 0.33, 0.5)
const LOG_CENTER := Vector2(160, 31)
const LOG_RADIUS := 18.0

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


## Stacked logs on the right with their end grain facing the camera (mockup).
func _draw_pile() -> void:
	var shown: int = mini(pile, 10)
	var placed: int = 0
	var row: int = 0
	while placed < shown:
		var in_row: int = maxi(4 - row, 1)
		for k in in_row:
			if placed >= shown:
				break
			_end_grain(Vector2(272 + k * 12 + row * 6, 47 - row * 10), 6.0, false)
			placed += 1
		row += 1


## A log end (cross-section): outline, bark, sapwood, growth rings, pith, cracks.
func _end_grain(c: Vector2, r: float, big: bool) -> void:
	var bark: float = 2.0 if big else 1.0
	draw_circle(c, r + 1.0, INK)
	draw_circle(c, r, BARK)
	draw_circle(c, r - bark, WOOD_RING)
	var ring_r: float = r - bark - (2.0 if big else 1.5)
	var dark: bool = true
	while ring_r > 1.5:
		draw_circle(c, ring_r, WOOD if dark else WOOD_RING.lerp(WOOD, 0.45))
		ring_r -= 2.5 if big else 2.0
		dark = not dark
	draw_circle(c, 1.2 if big else 0.7, WOOD_DARK)
	# Light from the top-left, shade to the bottom-right.
	draw_arc(c, r - bark - 0.6, PI * 1.05, PI * 1.55, 16, Color(1.0, 0.92, 0.75, 0.75), 1.0)
	draw_arc(c, r - bark - 0.6, PI * 0.05, PI * 0.55, 16, Color(0.45, 0.2, 0.08, 0.45), 1.0)
	if big:
		draw_line(c + Vector2(1, -1), c + Vector2(r * 0.62, -r * 0.3), WOOD_DARK, 1.0)
		draw_line(c + Vector2(-1, 1), c + Vector2(-r * 0.35, r * 0.55), WOOD_DARK, 1.0)
		for a in 18:
			var ang: float = a * TAU / 18.0 + 0.15
			var at: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - 0.8)
			_rect(int(at.x), int(at.y), 1, 1, BARK_DARK if a % 2 == 0 else BARK_LIGHT)


## The log lies pointing at the camera; the saw cuts across it at y ~ 28.
## Its bark body goes back to the top-right for depth.
func _draw_log(shake: int) -> void:
	var c: Vector2 = LOG_CENTER + Vector2(shake, 0)
	var back: Vector2 = c + Vector2(7, -5)
	draw_circle(back, LOG_RADIUS + 1.0, INK)
	draw_colored_polygon(_quad_between(c, back, LOG_RADIUS + 1.0), INK)
	draw_circle(back, LOG_RADIUS, BARK_DARK)
	draw_colored_polygon(_quad_between(c, back, LOG_RADIUS), BARK)
	for k in 5:   # bark strips along the body
		var t: float = -0.8 + k * 0.4
		var a: Vector2 = c + Vector2(t * LOG_RADIUS * 0.6, -LOG_RADIUS * 0.8 + absf(t) * 4.0)
		draw_line(a, a + Vector2(7, -5), BARK_LIGHT, 1.0)
	_end_grain(c, LOG_RADIUS, true)
	# Cut groove at the saw line, deeper from both sides as the word is typed.
	var dy: float = 28.0 - c.y
	var half: float = sqrt(maxf(LOG_RADIUS * LOG_RADIUS - dy * dy, 0.0))
	var depth: int = int(round(cut * half))
	if depth > 0:
		_rect(int(c.x - half), 28, depth, 2, INK)
		_rect(int(c.x + half) - depth, 28, depth, 2, INK)
	# A cut slice flies to the pile after a hit.
	if _drop >= 0.0:
		var target := Vector2(286, 44)
		var pos: Vector2 = c.lerp(target, _drop) + Vector2(0, -sin(_drop * PI) * 14.0)
		_end_grain(pos, lerpf(LOG_RADIUS * 0.8, 6.0, _drop), _drop < 0.5)


func _quad_between(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	var n: Vector2 = (b - a).orthogonal().normalized() * r
	return PackedVector2Array([a + n, b + n, b - n, a - n])


## Two-handled saw across the log, gripped by two chunky first-person fists.
func _draw_saw(shake: int) -> void:
	var off: int = int(round(saw * 12.0)) + shake
	var y: int = 25
	# Blade.
	_rect(108 + off, y, 106, 6, INK)
	_rect(109 + off, y + 1, 104, 3, STEEL)
	_rect(109 + off, y + 1, 104, 1, Color.WHITE)
	for t in range(110 + off, 212 + off, 3):
		_rect(t, y + 4, 2, 1, STEEL_DARK)
		_rect(t + 1, y + 5, 1, 1, INK)
	for side in [-1, 1]:
		var hx: int = (103 if side < 0 else 217) + off
		# Red handle, visible above and below the fist.
		_rect(hx - 4, y - 11, 9, 25, INK)
		_rect(hx - 3, y - 10, 7, 23, HANDLE)
		_rect(hx - 3, y - 10, 2, 23, HANDLE.lightened(0.25))
		_draw_arm(Vector2(hx, y + 4), side)
		_draw_fist(Vector2(hx, y + 3), side)


## Low-poly forearm from the wrist down to the screen corner, with a sleeve.
func _draw_arm(wrist: Vector2, side: int) -> void:
	var out: float = float(side)
	var skin := PackedVector2Array([wrist + Vector2(-8 * out, 5), wrist + Vector2(7 * out, 7), wrist + Vector2(1 * out, 17), wrist + Vector2(-14 * out, 14)])
	var sleeve := PackedVector2Array([wrist + Vector2(-14 * out, 13), wrist + Vector2(2 * out, 16), wrist + Vector2(-8 * out, 32), wrist + Vector2(-30 * out, 30)])
	_facet(skin, SKIN_SHADE)
	_facet(sleeve, SLEEVE)
	draw_colored_polygon(PackedVector2Array([wrist + Vector2(-14 * out, 13), wrist + Vector2(2 * out, 16), wrist + Vector2(0, 19), wrist + Vector2(-16 * out, 16)]), SLEEVE_LIGHT)


## A chunky fist seen from behind: knuckle facet, fingers, shaded lower facet and
## the thumb wrapping the handle on the saw side.
func _draw_fist(c: Vector2, side: int) -> void:
	var m: float = float(-side)   # mirror: the thumb points to the saw (inward)
	var body := _mirror([Vector2(-12, -6), Vector2(-4, -10), Vector2(6, -9), Vector2(12, -4), Vector2(12, 4), Vector2(8, 10), Vector2(-2, 11), Vector2(-11, 8), Vector2(-14, 1)], c, m)
	_facet(body, SKIN)
	draw_colored_polygon(_mirror([Vector2(-12, -6), Vector2(-4, -10), Vector2(6, -9), Vector2(12, -4), Vector2(5, -2), Vector2(-7, -2)], c, m), SKIN_LIGHT)
	draw_colored_polygon(_mirror([Vector2(-11, 8), Vector2(-2, 11), Vector2(8, 10), Vector2(12, 4), Vector2(5, 5), Vector2(-7, 5)], c, m), SKIN_SHADE)
	for k in 3:   # finger gaps
		var fx: float = -6.0 + k * 5.0
		draw_line(c + Vector2(fx * m, -2), c + Vector2((fx + 0.5) * m, 5), SKIN_DEEP, 1.0)
	# Thumb over the handle, toward the blade.
	var thumb := _mirror([Vector2(7, -7), Vector2(15, -4), Vector2(16, 2), Vector2(10, 4), Vector2(6, 0)], c, m)
	_facet(thumb, SKIN_SHADE)
	draw_colored_polygon(_mirror([Vector2(7, -7), Vector2(15, -4), Vector2(12, -2), Vector2(7, -3)], c, m), SKIN_LIGHT)


func _mirror(points: Array, c: Vector2, m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for pt in points:
		out.append(c + Vector2(pt.x * m, pt.y))
	return out


## Filled polygon with a 1-pixel dark outline (drawn as an expanded copy).
func _facet(points: PackedVector2Array, fill: Color) -> void:
	var center := Vector2.ZERO
	for pt in points:
		center += pt
	center /= float(points.size())
	var outline := PackedVector2Array()
	for pt in points:
		outline.append(pt + (pt - center).normalized() * 1.4)
	draw_colored_polygon(outline, INK)
	draw_colored_polygon(points, fill)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)
