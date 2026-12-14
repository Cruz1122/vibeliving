class_name ObjectiveAnchors
extends RefCounted
## Resolves a mission task's [member MissionTaskData.target_anchor] to a world
## position for the objective marker (TUT-001). It scans the world's
## interaction points once per selection (a task change), never per frame, and
## keeps the nearest matching point to the player at that moment.
##
## Anchor ids are the interactable ids of `World.interaction_points()` (shop_d2,
## shop_ntronix, door_startup, door_enterprise, computer, bed...), plus the
## friendly aliases in [constant ALIASES] for furniture the session builds.

## Content-facing anchor names for interactables whose id names a mechanic.
const ALIASES: Dictionary[StringName, StringName] = {
	&"meeting_table": &"daily_table",
	&"pay_box": &"office_pay_box",
}

var _world: Object = null
var _anchor: StringName = &""
var _target := Vector3.ZERO
var _has_target := false
## Anchor ids already warned as unresolved, so a missing target logs once.
var _warned: Dictionary[StringName, bool] = {}


## [param world] must offer `interaction_points() -> Array[Dictionary]` with
## `{at: Vector3, id: StringName}` entries.
func configure(world: Object) -> void:
	_world = world
	clear()


## Points at the nearest [param anchor_id] to [param from]. Returns false, with
## no target, when the id is empty or the world has no such interactable.
func select(anchor_id: StringName, from: Vector3) -> bool:
	clear()
	if anchor_id.is_empty():
		return false
	_anchor = anchor_id
	var wanted: StringName = ALIASES.get(anchor_id, anchor_id)
	var best := INF
	if _world != null and is_instance_valid(_world) and _world.has_method(&"interaction_points"):
		for point: Dictionary in _world.call(&"interaction_points"):
			if StringName(point.get("id", &"")) != wanted:
				continue
			var at: Vector3 = point.get("at", Vector3.ZERO)
			var distance := from.distance_squared_to(at)
			if distance < best:
				best = distance
				_target = at
				_has_target = true
	if not _has_target and not _warned.has(anchor_id):
		_warned[anchor_id] = true
		push_warning("ObjectiveAnchors: anchor '%s' is not in the world; the marker stays hidden." % anchor_id)
	return _has_target


## Same as [method select] for [param task]'s anchor; a null task or one with
## no anchor clears the target without scanning.
func select_task(task: MissionTaskData, from: Vector3) -> bool:
	if task == null or task.target_anchor.is_empty():
		clear()
		return false
	return select(task.target_anchor, from)


func clear() -> void:
	_anchor = &""
	_has_target = false
	_target = Vector3.ZERO


func get_anchor_id() -> StringName:
	return _anchor


## Interactable id the anchor resolves to (an alias such as `meeting_table`
## becomes `daily_table`), or `&""` without an anchor.
func get_interactable_id() -> StringName:
	return ALIASES.get(_anchor, _anchor)


func has_target() -> bool:
	return _has_target


func get_target_position() -> Vector3:
	return _target


## Screen data for the marker: `{position: Vector2, on_screen: bool, distance:
## float}` in viewport pixels and metres. A point behind the camera, or on its
## plane (where projecting divides by zero), is placed far off screen in the
## direction the player has to turn, so the edge arrow still points the way.
static func project(camera: Camera3D, target: Vector3) -> Dictionary:
	var rect := camera.get_viewport().get_visible_rect()
	var distance := camera.global_position.distance_to(target)
	var local := camera.global_transform.affine_inverse() * target
	if local.z < -camera.near:
		var screen := camera.unproject_position(target)
		return {"position": screen, "on_screen": rect.has_point(screen), "distance": distance}
	var away := Vector2(local.x, -local.y)
	if away.length_squared() < 0.000001:
		away = Vector2.DOWN
	var off := rect.get_center() + away.normalized() * rect.size.length()
	return {"position": off, "on_screen": false, "distance": distance}
