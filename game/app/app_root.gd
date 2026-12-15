class_name AppRoot
extends Node
## Composition root for VibeLiving (`game/app/app_root.tscn`, instanced by the entry scene `main.tscn`).
##
## Owns no domain rules or visual layout. Mounts presentation and world scenes
## into their designated mount nodes and binds domain state providers (R2) to
## presentation views (R4) strictly through published contract methods and
## signals, with zero internal SceneTree path coupling.
## Contracts: `docs/contracts/presentation_hud.md`, `docs/contracts/gameplay_vitals.md`.

const SessionFlow = preload("res://game/app/session/session_flow.gd")
const PlaytestTrace = preload("res://game/app/playtest_trace.gd")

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
const METHOD_SET_BAR_CAPACITY: StringName = &"set_bar_capacity"
const METHOD_GET_BAR_VALUE: StringName = &"get_bar_value"
const METHOD_GET_BAR_CAPACITY: StringName = &"get_bar_capacity"
const METHOD_GET_VITAL: StringName = &"get_vital"

const SIGNAL_VALUE_CHANGED: StringName = &"value_changed"
const SIGNAL_BAR_CHANGED: StringName = &"bar_changed"
const SIGNAL_VITAL_CHANGED: StringName = &"vital_changed"
const EMPTY_NAME: StringName = &""

@export var hud_scene: PackedScene = null
@export var world_scene: PackedScene
@export var physical_displays := false
@export var save_path: String = SaveService.DEFAULT_SAVE_PATH

var _player_vitals: VitalsState = VitalsState.new()

var _bound_vitals_source: Object = null
var _bound_hud_target: Object = null
var _bound_signal_name: StringName = EMPTY_NAME
var _bound_callable: Callable = Callable()

@onready var world_mount: Node3D = get_node_or_null(WORLD_MOUNT_PATH) as Node3D
@onready var presentation_mount: CanvasLayer = get_node_or_null(PRESENTATION_MOUNT_PATH) as CanvasLayer


func _ready() -> void:
	# The project enables physics interpolation so physics-driven nodes can opt in, but most
	# of the world is moved from _process or tweens, which the engine would then step at the
	# physics rate. Everything stays on live transforms; the player smooths its own view.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if hud_scene == null:
		return
	var hud: Node = mount_hud(hud_scene.instantiate())
	if hud != null:
		bind_vitals_to_hud(_player_vitals, hud)
		if world_scene != null:
			var flow := SessionFlow.new()
			flow.name = "SessionFlow"
			flow.app = self
			flow.hud = hud
			flow.world_scene = world_scene
			flow.physical_displays = physical_displays
			flow.save_path = save_path
			if not OS.get_environment("VIBELIVING_CAPTURE_DIR").is_empty():
				var trace := PlaytestTrace.new()
				add_child(trace)
				flow.view_changed.connect(trace.track_view)
				trace.track_view(SessionFlow.View.TITLE)
			add_child(flow)


func _exit_tree() -> void:
	unbind_vitals_from_hud()


## Returns the authoritative well-being state of the player's worker.
func get_player_vitals() -> VitalsState:
	return _player_vitals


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
## - Pushes a snapshot of each bar in [constant CANONICAL_BARS] to
##   `hud_target.set_bar_value(bar_id, value)`, read with `get_bar_value(bar_id)`
##   (or the legacy `get_vital(bar_id)`).
## - Connects the canonical `value_changed` signal of `gameplay_vitals.md`, or
##   the two-argument `bar_changed` / `vital_changed` that stubs still emit.
## - Forwards the effective capacity through `set_bar_capacity(bar_id, capacity)`
##   when [param vitals_source] reports it and [param hud_target] accepts it.
## Values are clamped to `[0.0, capacity]`, with `capacity` within `[0.0, 1.0]`.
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
		push_error("AppRoot.bind_vitals_to_hud: vitals_source is missing contract signal value_changed, bar_changed or vital_changed.")
		return false

	_bound_vitals_source = vitals_source
	_bound_hud_target = hud_target
	_bound_signal_name = signal_name
	_bound_callable = _on_vitals_value_changed if signal_name == SIGNAL_VALUE_CHANGED else _on_vitals_bar_changed

	var reports_capacity: bool = vitals_source.has_method(METHOD_GET_BAR_CAPACITY)
	for bar_id: StringName in CANONICAL_BARS:
		var capacity: float = MAX_BAR_VALUE
		if reports_capacity:
			capacity = _push_bar_capacity(hud_target, bar_id, float(vitals_source.call(METHOD_GET_BAR_CAPACITY, bar_id)))
		_push_bar_value(hud_target, bar_id, float(vitals_source.call(read_method, bar_id)), capacity)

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


func _on_vitals_value_changed(
	_category: StringName,
	_id: StringName,
	_new_value: float,
	affected_bar_id: StringName,
	affected_bar_value: float,
	affected_bar_capacity: float
) -> void:
	if not is_instance_valid(_bound_hud_target):
		unbind_vitals_from_hud()
		return
	# Attribute events carry an empty affected_bar_id: the four-bar HUD ignores them.
	if not CANONICAL_BARS.has(affected_bar_id):
		return
	var capacity: float = _push_bar_capacity(_bound_hud_target, affected_bar_id, affected_bar_capacity)
	_push_bar_value(_bound_hud_target, affected_bar_id, affected_bar_value, capacity)


func _on_vitals_bar_changed(bar_id: StringName, new_value: float) -> void:
	if not is_instance_valid(_bound_hud_target):
		unbind_vitals_from_hud()
		return
	_push_bar_value(_bound_hud_target, bar_id, new_value, MAX_BAR_VALUE)


## Forwards the capacity to HUDs that accept it and returns it clamped.
func _push_bar_capacity(hud_target: Object, bar_id: StringName, raw_capacity: float) -> float:
	var capacity: float = clampf(raw_capacity, MIN_BAR_VALUE, MAX_BAR_VALUE)
	if hud_target.has_method(METHOD_SET_BAR_CAPACITY):
		hud_target.call(METHOD_SET_BAR_CAPACITY, bar_id, capacity)
	return capacity


func _push_bar_value(hud_target: Object, bar_id: StringName, raw_value: float, capacity: float) -> void:
	hud_target.call(METHOD_SET_BAR_VALUE, bar_id, clampf(raw_value, MIN_BAR_VALUE, capacity))


func _resolve_vitals_getter(vitals_source: Object) -> StringName:
	if vitals_source.has_method(METHOD_GET_BAR_VALUE):
		return METHOD_GET_BAR_VALUE
	if vitals_source.has_method(METHOD_GET_VITAL):
		return METHOD_GET_VITAL
	return EMPTY_NAME


func _resolve_vitals_signal(vitals_source: Object) -> StringName:
	for signal_name: StringName in [SIGNAL_VALUE_CHANGED, SIGNAL_BAR_CHANGED, SIGNAL_VITAL_CHANGED]:
		if vitals_source.has_signal(signal_name):
			return signal_name
	return EMPTY_NAME
