extends Button
## Bell button in the phone status bar. Pressing it only asks to (un)mute; the
## crossed-out bell appears when the phone calls [method set_muted_shown].

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Emitted with the state the player asked for.
signal mute_toggled(muted: bool)

var _muted_shown: bool = false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(40, 40)
	tooltip_text = "Silenciar"
	for state in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(func() -> void: mute_toggled.emit(not _muted_shown))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func set_muted_shown(muted: bool) -> void:
	_muted_shown = muted
	tooltip_text = "Activar sonido" if muted else "Silenciar"
	queue_redraw()


func is_muted_shown() -> bool:
	return _muted_shown


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	if has_focus():
		draw_arc(c, r - 1.0, 0.0, TAU, 24, Palette.TEXT_MUTED, 2.0)   # thin light focus (2/12)
	var color: Color = Palette.STRESS_CRITICAL.lightened(0.2) if _muted_shown else Palette.TEXT
	# Bell: dome, rim and clapper.
	var bell := PackedVector2Array([
		c + Vector2(-r * 0.45, r * 0.3), c + Vector2(-r * 0.38, -r * 0.1), c + Vector2(-r * 0.25, -r * 0.42),
		c + Vector2(0, -r * 0.52), c + Vector2(r * 0.25, -r * 0.42), c + Vector2(r * 0.38, -r * 0.1),
		c + Vector2(r * 0.45, r * 0.3),
	])
	draw_colored_polygon(bell, color)
	draw_rect(Rect2(c + Vector2(-r * 0.55, r * 0.26), Vector2(r * 1.1, r * 0.12)), color)
	draw_circle(c + Vector2(0, r * 0.5), r * 0.12, color)
	if _muted_shown:
		draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), Palette.OUTLINE, r * 0.3)
		draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), color, r * 0.14)
