@tool
extends Control
## The one keycap of VibeLiving (team request, 12/12): wherever the UI names a key
## (quick access 1-5, inventory actions, hints) it draws this small low-poly key instead
## of a bare letter. A chamfered (eight-sided) cap: a dark side for the depth, a lighter
## top face with a faceted top bevel, a thin light rim and the glyph in the theme font
## (Fredoka). Sizes itself to the glyph; wide glyphs ("Esc") get a wider cap.
## Usage:
##   const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
##   add_child(KeyCap.make("E"))
##   add_child(KeyCap.hint(["1", "2"], "Elegir"))   # keys + muted text
##   KeyCap.attach(button, ["F"])                   # keycap inside a Button, left of its text
##   add_child(KeyCap.line("E · Usar  |  L1 / R1 · Casillas"))  # a help line, caps + text
## Gamepad buttons (user, 7/12) use the same cap: the face buttons (✕ ○ □ △) are round
## with their symbol drawn in the PlayStation colour, L1/R1/L2/R2 are shoulder caps,
## "Cruceta ↑" draws a cross with that arm lit, sticks (L3, "Stick izq.") a ring cap.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Height of the cap as a share of the font size, and its depth (the dark side).
const HEIGHT_RATIO: float = 1.6
const DEPTH_RATIO: float = 0.14
const CHAMFER_RATIO: float = 0.26
const FACE := Color(0.29, 0.26, 0.37)          # PANEL_BORDER lifted
const FACE_TOP := Color(0.36, 0.33, 0.45)
const SIDE := Color(0.13, 0.11, 0.18)
const RIM := Color(0.792, 0.765, 0.851, 0.55)  # TEXT_MUTED
const SHADOW := Color(0.122, 0.098, 0.165, 0.55)  # OUTLINE
const GAP: int = 6
## PlayStation face buttons and their colours.
const FACE_BUTTONS := {"✕": Color(0.49, 0.7, 1.0), "○": Color(1.0, 0.42, 0.45), "□": Color(0.95, 0.55, 0.85), "△": Color(0.35, 0.85, 0.7)}
const DPAD := {"Cruceta ↑": Vector2.UP, "Cruceta ↓": Vector2.DOWN, "Cruceta ←": Vector2.LEFT, "Cruceta →": Vector2.RIGHT, "Cruceta": Vector2.ZERO}
const STICKS := {"L3": "L3", "R3": "R3", "Stick izq.": "L", "Stick der.": "R"}
## Shoulder and trigger names of the three controller families, and the small system buttons.
const SHOULDERS: Array[String] = ["L1", "R1", "L2", "R2", "LB", "RB", "LT", "RT", "ZL", "ZR"]
const SYSTEM_BUTTONS: Array[String] = ["Options", "Share", "PS", "View", "Menu", "Xbox", "Home"]

@export var glyph: String = "E":
	set(value):
		glyph = value
		update_minimum_size()
		queue_redraw()
@export var font_size: int = 18:
	set(value):
		font_size = maxi(value, 6)
		update_minimum_size()
		queue_redraw()
## Pressed caps sink (no depth) and light up a little.
@export var pressed: bool = false:
	set(value):
		pressed = value
		queue_redraw()
## Optional accent for the rim (transparent = the default light rim).
@export var accent: Color = Color(0, 0, 0, 0):
	set(value):
		accent = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A keycap for [param text].
static func make(text: String, size_px: int = 18) -> Control:
	var cap: Control = (load("res://game/presentation/theme/scripts/key_cap.gd") as GDScript).new()
	cap.name = "Key_" + text.validate_node_name()
	cap.glyph = text
	cap.font_size = size_px
	return cap


## A row with the keycaps of [param keys] and then [param text] in the muted caption
## style. An empty text gives only the caps.
static func hint(keys: Array, text: String, size_px: int = 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Hint"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", GAP)
	for key: Variant in keys:
		row.add_child(make(str(key), size_px))
	if not text.is_empty():
		var label := Label.new()
		label.name = "Text"
		label.text = text
		label.theme_type_variation = &"MutedLabel"
		label.add_theme_font_size_override(&"font_size", size_px)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
	return row


## Puts the keycaps of [param keys] inside [param button], left of its text, and widens
## the button's left padding for them, and the right padding by the same amount so the
## text stays centered and the button symmetric. Call it once the button is in the tree (its theme
## styles must be resolved). Returns the row of caps (named "Keys").
static func attach(button: Button, keys: Array, size_px: int = 18) -> HBoxContainer:
	var row: HBoxContainer = hint(keys, "", size_px)
	row.name = "Keys"
	button.add_child(row)
	var width: float = row.get_combined_minimum_size().x + GAP + 2
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(state)
		if box == null or box is StyleBoxEmpty and state == &"focus":
			continue
		var copy: StyleBox = box.duplicate()
		var left: float = box.get_margin(SIDE_LEFT)
		copy.content_margin_left = left + width
		copy.content_margin_right = box.get_margin(SIDE_RIGHT) + width
		button.add_theme_stylebox_override(state, copy)
	var base_left: float = button.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT) - width
	var place := func() -> void:
		var row_size: Vector2 = row.get_combined_minimum_size()
		row.size = row_size
		row.position = Vector2(base_left, (button.size.y - row_size.y) * 0.5).round()
	button.resized.connect(place)
	row.minimum_size_changed.connect(place)
	place.call()
	return row


## A help line: rows split by new lines, entries by "|", each entry "keys · text" where
## keys split by "/" (or "+") into caps. An entry without " · " stays plain text.
static func line(text: String, size_px: int = 18) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "KeyLine"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 4)
	for row_text: String in text.split("
"):
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override(&"separation", GAP * 3)
		for entry: String in row_text.split("|"):
			entry = entry.strip_edges()
			if entry.is_empty():
				continue
			var parts := entry.split(" · ", true, 1)
			if parts.size() < 2:
				parts = ["", entry]
			var keys: Array = []
			for key: String in parts[0].replace("+", "/").split("/"):
				if not key.strip_edges().is_empty():
					keys.append(key.strip_edges())
			var hint_row := hint(keys, parts[1], size_px)
			(hint_row.get_node("Text") as Label).theme_type_variation = &""
			row.add_child(hint_row)
		box.add_child(row)
	return box


## True when [param text] reads "keys · text" with short keys (a prompt to show as caps).
static func is_key_entry(text: String) -> bool:
	var parts := text.split(" · ", true, 1)
	return parts.size() == 2 and not parts[0].is_empty() and parts[0].length() <= 14 and not "
" in text


func _get_minimum_size() -> Vector2:
	var height: float = roundf(font_size * HEIGHT_RATIO)
	if FACE_BUTTONS.has(glyph) or DPAD.has(glyph) or STICKS.has(glyph):
		return Vector2(height, height)
	var width: float = _glyph_width() + font_size * 0.9
	return Vector2(maxf(height * 0.95, roundf(width)), height)


func _glyph_width() -> float:
	var font: Font = get_theme_font(&"font", &"Label")
	if font == null:
		return font_size * 0.6 * glyph.length()
	return font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var depth: float = 0.0 if pressed else roundf(h * DEPTH_RATIO)
	var chamfer: float = h * CHAMFER_RATIO
	var round_cap: bool = FACE_BUTTONS.has(glyph) or STICKS.has(glyph) or DPAD.has(glyph)
	if round_cap:
		chamfer = h * 0.3
	elif SHOULDERS.has(glyph) or glyph in SYSTEM_BUTTONS:
		chamfer = h * 0.45
	var top: float = depth * 0.35 if pressed else 0.0
	draw_colored_polygon(_octagon(Rect2(1.5, 2.0, w - 1.0, h - 1.0), chamfer), SHADOW)
	draw_colored_polygon(_octagon(Rect2(0, top, w, h - top), chamfer), SIDE)
	var face := Rect2(0, top, w, h - depth - top)
	var face_color: Color = FACE.lightened(0.12) if pressed else FACE
	draw_colored_polygon(_octagon(face, chamfer), face_color)
	# Faceted top bevel: a lighter band along the upper edges.
	var bevel: float = maxf(2.0, h * 0.12)
	var upper := PackedVector2Array([
		Vector2(0, face.position.y + chamfer), Vector2(chamfer, face.position.y),
		Vector2(w - chamfer, face.position.y), Vector2(w, face.position.y + chamfer),
		Vector2(w - bevel * 0.6, face.position.y + chamfer + bevel * 0.2),
		Vector2(w - chamfer, face.position.y + bevel), Vector2(chamfer, face.position.y + bevel),
		Vector2(bevel * 0.6, face.position.y + chamfer + bevel * 0.2),
	])
	draw_colored_polygon(upper, FACE_TOP.lightened(0.1) if pressed else FACE_TOP)
	var rim: PackedVector2Array = _octagon(face.grow(-0.5), chamfer)
	rim.append(rim[0])
	draw_polyline(rim, accent if accent.a > 0.0 else RIM, 1.0, true)
	if FACE_BUTTONS.has(glyph):
		_draw_face_symbol(face, FACE_BUTTONS[glyph])
		return
	if DPAD.has(glyph):
		_draw_dpad(face, DPAD[glyph])
		return
	var font: Font = get_theme_font(&"font", &"Label")
	if font == null:
		return
	var shown: String = glyph
	if STICKS.has(glyph):
		var ring: float = minf(face.size.x, face.size.y) * 0.34
		draw_arc(face.get_center(), ring, 0.0, TAU, 12, Color(Palette.TEXT, 0.55), 1.5)
		shown = STICKS[glyph]
	_draw_glyph_text(font, face, shown)


func _draw_glyph_text(font: Font, face: Rect2, text: String) -> void:
	var px: int = font_size if text.length() <= 3 else roundi(font_size * 0.8)
	var w: float = size.x
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var ascent: float = font.get_ascent(px)
	var descent: float = font.get_descent(px)
	var baseline: float = face.get_center().y + (ascent - descent) * 0.5
	var pos := Vector2((w - text_size.x) * 0.5, baseline).round()
	draw_string(font, pos + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Palette.OUTLINE, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.TEXT)


## ✕ ○ □ △ drawn as low-poly strokes in their colour, with a dark outline under them.
func _draw_face_symbol(face: Rect2, color: Color) -> void:
	var c: Vector2 = face.get_center()
	var r: float = minf(face.size.x, face.size.y) * 0.27
	var width: float = maxf(2.0, font_size * 0.16)
	var strokes: Array[PackedVector2Array] = []
	match glyph:
		"✕":
			strokes.append(PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, r)]))
			strokes.append(PackedVector2Array([c + Vector2(r, -r), c + Vector2(-r, r)]))
		"○":
			var ring := PackedVector2Array()
			for i in 13:
				ring.append(c + Vector2.from_angle(TAU * i / 12.0) * r * 1.05)
			strokes.append(ring)
		"□":
			strokes.append(PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r), c + Vector2(-r, -r)]))
		"△":
			var s: float = r * 1.15
			strokes.append(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.95, s * 0.7), c + Vector2(-s * 0.95, s * 0.7), c + Vector2(0, -s)]))
	for stroke in strokes:
		draw_polyline(stroke, Color(Palette.OUTLINE, 0.8), width + 2.0, true)
	for stroke in strokes:
		draw_polyline(stroke, color, width, true)


## The D-pad: a cross, the pressed arm lit.
func _draw_dpad(face: Rect2, arm: Vector2) -> void:
	var c: Vector2 = face.get_center()
	var a: float = minf(face.size.x, face.size.y) * 0.34
	var t: float = a * 0.42
	var cross := PackedVector2Array([
		c + Vector2(-t, -a), c + Vector2(t, -a), c + Vector2(t, -t), c + Vector2(a, -t), c + Vector2(a, t), c + Vector2(t, t),
		c + Vector2(t, a), c + Vector2(-t, a), c + Vector2(-t, t), c + Vector2(-a, t), c + Vector2(-a, -t), c + Vector2(-t, -t)])
	draw_colored_polygon(cross, Color(Palette.OUTLINE, 0.75))
	if arm != Vector2.ZERO:
		var side := Vector2(-arm.y, arm.x) * t
		var lit := PackedVector2Array([c + arm * t + side, c + arm * a + side, c + arm * a - side, c + arm * t - side])
		draw_colored_polygon(lit, Palette.TEXT)


## The glyph shown (tests).
func get_glyph() -> String:
	return glyph


## The font used for the glyph (style review).
func get_glyph_font() -> Font:
	return get_theme_font(&"font", &"Label")


static func _octagon(rect: Rect2, chamfer: float) -> PackedVector2Array:
	var c: float = minf(chamfer, minf(rect.size.x, rect.size.y) * 0.45)
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	return PackedVector2Array([
		Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c),
		Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), Vector2(p.x, p.y + c),
	])
