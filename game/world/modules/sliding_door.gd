@tool
extends "res://game/world/modules/box_block.gd"
## Sliding door panel. Closed, it is a solid block that seals its doorway; open,
## the panel and its collision slide one width along local +X so the doorway is
## free. The node itself never moves, so its saved transform is always the
## closed position and an interaction target on it keeps a stable place.
##
## The world only draws the door. Whether it may open (for example after the
## player buys the building) is decided outside the world by whoever calls
## [method set_open].

## Extra gap between the closed and open positions, in meters.
const OPEN_CLEARANCE: float = 0.05

@export var open: bool = false:
	set(value):
		open = value
		_apply_open()


func set_open(value: bool) -> void:
	open = value


func _rebuild() -> void:
	super()
	_apply_open()


func _apply_open() -> void:
	if _mesh_instance == null:
		return
	var offset := Vector3(size.x + OPEN_CLEARANCE, 0.0, 0.0) if open else Vector3.ZERO
	_mesh_instance.position = offset
	_collision.position = offset
