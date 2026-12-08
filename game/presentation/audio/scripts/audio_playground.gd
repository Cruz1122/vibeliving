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
const BUTTON_TEXT_SIZE := 22
const SubtitleBarScene: PackedScene = preload("res://game/presentation/audio/subtitle_bar.tscn")
## Sample lines for the voice buttons: placeholder text, not content. # PROVISIONAL (R5)
const LINES: Array[Array] = [
	["Cliente", "Cliente", "Necesito la app para ayer, pero que sea escalable y con inteligencia artificial."],
	["Vendedor", "Vendedor", "Este portátil trae lucecitas: eso sube la productividad."],
	["Tú", "Tú", "¡Sinergia!"],
]

var _subtitle_bar: Control
@onready var _director: Node = $AudioDirector

var _cue_buttons: Dictionary[StringName, Button] = {}
var _log: Label
var _columns: HBoxContainer
var _now: Label
var _employees_label: Label
var _place_buttons: Dictionary[StringName, Button] = {}
var _stage_buttons: Dictionary[StringName, Button] = {}
var _phone_buttons: Array[Button] = []
var _song_buttons: Array[Button] = []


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
	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 24)
	stack.add_child(header)
	header.add_child(title)
	var subtitle := _label("Cada botón hace la acción que causa su sonido. Todo sale de make_sounds.py, sin muestras externas.", true)
	subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.size_flags_vertical = Control.SIZE_FILL
	header.add_child(subtitle)
	header.add_child(_subtitles_toggle())

	_columns = HBoxContainer.new()
	_columns.name = "Columns"
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 24)
	stack.add_child(_columns)

	_columns.add_child(_build_sfx_column())
	_compact_buttons(_columns.get_node("SfxPanel"))
	_columns.add_child(_build_soundscape_column())
	_columns.add_child(_build_stopify_column())

	_subtitle_bar = SubtitleBarScene.instantiate()
	add_child(_subtitle_bar)
	_director.subtitle_requested.connect(_subtitle_bar.show_line)

	_director.cue_played.connect(_on_cue_played)
	_director.stopify_state_changed.connect(func(_t: int, _p: bool) -> void: _refresh_soundscape_ui())
	_refresh_soundscape_ui()


func get_subtitle_bar() -> Control:
	return _subtitle_bar


## Button that plays [param cue] (tests).
func get_cue_button(cue: StringName) -> Button:
	return _cue_buttons.get(cue)


func get_director() -> Node:
	return _director


func get_log_text() -> String:
	return _log.text


func _build_sfx_column() -> Control:
	var body := _panel_column("Efectos", 1.2, "SfxPanel")
	body.add_theme_constant_override("separation", 8)  # every effect fits in 1920x1080
	for group in AudioCatalog.GROUPS:
		body.add_child(_label(group, false, true))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 6)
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
	body.add_child(_label("Subtítulos: quién habla", false, true))
	var voices := _flow(body)
	for i in LINES.size():
		var button := _button(LINES[i][0])
		button.name = "Line_%d" % i
		button.pressed.connect(_director.speak.bind(LINES[i][1], LINES[i][2]))
		voices.add_child(button)
	return body.get_meta(&"panel")


## The options' subtitles switch (#177), in the header.
func _subtitles_toggle() -> Button:
	var subtitles := _button("Subtítulos: sí")
	subtitles.name = "Subtitles"
	subtitles.toggle_mode = true
	subtitles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	subtitles.button_pressed = _director.is_subtitles_enabled()
	subtitles.toggled.connect(func(on: bool) -> void:
		_director.set_subtitles_enabled(on)
		subtitles.text = "Subtítulos: sí" if on else "Subtítulos: no")
	return subtitles


func _build_soundscape_column() -> Control:
	var body := _panel_column("Ambiente y música", 1.2, "SoundscapePanel")
	body.add_child(_label("Lugar", false, true))
	var places := _flow(body)
	var place_group := ButtonGroup.new()
	for id: StringName in AudioCatalog.PLACES:
		var button := _button(AudioCatalog.PLACES[id]["label"])
		button.name = "Place_%s" % id
		button.toggle_mode = true
		button.button_group = place_group
		button.pressed.connect(func() -> void:
			_director.set_place(id)
			_refresh_soundscape_ui())
		places.add_child(button)
		_place_buttons[id] = button

	body.add_child(_label("Etapa", false, true))
	var stages := _flow(body)
	var stage_group := ButtonGroup.new()
	for id: StringName in AudioCatalog.STAGES:
		var button := _button(AudioCatalog.STAGES[id]["label"])
		button.name = "Stage_%s" % id
		button.toggle_mode = true
		button.button_group = stage_group
		button.pressed.connect(func() -> void:
			_director.set_stage(id)
			_refresh_soundscape_ui())
		stages.add_child(button)
		_stage_buttons[id] = button

	_employees_label = _label("", false, true)
	body.add_child(_employees_label)
	var slider := HSlider.new()
	slider.name = "Employees"
	slider.min_value = 0
	slider.max_value = 20
	slider.step = 1
	slider.custom_minimum_size = Vector2(0, 32)
	_style_slider(slider)
	slider.value_changed.connect(func(v: float) -> void:
		_director.set_working_employees(int(v))
		_refresh_soundscape_ui())
	body.add_child(slider)
	_add_volumes(body)
	return body.get_meta(&"panel")


func _build_stopify_column() -> Control:
	var body := _panel_column("Stopify", 1.15, "StopifyPanel")
	var phones := _flow(body)
	phones.add_theme_constant_override("h_separation", 6)
	var phone_group := ButtonGroup.new()
	for level in [1, 2, 3]:
		var button := _button("Nivel %d" % level)
		button.tooltip_text = "Celular de nivel %d" % level
		button.name = "Phone_%d" % level
		button.toggle_mode = true
		button.button_group = phone_group
		button.pressed.connect(func() -> void:
			_director.set_phone_level(level)
			_refresh_soundscape_ui())
		phones.add_child(button)
		_phone_buttons.append(button)
	var pause := _button("Pausa")
	pause.name = "StopifyPause"
	pause.pressed.connect(_director.pause_stopify)
	phones.add_child(pause)
	var songs := VBoxContainer.new()
	songs.add_theme_constant_override("separation", 6)
	body.add_child(songs)
	for i in AudioCatalog.SONGS.size():
		var button := _button(AudioCatalog.SONGS[i]["title"])
		button.name = "Song_%d" % i
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.pressed.connect(_director.play_stopify.bind(i))
		songs.add_child(button)
		_song_buttons.append(button)
	body.add_child(_label("Último sonido", false, true))
	_log = _label("Nada ha sonado todavía.", true)
	_log.name = "Log"
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_log)
	body.add_child(_label("Suena ahora", false, true))
	_now = _label("", true)
	_now.name = "Now"
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_now)
	return body.get_meta(&"panel")


func _flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	parent.add_child(flow)
	return flow


## Slimmer padding for the buttons under [param root] (the effects column holds the most
## buttons). Call it once [param root] is in the tree, so it copies the theme's styles.
func _compact_buttons(root: Node) -> void:
	const STATES: PackedStringArray = ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]
	for button: Button in root.find_children("*", "Button", true, false):
		for state in STATES:
			var style: StyleBox = button.get_theme_stylebox(state)
			if style == null:
				continue
			style = style.duplicate()
			style.content_margin_left = 16.0
			style.content_margin_right = 16.0
			style.content_margin_top = 8.0
			style.content_margin_bottom = 8.0
			button.add_theme_stylebox_override(state, style)


func _refresh_soundscape_ui() -> void:
	if _employees_label == null:
		return
	_employees_label.text = "Empleados trabajando: %d" % _director.get_working_employees()
	var available: int = _director.get_stopify_titles().size()
	for i in _phone_buttons.size():
		var unlocked: int = 0
		for song in AudioCatalog.SONGS:
			if song["min_phone_level"] <= i + 1:
				unlocked += 1
		_phone_buttons[i].set_pressed_no_signal(unlocked == available)
	var state: Dictionary = _director.get_stopify_state()
	for i in _song_buttons.size():
		var locked: bool = i >= available
		_song_buttons[i].disabled = locked
		var prefix: String = "▶ " if i == state["track"] and state["playing"] else ""
		var suffix: String = "  (celular %d)" % AudioCatalog.SONGS[i]["min_phone_level"] if locked else ""
		_song_buttons[i].text = prefix + AudioCatalog.SONGS[i]["title"] + suffix
	for id: StringName in _place_buttons:
		_place_buttons[id].set_pressed_no_signal(id == _director.get_place())
	for id: StringName in _stage_buttons:
		_stage_buttons[id].set_pressed_no_signal(id == _director.get_stage())
	var layers: PackedStringArray = []
	for id: StringName in _director.get_active_layers():
		var text: String = AudioCatalog.LOOPS[id]["label"]
		if String(id).begins_with("amb_keys"):
			text += " (%.0f dB)" % _director.get_layer_db(id)
		layers.append(text)
	var music: StringName = _director.get_current_music()
	var music_text: String = AudioCatalog.LOOPS[music]["label"] if music != &"" else "ninguna"
	if _director.is_music_yielding():
		music_text = "Stopify (%s cede)" % music_text
	_now.text = "Ambiente: %s\nMúsica: %s" % [", ".join(layers) if not layers.is_empty() else "ninguno", music_text]


func _add_volumes(body: VBoxContainer) -> void:
	body.add_child(_label("Volúmenes", false, true))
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
		slider.custom_minimum_size = Vector2(120, 32)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value_label := _label("%d %%" % roundi(slider.value * 100.0))
		value_label.custom_minimum_size.x = 72
		slider.value_changed.connect(func(v: float) -> void:
			_director.set_channel_volume(channel, v)
			value_label.text = "%d %%" % roundi(v * 100.0))
		_style_slider(slider)
		grid.add_child(slider)
		grid.add_child(value_label)


## A visible track for the sliders over the dark panel.
func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.PANEL_BORDER.lightened(0.25)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = Palette.BUTTON
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)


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
	button.add_theme_font_size_override("font_size", BUTTON_TEXT_SIZE)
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
	_log.text = "%s · bus %s · van %d" % [label, _director.get_cue_bus(cue), _director.get_play_count(cue)]
