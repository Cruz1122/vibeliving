extends Control
## «Crea tu personaje»: before a new game the player picks the protagonist's sex and
## hair; the clothes are the default ones of each sex (RigOutfit.DEFAULT_LOOKS) and
## the skin tone stays the default. A slowly turning 3D preview shows R3's rigged
## character (rigged_male.glb / rigged_female.glb, Reposo animation) dressed by the
## same helper the cinematics use (cinematics/scripts/rig_outfit.gd).
##
## The preview stands in the protagonist's room (creator_room.gd: the intro's home,
## warm lamp light), seen at three quarters. The protagonist wears the default face
## (RigOutfit.DEFAULT_FACE, look key "face") on the head bone.
##
## The models arrive by injection, like the cinematics: R1 passes them with
## set_model_library({"rig_male": PackedScene, "rig_female": PackedScene, ...}) (plus,
## optional, the room's furniture: CreatorRoom.MODEL_IDS) or set_character_models(male,
## female). Without them the preview is a block figure and the furniture primitives.
## The view only reports intentions: look_confirmed(look) and back_requested().

## «Empezar»: the chosen look, with the outfit keys of the cinematics
## (sex, top, bottom, hair, glasses, shoes, skin, face and, optional, top_color).
signal look_confirmed(look: Dictionary)
## «Atrás» (or ui_cancel): the player wants to go back.
signal back_requested()

const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const CreatorRoom := preload("res://game/presentation/character_creator/scripts/creator_room.gd")
const FocusRing := preload("res://game/presentation/theme/scripts/focus_ring.gd")
const MenuStyle := preload("res://game/presentation/menus/scripts/menu_style.gd")
const SECONDARY_TINT := MenuStyle.SECONDARY_TINT
const ButtonMotion := preload("res://game/presentation/theme/scripts/button_motion.gd")
const MODEL_IDS: PackedStringArray = ["rig_male", "rig_female"]
const SEXES: PackedStringArray = ["male", "female"]
const SEX_NAMES := {"male": "Hombre", "female": "Mujer"}
const ANIM_IDLE := &"Reposo"
## The subtitle per sex (the clothes are each sex's default).
const HINTS := {
	"male": "Elige sexo y peinado; llevas tu ropa de siempre: buzo morado y jean.",
	"female": "Elige sexo y peinado; llevas tu ropa de siempre: blusa morada y jean.",
}
## Camera at three quarters, looking at the character in the room.
const CAMERA_FROM := Vector3(2.0, 1.55, 3.4)
const CAMERA_AT := Vector3(0.1, 1.05, -0.45)

## Degrees per second of the preview's turn (0 with reduce motion).
@export var turn_speed: float = 18.0  # PROVISIONAL (R5: velocidad del giro de la vista previa)
@export var reduce_motion: bool = false

var _models: Dictionary = {}  # "rig_male" / "rig_female" -> PackedScene
var _room_models: Dictionary = {}  # furniture id -> PackedScene
var _look: Dictionary = RigOutfit.default_look("male")
var _preview: Node3D  # the dressed instance (or the block figure)
var _player: AnimationPlayer

@onready var _pivot: Node3D = %Pivot
@onready var _room: Node3D = %Room
@onready var _camera: Camera3D = %PreviewViewport.get_node("Camera")
@onready var _hint: Label = %Hint
@onready var _male_button: Button = %MaleButton
@onready var _female_button: Button = %FemaleButton
@onready var _hair_prev: Button = %HairPrev
@onready var _hair_next: Button = %HairNext
@onready var _hair_label: Label = %HairName
var _motions: Array[Node] = []
@onready var _back_button: Button = %BackButton
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_style()
	var group := ButtonGroup.new()
	_male_button.button_group = group
	_female_button.button_group = group
	_male_button.pressed.connect(select_sex.bind("male"))
	_female_button.pressed.connect(select_sex.bind("female"))
	_hair_prev.pressed.connect(step_hair.bind(-1))
	_hair_next.pressed.connect(step_hair.bind(1))
	_back_button.pressed.connect(func() -> void: back_requested.emit())
	_start_button.pressed.connect(confirm)
	_chain_focus()
	_camera.look_at_from_position(CAMERA_FROM, CAMERA_AT)
	_room.build(_room_models)
	_refresh()
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			focus_default.call_deferred())
	if is_visible_in_tree():
		focus_default.call_deferred()


func _process(delta: float) -> void:
	if not reduce_motion and is_visible_in_tree():
		_pivot.rotate_y(deg_to_rad(turn_speed) * delta)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		back_requested.emit()
		get_viewport().set_input_as_handled()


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
	var ids := MODEL_IDS.duplicate()
	ids.append_array(CreatorRoom.MODEL_IDS)
	return ids


## Picks the sex: the clothes go back to that sex's default and the hair to its
## default (the hair options differ per rig).
func select_sex(sex: String) -> void:
	if not SEXES.has(sex):
		return
	if sex != String(_look["sex"]):
		_look = RigOutfit.default_look(sex)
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


## Starts with a previous choice (sex, hair and face; the clothes stay the defaults).
func set_look(look: Dictionary) -> void:
	_look = RigOutfit.default_look(String(look.get("sex", "male")))
	if look.get("face") is Dictionary:
		_look["face"] = RigOutfit.DEFAULT_FACE.merged(look["face"], true)
	if look.has("hair") and get_hair_options().has(int(look["hair"])):
		_look["hair"] = int(look["hair"])
	if is_node_ready():
		_refresh()


## The look being built (a copy).
func get_look() -> Dictionary:
	return _look.duplicate(true)


## Hair values of the current sex's rig (only those present in the model, if injected).
func get_hair_options() -> PackedInt32Array:
	var sex := String(_look["sex"])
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
	return String((RigOutfit.HAIR_NAMES.get(String(_look["sex"]), {}) as Dictionary).get(int(_look["hair"]), "Peinado %d" % int(_look["hair"])))


## «Empezar»: emits look_confirmed with the chosen look.
func confirm() -> void:
	look_confirmed.emit(get_look())


func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	for motion: Node in _motions:
		motion.reduce_motion = enabled


## Focus on the selected sex (the first control).
func focus_default() -> void:
	if not is_inside_tree():
		return
	(_female_button if String(_look["sex"]) == "female" else _male_button).grab_focus()


## The focusable controls in focus order (for tests).
func get_focus_chain() -> Array[Control]:
	return [_male_button, _female_button, _hair_prev, _hair_next, _back_button, _start_button]


## The 3D preview instance (for tests): the dressed rig or the block figure.
func get_preview() -> Node3D:
	return _preview


# --- Internals ---------------------------------------------------------------------

## Panel and buttons from the design tokens. Buttons are glass (UiTokens.glass_button):
## the sex toggles are purple octagons that turn green when chosen; the arrows and
## «Atrás» are purple chevrons; «Empezar» keeps the theme's green octagon. Each focus
## ring follows its button's cut corners.
func _style() -> void:
	(%Panel as PanelContainer).add_theme_stylebox_override(&"panel", UiTokens.panel_style(UiTokens.SPACE_6, true))
	for b: Button in [_male_button, _female_button, _hair_prev, _hair_next, _back_button]:
		var toggle := b.toggle_mode
		var cut: int = UiTokens.BUTTON_RADIUS if toggle else UiTokens.CHEVRON_RADIUS
		b.add_theme_stylebox_override(&"normal", _button_box(SECONDARY_TINT, &"normal", cut))
		b.add_theme_stylebox_override(&"hover", _button_box(SECONDARY_TINT, &"hover", cut))
		b.add_theme_stylebox_override(&"pressed", _button_box(Palette.BUTTON if toggle else SECONDARY_TINT, &"pressed" if not toggle else &"normal", cut))
		b.add_theme_stylebox_override(&"hover_pressed", _button_box(Palette.BUTTON if toggle else SECONDARY_TINT, &"hover", cut))
		b.add_theme_stylebox_override(&"disabled", _button_box(SECONDARY_TINT, &"disabled", cut))
		b.add_theme_stylebox_override(&"focus", FocusRing.ring(cut, false, true))
		b.add_theme_color_override(&"font_pressed_color", Palette.TEXT)
		b.add_theme_color_override(&"font_hover_pressed_color", Palette.TEXT)
	for b: Button in [_male_button, _female_button, _hair_prev, _hair_next, _back_button, _start_button]:
		_motions.append(ButtonMotion.attach(b, reduce_motion))


func _button_box(tint: Color, state: StringName, cut: int) -> StyleBoxFlat:
	return UiTokens.glass_button(tint, state, cut)


func _chain_focus() -> void:
	var chain := get_focus_chain()
	for i in chain.size():
		var c := chain[i]
		c.focus_mode = Control.FOCUS_ALL
		c.focus_next = c.get_path_to(chain[(i + 1) % chain.size()])
		c.focus_previous = c.get_path_to(chain[(i - 1 + chain.size()) % chain.size()])
	# Rows: Sexo (Hombre, Mujer), Peinado (<, >), buttons (Atrás, Empezar).
	_male_button.focus_neighbor_right = _male_button.get_path_to(_female_button)
	_female_button.focus_neighbor_left = _female_button.get_path_to(_male_button)
	_hair_prev.focus_neighbor_right = _hair_prev.get_path_to(_hair_next)
	_hair_next.focus_neighbor_left = _hair_next.get_path_to(_hair_prev)
	_back_button.focus_neighbor_right = _back_button.get_path_to(_start_button)
	_start_button.focus_neighbor_left = _start_button.get_path_to(_back_button)
	for c: Control in [_male_button, _female_button]:
		c.focus_neighbor_bottom = c.get_path_to(_hair_prev if c == _male_button else _hair_next)
		c.focus_neighbor_top = c.get_path_to(_start_button)
	for c: Control in [_hair_prev, _hair_next]:
		c.focus_neighbor_top = c.get_path_to(_male_button if c == _hair_prev else _female_button)
		c.focus_neighbor_bottom = c.get_path_to(_back_button if c == _hair_prev else _start_button)
	for c: Control in [_back_button, _start_button]:
		c.focus_neighbor_top = c.get_path_to(_hair_prev if c == _back_button else _hair_next)
		c.focus_neighbor_bottom = c.get_path_to(_male_button)


func _refresh() -> void:
	var sex := String(_look["sex"])
	_male_button.set_pressed_no_signal(sex == "male")
	_female_button.set_pressed_no_signal(sex == "female")
	_hint.text = HINTS.get(sex, HINTS["male"])
	_build_preview()
	if not get_hair_options().has(int(_look["hair"])):
		_look["hair"] = get_hair_options()[0]
		_build_preview()
	_hair_label.text = get_hair_name()


func _build_preview() -> void:
	var sex := String(_look["sex"])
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
		"Head": RigOutfit.skin_color(int(_look.get("skin", RigOutfit.DEFAULT_SKIN))), "Hair": Color(0.15, 0.1, 0.07)}
	for name: String in colors:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[name]
		(root.get_node(name) as MeshInstance3D).material_override = mat
	var hair := root.get_node("Hair") as MeshInstance3D
	var long := String(_look["sex"]) == "female" and int(_look["hair"]) == 2
	hair.scale = Vector3(1, 3.2 if long else 1.0, 1)
	hair.position.y = 1.7 if long else 1.79
