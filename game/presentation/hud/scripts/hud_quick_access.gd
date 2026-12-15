extends MarginContainer
## Quick access bar for equipped items and consumables (UIX-004, OQ-44).
## It shows the selection and counts it receives and asks for another slot with
## [signal select_requested]; it never selects by itself.
## Figures by distance (team, 12/12): the selected slot is a circle and the others take
## the figure of their distance to it (QuickShape.kind_for_distance); a change of
## selection morphs them. With no selection every slot is the neutral hexagon. Internal to hud.tscn; the HUD
## root is the only public API (docs/contracts/presentation_hud.md).

signal select_requested(slot_id: StringName)

const QuickSlot = preload("res://game/presentation/hud/scripts/hud_quick_slot.gd")
const QuickInput = preload("res://game/presentation/hud/scripts/hud_quick_input.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const NONE: StringName = &""

var _selected: StringName = NONE


func _ready() -> void:
	var slots: Array[QuickSlot] = _slots()
	for i in slots.size():
		slots[i].set_number(i + 1)
		slots[i].set_spin_direction(1.0 if i % 2 == 0 else -1.0)
	_refresh_shapes(false)
	_input_node().index_requested.connect(_on_index_requested)
	_input_node().step_requested.connect(_on_step_requested)


## Passes the HUD style to every slot (model resolution, spin, reduce_motion).
func apply_style(style: HudStyle) -> void:
	for slot in _slots():
		slot.apply_style(style)


## Keeps the slot texts at a readable size on screen whatever the HUD scale.
func set_ui_scale(ui_scale: float) -> void:
	for slot in _slots():
		slot.set_ui_scale(ui_scale)


func get_slot_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot in _slots():
		ids.append(slot.slot_id)
	return ids


## The slot of [param slot_id], or null when there is none.
func get_slot(slot_id: StringName) -> QuickSlot:
	for slot in _slots():
		if slot.slot_id == slot_id:
			return slot
	return null


func select(slot_id: StringName) -> void:
	_selected = slot_id
	for slot in _slots():
		slot.set_selected(slot.slot_id == slot_id)
	_refresh_shapes(is_node_ready())


func _refresh_shapes(animate: bool) -> void:
	var slots: Array[QuickSlot] = _slots()
	var kinds: Array[int] = QuickShape.kinds_for_selection(get_slot_ids().find(_selected), slots.size())
	for i in slots.size():
		if slots[i].is_node_ready():
			slots[i].set_shape_kind(kinds[i], animate)


func get_selected() -> StringName:
	return _selected


func set_input_enabled(enabled: bool) -> void:
	_input_node().enabled = enabled


## Global rect really used by the slots.
func get_content_rect() -> Rect2:
	return ($Slots as Control).get_global_rect()


func _on_index_requested(index: int) -> void:
	_request(index, true)  # a key on the selected slot asks again (vaper switch, 7/12)


func _on_step_requested(step: int) -> void:
	var count: int = get_slot_ids().size()
	var current: int = get_slot_ids().find(_selected)
	if current < 0:
		_request(0 if step > 0 else count - 1)
		return
	var next: int = current + step
	_request(posmod(next, count) if _input_node().wheel_wraps else clampi(next, 0, count - 1))


func _request(index: int, again: bool = false) -> void:
	var ids: Array[StringName] = get_slot_ids()
	if index >= ids.size() or (ids[index] == _selected and not again):
		return
	select_requested.emit(ids[index])


# Plain lookups instead of @onready, so values sent before _ready() are kept.
func _slots() -> Array[QuickSlot]:
	var found: Array[QuickSlot] = []
	for child in $Slots.get_children():
		found.append(child as QuickSlot)
	return found


func _input_node() -> QuickInput:
	return $Input as QuickInput
