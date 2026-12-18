extends Button
## Menu button with feedback: when pressed it squashes and a light sweep crosses
## it; that sweep only plays on a real press, never when the button is selected
## again (for example coming back from a submenu). Mouse and keyboard share ONE
## selection: hovering a button gives it the focus, and moving the focus with the
## keyboard un-highlights the button under the mouse. The selected button shows
## the lighter "hover" fill and the thin light ring (menu_style.gd) and lifts to
## HOT_SCALE with a soft overshoot (team, 7/12: animated glass buttons); the release
## springs back with a short flash of light. Concept C1 (8/12): at rest every button is
## the same calm rounded rectangle, and while it is selected its corners round out into
## a capsule (the quick bar's "esfera" stretched). reduce_motion keeps scale 1, the
## rectangle and no flash.

const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/button_shine.gdshader")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")

## Scale while pressed. # PROVISIONAL (R5: menu feel)
@export var press_scale: float = 0.94
## Scale of the selected (hovered or focused) button. # PROVISIONAL (R5: menu feel)
@export var hot_scale: float = 1.03

const FLASH := 1.3
const FLASH_TIME := 0.28
## Seconds for the rectangle to round out into a capsule (and back).
const MORPH_TIME := 0.22
## Turns off the squash and the light sweep.
@export var reduce_motion: bool = false
## Navigation and secondary actions use the menu's purple palette.
@export var secondary: bool = false
## Destructive answer of a confirmation (coral glass, menu_style.gd DANGER_TINT).
@export var danger: bool = false
## Ring menus (menu_ring.gd, concept B of 7/12): no box of its own; the ring draws the
## glass segment and hides the button, which keeps the focus and the clicks.
@export var glass: bool = false
## Plain glass variant for rows, binding cells and secondary commands: no brand fill,
## a quiet cell that is always visible, so the click area is explicit at rest.
@export var neutral: bool = false
## Segmented choice inside a ButtonGroup (presets, MSAA, shadows): an idle cell is a
## quiet glass rectangle; the chosen one is the brand-green cell. Hover never looks
## like a choice; only the selected cell is green.
@export var segmented: bool = false

## Click and hover area in local coordinates (a ring segment, set by menu_ring.gd);
## empty = the whole rect.
var hit_polygon: PackedVector2Array = PackedVector2Array()

var _scale_tween: Tween
var _morph_tween: Tween
## 0 = resting rounded rectangle, 1 = capsule.
var _morph: float = 0.0
var _flash_tween: Tween
var _shine_tween: Tween
var _shine: ColorRect
var _hot: bool = false
var _normal_box: StyleBox
var _selected_box: StyleBox
## Resting radius of the quiet glass cells (segmented choices, rows, binding cells).
const GLASS_CELL_RADIUS := 10

## Lighter neutral used by segmented cells and rows while they hold the focus.
var _hover_box: StyleBox


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_shine = ColorRect.new()
	_shine.name = "Shine"
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHINE_SHADER
	mat.set_shader_parameter(&"progress", -1.0)
	mat.set_shader_parameter(&"corner_radius", 18.0)
	_shine.material = mat
	add_child(_shine, false, Node.INTERNAL_MODE_FRONT)
	_shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_on_resized)
	var boxes: Array[StyleBox] = MenuStyle.soften_button(self, secondary, danger)
	# The theme's hover look would highlight a second button; selection = focus.
	_normal_box = boxes[0]
	_selected_box = boxes[1]
	if glass:
		var clear := StyleBoxFlat.new()  # no fill, no border: the glass figure is the button
		clear.draw_center = false
		clear.set_content_margin_all(8)
		_normal_box = clear
		_selected_box = clear
		for state: StringName in [&"normal", &"pressed", &"disabled", &"hover_pressed"]:
			add_theme_stylebox_override(state, _normal_box)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = MenuStyle.Palette.TEXT_MUTED
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(40)
		ring.shadow_size = 0
		add_theme_stylebox_override(&"focus", ring)
		mat.set_shader_parameter(&"corner_radius", 40.0)
	elif segmented:
		_build_segmented()
	elif neutral:
		_build_neutral()
	add_theme_stylebox_override(&"hover", _normal_box)
	_sync_toggle_boxes()
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_set_hot.bind(true))
	focus_exited.connect(_set_hot.bind(false))
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	_on_resized()


## True while the button is the selected one (it has the focus).
func is_hot() -> bool:
	return _hot


## 0-1 progress of the rectangle-to-capsule morph (tests).
func get_morph() -> float:
	return _morph


func _has_point(point: Vector2) -> bool:
	if hit_polygon.size() < 3:
		return Rect2(Vector2.ZERO, size).has_point(point)
	return Geometry2D.is_point_in_polygon(point, hit_polygon)


## True while the light sweep crosses the button.
func is_shining() -> bool:
	return _shine_tween != null and _shine_tween.is_running()


func _on_mouse_entered() -> void:
	if get_focus_mode_with_override() != Control.FOCUS_NONE and not disabled and is_visible_in_tree():
		grab_focus()  # steal the selection from the keyboard-focused button


func _on_button_down() -> void:
	_scale_to(press_scale, 0.06)
	_sweep()


func _on_button_up() -> void:
	_scale_to(hot_scale if _hot else 1.0, 0.32, Tween.TRANS_ELASTIC)
	if reduce_motion or not is_inside_tree():
		return
	if _flash_tween != null:
		_flash_tween.kill()
	self_modulate = Color(FLASH, FLASH, FLASH)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "self_modulate", Color.WHITE, FLASH_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_hot(hot: bool) -> void:
	if hot == _hot:
		return
	_hot = hot
	_scale_to(hot_scale if hot else 1.0, 0.16)
	# The selected button uses the lighter "hover" color; the rest look normal. Quiet
	# variants (rows, segmented cells) only lift their rim: the green is reserved for a
	# real choice, never for the pointer.
	var lit_box: StyleBox = _hover_box if _hover_box != null else _selected_box
	add_theme_stylebox_override(&"normal", lit_box if hot else _normal_box)
	add_theme_stylebox_override(&"hover", lit_box if hot else _normal_box)
	_sync_toggle_boxes()
	_morph_to(1.0 if hot else 0.0)
	if hot:
		_stop_sweep()  # a sweep left over from the press that opened a submenu


func _scale_to(target: float, duration: float, trans: Tween.TransitionType = Tween.TRANS_BACK) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	if reduce_motion or not is_inside_tree():
		scale = Vector2.ONE
		return
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), duration).set_trans(trans).set_ease(Tween.EASE_OUT)


func _morph_to(target: float) -> void:
	if _morph_tween != null:
		_morph_tween.kill()
		_morph_tween = null
	# The ring menus draw their own glass; reduce_motion keeps the resting rectangle.
	if glass or reduce_motion:
		target = 0.0
	if not is_inside_tree():
		_set_morph(target)
		return
	_morph_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_morph_tween.tween_method(_set_morph, _morph, target, MORPH_TIME)


func _set_morph(value: float) -> void:
	_morph = value
	_apply_morph()


## Every box this button owns rounds from its resting radius toward half the height (a
## capsule). The resting radius is read once per box and kept in its metadata, so boxes
## created later (toggle states) join the morph at the right point.
func _apply_morph() -> void:
	var boxes: Array[StyleBoxFlat] = []
	for candidate: StyleBox in [_normal_box, _selected_box, _hover_box]:
		if candidate is StyleBoxFlat and not boxes.has(candidate):
			boxes.append(candidate)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		if has_theme_stylebox_override(state):
			var box := get_theme_stylebox(state) as StyleBoxFlat
			if box != null and not boxes.has(box):
				boxes.append(box)
	var half: float = size.y * 0.5
	for box in boxes:
		if not box.has_meta(&"rest_radius"):
			box.set_meta(&"rest_radius", box.corner_radius_top_left)
		var rest: float = box.get_meta(&"rest_radius")
		box.set_corner_radius_all(roundi(lerpf(rest, half + box.expand_margin_top, _morph)))
	if _shine != null:
		var radius: float = lerpf(_rest_radius(), half, _morph)
		(_shine.material as ShaderMaterial).set_shader_parameter(&"corner_radius", radius)


func _rest_radius() -> float:
	var box := _normal_box as StyleBoxFlat
	if box == null:
		return 18.0
	return float(box.get_meta(&"rest_radius", box.corner_radius_top_left))


func _sweep() -> void:
	if reduce_motion or not is_inside_tree():
		return
	_stop_sweep()
	var mat := _shine.material as ShaderMaterial
	_shine_tween = create_tween()
	_shine_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), -0.25, 1.25, 0.45)
	_shine_tween.tween_callback(mat.set_shader_parameter.bind(&"progress", -1.0))


func _stop_sweep() -> void:
	if _shine_tween != null:
		_shine_tween.kill()
		_shine_tween = null
	(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", -1.0)


func _on_resized() -> void:
	pivot_offset = size * 0.5
	var mat := _shine.material as ShaderMaterial
	mat.set_shader_parameter(&"rect_size", size)
	# The sweep is masked to the button's own rounded figure.
	mat.set_shader_parameter(&"cut_corners", false)
	if not glass:
		_apply_morph()


# Design guide (#178): a toggle shows its state in the text ("Sí"/"No"), not with the
# dark "pressed" green, so an on toggle looks like any other button (one green).
# Segmented cells are the exception: the chosen cell is the green one, so its pressed
# states keep the green glass even after the pointer leaves.
func _sync_toggle_boxes() -> void:
	if not toggle_mode:
		return
	if segmented:
		var chosen: StyleBox = _selected_box
		add_theme_stylebox_override(&"pressed", chosen)
		add_theme_stylebox_override(&"hover_pressed", _hot_box())
		return
	var box: StyleBox = _selected_box if _hot else _normal_box
	add_theme_stylebox_override(&"pressed", box)
	add_theme_stylebox_override(&"hover_pressed", box)


## The green cell while the pointer is over an already chosen segment (a brighter rim
## and fill than the resting choice).
func _hot_box() -> StyleBox:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(_calm(MenuStyle.Palette.BUTTON_HOVER), 0.42)
	box.border_color = Color(MenuStyle.Palette.BUTTON_HOVER.lightened(0.4), 1.0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(GLASS_CELL_RADIUS)
	box.corner_detail = MenuStyle.UiTokens.BUTTON_CORNER_DETAIL
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.anti_aliasing = true
	return box


## Quiet cell of a segmented choice: barely there at rest, a light rim on hover and
## the brand green only when chosen.
func _build_segmented() -> void:
	# A choice never grows on focus: the selected cell and the ring carry the state
	# without pushing its neighbours.
	hot_scale = 1.0
	press_scale = 0.97
	_normal_box = _glass_cell(Color(1, 1, 1, 0.045), Color(MenuStyle.Palette.TEXT_MUTED, 0.2), 1)
	_hover_box = _glass_cell(Color(1, 1, 1, 0.09), Color(MenuStyle.Palette.TEXT_MUTED, 0.42), 1)
	# The chosen cell is a calm green glass (tint pulled toward TEXT_MUTED), never a slab.
	_selected_box = _glass_cell(Color(_calm(MenuStyle.Palette.BUTTON), 0.32), Color(MenuStyle.Palette.BUTTON_HOVER, 0.85), 2)
	for state: StringName in [&"normal", &"hover", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, _normal_box)
	add_theme_stylebox_override(&"disabled", _glass_cell(Color(1, 1, 1, 0.02), Color(MenuStyle.Palette.TEXT_MUTED, 0.1), 1))
	add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(12, 3.0))
	add_theme_color_override(&"font_color", MenuStyle.Palette.TEXT_MUTED)
	for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		add_theme_color_override(state, MenuStyle.Palette.TEXT)
	# The theme's dark 3 px outline stays: it is what makes the white text legible on
	# the green chosen cell and matches every other button of the game.
	_sync_toggle_boxes()
	_on_resized()


## Row / binding cell: a quiet always-visible cell (the explicit click area) that answers
## hover and focus with a lighter veil and rim.
func _build_neutral() -> void:
	hot_scale = 1.0
	press_scale = 0.98
	_normal_box = _glass_cell(Color(1, 1, 1, 0.045), Color(MenuStyle.Palette.TEXT_MUTED, 0.22), 1)
	_hover_box = _glass_cell(Color(1, 1, 1, 0.085), Color(MenuStyle.Palette.TEXT_MUTED, 0.4), 1)
	_selected_box = _hover_box
	for state: StringName in [&"normal", &"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(state, _normal_box)
	add_theme_stylebox_override(&"hover", _hover_box)
	add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(12, -2.0))
	for state: StringName in [&"font_color", &"font_outline_color"]:
		add_theme_color_override(state, MenuStyle.Palette.TEXT if state == &"font_color" else Color(0, 0, 0, 0))
	for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		add_theme_color_override(state, MenuStyle.Palette.TEXT)
	_sync_toggle_boxes()
	_on_resized()


## A rounded glass cell with one fill, one rim and the segmented padding.
func _glass_cell(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(GLASS_CELL_RADIUS)
	box.corner_detail = MenuStyle.UiTokens.BUTTON_CORNER_DETAIL
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.anti_aliasing = true
	return box


static func _calm(tint: Color) -> Color:
	return tint.lerp(MenuStyle.Palette.TEXT_MUTED, MenuStyle.UiTokens.GLASS_CALM)
