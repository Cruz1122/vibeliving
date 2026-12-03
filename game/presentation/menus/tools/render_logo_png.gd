extends SceneTree
## Renders the VibeLiving logo of the title menu (the four tool tiles and the
## "VibeLiving" word, still, exactly as title_menu.tscn draws them by code) to a PNG
## with a transparent background: menus/assets/vibeliving_logo.png (#178, AST-003).
## The menu keeps drawing the logo by code; the PNG is the file for docs and release.
## Run windowed (the headless renderer does not draw), from the project folder:
##   godot --path . --resolution 1920x1080 -s res://game/presentation/menus/tools/render_logo_png.gd -- <out.png> [width]

const TITLE := "res://game/presentation/menus/title_menu.tscn"
const DEFAULT_WIDTH := 1600
## The menu is drawn this many times larger and then scaled down, for clean edges.
const SUPERSAMPLE := 2.5
## Everything of the title screen that is not the logo.
const HIDE: Array[String] = ["Scene3D", "Vignette", "Center/Stack/StartButton", "Center/Stack/Notice",
	"Center/Stack/NoticeGap", "Center/Stack/Entries", "Center/Stack/Gap2", "Center/Stack/Slogan",
	"Center/Stack/Gap", "OptionsMenu", "Confirm"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("render_logo_png: pass the output .png path")
		quit(1)
		return
	var out_png: String = args[0]
	var width: int = int(args[1]) if args.size() > 1 else DEFAULT_WIDTH
	var view := SubViewport.new()
	view.size = Vector2i(int(1920 * SUPERSAMPLE), int(1080 * SUPERSAMPLE))
	view.size_2d_override = Vector2i(1920, 1080)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var title: Control = (load(TITLE) as PackedScene).instantiate()
	view.add_child(title)
	title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	title.position = Vector2.ZERO
	title.size = Vector2(1920, 1080)
	title.call(&"set_reduce_motion", true)        # still: no wave, shine or floating
	title.call(&"set_background_mode", &"live_game")  # no 3D room behind
	for i in 30:
		await process_frame
		for path in HIDE:
			var node := title.get_node_or_null(path) as CanvasItem
			if node != null:
				node.hide()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var img: Image = view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var used: Rect2i = img.get_used_rect()
	used = used.grow(int(8 * SUPERSAMPLE)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img = img.get_region(used)
	img.resize(width, roundi(img.get_height() * float(width) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	var error := img.save_png(out_png)
	print("render_logo_png: %s %s (error %d)" % [out_png, img.get_size(), error])
	quit(0 if error == OK else 1)
