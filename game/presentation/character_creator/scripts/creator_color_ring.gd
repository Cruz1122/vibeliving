extends "res://game/presentation/menus/scripts/menu_ring.gd"
## Hair color ring of the creator: the options' glass ring (menu_ring.gd) with one
## segment per color. Glass lightens its tint, so each segment also carries a solid
## swatch of the real color where the menus draw their icon.

const SWATCH_OUTLINE := Color(0.953, 0.937, 0.973, 0.9)


func _draw_icon(c: Vector2, r: float, _col: Color, index: int) -> void:
	if index >= tints.size():
		return
	var swatch: Color = tints[index]
	swatch.a = 1.0
	draw_circle(c, r * 1.25 + 2.0, SWATCH_OUTLINE, true, -1.0, true)
	draw_circle(c, r * 1.25, swatch, true, -1.0, true)
