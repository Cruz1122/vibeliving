extends SceneTree
## Pruebas headless de la franja pixel del aserrado (R4-19, parte visual).
## "$GODOT_PATH" --headless --path . -s res://game/presentation/sawing/tests/test_sawing_strip.gd

const STRIP := preload("res://game/presentation/sawing/sawing_strip.tscn")
const PLAYGROUND := preload("res://game/presentation/sawing/sawing_strip_playground.tscn")

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_layout_and_scale()
	await _test_inputs_are_clamped()
	await _test_woods_and_loose_logs()
	await _test_signals()
	await _test_playground_pose_and_demo()
	await _test_saw_drawn_over_log()
	print("test_sawing_strip: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + what)


## La franja va en un contenedor de 1920x1080 (root.size no se respeta en headless).
func _mount() -> Array:
	var host := Control.new()
	host.size = Vector2(1920, 1080)
	root.add_child(host)
	var strip: Control = STRIP.instantiate()
	host.add_child(strip)
	await process_frame
	await process_frame
	return [host, strip]


func _test_layout_and_scale() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	_check(is_equal_approx(strip.size.x, 1920.0), "la franja ocupa todo el ancho")
	_check(absf(strip.size.y - 288.0) < 1.0, "la franja mide 26,7 %% del alto (%.1f)" % strip.size.y)
	_check(strip.get_pixel_scale() == 4, "escala entera x4 a 1080p (%d)" % strip.get_pixel_scale())
	var view: TextureRect = strip.get_node("PixelView")
	_check(view.size == Vector2(1920, 288), "el arte 480x72 se muestra a 1920x288")
	_check(view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "filtro Nearest")
	var viewport: SubViewport = strip.get_node("PixelViewport")
	_check(viewport.size == Vector2i(480, 72), "SubViewport nativo de 480x72")
	mounted[0].free()


func _test_inputs_are_clamped() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var bar: ProgressBar = strip.get_node("Overlay/BarFrame/Inner/Bar")
	strip.set_progress(0.43)
	_check(is_equal_approx(strip.get_progress(), 0.43), "progreso 0.43")
	_check(is_equal_approx(bar.value, 43.0), "la barra muestra 43 %")
	strip.set_progress(-2.0)
	_check(strip.get_progress() == 0.0, "progreso negativo se recorta a 0")
	strip.set_progress(7.0)
	_check(strip.get_progress() == 1.0, "progreso > 1 se recorta a 1")
	strip.configure(0.5, 2, 0, 1.5, -3.0)
	_check(strip.get_goal() == 1, "meta 0 se recorta a 1")
	_check(is_equal_approx(strip.get_initial_advantage(), 1.5), "guarda la ventaja inicial")
	_check(strip.get_opponent_rhythm() == 0.0, "ritmo negativo del oponente se recorta a 0")
	strip.set_opponent_rhythm(0.25)
	_check(is_equal_approx(strip.get_opponent_rhythm(), 0.25), "guarda el ritmo del oponente")
	mounted[0].free()


func _test_woods_and_loose_logs() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	_check(strip.get_wood_text() == "Maderas: 0/5", "abre en «Maderas: 0/5»")
	_check(strip.get_title() == "Aserrar maderas", "título por defecto del mock")
	strip.set_title("El Aserrador")
	_check(strip.get_title() == "El Aserrador", "set_title cambia el texto verde")
	_check(strip.get_visible_loose_logs() == 0, "sin troncos sueltos al empezar")
	strip.set_woods(3, 5)
	_check(strip.get_wood_text() == "Maderas: 3/5", "contador 3/5")
	_check(strip.get_visible_loose_logs() == 3, "un tronco suelto por madera")
	strip.set_woods(9)
	_check(strip.get_wood_text() == "Maderas: 9/5", "la vista no decide: muestra 9/5 tal cual")
	_check(strip.get_visible_loose_logs() == 5, "como mucho 5 troncos sueltos")
	mounted[0].free()


func _test_signals() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var got: Array = []
	strip.match_finished.connect(func(w: StringName, p: int, o: int) -> void: got.append([&"finished", w, p, o]))
	strip.match_cancelled.connect(func(r: StringName) -> void: got.append([&"cancelled", r]))
	strip.stroke_input.connect(func(d: int) -> void: got.append([&"stroke", d]))
	strip.report_result(&"tie", 4, 4)
	_check(got.back() == [&"finished", &"tie", 4, 4], "report_result reenvía el resultado sin cambiarlo")
	strip.cancel()
	_check(got.back() == [&"cancelled", &"system"], "cancel() -> match_cancelled(system)")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	strip._unhandled_input(esc)
	_check(got.back() == [&"cancelled", &"player"], "Esc -> match_cancelled(player)")
	var left := InputEventAction.new()
	left.action = &"ui_left"
	left.pressed = true
	strip._unhandled_input(left)
	_check(got.back() == [&"stroke", -1], "← -> stroke_input(-1)")
	strip.read_keyboard = false
	var count := got.size()
	strip._unhandled_input(left)
	_check(got.size() == count, "read_keyboard = false ignora las flechas")
	strip.play_stroke(1)
	_check(not (strip.get_node("PixelViewport/PoseDust") as CanvasItem).visible, "al aserrar se oculta el aserrín quieto")
	mounted[0].free()


func _test_playground_pose_and_demo() -> void:
	var host := Control.new()
	host.size = Vector2(1920, 1080)
	root.add_child(host)
	var pg: Control = PLAYGROUND.instantiate()
	host.add_child(pg)
	await process_frame
	var strip: Control = pg.get_node("SawingStrip")
	_check(is_equal_approx(strip.get_progress(), 0.43), "pose fija: 43 %")
	_check(strip.get_wood_text() == "Maderas: 0/5", "pose fija: 0/5")
	_check((strip.get_node("PixelViewport/SawRig") as Node2D).position == Vector2.ZERO, "pose fija: sierra centrada")
	_check((strip.get_node("PixelViewport/PoseDust") as CanvasItem).visible, "pose fija: aserrín visible")
	pg._set_interactive(true)
	for i in pg.strokes_per_wood:
		pg._on_stroke_input(1 if i % 2 == 0 else -1)
	_check(strip.get_woods() == 1 and strip.get_progress() == 0.0, "demo: 8 golpes cortan una madera")
	host.free()


## Comentario de Camilo (2/12): la sierra se dibuja delante del tronco, en reposo y al cortar.
func _test_saw_drawn_over_log() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var viewport: SubViewport = strip.get_node("PixelViewport")
	var rig: CanvasItem = viewport.get_node("SawRig")
	var log_parts: Array[CanvasItem] = []
	for child in viewport.get_children():
		var name := String(child.name)
		if child is CanvasItem and name.begins_with("Log") and name != "LogPile":
			_collect_items(child, log_parts)
	_check(log_parts.size() >= 2, "hay partes del tronco que comparar (%d)" % log_parts.size())
	for saw_part in [rig] + rig.get_children():
		for log_part in log_parts:
			_check(_drawn_after(saw_part, log_part), "%s se dibuja delante de %s" % [saw_part.name, log_part.name])
	strip.play_stroke(1)
	for log_part in log_parts:
		_check(_drawn_after(rig, log_part), "al cortar, la sierra sigue delante de %s" % log_part.name)
	mounted[0].free()


func _collect_items(node: Node, out: Array[CanvasItem]) -> void:
	if node is CanvasItem:
		out.append(node)
	for child in node.get_children():
		_collect_items(child, out)


func _effective_z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z


## Sin z distinto, manda el orden del árbol.
func _drawn_after(front: CanvasItem, back: CanvasItem) -> bool:
	var zf := _effective_z(front)
	var zb := _effective_z(back)
	if zf != zb:
		return zf > zb
	return back.is_greater_than(front) == false
