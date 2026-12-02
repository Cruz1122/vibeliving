extends Control
## Sound bench: one button per sound, the actions that cause them, and the volume of each
## channel. Open: godot --path . res://game/presentation/audio/audio_playground.tscn

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")

## Channel -> slider label, in order.
const CHANNELS: Dictionary[StringName, String] = {
	&"master": "General",
	&"music": "Música",
	&"ambience": "Ambiente",
	&"sfx": "Efectos",
	&"crews": "Avisos de Crews",
	&"voices": "Voces",
}
const TEXT_SIZE := 24

@onready var _director: Node = $AudioDirector

var _cue_buttons: Dictionary[StringName, Button] = {}
var _log: Label
var _columns: HBoxContainer


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Palette.BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	move_child(background, 0)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	margin.add_child(stack)

	var title := Label.new()
	title.text = "Banco de sonido"
	title.theme_type_variation = &"HeaderLabel"
	title.add_theme_font_size_override("font_size", 44)
	stack.add_child(title)
	var subtitle := _label("Cada botón hace la acción que causa su sonido. Todo sale de make_sounds.py, sin muestras externas.", true)
	stack.add_child(subtitle)

	_columns = HBoxContainer.new()
	_columns.name = "Columns"
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 24)
	stack.add_child(_columns)

	_columns.add_child(_build_sfx_column())
	_columns.add_child(_build_volume_column())

	_director.cue_played.connect(_on_cue_played)


## Button that plays [param cue] (tests).
func get_cue_button(cue: StringName) -> Button:
	return _cue_buttons.get(cue)


func get_director() -> Node:
	return _director


func get_log_text() -> String:
	return _log.text


func _build_sfx_column() -> Control:
	var body := _panel_column("Efectos", 2.0, "SfxPanel")
	for group in AudioCatalog.GROUPS:
		body.add_child(_label(group, false, true))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		body.add_child(flow)
		for cue: StringName in AudioCatalog.CUES:
			if AudioCatalog.CUES[cue]["group"] != group:
				continue
			var button := _button(AudioCatalog.CUES[cue]["label"])
			button.name = "Cue_%s" % cue
			button.pressed.connect(_director.play_cue.bind(cue))
			flow.add_child(button)
			_cue_buttons[cue] = button
		if group == "Avatar":
			var walk := _button("Caminar 3 m")
			walk.name = "Walk"
			walk.pressed.connect(_walk.bind(3.0))
			flow.add_child(walk)
		elif group == "Interfaz":
			var refused := _button("Compra rechazada")
			refused.name = "PurchaseRefused"
			refused.pressed.connect(_director.play_purchase_result.bind(false))
			flow.add_child(refused)
			var mute := _button("Silenciar Crews")
			mute.name = "MuteCrews"
			mute.toggle_mode = true
			mute.toggled.connect(_director.set_notifications_muted)
			flow.add_child(mute)
	return body.get_meta(&"panel")


func _build_volume_column() -> Control:
	var body := _panel_column("Volúmenes", 1.0, "VolumePanel")
	var grid := GridContainer.new()
	grid.name = "Volumes"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	body.add_child(grid)
	for channel: StringName in CHANNELS:
		grid.add_child(_label(CHANNELS[channel]))
		var slider := HSlider.new()
		slider.name = "Volume_%s" % channel
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = _director.get_channel_volume(channel)
		slider.custom_minimum_size = Vector2(160, 32)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value_label := _label("%d %%" % roundi(slider.value * 100.0))
		value_label.custom_minimum_size.x = 72
		slider.value_changed.connect(func(v: float) -> void:
			_director.set_channel_volume(channel, v)
			value_label.text = "%d %%" % roundi(v * 100.0))
		grid.add_child(slider)
		grid.add_child(value_label)
	body.add_child(_label("Último sonido", false, true))
	_log = _label("Nada ha sonado todavía.", true)
	_log.name = "Log"
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_log)
	return body.get_meta(&"panel")


func _panel_column(heading: String, ratio: float, node_name: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	var head := _label(heading)
	head.theme_type_variation = &"HeaderLabel"
	head.add_theme_font_size_override("font_size", 32)
	body.add_child(head)
	body.set_meta(&"panel", panel)
	return body


func _label(text: String, muted: bool = false, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	if muted:
		label.theme_type_variation = &"MutedLabel"
	elif bold:
		label.theme_type_variation = &"BoldLabel"
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.focus_mode = Control.FOCUS_ALL
	return button


## Walks [param metres] in small strides over time, like R1 would send each frame.
func _walk(metres: float) -> void:
	var stride: float = 0.25
	var left: float = metres
	while left > 0.0 and is_inside_tree():
		_director.notify_walked(minf(stride, left))
		left -= stride
		await get_tree().create_timer(0.1).timeout


func _on_cue_played(cue: StringName) -> void:
	var label: String = AudioCatalog.CUES[cue]["label"] if AudioCatalog.CUES.has(cue) else String(cue)
	_log.text = "%s  ·  cue «%s»  ·  bus %s  ·  van %d" % [label, cue, _director.get_cue_bus(cue), _director.get_play_count(cue)]
