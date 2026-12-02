extends Control
## HUD playground: four sliders drive the bar state stub, and this script wires
## the stub to the HUD the same way AppRoot does in #78 (initial sync + bar_changed).
## A second stub plays the balance, the clock and the quick access (#136), wired as the
## contract describes. No dependency on game/gameplay/ or game/core/.
## The slots get primitive meshes as placeholder models until R3 delivers the real ones.

const HudStateStub = preload("res://game/presentation/hud/scripts/hud_state_stub.gd")

@onready var _hud: Control = $Hud
@onready var _state: HudStateStub = $HudStateStub
@onready var _balance_slider: HSlider = $StatusControls/List/BalanceSlider
@onready var _time_slider: HSlider = $StatusControls/List/TimeSlider
@onready var _quick_toggle: CheckButton = $StatusControls/List/QuickToggle
@onready var _preview_toggle: CheckButton = $StatusControls/List/PreviewToggle
@onready var _scale_slider: HSlider = $StatusControls/List/ScaleSlider
@onready var _stub: Node = $BarStateStub
@onready var _background: Control = $Background
@onready var _background_toggle: CheckButton = $Controls/List/BackgroundToggle
@onready var _sliders: Dictionary[StringName, HSlider] = {
	&"dopamine": $Controls/List/DopamineSlider,
	&"sleep": $Controls/List/SleepSlider,
	&"stress": $Controls/List/StressSlider,
	&"rumination": $Controls/List/RuminationSlider,
}


func _ready() -> void:
	# "Fondo de prueba" off shows the HUD over the plain engine clear color.
	_background_toggle.toggled.connect(func(on: bool) -> void: _background.visible = on)
	_stub.bar_changed.connect(_hud.set_bar_value)
	for bar_id in _sliders:
		var slider: HSlider = _sliders[bar_id]
		slider.value_changed.connect(func(value: float) -> void: _stub.simulate_bar_value(bar_id, value))
		_stub.simulate_bar_value(bar_id, slider.value)
		_hud.set_bar_value(bar_id, _stub.get_bar_value(bar_id))
	_wire_status()
	_wire_quick_access()
	_scale_slider.value_changed.connect(_hud.set_ui_scale)
	_preview_toggle.toggled.connect(_show_placeholder_models)
	_show_placeholder_models(_preview_toggle.button_pressed)


func _wire_status() -> void:
	_state.balance_changed.connect(_hud.set_balance)
	# A day change also refreshes the hour: GameClock emits no hour_changed when waking up.
	_state.hour_changed.connect(func(_hour: int) -> void: _sync_clock())
	_state.day_changed.connect(func(_day: int) -> void: _sync_clock())
	_state.day_locked.connect(_hud.set_day_locked.bind(true))
	_hud.set_balance(_state.balance)
	_sync_clock()
	_balance_slider.value_changed.connect(func(value: float) -> void: _state.simulate_balance(roundi(value)))
	_time_slider.value_changed.connect(func(value: float) -> void: _state.simulate_minutes(roundi(value)))
	$StatusControls/List/Buttons/HourButton.pressed.connect(func() -> void:
		if not _state.is_locked():
			_time_slider.value += HudStateStub.MINUTES_PER_HOUR)
	$StatusControls/List/Buttons/SleepButton.pressed.connect(func() -> void:
		_state.sleep()
		_time_slider.set_value_no_signal(_state.get_minutes_awake()))


func _sync_clock() -> void:
	_hud.set_day(_state.get_day())
	_hud.set_time(_state.get_hour(), _state.get_minute())
	_hud.set_day_locked(_state.is_locked())


func _wire_quick_access() -> void:
	_hud.quick_slot_select_requested.connect(_state.select_slot)
	_state.quick_slot_selected.connect(_hud.set_selected_quick_slot)
	_state.quick_slot_count_changed.connect(_hud.set_quick_slot_count)
	_hud.set_selected_quick_slot(_state.selected_slot)
	for slot_id in _state.counts:
		_hud.set_quick_slot_count(slot_id, _state.counts[slot_id])
		var button_name: String = String(slot_id).capitalize()
		_count_button(button_name + "Minus", slot_id, -1)
		_count_button(button_name + "Plus", slot_id, 1)
	_quick_toggle.toggled.connect(_hud.set_quick_access_visible)


func _count_button(button_name: String, slot_id: StringName, delta: int) -> void:
	var button: Button = $StatusControls/List/Counts.get_node(button_name)
	button.pressed.connect(func() -> void: _state.simulate_count(slot_id, _state.counts[slot_id] + delta))


## Primitive meshes standing in for the models of R3 (PROVISIONAL, playground only).
func _show_placeholder_models(on: bool) -> void:
	var models: Dictionary[StringName, PrimitiveMesh] = {}
	if on:
		models = {
			&"phone": _box(Vector3(0.5, 1.0, 0.08), Color(0.72, 0.76, 0.9)),
			&"vaper": _cylinder(0.12, 0.9, Color(0.55, 0.85, 0.95)),
			&"papas": _box(Vector3(0.75, 0.95, 0.25), Color(1.0, 0.78, 0.16)),
			&"speedmin": _cylinder(0.3, 0.85, Color(0.3, 0.76, 0.35)),
			&"human": _box(Vector3(0.95, 0.55, 0.65), Color(0.9, 0.45, 0.3)),
		}
	for slot_id in _hud.get_quick_slot_ids():
		_hud.set_slot_preview(slot_id, models.get(slot_id))


func _box(box_size: Vector3, color: Color) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = _material(color)
	return mesh


func _cylinder(radius: float, height: float, color: Color) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = _material(color)
	return mesh


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material
