extends RefCounted
## Identity of the five WasteStation cartridges (#188, R4).
##
## One place holds what makes each cabinet different: palette, typography recipe,
## frame and layout ids, satirical credits and the primitives of its catalog icon.
## The catalog, the per-game menu and the in-game HUD read this file, and the
## headless tests assert that the five identities never collapse into the same
## template with swapped colors.
##
## Typography uses the two fonts already shipped by the project. Distinctness comes
## from family + spacing + weight + case, not from a per-game font download:
## fredoka (rounded, warm), jersey10 (scoreboard), spaced fredoka (airy) and a
## heavy, tight fredoka (foggy fable).
##
## Public API: `docs/contracts/presentation_hud.md` (WasteStation section).

const FREDOKA: FontFile = preload("res://game/presentation/menus/assets/fonts/fredoka_variable.ttf")
const JERSEY: FontFile = preload("res://game/presentation/sawing/assets/fonts/jersey10_regular.ttf")

const COUNT: int = 5
const TITLES: Array[String] = ["Taco Express", "Pulso Verde", "Órbita Neón", "Paso de Niebla", "Infernal Resources"]
const KICKERS: Array[String] = ["LÍNEA 3 · RUNNER 3D", "ARENA ISO 3D", "PLATAFORMAS 3D", "AVENTURA DE NIEBLA", "FPS CORPORATIVO"]
const HINTS: Array[String] = [
	"A/D o ←/→: carril · Espacio: saltar · S/↓: deslizar · R: reiniciar",
	"WASD: mover · Clic: cortar · Espacio: impulso · Pisa la reliquia",
	"WASD: rodar · Espacio: salto/doble · Mayús: dash · R: reiniciar",
	"WASD: avanzar · La linterna guía · R: reiniciar",
	"WASD: mover · ratón: mirar · Espacio: saltar · clic: disparar · clic der.: usar · 1/2 · R",
]

## One-line cabinet tagline for the menu. The satire lives in the credits.
const TAGLINES: Array[String] = [
	"Lunes, 7:58. La línea 3 no espera a nadie.",
	"Cinco arenas. Una espada. El clic es tu ritual.",
	"Cinco saltos para convertirte en hada.",
	"La luz está al final. O eso dicen.",
	"El infierno también tiene departamento de bienestar.",
]

## Short, light satire. Three lines per cabinet, no forced joke density.
const CREDITS := [
	[
		"Un taco con piernas, prisa y un contrato temporal. La línea 3 no espera a nadie.",
		"Ningún taco fue rebanado durante el rodaje. Varios bugs, sí, y todos firmaron su renuncia.",
		"Inspirado en la meritocracia: siempre hay alguien más rápido con más salsa.",
	],
	[
		"El único lugar donde tu espada sí corta y nadie pide una reunión para revisarlo.",
		"El mago se jubiló. Ahora el espadachín ataca con clic, como mandan los dioses del input.",
		"Cinco arenas temáticas, un jefe por oleada y cero juntas de alineación.",
	],
	[
		"Un orbe con plan de carrera: empezó como núcleo y terminó como hada.",
		"Las alas no son un beneficio. Son una promesa de más responsabilidad.",
		"El portal no lleva a otra dimensión: lleva a la siguiente evaluación de desempeño.",
	],
	[
		"La niebla no oculta monstruos. Solo oculta el organigrama.",
		"Una madre, una niña y siete sombras con objetivos trimestrales.",
		"La linterna funciona. La dirección estratégica, según los testigos, no tanto.",
	],
	[
		"Dirección creativa: Comité de Sinergia (sin agenda). El infierno tiene departamento de bienestar.",
		"Diseño de niveles: Recursos Humanos, sin supervisión.",
		"Ningún demonio fue sindicalizado en esta producción.",
	],
]

## `type_id` is the typography recipe, `frame` and `layout` are drawn differently
## by every screen (catalog, menu, HUD). Tests compare all five ids.
const STYLES: Array[Dictionary] = [
	{
		"id": &"taco_carnival",
		"type_id": &"fredoka_heavy_warm",
		"frame": &"awning",
		"layout": &"left_column",
		"hud_layout": &"ticket",
		"accent": Color(0.949, 0.663, 0.306),
		"accent2": Color(0.851, 0.227, 0.169),
		"bg": Color(0.149, 0.09, 0.063),
		"bg2": Color(0.271, 0.145, 0.09),
		"panel": Color(0.239, 0.129, 0.075, 0.94),
		"ink": Color(0.106, 0.063, 0.047),
		"text": Color(1.0, 0.945, 0.808),
		"muted": Color(0.898, 0.765, 0.588),
		"glow": Color(1.0, 0.804, 0.373),
		"title_size": 66,
		"body_size": 24,
		"tracking": 0,
		"uppercase": false,
		"embolden": 0.62,
	},
	{
		"id": &"pulse_arena",
		"type_id": &"jersey_mono_neon",
		"frame": &"brackets",
		"layout": &"center_stack",
		"hud_layout": &"command_bar",
		"accent": Color(0.42, 1.0, 0.561),
		"accent2": Color(1.0, 0.824, 0.29),
		"bg": Color(0.027, 0.075, 0.047),
		"bg2": Color(0.039, 0.145, 0.086),
		"panel": Color(0.02, 0.063, 0.039, 0.94),
		"ink": Color(0.008, 0.031, 0.016),
		"text": Color(0.816, 1.0, 0.855),
		"muted": Color(0.51, 0.788, 0.588),
		"glow": Color(0.42, 1.0, 0.561),
		"title_size": 76,
		"body_size": 26,
		"tracking": 3,
		"uppercase": true,
		"embolden": 0.0,
	},
	{
		"id": &"orbit_cosmos",
		"type_id": &"fredoka_airy_spaced",
		"frame": &"orbits",
		"layout": &"right_column",
		"hud_layout": &"corner_hud",
		"accent": Color(0.373, 0.847, 1.0),
		"accent2": Color(1.0, 0.435, 0.847),
		"bg": Color(0.043, 0.063, 0.188),
		"bg2": Color(0.114, 0.075, 0.278),
		"panel": Color(0.055, 0.075, 0.216, 0.9),
		"ink": Color(0.024, 0.031, 0.11),
		"text": Color(0.918, 0.957, 1.0),
		"muted": Color(0.663, 0.753, 0.918),
		"glow": Color(0.373, 0.847, 1.0),
		"title_size": 50,
		"body_size": 22,
		"tracking": 10,
		"uppercase": true,
		"embolden": 0.0,
	},
	{
		"id": &"fog_fable",
		"type_id": &"fredoka_heavy_tight",
		"frame": &"fog",
		"layout": &"bottom_row",
		"hud_layout": &"fog_bar",
		"accent": Color(0.792, 0.855, 0.82),
		"accent2": Color(0.957, 0.769, 0.416),
		"bg": Color(0.043, 0.067, 0.071),
		"bg2": Color(0.196, 0.247, 0.231),
		"panel": Color(0.055, 0.086, 0.09, 0.92),
		"ink": Color(0.016, 0.027, 0.031),
		"text": Color(0.847, 0.898, 0.871),
		"muted": Color(0.588, 0.667, 0.635),
		"glow": Color(0.957, 0.769, 0.416),
		"title_size": 54,
		"body_size": 23,
		"tracking": 5,
		"uppercase": false,
		"embolden": 0.34,
	},
	{
		"id": &"doom_corporate",
		"type_id": &"jersey_hell_condensed",
		"frame": &"hazard",
		"layout": &"hazard_row",
		"hud_layout": &"hell_bar",
		"accent": Color(1.0, 0.706, 0.235),
		"accent2": Color(0.878, 0.278, 0.184),
		"bg": Color(0.043, 0.027, 0.063),
		"bg2": Color(0.086, 0.063, 0.11),
		"panel": Color(0.086, 0.063, 0.11, 0.94),
		"ink": Color(0.043, 0.027, 0.063),
		"text": Color(0.965, 0.937, 0.875),
		"muted": Color(0.616, 0.561, 0.533),
		"glow": Color(0.878, 0.278, 0.184),
		"title_size": 68,
		"body_size": 24,
		"tracking": 1,
		"uppercase": true,
		"embolden": 0.0,
	},
]

## Fredoka weight of the `reading` role (credits paragraphs). Jersey ignores it.
const READING_WEIGHTS: Array[int] = [600, 500, 450, 500, 500]

static var _font_cache: Dictionary = {}


## WCAG 2.x contrast ratio between two opaque colors (1.0 to 21.0). The credits
## tests use it to keep body text at AA (4.5:1) on each cabinet's own panel.
static func contrast_ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(color: Color) -> float:
	var channels: Array[float] = []
	for c: float in [color.r, color.g, color.b]:
		channels.append(c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


static func count() -> int:
	return COUNT


static func title(index: int) -> String:
	return TITLES[clampi(index, 0, COUNT - 1)]


static func kicker(index: int) -> String:
	return KICKERS[clampi(index, 0, COUNT - 1)]


static func hint(index: int) -> String:
	return HINTS[clampi(index, 0, COUNT - 1)]


static func tagline(index: int) -> String:
	return TAGLINES[clampi(index, 0, COUNT - 1)]


static func credits(index: int) -> PackedStringArray:
	return PackedStringArray(CREDITS[clampi(index, 0, COUNT - 1)])


static func credits_text(index: int) -> String:
	return "\n".join(PackedStringArray(CREDITS[clampi(index, 0, COUNT - 1)]))


static func style(index: int) -> Dictionary:
	return STYLES[clampi(index, 0, COUNT - 1)]


## Uses the recipe of `index`: family, tracking and weight. Size is the caller's.
static func font(index: int, role: StringName = &"body") -> Font:
	var key := "%d:%s" % [clampi(index, 0, COUNT - 1), role]
	if _font_cache.has(key):
		return _font_cache[key]
	var style_data: Dictionary = STYLES[clampi(index, 0, COUNT - 1)]
	var variation := FontVariation.new()
	var is_jersey := String(style_data.type_id).begins_with("jersey")
	variation.base_font = JERSEY if is_jersey else FREDOKA
	# Titles can breathe; body text and HUD score lines keep a smaller, readable
	# tracking. The live score uses this role: the wide synthwave tracking of
	# Órbita Neón clipped its long status line on a 960x540 screen.
	var spacing_glyph := mini(int(style_data.tracking), 4)
	if role == &"title":
		spacing_glyph = int(style_data.tracking)
	elif role == &"reading":
		# Long paragraphs (credits): the display tracking and the faux-bold made
		# the Taco ticket a smudge and Órbita's light weight a hairline.
		spacing_glyph = mini(int(style_data.tracking), 1)
	variation.spacing_glyph = spacing_glyph
	variation.variation_embolden = 0.0 if role == &"reading" else float(style_data.embolden)
	if not is_jersey:
		# The variable Fredoka file loads as Light (300). Heavy cabinets ask for the
		# real weight, not only an embolden post-process. Tag "wght" = 2003265652.
		var weight := 300 if index == 2 else (700 if index == 0 else 600)
		if role == &"reading":
			weight = READING_WEIGHTS[clampi(index, 0, COUNT - 1)]
		variation.variation_opentype = {2003265652: weight}
	if role == &"title":
		variation.spacing_glyph += 2 if index == 0 else 0
	_font_cache[key] = variation
	return variation


## A label with the cabinet recipe applied. `scale` lets the caller scale the
## design size with the viewport.
static func style_label(label: Label, index: int, size: int, role: StringName, color: Color) -> void:
	var data: Dictionary = style(index)
	label.add_theme_font_override(&"font", font(index, role))
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", data.ink)
	label.add_theme_constant_override(&"outline_size", 3 if index == 2 else 5)
	label.add_theme_constant_override(&"line_spacing", 10 if index == 0 else (4 if index == 1 else 8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func styled_title(index: int) -> String:
	return title(index).to_upper() if bool(style(index).uppercase) else title(index)


# --- Catalog icon primitives -------------------------------------------------------
# Icons are 200x120 illustrations built from these primitives. The catalog renders
# them and the tests inspect them, so a "colored circle" can never sneak back in:
# every icon has 20+ parts of at least four kinds.

static func icon_parts(index: int) -> Array[Dictionary]:
	match clampi(index, 0, COUNT - 1):
		0:
			return _taco_icon()
		1:
			return _pulse_icon()
		2:
			return _orbit_icon()
		3:
			return _fog_icon()
		_:
			return _doom_icon()


static func _poly(points: Array[Vector2], color: Color) -> Dictionary:
	return {"kind": &"poly", "points": points, "color": color}


static func _line(points: Array[Vector2], color: Color, width: float = 3.0) -> Dictionary:
	return {"kind": &"line", "points": points, "color": color, "width": width}


static func _rect(rect: Rect2, color: Color, filled: bool = true, width: float = 1.0) -> Dictionary:
	return {"kind": &"rect", "rect": rect, "color": color, "filled": filled, "width": width}


static func _circle(center: Vector2, radius: float, color: Color, filled: bool = true, width: float = 2.0) -> Dictionary:
	return {"kind": &"circle", "center": center, "radius": radius, "color": color, "filled": filled, "width": width}


static func _arc(center: Vector2, radius: float, start: float, end: float, color: Color, width: float = 2.0) -> Dictionary:
	return {"kind": &"arc", "center": center, "radius": radius, "start": start, "end": end, "color": color, "width": width}


## Taco Runner: a running taco with salsa, lettuce, arms, legs and speed lines.
static func _taco_icon() -> Array[Dictionary]:
	var shell := Color(0.949, 0.663, 0.306)
	var shell_dark := Color(0.804, 0.49, 0.196)
	var shell_light := Color(1.0, 0.808, 0.463)
	var red := Color(0.851, 0.227, 0.169)
	var green := Color(0.361, 0.718, 0.322)
	var cheese := Color(1.0, 0.851, 0.31)
	var ink := Color(0.149, 0.086, 0.063)
	var cream := Color(1.0, 0.945, 0.808)
	var parts: Array[Dictionary] = [
		_line([Vector2(4, 46), Vector2(38, 40)], cream.lerp(red, 0.25), 4.0),
		_line([Vector2(0, 62), Vector2(30, 58)], cream.lerp(red, 0.35), 3.0),
		_line([Vector2(7, 78), Vector2(31, 76)], cream.lerp(red, 0.45), 3.0),
		_poly(_ellipse(Vector2(98, 108), 70, 7), Color(ink, 0.4)),
		_rect(Rect2(20, 103, 32, 5), shell_dark),
		_rect(Rect2(64, 103, 32, 5), shell_dark),
		_rect(Rect2(154, 103, 28, 5), shell_dark),
		# Shell: a convex dome plus two lower bands (concave fills are not guaranteed).
		_poly([Vector2(52, 94), Vector2(52, 74), Vector2(60, 54), Vector2(76, 40),
			Vector2(100, 34), Vector2(124, 40), Vector2(140, 54), Vector2(148, 74),
			Vector2(148, 94)], shell),
		_poly([Vector2(52, 94), Vector2(100, 94), Vector2(100, 79), Vector2(60, 83)], shell_dark),
		_poly([Vector2(100, 94), Vector2(148, 94), Vector2(140, 83), Vector2(100, 79)], shell_dark),
		_line([Vector2(52, 74), Vector2(60, 54), Vector2(76, 40), Vector2(100, 34),
			Vector2(124, 40), Vector2(140, 54), Vector2(148, 74)], shell_light, 4.0),
		_line([Vector2(52, 94), Vector2(148, 94)], shell_light, 3.0),
		# Lettuce leaves: separate convex triangles instead of one concave zigzag.
		_poly([Vector2(60, 64), Vector2(70, 50), Vector2(72, 66)], green),
		_poly([Vector2(72, 66), Vector2(82, 50), Vector2(86, 68)], green.lightened(0.05)),
		_poly([Vector2(86, 68), Vector2(96, 48), Vector2(100, 66)], green.darkened(0.05)),
		_poly([Vector2(100, 66), Vector2(110, 50), Vector2(114, 68)], green),
		_poly([Vector2(114, 68), Vector2(124, 50), Vector2(128, 66)], green.lightened(0.05)),
		_poly([Vector2(128, 66), Vector2(138, 52), Vector2(140, 68)], green.darkened(0.05)),
		_poly([Vector2(74, 61), Vector2(84, 55), Vector2(94, 64), Vector2(86, 72), Vector2(76, 69)], red),
		_poly([Vector2(106, 60), Vector2(117, 54), Vector2(127, 63), Vector2(118, 71), Vector2(108, 68)], red.lightened(0.08)),
		_poly([Vector2(84, 68), Vector2(93, 66), Vector2(96, 76), Vector2(87, 78)], cheese),
		_poly([Vector2(108, 67), Vector2(117, 65), Vector2(120, 75), Vector2(111, 77)], cheese),
		_circle(Vector2(86, 77), 7.0, cream),
		_circle(Vector2(114, 77), 7.0, cream),
		_circle(Vector2(88, 78), 3.0, ink),
		_circle(Vector2(116, 78), 3.0, ink),
		_circle(Vector2(87, 76), 1.0, Color.WHITE),
		_circle(Vector2(115, 76), 1.0, Color.WHITE),
		_line([Vector2(93, 87), Vector2(100, 91), Vector2(107, 87)], ink, 3.0),
		# Arms and running legs.
		_line([Vector2(58, 80), Vector2(42, 88), Vector2(34, 80)], shell_dark, 5.0),
		_line([Vector2(142, 80), Vector2(158, 74), Vector2(166, 64)], shell_dark, 5.0),
		_circle(Vector2(33, 79), 4.0, red),
		_circle(Vector2(167, 63), 4.0, red),
		_line([Vector2(88, 93), Vector2(78, 103)], ink, 6.0),
		_line([Vector2(112, 93), Vector2(123, 100), Vector2(132, 106)], ink, 6.0),
		_rect(Rect2(68, 101, 18, 7), red),
		_rect(Rect2(128, 103, 20, 7), red),
		# Sparks and a star.
		_poly(_star(Vector2(171, 28), 10, 4), cheese),
		_poly(_star(Vector2(153, 44), 5, 4), cream),
		_line([Vector2(24, 30), Vector2(38, 26)], red, 3.0),
		# Three-lane road marks under the running legs.
		_line([Vector2(8, 112), Vector2(44, 112)], cream.lerp(red, 0.2), 3.0),
		_line([Vector2(56, 112), Vector2(92, 112)], cream.lerp(red, 0.35), 3.0),
		_line([Vector2(104, 112), Vector2(140, 112)], cream.lerp(red, 0.5), 3.0),
		_line([Vector2(152, 112), Vector2(188, 112)], cream.lerp(red, 0.65), 3.0),
	]
	return parts


## Pulso Verde: isometric arena, swordsman, themed foes and a boss silhouette.
static func _pulse_icon() -> Array[Dictionary]:
	var floor_dark := Color(0.043, 0.157, 0.09)
	var neon := Color(0.42, 1.0, 0.561)
	var mint := Color(0.816, 1.0, 0.855)
	var steel := Color(0.78, 0.86, 0.82)
	var red := Color(1.0, 0.361, 0.361)
	var lava := Color(1.0, 0.42, 0.18)
	var parts: Array[Dictionary] = [
		_poly([Vector2(100, 14), Vector2(188, 54), Vector2(100, 94), Vector2(12, 54)], floor_dark),
		_line([Vector2(100, 14), Vector2(188, 54), Vector2(100, 94), Vector2(12, 54), Vector2(100, 14)], neon, 2.0),
		_line([Vector2(100, 23), Vector2(170, 54), Vector2(100, 85), Vector2(30, 54), Vector2(100, 23)], Color(neon, 0.5), 1.0),
		_line([Vector2(30, 54), Vector2(170, 54)], Color(neon, 0.28), 1.0),
		_line([Vector2(56, 34), Vector2(144, 74)], Color(neon, 0.28), 1.0),
		_line([Vector2(56, 74), Vector2(144, 34)], Color(neon, 0.28), 1.0),
		_line([Vector2(100, 14), Vector2(100, 94)], Color(neon, 0.28), 1.0),
		_circle(Vector2(100, 54), 14.0, Color(neon, 0.35), false, 2.0),
		_circle(Vector2(100, 54), 27.0, Color(neon, 0.24), false, 2.0),
		_circle(Vector2(100, 54), 40.0, Color(neon, 0.16), false, 2.0),
		# Hero: cape, body, head, sword.
		_poly([Vector2(100, 30), Vector2(116, 50), Vector2(108, 68), Vector2(92, 68), Vector2(84, 50)], Color(0.42, 0.769, 0.42)),
		_poly([Vector2(86, 40), Vector2(70, 52), Vector2(76, 64), Vector2(90, 54)], Color(0.29, 0.608, 0.31)),
		_circle(Vector2(100, 26), 8.0, mint),
		_line([Vector2(118, 42), Vector2(148, 22)], steel, 3.0),
		_poly([Vector2(146, 16), Vector2(156, 22), Vector2(148, 30), Vector2(140, 22)], steel),
		# Enemies and lava boss hint.
		_poly([Vector2(54, 52), Vector2(62, 46), Vector2(70, 52), Vector2(62, 60)], red),
		_poly([Vector2(134, 46), Vector2(144, 40), Vector2(152, 47), Vector2(143, 55)], red.darkened(0.1)),
		_poly([Vector2(90, 82), Vector2(99, 76), Vector2(108, 83), Vector2(99, 90)], lava),
		_circle(Vector2(62, 52), 1.5, Color.WHITE),
		_circle(Vector2(143, 47), 1.5, Color.WHITE),
		_circle(Vector2(99, 83), 1.5, Color.WHITE),
		# Banner and health pips.
		_poly([Vector2(20, 6), Vector2(180, 6), Vector2(174, 18), Vector2(26, 18)], Color(neon, 0.22)),
		_line([Vector2(24, 12), Vector2(176, 12)], neon, 1.0),
		_rect(Rect2(16, 100, 16, 6), neon),
		_rect(Rect2(36, 100, 16, 6), neon),
		_rect(Rect2(56, 100, 16, 6), Color(neon, 0.5)),
		_rect(Rect2(76, 100, 16, 6), Color(neon, 0.25)),
		_line([Vector2(158, 104), Vector2(188, 104)], steel, 2.0),
	]
	return parts


## Órbita Neón: planet, orb-to-fairy, trail, portal and stars.
static func _orbit_icon() -> Array[Dictionary]:
	var cyan := Color(0.373, 0.847, 1.0)
	var magenta := Color(1.0, 0.435, 0.847)
	var star := Color(0.918, 0.957, 1.0)
	var violet := Color(0.353, 0.263, 0.678)
	var parts: Array[Dictionary] = [
		_circle(Vector2(24, 20), 1.4, star),
		_circle(Vector2(52, 10), 1.0, Color(star, 0.7)),
		_circle(Vector2(88, 24), 1.6, star),
		_circle(Vector2(176, 18), 1.2, star),
		_circle(Vector2(190, 48), 1.8, star),
		_circle(Vector2(162, 8), 1.0, Color(star, 0.75)),
		_circle(Vector2(14, 82), 1.2, Color(star, 0.65)),
		_line([Vector2(112, 12), Vector2(128, 6)], Color(star, 0.4), 1.0),
		_line([Vector2(186, 88), Vector2(194, 80)], Color(star, 0.4), 1.0),
		# Planet with ring.
		_circle(Vector2(152, 84), 25.0, violet),
		_arc(Vector2(152, 84), 25.0, -2.6, -0.8, Color(cyan, 0.55), 2.0),
		_arc(Vector2(152, 84), 38.0, -2.9, -0.5, Color(cyan, 0.7), 2.0),
		_arc(Vector2(152, 84), 38.0, 0.25, 2.35, Color(magenta, 0.6), 2.0),
		_circle(Vector2(144, 76), 6.0, Color(cyan, 0.22)),
		# Portal.
		_arc(Vector2(100, 48), 13.0, 0.0, TAU, Color(magenta, 0.85), 2.0),
		_arc(Vector2(100, 48), 19.0, 0.0, TAU, Color(cyan, 0.45), 1.0),
		# Fairy orb: core, wings, trail.
		_circle(Vector2(78, 60), 9.0, star),
		_circle(Vector2(78, 60), 14.0, Color(cyan, 0.25)),
		_poly([Vector2(82, 54), Vector2(96, 40), Vector2(95, 54)], Color(cyan, 0.65)),
		_poly([Vector2(82, 54), Vector2(95, 54), Vector2(100, 66), Vector2(86, 64)], Color(cyan, 0.5)),
		_poly([Vector2(74, 54), Vector2(60, 40), Vector2(61, 54)], Color(magenta, 0.6)),
		_poly([Vector2(74, 54), Vector2(61, 54), Vector2(56, 66), Vector2(70, 64)], Color(magenta, 0.45)),
		_circle(Vector2(64, 70), 6.0, Color(cyan, 0.5)),
		_circle(Vector2(52, 76), 4.0, Color(cyan, 0.35)),
		_circle(Vector2(43, 80), 2.5, Color(cyan, 0.25)),
		# Platforms.
		_rect(Rect2(24, 100, 40, 5), Color(cyan, 0.75)),
		_rect(Rect2(78, 92, 34, 5), Color(magenta, 0.55)),
		_rect(Rect2(124, 104, 28, 5), Color(cyan, 0.45)),
		# Constellation.
		_line([Vector2(20, 44), Vector2(34, 36), Vector2(46, 44), Vector2(38, 56)], Color(star, 0.55), 1.0),
		_circle(Vector2(20, 44), 1.5, star),
		_circle(Vector2(34, 36), 1.5, star),
		_circle(Vector2(46, 44), 1.5, star),
		_circle(Vector2(38, 56), 1.5, star),
	]
	return parts


## Paso de Niebla: moon, fog banks, forest, lantern and the two walkers.
static func _fog_icon() -> Array[Dictionary]:
	var night := Color(0.043, 0.067, 0.071)
	var fog := Color(0.792, 0.855, 0.82)
	var moss := Color(0.373, 0.482, 0.424)
	var bark := Color(0.075, 0.11, 0.106)
	var amber := Color(0.957, 0.769, 0.416)
	var cream := Color(0.898, 0.937, 0.918)
	var parts: Array[Dictionary] = [
		_circle(Vector2(166, 26), 13.0, Color(cream, 0.82)),
		_circle(Vector2(172, 23), 12.0, night),
		_circle(Vector2(166, 26), 19.0, Color(cream, 0.08)),
		# Three trees: trunk polygons and branch lines.
		_poly([Vector2(18, 96), Vector2(22, 42), Vector2(28, 42), Vector2(30, 96)], bark),
		_line([Vector2(24, 62), Vector2(8, 48)], bark, 3.0),
		_line([Vector2(24, 72), Vector2(40, 56)], bark, 3.0),
		_line([Vector2(10, 48), Vector2(4, 40)], bark, 2.0),
		_poly([Vector2(180, 98), Vector2(184, 50), Vector2(190, 50), Vector2(193, 98)], bark),
		_line([Vector2(186, 66), Vector2(172, 54)], bark, 3.0),
		_line([Vector2(187, 76), Vector2(198, 62)], bark, 3.0),
		_poly([Vector2(58, 94), Vector2(61, 62), Vector2(65, 62), Vector2(67, 94)], Color(bark, 0.8)),
		# Path and fog banks.
		_poly([Vector2(42, 112), Vector2(158, 112), Vector2(118, 82), Vector2(84, 82)], Color(0.157, 0.204, 0.192)),
		_poly([Vector2(84, 82), Vector2(118, 82), Vector2(110, 74), Vector2(92, 74)], Color(0.224, 0.286, 0.271)),
		_poly(_ellipse(Vector2(100, 88), 92, 10), Color(fog, 0.10)),
		_poly(_ellipse(Vector2(70, 76), 68, 8), Color(fog, 0.13)),
		_poly(_ellipse(Vector2(142, 70), 58, 7), Color(fog, 0.10)),
		_poly(_ellipse(Vector2(104, 100), 84, 8), Color(fog, 0.12)),
		# Lantern with glow and light cone.
		_line([Vector2(136, 108), Vector2(136, 66)], bark, 4.0),
		_line([Vector2(136, 68), Vector2(146, 68)], bark, 3.0),
		_rect(Rect2(142, 68, 9, 12), amber),
		_circle(Vector2(146, 74), 15.0, Color(amber, 0.12)),
		_circle(Vector2(146, 74), 8.0, Color(amber, 0.22)),
		_poly([Vector2(142, 80), Vector2(151, 80), Vector2(160, 104), Vector2(131, 104)], Color(amber, 0.07)),
		# Mother and child.
		_poly([Vector2(92, 88), Vector2(96, 66), Vector2(104, 66), Vector2(108, 88), Vector2(103, 106), Vector2(96, 106)], Color(0.075, 0.11, 0.106)),
		_circle(Vector2(100, 61), 7.0, Color(0.09, 0.13, 0.125)),
		_poly([Vector2(84, 72), Vector2(90, 62), Vector2(94, 74), Vector2(90, 100), Vector2(82, 100)], Color(0.09, 0.13, 0.125)),
		_circle(Vector2(88, 59), 5.0, Color(0.09, 0.13, 0.125)),
		_poly([Vector2(84, 100), Vector2(90, 100), Vector2(92, 112), Vector2(86, 112)], bark),
		_poly([Vector2(101, 106), Vector2(106, 106), Vector2(108, 112), Vector2(102, 112)], bark),
		_line([Vector2(92, 76), Vector2(85, 84)], Color(0.09, 0.13, 0.125), 3.0),
		_line([Vector2(104, 76), Vector2(112, 84)], Color(0.09, 0.13, 0.125), 3.0),
		# Long shadows and grass.
		_poly([Vector2(66, 112), Vector2(88, 112), Vector2(78, 107), Vector2(62, 108)], Color(0.02, 0.031, 0.031, 0.5)),
		_poly([Vector2(112, 112), Vector2(134, 112), Vector2(124, 107), Vector2(108, 108)], Color(0.02, 0.031, 0.031, 0.5)),
		_line([Vector2(30, 112), Vector2(34, 104)], moss, 1.0),
		_line([Vector2(40, 112), Vector2(42, 106)], moss, 1.0),
		_line([Vector2(52, 112), Vector2(56, 105)], moss, 1.0),
		_line([Vector2(148, 112), Vector2(151, 105)], moss, 1.0),
		_line([Vector2(158, 112), Vector2(163, 106)], moss, 1.0),
	]
	return parts


## Infernal Resources: a horned CRT with a corporate smile, lanyard and pitchfork.
static func _doom_icon() -> Array[Dictionary]:
	var ink := Color(0.043, 0.027, 0.063)
	var shell := Color(0.141, 0.106, 0.161)
	var border := Color(0.42, 0.357, 0.408)
	var screen := Color(0.063, 0.114, 0.11)
	var amber := Color(1.0, 0.706, 0.235)
	var red := Color(0.878, 0.278, 0.184)
	var cream := Color(0.965, 0.937, 0.875)
	var parts: Array[Dictionary] = [
		_circle(Vector2(100, 58), 46.0, Color(red, 0.10), false, 2.0),
		_circle(Vector2(100, 58), 38.0, Color(amber, 0.16), false, 1.0),
		# Lanyard and badge.
		_line([Vector2(92, 100), Vector2(92, 116)], red, 2.0),
		_line([Vector2(108, 100), Vector2(108, 116)], red, 2.0),
		_rect(Rect2(84, 112, 32, 8), amber),
		_line([Vector2(90, 116), Vector2(110, 116)], ink, 1.0),
		_rect(Rect2(64, 118, 72, 4), ink),
		# CRT shell with horns, screen and face.
		_rect(Rect2(56, 34, 88, 72), shell),
		_rect(Rect2(56, 34, 88, 72), border, false, 2.0),
		_rect(Rect2(62, 40, 76, 58), screen),
		_poly([Vector2(60, 36), Vector2(30, 12), Vector2(52, 52)], red),
		_poly([Vector2(140, 36), Vector2(170, 12), Vector2(148, 52)], red),
		_rect(Rect2(74, 54, 14, 4), amber),
		_rect(Rect2(112, 54, 14, 4), amber),
		_rect(Rect2(78, 58, 6, 3), cream),
		_rect(Rect2(116, 58, 6, 3), cream),
		_rect(Rect2(80, 70, 5, 5), cream),
		_rect(Rect2(88, 70, 5, 5), cream),
		_rect(Rect2(96, 70, 5, 5), cream),
		_rect(Rect2(104, 70, 5, 5), cream),
		_rect(Rect2(112, 70, 5, 5), cream),
		_rect(Rect2(97, 78, 6, 14), amber),
		_poly([Vector2(97, 84), Vector2(88, 92), Vector2(97, 90)], red),
		_poly([Vector2(103, 84), Vector2(112, 92), Vector2(103, 90)], red),
		_line([Vector2(62, 44), Vector2(138, 44)], Color(cream, 0.10), 1.0),
		_line([Vector2(62, 56), Vector2(138, 56)], Color(cream, 0.08), 1.0),
		_line([Vector2(62, 88), Vector2(138, 88)], Color(cream, 0.08), 1.0),
		_rect(Rect2(58, 30, 34, 9), red),
		_line([Vector2(62, 34), Vector2(88, 34)], ink, 1.0),
		# Hazard chevrons and a pitchfork.
		_poly([Vector2(4, 116), Vector2(14, 116), Vector2(10, 120), Vector2(0, 120)], amber),
		_poly([Vector2(16, 116), Vector2(26, 116), Vector2(22, 120), Vector2(12, 120)], ink),
		_poly([Vector2(28, 116), Vector2(38, 116), Vector2(34, 120), Vector2(24, 120)], amber),
		_poly([Vector2(40, 116), Vector2(50, 116), Vector2(46, 120), Vector2(36, 120)], ink),
		_line([Vector2(22, 34), Vector2(22, 92)], border, 3.0),
		_line([Vector2(14, 34), Vector2(30, 34)], border, 2.0),
		_line([Vector2(14, 34), Vector2(14, 26)], border, 2.0),
		_line([Vector2(22, 34), Vector2(22, 24)], border, 2.0),
		_line([Vector2(30, 34), Vector2(30, 26)], border, 2.0),
	]
	return parts


static func _ellipse(center: Vector2, radius_x: float, radius_y: float, points: int = 20) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in points:
		var angle := TAU * float(i) / float(points)
		result.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return result


static func _star(center: Vector2, radius: float, points: int = 4) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in points * 2:
		var angle := -PI * 0.5 + PI * float(i) / float(points)
		var r := radius if i % 2 == 0 else radius * 0.42
		result.append(center + Vector2(cos(angle) * r, sin(angle) * r))
	return result
