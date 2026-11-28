extends RefCounted
## VibeLiving's own mouse cursor: a cream arrow with a thick dark outline and a
## yellow arrow over clickable things (Controls whose cursor shape is
## POINTING_HAND, for example buttons). Usage (R1 at startup, playgrounds):
##   const GameCursor = preload("res://game/presentation/theme/cursor/game_cursor.gd")
##   GameCursor.apply()
## It only sets the runtime cursor images (Input.set_custom_mouse_cursor); it does
## not touch project.godot. Images are generated for this project (see LICENSES.md).

const ARROW: Texture2D = preload("res://game/presentation/theme/cursor/cursor_arrow.png")
const POINTER: Texture2D = preload("res://game/presentation/theme/cursor/cursor_pointer.png")
## Tip of the arrow inside the 48x48 images.
const HOTSPOT := Vector2(4, 3)


## Installs the arrow and the pointer cursors.
static func apply() -> void:
	Input.set_custom_mouse_cursor(ARROW, Input.CURSOR_ARROW, HOTSPOT)
	Input.set_custom_mouse_cursor(POINTER, Input.CURSOR_POINTING_HAND, HOTSPOT)


## Restores the system cursors.
static func clear() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)


## Makes every BaseButton under [param root] show the pointer cursor on hover.
static func use_pointer_on_buttons(root: Node) -> void:
	for node in root.find_children("*", "BaseButton", true, false):
		(node as Control).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
