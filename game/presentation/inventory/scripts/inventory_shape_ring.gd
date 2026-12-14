extends Control
## The theme's focus ring (Palette.FOCUS, 2 px, no fill) drawn along a glass figure
## instead of around the control's box, so a focused hexagon, chevron or pill gets a
## ring of its own shape just outside it. [member outline] gives the figure in the
## owner's coordinates; the ring follows it every frame while the owner has focus (the
## figures turn slowly). The owner sets its focus stylebox to StyleBoxEmpty, which the
## one-style test accepts for controls that draw the same ring themselves.
## Internal to inventory.tscn.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const WIDTH: float = 2.0
## Gap between the figure's rim and the ring, in pixels.
const GAP: float = 4.0

## Returns the figure's outline (PackedVector2Array) in the owner's local coordinates.
var outline: Callable


func _init() -> void:
	name = "FocusRing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var host := get_parent() as Control
	host.focus_entered.connect(_refresh)
	host.focus_exited.connect(_refresh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh()


## The ring only animates while its host is focused and on screen, so only that one
## ring (never the dozens of idle ones) asks for frames.
func _refresh() -> void:
	set_process(is_shown())
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


## True while the ring is drawn (tests).
func is_shown() -> bool:
	var host := get_parent() as Control
	return host != null and host.has_focus() and is_visible_in_tree()


## The ring's points: the figure grown GAP pixels outward.
func get_ring() -> PackedVector2Array:
	if not outline.is_valid():
		return PackedVector2Array()
	var points: PackedVector2Array = outline.call()
	if points.size() < 3:
		return PackedVector2Array()
	var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(points, GAP, Geometry2D.JOIN_ROUND)
	return grown[0] if not grown.is_empty() else PackedVector2Array()


func _draw() -> void:
	if not is_shown():
		return
	var ring: PackedVector2Array = get_ring()
	if ring.size() < 3:
		return
	ring.append(ring[0])
	draw_polyline(ring, Palette.FOCUS, WIDTH, true)
