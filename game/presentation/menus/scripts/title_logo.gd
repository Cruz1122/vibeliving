extends Control
## "VibeLiving" wordmark: a clean, near-white word with a single brand-yellow
## accent on "Living". It can still arch, extrude and sweep, but every heavy
## effect is optional and off for the PS5-like start/pause chrome: flat letters,
## no outline, no sparks, no shine. Decorative only.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FONT_FILE: FontFile = preload("res://game/presentation/menus/assets/fonts/fredoka_variable.ttf")
const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/logo_shine.gdshader")

const VIBE_COLOR := Color(0.949, 0.961, 0.98)   # near-white
const LIVING_COLOR := Palette.BRAND_YELLOW      # FFC629, single warm accent
const INK := Palette.OUTLINE                     # 1F192A

@export var first_word: String = "Vibe"
@export var second_word: String = "Living"
@export var first_color: Color = VIBE_COLOR
@export var second_color: Color = LIVING_COLOR
## Draws the yellow ray bursts at both ends.
@export var show_sparks: bool = true
@export var font_size: int = 210
## Total bend of the arch in degrees (0 = straight).
@export var arc_degrees: float = 24.0
@export var outline_size: int = 34
## Depth of the extruded shadow in pixels.
@export var depth: float = 16.0
## Height of the per-letter wave in pixels. # PROVISIONAL (R5: title animation)
@export var wave_height: float = 7.0
## Seconds between shine sweeps. # PROVISIONAL (R5: title animation)
@export var shine_period: float = 2.2
## Seconds one sweep takes to cross the logo. # PROVISIONAL (R5: title animation)
@export var shine_duration: float = 1.0
## Half width of the shine band, as a fraction of the logo width.
@export var shine_width: float = 0.14
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		queue_redraw()

## Returned by get_shine_position() when no sweep is running. The sweep itself
## goes from -0.3 to 1.3 so it also crosses the sparks outside the letters.
const NO_SHINE := -10.0

var _font: FontVariation
var _t: float = 0.0
var _glyphs: Array[Dictionary] = []  # {char, center_x, width, color}
var _text_width: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = FontVariation.new()
	_font.base_font = FONT_FILE
	# Variable font: the "wght" axis goes 300-700 and defaults to 300 (Light).
	_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	var shine_material := ShaderMaterial.new()
	shine_material.shader = SHINE_SHADER
	material = shine_material
	_layout()


func _process(delta: float) -> void:
	if reduce_motion:
		return
	if wave_height <= 0.0 and shine_period <= 0.0 and not show_sparks:
		return  # Fully static wordmark: no per-frame redraw.
	_t += delta
	queue_redraw()


## Shine position along the logo (-0.3..1.3, 0..1 = the letters), or NO_SHINE.
func get_shine_position() -> float:
	if reduce_motion or shine_period <= 0.0:
		return NO_SHINE
	var cycle: float = fmod(_t, shine_period) / maxf(shine_duration, 0.05)
	return cycle * 1.6 - 0.3 if cycle <= 1.0 else NO_SHINE


func _shine_amount(u: float, shine: float) -> float:
	if shine <= NO_SHINE:
		return 0.0
	return clampf(1.0 - absf(u - shine) / shine_width, 0.0, 1.0)


func _layout() -> void:
	_glyphs.clear()
	var x: float = 0.0
	for word_index in 2:
		var word: String = first_word if word_index == 0 else second_word
		var color: Color = first_color if word_index == 0 else second_color
		for ch in word:
			var w: float = _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_glyphs.append({"char": ch, "center_x": x + w * 0.5, "width": w, "color": color})
			x += w
	_text_width = x
	var height: float = _font.get_height(font_size)
	var sag: float = _arc_radius() * (1.0 - cos(deg_to_rad(arc_degrees) * 0.5))
	custom_minimum_size = Vector2(_text_width + outline_size * 2.0, height + sag + depth + outline_size)
	queue_redraw()


func _arc_radius() -> float:
	var arc: float = deg_to_rad(maxf(arc_degrees, 0.01))
	return _text_width / arc


func _draw() -> void:
	if _glyphs.is_empty():
		return
	var radius: float = _arc_radius()
	var arc: float = deg_to_rad(arc_degrees)
	var ascent: float = _font.get_ascent(font_size)
	var origin := Vector2(size.x * 0.5, outline_size * 0.5 + ascent)
	var shine: float = get_shine_position()
	# Streak position in canvas space (the shader works there, see logo_shine.gdshader).
	var xform: Transform2D = get_global_transform()
	var streak_x: float = -100000.0
	if shine > NO_SHINE:
		streak_x = (xform * Vector2(size.x * 0.5 - _text_width * 0.5 + shine * _text_width, 0.0)).x
	var mat := material as ShaderMaterial
	mat.set_shader_parameter(&"sweep_x", streak_x)
	mat.set_shader_parameter(&"center_y", (xform * (size * 0.5)).y)
	mat.set_shader_parameter(&"half_width", _text_width * shine_width * 0.5 * xform.get_scale().x)
	# Three passes so outlines never cover neighbouring fills: extrusion, outline, fill.
	for pass_index in 3:
		if show_sparks:
			_draw_sparks(pass_index, origin, radius, arc, ascent)
		for i in _glyphs.size():
			var g: Dictionary = _glyphs[i]
			var u: float = g["center_x"] / _text_width  # 0..1 along the logo
			var pose: Array = _glyph_pose(i, origin, radius, arc)
			var pos: Vector2 = pose[0]
			var tilt: float = pose[1]
			var local := Vector2(-g["width"] * 0.5, 0.0)
			match pass_index:
				0:
					if depth > 0.0:
						for step in range(int(depth), 0, -2):
							draw_set_transform(pos + Vector2(0, step), tilt)
							draw_char_outline(_font, local, g["char"], font_size, maxi(outline_size, 2), INK)
				1:
					if outline_size > 0:
						draw_set_transform(pos, tilt)
						var glow: float = _shine_amount(u, shine)
						if glow > 0.0:
							# Warm halo around the letters the light is passing over.
							draw_char_outline(_font, local, g["char"], font_size, outline_size + 26, Color(1.0, 0.95, 0.7, 0.45 * glow))
						draw_char_outline(_font, local, g["char"], font_size, outline_size, INK)
				2:
					var fill: Color = g["color"]
					fill = fill.lerp(Color.WHITE, _shine_amount(u, shine) * 0.25)
					draw_set_transform(pos, tilt)
					if depth > 0.0:
						draw_char(_font, local + Vector2(0, 5), g["char"], font_size, fill.darkened(0.22))
					draw_char(_font, local, g["char"], font_size, fill)
	draw_set_transform(Vector2.ZERO)


## [position, tilt] of glyph [param i] on the arch, including the wave. The
## horizontal position is linear, so a straight logo (arc_degrees = 0) still
## lays its letters side by side instead of stacking them.
func _glyph_pose(i: int, origin: Vector2, radius: float, arc: float) -> Array:
	var u: float = _glyphs[i]["center_x"] / _text_width
	var theta: float = (u - 0.5) * arc
	var sag: float = radius * (1.0 - cos(theta)) if arc > 0.0001 else 0.0
	var bob: float = 0.0 if reduce_motion else sin(_t * 2.4 - i * 0.55) * wave_height
	var pos := origin + Vector2((u - 0.5) * _text_width, sag + bob)
	var tilt: float = theta + (0.0 if reduce_motion else sin(_t * 1.7 + i) * 0.015)
	return [pos, tilt]


## Yellow rays (GCD mockup) hugging the logo: a burst at the top-left of the first
## letter and one at the bottom-right of the last letter. They follow the arch and
## the wave and are drawn like the letters: extrusion, thick dark outline, fill
## (the shine shader lights them too).
func _draw_sparks(pass_index: int, origin: Vector2, radius: float, arc: float, ascent: float) -> void:
	draw_set_transform(Vector2.ZERO)  # the letters leave their own transform set
	var pulse: float = 1.0 if reduce_motion else 0.88 + 0.2 * (0.5 + 0.5 * sin(_t * 3.2))
	var ink_width: float = 12.0 + outline_size * 0.3
	var last: int = _glyphs.size() - 1
	for end in 2:
		var index: int = 0 if end == 0 else last
		var pose: Array = _glyph_pose(index, origin, radius, arc)
		var w: float = _glyphs[index]["width"]
		# Top-left of the first letter; at the tip of the last letter's tail ("g").
		var anchor_local := Vector2(-w * 0.46, -ascent * 0.74) if end == 0 else Vector2(w * 0.46, _font.get_descent(font_size) * 0.8)
		var base: Vector2 = pose[0] + anchor_local.rotated(pose[1])
		var side: float = -1.0 if end == 0 else 1.0
		for k in 3:
			var angle: float = deg_to_rad(-62.0 + k * 31.0)
			var dir := Vector2(side * cos(angle), sin(angle) * (1.0 if end == 0 else -1.0)).rotated(pose[1])
			var a: Vector2 = base + dir * 32.0 * pulse
			var b: Vector2 = base + dir * 72.0 * pulse
			match pass_index:
				0:
					for step in range(int(depth * 0.6), 0, -2):
						_capsule(a + Vector2(0, step), b + Vector2(0, step), ink_width, INK)
				1:
					_capsule(a, b, ink_width, INK)
				2:
					_capsule(a + Vector2(0, 2.5), b + Vector2(0, 2.5), 12.0, LIVING_COLOR.darkened(0.22))
					_capsule(a, b, 12.0, LIVING_COLOR)


## Thick line with round ends.
func _capsule(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	draw_line(a, b, color, width, true)
	draw_circle(a, width * 0.5, color)
	draw_circle(b, width * 0.5, color)
