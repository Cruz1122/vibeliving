class_name AppRoot
extends Node
## Composition root for VibeLiving (`game/app/main.tscn`).
##
## Owns no domain rules or visual layout. Mounts presentation and world scenes
## into their designated mount nodes and binds domain state providers (R2) to
## presentation views (R4) strictly through published contract methods and
## signals, with zero internal SceneTree path coupling.

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"

const CANONICAL_BARS: Array[StringName] = [
	BAR_DOPAMINE,
	BAR_SLEEP,
	BAR_STRESS,
	BAR_RUMINATION,
]

const MIN_BAR_VALUE: float = 0.0
const MAX_BAR_VALUE: float = 1.0

const PRESENTATION_MOUNT_PATH: NodePath = ^"PresentationMount"
const WORLD_MOUNT_PATH: NodePath = ^"WorldMount"

const METHOD_SET_BAR_VALUE: StringName = &"set_bar_value"
const METHOD_GET_BAR_VALUE: StringName = &"get_bar_value"
const METHOD_GET_VITAL: StringName = &"get_vital"

const SIGNAL_BAR_CHANGED: StringName = &"bar_changed"
const SIGNAL_VITAL_CHANGED: StringName = &"vital_changed"
const EMPTY_NAME: StringName = &""

@export var hud_scene: PackedScene = null
@export var vitals_scene: PackedScene = null

var _bound_vitals_source: Object = null
var _bound_hud_target: Object = null
var _bound_signal_name: StringName = EMPTY_NAME
var _bound_callable: Callable = Callable()

@onready var world_mount: Node3D = get_node_or_null(WORLD_MOUNT_PATH) as Node3D
@onready var presentation_mount: CanvasLayer = get_node_or_null(PRESENTATION_MOUNT_PATH) as CanvasLayer


func _ready() -> void:
	var hud_instance: Node = null
	var vitals_instance: Node = null

	if hud_scene != null:
		hud_instance = hud_scene.instantiate()
		mount_hud(hud_instance)

	if vitals_scene != null:
		vitals_instance = vitals_scene.instantiate()
		add_child(vitals_instance)

	if vitals_instance != null and hud_instance != null:
		bind_vitals_to_hud(vitals_instance, hud_instance)


func _exit_tree() -> void:
	unbind_vitals_from_hud()


## Mounts [param hud_node] inside `PresentationMount` (`$PresentationMount`).
## Returns the mounted node, or `null` if [param hud_node] is invalid.
func mount_hud(hud_node: Node) -> Node:
	if hud_node == null:
		push_error("AppRoot.mount_hud: hud_node cannot be null.")
		return null

	var mount: CanvasLayer = get_node_or_null(PRESENTATION_MOUNT_PATH) as CanvasLayer
	if mount == null:
		push_error("AppRoot.mount_hud: PresentationMount not found.")
		return null

	if hud_node.get_parent() != mount:
		if hud_node.get_parent() != null:
			hud_node.reparent(mount)
		else:
			mount.add_child(hud_node)

	return hud_node


## Binds a vitals state provider (`R2`) to a HUD target (`R4`) using only
## their public contract methods and signals:
## - Reads initial normalized values (`0.0..1.0`) for each bar in
##   [constant CANONICAL_BARS] via `get_bar_value(bar_id)` or `get_vital(bar_id)`
##   and pushes them to `hud_target.set_bar_value(bar_id, clamped_value)`.
## - Connects `bar_changed(bar_id, new_value)` or `vital_changed(bar_id, new_value)`
##   on [param vitals_source] so updates flow into [param hud_target] clamped to `[0.0, 1.0]`.
func bind_vitals_to_hud(vitals_source: Object, hud_target: Object) -> bool:
	unbind_vitals_from_hud()

	if not is_instance_valid(vitals_source) or not is_instance_valid(hud_target):
		push_error("AppRoot.bind_vitals_to_hud: vitals_source and hud_target must be valid instances.")
		return false

	if not hud_target.has_method(METHOD_SET_BAR_VALUE):
		push_error("AppRoot.bind_vitals_to_hud: hud_target is missing contract method set_bar_value(bar_id, value).")
		return false

	var read_method: StringName = _resolve_vitals_getter(vitals_source)
	if read_method == EMPTY_NAME:
		push_error("AppRoot.bind_vitals_to_hud: vitals_source is missing contract getter get_bar_value(bar_id) or get_vital(bar_id).")
		return false

	var signal_name: StringName = _resolve_vitals_signal(vitals_source)
	if signal_name == EMPTY_NAME:
		push_error("AppRoot.bind_vitals_to_hud: vitals_source is missing contract signal bar_changed or vital_changed.")
		return false

	_bound_vitals_source = vitals_source
	_bound_hud_target = hud_target
	_bound_signal_name = signal_name
	_bound_callable = _on_vitals_bar_changed

	for bar_id: StringName in CANONICAL_BARS:
		var raw_value: float = float(vitals_source.call(read_method, bar_id))
		_push_clamped_bar_value(hud_target, bar_id, raw_value)

	if not vitals_source.is_connected(signal_name, _bound_callable):
		vitals_source.connect(signal_name, _bound_callable)

	return true


## Disconnects any active vitals-to-HUD signal binding safely.
func unbind_vitals_from_hud() -> void:
	if is_instance_valid(_bound_vitals_source) and _bound_signal_name != EMPTY_NAME and _bound_callable.is_valid():
		if _bound_vitals_source.is_connected(_bound_signal_name, _bound_callable):
			_bound_vitals_source.disconnect(_bound_signal_name, _bound_callable)

	_bound_vitals_source = null
	_bound_hud_target = null
	_bound_signal_name = EMPTY_NAME
	_bound_callable = Callable()


func _on_vitals_bar_changed(bar_id: StringName, new_value: float) -> void:
	if not is_instance_valid(_bound_hud_target):
		unbind_vitals_from_hud()
		return
	_push_clamped_bar_value(_bound_hud_target, bar_id, new_value)


func _push_clamped_bar_value(hud_target: Object, bar_id: StringName, raw_value: float) -> void:
	var clamped: float = clampf(raw_value, MIN_BAR_VALUE, MAX_BAR_VALUE)
	hud_target.call(METHOD_SET_BAR_VALUE, bar_id, clamped)


func _resolve_vitals_getter(vitals_source: Object) -> StringName:
	if vitals_source.has_method(METHOD_GET_BAR_VALUE):
		return METHOD_GET_BAR_VALUE
	if vitals_source.has_method(METHOD_GET_VITAL):
		return METHOD_GET_VITAL
	return EMPTY_NAME


func _resolve_vitals_signal(vitals_source: Object) -> StringName:
	if vitals_source.has_signal(SIGNAL_BAR_CHANGED):
		return SIGNAL_BAR_CHANGED
	if vitals_source.has_signal(SIGNAL_VITAL_CHANGED):
		return SIGNAL_VITAL_CHANGED
	return EMPTY_NAME
