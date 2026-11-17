extends Control
## HUD playground: four sliders drive the bar state stub, and this script wires
## the stub to the HUD the same way AppRoot does in #78 (initial sync + bar_changed).
## No dependency on game/gameplay/.

@onready var _hud: Control = $Hud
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
