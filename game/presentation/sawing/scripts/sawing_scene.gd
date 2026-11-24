extends Control
## The sawing strip of "El Aserrador", drawn as a crisp low-poly illustration at
## native resolution (GCD style: saturated flat-shaded facets, thick dark outlines),
## composed like the team mockup: forest behind, a standing log in the middle, a
## two-handled saw with red D handles held by first-person hands that come in from
## the sides (only the thumb hooks the handle), and a pile of logs on the right.
##
## Everything is designed for a strip DESIGN_HEIGHT tall, origin at the bottom
## center, and scaled to the real strip height; the background stretches to any
## width. Display only: the minigame pushes the state.

const DESIGN_HEIGHT := 280.0
const OUTLINE_W := 4.0

const INK := Color(0.122, 0.098, 0.165)          # 1F192A, shared outline
const PILL_BG := Color(0.106, 0.106, 0.141, 0.9)
const PILL_BORDER := Color(0.94, 0.55, 0.58)
const YELLOW := Color(1.0, 0.776, 0.161)         # FFC629
const BAR_FILL := Color(0.298, 0.765, 0.353)     # 4CC35A
const BAR_TRACK := Color(0.082, 0.082, 0.11)

const SKY_TOP := Color(0.48, 0.42, 0.78)
const SKY_LOW := Color(0.98, 0.68, 0.72)
const CLOUD := Color(1.0, 0.86, 0.9)
const CLOUD_SHADE := Color(0.93, 0.7, 0.8)
const HILL := Color(0.52, 0.46, 0.78)
const HILL_LIGHT := Color(0.62, 0.56, 0.86)
const PINE_FAR := Color(0.24, 0.5, 0.5)
const PINE_FAR_DARK := Color(0.18, 0.4, 0.42)
const PINE := Color(0.18, 0.6, 0.36)
const PINE_DARK := Color(0.12, 0.44, 0.28)
const TRUNK := Color(0.42, 0.24, 0.16)
const GROUND := Color(0.45, 0.66, 0.26)
const GROUND_LIGHT := Color(0.54, 0.76, 0.3)
const GROUND_DARK := Color(0.36, 0.53, 0.22)

const WOOD := Color(0.93, 0.52, 0.2)
const WOOD_LIGHT := Color(1.0, 0.68, 0.32)
const WOOD_DARK := Color(0.72, 0.35, 0.14)
const BARK := Color(0.52, 0.27, 0.13)
const BARK_LIGHT := Color(0.66, 0.36, 0.17)
const BARK_DARK := Color(0.38, 0.19, 0.1)
const RING := Color(1.0, 0.82, 0.52)
const RING_DARK := Color(0.9, 0.6, 0.3)

const STEEL := Color(0.86, 0.85, 0.9)
const STEEL_LIGHT := Color(0.98, 0.98, 1.0)
const STEEL_DARK := Color(0.6, 0.58, 0.68)
const HANDLE := Color(0.89, 0.15, 0.18)
const HANDLE_LIGHT := Color(1.0, 0.38, 0.38)
const HANDLE_DARK := Color(0.62, 0.07, 0.12)
const SKIN := Color(0.97, 0.64, 0.47)
const SKIN_LIGHT := Color(1.0, 0.78, 0.62)
const SKIN_SHADE := Color(0.84, 0.48, 0.34)
const SKIN_DEEP := Color(0.72, 0.38, 0.27)
const SLEEVE := Color(0.5, 0.17, 0.24)        # maroon, like the mockup
const SLEEVE_LIGHT := Color(0.66, 0.26, 0.33)
const BLADE_MISS := Color(1.0, 0.35, 0.35)

## Logs always lying in the pile (decoration); each hit adds one more.
const BASE_PILE := 6

## &"project_meeting" (afternoon) or &"daily" (dusk).
var context: StringName = &"project_meeting"
## Saw position in the stroke, -1..1 (the minigame eases it).
var saw: float = 0.0
## Progress of the current cut, 0..1: the groove in the log gets deeper.
var cut: float = 0.0
## Whole woods cut in this meeting (logs added to the pile).
var pile: int = 0
## Turns off chips, the flying slice, flashes and shakes.
var reduce_motion: bool = false

var _chips: Array[Dictionary] = []   # {pos, vel, rot, spin, life, size, color}
var _rng := RandomNumberGenerator.new()
var _fly: float = -1.0              # slice flying to the pile, 0..1 (-1 = none)
var _plus: float = -1.0             # "+1" rising over the pile, 0..1
var _jam: float = 0.0               # remaining miss shake / red blade, seconds
var _flash: float = 0.0             # blade glint after a stroke, seconds
var _k: float = 1.0                 # design -> screen scale
var _half_w: float = 960.0          # half the strip width in design units


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	for chip in _chips:
		chip["vel"] += Vector2(0, 900) * delta
		chip["pos"] += chip["vel"] * delta
		chip["rot"] += chip["spin"] * delta
		chip["life"] -= delta
	_chips = _chips.filter(func(chip: Dictionary) -> bool: return chip["life"] > 0.0)
	if _fly >= 0.0:
		_fly += delta * 1.9
		if _fly >= 1.0:
			_fly = -1.0
			_plus = 0.0
	if _plus >= 0.0:
		_plus += delta * 1.4
		if _plus >= 1.0:
			_plus = -1.0
	_jam = maxf(_jam - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	queue_redraw()


## Chips fly off both sides of the cut (a correct letter).
func puff() -> void:
	if reduce_motion:
		return
	_flash = 0.12
	for i in 8:
		var dir: float = -1.0 if i % 2 == 0 else 1.0
		_chips.append({
			"pos": Vector2(dir * 72.0 + saw * 20.0, -100.0),
			"vel": Vector2(dir * _rng.randf_range(120, 320), _rng.randf_range(-420, -160)),
			"rot": _rng.randf_range(0, TAU), "spin": _rng.randf_range(-12, 12),
			"life": 0.9, "size": _rng.randf_range(6, 12),
			"color": [WOOD_LIGHT, WOOD, RING][i % 3],
		})


## The slice pops off and flies to the pile (a hit).
func drop_log() -> void:
	if reduce_motion:
		_plus = -1.0
		return
	_fly = 0.0
	puff()


## The saw jams: red blade and a shake (a miss).
func jam() -> void:
	if not reduce_motion:
		_jam = 0.45


func is_log_falling() -> bool:
	return _fly >= 0.0


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return   # not laid out yet: every polygon would collapse
	_k = size.y / DESIGN_HEIGHT
	_half_w = size.x * 0.5 / _k
	var shake: float = 0.0
	if _jam > 0.0:
		shake = sin(_jam * 70.0) * 6.0
	draw_set_transform(Vector2(size.x * 0.5 + shake * _k, size.y), 0.0, Vector2(_k, _k))
	_draw_background()
	_draw_pile()
	var off: float = saw * 30.0
	_draw_log()
	_draw_saw(off)
	_draw_hands(off)
	_draw_chips()
	if _fly >= 0.0:
		var from := Vector2(0, -178)
		var to := Vector2(_pile_x() + 40.0, -200.0)
		var at: Vector2 = from.lerp(to, _fly) + Vector2(0, -sin(_fly * PI) * 120.0)
		_end_cap(at, lerpf(66.0, 34.0, _fly), _fly * TAU * 1.5)
	if _plus >= 0.0:
		var font: Font = get_theme_font(&"font", &"BoldLabel")
		var p := Vector2(_pile_x() + 10.0, -210.0 - _plus * 50.0)
		var a: float = 1.0 - _plus
		draw_string_outline(font, p, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, 14, Color(INK, a))
		draw_string(font, p, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(YELLOW, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)   # reset (it persists)


# --- Background ------------------------------------------------------------------

func _draw_background() -> void:
	var w: float = _half_w + 10.0
	var dusk: bool = context == &"daily"
	var top: Color = SKY_TOP.darkened(0.3) if dusk else SKY_TOP
	var low: Color = SKY_LOW.lerp(Color(1.0, 0.55, 0.35), 0.45) if dusk else SKY_LOW
	draw_polygon(PackedVector2Array([Vector2(-w, -290), Vector2(w, -290), Vector2(w, -60), Vector2(-w, -60)]),
		PackedColorArray([top, top, low, low]))
	# Low-poly clouds.
	var cx: float = -w + 140.0
	while cx < w:
		_cloud(Vector2(cx, -232.0 + fposmod(cx * 0.37, 30.0)), 1.0 + fposmod(cx * 0.013, 0.5))
		cx += 520.0
	# Faceted hills.
	var hx: float = -w - 100.0
	var i: int = 0
	while hx < w + 200.0:
		var peak := Vector2(hx + 160.0, -190.0 + (i % 3) * 18.0)
		var l := Vector2(hx, -80.0)
		var r := Vector2(hx + 340.0, -80.0)
		_facet_poly(PackedVector2Array([l, peak, r]), HILL, [PackedVector2Array([l, peak, Vector2(peak.x, -80.0)])], [HILL_LIGHT], 3.0)
		hx += 260.0
		i += 1
	# Far pines, then near pines.
	var x: float = -w
	i = 0
	while x < w + 60.0:
		_pine(Vector2(x, -70.0), 110.0 + (i % 4) * 14.0, PINE_FAR, PINE_FAR_DARK, 3.0)
		x += 64.0
		i += 1
	_draw_ground(w)
	x = -w + 40.0
	i = 0
	while x < w + 80.0:
		if absf(x) > 140.0:   # keep the log area clear
			_pine(Vector2(x, -58.0), 170.0 + (i % 3) * 22.0, PINE, PINE_DARK, 4.0)
		x += 175.0
		i += 1


func _draw_ground(w: float) -> void:
	_facet_poly(PackedVector2Array([Vector2(-w, -72), Vector2(w, -72), Vector2(w, 12), Vector2(-w, 12)]), GROUND, [], [], 0.0)
	var x: float = -w
	var i: int = 0
	while x < w:
		var facet := PackedVector2Array([Vector2(x, -72), Vector2(x + 120, -72), Vector2(x + 60, -30)])
		draw_colored_polygon(facet, GROUND_LIGHT if i % 2 == 0 else GROUND_DARK)
		x += 120.0
		i += 1
	draw_rect(Rect2(-w, -30, w * 2.0, 42), GROUND_DARK)
	draw_line(Vector2(-w, -72), Vector2(w, -72), INK, 3.0, true)


func _cloud(c: Vector2, scale_f: float) -> void:
	var s: float = 40.0 * scale_f
	var pts := PackedVector2Array([c + Vector2(-2.2, 0.6) * s, c + Vector2(-1.6, -0.4) * s, c + Vector2(-0.6, -0.9) * s,
		c + Vector2(0.5, -0.7) * s, c + Vector2(1.4, -0.2) * s, c + Vector2(2.2, 0.6) * s])
	_facet_poly(pts, CLOUD, [PackedVector2Array([pts[0], pts[5], c + Vector2(0.4, 0.1) * s])], [CLOUD_SHADE], 3.0)


## Low-poly pine: three tiers, each split into a lit and a shaded facet.
func _pine(base: Vector2, h: float, light: Color, dark: Color, outline_w: float) -> void:
	draw_rect(Rect2(base.x - h * 0.05, base.y - h * 0.2, h * 0.1, h * 0.25), TRUNK)
	for t in 3:
		var top_y: float = base.y - h + t * h * 0.24
		var bottom_y: float = top_y + h * 0.46
		var half: float = h * (0.2 + 0.09 * t)
		var tip := Vector2(base.x, top_y)
		var l := Vector2(base.x - half, bottom_y)
		var r := Vector2(base.x + half, bottom_y)
		var mid := Vector2(base.x + half * 0.1, bottom_y)
		_facet_poly(PackedVector2Array([tip, r, l]), dark, [PackedVector2Array([tip, mid, l])], [light], outline_w)


# --- Log ------------------------------------------------------------------------

## A standing log: rings on its top, faceted bark body, a groove where the saw cuts.
func _draw_log() -> void:
	var body := PackedVector2Array([Vector2(-72, -178), Vector2(72, -178), Vector2(86, 12), Vector2(-86, 12)])
	_facet_poly(body, WOOD, [
		PackedVector2Array([Vector2(-72, -178), Vector2(-30, -178), Vector2(-36, 12), Vector2(-86, 12)]),
		PackedVector2Array([Vector2(30, -178), Vector2(72, -178), Vector2(86, 12), Vector2(36, 12)]),
	], [WOOD_DARK, WOOD_LIGHT], OUTLINE_W)
	for gx in [-50.0, 8.0, 52.0]:   # bark grooves
		draw_line(Vector2(gx, -150), Vector2(gx * 1.1, -125), BARK, 4.0, true)
		draw_line(Vector2(gx * 1.12, -70), Vector2(gx * 1.16, -20), BARK, 4.0, true)
	if _fly < 0.0:
		_end_cap(Vector2(0, -178), 72.0, 0.0)
	else:
		_end_cap(Vector2(0, -178), 72.0, 0.0, true)
	# Groove at the cut line, deeper from both sides as the word is typed.
	var depth: float = clampf(cut, 0.0, 1.0) * 66.0
	if depth > 1.0:
		var y: float = -104.0
		draw_colored_polygon(PackedVector2Array([Vector2(-76, y - 7), Vector2(-76 + depth, y), Vector2(-76, y + 7)]), INK)
		draw_colored_polygon(PackedVector2Array([Vector2(76, y - 7), Vector2(76 - depth, y), Vector2(76, y + 7)]), INK)


## Top of a log (an ellipse) with growth rings; [param fresh] shows a bare cut.
func _end_cap(c: Vector2, rx: float, rot: float, fresh: bool = false) -> void:
	var ry: float = rx * 0.32
	var outer := _ellipse(c, rx, ry, rot)
	draw_colored_polygon(outer, BARK if not fresh else WOOD_DARK)
	draw_colored_polygon(_ellipse(c, rx * 0.9, ry * 0.86, rot), RING)
	var r: float = 0.72
	var dark: bool = true
	while r > 0.1:
		draw_colored_polygon(_ellipse(c, rx * r, ry * r, rot), RING_DARK if dark else RING)
		r -= 0.18
		dark = not dark
	draw_colored_polygon(_ellipse(c, rx * 0.07, ry * 0.07, rot), WOOD_DARK)
	_outline(outer, OUTLINE_W)


# --- Saw and hands ----------------------------------------------------------------------

func _draw_saw(off: float) -> void:
	var y0: float = -126.0
	var y1: float = -84.0
	var l: float = -232.0 + off
	var r: float = 232.0 + off
	var blade := PackedVector2Array([Vector2(l, y0), Vector2(r, y0), Vector2(r, y1), Vector2(l, y1)])
	var tint: Color = BLADE_MISS if _jam > 0.0 else Color.WHITE
	draw_polygon(blade, PackedColorArray([STEEL_LIGHT * tint, STEEL_LIGHT * tint, STEEL_DARK * tint, STEEL_DARK * tint]))
	draw_rect(Rect2(l, y0 + 7, r - l, 6), Color(1, 1, 1, 0.75 if _flash > 0.0 else 0.45))   # glint
	var tx: float = l + 6.0
	while tx < r - 14.0:   # teeth
		var tooth := PackedVector2Array([Vector2(tx, y1), Vector2(tx + 16, y1), Vector2(tx + 8, y1 + 15)])
		draw_colored_polygon(tooth, STEEL_DARK * tint)
		_outline(tooth, 3.0)
		tx += 18.0
	_outline(blade, OUTLINE_W)
	for side in [-1.0, 1.0]:
		var hx: float = (l - 70.0) if side < 0.0 else r
		var outer := _round_rect(Rect2(hx, -168, 70, 126), 18.0)
		_facet_poly(outer, HANDLE, [
			_round_rect(Rect2(hx + 4, -164, 22, 118), 12.0),
			_round_rect(Rect2(hx + 50, -164, 16, 118), 10.0),
		], [HANDLE_LIGHT, HANDLE_DARK], OUTLINE_W)
		var hole := _round_rect(Rect2(hx + 22, -146, 26, 82), 12.0)
		draw_colored_polygon(hole, INK)


## First-person hands like the mockup: each hand is one flat-shaded piece that
## continues the forearm, rising diagonally from the bottom corner. The fingers,
## together, slip into the lower part of the D's slot; the thumb is the little step
## on the top edge. The sleeve covers the lower forearm.
func _draw_hands(off: float) -> void:
	for side in [-1.0, 1.0]:
		var s: float = side
		var tip := Vector2(s * 258.0 + off, -90.0)   # fingertips, inside the slot
		var at := func(dx: float, dy: float) -> Vector2: return tip + Vector2(dx * s * 1.1, dy * 1.35)   # chunky, like the mockup
		# Silhouette: fingertips -> thumb step -> back of the hand -> forearm -> wrist.
		var p_tip_top: Vector2 = at.call(0.0, -22.0)
		var p_thumb_a: Vector2 = at.call(16.0, -22.0)
		var p_thumb_b: Vector2 = at.call(22.0, -31.0)
		var p_thumb_c: Vector2 = at.call(50.0, -31.0)
		var p_back: Vector2 = at.call(124.0, -16.0)
		var p_arm_top: Vector2 = at.call(236.0, 116.0)
		var p_arm_bottom: Vector2 = at.call(122.0, 116.0)
		var p_wrist: Vector2 = at.call(62.0, 24.0)
		var p_tip_bottom: Vector2 = at.call(0.0, 22.0)
		var arm := PackedVector2Array([p_tip_top, p_thumb_a, p_thumb_b, p_thumb_c, p_back, p_arm_top, p_arm_bottom, p_wrist, p_tip_bottom])
		draw_colored_polygon(arm, SKIN)
		# Lit top facet along the back of the hand and the thumb.
		draw_colored_polygon(PackedVector2Array([p_tip_top, p_thumb_a, p_thumb_b, p_thumb_c, p_back, at.call(112.0, -2.0), at.call(8.0, -8.0)]), SKIN_LIGHT)
		# Shaded facet under the hand, toward the wrist.
		draw_colored_polygon(PackedVector2Array([at.call(0.0, 10.0), at.call(60.0, 4.0), at.call(98.0, 60.0), p_wrist, p_tip_bottom]), SKIN_SHADE)
		# Fingers together: two soft creases near the tips.
		draw_line(at.call(4.0, -6.0), at.call(24.0, -7.0), SKIN_SHADE, 3.0, true)
		draw_line(at.call(4.0, 8.0), at.call(22.0, 8.0), SKIN_DEEP, 3.0, true)
		# Sleeve over the lower forearm, with a lighter cuff.
		var c_top: Vector2 = p_back.lerp(p_arm_top, 0.36)
		var c_bottom: Vector2 = p_wrist.lerp(p_arm_bottom, 0.36)
		var sleeve := PackedVector2Array([c_top, p_arm_top + Vector2(s * 20.0, 0), p_arm_bottom + Vector2(-s * 10.0, 0), c_bottom])
		draw_colored_polygon(sleeve, SLEEVE)
		draw_colored_polygon(PackedVector2Array([c_top, c_top.lerp(p_arm_top, 0.14), c_bottom.lerp(p_arm_bottom, 0.14), c_bottom]), SLEEVE_LIGHT)
		_outline(sleeve, OUTLINE_W)
		_outline(arm, OUTLINE_W)


# --- Pile -----------------------------------------------------------------------------

func _pile_x() -> float:
	return _half_w - 360.0


## Lying logs in a pyramid on the right, round ends with rings facing the saw.
func _draw_pile() -> void:
	# 3-2-1 pyramid (decoration); each hit adds a log, first on a 4th spot at the
	# bottom, then a new top row.
	var extra: int = mini(pile, 4)
	var rows: Array[int] = [3 + mini(extra, 1), 2 + int(extra >= 2), 1 + int(extra >= 3), int(extra >= 4)]
	for row in rows.size():
		for k in rows[row]:
			_lying_log(Vector2(_pile_x() + k * 64.0 + row * 32.0, -52.0 - row * 56.0))


func _lying_log(c: Vector2) -> void:
	var r: float = 30.0
	var body := PackedVector2Array([Vector2(c.x, c.y - r), Vector2(c.x + 230, c.y - r), Vector2(c.x + 230, c.y + r), Vector2(c.x, c.y + r)])
	_facet_poly(body, BARK, [
		PackedVector2Array([Vector2(c.x, c.y - r), Vector2(c.x + 230, c.y - r), Vector2(c.x + 230, c.y - r * 0.4), Vector2(c.x, c.y - r * 0.4)]),
		PackedVector2Array([Vector2(c.x, c.y + r * 0.45), Vector2(c.x + 230, c.y + r * 0.45), Vector2(c.x + 230, c.y + r), Vector2(c.x, c.y + r)]),
	], [BARK_LIGHT, BARK_DARK], OUTLINE_W)
	var cap := _circle(c, r)
	draw_colored_polygon(cap, RING)
	draw_colored_polygon(_circle(c, r * 0.72), RING_DARK)
	draw_colored_polygon(_circle(c, r * 0.5), RING)
	draw_colored_polygon(_circle(c, r * 0.26), RING_DARK)
	draw_colored_polygon(_circle(c, r * 0.08), WOOD_DARK)
	_outline(cap, OUTLINE_W)


func _draw_chips() -> void:
	for chip in _chips:
		var s: float = chip["size"]
		var rot: float = chip["rot"]
		var pts := PackedVector2Array()
		for corner in [Vector2(-1, -0.5), Vector2(1, -0.6), Vector2(0.8, 0.5), Vector2(-0.9, 0.6)]:
			pts.append(chip["pos"] + (corner * s).rotated(rot))
		draw_colored_polygon(pts, chip["color"])
		_outline(pts, 2.0)


# --- Helpers ----------------------------------------------------------------------------

## Fill, then lit/shaded facets on top, then the dark outline.
func _facet_poly(points: PackedVector2Array, fill: Color, facets: Array, colors: Array, outline_w: float) -> void:
	draw_colored_polygon(points, fill)
	for i in facets.size():
		draw_colored_polygon(facets[i], colors[i])
	if outline_w > 0.0:
		_outline(points, outline_w)


func _outline(points: PackedVector2Array, width: float) -> void:
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	draw_polyline(closed, INK, width, true)


func _ellipse(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot * 0.15))
	return pts


func _circle(c: Vector2, r: float) -> PackedVector2Array:
	return _ellipse(c, r, r, 0.0, 24)


func _round_rect(r: Rect2, radius_wanted: float) -> PackedVector2Array:
	# Corners must not cross: a radius above half the side makes a twisted polygon.
	var radius: float = minf(radius_wanted, minf(r.size.x, r.size.y) * 0.5 - 0.5)
	var pts := PackedVector2Array()
	var corners: Array[Vector2] = [r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius),
		r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius)]
	var starts: Array[float] = [PI, PI * 1.5, 0.0, PI * 0.5]
	for i in 4:
		for k in 5:
			var a: float = starts[i] + PI * 0.5 * k / 4.0
			pts.append(corners[i] + Vector2(cos(a), sin(a)) * radius)
	return pts
