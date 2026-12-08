extends Control
## «Crea tu personaje»: minimalist two-phase character creator before a new game.
## Phase 1 (Step.IDENTITY): name and sex over a full-body 3D preview in the room.
## Phase 2 (Step.HAIR): hair style (in the exact same glass pill component as name)
## and a 3-slot rotating hair color wheel, with the camera zoomed directly onto the
## character's head/hair. Both phases share identical screen proportions and alignment.
##
## Every floating action/option button uses the HUD balance / quick-access glass
## polygon language (creator_glass_button.gd -> hud_quick_shape.gd +
## inventory_shape_ring.gd) with no heavy panel behind the controls.
##
## Models arrive by injection: set_model_library({"rig_male": PackedScene,
## "rig_female": PackedScene, ...}) or set_character_models(male, female). Without them
## the preview falls back to a block figure and primitive furniture.
## The view only emits intentions: look_confirmed(look) and back_requested().

## Emitted on confirm: look carries the cinematics' outfit keys (sex, top, bottom, hair,
## glasses, shoes, skin, face, optional top_color / hair_color) and optional name.
signal look_confirmed(look: Dictionary)
## Emitted on back from Phase 1 (or ui_cancel on Phase 1).
signal back_requested()

enum Step { IDENTITY = 0, HAIR = 1 }

const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const CreatorRoom := preload("res://game/presentation/character_creator/scripts/creator_room.gd")
const FocusRing := preload("res://game/presentation/theme/scripts/focus_ring.gd")
const MODEL_IDS: PackedStringArray = ["rig_male", "rig_female"]
const SEXES: PackedStringArray = ["male", "female"]
const SEX_NAMES := {"male": "Hombre", "female": "Mujer"}
const ANIM_IDLE := &"Reposo"
const MAX_NAME_LENGTH := 24
## Hair color palette cycled by the 3-slot rotating carousel (prev, active, next).
## Index 0 ("Original") keeps the rig's authored hair material; other entries set
## look["hair_color"] for RigOutfit.dress().
const HAIR_COLORS: Array[Dictionary] = [
	{"name": "Original", "swatch": Color(0.28, 0.19, 0.13), "color": null},
	{"name": "Negro", "swatch": Color(0.10, 0.09, 0.12), "color": Color(0.10, 0.09, 0.12)},
	{"name": "Castaño claro", "swatch": Color(0.50, 0.33, 0.20), "color": Color(0.50, 0.33, 0.20)},
	{"name": "Rubio", "swatch": Color(0.86, 0.71, 0.36), "color": Color(0.86, 0.71, 0.36)},
	{"name": "Pelirrojo", "swatch": Color(0.72, 0.27, 0.16), "color": Color(0.72, 0.27, 0.16)},
	{"name": "Gris", "swatch": Color(0.76, 0.77, 0.82), "color": Color(0.76, 0.77, 0.82)},
	{"name": "Morado", "swatch": Color(0.56, 0.32, 0.85), "color": Color(0.56, 0.32, 0.85)},
	{"name": "Azul", "swatch": Color(0.22, 0.58, 0.88), "color": Color(0.22, 0.58, 0.88)},
]
const OUTFIT_FIELDS := {"top": "Superior", "bottom": "Inferior", "shoes": "Calzado", "glasses": "Lentes", "skin": "Piel"}
## Degrees per pixel of a mouse drag, and per second at full right stick.
const DRAG_TURN := 0.4
const STICK_TURN := 140.0
## Seconds the slow turn waits after the player turned the character by hand.
const HAND_PAUSE := 2.5
## Camera framing: full body for Phase 1, close-up on head/hair for Phase 2.
const CAMERA_BODY_FROM := Vector3(1.25, 1.44, 4.75)
const CAMERA_BODY_AT := Vector3(0.0, 0.74, 0.0)
const CAMERA_HAIR_FROM := Vector3(0.42, 1.66, 1.48)
const CAMERA_HAIR_AT := Vector3(0.0, 1.50, 0.0)
const CAMERA_TRANSITION_TIME := 0.45

## Degrees per second of the preview's turn (0 with reduce motion).
@export var turn_speed: float = 18.0  # PROVISIONAL (R5: velocidad del giro de la vista previa)
@export var reduce_motion: bool = false

var _models: Dictionary = {}  # "rig_male" / "rig_female" -> PackedScene
var _room_models: Dictionary = {}  # furniture id -> PackedScene
var _look: Dictionary = RigOutfit.default_look("male")
var _step: int = Step.IDENTITY
var _hair_color_index := 0
var _preview: Node3D  # the dressed instance (or the block figure)
var _player: AnimationPlayer
var _avatar_factory: Script
var _outfit_fields: Dictionary = {}
var _outfit_grid: GridContainer
var _editing_outfit := false
var _walk_button: Button
var _dragging := false
var _hand_wait := 0.0
var _glass_buttons: Array[Button] = []
var _camera_t: float = 0.0  # 0.0 = body shot, 1.0 = hair close-up
var _camera_tween: Tween
var _color_tween: Tween
var _icon_home: ImageTexture
var _icon_back: ImageTexture
var _icon_next: ImageTexture
var _icon_play: ImageTexture

@onready var _pivot: Node3D = %Pivot
@onready var _room: Node3D = %Room
@onready var _camera: Camera3D = %PreviewViewport.get_node("Camera")
@onready var _name_wrap: Control = %NameWrap
@onready var _name_input: LineEdit = %NameInput
@onready var _sex_row: Control = %SexRow
@onready var _male_button: Button = %MaleButton
@onready var _female_button: Button = %FemaleButton
@onready var _hair_style_wrap: Control = %HairStyleWrap
@onready var _hair_pill: PanelContainer = %HairPill
@onready var _hair_prev: Button = %HairPrev
@onready var _hair_next: Button = %HairNext
@onready var _hair_label: Label = %HairName
@onready var _hair_color_row: HBoxContainer = %HairColorRow
@onready var _color_prev: Button = %ColorPrev
@onready var _color_current: Button = %ColorCurrent
@onready var _color_next: Button = %ColorNext
@onready var _back_button: Button = %BackButton
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_style()
	var group := ButtonGroup.new()
	_male_button.button_group = group
	_female_button.button_group = group
	_name_input.text_changed.connect(_on_name_changed)
	_name_input.text_submitted.connect(func(_t: String) -> void: focus_default())
	_name_input.gui_input.connect(_on_name_gui_input)
	_male_button.pressed.connect(select_sex.bind("male"))
	_female_button.pressed.connect(select_sex.bind("female"))
	_hair_prev.pressed.connect(step_hair.bind(-1))
	_hair_next.pressed.connect(step_hair.bind(1))
	_color_prev.pressed.connect(step_hair_color.bind(-1))
	_color_current.pressed.connect(step_hair_color.bind(1))
	_color_next.pressed.connect(step_hair_color.bind(1))
	_hair_color_row.gui_input.connect(_on_color_row_gui_input)
	_back_button.pressed.connect(_on_back_pressed)
	_start_button.pressed.connect(_on_primary_pressed)
	_camera.fov = 34.0
	_apply_camera(0.0)
	_room.build(_room_models)
	_apply_step(false)
	_refresh()
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			focus_default.call_deferred())
	if is_visible_in_tree():
		focus_default.call_deferred()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var pads := Input.get_connected_joypads()
	var stick := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X) if not pads.is_empty() else 0.0
	if absf(stick) > 0.25:
		_pivot.rotate_y(deg_to_rad(STICK_TURN * stick) * delta)
		_hand_wait = HAND_PAUSE
	elif _dragging:
		_hand_wait = HAND_PAUSE
	elif _hand_wait > 0.0:
		_hand_wait -= delta
	elif not reduce_motion:
		_pivot.rotate_y(deg_to_rad(turn_speed) * delta)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		if _name_input.has_focus():
			focus_default()
		else:
			_on_back_pressed()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed and _name_input.has_focus():
			_name_input.release_focus()
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotate_y(deg_to_rad((event as InputEventMouseMotion).relative.x * DRAG_TURN))


# --- Public API --------------------------------------------------------------------

## R3's rigged characters by id ("rig_male", "rig_female"); other ids are ignored.
func set_model_library(models: Dictionary) -> void:
	_models.clear()
	_room_models.clear()
	for key: Variant in models:
		if not models[key] is PackedScene:
			continue
		if MODEL_IDS.has(String(key)):
			_models[String(key)] = models[key]
		elif CreatorRoom.MODEL_IDS.has(String(key)):
			_room_models[String(key)] = models[key]
	if is_node_ready():
		_room.build(_room_models)
		_refresh()


## Same as set_model_library with the two rigs.
func set_character_models(male: PackedScene, female: PackedScene) -> void:
	set_model_library({"rig_male": male, "rig_female": female})


## Model ids the creator uses: the two rigs and the room's furniture.
func get_model_ids() -> PackedStringArray:
	var ids := MODEL_IDS.duplicate() if _avatar_factory == null else PackedStringArray()
	ids.append_array(CreatorRoom.MODEL_IDS)
	return ids


## Switches between Phase 1 (Step.IDENTITY: name & sex) and Phase 2 (Step.HAIR: hair & color).
func set_step(step: int, animate: bool = true) -> void:
	var clamped := clampi(step, Step.IDENTITY, Step.HAIR)
	if clamped == _step and is_node_ready():
		return
	_step = clamped
	if is_node_ready():
		_apply_step(animate)
		focus_default()


## Active phase: Step.IDENTITY (0) or Step.HAIR (1).
func get_step() -> int:
	return _step


## Advances from Phase 1 to Phase 2 (or confirms if already on Phase 2).
func next_step() -> void:
	if _step == Step.IDENTITY:
		set_step(Step.HAIR, true)
	else:
		confirm()


## Returns from Phase 2 to Phase 1 (or emits back_requested if already on Phase 1).
func previous_step() -> void:
	if _step == Step.HAIR:
		set_step(Step.IDENTITY, true)
	else:
		back_requested.emit()


## Sets the protagonist's chosen name (trimmed, clamped to MAX_NAME_LENGTH).
func set_character_name(value: String) -> void:
	var clean := value.strip_edges().substr(0, MAX_NAME_LENGTH)
	if clean.is_empty():
		_look.erase("name")
	else:
		_look["name"] = clean
	if is_node_ready() and _name_input.text != clean:
		_name_input.text = clean


## Current protagonist name ("" when left blank).
func get_character_name() -> String:
	return String(_look.get("name", ""))


## Picks the sex: clothes and hair reset to that sex's default; name and hair color
## are preserved.
func select_sex(sex: String) -> void:
	if not SEXES.has(sex):
		return
	if sex != String(_look["sex"]):
		var saved_name := get_character_name()
		var had_hair_color := _look.has("hair_color")
		var saved_hair_color: Variant = _look.get("hair_color")
		_look = _avatar_factory.normalize({"sex": sex}) if _avatar_factory != null else RigOutfit.default_look(sex)
		if not saved_name.is_empty():
			_look["name"] = saved_name
		if had_hair_color:
			_look["hair_color"] = saved_hair_color
	if is_node_ready():
		_refresh()


## Picks hair `value` if the current rig offers it.
func select_hair(value: int) -> void:
	if get_hair_options().has(value):
		_look["hair"] = value
		if is_node_ready():
			_refresh()


## Next (+1) or previous (-1) hair option, wrapping around.
func step_hair(step: int) -> void:
	var options := get_hair_options()
	if options.is_empty():
		return
	var i := maxi(options.find(int(_look["hair"])), 0)
	select_hair(options[posmod(i + step, options.size())])


## Picks a hair color swatch by index in HAIR_COLORS (0 = Original / default texture).
func select_hair_color(index: int) -> void:
	if index < 0 or index >= HAIR_COLORS.size():
		return
	_hair_color_index = index
	var col: Variant = HAIR_COLORS[index]["color"]
	if col == null:
		_look.erase("hair_color")
	else:
		_look["hair_color"] = col
	if is_node_ready():
		_refresh()


## Rotates the 3-color hair carousel by `step` (+1 / -1), wrapping around HAIR_COLORS.
func step_hair_color(step: int) -> void:
	var base := _hair_color_index if _hair_color_index >= 0 else 0
	select_hair_color(posmod(base + step, HAIR_COLORS.size()))
	_pop_active_color()


## Index of the selected hair color swatch in HAIR_COLORS (-1 if custom via set_look).
func get_hair_color_index() -> int:
	return _hair_color_index


## Indices of the 3 colors currently displayed in the rotating carousel [prev, current, next].
func get_visible_hair_color_indices() -> PackedInt32Array:
	var n := HAIR_COLORS.size()
	var cur := _hair_color_index if _hair_color_index >= 0 else 0
	return PackedInt32Array([posmod(cur - 1, n), cur, posmod(cur + 1, n)])


## Copy of the offered hair color options.
func get_hair_color_options() -> Array[Dictionary]:
	return HAIR_COLORS.duplicate(true)


## Starts with a previous choice (sex, hair, hair_color, name and face; clothes stay default).
func set_look(look: Dictionary) -> void:
	_look = _avatar_factory.normalize(look) if _avatar_factory != null else RigOutfit.default_look(String(look.get("sex", "male")))
	if look.get("face") is Dictionary:
		_look["face"] = RigOutfit.DEFAULT_FACE.merged(look["face"], true)
	if look.has("hair") and get_hair_options().has(int(look["hair"])):
		_look["hair"] = int(look["hair"])
	if look.get("hair_color") is Color:
		var chosen_color: Color = look["hair_color"]
		_look["hair_color"] = chosen_color
		_hair_color_index = _match_hair_color(chosen_color)
	else:
		_hair_color_index = 0
	var incoming_name := String(look.get("name", "")).strip_edges().substr(0, MAX_NAME_LENGTH)
	if not incoming_name.is_empty():
		_look["name"] = incoming_name
	if is_node_ready():
		_name_input.text = incoming_name
		_refresh()


## The look being built (a copy).
func get_look() -> Dictionary:
	return _look.duplicate(true)


## Hair values of the current sex's rig (only those present in the model, if injected).
func get_hair_options() -> PackedInt32Array:
	var sex := String(_look["sex"])
	if _avatar_factory != null:
		return PackedInt32Array(_avatar_factory.options(sex, "hair").keys())
	var options := RigOutfit.hair_options(sex)
	var scene: PackedScene = _models.get("rig_" + sex)
	if scene != null and _preview != null and _preview.has_meta(&"rig_sex") and _preview.get_meta(&"rig_sex") == sex:
		var present := RigOutfit.options_in(_preview, "hair")
		var both := PackedInt32Array()
		for value in options:
			if present.has(value):
				both.append(value)
		if not both.is_empty():
			return both
	return options


## Display name of the current hair option.
func get_hair_name() -> String:
	if _avatar_factory != null:
		return _avatar_factory.options(String(_look["sex"]), "hair")[int(_look["hair"])]
	return String((RigOutfit.HAIR_NAMES.get(String(_look["sex"]), {}) as Dictionary).get(int(_look["hair"]), "Peinado %d" % int(_look["hair"])))


## Emits look_confirmed with the chosen look (works from any phase).
func confirm() -> void:
	look_confirmed.emit(get_look())


func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	for btn: Button in _glass_buttons:
		btn.reduce_motion = enabled


## Focuses the primary control of the active phase.
func focus_default() -> void:
	if not is_inside_tree():
		return
	if _step == Step.IDENTITY:
		(_female_button if String(_look["sex"]) == "female" else _male_button).grab_focus()
	else:
		_color_current.grab_focus()


## Focusable controls of the active phase in order (for tests).
func get_focus_chain() -> Array[Control]:
	if _step == Step.IDENTITY:
		var chain: Array[Control] = [_name_input, _male_button, _female_button]
		for field: Control in _outfit_fields.values():
			chain.append(field)
		if _walk_button != null:
			chain.append(_walk_button)
		chain.append_array([_back_button, _start_button])
		return chain
	return [_hair_prev, _hair_next, _color_prev, _color_current, _color_next, _back_button, _start_button]


func set_avatar_factory(factory: Script, editing := false) -> void:
	_avatar_factory = factory
	_look = factory.normalize(_look)
	_editing_outfit = editing
	if editing:
		_build_wardrobe_controls()
	_apply_step(false)
	_refresh()


# A new run starts in the sex's default outfit; only the wardrobe editor changes clothes.
func _build_wardrobe_controls() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 8)
	var stack := _name_wrap.get_parent()
	stack.add_child(grid)
	stack.move_child(grid, _hair_style_wrap.get_index())
	_outfit_grid = grid
	for slot: String in OUTFIT_FIELDS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(column)
		var label := Label.new()
		label.text = OUTFIT_FIELDS[slot]
		label.add_theme_font_size_override(&"font_size", 16)
		column.add_child(label)
		var field := OptionButton.new()
		field.fit_to_longest_item = false
		field.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.custom_minimum_size.y = 42
		column.add_child(field)
		_outfit_fields[slot] = field
		field.item_selected.connect(_select_outfit.bind(slot))
	_walk_button = Button.new()
	_walk_button.text = "Ver caminar"
	_walk_button.toggle_mode = true
	grid.add_child(_walk_button)
	_walk_button.toggled.connect(_preview_walk)


func _select_outfit(index: int, slot: String) -> void:
	var field: OptionButton = _outfit_fields[slot]
	_look[slot] = field.get_item_id(index)
	_build_preview()


func _preview_walk(walk: bool) -> void:
	if _walk_button != null:
		_walk_button.text = "Ver reposo" if walk else "Ver caminar"
	_preview.play_loop(&"Caminar" if walk else ANIM_IDLE)


## The 3D preview instance (for tests): the dressed rig or the block figure.
func get_preview() -> Node3D:
	return _preview


## Camera zoom progress: 0.0 = full body, 1.0 = hair close-up (for tests).
func get_camera_zoom() -> float:
	return _camera_t


# --- Internals ---------------------------------------------------------------------

func _on_back_pressed() -> void:
	previous_step()


func _on_primary_pressed() -> void:
	next_step()


func _on_name_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		focus_default()
		_name_input.accept_event()


func _on_color_row_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			step_hair_color(-1)
			_hair_color_row.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step_hair_color(1)
			_hair_color_row.accept_event()


func _on_name_changed(new_text: String) -> void:
	var clean := new_text.strip_edges().substr(0, MAX_NAME_LENGTH)
	if clean.is_empty():
		_look.erase("name")
	else:
		_look["name"] = clean


func _match_hair_color(col: Color) -> int:
	for i in range(1, HAIR_COLORS.size()):
		if (HAIR_COLORS[i]["color"] as Color).is_equal_approx(col):
			return i
	return -1


## Shared translucent glass pill style used by both NameInput (Phase 1) and HairPill (Phase 2).
func _glass_pill_style(pad_h: int = 20, pad_v: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.TRACK, 0.42)
	box.set_corner_radius_all(24)
	box.corner_detail = 8
	box.anti_aliasing = true
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.set_border_width_all(UiTokens.BORDER)
	box.border_color = Color(Palette.TEXT_MUTED, 0.65)
	return box


func _pill_arrow_box(alpha: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.TEXT_MUTED, alpha)
	box.set_corner_radius_all(20)
	box.corner_detail = 8
	box.anti_aliasing = true
	return box


func _style() -> void:
	# Exact same translucent glass pill for Phase 1 NameInput and Phase 2 HairPill.
	_name_input.add_theme_stylebox_override(&"normal", _glass_pill_style(20, 8))
	_name_input.add_theme_stylebox_override(&"focus", FocusRing.ring(24, false))
	_name_input.add_theme_color_override(&"font_color", Palette.TEXT)
	_name_input.add_theme_color_override(&"font_placeholder_color", Color(Palette.TEXT_MUTED, 0.78))

	_hair_pill.add_theme_stylebox_override(&"panel", _glass_pill_style(4, 2))
	_hair_label.add_theme_color_override(&"font_color", Palette.TEXT)
	_hair_label.add_theme_constant_override(&"outline_size", 0)

	for b: Button in [_hair_prev, _hair_next]:
		b.text = ""
		b.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override(&"hover", _pill_arrow_box(0.20))
		b.add_theme_stylebox_override(&"pressed", _pill_arrow_box(0.32))
		b.add_theme_stylebox_override(&"disabled", StyleBoxEmpty.new())
		b.add_theme_stylebox_override(&"focus", FocusRing.ring(20, false))

	# HUD-balance glass polygon language on every floating button.
	_back_button.idle_tint = QuickShape.NEUTRAL
	_back_button.spin_direction = -1.0

	_start_button.idle_tint = Palette.BUTTON
	_start_button.active_tint = Palette.BUTTON
	_start_button.spin_direction = 1.0

	_male_button.idle_tint = QuickShape.NEUTRAL
	_male_button.active_tint = Palette.BUTTON
	_male_button.idle_kind = QuickShape.Kind.HEXAGON
	_male_button.active_kind = QuickShape.Kind.CIRCLE
	_male_button.spin_direction = 1.0

	_female_button.idle_tint = QuickShape.NEUTRAL
	_female_button.active_tint = Palette.BUTTON
	_female_button.idle_kind = QuickShape.Kind.HEXAGON
	_female_button.active_kind = QuickShape.Kind.CIRCLE
	_female_button.spin_direction = -1.0

	_color_prev.idle_kind = QuickShape.Kind.HEXAGON
	_color_prev.active_kind = QuickShape.Kind.HEXAGON
	_color_prev.has_swatch = true
	_color_prev.spin_direction = -1.0

	_color_current.idle_kind = QuickShape.Kind.CIRCLE
	_color_current.active_kind = QuickShape.Kind.CIRCLE
	_color_current.has_swatch = true
	_color_current.spin_direction = 1.0

	_color_next.idle_kind = QuickShape.Kind.HEXAGON
	_color_next.active_kind = QuickShape.Kind.HEXAGON
	_color_next.has_swatch = true
	_color_next.spin_direction = 1.0

	_glass_buttons = [_back_button, _start_button, _male_button, _female_button, _color_prev, _color_current, _color_next]
	for btn: Button in _glass_buttons:
		btn.reduce_motion = reduce_motion

	# Crisp SDF anti-aliased icons (no text labels on icon buttons).
	_icon_home = _home_icon()
	_icon_back = _arrow_icon(false)
	_icon_next = _arrow_icon(true)
	_icon_play = _play_icon()
	_male_button.icon = _sex_icon(false)
	_female_button.icon = _sex_icon(true)
	_hair_prev.icon = _chevron_icon(false)
	_hair_next.icon = _chevron_icon(true)
	_back_button.icon = _icon_home
	_start_button.icon = _icon_next

	(%Shade as Control).draw.connect(_draw_shade)


func _apply_step(animate: bool) -> void:
	var on_identity := _step == Step.IDENTITY
	if is_instance_valid(_outfit_grid):
		_outfit_grid.visible = on_identity
	_name_wrap.visible = on_identity
	_sex_row.visible = on_identity
	_hair_style_wrap.visible = not on_identity
	_hair_color_row.visible = not on_identity

	_back_button.tooltip_text = "Menú" if on_identity else "Volver"
	_back_button.icon = _icon_home if on_identity else _icon_back
	_start_button.tooltip_text = "Siguiente" if on_identity else ("Aplicar" if _editing_outfit else "Empezar")
	_start_button.icon = _icon_next if on_identity else _icon_play

	_chain_focus()
	_move_camera(0.0 if on_identity else 1.0, animate)


func _move_camera(target: float, animate: bool) -> void:
	if _camera_tween != null:
		_camera_tween.kill()
		_camera_tween = null
	if animate and not reduce_motion and is_inside_tree():
		_camera_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_camera_tween.tween_method(_apply_camera, _camera_t, target, CAMERA_TRANSITION_TIME)
	else:
		_apply_camera(target)


func _apply_camera(t: float) -> void:
	_camera_t = clampf(t, 0.0, 1.0)
	var from := CAMERA_BODY_FROM.lerp(CAMERA_HAIR_FROM, _camera_t)
	var at := CAMERA_BODY_AT.lerp(CAMERA_HAIR_AT, _camera_t)
	_camera.look_at_from_position(from, at)
	_camera.h_offset = 0.0


func _pop_active_color() -> void:
	if reduce_motion or not is_inside_tree():
		return
	if _color_tween != null:
		_color_tween.kill()
	_color_current.pivot_offset = _color_current.size * 0.5
	_color_current.scale = Vector2(0.86, 0.86)
	_color_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_color_tween.tween_property(_color_current, ^"scale", Vector2.ONE, 0.18)


## Subtle bottom floor vignette so floating glass controls read crisply.
func _draw_shade() -> void:
	var shade := %Shade as Control
	var ink := Palette.OUTLINE
	var clear := Color(ink, 0.0)
	var floor_ink := Color(ink, 0.42)
	var h := shade.size.y
	var x := shade.size.x
	var top := h - 250.0
	shade.draw_polygon(
		PackedVector2Array([Vector2(0, top), Vector2(x, top), Vector2(x, h), Vector2(0, h)]),
		PackedColorArray([clear, clear, floor_ink, floor_ink]))


# --- Anti-aliased SDF Icon Generators ---------------------------------------------

static func _sd_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / maxf(ba.dot(ba), 0.0001), 0.0, 1.0)
	return (pa - ba * h).length()


static func _sd_triangle(p: Vector2, p0: Vector2, p1: Vector2, p2: Vector2) -> float:
	var e0 := p1 - p0
	var e1 := p2 - p1
	var e2 := p0 - p2
	var v0 := p - p0
	var v1 := p - p1
	var v2 := p - p2
	var pq0 := v0 - e0 * clampf(v0.dot(e0) / e0.dot(e0), 0.0, 1.0)
	var pq1 := v1 - e1 * clampf(v1.dot(e1) / e1.dot(e1), 0.0, 1.0)
	var pq2 := v2 - e2 * clampf(v2.dot(e2) / e2.dot(e2), 0.0, 1.0)
	var s := signf(e0.x * e2.y - e0.y * e2.x)
	var d0 := Vector2(pq0.dot(pq0), s * (v0.x * e0.y - v0.y * e0.x))
	var d1 := Vector2(pq1.dot(pq1), s * (v1.x * e1.y - v1.y * e1.x))
	var d2 := Vector2(pq2.dot(pq2), s * (v2.x * e2.y - v2.y * e2.x))
	var d := Vector2(minf(minf(d0.x, d1.x), d2.x), minf(minf(d0.y, d1.y), d2.y))
	return -sqrt(d.x) * signf(d.y)


static func _aa_alpha(dist: float) -> float:
	return clampf(0.5 - dist * 0.85, 0.0, 1.0)


## Smooth anti-aliased figure glyph for sex toggles (34x34).
func _sex_icon(female: bool) -> ImageTexture:
	var n := 34
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var cx := n * 0.5
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d_head := p.distance_to(Vector2(cx, 8.5)) - 4.8
			var d_body: float
			if female:
				var top_y := 15.0
				var bot_y := 30.0
				var t := clampf((p.y - top_y) / (bot_y - top_y), 0.0, 1.0)
				var half_w := lerpf(4.4, 10.2, t)
				var dx := absf(p.x - cx) - half_w
				var dy := maxf(top_y - p.y, p.y - bot_y)
				d_body = maxf(dx, dy)
			else:
				var top_y := 15.0
				var bot_y := 30.0
				var dx := absf(p.x - cx) - 6.8
				var dy := maxf(top_y - p.y, p.y - bot_y)
				var torso := maxf(dx, dy)
				var gap := maxf(24.0 - p.y, absf(p.x - cx) - 1.0)
				d_body = maxf(torso, -gap)
			var a := _aa_alpha(minf(d_head, d_body))
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Smooth anti-aliased chevron (< or >) for hair prev/next inside HairPill (20x20).
func _chevron_icon(right: bool) -> ImageTexture:
	var n := 20
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var tip := Vector2(13.0, 10.0) if right else Vector2(7.0, 10.0)
	var top := Vector2(7.5, 4.5) if right else Vector2(12.5, 4.5)
	var bot := Vector2(7.5, 15.5) if right else Vector2(12.5, 15.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := minf(_sd_segment(p, top, tip), _sd_segment(p, tip, bot)) - 1.5
			var a := _aa_alpha(d)
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Smooth anti-aliased arrow (← or →) for Back / Next icon buttons (34x34).
func _arrow_icon(right: bool) -> ImageTexture:
	var n := 34
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var tip := Vector2(25.5, 17.0) if right else Vector2(8.5, 17.0)
	var tail := Vector2(8.5, 17.0) if right else Vector2(25.5, 17.0)
	var wing_x := 17.0
	var wing_top := Vector2(wing_x, 8.5)
	var wing_bot := Vector2(wing_x, 25.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := minf(_sd_segment(p, tip, tail), minf(_sd_segment(p, tip, wing_top), _sd_segment(p, tip, wing_bot))) - 2.1
			var a := _aa_alpha(d)
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _sd_round_box(p: Vector2, center: Vector2, half_size: Vector2, radius: float) -> float:
	var q := (p - center).abs() - (half_size - Vector2(radius, radius))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


## Smooth anti-aliased house icon for returning to the main menu in Phase 1 (34x34).
func _home_icon() -> ImageTexture:
	var n := 34
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var v0 := Vector2(17.0, 6.4)
	var v1 := Vector2(28.2, 16.8)
	var v2 := Vector2(5.8, 16.8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d_roof := _sd_triangle(p, v0, v1, v2) - 1.0
			var d_body := _sd_round_box(p, Vector2(17.0, 21.9), Vector2(7.6, 6.1), 1.5)
			var d_door := _sd_round_box(p, Vector2(17.0, 25.4), Vector2(2.4, 4.0), 1.2)
			var d := maxf(minf(d_roof, d_body), -d_door)
			var a := _aa_alpha(d)
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Smooth anti-aliased rounded play triangle (▶) for StartButton in Phase 2 (36x36).
func _play_icon() -> ImageTexture:
	var n := 36
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var v0 := Vector2(11.5, 8.5)
	var v1 := Vector2(27.5, 18.0)
	var v2 := Vector2(11.5, 27.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _sd_triangle(p, v0, v1, v2) - 2.0
			var a := _aa_alpha(d)
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _chain_focus() -> void:
	var chain := get_focus_chain()
	for i in chain.size():
		var c := chain[i]
		c.focus_mode = Control.FOCUS_ALL
		c.focus_next = c.get_path_to(chain[(i + 1) % chain.size()])
		c.focus_previous = c.get_path_to(chain[(i - 1 + chain.size()) % chain.size()])

	if _step == Step.IDENTITY:
		_name_input.focus_neighbor_bottom = _name_input.get_path_to(_male_button)
		_name_input.focus_neighbor_top = _name_input.get_path_to(_male_button)
		_name_input.focus_neighbor_left = _name_input.get_path_to(_back_button)
		_name_input.focus_neighbor_right = _name_input.get_path_to(_start_button)

		_back_button.focus_neighbor_right = _back_button.get_path_to(_male_button)
		_back_button.focus_neighbor_left = _back_button.get_path_to(_start_button)
		_back_button.focus_neighbor_top = _back_button.get_path_to(_name_input)

		_male_button.focus_neighbor_left = _male_button.get_path_to(_back_button)
		_male_button.focus_neighbor_right = _male_button.get_path_to(_female_button)
		_male_button.focus_neighbor_top = _male_button.get_path_to(_name_input)
		_male_button.focus_neighbor_bottom = _male_button.get_path_to(_name_input)

		_female_button.focus_neighbor_left = _female_button.get_path_to(_male_button)
		_female_button.focus_neighbor_right = _female_button.get_path_to(_start_button)
		_female_button.focus_neighbor_top = _female_button.get_path_to(_name_input)
		_female_button.focus_neighbor_bottom = _female_button.get_path_to(_name_input)

		_start_button.focus_neighbor_left = _start_button.get_path_to(_female_button)
		_start_button.focus_neighbor_right = _start_button.get_path_to(_back_button)
		_start_button.focus_neighbor_top = _start_button.get_path_to(_name_input)
	else:
		_hair_prev.focus_neighbor_left = _hair_prev.get_path_to(_back_button)
		_hair_prev.focus_neighbor_right = _hair_prev.get_path_to(_hair_next)
		_hair_prev.focus_neighbor_bottom = _hair_prev.get_path_to(_color_prev)
		_hair_prev.focus_neighbor_top = _hair_prev.get_path_to(_color_prev)

		_hair_next.focus_neighbor_left = _hair_next.get_path_to(_hair_prev)
		_hair_next.focus_neighbor_right = _hair_next.get_path_to(_start_button)
		_hair_next.focus_neighbor_bottom = _hair_next.get_path_to(_color_next)
		_hair_next.focus_neighbor_top = _hair_next.get_path_to(_color_next)

		_back_button.focus_neighbor_right = _back_button.get_path_to(_color_prev)
		_back_button.focus_neighbor_left = _back_button.get_path_to(_start_button)
		_back_button.focus_neighbor_top = _back_button.get_path_to(_hair_prev)

		_color_prev.focus_neighbor_left = _color_prev.get_path_to(_back_button)
		_color_prev.focus_neighbor_right = _color_prev.get_path_to(_color_current)
		_color_prev.focus_neighbor_top = _color_prev.get_path_to(_hair_prev)
		_color_prev.focus_neighbor_bottom = _color_prev.get_path_to(_hair_prev)

		_color_current.focus_neighbor_left = _color_current.get_path_to(_color_prev)
		_color_current.focus_neighbor_right = _color_current.get_path_to(_color_next)
		_color_current.focus_neighbor_top = _color_current.get_path_to(_hair_next)
		_color_current.focus_neighbor_bottom = _color_current.get_path_to(_hair_next)

		_color_next.focus_neighbor_left = _color_next.get_path_to(_color_current)
		_color_next.focus_neighbor_right = _color_next.get_path_to(_start_button)
		_color_next.focus_neighbor_top = _color_next.get_path_to(_hair_next)
		_color_next.focus_neighbor_bottom = _color_next.get_path_to(_hair_next)

		_start_button.focus_neighbor_left = _start_button.get_path_to(_color_next)
		_start_button.focus_neighbor_right = _start_button.get_path_to(_back_button)
		_start_button.focus_neighbor_top = _start_button.get_path_to(_hair_next)


func _refresh() -> void:
	var sex := String(_look["sex"])
	_male_button.set_pressed_no_signal(sex == "male")
	_female_button.set_pressed_no_signal(sex == "female")
	_male_button.refresh_visual()
	_female_button.refresh_visual()
	_refresh_color_carousel()
	_build_preview()
	if not get_hair_options().has(int(_look["hair"])):
		_look["hair"] = get_hair_options()[0]
		_build_preview()
	_hair_label.text = get_hair_name()
	for slot: String in _outfit_fields:
		var field: OptionButton = _outfit_fields[slot]
		var options: Dictionary = _avatar_factory.options(sex, slot)
		field.clear()
		for id: int in options:
			field.add_item(options[id], id)
		field.select(field.get_item_index(int(_look[slot])))


func _refresh_color_carousel() -> void:
	var indices := get_visible_hair_color_indices()
	var slots: Array[Button] = [_color_prev, _color_current, _color_next]
	for k in 3:
		var btn := slots[k]
		var entry: Dictionary = HAIR_COLORS[indices[k]]
		var swatch_color: Color = entry["swatch"]
		if k == 1 and _hair_color_index < 0 and _look.get("hair_color") is Color:
			swatch_color = _look["hair_color"]
		var glass_tint := swatch_color.lightened(0.32) if swatch_color.get_luminance() < 0.14 else swatch_color
		btn.swatch_color = swatch_color
		btn.idle_tint = glass_tint
		btn.active_tint = glass_tint
		btn.tooltip_text = String(entry["name"])
		if k == 1:
			btn.set_pressed_no_signal(true)
		btn.refresh_visual(false)


func _build_preview() -> void:
	var sex := String(_look["sex"])
	if _avatar_factory != null:
		if _preview == null or _preview.get_meta(&"avatar_sex", "") != sex:
			if _preview != null:
				_preview.free()
			_preview = _avatar_factory.new() as Node3D
			_preview.set_meta(&"avatar_sex", sex)
			_pivot.add_child(_preview)
			_preview.build(_look)
			_preview_walk(_walk_button != null and _walk_button.button_pressed)
		else:
			_preview.dress(_look)
		return
	var scene: PackedScene = _models.get("rig_" + sex)
	var reuse: bool = _preview != null and _preview.has_meta(&"rig_sex") and _preview.get_meta(&"rig_sex") == sex and scene != null
	if not reuse:
		if _preview != null:
			_preview.free()
			_preview = null
			_player = null
		if scene != null:
			_preview = scene.instantiate() as Node3D
			_preview.name = "Model"
			_preview.set_meta(&"rig_sex", sex)
			_pivot.add_child(_preview)
			var players := _preview.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				_player = players[0]
				if _player.has_animation(ANIM_IDLE):
					_player.animation_finished.connect(func(_n: StringName) -> void: _player.play(ANIM_IDLE))
					_player.play(ANIM_IDLE)
		else:
			_preview = _block_figure()
			_pivot.add_child(_preview)
	if _preview.has_meta(&"rig_sex"):
		RigOutfit.dress(_preview, _look)
	else:
		_paint_block_figure(_preview)


## Fallback without the rigs: a block figure in the look's colors.
func _block_figure() -> Node3D:
	var root := Node3D.new()
	root.name = "BlockFigure"
	for part: Array in [["Legs", Vector3(0.34, 0.85, 0.22), 0.425], ["Body", Vector3(0.44, 0.62, 0.26), 1.16],
			["Head", Vector3(0.24, 0.27, 0.25), 1.62], ["Hair", Vector3(0.27, 0.1, 0.28), 1.79]]:
		var mesh := MeshInstance3D.new()
		mesh.name = part[0]
		var box := BoxMesh.new()
		box.size = part[1]
		mesh.mesh = box
		mesh.position.y = part[2]
		root.add_child(mesh)
	return root


func _paint_block_figure(root: Node3D) -> void:
	var colors := {"Legs": Color(0.22, 0.32, 0.55), "Body": _look.get("top_color", Color(0.36, 0.24, 0.55)),
		"Head": RigOutfit.skin_color(int(_look.get("skin", RigOutfit.DEFAULT_SKIN))),
		"Hair": _look.get("hair_color", Color(0.15, 0.1, 0.07))}
	for name: String in colors:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[name]
		(root.get_node(name) as MeshInstance3D).material_override = mat
	var hair := root.get_node("Hair") as MeshInstance3D
	var long := String(_look["sex"]) == "female" and int(_look["hair"]) == 2
	hair.scale = Vector3(1, 3.2 if long else 1.0, 1)
	hair.position.y = 1.7 if long else 1.79
