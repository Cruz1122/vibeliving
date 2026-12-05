extends Control
## Contextual help of the tutorial, Driver.js style (TUT-001, TUT-012): it highlights
## one or more elements, shows a short instruction and waits. The player closes it
## with one key or with its button; it never pauses nor captures the game input.
##
## The view does NOT decide when a help shows or when its step is done: R1 (#110,
## #154) calls the methods below and keeps the "already seen" registry in the save.
## Texts arrive by injection (R5 catalog, #195): this scene never loads game/content.
## Public API: docs/contracts/presentation_tutorial.md.

## The help appeared on screen (R1 may record it as seen).
signal help_shown(help_id: StringName)
## The player closed the help (key or button). The help is now done.
signal help_dismissed(help_id: StringName)
## R1 reported the step done with complete_help(). The help is now done.
signal help_completed(help_id: StringName)
## The card left the screen (dismissed, completed, replaced or hidden by R1).
signal help_hidden(help_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MAX_HOLES: int = 6
const SIDES: Array[StringName] = [&"below", &"above", &"left", &"right"]

@export_group("Texts")
## Key that closes the help. # PROVISIONAL (R5: tecla para cerrar las ayudas)
## It must be a key no input action of the project uses: R1 maps Tab to open_phone and
## reads it in SessionFlow._input, which runs before this view (it is later in the tree),
## so Tab opened the phone instead of closing the help. Letters belong to El Aserrador
## (CTL-008) and LinkedOut's text fields, Enter to vibecoding (CTL-007). F1 is free.
@export var dismiss_key: Key = KEY_F1
## Text of the close button; {key} is the key name. # PROVISIONAL (R5: texto del botón)
@export var dismiss_text: String = "Entendido · {key}"
## Badge of a numbered step. # PROVISIONAL (R5: texto del contador de pasos)
@export var step_badge_format: String = "Paso {n} de {total}"
## Badge of a contextual tip (no step number). # PROVISIONAL (R5)
@export var tip_badge_text: String = "Ayuda"
## Badge shown for a moment when R1 completes the step. # PROVISIONAL (R5)
@export var completed_text: String = "¡Hecho!"

@export_group("Layout")
## Card width before the interface scale. # PROVISIONAL (R5: tamaño de las ayudas)
@export_range(360.0, 900.0, 10.0) var card_width: float = 680.0
## Where the card goes when nothing is highlighted (fraction of the screen, card center).
## # PROVISIONAL (R5: posición de las ayudas sin elemento)
@export var default_anchor: Vector2 = Vector2(0.5, 0.7)
## Band of the screen height (top, bottom fractions) the card leaves free when nothing
## is highlighted: the vibecoding timing dock (Zona de acierto, Avance, Calidad) and the
## HUD quick access live there. A card that would touch it moves just above it. Passing
## targets (R1) is still the proper way to place the card. (0, 0) turns it off.
## # PROVISIONAL (R5: posición de las ayudas sin elemento)
@export var avoid_band: Vector2 = Vector2(0.72, 0.94)
## Space kept free around the screen edges.
@export_range(0.0, 120.0, 1.0) var screen_margin: float = 24.0
## Space between a highlighted element and its ring.
@export_range(0.0, 40.0, 1.0) var ring_padding: float = 10.0
## Size of the arrow from the card to the element.
@export_range(0.0, 40.0, 1.0) var arrow_size: float = 18.0
## Darkening of everything that is not highlighted (0 = none). # PROVISIONAL (R5: opacidad del fondo)
@export_range(0.0, 0.9, 0.01) var dim_alpha: float = 0.35

@export_group("Motion")
## Seconds of the fade/slide in and out (0 = instant). # PROVISIONAL (R5: animación)
@export_range(0.0, 1.0, 0.01) var appear_duration: float = 0.22
## Seconds the "done" badge stays before the card leaves. # PROVISIONAL (R5)
@export_range(0.0, 3.0, 0.05) var completed_hold: float = 0.9
## Ring pulses per second and how far it grows. # PROVISIONAL (R5: pulso del resaltado)
@export_range(0.0, 3.0, 0.05) var pulse_speed: float = 0.8
@export_range(0.0, 16.0, 0.5) var pulse_px: float = 6.0

@export_group("Scale")
## Range accepted by set_ui_scale (same as the HUD, #136). # PROVISIONAL (R5)
@export_range(0.3, 1.0, 0.05) var ui_scale_min: float = 0.6
@export_range(1.0, 2.0, 0.05) var ui_scale_max: float = 1.25

var _texts: Dictionary[StringName, Dictionary] = {}
var _total_steps: int = 0
var _done: Dictionary[StringName, bool] = {}
var _current: StringName = &""
var _closing: bool = false
var _targets: Array = []
var _resolved: Array[Rect2] = []
var _resolved_labels: PackedStringArray = []
var _holes: Array[Rect2] = []
var _arrow: PackedVector2Array = []
var _ui_scale: float = 1.0
var _reduce_motion: bool = false
var _time: float = 0.0
var _slide: float = 0.0
var _tween: Tween
var _ring_style := StyleBoxFlat.new()
var _label_style := StyleBoxFlat.new()

@onready var _dim: ColorRect = $Dim
@onready var _marks: Control = $Marks
@onready var _card: PanelContainer = $Card
@onready var _badge: Label = %Badge
@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _dismiss: Button = %DismissButton


func _ready() -> void:
	_card.visible = false
	_dim.visible = false
	_marks.draw.connect(_draw_marks)
	_dismiss.pressed.connect(request_dismiss)
	_ring_style.draw_center = false
	# Short palette (team feedback 2/12): light thin highlight, labels like the card.
	_ring_style.border_color = Palette.TEXT_MUTED
	_ring_style.set_border_width_all(2)
	_ring_style.set_corner_radius_all(14)
	_label_style.bg_color = Palette.PANEL
	_label_style.border_color = Palette.PANEL_BORDER
	_label_style.set_border_width_all(2)
	_label_style.set_corner_radius_all(10)
	_apply_scale()


## Receives the texts (R5 catalog, #195). Each entry is a Dictionary or an Object
## (TutorialStepData) with id, title, body, step_index and is_contextual_help.
## Replaces the previous texts.
func set_help_texts(entries: Array) -> void:
	_texts.clear()
	_total_steps = 0
	for entry: Variant in entries:
		if typeof(entry) != TYPE_DICTIONARY and (typeof(entry) != TYPE_OBJECT or not is_instance_valid(entry)):
			continue
		var id := StringName(str(entry.get("id")))
		if id == &"":
			continue
		var step_index: int = int(entry.get("step_index")) if entry.get("step_index") != null else 0
		var contextual: bool = bool(entry.get("is_contextual_help")) if entry.get("is_contextual_help") != null else step_index <= 0
		_texts[id] = {
			"title": str(entry.get("title")) if entry.get("title") != null else "",
			"body": str(entry.get("body")) if entry.get("body") != null else "",
			"step_index": 0 if contextual else step_index,
		}
		if not contextual:
			_total_steps = maxi(_total_steps, step_index)


## True if a text was injected for [param help_id].
func has_help(help_id: StringName) -> bool:
	return _texts.has(help_id)


## Receives the helps already done (R1's registry in the save, #154). They never show.
func set_done_helps(ids: Array) -> void:
	_done.clear()
	for id: Variant in ids:
		_done[StringName(str(id))] = true
	if _current != &"" and _done.has(_current):
		_hide_now()


## Helps done in this session plus the ones received (dismissed or completed).
func get_done_helps() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_done.keys())
	return ids


func is_help_done(help_id: StringName) -> bool:
	return _done.has(help_id)


## Shows [param help_id] and highlights [param targets]: each one a Control, a Rect2
## in this node's coordinates, a Callable returning a Rect2 (evaluated every frame,
## e.g. a 3D object projected to the screen) or a Dictionary {"target": ..., "label": "..."}.
## Returns false (and shows nothing) if the id has no text or is already done.
## Only one help is on screen: a new one replaces the current one, which is not marked.
func show_help(help_id: StringName, targets: Array = []) -> bool:
	if not _texts.has(help_id):
		push_warning("TutorialHelp: no text for help '%s'" % help_id)
		return false
	if _done.has(help_id):
		return false
	if help_id == _current and not _closing:
		_targets = targets.duplicate()
		return true
	if _current != &"":
		_hide_now()
	_current = help_id
	_closing = false
	_targets = targets.duplicate()
	var data: Dictionary = _texts[help_id]
	_badge.text = _badge_for(data)
	_badge.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_title.text = data.title
	_body.text = data.body
	_dismiss.text = dismiss_text.format({"key": OS.get_keycode_string(dismiss_key)})
	_dismiss.disabled = false
	_card.visible = true
	_card.reset_size()
	_update_layout()
	_appear()
	help_shown.emit(help_id)
	return true


## Changes what [param help_id] highlights while it is shown (see show_help).
func set_help_targets(help_id: StringName, targets: Array) -> void:
	if help_id == _current:
		_targets = targets.duplicate()
		_update_layout()


## R1: the player did what the help asked. Marks it done, shows the "done" badge for
## a moment and hides it. Works also for a help that is not on screen.
func complete_help(help_id: StringName) -> void:
	if _done.has(help_id) and help_id != _current:
		return
	if help_id == _current and _closing:
		return
	_done[help_id] = true
	help_completed.emit(help_id)
	if help_id != _current:
		return
	_closing = true
	_dismiss.disabled = true
	_badge.text = completed_text
	_badge.add_theme_color_override(&"font_color", Palette.BUTTON_HOVER)
	_leave(completed_hold)


## Closes the current help as the player would (key or button).
func request_dismiss() -> void:
	if _current == &"" or _closing:
		return
	var id: StringName = _current
	_done[id] = true
	_closing = true
	help_dismissed.emit(id)
	_leave(0.0)


## R1: hides the help without marking it (e.g. a cinematic starts). Empty id = any.
func hide_help(help_id: StringName = &"") -> void:
	if _current == &"" or (help_id != &"" and help_id != _current):
		return
	_hide_now()


func get_current_help() -> StringName:
	return _current


func is_help_visible() -> bool:
	return _current != &""


## Interface scale (option of the menus, as the HUD's set_ui_scale). NaN is ignored.
func set_ui_scale(value: float) -> void:
	if is_nan(value):
		return
	_ui_scale = clampf(value, ui_scale_min, ui_scale_max)
	_apply_scale()


func get_ui_scale() -> float:
	return _ui_scale


## Turns off the slide/fade and the ring pulse (option "Reducir movimiento").
func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled
	if enabled:
		_time = 0.0
		if _tween != null and _tween.is_running() and not _closing:
			_tween.kill()
			_slide = 0.0
			_card.modulate.a = 1.0


func is_reduce_motion() -> bool:
	return _reduce_motion


# --- Read-only state for tests and R1 diagnostics ------------------------------

## Badge, title, body and close-button texts on screen.
func get_shown_texts() -> Dictionary:
	return {"badge": _badge.text, "title": _title.text, "body": _body.text, "dismiss": _dismiss.text}


## Card rectangle on screen, in this node's coordinates (scale included).
func get_card_rect() -> Rect2:
	return Rect2(_card.position, _card.size * _ui_scale)


## Rectangles of the highlighted elements this frame (unknown or freed ones are skipped).
func get_target_rects() -> Array[Rect2]:
	return _resolved.duplicate()


func get_hole_count() -> int:
	return _holes.size() if _dim.visible else 0


## Current growth of the ring, in pixels (0 with reduce motion).
func get_ring_pulse() -> float:
	if _reduce_motion or pulse_speed <= 0.0:
		return 0.0
	return (0.5 + 0.5 * sin(_time * TAU * pulse_speed)) * pulse_px * _ui_scale


## True if the title and body show every line and the card holds its content.
func is_text_fully_visible() -> bool:
	if _current == &"":
		return true
	var min_size: Vector2 = _card.get_combined_minimum_size()
	return _card.size.x + 0.5 >= min_size.x and _card.size.y + 0.5 >= min_size.y \
			and _title.get_visible_line_count() >= _title.get_line_count() \
			and _body.get_visible_line_count() >= _body.get_line_count()


# --- Internals ---------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _current == &"" or _closing:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == dismiss_key or key.physical_keycode == dismiss_key:
		request_dismiss()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _current == &"":
		return
	if not _reduce_motion:
		_time += delta
	_update_layout()
	# The highlight fades with the card.
	_marks.modulate.a = _card.modulate.a
	_dim.modulate.a = _card.modulate.a


func _badge_for(data: Dictionary) -> String:
	var step: int = data.step_index
	if step <= 0:
		return tip_badge_text
	return step_badge_format.format({"n": step, "total": maxi(_total_steps, step)})


func _appear() -> void:
	if _tween != null:
		_tween.kill()
	_slide = 0.0
	_card.modulate.a = 1.0
	if _reduce_motion or appear_duration <= 0.0:
		return
	_card.modulate.a = 0.0
	_slide = 16.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_card, ^"modulate:a", 1.0, appear_duration)
	_tween.tween_method(func(v: float) -> void: _slide = v, 16.0, 0.0, appear_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _leave(hold: float) -> void:
	if _tween != null:
		_tween.kill()
	var fade: float = 0.0 if _reduce_motion else appear_duration
	if hold <= 0.0 and fade <= 0.0:
		_hide_now()
		return
	var id: StringName = _current
	_tween = create_tween()
	if hold > 0.0:
		_tween.tween_interval(hold)
	if fade > 0.0:
		_tween.tween_property(_card, ^"modulate:a", 0.0, fade)
	_tween.tween_callback(func() -> void:
		if _current == id:
			_hide_now())


func _hide_now() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	var id: StringName = _current
	_current = &""
	_closing = false
	_targets.clear()
	_resolved.clear()
	_resolved_labels.clear()
	_holes.clear()
	_arrow.clear()
	_card.visible = false
	_card.modulate.a = 1.0
	_slide = 0.0
	_dim.visible = false
	_marks.queue_redraw()
	if id != &"":
		help_hidden.emit(id)


func _apply_scale() -> void:
	if not is_node_ready():
		return
	_card.scale = Vector2(_ui_scale, _ui_scale)
	if _current != &"":
		_update_layout()


func _update_layout() -> void:
	_resolve_targets()
	var pad: float = ring_padding * _ui_scale
	_holes.clear()
	# Rings stay fully on screen even when the element touches an edge.
	var screen := Rect2(Vector2.ZERO, size).grow(-maxf(2.0, 3.0 * _ui_scale))
	for rect in _resolved:
		if _holes.size() < MAX_HOLES:
			_holes.append(rect.grow(pad).intersection(screen))
	_card.custom_minimum_size.x = card_width
	_card.reset_size()
	_place_card()
	_update_dim()
	_marks.queue_redraw()


func _resolve_targets() -> void:
	_resolved.clear()
	_resolved_labels.clear()
	var bounds := Rect2(Vector2.ZERO, size)
	for target: Variant in _targets:
		var label: String = ""
		var value: Variant = target
		if target is Dictionary:
			value = target.get("target")
			label = str(target.get("label", ""))
		var rect: Variant = _rect_of(value)
		if rect is Rect2 and (rect as Rect2).has_area() and bounds.intersects(rect):
			_resolved.append(rect)
			_resolved_labels.append(label)


func _rect_of(value: Variant) -> Variant:
	if value is Rect2:
		return value
	if value is Callable:
		var callable: Callable = value
		if not callable.is_valid():
			return null
		var result: Variant = callable.call()
		return result if result is Rect2 else null
	if typeof(value) == TYPE_OBJECT:
		if not is_instance_valid(value):
			return null
		var control := value as Control
		if control == null or not control.is_visible_in_tree():
			return null
		var to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()
		return to_local * (control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size))
	return null


func _place_card() -> void:
	var card_size: Vector2 = _card.size * _ui_scale
	var bounds := Rect2(Vector2.ZERO, size).grow(-screen_margin)
	_arrow.clear()
	if _holes.is_empty():
		_card.position = _clamp_into(_default_position(card_size, bounds) + Vector2(0, _slide), card_size, bounds)
		return
	var gap: float = (arrow_size + 6.0) * _ui_scale + pulse_px * _ui_scale
	# First around all the highlighted elements together (with their labels), then
	# around the first one alone (when they are far apart).
	var anchors: Array[Rect2] = []
	var union: Rect2 = _avoid_rect(0)
	for i in range(1, _holes.size()):
		union = union.merge(_avoid_rect(i))
	anchors.append(union)
	if _holes.size() > 1:
		anchors.append(_avoid_rect(0))
	var chosen: StringName = &""
	var pos := Vector2.ZERO
	var anchor: Rect2 = anchors[0]
	for candidate_anchor in anchors:
		for side in _sides_by_space(candidate_anchor, bounds):
			var candidate: Vector2 = _clamp_into(_side_position(side, candidate_anchor, card_size, gap), card_size, bounds)
			if _fits(Rect2(candidate, card_size), bounds):
				chosen = side
				pos = candidate
				anchor = candidate_anchor
				break
		if chosen != &"":
			break
	if chosen == &"":
		var fallback: Vector2 = _default_position(card_size, bounds)
		pos = fallback
		if not _fits(Rect2(fallback, card_size), bounds):
			anchor = anchors[anchors.size() - 1]
			chosen = _sides_by_space(anchor, bounds)[0]
			pos = _clamp_into(_side_position(chosen, anchor, card_size, gap), card_size, bounds)
	# Never outside the screen (pasos 3, 4 y 8 se cortaban por la izquierda): the
	# final position, slide included, is clamped into the margins.
	_card.position = _clamp_into(pos + _slide_vector(chosen), card_size, bounds)
	if chosen != &"":
		# The arrow points at the first element (the main one).
		_arrow = _arrow_points(chosen, Rect2(_card.position, card_size), _holes[0])


## default_anchor, moved above avoid_band when the card would touch it.
func _default_position(card_size: Vector2, bounds: Rect2) -> Vector2:
	var pos: Vector2 = _clamp_into(size * default_anchor - card_size * 0.5, card_size, bounds)
	if avoid_band.y <= avoid_band.x:
		return pos
	var band_top: float = size.y * avoid_band.x
	var band_bottom: float = size.y * avoid_band.y
	if pos.y < band_bottom and pos.y + card_size.y > band_top:
		pos.y = maxf(bounds.position.y, band_top - screen_margin - card_size.y)
	return pos


## Hole i plus the room of its label, if it has one.
func _avoid_rect(i: int) -> Rect2:
	var rect: Rect2 = _holes[i]
	if i < _resolved_labels.size() and not _resolved_labels[i].is_empty():
		rect = rect.grow_individual(0.0, _label_height() + 8.0 * _ui_scale, 0.0, 0.0)
	return rect


func _sides_by_space(anchor: Rect2, bounds: Rect2) -> Array[StringName]:
	var space: Dictionary[StringName, float] = {
		&"below": bounds.end.y - anchor.end.y,
		&"above": anchor.position.y - bounds.position.y,
		&"left": anchor.position.x - bounds.position.x,
		&"right": bounds.end.x - anchor.end.x,
	}
	var order: Array[StringName] = SIDES.duplicate()
	order.sort_custom(func(a: StringName, b: StringName) -> bool: return space[a] > space[b])
	return order


func _side_position(side: StringName, anchor: Rect2, card_size: Vector2, gap: float) -> Vector2:
	match side:
		&"below":
			return Vector2(anchor.get_center().x - card_size.x * 0.5, anchor.end.y + gap)
		&"above":
			return Vector2(anchor.get_center().x - card_size.x * 0.5, anchor.position.y - gap - card_size.y)
		&"left":
			return Vector2(anchor.position.x - gap - card_size.x, anchor.get_center().y - card_size.y * 0.5)
		_:
			return Vector2(anchor.end.x + gap, anchor.get_center().y - card_size.y * 0.5)


## Clamps along both axes; the caller then checks that nothing is covered.
func _clamp_into(pos: Vector2, card_size: Vector2, bounds: Rect2) -> Vector2:
	var max_pos: Vector2 = bounds.end - card_size
	return Vector2(
		clampf(pos.x, bounds.position.x, maxf(bounds.position.x, max_pos.x)),
		clampf(pos.y, bounds.position.y, maxf(bounds.position.y, max_pos.y)))


func _fits(card: Rect2, bounds: Rect2) -> bool:
	if not bounds.grow(0.5).encloses(card):
		return false
	for i in _holes.size():
		if card.intersects(_avoid_rect(i).grow(pulse_px * _ui_scale)):
			return false
	return true


func _label_height() -> float:
	var font: Font = get_theme_font(&"font", &"Label")
	return font.get_height(roundi(22.0 * _ui_scale)) + 8.0 * _ui_scale


func _slide_vector(side: StringName) -> Vector2:
	match side:
		&"above":
			return Vector2(0, -_slide)
		&"left":
			return Vector2(-_slide, 0)
		&"right":
			return Vector2(_slide, 0)
		_:
			return Vector2(0, _slide)


func _arrow_points(side: StringName, card: Rect2, anchor: Rect2) -> PackedVector2Array:
	var s: float = arrow_size * _ui_scale
	if s <= 0.0:
		return PackedVector2Array()
	var inset: float = 28.0 * _ui_scale
	match side:
		&"below":
			var x: float = clampf(anchor.get_center().x, card.position.x + inset, card.end.x - inset)
			return PackedVector2Array([Vector2(x - s, card.position.y + 2), Vector2(x + s, card.position.y + 2), Vector2(x, card.position.y - s)])
		&"above":
			var x2: float = clampf(anchor.get_center().x, card.position.x + inset, card.end.x - inset)
			return PackedVector2Array([Vector2(x2 + s, card.end.y - 2), Vector2(x2 - s, card.end.y - 2), Vector2(x2, card.end.y + s)])
		&"left":
			var y: float = clampf(anchor.get_center().y, card.position.y + inset, card.end.y - inset)
			return PackedVector2Array([Vector2(card.end.x - 2, y - s), Vector2(card.end.x - 2, y + s), Vector2(card.end.x + s, y)])
		_:
			var y2: float = clampf(anchor.get_center().y, card.position.y + inset, card.end.y - inset)
			return PackedVector2Array([Vector2(card.position.x + 2, y2 + s), Vector2(card.position.x + 2, y2 - s), Vector2(card.position.x - s, y2)])


func _update_dim() -> void:
	var show_dim: bool = not _holes.is_empty() and dim_alpha > 0.0
	_dim.visible = show_dim
	if not show_dim:
		return
	var material := _dim.material as ShaderMaterial
	if material == null:
		return
	var packed := PackedVector4Array()
	for i in MAX_HOLES:
		var hole: Rect2 = _holes[i] if i < _holes.size() else Rect2()
		packed.append(Vector4(hole.position.x, hole.position.y, hole.size.x, hole.size.y))
	material.set_shader_parameter(&"rect_size", size)
	material.set_shader_parameter(&"hole_count", _holes.size())
	material.set_shader_parameter(&"holes", packed)
	material.set_shader_parameter(&"radius", 14.0 * _ui_scale)
	material.set_shader_parameter(&"dim_color", Color(Palette.OUTLINE, dim_alpha))


func _draw_marks() -> void:
	if _current == &"":
		return
	var grow: float = get_ring_pulse()
	var width: int = clampi(roundi(2.0 * _ui_scale), 1, 2)
	_ring_style.set_border_width_all(width)
	_ring_style.border_color = Color(Palette.TEXT_MUTED, 1.0 - 0.35 * (grow / maxf(pulse_px * _ui_scale, 0.001)))
	for hole in _holes:
		_marks.draw_style_box(_ring_style, hole.grow(grow))
	if _arrow.size() == 3:
		_marks.draw_colored_polygon(_arrow, Palette.PANEL)
	_draw_target_labels()


func _draw_target_labels() -> void:
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = roundi(22.0 * _ui_scale)
	for i in mini(_resolved_labels.size(), _holes.size()):
		var text: String = _resolved_labels[i]
		if text.is_empty():
			continue
		var hole: Rect2 = _holes[i]
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pad := Vector2(12, 4) * _ui_scale
		var pill_size: Vector2 = text_size + pad * 2.0
		var pill_pos := Vector2(hole.get_center().x - pill_size.x * 0.5, hole.position.y - pill_size.y - 6.0 * _ui_scale)
		if pill_pos.y < 0.0:
			pill_pos.y = hole.end.y + 6.0 * _ui_scale
		pill_pos.x = clampf(pill_pos.x, 0.0, maxf(0.0, size.x - pill_size.x))
		_label_style.set_border_width_all(clampi(roundi(2.0 * _ui_scale), 1, 2))
		_marks.draw_style_box(_label_style, Rect2(pill_pos, pill_size))
		var baseline := Vector2(pill_pos.x + pad.x, pill_pos.y + pad.y + font.get_ascent(font_size))
		_marks.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.TEXT)
