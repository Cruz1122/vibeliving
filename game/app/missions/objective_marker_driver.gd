class_name ObjectiveMarkerDriver
extends RefCounted
## Drives the objective marker (TUT-001, UX-D6) for the session: on a task change
## it resolves the next task's anchor once, and each frame it projects that point
## through the player camera, only in the world view, with markers enabled, and
## while the player is not already looking at the anchored interactable.

var _anchors := ObjectiveAnchors.new()
## The marker Control (objective_marker.gd): set_target / clear_target.
var _marker: Control = null
var _enabled := true
## Task whose anchor is selected. Progress signals fire every frame while the
## player walks, so the world is scanned only when the next task changes.
var _selected: MissionTaskData = null
var _has_selection := false


func setup(marker: Control, world: Object) -> void:
	_marker = marker
	_anchors.configure(world)
	_selected = null
	_has_selection = false


## Objective markers option (settings.cfg `objective_markers`).
func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_hide()


func is_enabled() -> bool:
	return _enabled


func get_anchor_id() -> StringName:
	return _anchors.get_anchor_id() if _anchors.has_target() else &""


## Points at the anchor of the first task of [param mission] that
## [param current] (task id -> value) has not completed; a null mission (the
## chain is finished) or a task without an anchor hides the marker.
func select_next(mission: MissionData, current: Callable, from: Vector3) -> void:
	var next: MissionTaskData = null
	if mission != null:
		for task: MissionTaskData in mission.tasks:
			if float(current.call(task.id)) < task.target - MissionState.EPSILON:
				next = task
				break
	if _has_selection and next == _selected:
		return
	_selected = next
	_has_selection = true
	_anchors.select_task(next, from)
	if not _anchors.has_target():
		_hide()


## Call once per frame. [param focused] is the interactable under the reticle.
func update(in_world: bool, camera: Camera3D, focused: Node) -> void:
	if _marker == null:
		return
	if not _enabled or not in_world or camera == null or not is_instance_valid(camera) \
			or not _anchors.has_target() or _is_anchor(focused):
		_hide()
		return
	var info := ObjectiveAnchors.project(camera, _anchors.get_target_position())
	_marker.set_target(info["position"], info["on_screen"], info["distance"])


func _is_anchor(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var id: StringName = &""
	if node is WorldInteractable:
		id = (node as WorldInteractable).interactable_id
	if id.is_empty():
		id = StringName(node.get_meta(&"interactable_id", &""))
	return not id.is_empty() and id == _anchors.get_interactable_id()


func _hide() -> void:
	if _marker != null and _marker.is_showing():
		_marker.clear_target()
