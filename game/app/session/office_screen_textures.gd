extends RefCounted
## Static dashboard textures for the employees' computers, one per tool level (T-535, GDD-D5).
##
## Painted once from the same palette and looks as the player's computer
## (presentation/computer/scripts/tool_styles.gd), so a tier III monitor reads like the tier III
## app without rendering that app: no SubViewport, nothing redraws per frame. The progress bar
## is the only part that moves and it lives in the screen shader, in [constant BAR_RECT].

const ToolStyles := preload("res://game/presentation/computer/scripts/tool_styles.gd")

const WIDTH := 160
const HEIGHT := 100
## Progress bar area in texture space (x0, y0, x1, y1); the shader paints over it.
const BAR_RECT := Vector4(0.26, 0.84, 0.95, 0.92)
const SIDEBAR_WIDTH := 0.2
const MENU_ROWS := 4

static var _cache: Dictionary[int, ImageTexture] = {}


## Look index 0-3 (tool levels I-IV) of a tool tier 0-4; the contingency tier shows level I.
static func level_of_tier(tier: int) -> int:
	return clampi(tier - 1, 0, ToolStyles.LEVELS.size() - 1)


static func texture_for_level(level: int) -> ImageTexture:
	level = clampi(level, 0, ToolStyles.LEVELS.size() - 1)
	if not _cache.has(level):
		_cache[level] = ImageTexture.create_from_image(_paint(ToolStyles.LEVELS[level]))
	return _cache[level]


static func track_color() -> Color:
	return ToolStyles.TIMING[&"track"]


static func fill_color(level: int) -> Color:
	return ToolStyles.LEVELS[clampi(level, 0, ToolStyles.LEVELS.size() - 1)]["dashboard"][&"positive"]


static func _paint(tool: Dictionary) -> Image:
	var look: Dictionary = tool["look"]
	var colors: Dictionary = tool["dashboard"]
	var image := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	_paint_background(image, look["background"])
	_box(image, Rect2(0.0, 0.0, SIDEBAR_WIDTH, 1.0), look["sidebar"], colors[&"sidebar_line"])
	for row in MENU_ROWS:
		var ink: Color = colors[&"side_ink"] if row == 0 else colors[&"side_muted"]
		_box(image, Rect2(0.03, 0.14 + row * 0.12, 0.12, 0.05), ink)
	# Header: title bar, the "AI-Powered" badge from level III and sparkles at level IV.
	_box(image, Rect2(0.26, 0.06, 0.24, 0.06), colors[&"title_start"])
	if look["badge"]:
		_box(image, Rect2(0.52, 0.05, 0.14, 0.08), colors[&"badge"], colors[&"badge_ink"])
	if look["sparkles"]:
		for sparkle in 3:
			_box(image, Rect2(0.69 + sparkle * 0.03, 0.04 + (sparkle % 2) * 0.05, 0.015, 0.025), colors[&"ink"])
	_box(image, Rect2(0.76, 0.05, 0.19, 0.08), colors[&"card"], colors[&"line"])
	for card in 3:
		var left := 0.26 + card * 0.23
		_box(image, Rect2(left, 0.2, 0.21, 0.22), colors[&"card"], colors[&"line"])
		_box(image, Rect2(left + 0.02, 0.24, 0.1, 0.03), colors[&"ink_muted"])
		_box(image, Rect2(left + 0.02, 0.31, 0.14, 0.06), colors[&"ink"])
	for row in 3:
		var top := 0.48 + row * 0.12
		_box(image, Rect2(0.26, top, 0.69, 0.09), colors[&"card"], colors[&"line"])
		_box(image, Rect2(0.28, top + 0.03, 0.25, 0.03), colors[&"ink"])
		_box(image, Rect2(0.8, top + 0.03, 0.1, 0.03), colors[&"ink_muted"])
	_box(image, Rect2(BAR_RECT.x, BAR_RECT.y, BAR_RECT.z - BAR_RECT.x, BAR_RECT.w - BAR_RECT.y), track_color())
	return image


## One stop fills plainly; several run along the diagonal from the top left corner.
static func _paint_background(image: Image, stops: Array) -> void:
	if stops.size() == 1:
		image.fill(stops[0])
		return
	for y in HEIGHT:
		for x in WIDTH:
			var along := (float(x) / WIDTH + float(y) / HEIGHT) * 0.5 * (stops.size() - 1)
			var index := mini(int(along), stops.size() - 2)
			image.set_pixel(x, y, (stops[index] as Color).lerp(stops[index + 1], along - index))


## [param area] is in texture space (0-1); an optional border is one pixel.
static func _box(image: Image, area: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0)) -> void:
	var rect := Rect2i(roundi(area.position.x * WIDTH), roundi(area.position.y * HEIGHT),
		maxi(roundi(area.size.x * WIDTH), 1), maxi(roundi(area.size.y * HEIGHT), 1))
	if border.a > 0.0:
		image.fill_rect(rect, border)
		image.fill_rect(rect.grow(-1), fill)
	else:
		image.fill_rect(rect, fill)
