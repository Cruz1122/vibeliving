extends Control

signal selected(index: int)

const TITLES := ["Taco Runner", "Pulso Verde", "Órbita Neón", "Paso de Niebla"]
const TYPES := ["CORREDOR", "SUPERVIVENCIA", "PLATAFORMAS 3D", "AVENTURA"]
const COLORS := [Color("f2ad53"), Color("8de771"), Color("61cbff"), Color("aeb5e8")]
var index := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	mouse_filter = MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var zoom := minf(size.x / 1280.0, size.y / 720.0)
	if zoom <= 0:
		return
	var point: Vector2 = (event.position - (size - Vector2(1280, 720) * zoom) * 0.5) / zoom
	for card in TITLES.size():
		if not Rect2(72 + card * 289, 149, 267, 248).has_point(point):
			continue
		if event is InputEventMouseMotion:
			index = card
			queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			index = card
			selected.emit(index)
			accept_event()
		return


func navigate(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_left"):
		index = posmod(index - 1, TITLES.size())
	elif event.is_action_pressed(&"ui_right"):
		index = posmod(index + 1, TITLES.size())
	elif event.is_action_pressed(&"ui_accept"):
		selected.emit(index)
	else:
		return false
	queue_redraw()
	return true


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var zoom := minf(size.x / 1280.0, size.y / 720.0)
	if zoom <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("101426"))
	draw_set_transform((size - Vector2(1280, 720) * zoom) * 0.5, 0, Vector2.ONE * zoom)
	for row in 36:
		draw_rect(Rect2(0, row * 20, 1280, 20), Color("121b34").lerp(COLORS[index].darkened(0.79), row / 64.0))
	draw_string(font, Vector2(72, 90), "Waste Station   /   Juegos", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("eff3ff"))
	for card in TITLES.size():
		var x := 72 + card * 289
		var rect := Rect2(x, 149, 267, 248)
		var color: Color = COLORS[card]
		draw_rect(rect, color.darkened(0.68))
		draw_rect(rect.grow(4), Color.WHITE if card == index else color.darkened(0.48), false, 3 if card == index else 1)
		var center := rect.get_center() - Vector2(0, 16)
		for ring in range(4, 0, -1):
			draw_circle(center, ring * 19, color.darkened(0.7 - ring * 0.038), false, 2, true)
		match card:
			0: draw_polygon(PackedVector2Array([center - Vector2(54, 23), center + Vector2(54, -23), center + Vector2(38, 30), center + Vector2(-38, 30)]), PackedColorArray([color]))
			1: draw_polyline(PackedVector2Array([center + Vector2(-60, 8), center + Vector2(-27, 8), center + Vector2(-9, -37), center + Vector2(9, 39), center + Vector2(28, -9), center + Vector2(60, -9)]), color, 7, true)
			2:
				draw_circle(center + Vector2(-12, -12), 25, color, true, -1, true)
				draw_colored_polygon(PackedVector2Array([center + Vector2(37, -39), center + Vector2(48, -25),
					center + Vector2(37, -11), center + Vector2(26, -25)]), Color("ffdc52"))
			3:
				for side in [-1, 1]:
					draw_rect(Rect2(center.x + side * 31 - 11, center.y - 11, 22, 55), color.darkened(0.28))
					draw_circle(center + Vector2(side * 31, -21), 12, color)
		draw_string(font, Vector2(x + 18, rect.end.y - 24), TITLES[card], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
	draw_string(font, Vector2(72, 479), TYPES[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, COLORS[index])
	draw_string(font, Vector2(72, 548), TITLES[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 55, Color("eff3ff"))
	draw_string(font, Vector2(72, 651), "← →   Elegir       Enter   Jugar       Esc   Salir", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("bdc9e5"))
