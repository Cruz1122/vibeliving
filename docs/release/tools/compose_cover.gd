extends SceneTree
## Composes the VibeLiving cover (issue #190) from REAL in-engine renders:
## the El Aserrador meeting room (sawing_meeting_backdrop.tscn) with the stand-in
## models injected the way sawing_playground.gd does (load_stand_in_models()), the
## title logo of the menus (title_logo.gd) and the slogan in the menu font.
##
## Run it against a project that has every R4 branch merged (it needs the menus, the
## theme and the sawing module), without --headless (the dummy renderer draws nothing):
##
##   godot --path <project> --windowed --resolution 960x540 \
##       -s <abs path>/docs/release/tools/compose_cover.gd -- <out_dir> [context]
##
## <out_dir>: folder where cover_1920x1080.png and cover_1280x720.png are written.
## [context]: &"project_meeting" (the boardroom, default; the published cover) or
## &"daily" (the informal office).
## The PNGs are lossless; docs/release/tools/optimize_png.py shrinks them afterwards.

const BACKDROP_SCENE := "res://game/presentation/sawing/sawing_meeting_backdrop.tscn"
const PLAYGROUND_SCRIPT := "res://game/presentation/sawing/scripts/sawing_playground.gd"
const LOGO_SCRIPT := "res://game/presentation/menus/scripts/title_logo.gd"
const MENU_FONT := "res://game/presentation/menus/assets/fonts/fredoka_bold.tres"
const SLOGAN := "Estudiaste cinco años para terminar escribiendo prompts"
const SIZE := Vector2i(1920, 1080)
const SMALL := Vector2i(1280, 720)
const INK := Color("1f192a")
const CREAM := Color(1.0, 0.973, 0.925)
## Frames to let the room settle (figures reach their seated pose, lights warm up).
const SETTLE_FRAMES := 150
## Layout of the 1920x1080 frame. The seated first-person shot leaves the wall free
## above the heads and the table edge below, so the logo goes on top and the slogan
## at the bottom, each over a dark band.
const LOGO_SCALE := 0.6
const LOGO_TOP := 18.0
const TOP_BAND := 330.0
const BOTTOM_BAND := 300.0
const SLOGAN_BOTTOM := 44.0

var _viewport: SubViewport
var _backdrop: Control
var _out_dir: String = ""
var _frames: int = 0
var _logo: Control
var _slogan: Label


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("compose_cover: missing <out_dir> after --")
		quit(1)
		return
	_out_dir = args[0]
	var context: StringName = StringName(args[1]) if args.size() > 1 else &"project_meeting"
	DirAccess.make_dir_recursive_absolute(_out_dir)

	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)

	var canvas := Control.new()
	canvas.size = Vector2(SIZE)
	_viewport.add_child(canvas)

	# 1. Real 3D scene: the meeting room, rendered at full resolution.
	_backdrop = (load(BACKDROP_SCENE) as PackedScene).instantiate()
	_backdrop.stretch_shrink = 1
	_backdrop.reduce_motion = true  # no camera drift: a still, centred shot
	canvas.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inner: SubViewport = _backdrop.get_node("Viewport")
	inner.msaa_3d = Viewport.MSAA_4X
	_backdrop.set_model_library(load(PLAYGROUND_SCRIPT).load_stand_in_models())
	_backdrop.set_context(context)

	# 2. Dark bands at the top and the bottom so the logo and the slogan read over the room.
	canvas.add_child(_shade(0.0, TOP_BAND, 0.82, 0.0))
	canvas.add_child(_shade(SIZE.y - BOTTOM_BAND, BOTTOM_BAND, 0.0, 0.86))

	# 3. The title logo of the menus, as on the title screen (still: no wave, no shine).
	var logo := Control.new()
	logo.set_script(load(LOGO_SCRIPT))
	logo.set("reduce_motion", true)
	logo.scale = Vector2(LOGO_SCALE, LOGO_SCALE)
	canvas.add_child(logo)
	_logo = logo

	# 4. The slogan in the menu font (Fredoka bold).
	var slogan := Label.new()
	slogan.text = "«%s»" % SLOGAN
	slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slogan.add_theme_font_override(&"font", load(MENU_FONT))
	slogan.add_theme_font_size_override(&"font_size", 60)
	slogan.add_theme_color_override(&"font_color", CREAM)
	slogan.add_theme_color_override(&"font_outline_color", INK)
	slogan.add_theme_constant_override(&"outline_size", 18)
	slogan.add_theme_color_override(&"font_shadow_color", Color(INK, 0.7))
	slogan.add_theme_constant_override(&"shadow_offset_x", 0)
	slogan.add_theme_constant_override(&"shadow_offset_y", 6)
	canvas.add_child(slogan)
	_slogan = slogan


## The logo measures itself in _ready (its glyph layout), so it is placed afterwards.
func _place_titles() -> void:
	_logo.size = _logo.get_combined_minimum_size()
	_logo.position = Vector2((SIZE.x - _logo.size.x * LOGO_SCALE) * 0.5, LOGO_TOP)
	_slogan.size = Vector2(SIZE.x, 100)
	_slogan.position = Vector2(0.0, SIZE.y - SLOGAN_BOTTOM - _slogan.size.y)
	print("compose_cover: logo %s at %s, slogan at y=%d" % [_logo.size, _logo.position, _slogan.position.y])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_place_titles()
	if _frames == SETTLE_FRAMES - 10:
		_backdrop.advance(4.0)  # make sure every figure sits in its final pose
	if _frames < SETTLE_FRAMES:
		return false
	var image: Image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var big := _out_dir.path_join("cover_1920x1080.png")
	image.save_png(big)
	var small: Image = image.duplicate()
	small.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
	small.save_png(_out_dir.path_join("cover_1280x720.png"))
	print("compose_cover: wrote %s and the 1280x720 copy" % big)
	return true


## Vertical ink gradient over the room, from [param alpha_top] to [param alpha_bottom].
func _shade(top: float, height: float, alpha_top: float, alpha_bottom: float) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(INK, alpha_top))
	gradient.set_color(1, Color(INK, alpha_bottom))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 8
	texture.height = 256
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2(0.0, top)
	rect.size = Vector2(SIZE.x, height)
	return rect
