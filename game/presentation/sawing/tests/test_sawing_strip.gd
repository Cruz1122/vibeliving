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
	await _test_fills_any_aspect()
	await _test_inputs_are_clamped()
	await _test_woods_and_loose_logs()
	await _test_signals()
	await _test_playground_pose_and_demo()
	await _test_log_break_on_hit()
	await _test_jam_on_miss()
	await _test_reactions_with_reduce_motion()
	await _test_reaction_sprites()
	await _test_saw_drawn_over_log()
	await _test_wood_counter_visibility()
	print("test_sawing_strip: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + what)


## La franja va en un contenedor de 1920x1080 (root.size no se respeta en headless).
func _mount(host_size: Vector2 = Vector2(1920, 1080)) -> Array:
	var host := Control.new()
	host.size = host_size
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


## #180: the art fills the whole strip at any aspect (2520x1080: no empty sides;
## 1920x1200: no empty band on top). The composition stays centred at an integer scale.
func _test_fills_any_aspect() -> void:
	for host_size in [Vector2(2520, 1080), Vector2(1920, 1200), Vector2(1920, 1080), Vector2(1280, 720)]:
		var mounted := await _mount(host_size)
		var strip: Control = mounted[1]
		var view: TextureRect = strip.get_node("PixelView")
		# Under one screen pixel of slack: 26.7 % of 1080 is 288.36 px.
		var covers: bool = view.position.x <= 0.0 and view.position.x + view.size.x >= strip.size.x - 1.0 			and view.position.y < 1.0 and view.position.y + view.size.y >= strip.size.y - 1.0
		_check(covers, "%s: the art covers the whole strip (view %s at %s, strip %s)" % [host_size, view.size, view.position, strip.size])
		var scale: int = strip.get_pixel_scale()
		var viewport: SubViewport = strip.get_node("PixelViewport")
		_check(Vector2(viewport.size * scale).is_equal_approx(view.size), "%s: integer scale x%d of a %s viewport" % [host_size, scale, viewport.size])
		var panel: Control = strip.get_node("Overlay/LeftPanel")
		var bar: Control = strip.get_node("Overlay/BarFrame")
		var centre: float = bar.position.x + bar.size.x * 0.5
		_check(absf(centre - strip.size.x * 0.5) <= scale, "%s: the composition stays centred (bar centre %.1f)" % [host_size, centre])
		_check(panel.position.y >= 0.0, "%s: panels stay inside the strip" % host_size)
		var fill: Sprite2D = strip.get_node("PixelViewport/BackgroundFill")
		_check(fill.texture_repeat == CanvasItem.TEXTURE_REPEAT_MIRROR and fill.region_enabled, "%s: the extra area repeats the approved forest, mirrored" % host_size)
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
	_check(strip.get_log_state() == &"split", "demo: al cortar la madera el tronco se parte")
	host.free()


# ------------------------------------------------------------ reacciones del tronco
# Comentario del equipo: al acertar, el tronco se parte (dos mitades que caen, con
# astillas) y entra uno nuevo; al fallar, la sierra se atasca y rebota en rojo, el
# tronco tiembla y queda una grieta. Todo dentro de la pausa y sin decidir nada.

## Sprites aprobados de make_sprites.py: no pueden cambiar (md5 del 1/12).
const APPROVED_MD5 := {
	"arm_left.png": "b4928ce0325a8790388f5d0236194cce",
	"arm_right.png": "98612e5dd96779778cf0757cb999e280",
	"bg.png": "d3a689a4b864a1d7caaf506cab4ec70c",
	"icon_log.png": "14a14491626c0d91942a213654d36cf7",
	"log_cut.png": "cbf1160e3b15a73c71d2bdef2521fcb3",
	"log_dome.png": "d6dbd125864d00d3e8f7fc7a056033f1",
	"log_pile.png": "d43e2e9e543a79745fb204735a65f916",
	"loose_log.png": "65fdb1d0f43356d5901f255965347a11",
	"saw.png": "8aa682235fa8d412b2700b84c9083547",
	"sawdust.png": "e9f35b1ed1dd995c0da74584fb63ecc0",
	"sawdust_pose.png": "32dda17cb44c0d91d0a627a47664d9ed",
}
const NEW_SPRITES := ["log_half_left.png", "log_half_right.png", "log_crack.png", "splinter.png"]


func _n(strip: Control, path: String) -> Node:
	return strip.get_node("PixelViewport/" + path)


## Parte de la secuencia de acierto en que caen las mitades (SPLIT_SHARE de la franja).
const HIT_SPLIT_SHARE := 0.55


func _test_log_break_on_hit() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var dome: Sprite2D = _n(strip, "LogDome")
	var cut: Sprite2D = _n(strip, "LogCut")
	var left: Sprite2D = _n(strip, "LogHalves/HalfLeft")
	var right: Sprite2D = _n(strip, "LogHalves/HalfRight")
	var splinters: CPUParticles2D = _n(strip, "Splinters")
	strip.reaction_self_timed = false
	_check(strip.get_log_state() == &"whole" and dome.visible and cut.visible and not left.visible and not right.visible, "abre con el tronco entero")
	var rest_left: Vector2 = left.position
	var rest_right: Vector2 = right.position
	strip.play_log_break(2.0)
	var d: float = strip.get_reaction_seconds()
	_check(d > 0.0 and d <= 2.0, "acierto: la secuencia cabe en la pausa de 2 s (%.2f s)" % d)
	_check(strip.get_log_state() == &"split", "acierto: el tronco se parte en cuanto se corta")
	_check(left.visible and right.visible and not dome.visible and not cut.visible, "acierto: dos mitades reemplazan al tronco entero")
	_check(splinters.emitting, "acierto: saltan astillas")
	strip.seek_reaction(d * 0.3)
	_check(strip.get_log_state() == &"split", "acierto: a mitad de la caída siguen las mitades")
	_check(left.position.x < rest_left.x - 2.0 and right.position.x > rest_right.x + 2.0, "acierto: las mitades se separan (%s / %s)" % [left.position, right.position])
	_check(left.position.y > rest_left.y and right.position.y > rest_right.y, "acierto: las mitades caen")
	_check(left.rotation < 0.0 and right.rotation > 0.0, "acierto: cada mitad se vuelca hacia su lado")
	strip.seek_reaction(d * 0.7)
	_check(strip.get_log_state() == &"entering", "acierto: después entra un tronco nuevo")
	_check(dome.visible and cut.visible and not left.visible and not right.visible, "acierto: el tronco nuevo reemplaza a las mitades")
	_check(dome.position != Vector2.ZERO, "acierto: el tronco nuevo todavía está entrando")
	# Usuario, 2/12: sube desde abajo, por detrás de la sierra, entero y sin fundido; nunca
	# baja desde arriba ni queda por encima de su sitio.
	var start: float = d * (HIT_SPLIT_SHARE + 0.01)
	strip.seek_reaction(start)
	_check(strip.get_log_state() == &"entering" and dome.position.y >= 12.0, "acierto: el tronco nuevo empieza abajo, tras la sierra (%s)" % dome.position)
	var lowest_above: float = 0.0
	var faded: bool = false
	for i in 40:
		strip.seek_reaction(start + (d - start) * i / 40.0)
		if strip.get_log_state() == &"entering":
			lowest_above = minf(lowest_above, dome.position.y)
			faded = faded or dome.modulate.a < 1.0 or cut.modulate.a < 1.0 or cut.position.y > 3.0
	_check(lowest_above >= 0.0, "acierto: el tronco nunca queda por encima de su sitio (%.0f)" % lowest_above)
	_check(not faded, "acierto: el tronco sube entero, sin fundido, y el borde de la cara cortada sigue tras la sierra")
	strip.seek_reaction(d + 0.01)
	_check(strip.get_log_state() == &"whole", "acierto: al terminar queda un tronco entero")
	_check(dome.position == Vector2.ZERO and cut.position == Vector2.ZERO and is_equal_approx(dome.modulate.a, 1.0), "acierto: el tronco nuevo queda en su sitio")
	strip.play_log_break(0.5)
	_check(strip.get_reaction_seconds() <= 0.5, "acierto: con una pausa corta la secuencia se acorta")
	strip.play_log_break(0.0)
	_check(strip.get_log_state() == &"whole", "acierto: sin pausa no hay animación (queda el tronco nuevo)")
	# Sin quien la mueva, la franja avanza sola con _process.
	strip.reaction_self_timed = true
	strip.play_log_break(2.0)
	strip._process(strip.get_reaction_seconds() * 0.3)
	_check(left.position.x < rest_left.x - 2.0, "acierto: sola, la franja anima con su propio reloj")
	strip.finish_reaction()
	_check(strip.get_log_state() == &"whole" and not left.visible, "finish_reaction salta al final")
	mounted[0].free()


func _test_jam_on_miss() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var rig: Node2D = _n(strip, "SawRig")
	var dome: Sprite2D = _n(strip, "LogDome")
	var crack: Sprite2D = _n(strip, "LogCrack")
	strip.reaction_self_timed = false
	_check(not crack.visible and not strip.is_saw_jammed(), "abre sin grieta ni sierra atascada")
	strip.play_jam(2.0)
	var d: float = strip.get_reaction_seconds()
	_check(d > 0.0 and d <= 2.0, "fallo: la reacción cabe en la pausa (%.2f s)" % d)
	_check(strip.get_log_state() == &"jammed" and strip.is_saw_jammed(), "fallo: la sierra se atasca")
	var tint: Color = strip.get_saw_tint()
	_check(tint.r > 0.9 and tint.g < 0.6 and tint.b < 0.6, "fallo: la hoja se pone roja (%s)" % tint)
	var rig_moved := false
	var log_moved := false
	for i in 12:
		strip.seek_reaction(d * (0.05 + i * 0.07))
		rig_moved = rig_moved or rig.position != Vector2.ZERO
		log_moved = log_moved or dome.position.x != 0.0
	_check(rig_moved, "fallo: la sierra rebota")
	_check(log_moved, "fallo: el tronco tiembla")
	_check(crack.visible, "fallo: aparece una grieta en el tronco")
	strip.seek_reaction(d + 0.01)
	_check(strip.get_log_state() == &"cracked" and not strip.is_saw_jammed(), "fallo: al terminar la sierra se suelta")
	_check(rig.position == Vector2.ZERO and dome.position == Vector2.ZERO and strip.get_saw_tint() == Color.WHITE, "fallo: sierra centrada, tronco quieto y hoja normal")
	_check(crack.visible, "fallo: la grieta queda marcada")
	strip.play_log_break(1.0)
	strip.finish_reaction()
	_check(not crack.visible and strip.get_log_state() == &"whole", "el tronco nuevo llega sin grieta")
	strip.play_jam(1.0)
	strip.finish_reaction()
	strip.reset_log()
	_check(not crack.visible and strip.get_log_state() == &"whole", "reset_log deja un tronco limpio")
	mounted[0].free()


func _test_reactions_with_reduce_motion() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var rig: Node2D = _n(strip, "SawRig")
	var dome: Sprite2D = _n(strip, "LogDome")
	var left: Sprite2D = _n(strip, "LogHalves/HalfLeft")
	var right: Sprite2D = _n(strip, "LogHalves/HalfRight")
	strip.reaction_self_timed = false
	strip.reduce_motion = true
	strip.play_log_break(2.0)
	var d: float = strip.get_reaction_seconds()
	_check(not (_n(strip, "Splinters") as CPUParticles2D).emitting, "reduce_motion: sin astillas")
	var poses := {}
	for t in [0.0, 0.1, 0.25, 0.4]:
		strip.seek_reaction(d * t)
		poses[[left.position, right.position, left.rotation, right.rotation]] = true
	_check(strip.get_log_state() == &"split" and left.visible and right.visible, "reduce_motion: el tronco partido se ve igual")
	_check(poses.size() == 1 and left.rotation == 0.0, "reduce_motion: las mitades no se mueven (%d poses)" % poses.size())
	_check(right.position.x - left.position.x > 4.0, "reduce_motion: las mitades quedan separadas, quietas")
	strip.seek_reaction(d * 0.7)
	_check(strip.get_log_state() == &"entering" and dome.position == Vector2.ZERO and is_equal_approx(dome.modulate.a, 1.0), "reduce_motion: el tronco nuevo aparece sin deslizarse")
	strip.play_jam(2.0)
	d = strip.get_reaction_seconds()
	var still := true
	for i in 10:
		strip.seek_reaction(d * i * 0.1)
		still = still and rig.position == Vector2.ZERO and dome.position == Vector2.ZERO
	_check(still, "reduce_motion: la sierra no rebota ni el tronco tiembla")
	_check(strip.is_saw_jammed() and strip.get_saw_tint().g < 0.6 and (_n(strip, "LogCrack") as CanvasItem).visible, "reduce_motion: el fallo se ve igual (hoja roja y grieta)")
	mounted[0].free()


func _test_reaction_sprites() -> void:
	var dir := "res://game/presentation/sawing/assets/"
	var same := true
	for file: String in APPROVED_MD5:
		var md5 := FileAccess.get_md5(dir + file)
		if md5 != APPROVED_MD5[file]:
			same = false
			push_error("%s cambió (%s)" % [file, md5])
	_check(same, "los sprites aprobados no cambian")
	for file: String in NEW_SPRITES:
		_check(ResourceLoader.exists(dir + file) and load(dir + file) is Texture2D, "sprite nuevo de make_sprites.py: %s" % file)
	var src := FileAccess.get_file_as_string("res://game/presentation/sawing/assets_src/make_sprites.py")
	var all_named := true
	for file: String in NEW_SPRITES:
		all_named = all_named and src.contains('"%s"' % file)
	_check(all_named, "make_sprites.py genera los sprites nuevos")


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
	strip.reaction_self_timed = false
	strip.play_log_break(2.0)
	strip.seek_reaction(strip.get_reaction_seconds() * 0.3)
	for log_part in log_parts:
		_check(_drawn_after(rig, log_part), "tronco partido: la sierra sigue delante de %s" % log_part.name)
	strip.play_jam(2.0)
	strip.seek_reaction(strip.get_reaction_seconds() * 0.3)
	for log_part in log_parts:
		_check(_drawn_after(rig, log_part), "sierra atascada: sigue delante de %s" % log_part.name)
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
## A15-014 (T-307): wood counter panel can be hidden while idle so no misleading
## 'Maderas: 0/5' goal shows before a meeting starts.
func _test_wood_counter_visibility() -> void:
	var mounted := await _mount()
	var strip: Control = mounted[1]
	var right_panel: Control = strip.get_node("Overlay/RightPanel")
	var right_outline: Control = strip.get_node("Overlay/RightOutline")
	_check(strip.has_method(&"set_wood_counter_visible") and strip.has_method(&"is_wood_counter_visible"),
		"strip exposes set_wood_counter_visible / is_wood_counter_visible")
	if strip.has_method(&"set_wood_counter_visible") and strip.has_method(&"is_wood_counter_visible"):
		_check(strip.call(&"is_wood_counter_visible") and right_panel.visible and right_outline.visible,
			"wood counter is visible by default on standalone strip")
		strip.call(&"set_wood_counter_visible", false)
		_check(not strip.call(&"is_wood_counter_visible") and not right_panel.visible and not right_outline.visible,
			"set_wood_counter_visible(false) hides right panel and outline")
		strip.call(&"set_wood_counter_visible", true)
		_check(strip.call(&"is_wood_counter_visible") and right_panel.visible and right_outline.visible,
			"set_wood_counter_visible(true) restores right panel and outline")
	mounted[0].free()
