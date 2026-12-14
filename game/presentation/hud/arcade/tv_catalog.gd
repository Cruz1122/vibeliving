extends Control
## Cabinet catalog of the WasteStation TV (#188, R4): a console home screen.
##
## A row of rounded-square game tiles at the top-left; the focused tile grows, gets
## a soft outline and shows its name beside it. The whole background becomes the
## focused cabinet's key art (code-drawn in its own palette, rendered small and
## upscaled so it reads soft) and cross-fades when focus changes. Below the row:
## kicker, big title in the cabinet's typography, a short description, a primary
## "Jugar" button (opens that cabinet's menu) and a secondary "Créditos" button.
## Selecting never starts a game: it emits `selected` (or `credits_requested`).
##
## Design space is 1280x720 for the foreground; the key art is full-bleed.

signal selected(index: int)
## The secondary button: open the cabinet menu and show its credits.
signal credits_requested(index: int)

const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const Art = preload("res://game/presentation/hud/arcade/arcade_art.gd")
const TITLES: Array[String] = Cabinet.TITLES
const TYPES: Array[String] = Cabinet.KICKERS
const DESIGN := Vector2(1280, 720)
const ROW_X := 64.0
const ROW_CENTER_Y := 168.0
const TILE_SMALL := 92.0
const TILE_BIG := 132.0
const TILE_GAP := 18.0
## Room left beside the focused tile for its name.
const NAME_W := 250.0
const NAME_SIZE := 22
## Primary "Jugar" button (opens the cabinet menu) and the secondary "Créditos".
const OPEN_RECT := Rect2(64, 534, 210, 54)
const CREDITS_RECT := Rect2(290, 534, 180, 54)
const DESC_W := 640.0
const POINTER_MOVE_THRESHOLD := 12.0
const ART_SIZE := Vector2i(480, 270)
const CHROME_FONT: FontFile = preload("res://game/presentation/menus/assets/fonts/fredoka_variable.ttf")

## Snaps the focus and cross-fade animations.
var reduce_motion: bool = false:
	set(value):
		if reduce_motion == value:
			return
		reduce_motion = value
		if reduce_motion:
			_snap_focus()
			_fade = 1.0
			_previous = _shown
		if is_inside_tree():
			queue_redraw()
var index: int = 0
var _icon_parts_drawn: Array[int] = [0, 0, 0, 0, 0]
var _focus: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]
var _shown: int = 0
var _previous: int = 0
var _fade: float = 1.0
var _hover: int = -1   # 0 Jugar, 1 Créditos
var _button: int = 0   # keyboard focus in the button row
var _pointer_pos: Vector2 = Vector2.INF
var _pointer_anchor: Vector2 = Vector2.INF
var _keyboard_owned: bool = false
var _sources: Array[SubViewport] = []
var _painters: Array[Control] = []
var _art: Array[SubViewport] = []
enum _ArtState { PENDING, SOURCE, BLUR, READY }
var _art_state: _ArtState = _ArtState.PENDING


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(_clear_hover)
	visibility_changed.connect(_on_visibility_changed)
	for card in TITLES.size():
		var port := SubViewport.new()
		port.name = "KeyArt%d" % card
		port.size = ART_SIZE
		port.disable_3d = true
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var painter := KeyArt.new()
		painter.game = card
		painter.size = Vector2(ART_SIZE)
		port.add_child(painter)
		add_child(port)
		_sources.append(port)
		_painters.append(painter)
		# Second pass: a soft gaussian blur of the painted art at twice the size.
		# Rendered once after KeyArt draws, then disabled until the art changes.
		var soft := SubViewport.new()
		soft.name = "KeyArtSoft%d" % card
		soft.size = ART_SIZE * 2
		soft.disable_3d = true
		soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var blur := TextureRect.new()
		blur.texture = port.get_texture()
		blur.size = Vector2(ART_SIZE * 2)
		blur.stretch_mode = TextureRect.STRETCH_SCALE
		blur.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var material := ShaderMaterial.new()
		material.shader = _blur_shader()
		blur.material = material
		soft.add_child(blur)
		add_child(soft)
		_art.append(soft)
	_shown = index
	_previous = index
	_snap_focus()
	_sync_art_viewports()


static var _shared_blur: Shader


static func _blur_shader() -> Shader:
	if _shared_blur == null:
		_shared_blur = Shader.new()
		_shared_blur.code = """shader_type canvas_item;
uniform float radius = 1.6;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * radius;
	vec4 sum = vec4(0.0);
	float total = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = exp(-float(x * x + y * y) / 8.0);
			sum += texture(TEXTURE, UV + vec2(float(x), float(y)) * px) * w;
			total += w;
		}
	}
	COLOR = sum / total;
}
"""
	return _shared_blur


func _clear_hover() -> void:
	_pointer_pos = Vector2.INF
	if not _keyboard_owned:
		_pointer_anchor = Vector2.INF
	if _hover != -1:
		_hover = -1
		queue_redraw()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_pointer_anchor = _pointer_pos
		if _hover != -1:
			_hover = -1
	_sync_art_viewports()


## Re-renders the key art and blurred backdrop SubViewports on the next visible frames.
func refresh_key_art() -> void:
	_art_state = _ArtState.PENDING
	_sync_art_viewports()


func _sync_art_viewports() -> void:
	if not is_visible_in_tree():
		for port in _sources:
			port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for soft in _art:
			soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _art_state != _ArtState.READY:
			_art_state = _ArtState.PENDING


func _advance_art_capture() -> void:
	match _art_state:
		_ArtState.PENDING:
			for i in _sources.size():
				_sources[i].render_target_update_mode = SubViewport.UPDATE_ONCE
				if i < _painters.size():
					_painters[i].queue_redraw()
			for soft in _art:
				soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_art_state = _ArtState.SOURCE
		_ArtState.SOURCE:
			for port in _sources:
				port.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for soft in _art:
				soft.render_target_update_mode = SubViewport.UPDATE_ONCE
			_art_state = _ArtState.BLUR
		_ArtState.BLUR:
			for soft in _art:
				soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_art_state = _ArtState.READY
			queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_advance_art_capture()
	var changed := false
	if index != _shown:
		_previous = _shown
		_shown = index
		_fade = 1.0 if reduce_motion else 0.0
		changed = true
	var moving := false
	if reduce_motion:
		if _snap_focus() or _fade < 1.0:
			_fade = 1.0
			changed = true
	else:
		var k := 1.0 - exp(-delta * 14.0)
		for card in _focus.size():
			var target := 1.0 if card == index else 0.0
			if absf(_focus[card] - target) > 0.002:
				_focus[card] = lerpf(_focus[card], target, k)
				moving = true
			elif _focus[card] != target:
				_focus[card] = target
				moving = true
		if _fade < 1.0:
			_fade = minf(_fade + delta * 3.5, 1.0)
			moving = true
	if moving or changed:
		queue_redraw()


func _snap_focus() -> bool:
	var changed := false
	for card in _focus.size():
		var target := 1.0 if card == index else 0.0
		if _focus[card] != target:
			_focus[card] = target
			changed = true
	return changed


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var point := design_point((event as InputEventMouse).position)
	if point == Vector2.INF:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var hovering := 0 if OPEN_RECT.has_point(point) else (1 if CREDITS_RECT.has_point(point) else -1)
		if hovering != _hover:
			_hover = hovering
			queue_redraw()
		var deliberate := _is_deliberate_pointer_move(point, motion)
		_pointer_pos = point
		if not deliberate:
			if _pointer_anchor == Vector2.INF:
				_pointer_anchor = point
			return
		for card in TITLES.size():
			if _card_hit_rect(card).has_point(point):
				_keyboard_owned = false
				if index != card:
					index = card
					_button = 0
					_pointer_anchor = point
					queue_redraw()
				return
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_keyboard_owned = false
		_pointer_pos = point
		_pointer_anchor = point
		if OPEN_RECT.has_point(point):
			selected.emit(index)
			accept_event()
			return
		if CREDITS_RECT.has_point(point):
			credits_requested.emit(index)
			accept_event()
			return
		for card in TITLES.size():
			if _card_hit_rect(card).has_point(point):
				index = card
				_button = 0
				selected.emit(index)
				accept_event()
				return


func _is_deliberate_pointer_move(point: Vector2, motion: InputEventMouseMotion) -> bool:
	if _pointer_anchor != Vector2.INF:
		return point.distance_to(_pointer_anchor) >= POINTER_MOVE_THRESHOLD
	if _keyboard_owned:
		if _pointer_pos != Vector2.INF and point.distance_to(_pointer_pos) >= POINTER_MOVE_THRESHOLD:
			return true
		var zoom := maxf(get_zoom(), 0.001)
		return motion.relative.length() / zoom >= POINTER_MOVE_THRESHOLD
	return true


func navigate(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_left"):
		index = posmod(index - 1, TITLES.size())
		_button = 0
		_keyboard_owned = true
		_pointer_anchor = _pointer_pos
	elif event.is_action_pressed(&"ui_right"):
		index = posmod(index + 1, TITLES.size())
		_button = 0
		_keyboard_owned = true
		_pointer_anchor = _pointer_pos
	elif event.is_action_pressed(&"ui_down"):
		_button = 1
		_keyboard_owned = true
		_pointer_anchor = _pointer_pos
	elif event.is_action_pressed(&"ui_up"):
		_button = 0
		_keyboard_owned = true
		_pointer_anchor = _pointer_pos
	elif event.is_action_pressed(&"ui_accept"):
		if _button == 1:
			credits_requested.emit(index)
		else:
			selected.emit(index)
	else:
		return false
	queue_redraw()
	return true


## Button of the action row the keyboard points at: 0 Jugar, 1 Créditos.
func get_focused_button() -> int:
	return _button


## Tile rect in design space. It follows the focus animation, and drawing reads it.
func card_rect(card: int) -> Rect2:
	var x := ROW_X
	for i in card:
		x += _tile_size(i) + TILE_GAP + _focus[i] * NAME_W
	var side := _tile_size(card)
	return Rect2(x, ROW_CENTER_Y - side * 0.5, side, side)


## Hit region of a tile including its focused name span, so the original pointer
## target remains inside the same tile across the focus layout animation.
func _card_hit_rect(card: int) -> Rect2:
	var rect := card_rect(card)
	rect.size.x += _focus[card] * NAME_W
	return rect


func _tile_size(card: int) -> float:
	return lerpf(TILE_SMALL, TILE_BIG, _focus[card])


## Converts a local point to the 1280x720 design space, or `Vector2.INF` when the
## point is outside the letterboxed area.
func design_point(local: Vector2) -> Vector2:
	var zoom := get_zoom()
	if zoom <= 0.0:
		return Vector2.INF
	var point: Vector2 = (local - design_offset()) / zoom
	if not Rect2(Vector2.ZERO, DESIGN).has_point(point):
		return Vector2.INF
	return point


func get_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.0
	return minf(size.x / DESIGN.x, size.y / DESIGN.y)


## Vertically centered; on ultrawide screens the foreground hugs the left edge
## like a console home screen and the key art fills the rest.
func design_offset() -> Vector2:
	var spare := size - DESIGN * get_zoom()
	return Vector2(minf(spare.x * 0.5, spare.x * 0.12), spare.y * 0.5)


## Number of primitives the latest draw used for a card icon. Tests use it to prove
## the catalog actually renders the detailed recipes, not just stores them.
func get_icon_parts_drawn(card: int) -> int:
	return _icon_parts_drawn[clampi(card, 0, Cabinet.count() - 1)]


func _draw() -> void:
	var zoom := get_zoom()
	if zoom <= 0.0:
		return
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Color("0b0d16"))
	# Full-bleed key art, cover-fitted, cross-faded from the previous focus.
	if _fade < 1.0:
		_draw_key_art(_previous, 1.0)
	_draw_key_art(_shown, _fade if _fade < 1.0 else 1.0)
	# Legibility: a dark wash from the left and a floor gradient.
	var shade := Color(0.02, 0.025, 0.05)
	_gradient_rect(Rect2(0, 0, design_offset().x + DESIGN.x * zoom * 0.72, size.y), Color(shade, 0.88), Color(shade, 0.0), true)
	_gradient_rect(Rect2(0, size.y * 0.55, size.x, size.y * 0.45), Color(shade, 0.0), Color(shade, 0.85), false)
	_gradient_rect(Rect2(0, 0, size.x, size.y * 0.16), Color(shade, 0.6), Color(shade, 0.0), false)
	draw_set_transform(design_offset(), 0, Vector2.ONE * zoom)
	var font: Font = CHROME_FONT
	draw_string(font, Vector2(ROW_X, 62), "Juegos", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("f4f6ff"))
	draw_string(font, Vector2(ROW_X + 104, 62), "Waste Station", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5))
	draw_rect(Rect2(ROW_X, 72, 82, 3), Color(1, 1, 1, 0.9))
	for card in TITLES.size():
		_draw_tile(card, card_rect(card))
	_draw_details(font)
	_draw_key_hints(Vector2(ROW_X, 640))


func _draw_key_art(card: int, alpha: float) -> void:
	if card >= _art.size():
		return
	var texture := _art[card].get_texture()
	var cover := maxf(size.x / float(ART_SIZE.x), size.y / float(ART_SIZE.y))
	var art_size := Vector2(ART_SIZE) * cover
	# A slight slide-in keeps the cross-fade from feeling static.
	var slide := 0.0 if reduce_motion else (1.0 - alpha) * 24.0 * get_zoom()
	var at := (size - art_size) * 0.5 + Vector2(slide, 0)
	draw_texture_rect(texture, Rect2(at, art_size), false, Color(1, 1, 1, alpha))


func _gradient_rect(rect: Rect2, from: Color, to: Color, horizontal: bool) -> void:
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)])
	var colors := PackedColorArray([from, to, to, from]) if horizontal else PackedColorArray([from, from, to, to])
	draw_polygon(points, colors)


func _draw_tile(card: int, rect: Rect2) -> void:
	var data := Cabinet.style(card)
	var f := _focus[card]
	var radius := int(roundf(rect.size.x * 0.17))
	# Soft drop shadow, then the tile body in the cabinet's palette.
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.35 + 0.2 * f)
	shadow.set_corner_radius_all(radius + 4)
	shadow.anti_aliasing = true
	draw_style_box(shadow, rect.grow(2).grow_individual(0, 0, 0, 4))
	var body := StyleBoxFlat.new()
	body.bg_color = (data.bg2 as Color).lerp(data.bg, 0.3)
	body.set_corner_radius_all(radius)
	body.anti_aliasing = true
	draw_style_box(body, rect)
	_draw_tile_motif(card, rect.grow(-radius * 0.35), data)
	var icon_scale := (rect.size.x - rect.size.x * 0.16) / 200.0
	var icon_origin := rect.get_center() - Vector2(200.0, 120.0) * icon_scale * 0.5 + Vector2(0, rect.size.y * 0.02)
	var parts := Cabinet.icon_parts(card)
	_icon_parts_drawn[card] = parts.size()
	Art.draw_parts(self, parts, icon_origin, icon_scale)
	# Unfocused tiles sit back a little.
	if f < 0.999:
		var dim := StyleBoxFlat.new()
		dim.bg_color = Color(0.02, 0.025, 0.05, 0.38 * (1.0 - f))
		dim.set_corner_radius_all(radius)
		dim.anti_aliasing = true
		draw_style_box(dim, rect)
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(radius)
	edge.set_border_width_all(1)
	edge.border_color = Color(1, 1, 1, 0.14)
	edge.anti_aliasing = true
	draw_style_box(edge, rect)
	if f > 0.01:
		# Soft halo, then a crisp white outline a few pixels outside the tile.
		for ring in 3:
			var halo := StyleBoxFlat.new()
			halo.draw_center = false
			halo.set_corner_radius_all(radius + 6 + ring * 3)
			halo.set_border_width_all(3)
			halo.border_color = Color(data.glow, 0.16 * f / float(ring + 1))
			halo.anti_aliasing = true
			draw_style_box(halo, rect.grow(6.0 + ring * 3.0))
		var ring_box := StyleBoxFlat.new()
		ring_box.draw_center = false
		ring_box.set_corner_radius_all(radius + 5)
		ring_box.set_border_width_all(2)
		ring_box.border_color = Color(1, 1, 1, 0.95 * f)
		ring_box.anti_aliasing = true
		draw_style_box(ring_box, rect.grow(5))
		var name_pos := Vector2(rect.end.x + 22.0, rect.get_center().y + 8.0)
		draw_string(CHROME_FONT, name_pos, TITLES[card], HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 30.0, NAME_SIZE,
			Color(1, 1, 1, f))


## A whisper of each cabinet's frame motif behind the tile icon.
func _draw_tile_motif(card: int, rect: Rect2, data: Dictionary) -> void:
	var c := rect.get_center()
	match card:
		0:
			for i in 12:
				var a0 := TAU * float(i) / 12.0
				draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * rect.size.x * 0.55,
					c + Vector2.from_angle(a0 + TAU / 24.0) * rect.size.x * 0.55]), Color(data.accent, 0.10))
		1:
			for i in 3:
				draw_arc(c, rect.size.x * (0.2 + 0.14 * i), 0, TAU, 32, Color(data.accent, 0.14), 1.0, true)
		2:
			for i in 10:
				var p := rect.position + Vector2(fmod(i * 37.0, rect.size.x), fmod(i * 23.0, rect.size.y))
				draw_circle(p, 1.0, Color(data.text, 0.5), true, -1.0, true)
		3:
			for i in 3:
				draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * (0.3 + 0.2 * i), rect.size.x, rect.size.y * 0.1),
					Color(data.muted, 0.07))
		_:
			for i in 6:
				draw_line(Vector2(rect.position.x, rect.position.y + i * rect.size.y / 6.0),
					Vector2(rect.end.x, rect.position.y + i * rect.size.y / 6.0), Color(data.accent2, 0.10), 1.0)


func _draw_details(font: Font) -> void:
	var data := Cabinet.style(index)
	var alpha := 1.0 if reduce_motion else clampf(_fade * 1.6, 0.0, 1.0)
	var lift := 0.0 if reduce_motion else (1.0 - alpha) * 14.0
	draw_string(font, Vector2(ROW_X, 330 + lift), Cabinet.kicker(index), HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
		Color(data.accent, alpha))
	var title_size := 66 if index != 4 else 52
	var title_font := Cabinet.font(index, &"title")
	draw_string_outline(title_font, Vector2(ROW_X - 2, 404 + lift), TITLES[index], HORIZONTAL_ALIGNMENT_LEFT, -1,
		title_size, 6, Color(0, 0, 0, 0.35 * alpha))
	draw_string(title_font, Vector2(ROW_X - 2, 404 + lift), TITLES[index], HORIZONTAL_ALIGNMENT_LEFT, -1,
		title_size, Color(data.text, alpha).lerp(Color(1, 1, 1, alpha), 0.4))
	draw_string(font, Vector2(ROW_X, 446 + lift), Cabinet.tagline(index), HORIZONTAL_ALIGNMENT_LEFT, DESC_W, 24,
		Color(0.94, 0.95, 1.0, 0.95 * alpha))
	draw_multiline_string(font, Vector2(ROW_X, 476 + lift), Cabinet.credits(index)[0], HORIZONTAL_ALIGNMENT_LEFT,
		DESC_W, 18, 2, Color(0.75, 0.79, 0.9, 0.9 * alpha))
	_draw_button(OPEN_RECT, "Jugar", true, _hover == 0 or _button == 0, data)
	_draw_button(CREDITS_RECT, "Créditos", false, _hover == 1 or _button == 1, data)


func _draw_button(rect: Rect2, text: String, primary: bool, focused: bool, data: Dictionary) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(rect.size.y * 0.5))
	box.anti_aliasing = true
	if primary:
		box.bg_color = Color("f4f6ff") if focused else Color(1, 1, 1, 0.78)
	else:
		box.bg_color = Color(1, 1, 1, 0.22) if focused else Color(1, 1, 1, 0.10)
		box.border_color = Color(1, 1, 1, 0.35)
		box.set_border_width_all(1)
	if focused:
		var halo := StyleBoxFlat.new()
		halo.draw_center = false
		halo.set_corner_radius_all(int(rect.size.y * 0.5) + 5)
		halo.set_border_width_all(2)
		halo.border_color = Color(data.glow, 0.85)
		halo.anti_aliasing = true
		draw_style_box(halo, rect.grow(5))
	draw_style_box(box, rect)
	var color := Color("10131f") if primary else Color("f4f6ff")
	var font: Font = CHROME_FONT
	var text_size := 24
	var x := rect.position.x
	var width := rect.size.x
	if primary:
		# A small play triangle before the label.
		var tri_c := Vector2(rect.position.x + 50, rect.get_center().y)
		draw_colored_polygon(PackedVector2Array([tri_c + Vector2(-7, -10), tri_c + Vector2(11, 0), tri_c + Vector2(-7, 10)]), color)
		x += 30
		width -= 30
	draw_string(font, Vector2(x, rect.get_center().y + 9), text, HORIZONTAL_ALIGNMENT_CENTER, width, text_size, color)


## Bottom legend as key caps + action: "← →  Elegir · Enter  Abrir · Esc  Salir".
func _draw_key_hints(origin: Vector2) -> void:
	var font: Font = CHROME_FONT
	var x := origin.x
	for pair: Array in [["← →", "Elegir"], ["↓", "Créditos"], ["Enter", "Abrir"], ["Esc", "Salir"]]:
		var key: String = pair[0]
		var key_w := maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22.0, 34.0)
		var cap := Rect2(x, origin.y, key_w, 32)
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.14)
		box.border_color = Color(1, 1, 1, 0.4)
		box.set_border_width_all(1)
		box.border_width_bottom = 3
		box.set_corner_radius_all(7)
		box.anti_aliasing = true
		draw_style_box(box, cap)
		draw_string(font, Vector2(x, origin.y + 23), key, HORIZONTAL_ALIGNMENT_CENTER, key_w, 18, Color("f4f6ff"))
		x += key_w + 10.0
		var action: String = pair[1]
		draw_string(font, Vector2(x, origin.y + 23), action, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.75))
		x += font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 34.0


## Key art of one cabinet, painted once into a small SubViewport (480x270). The
## catalog upscales it full-bleed, which reads as a soft, slightly blurred backdrop.
class KeyArt extends Control:
	const CabinetData = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
	const Painter = preload("res://game/presentation/hud/arcade/arcade_art.gd")
	var game: int = 0

	func _draw() -> void:
		var data := CabinetData.style(game)
		var w := size.x
		var h := size.y
		var bg: Color = data.bg
		var bg2: Color = data.bg2
		Painter.vertical_gradient(self, Rect2(Vector2.ZERO, size), bg2.lightened(0.08), bg, 32)
		var accent: Color = data.accent
		var accent2: Color = data.accent2
		match game:
			0:
				var c := Vector2(w * 0.68, h * 0.42)
				for i in 28:
					var a0 := TAU * float(i) / 28.0
					draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * w,
						c + Vector2.from_angle(a0 + TAU / 56.0) * w]), Color(accent, 0.12 if i % 2 == 0 else 0.05))
				for i in 16:
					draw_rect(Rect2(i * w / 16.0, 0, w / 16.0, 16), accent if i % 2 == 0 else accent2)
					draw_circle(Vector2((i + 0.5) * w / 16.0, 16), w / 32.0, accent if i % 2 == 0 else accent2, true, -1.0, true)
				# Street and a passing metro line.
				draw_rect(Rect2(0, h * 0.8, w, h * 0.2), Color(data.ink, 0.8))
				for i in 10:
					draw_rect(Rect2(i * 52.0, h * 0.88, 26, 4), Color(accent, 0.5))
			1:
				var vanish := Vector2(w * 0.68, h * 0.35)
				for i in 21:
					draw_line(Vector2(float(i) * w / 10.0 - w * 0.5, h), vanish, Color(accent, 0.16), 1.0, true)
				for i in 10:
					var y := vanish.y + pow(float(i) / 9.0, 1.8) * (h - vanish.y)
					draw_line(Vector2(0, y), Vector2(w, y), Color(accent, 0.12), 1.0)
				for i in 4:
					draw_arc(Vector2(w * 0.68, h * 0.48), 50.0 + i * 34.0, 0, TAU, 48, Color(accent, 0.16 - i * 0.03), 2.0, true)
			2:
				for i in 90:
					var p := Vector2(fmod(i * 97.3, w), fmod(i * 53.9, h))
					draw_circle(p, 0.6 + float(i % 3) * 0.5, Color(data.text, 0.35 + float(i % 4) * 0.12), true, -1.0, true)
				draw_circle(Vector2(w * 0.9, h * 0.2), 70.0, Color(accent2, 0.22), true, -1.0, true)
				draw_circle(Vector2(w * 0.9, h * 0.2), 52.0, Color(accent2, 0.3), true, -1.0, true)
				draw_polyline(Painter.ellipse_points(Vector2(w * 0.66, h * 0.48), 190, 52, 64), Color(accent, 0.3), 2.0, true)
			3:
				for i in 9:
					Painter.horizontal_band(self, Rect2(0, 20 + i * 28.0, w, 36), Color(data.muted, 0.07), 12)
				draw_circle(Vector2(w * 0.82, h * 0.2), 26.0, Color(data.text, 0.45), true, -1.0, true)
				for i in 14:
					var x := fmod(i * 61.0, w)
					var far := i % 2 == 0
					var col := Color(data.ink, 0.5 if far else 0.85)
					var top := h * (0.25 if far else 0.1)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 6, h), Vector2(x - 2, top), Vector2(x + 2, top), Vector2(x + 6, h)]), col)
			_:
				for i in 14:
					draw_rect(Rect2(0, i * h / 14.0, w, 2), Color(accent2, 0.08))
				draw_circle(Vector2(w * 0.68, h * 0.45), 120.0, Color(accent2, 0.12), true, -1.0, true)
				for col in 24:
					var base := Vector2(col * 22.0 - 10.0, h - 14)
					draw_colored_polygon(PackedVector2Array([base, base + Vector2(12, 0), base + Vector2(20, 14), base + Vector2(8, 14)]),
						accent if col % 2 == 0 else accent2)
		# The cabinet's own icon, large, on the right third.
		var icon_scale := 1.3
		var origin := Vector2(w * 0.68 - 100.0 * icon_scale, h * 0.47 - 60.0 * icon_scale)
		Painter.draw_parts(self, CabinetData.icon_parts(game), origin, icon_scale)
		# Light vignette so the art frames itself.
		Painter.vertical_gradient(self, Rect2(0, h * 0.75, w, h * 0.25), Color(bg, 0.0), Color(bg, 0.7), 12)
