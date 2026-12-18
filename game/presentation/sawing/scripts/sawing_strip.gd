extends Control
## Franja pixel del minijuego de aserrar (R4-19, parte visual), idéntica al mock
## (r4-kit/sawing_reference/SAWING_UI_SPEC.md).
##
## Solo dibuja el estado que recibe: progreso de la madera actual, maderas y meta.
## No decide victoria, empate ni ventaja: quien la compone llama a los métodos
## públicos y reenvía el resultado con `report_result()` (contrato R4-18, #23).
## Es una vista independiente: `sawing_minigame.tscn` («El Aserrador») no la usa
## todavía; integrarla es una decisión aparte (ver README).
##
## Arte pixel en un SubViewport de 480x72 mostrado con escala entera (x4 a 1080p)
## y filtro Nearest. Paneles, textos y barra son Controls a resolución completa.

## Resultado final, tal como lo decidió quien llama a `report_result()`.
signal match_finished(winner: StringName, player_woods: int, opponent_woods: int)
## Cancelación: `&"player"` (Esc) o `&"system"` (`cancel()`). No le sigue `match_finished`.
signal match_cancelled(reason: StringName)
## Intención del jugador: un golpe de sierra (-1 izquierda, 1 derecha). Lo interpreta la lógica.
signal stroke_input(direction: int)

const NATIVE_SIZE := Vector2i(480, 72)
## Rectángulos del mock medidos sobre la franja a 1920x288 (escala x4). Se reescalan con la escala entera.
const REF_SCALE := 4.0
const LEFT_PANEL_RECT := Rect2(33, 0, 518, 62)
const LEFT_ICON_POS := Vector2(18, 11)
const TITLE_POS := Vector2(84, 6)
const NAME_POS := Vector2(243, 6)
const BAR_RECT := Rect2(688, 10, 543, 45)
const RIGHT_PANEL_RECT := Rect2(1591, 12, 295, 62)
const RIGHT_ICON_POS := Vector2(16, 10)
const WOOD_LABEL_POS := Vector2(77, 7)
const ICON_SCALE := 4.0
const FONT_SIZE := 42 # Jersey 10 (OFL): pixel font con dígitos claros

const COLOR_TEXT := Color("#f8f8f8")
const COLOR_LIME := Color("#c8e880")
const COLOR_OUTLINE := Color("#2b2a3d")
const COLOR_LEFT_BG := Color("#283442")
const COLOR_LEFT_BORDER := Color("#747186")
const COLOR_RIGHT_BG := Color("#26273b")
const COLOR_RIGHT_BORDER := Color("#ddc9cd")
const COLOR_BAR_BORDER := Color("#a59daa")
const COLOR_BAR_TRACK := Color("#434054")
const COLOR_BAR_FILL := Color("#82df54")
const COLOR_BAR_FILL_HI := Color("#a6e866")

## Fracción del alto de la pantalla que ocupa la franja (240/901 en el mock).
@export_range(0.15, 0.5, 0.001) var strip_height_ratio: float = 0.267 # PROVISIONAL (R5: alto de la franja)
## Desplazamiento máximo de la sierra en cada golpe, en pixeles nativos.
@export_range(0, 16, 1) var saw_travel: int = 6 # PROVISIONAL (R5-09: sensación del aserrado)
## Duración de un golpe de sierra (ida y vuelta).
@export_range(0.05, 1.0, 0.01) var stroke_seconds: float = 0.18 # PROVISIONAL (R5-09)
## Lee ← → (`ui_left` / `ui_right`) y emite `stroke_input`. Reemplazable cuando R1 cree `saw_*`.
@export var read_keyboard: bool = true # PROVISIONAL (R5-09: controles)
## Esc (`ui_cancel`) emite `match_cancelled(&"player")`.
@export var cancel_with_escape: bool = true # PROVISIONAL (R5-09: ¿se puede rendir?)
## Sin animación de sierra ni partículas (accesibilidad y pose fija de comparación).
## Las reacciones del tronco se siguen viendo, pero quietas.
@export var reduce_motion: bool = false
## Duración máxima del tronco partido + tronco nuevo al acertar. Si quien llama
## da menos tiempo (la pausa), se acorta. # PROVISIONAL (R5: ritmo)
@export_range(0.1, 5.0, 0.05) var break_seconds: float = 1.4
## Duración máxima del atasco al fallar (sierra que rebota, tronco que tiembla). # PROVISIONAL (R5)
@export_range(0.1, 5.0, 0.05) var jam_seconds: float = 0.9
## true: la reacción avanza sola con `_process`. false: quien la usa la mueve con
## `seek_reaction(segundos)` (El Aserrador, que lleva su propio reloj con `advance`).
@export var reaction_self_timed: bool = true

## Reacción del tronco en curso.
enum Fx { NONE, BREAK, JAM }
## Parte de la secuencia de acierto en que caen las mitades; el resto entra el tronco nuevo.
const SPLIT_SHARE := 0.55
## Parte de la secuencia de acierto en que el tronco nuevo ya llegó y descansa.
const ENTER_SHARE := 0.3
## El tronco nuevo sube desde abajo (usuario, 2/12: bajando desde arriba se veía
## mocho). Empieza ENTER_DEPTH pixeles nativos más abajo, escondido tras la sierra (la
## parte de arriba del tronco ocupa y 16-38 y la sierra la tapa de y 30 a 59), sube
## entero frenando y se asienta en su sitio. Sin rebote: si se pasara, con la sierra
## abajo al final del corte se vería una rendija de cielo bajo el tronco.
const ENTER_DEPTH := 16.0
## La cara cortada de abajo (y 51-72) baja como mucho esto, para que su borde de arriba
## siga tapado por la hoja (opaca hasta y 55) y no se vea un trozo suelto.
const CUT_MAX_DROP := 3.0
## Tinte de la sierra atascada: multiplica la hoja gris hasta un rojo.
const JAM_TINT := Color(1.0, 0.32, 0.28)
## Separación de las mitades con reduce_motion (pixeles nativos, sin movimiento).
const STILL_SPLIT_GAP := 4.0

var _progress: float = 0.0
var _woods: int = 0
var _goal: int = 5 # PROVISIONAL (R5-09: meta por defecto)
var _wood_counter_visible: bool = true
var _initial_advantage: float = 0.0 # PROVISIONAL (R5-09): lo calcula R2; la vista solo lo guarda
var _opponent_rhythm: float = 0.0 # PROVISIONAL (R5-09): maderas/s del oponente; la vista solo lo guarda
var _pixel_scale: int = 1
var _stroke_tween: Tween
var _fx: Fx = Fx.NONE
var _fx_time: float = 0.0
var _fx_seconds: float = 0.0
var _cracked: bool = false
var _half_rest: Array[Vector2] = []

@onready var _pixel_view: TextureRect = $PixelView
@onready var _viewport: SubViewport = $PixelViewport
@onready var _background_fill: Sprite2D = $PixelViewport/BackgroundFill
@onready var _saw_rig: Node2D = $PixelViewport/SawRig
@onready var _pose_dust: Sprite2D = $PixelViewport/PoseDust
@onready var _dust: CPUParticles2D = $PixelViewport/DustParticles
@onready var _loose_logs: Node2D = $PixelViewport/LooseLogs
@onready var _saw: Sprite2D = $PixelViewport/SawRig/Saw
@onready var _log_dome: Sprite2D = $PixelViewport/LogDome
@onready var _log_cut: Sprite2D = $PixelViewport/LogCut
@onready var _log_crack: Sprite2D = $PixelViewport/LogCrack
@onready var _half_left: Sprite2D = $PixelViewport/LogHalves/HalfLeft
@onready var _half_right: Sprite2D = $PixelViewport/LogHalves/HalfRight
@onready var _splinters: CPUParticles2D = $PixelViewport/Splinters
@onready var _left_outline: Panel = $Overlay/LeftOutline
@onready var _right_outline: Panel = $Overlay/RightOutline
@onready var _left_panel: Panel = $Overlay/LeftPanel
@onready var _left_icon: TextureRect = $Overlay/LeftPanel/Icon
@onready var _title_label: Label = $Overlay/LeftPanel/TitleLabel
@onready var _name_label: Label = $Overlay/LeftPanel/NameLabel
@onready var _bar_frame: Panel = $Overlay/BarFrame
@onready var _bar_inner: Panel = $Overlay/BarFrame/Inner
@onready var _bar: ProgressBar = $Overlay/BarFrame/Inner/Bar
@onready var _right_panel: Panel = $Overlay/RightPanel
@onready var _right_icon: TextureRect = $Overlay/RightPanel/Icon
@onready var _wood_label: Label = $Overlay/RightPanel/WoodLabel


func _ready() -> void:
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	anchor_top = 1.0 - strip_height_ratio
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0
	_pixel_view.texture = _viewport.get_texture()
	_half_rest = [_half_left.position, _half_right.position]
	_apply_styles()
	resized.connect(_layout)
	_layout()
	_refresh()


func _process(delta: float) -> void:
	if reaction_self_timed and _fx != Fx.NONE:
		seek_reaction(_fx_time + delta)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if cancel_with_escape and event.is_action_pressed(&"ui_cancel"):
		accept_event()
		cancel(&"player")
	elif read_keyboard and event.is_action_pressed(&"ui_left"):
		accept_event()
		stroke_input.emit(-1)
	elif read_keyboard and event.is_action_pressed(&"ui_right"):
		accept_event()
		stroke_input.emit(1)


# ------------------------------------------------------------ API pública

## Fija todos los parámetros de entrada de una vez. Valores fuera de rango se recortan.
func configure(progress: float, woods: int, goal: int, initial_advantage: float, opponent_rhythm: float) -> void:
	_goal = maxi(1, goal)
	_woods = clampi(woods, 0, 999)
	_progress = clampf(progress, 0.0, 1.0)
	_initial_advantage = initial_advantage
	_opponent_rhythm = maxf(0.0, opponent_rhythm)
	_refresh()


## Progreso de la madera que se está cortando, de 0 a 1.
func set_progress(value: float) -> void:
	_progress = clampf(value, 0.0, 1.0)
	_refresh()


## Maderas del jugador y meta («Maderas: n/meta»). `goal <= 0` conserva la meta actual.
func set_woods(current: int, goal: int = 0) -> void:
	if goal > 0:
		_goal = goal
	_woods = clampi(current, 0, 999)
	_refresh()


## Shows or hides the right-hand wood counter panel (hidden when no meeting is active).
func set_wood_counter_visible(visible_flag: bool) -> void:
	_wood_counter_visible = visible_flag
	_refresh()


func is_wood_counter_visible() -> bool:
	return _wood_counter_visible


## Texto verde del panel izquierdo: «Minijuego: <title>». Por defecto «Aserrar maderas» (mock).
func set_title(title: String) -> void:
	_name_label.text = title


func get_title() -> String:
	return _name_label.text


## Ventaja inicial en maderas (la calcula R2). Se guarda para la lógica; la vista aún no la dibuja.
func set_initial_advantage(woods: float) -> void: # PROVISIONAL (R5-09)
	_initial_advantage = woods


## Ritmo del oponente en maderas por segundo. Se guarda para la lógica; la vista aún no lo dibuja.
func set_opponent_rhythm(woods_per_second: float) -> void: # PROVISIONAL (R5-09)
	_opponent_rhythm = maxf(0.0, woods_per_second)


## Anima un golpe de sierra hacia `direction` (-1 o 1) con un estallido de aserrín.
func play_stroke(direction: int) -> void:
	_pose_dust.visible = false
	if _fx == Fx.JAM:
		finish_reaction()   # the saw comes free before the next stroke
	if reduce_motion:
		return
	var dir := signi(direction) if direction != 0 else 1
	if _stroke_tween:
		_stroke_tween.kill()
	_stroke_tween = create_tween()
	_stroke_tween.tween_property(_saw_rig, ^"position:x", float(dir * saw_travel), stroke_seconds * 0.5)
	_stroke_tween.tween_property(_saw_rig, ^"position:x", 0.0, stroke_seconds * 0.5)
	_dust.direction = Vector2(-dir * 0.6, -1.0)
	_dust.restart()


## Pose quieta: sierra centrada y aserrín pintado, sin partículas (pose de comparación con el mock).
func show_still_pose() -> void:
	if _stroke_tween:
		_stroke_tween.kill()
	_saw_rig.position = Vector2.ZERO
	_dust.emitting = false
	_pose_dust.visible = true


## Acierto (lo decide quien llama): el tronco se parte en dos mitades que se separan y
## caen entre astillas, y entra un tronco nuevo. Dura `break_seconds`, o menos si
## [param available_seconds] (la pausa) es menor; con 0 salta al tronco nuevo.
func play_log_break(available_seconds: float = -1.0) -> void:
	_start_fx(Fx.BREAK, break_seconds, available_seconds)
	_cracked = false
	if _fx == Fx.NONE:
		return
	if reduce_motion:
		_splinters.emitting = false
	else:
		_splinters.restart()
		_dust.direction = Vector2(0.0, -1.0)
		_dust.restart()


## Fallo (lo decide quien llama): la sierra se atasca con la hoja en rojo y rebota, el
## tronco tiembla y queda una grieta hasta que llegue un tronco nuevo. Dura
## `jam_seconds`, o menos si [param available_seconds] es menor.
func play_jam(available_seconds: float = -1.0) -> void:
	if _stroke_tween:
		_stroke_tween.kill()
	_dust.emitting = false
	_cracked = true
	_start_fx(Fx.JAM, jam_seconds, available_seconds)


## Lleva la reacción en curso al instante [param seconds] desde que empezó. Lo que se
## ve depende solo de ese instante (no de cuántos frames hubo). Al llegar al final la
## termina (`finish_reaction`).
func seek_reaction(seconds: float) -> void:
	if _fx == Fx.NONE:
		return
	_fx_time = maxf(seconds, 0.0)
	if _fx_time >= _fx_seconds:
		finish_reaction()
	else:
		_apply_fx()


## Salta al final de la reacción: tronco nuevo entero tras un acierto; sierra suelta,
## hoja normal y grieta marcada tras un fallo.
func finish_reaction() -> void:
	if _fx == Fx.JAM:
		_saw_rig.position = Vector2.ZERO
	_fx = Fx.NONE
	_fx_time = 0.0
	_apply_fx()


## Tronco limpio, sin grieta ni reacción (una reunión nueva).
func reset_log() -> void:
	_cracked = false
	finish_reaction()


## &"whole" (entero), &"cracked" (entero con la grieta de un fallo), &"split" (las
## mitades caen), &"entering" (llega el tronco nuevo) o &"jammed" (sierra atascada).
func get_log_state() -> StringName:
	match _fx:
		Fx.BREAK:
			return &"split" if _fx_time < _fx_seconds * SPLIT_SHARE else &"entering"
		Fx.JAM:
			return &"jammed"
	return &"cracked" if _cracked else &"whole"


## Segundos que dura la reacción en curso (0 sin reacción).
func get_reaction_seconds() -> float:
	return _fx_seconds if _fx != Fx.NONE else 0.0


func is_saw_jammed() -> bool:
	return _fx == Fx.JAM


## Color con que se pinta la sierra: blanco (normal) o rojo (atascada).
func get_saw_tint() -> Color:
	return _saw.modulate


## Reenvía el resultado que decidió la lógica (R2/R4-core). Esta escena no lo calcula.
func report_result(winner: StringName, player_woods: int, opponent_woods: int) -> void:
	match_finished.emit(winner, player_woods, opponent_woods)


## Cancela desde fuera (R1) o por Esc. Emite `match_cancelled(reason)`.
func cancel(reason: StringName = &"system") -> void:
	if _stroke_tween:
		_stroke_tween.kill()
	match_cancelled.emit(reason)


func get_progress() -> float:
	return _progress


func get_woods() -> int:
	return _woods


func get_goal() -> int:
	return _goal


func get_initial_advantage() -> float:
	return _initial_advantage


func get_opponent_rhythm() -> float:
	return _opponent_rhythm


func get_wood_text() -> String:
	return _wood_label.text


## Escala entera con la que se muestra el arte de 480x72 (el SubViewport crece para
## llenar la franja en cualquier proporción; la composición del mock sigue centrada).
func get_pixel_scale() -> int:
	return _pixel_scale


## Cuántos troncos sueltos se ven junto a la pila (uno por madera, hasta 5).
func get_visible_loose_logs() -> int:
	var count := 0
	for log_sprite in _loose_logs.get_children():
		if (log_sprite as CanvasItem).visible:
			count += 1
	return count


# ------------------------------------------------------------ interno

func _refresh() -> void:
	if not is_node_ready():
		return
	_bar.value = _progress * 100.0
	_wood_label.text = "Maderas: %d/%d" % [_woods, _goal]
	_right_panel.visible = _wood_counter_visible
	_right_outline.visible = _wood_counter_visible
	var logs := _loose_logs.get_children()
	for i in logs.size():
		(logs[i] as CanvasItem).visible = i < mini(_woods, logs.size())


func _layout() -> void:
	var scale_i := maxi(1, floori(size.y / float(NATIVE_SIZE.y)))
	if size.x > 0.0:
		scale_i = mini(scale_i, maxi(1, floori(size.x / float(NATIVE_SIZE.x))))
	_pixel_scale = scale_i
	# The viewport grows past 480x72 to fill the whole strip at any aspect (#180): the
	# mock composition stays centred at the bottom and the extra area repeats the
	# approved forest, mirrored (BackgroundFill). Under 1 px of slack is not filled.
	var native := Vector2i(
		maxi(NATIVE_SIZE.x, ceili((size.x - 1.0) / scale_i)),
		maxi(NATIVE_SIZE.y, ceili((size.y - 1.0) / scale_i)))
	var shift := Vector2i((native.x - NATIVE_SIZE.x) / 2, native.y - NATIVE_SIZE.y)
	_viewport.size = native
	_viewport.canvas_transform = Transform2D(0.0, Vector2(shift))
	_background_fill.position = -Vector2(shift)
	_background_fill.region_rect = Rect2(-Vector2(shift), Vector2(native))
	var view_size := Vector2(native * scale_i)
	_pixel_view.position = Vector2(floorf((size.x - view_size.x) * 0.5), size.y - view_size.y)
	_pixel_view.size = view_size
	var origin := _pixel_view.position + Vector2(shift * scale_i)
	var k := scale_i / REF_SCALE
	_place(_left_panel, LEFT_PANEL_RECT, origin, k)
	_place(_bar_frame, BAR_RECT, origin, k)
	_place(_right_panel, RIGHT_PANEL_RECT, origin, k)
	var outline := roundf(3.0 * k)
	for pair: Array in [[_left_outline, _left_panel], [_right_outline, _right_panel]]:
		var back: Control = pair[0]
		var front: Control = pair[1]
		back.position = front.position - Vector2(outline, outline)
		back.size = front.size + Vector2(outline, outline) * 2.0
	var inset := roundf(3.0 * k)
	_bar_inner.position = Vector2(inset, inset)
	_bar_inner.size = _bar_frame.size - Vector2(inset, inset) * 2.0
	var inner_pad := roundf(5.0 * k)
	_bar.position = Vector2(inner_pad, inner_pad)
	_bar.size = _bar_inner.size - Vector2(inner_pad, inner_pad) * 2.0
	var icon_size := Vector2(_left_icon.texture.get_size()) * ICON_SCALE * k
	_left_icon.position = (LEFT_ICON_POS * k).round()
	_left_icon.size = icon_size
	_right_icon.position = (RIGHT_ICON_POS * k).round()
	_right_icon.size = icon_size
	var font_size := maxi(8, roundi(FONT_SIZE * k))
	for label: Label in [_title_label, _name_label, _wood_label]:
		label.add_theme_font_size_override(&"font_size", font_size)
	_title_label.position = (TITLE_POS * k).round()
	_name_label.position = (NAME_POS * k).round()
	_wood_label.position = (WOOD_LABEL_POS * k).round()


func _start_fx(kind: Fx, max_seconds: float, available_seconds: float) -> void:
	_fx = kind
	_fx_time = 0.0
	_fx_seconds = max_seconds if available_seconds < 0.0 else minf(max_seconds, available_seconds)
	if _fx_seconds <= 0.0:
		finish_reaction()
	else:
		_apply_fx()


## Pinta la reacción en el instante `_fx_time`: una función pura del tiempo, así el
## resultado no depende de los frames. Sin reacción, deja el tronco en reposo.
func _apply_fx() -> void:
	var log_offset := Vector2.ZERO
	var log_alpha := 1.0
	var rig_offset := Vector2.ZERO
	var halves := false
	var whole := true
	var u: float = _fx_time / _fx_seconds if _fx != Fx.NONE and _fx_seconds > 0.0 else 1.0
	_saw.modulate = JAM_TINT if _fx == Fx.JAM else Color.WHITE
	match _fx:
		Fx.BREAK:
			if u < SPLIT_SHARE:
				halves = true
				whole = false
				_pose_halves(u / SPLIT_SHARE)
			elif not reduce_motion:
				# The new log rises whole from behind the saw and settles (user, 2/12).
				var w: float = clampf((u - SPLIT_SHARE) / ENTER_SHARE, 0.0, 1.0)
				log_offset = Vector2(0.0, roundf(_enter_offset(w)))
		Fx.JAM:
			if not reduce_motion:
				# The saw bounces back off the log and settles; the log shakes.
				var fade: float = 1.0 - u
				rig_offset = Vector2(roundf(3.0 * sin(u * TAU * 3.0) * fade), -roundf(3.0 * absf(sin(u * TAU * 1.5)) * fade))
				log_offset = Vector2(roundf(1.5 * sin(u * TAU * 5.0) * fade), 0.0)
	_half_left.visible = halves
	_half_right.visible = halves
	if not halves:
		_half_left.position = _half_rest[0]
		_half_right.position = _half_rest[1]
		_half_left.rotation = 0.0
		_half_right.rotation = 0.0
	for part: Sprite2D in [_log_dome, _log_cut, _log_crack]:
		part.position = log_offset
		part.modulate.a = log_alpha
	_log_cut.position.y = minf(log_offset.y, CUT_MAX_DROP)
	_log_dome.visible = whole
	_log_cut.visible = whole
	_log_crack.visible = whole and _cracked
	if _fx == Fx.JAM:
		_saw_rig.position = rig_offset


## Desplazamiento vertical del tronco nuevo a [param w] (0-1) de su entrada: sube desde
## ENTER_DEPTH (abajo, tras la sierra) frenando hasta su sitio.
func _enter_offset(w: float) -> float:
	return ENTER_DEPTH * pow(1.0 - w, 3.0)


## Las dos mitades a [param v] (0-1) de su caída: se separan, se vuelcan hacia fuera y
## se desvanecen al final. Con reduce_motion quedan quietas y un poco separadas.
func _pose_halves(v: float) -> void:
	if reduce_motion:
		_half_left.position = _half_rest[0] + Vector2(-STILL_SPLIT_GAP * 0.5, 0.0)
		_half_right.position = _half_rest[1] + Vector2(STILL_SPLIT_GAP * 0.5, 0.0)
		_half_left.rotation = 0.0
		_half_right.rotation = 0.0
		_half_left.modulate.a = 1.0
		_half_right.modulate.a = 1.0
		return
	var out: float = 1.0 - (1.0 - v) * (1.0 - v)   # quick pop outwards, then slows
	var fall: float = 22.0 * v * v                  # gravity
	var alpha: float = clampf((1.0 - v) / 0.35, 0.0, 1.0)
	_half_left.position = _half_rest[0] + Vector2(roundf(-16.0 * out), roundf(fall))
	_half_right.position = _half_rest[1] + Vector2(roundf(16.0 * out), roundf(fall))
	_half_left.rotation = -0.5 * v
	_half_right.rotation = 0.5 * v
	_half_left.modulate.a = alpha
	_half_right.modulate.a = alpha


func _place(control: Control, ref_rect: Rect2, origin: Vector2, k: float) -> void:
	control.position = (origin + ref_rect.position * k).round()
	control.size = (ref_rect.size * k).round()


func _apply_styles() -> void:
	_left_outline.add_theme_stylebox_override(&"panel", _box(COLOR_OUTLINE, COLOR_OUTLINE, 0, 12))
	_right_outline.add_theme_stylebox_override(&"panel", _box(COLOR_OUTLINE, COLOR_OUTLINE, 0, 12))
	_left_panel.add_theme_stylebox_override(&"panel", _box(COLOR_LEFT_BG, COLOR_LEFT_BORDER, 3, 9))
	_right_panel.add_theme_stylebox_override(&"panel", _box(COLOR_RIGHT_BG, COLOR_RIGHT_BORDER, 4, 9))
	_bar_frame.add_theme_stylebox_override(&"panel", _box(COLOR_OUTLINE, COLOR_OUTLINE, 0, 12))
	var track := _box(COLOR_BAR_TRACK, COLOR_BAR_BORDER, 5, 9)
	_bar_inner.add_theme_stylebox_override(&"panel", track)
	var fill := _box(COLOR_BAR_FILL, COLOR_BAR_FILL_HI, 0, 4)
	fill.border_width_top = 4
	_bar.add_theme_stylebox_override(&"fill", fill)
	_bar.add_theme_stylebox_override(&"background", StyleBoxEmpty.new())
	_title_label.add_theme_color_override(&"font_color", COLOR_TEXT)
	_name_label.add_theme_color_override(&"font_color", COLOR_LIME)
	_wood_label.add_theme_color_override(&"font_color", COLOR_TEXT)


## Caja plana con borde, sin suavizado (bordes nítidos como el pixel art).
## El contorno oscuro de los paneles es otro Panel detrás (LeftOutline / RightOutline).
func _box(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = false
	return box
