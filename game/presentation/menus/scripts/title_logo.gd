extends Control
## "VibeLiving" logo: letters laid on a gentle arch, with a chunky extruded shadow,
## thick dark outline, a bevel highlight, a per-letter wave, a shine sweep and
## pulsing yellow sparks (GCD title mockup, with more life). Decorative only.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FONT_FILE: FontFile = preload("res://game/presentation/menus/assets/fonts/fredoka_variable.ttf")
const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/logo_shine.gdshader")

const VIBE_COLOR := Color(1.0, 0.973, 0.925)   # cream white
const LIVING_COLOR := Palette.BRAND_YELLOW      # FFC629
const INK := Palette.OUTLINE                     # 1F192A

@export var first_word: String = "Vibe"
@export var second_word: String = "Living"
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
	_t += delta
	queue_redraw()


## Shine position in 0..1 along the logo, or -1 when no sweep is running (tests).
func get_shine_position() -> float:
	if reduce_motion or shine_period <= 0.0:
		return -1.0
	var cycle: float = fmod(_t, shine_period) / maxf(shine_duration, 0.05)
	return cycle * 1.6 - 0.3 if cycle <= 1.0 else -1.0


func _shine_amount(u: float, shine: float) -> float:
	if shine < 0.0:
		return 0.0
	return clampf(1.0 - absf(u - shine) / shine_width, 0.0, 1.0)


func _layout() -> void:
	_glyphs.clear()
	var x: float = 0.0
	for word_index in 2:
		var word: String = first_word if word_index == 0 else second_word
		var color: Color = VIBE_COLOR if word_index == 0 else LIVING_COLOR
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
	if shine >= 0.0:
		streak_x = (xform * Vector2(size.x * 0.5 - _text_width * 0.5 + shine * _text_width, 0.0)).x
	var mat := material as ShaderMaterial
	mat.set_shader_parameter(&"sweep_x", streak_x)
	mat.set_shader_parameter(&"center_y", (xform * (size * 0.5)).y)
	mat.set_shader_parameter(&"half_width", _text_width * shine_width * 0.5 * xform.get_scale().x)
	_draw_sparks()
	# Three passes so outlines never cover neighbouring fills: extrusion, outline, fill.
	for pass_index in 3:
		for i in _glyphs.size():
			var g: Dictionary = _glyphs[i]
			var u: float = g["center_x"] / _text_width  # 0..1 along the logo
			var theta: float = (u - 0.5) * arc
			var bob: float = 0.0 if reduce_motion else sin(_t * 2.4 - i * 0.55) * wave_height
			var pos := origin + Vector2(radius * sin(theta), radius * (1.0 - cos(theta)) + bob)
			var tilt: float = theta + (0.0 if reduce_motion else sin(_t * 1.7 + i) * 0.015)
			var local := Vector2(-g["width"] * 0.5, 0.0)
			match pass_index:
				0:
					for step in range(int(depth), 0, -2):
						draw_set_transform(pos + Vector2(0, step), tilt)
						draw_char_outline(_font, local, g["char"], font_size, outline_size, INK)
				1:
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
					draw_char(_font, local + Vector2(0, 5), g["char"], font_size, fill.darkened(0.22))
					draw_char(_font, local, g["char"], font_size, fill)
	draw_set_transform(Vector2.ZERO)


func _draw_sparks() -> void:
	# Yellow rays pulsing like in the mockup: one burst above the left end of the
	# logo and one below the right end.
	var pulse: float = 1.0 if reduce_motion else 0.85 + 0.25 * (0.5 + 0.5 * sin(_t * 3.2))
	for side in [-1.0, 1.0]:
		var top: bool = side < 0.0
		var base := Vector2(size.x * 0.5 + side * (_text_width * 0.5 + 10.0), 18.0 if top else size.y - 30.0)
		for k in 3:
			var angle: float = deg_to_rad(-60.0 + k * 30.0)
			var dir := Vector2(side * cos(angle), sin(angle) * (1.0 if top else -1.0))
			draw_line(base + dir * 22.0 * pulse, base + dir * 62.0 * pulse, INK, 16.0)
			draw_line(base + dir * 22.0 * pulse, base + dir * 62.0 * pulse, LIVING_COLOR, 9.0)
