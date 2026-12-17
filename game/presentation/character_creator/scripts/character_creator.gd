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
## The volume pill moved the master volume (same contract as the options menu).
signal volume_change_requested(channel: StringName, value: float)
## The volume pill let go of its slider: time to store the preferences.
signal preferences_commit_requested()
## The controls panel asks to bind [param event] to [param action] (same contract
## as the options menu); the bindings come back through set_input_bindings().
signal input_binding_change_requested(action: StringName, event: InputEvent)
## The controls panel asks for the default controls back.
signal input_bindings_reset_requested()

enum Step { IDENTITY = 0, HAIR = 1 }

const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const RenderLayers := preload("res://game/core/rendering/render_layers.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const FocusRing := preload("res://game/presentation/theme/scripts/focus_ring.gd")
const GlassButton := preload("res://game/presentation/character_creator/scripts/creator_glass_button.gd")
const ShapedSlider := preload("res://game/presentation/menus/scripts/shaped_slider.gd")
const ControlsPanel := preload("res://game/presentation/character_creator/scripts/creator_controls_panel.gd")
const PadIcon := preload("res://game/presentation/character_creator/scripts/creator_pad_icon.gd")
const SpeakerIcon := preload("res://game/presentation/character_creator/scripts/creator_speaker_icon.gd")
const ColorRing := preload("res://game/presentation/character_creator/scripts/creator_color_ring.gd")
const JuicyButton := preload("res://game/presentation/menus/scripts/juicy_button.gd")
## Middle radius and band of the hair color ring, and its distance to the screen edge.
const COLOR_RING_RADIUS := 128.0
const COLOR_RING_BAND := 64.0
const COLOR_RING_MARGIN := 24.0
## The current color's ball flying to the ring's middle and back.
const COLOR_BALL_SIDE := 40.0
const COLOR_BALL_SECONDS := 0.24
## Caption beside the hair color button, which opens the ring of colors.
const COLOR_HINT_TITLE := "Color de pelo"
const COLOR_HINT_ACTION := "Toca para ver los colores"
const CONFIRM_PANEL := preload("res://game/presentation/menus/confirm_panel.tscn")
## The question home asks in the new-game creator (the run has not started yet, so
## leaving drops the character being made).
const EXIT_QUESTION := "Si vuelves al inicio, pierdes el personaje que estás creando. Tendrás que crearlo de nuevo al empezar otra partida."
const EXIT_ACCEPT := "Volver al inicio"
## Asked before the story starts, as a friendly question (its title replaces the
## ¿Seguro? header): name, sex, face and skin stay for the whole run; the in-game
## wardrobe changes hair, clothes and glasses.
const START_TITLE := "¿Empezamos con este personaje?"
const START_QUESTION := "Tu nombre, tu género y tu tono de piel se quedan así toda la partida. El peinado, el color de pelo, la ropa y las gafas los puedes cambiar luego en el armario, que se compra en Ntronix."
const START_ACCEPT := "Empezar"
const START_CANCEL := "Seguir editando"
const TITLE_CARD := preload("res://game/presentation/cinematics/scripts/story_title_card.gd")
## The start of the story: the camera glides to the laptop on the desk until its
## screen fills the view, the screen fades to black and the title card shows.
const EXIT_FLY_SECONDS := 1.9
const EXIT_FADE_SECONDS := 0.45
const EXIT_UI_FADE := 0.2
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
const OUTFIT_FIELDS := {"top": "Superior", "bottom": "Pantalón", "shoes": "Zapatos", "glasses": "Gafas", "skin": "Piel"}
## Rows of the in-world wardrobe (open_wardrobe), top to bottom.
const WARDROBE_ROWS := {"hair": "Peinado", "hair_color": "Color de pelo", "top": "Superior", "bottom": "Pantalón", "shoes": "Zapatos", "glasses": "Gafas"}
## Skin tones offered in place of the sex buttons, the size of every button of that
## row, and the swap between them: out, in, and the delay from one to the next.
const SKIN_TONES := 5
const SKIN_OPTION_SIZE := Vector2(72, 72)
const SKIN_SWAP_OUT := 0.14
const SKIN_SWAP_IN := 0.24
const SKIN_SWAP_STEP := 0.035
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
var _wardrobe_only := false
var _wardrobe_box: VBoxContainer
var _wardrobe_values: Dictionary = {}  # slot -> Label
var _wardrobe_arrows: Array[Button] = []  # prev, next per row, in row order
var _locked_outfits: Dictionary = {}  # slot -> PackedInt32Array of option ids not offered
var _dragging := false
## Process frame of the last confirmation: Enter and a click on the start button
## can land in the same frame and must start the game once.
var _confirmed_frame := -1
## Asks before home leaves Phase 1 (new game only; see set_confirm_exit).
var _exit_confirm: Control
## The question before the story starts (new game only).
var _start_confirm: Control
## [camera position, point it looks at] in the preview world for the way out, or
## empty: the camera then stays and the view just fades to black.
var _exit_view: Array[Vector3] = []
## The creator is playing its way out: input is ignored until it confirms.
var _leaving := false
var _exit_tween: Tween
var _exit_black: ColorRect
var _title_card: Control
## Top-right speaker and the master volume pill it opens.
var _volume_button: Button
## The speaker drawn on the volume button: its waves and cross animate.
var _speaker: Control
## Top-right gamepad button and the controls panel it opens.
var _controls_button: Button
var _controls_panel: Control
## Full-screen layer holding the hair color ring (a click outside the ring closes it).
var _color_layer: Control
var _color_ring: Container
var _color_ring_tween: Tween
## The current color's ball that flies to the ring's middle, and that middle.
var _color_ball: Panel
var _color_ring_center := Vector2.ZERO
var _volume_pill: PanelContainer
var _volume_slider: HSlider
var _volume_label: Label
## Global pose of the character's spot: identity in the creator's own studio,
## the live room's stand after use_live_room(). Camera framing is relative to it.
var _stage := Transform3D.IDENTITY
var _hidden_props: Array[Node3D] = []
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
@onready var _color_current: Button = %ColorCurrent
## Skin tone (1-5) on the first step, beside the sex buttons: each press shows the next.
var _skin_button: Button
## The tones take the place of the sex buttons in their row while one is chosen.
var _skin_open := false
var _skin_options: Array[Button] = []
var _skin_tween: Tween
var _color_hint: Control
@onready var _back_button: Button = %BackButton
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_build_volume()
	_build_color_ring()
	_build_skin_button()
	_build_color_hint()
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
	_color_current.pressed.connect(open_color_ring)
	_hair_color_row.gui_input.connect(_on_color_row_gui_input)
	_back_button.pressed.connect(_on_back_pressed)
	_start_button.pressed.connect(_on_primary_pressed)
	_camera.fov = 34.0
	_apply_camera(0.0)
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
	if not is_visible_in_tree() or _input_held():
		return
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		if is_controls_open():
			_controls_panel.close()
		elif is_color_ring_open():
			close_color_ring()
		elif is_skin_list_open():
			close_skin_list()
		elif is_volume_open():
			close_volume()
		elif _name_input.has_focus():
			focus_default()
		else:
			_on_back_pressed()
		get_viewport().set_input_as_handled()


## Click-and-drag on the empty preview turns the character. The creator is a
## full-screen STOP control, so a press reaches it only where no button is, and
## Godot keeps routing motion and the release here until the button goes up.
func _gui_input(event: InputEvent) -> void:
	if _input_held():
		_dragging = false
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			close_volume(false)
			close_skin_list()
		if event.pressed and _name_input.has_focus():
			_name_input.release_focus()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			_dragging = false  # the release happened outside the window
			return
		_pivot.rotate_y(deg_to_rad((event as InputEventMouseMotion).relative.x * DRAG_TURN))
		accept_event()


# --- Public API --------------------------------------------------------------------

## R3's rigged characters by id ("rig_male", "rig_female"); other ids are ignored.
func set_model_library(models: Dictionary) -> void:
	_models.clear()
	for key: Variant in models:
		if not models[key] is PackedScene:
			continue
		if MODEL_IDS.has(String(key)):
			_models[String(key)] = models[key]
	if is_node_ready():
		_refresh()


## Same as set_model_library with the two rigs.
func set_character_models(male: PackedScene, female: PackedScene) -> void:
	set_model_library({"rig_male": male, "rig_female": female})


## Model ids the creator uses: the two rigs (none with an avatar factory).
func get_model_ids() -> PackedStringArray:
	return MODEL_IDS.duplicate() if _avatar_factory == null else PackedStringArray()


## Renders the preview inside a live 3D world (the player's real home, as it is
## right now) instead of the creator's own studio: the preview viewport shares
## [param world], the studio lights and environment switch off, and the character
## and camera move to [param stand] (a global pose; the camera keeps the same
## framing relative to it). Pieces of [param props] that overlap the character or
## block the camera's line to it are hidden until the creator leaves the tree,
## when they get their visibility back. [param cull_mask] limits the render layers
## the preview camera draws (pass the world camera's mask, so first-person-only
## layers stay out); the city layer is always dropped, so the preview renders the
## avatar and the house without the street, the neighbours or the terrain (T-214).
## Call once, after the creator is in the tree.
func use_live_room(world: World3D, stand: Transform3D, props: Array[Node3D] = [],
		cull_mask: int = 0xFFFFF) -> void:
	_restore_hidden_props()
	var viewport := %PreviewViewport as SubViewport
	# set_use_own_world_3d frees the studio World3D before it detaches the
	# viewport from that world's scenario, so the detach runs on a null
	# scenario. Point the viewport at the live scenario first, while the
	# studio world still owns the old one, and keep that world alive across
	# the property change.
	var studio_world := viewport.find_world_3d()
	if studio_world != world and world != null:
		RenderingServer.viewport_set_scenario(viewport.get_viewport_rid(), world.get_scenario())
	viewport.own_world_3d = false
	viewport.world_3d = world
	studio_world = null
	for studio: String in ["WorldEnvironment", "Sun", "Rim"]:
		var node := viewport.get_node_or_null(studio)
		if node != null:
			# A second WorldEnvironment or sun would relight the shared world.
			viewport.remove_child(node)
			node.queue_free()
	_camera.cull_mask = cull_mask & ~RenderLayers.CITY
	_stage = Transform3D(stand.basis.orthonormalized(), stand.origin)
	_pivot.transform = _stage * Transform3D(Basis(Vector3.UP, _pivot.rotation.y), Vector3.ZERO)
	_apply_camera(_camera_t)
	for prop in props:
		if is_instance_valid(prop) and prop.visible and _blocks_preview(prop):
			prop.visible = false
			_hidden_props.append(prop)


## The world the preview renders (the live world after use_live_room()).
func get_preview_world() -> World3D:
	return (%PreviewViewport as SubViewport).find_world_3d()


## Pieces use_live_room() hid; they are shown again when the creator exits.
func get_hidden_props() -> Array[Node3D]:
	return _hidden_props.duplicate()


func _exit_tree() -> void:
	_restore_hidden_props()


func _restore_hidden_props() -> void:
	for prop in _hidden_props:
		if is_instance_valid(prop):
			prop.visible = true
	_hidden_props.clear()


## Whether [param prop] stands where the character is or between the body shot's
## camera and the character's feet, waist or head. The test shapes are built in
## stage space and moved to each mesh's own space: a rotated piece's world box
## would be far larger than the piece.
func _blocks_preview(prop: Node3D) -> bool:
	var segments: Array[PackedVector3Array] = []
	for y: float in [0.15, 0.9, 1.7]:
		segments.append(PackedVector3Array([CAMERA_BODY_FROM, Vector3(0.0, y, 0.0)]))
	for foot: Vector2 in [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
		segments.append(PackedVector3Array([Vector3(foot.x, 0.05, foot.y), Vector3(foot.x, 1.9, foot.y)]))
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var to_mesh := mesh.global_transform.affine_inverse() * _stage
		var box := mesh.get_aabb()
		for segment in segments:
			if box.intersects_segment(to_mesh * segment[0], to_mesh * segment[1]):
				return true
	return false


## Wardrobe mode for the in-world wardrobe: one pill row per WARDROBE_ROWS slot
## (the hair pill style) over the full-body shot: hair, hair color and clothes. Name,
## sex, skin and face are never touched; the primary button confirms and back emits back_requested.
## Call after set_avatar_factory() and set_look().
func open_wardrobe() -> void:
	if _wardrobe_only or _avatar_factory == null:
		return
	_wardrobe_only = true
	_step = Step.IDENTITY
	# The editor's option grid also lists skin; the wardrobe replaces it.
	if is_instance_valid(_outfit_grid):
		_outfit_grid.free()
		_outfit_fields.clear()
		_walk_button = null
	_wardrobe_box = VBoxContainer.new()
	_wardrobe_box.name = "WardrobeRows"
	_wardrobe_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wardrobe_box.add_theme_constant_override(&"separation", 10)
	var stack := _name_wrap.get_parent()
	stack.add_child(_wardrobe_box)
	stack.move_child(_wardrobe_box, _hair_style_wrap.get_index())
	for slot: String in WARDROBE_ROWS:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 14)
		_wardrobe_box.add_child(row)
		var caption := Label.new()
		caption.text = WARDROBE_ROWS[slot]
		caption.custom_minimum_size.x = 120
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		caption.add_theme_font_size_override(&"font_size", 18)
		caption.add_theme_color_override(&"font_color", Color(Palette.TEXT_MUTED, 0.9))
		row.add_child(caption)
		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(300, 48)
		pill.add_theme_stylebox_override(&"panel", _glass_pill_style(4, 2))
		row.add_child(pill)
		var inner := HBoxContainer.new()
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override(&"separation", 4)
		pill.add_child(inner)
		var value := Label.new()
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_font_size_override(&"font_size", 22)
		value.add_theme_color_override(&"font_color", Palette.TEXT)
		_wardrobe_values[slot] = value
		for step in [-1, 1]:
			var arrow := Button.new()
			arrow.custom_minimum_size = Vector2(44, 40)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			arrow.icon = _chevron_icon(step > 0)
			arrow.tooltip_text = "%s %s" % [WARDROBE_ROWS[slot], "siguiente" if step > 0 else "anterior"]
			_share_selection(arrow)
			arrow.add_theme_stylebox_override(&"pressed", _pill_arrow_box(0.32))
			match slot:
				"hair":
					arrow.pressed.connect(step_hair.bind(step))
				"hair_color":
					arrow.pressed.connect(step_hair_color.bind(step))
				_:
					arrow.pressed.connect(step_outfit.bind(slot, step))
			inner.add_child(arrow)
			if step < 0:
				inner.add_child(value)
			_wardrobe_arrows.append(arrow)
		# Keeps the pill centred: a spacer as wide as the caption on the right.
		var spacer := Control.new()
		spacer.custom_minimum_size.x = caption.custom_minimum_size.x
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)
	if is_node_ready():
		_apply_step(false)
		_refresh()
		focus_default()


# _ready already pointed back/start at the name and sex controls, which the
# wardrobe hides: every neighbour is reassigned to the visible grid of arrows.
func _chain_wardrobe_focus() -> void:
	var rows := _wardrobe_arrows.size() / 2
	for index in _wardrobe_arrows.size():
		var arrow := _wardrobe_arrows[index]
		var row := index / 2
		var column := index % 2
		var above: Control = _wardrobe_arrows[index - 2] if row > 0 else (_back_button if column == 0 else _start_button)
		var below: Control = _wardrobe_arrows[index + 2] if row < rows - 1 else (_back_button if column == 0 else _start_button)
		arrow.focus_neighbor_top = arrow.get_path_to(above)
		arrow.focus_neighbor_bottom = arrow.get_path_to(below)
		arrow.focus_neighbor_left = arrow.get_path_to(_wardrobe_arrows[index - column + (1 - column)])
		arrow.focus_neighbor_right = arrow.get_path_to(_wardrobe_arrows[index - column + (1 - column)])
	for pair: Array in [[_back_button, _start_button, 0], [_start_button, _back_button, 1]]:
		var button: Control = pair[0]
		var other: Control = pair[1]
		button.focus_neighbor_left = button.get_path_to(other)
		button.focus_neighbor_right = button.get_path_to(other)
		button.focus_neighbor_top = button.get_path_to(_wardrobe_arrows[(rows - 1) * 2 + int(pair[2])])
		button.focus_neighbor_bottom = button.get_path_to(_wardrobe_arrows[int(pair[2])])


## True while the creator runs as the clothes-only wardrobe.
func is_wardrobe() -> bool:
	return _wardrobe_only


## Clothing options the run has not unlocked yet, as slot -> option ids (for
## example {"top": [7], "bottom": [7]}). They are skipped by the arrows and left
## out of the editor lists; a locked piece already worn stays on until changed.
func set_locked_outfits(locked: Dictionary) -> void:
	_locked_outfits.clear()
	for slot: Variant in locked:
		_locked_outfits[String(slot)] = PackedInt32Array(locked[slot])
	if is_node_ready():
		_refresh()


## Option ids of a clothing `slot` offered to the player: the current sex's
## options minus the locked ones (the piece being worn is always kept).
func get_outfit_options(slot: String) -> PackedInt32Array:
	var offered := PackedInt32Array()
	if _avatar_factory == null:
		return offered
	var locked: PackedInt32Array = _locked_outfits.get(slot, PackedInt32Array())
	for id: int in _avatar_factory.options(String(_look["sex"]), slot):
		if not locked.has(id) or id == int(_look.get(slot, -1)):
			offered.append(id)
	return offered


## Next (+1) or previous (-1) option of a clothing `slot` ("top", "bottom",
## "shoes", "glasses"), wrapping around the current sex's options.
func step_outfit(slot: String, step: int) -> void:
	var options := get_outfit_options(slot)
	if options.is_empty():
		return
	var current := options.find(int(_look[slot]))
	var next := options[posmod(maxi(current, 0) + step, options.size())]
	# Leaving a locked piece removes it from the list, so it cannot come back.
	_look[slot] = next
	if is_node_ready():
		_refresh()


## Display name of the current option of a clothing `slot`.
func get_outfit_name(slot: String) -> String:
	if _avatar_factory == null:
		return ""
	return String(_avatar_factory.options(String(_look["sex"]), slot).get(int(_look[slot]), ""))


## Switches between Phase 1 (Step.IDENTITY: name & sex) and Phase 2 (Step.HAIR: hair & color).
func set_step(step: int, animate: bool = true) -> void:
	if _wardrobe_only:
		return
	var clamped := clampi(step, Step.IDENTITY, Step.HAIR)
	if clamped == _step and is_node_ready():
		return
	_step = clamped
	if is_node_ready():
		close_skin_list(false)
		_apply_step(animate)
		focus_default()


## Active phase: Step.IDENTITY (0) or Step.HAIR (1).
func get_step() -> int:
	return _step


## Advances from Phase 1 to Phase 2 (or confirms if already on Phase 2).
func next_step() -> void:
	if _wardrobe_only:
		confirm()
	elif _step == Step.IDENTITY:
		set_step(Step.HAIR, true)
	elif _start_confirm != null:
		if not _input_held():
			_dragging = false
			_start_confirm.open(START_QUESTION, START_ACCEPT, START_CANCEL, START_TITLE)
	else:
		confirm()


## Returns from Phase 2 to Phase 1 (or emits back_requested if already on Phase 1).
func previous_step() -> void:
	if _step == Step.HAIR and not _wardrobe_only:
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


## Emits look_confirmed with the chosen look (works from any phase). A second call
## in the same frame is ignored; a later frame confirms again, so a re-opened
## creator needs no reset.
func confirm() -> void:
	var frame := Engine.get_process_frames()
	if frame == _confirmed_frame:
		return
	_confirmed_frame = frame
	look_confirmed.emit(get_look())


func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	for btn: Button in _glass_buttons:
		btn.reduce_motion = enabled
	_volume_slider.reduce_motion = enabled
	_speaker.reduce_motion = enabled
	_controls_panel.reduce_motion = enabled
	_color_ring.reduce_motion = enabled
	for button: Button in [_skin_button] + _skin_options:
		button.reduce_motion = enabled
	if _exit_confirm != null:
		_exit_confirm.reduce_motion = enabled
	if _start_confirm != null:
		_start_confirm.reduce_motion = enabled


## Shows the stored master volume (0..1) without emitting a change.
func set_volume(value: float) -> void:
	if is_nan(value):
		return
	_volume_slider.set_value_no_signal(clampf(value, 0.0, 1.0))
	_refresh_volume_label(false)


func get_volume() -> float:
	return _volume_slider.value


## Opens the master volume pill next to the speaker and selects its slider.
func open_volume() -> void:
	_volume_pill.visible = true
	_volume_button.set_pressed_no_signal(true)
	_volume_button.refresh_visual(not reduce_motion)
	_volume_slider.grab_focus.call_deferred()


## Closes the pill; [param refocus] gives the focus back to the speaker.
func close_volume(refocus: bool = true) -> void:
	if not is_volume_open():
		return
	_volume_pill.visible = false
	_volume_button.set_pressed_no_signal(false)
	_volume_button.refresh_visual(not reduce_motion)
	preferences_commit_requested.emit()
	if refocus:
		_volume_button.grab_focus.call_deferred()


func is_volume_open() -> bool:
	return _volume_pill != null and _volume_pill.visible


## Opens the controls panel (keyboard and gamepad remapping) over the creator.
func open_controls() -> void:
	close_volume(false)
	close_color_ring()
	close_skin_list()
	_controls_panel.open()


func close_controls() -> void:
	_controls_panel.close()


func is_controls_open() -> bool:
	return _controls_panel != null and _controls_panel.is_open()


func get_controls_panel() -> Control:
	return _controls_panel


## Remappable actions ([action id, label] pairs) and their bindings, as the options
## menu receives them.
func set_input_bindings(labels: Array, bindings: Dictionary) -> void:
	_controls_panel.set_input_bindings(labels, bindings)


## Opens the glass ring of hair colors with the chosen one selected. The current
## color flies to the middle of the screen and the ring opens around it, clear of
## the bottom row; the hair pill hides under it. Closed, the row looks as before.
func open_color_ring() -> void:
	if is_color_ring_open():
		return
	var from := _color_current.get_global_rect().get_center() - get_global_rect().position
	var side: Vector2 = _color_ring.get_combined_minimum_size()
	var reach: float = _color_ring.get_pop_reach()
	var half: Vector2 = side * 0.5 + Vector2.ONE * (reach + COLOR_RING_MARGIN)
	var row_top := minf(_back_button.get_global_rect().position.y, _color_current.get_global_rect().position.y) - get_global_rect().position.y
	var at := Vector2(size.x * 0.5, row_top - side.y * 0.5 - reach - COLOR_RING_MARGIN)
	at.x = clampf(at.x, half.x, maxf(size.x - half.x, half.x))
	at.y = clampf(at.y, half.y, maxf(size.y - half.y, half.y))
	_color_ring_center = at
	_color_ring.size = side
	_color_ring.position = at - side * 0.5
	_color_ring.pivot_offset = side * 0.5
	_color_layer.visible = true
	_hair_color_row.modulate.a = 0.0
	_hair_style_wrap.modulate.a = 0.0
	_color_ring.get_buttons()[maxi(_hair_color_index, 0)].grab_focus.call_deferred()
	if _color_ring_tween != null:
		_color_ring_tween.kill()
	_color_ring.scale = Vector2.ONE
	_color_ring.modulate.a = 1.0
	if reduce_motion:
		return
	_color_ring.scale = Vector2(0.3, 0.3)
	_color_ring.modulate.a = 0.0
	_refresh_color_ball()
	_color_current.modulate.a = 0.0
	_color_ball.visible = true
	_color_ball.modulate.a = 1.0
	_color_ball.scale = Vector2.ONE
	_color_ball.position = from - _color_ball.size * 0.5
	_color_ring_tween = create_tween()
	_color_ring_tween.tween_property(_color_ball, ^"position", at - _color_ball.size * 0.5, COLOR_BALL_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_color_ring_tween.tween_property(_color_ring, ^"scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_color_ring_tween.parallel().tween_property(_color_ring, ^"modulate:a", 1.0, 0.16)
	_color_ring_tween.parallel().tween_property(_color_ball, ^"modulate:a", 0.0, 0.16)


## Closes the ring without choosing; the focus goes back to the current color.
func close_color_ring() -> void:
	if not is_color_ring_open():
		return
	if _color_ring_tween != null:
		_color_ring_tween.kill()
	_color_layer.visible = false
	_hair_color_row.modulate.a = 1.0
	_hair_style_wrap.modulate.a = 1.0
	_color_current.grab_focus.call_deferred()
	_color_ball.visible = false
	_color_current.modulate.a = 1.0
	if reduce_motion or not is_inside_tree():
		return
	# The color goes back home from the middle of the ring.
	var home := _color_current.get_global_rect().get_center() - get_global_rect().position
	_refresh_color_ball()
	_color_ball.visible = true
	_color_ball.modulate.a = 1.0
	_color_ball.position = _color_ring_center - _color_ball.size * 0.5
	_color_current.modulate.a = 0.0
	_color_ring_tween = create_tween()
	_color_ring_tween.tween_property(_color_ball, ^"position", home - _color_ball.size * 0.5, COLOR_BALL_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_color_ring_tween.tween_callback(func() -> void:
		_color_ball.visible = false
		_color_current.modulate.a = 1.0)


func is_color_ring_open() -> bool:
	return _color_layer != null and _color_layer.visible


## The ring's container (tests).
func get_color_ring() -> Container:
	return _color_ring


## The new-game creator asks before home leaves it and before the story starts,
## and then plays its way out (see set_exit_view); the wardrobe never asks.
func set_confirm_exit(enabled: bool) -> void:
	if not enabled:
		if _exit_confirm != null:
			_exit_confirm.queue_free()
			_exit_confirm = null
		if _start_confirm != null:
			_start_confirm.queue_free()
			_start_confirm = null
		return
	if _exit_confirm != null:
		return
	_exit_confirm = CONFIRM_PANEL.instantiate()
	_exit_confirm.name = "Confirm"
	_exit_confirm.visible = false
	_exit_confirm.reduce_motion = reduce_motion
	add_child(_exit_confirm)
	_exit_confirm.accepted.connect(func() -> void: back_requested.emit())
	_exit_confirm.cancelled.connect(func() -> void: focus_default.call_deferred())
	_start_confirm = CONFIRM_PANEL.instantiate()
	_start_confirm.name = "StartConfirm"
	_start_confirm.visible = false
	_start_confirm.reduce_motion = reduce_motion
	_start_confirm.make_gentle()
	add_child(_start_confirm)
	_start_confirm.accepted.connect(_leave)
	_start_confirm.cancelled.connect(func() -> void: focus_default.call_deferred())


## The start question, or null when Empezar confirms at once (for tests).
func get_start_confirm() -> Control:
	return _start_confirm


## Where the camera goes on the way into the story: [param from] looking at
## [param at], in the preview world (the laptop's screen in the live room).
func set_exit_view(from: Vector3, at: Vector3) -> void:
	_exit_view = [from, at]


## The creator is playing its way out into the story.
func is_leaving() -> bool:
	return _leaving


## The title card shown on the way out, or null (for tests).
func get_title_card() -> Control:
	return _title_card


## The exit question, or null when home leaves without asking (for tests).
func get_exit_confirm() -> Control:
	return _exit_confirm


## Focuses the primary control of the active phase.
func focus_default() -> void:
	if not is_inside_tree():
		return
	if _wardrobe_only:
		_wardrobe_arrows[1].grab_focus()
	elif _step == Step.IDENTITY:
		(_female_button if String(_look["sex"]) == "female" else _male_button).grab_focus()
	else:
		_color_current.grab_focus()


## A pill arrow: hovering takes the focus, so the mouse and the keys share one
## selection (the hovered arrow lit up beside the one the keys had chosen). The
## selected arrow shows the soft fill and the focus ring; hover alone adds nothing.
func _share_selection(arrow: Button) -> void:
	var fill := _pill_arrow_box(0.20)
	var plain := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover"]:
		arrow.add_theme_stylebox_override(state, plain)
	arrow.add_theme_stylebox_override(&"focus", FocusRing.ring(20, false))
	arrow.focus_entered.connect(func() -> void:
		for state: StringName in [&"normal", &"hover"]:
			arrow.add_theme_stylebox_override(state, fill))
	arrow.focus_exited.connect(func() -> void:
		for state: StringName in [&"normal", &"hover"]:
			arrow.add_theme_stylebox_override(state, plain))
	arrow.mouse_entered.connect(func() -> void:
		if arrow.focus_mode != Control.FOCUS_NONE and not arrow.disabled and arrow.is_visible_in_tree():
			arrow.grab_focus())


## Focusable controls of the active phase in order (for tests).
func get_focus_chain() -> Array[Control]:
	if _wardrobe_only:
		var rows: Array[Control] = []
		for arrow: Button in _wardrobe_arrows:
			rows.append(arrow)
		rows.append_array([_back_button, _start_button])
		return rows
	if _step == Step.IDENTITY:
		var chain: Array[Control] = [_name_input, _male_button, _female_button, _skin_button]
		for field: Control in _outfit_fields.values():
			chain.append(field)
		if _walk_button != null:
			chain.append(_walk_button)
		chain.append_array([_back_button, _start_button])
		return chain
	return [_hair_prev, _hair_next, _color_current, _back_button, _start_button]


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
	if _input_held():
		return
	if is_skin_list_open():
		close_skin_list()
		return
	if _exit_confirm != null and not _wardrobe_only and _step == Step.IDENTITY:
		_dragging = false
		_exit_confirm.open(EXIT_QUESTION, EXIT_ACCEPT)
		return
	previous_step()


## A question is open or the creator is on its way out: the creator ignores input.
func _input_held() -> bool:
	return _leaving or (_exit_confirm != null and _exit_confirm.is_open()) \
		or (_start_confirm != null and _start_confirm.is_open())


## Into the story: the controls fade, the camera glides to the exit view (the
## laptop's screen), the view fades to black, the title card plays, and then the
## look is confirmed. With reduce motion the camera does not move.
func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_dragging = false
	close_color_ring()
	close_skin_list(false)
	close_volume(false)
	if is_controls_open():
		_controls_panel.close()
	if get_viewport() != null:
		get_viewport().gui_release_focus()
	if _camera_tween != null:
		_camera_tween.kill()
		_camera_tween = null
	_exit_black = ColorRect.new()
	_exit_black.name = "ExitBlack"
	_exit_black.color = Color(0, 0, 0, 0)
	_exit_black.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_exit_black)
	_exit_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_exit_tween = create_tween()
	if reduce_motion:
		_exit_black.color.a = 1.0
		_exit_tween.tween_interval(0.0)
	else:
		for child in get_children():
			if child is CanvasItem and child not in [get_node(^"PreviewBox"), get_node(^"Background"), _exit_black]:
				_exit_tween.parallel().tween_property(child, "modulate:a", 0.0, EXIT_UI_FADE)
		if _exit_view.size() == 2:
			var from := _camera.global_position
			var at := _stage * CAMERA_BODY_AT.lerp(CAMERA_HAIR_AT, _camera_t)
			_exit_tween.parallel().tween_method(_fly.bind(from, at), 0.0, 1.0, EXIT_FLY_SECONDS)
			_exit_tween.parallel().tween_property(_exit_black, "color:a", 1.0, EXIT_FADE_SECONDS) \
				.set_delay(EXIT_FLY_SECONDS - EXIT_FADE_SECONDS)
		else:
			_exit_tween.parallel().tween_property(_exit_black, "color:a", 1.0, EXIT_FADE_SECONDS)
	_exit_tween.tween_callback(_show_title_card)


## The camera on its way to the exit view at [param t] (0..1). It curves through
## a point out in front of the screen and a little above it, so it arrives head-on
## and passes over the furniture; its gaze settles on the screen early.
const EXIT_APPROACH := 0.7
const EXIT_RISE := 0.2
func _fly(t: float, from: Vector3, at: Vector3) -> void:
	var k := t * t * (3.0 - 2.0 * t)
	var end := _exit_view[0]
	var bend := end + (end - _exit_view[1]).normalized() * EXIT_APPROACH + Vector3.UP * EXIT_RISE
	var position := from.lerp(bend, k).lerp(bend.lerp(end, k), k)
	var gaze := 1.0 - pow(1.0 - t, 3.0)
	_camera.look_at_from_position(position, at.lerp(_exit_view[1], gaze))


func _show_title_card() -> void:
	_title_card = TITLE_CARD.new()
	_title_card.name = "TitleCard"
	_title_card.reduce_motion = reduce_motion
	add_child(_title_card)
	_title_card.finished.connect(confirm, CONNECT_ONE_SHOT)
	_title_card.play()


func _on_primary_pressed() -> void:
	next_step()


func _on_name_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		focus_default()
		_name_input.accept_event()


func _on_color_row_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quick_wheel_up"):
		step_hair_color(-1)
		_hair_color_row.accept_event()
	elif event.is_action_pressed(&"quick_wheel_down"):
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


## Top-right corner: a glass speaker (the same polygon language as the bottom row)
## that opens a glass pill with the options' master slider, so the volume can be set
## without leaving the creator.
func _build_volume() -> void:
	var corner := HBoxContainer.new()
	corner.name = "VolumeCorner"
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override(&"separation", 12)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -36.0
	corner.offset_top = 36.0
	add_child(corner)

	_volume_pill = PanelContainer.new()
	_volume_pill.name = "VolumePill"
	_volume_pill.visible = false
	_volume_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_pill.add_theme_stylebox_override(&"panel", _glass_pill_style(18, 4))
	corner.add_child(_volume_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_volume_pill.add_child(row)
	_volume_slider = ShapedSlider.new()
	_volume_slider.name = "VolumeSlider"
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.value = 0.8
	_volume_slider.custom_minimum_size = Vector2(200, 40)
	_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_volume_slider.tooltip_text = "Volumen general"
	row.add_child(_volume_slider)
	_volume_label = Label.new()
	_volume_label.name = "VolumeValue"
	_volume_label.custom_minimum_size = Vector2(64, 0)
	_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_volume_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_volume_label.theme_type_variation = &"BoldLabel"
	_volume_label.add_theme_font_size_override(&"font_size", 22)
	_volume_label.add_theme_color_override(&"font_color", Palette.TEXT)
	_volume_label.add_theme_constant_override(&"outline_size", 0)
	row.add_child(_volume_label)
	_volume_slider.value_changed.connect(func(v: float) -> void:
		_refresh_volume_label()
		volume_change_requested.emit(&"master", v))
	_volume_slider.drag_ended.connect(func(_changed: bool) -> void: preferences_commit_requested.emit())

	_volume_button = GlassButton.new()
	_volume_button.name = "VolumeButton"
	_volume_button.custom_minimum_size = Vector2(56, 56)
	_volume_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_button.toggle_mode = true
	_volume_button.tooltip_text = "Volumen"
	_volume_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_volume_button.idle_tint = QuickShape.NEUTRAL
	_volume_button.idle_kind = QuickShape.Kind.HEXAGON
	_volume_button.active_kind = QuickShape.Kind.CIRCLE
	_volume_button.toggled.connect(func(on: bool) -> void:
		if on:
			open_volume()
		else:
			close_volume())
	corner.add_child(_volume_button)
	_controls_button = GlassButton.new()
	_controls_button.name = "ControlsButton"
	_controls_button.custom_minimum_size = Vector2(56, 56)
	_controls_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_controls_button.tooltip_text = "Controles"
	_controls_button.idle_tint = QuickShape.NEUTRAL
	_controls_button.idle_kind = QuickShape.Kind.HEXAGON
	_controls_button.active_kind = QuickShape.Kind.CIRCLE
	_controls_button.pressed.connect(open_controls)
	var pad := PadIcon.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_controls_button.add_child(pad)
	corner.add_child(_controls_button)
	_controls_panel = ControlsPanel.new()
	_controls_panel.binding_change_requested.connect(input_binding_change_requested.emit)
	_controls_panel.reset_requested.connect(input_bindings_reset_requested.emit)
	_controls_panel.closed.connect(func() -> void: _controls_button.grab_focus.call_deferred())
	add_child(_controls_panel)
	_speaker = SpeakerIcon.new()
	_speaker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_volume_button.add_child(_speaker)
	_refresh_volume_label(false)


func _build_color_ring() -> void:
	_color_layer = Control.new()
	_color_layer.name = "ColorRingLayer"
	_color_layer.visible = false
	_color_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_color_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_color_layer.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_color_ring()
			_color_layer.accept_event())
	add_child(_color_layer)
	_color_ring = ColorRing.new()
	_color_ring.name = "ColorRing"
	_color_ring.radius = Vector2.ONE * COLOR_RING_RADIUS
	_color_ring.shape_side = COLOR_RING_BAND
	_color_ring.caption_size = 22
	_color_ring.detail_size = 16
	var tints: Array[Color] = []
	for i in HAIR_COLORS.size():
		var entry: Dictionary = HAIR_COLORS[i]
		tints.append(entry["swatch"])
		var button: Button = JuicyButton.new()
		button.name = "Color%d" % i
		button.glass = true
		button.text = String(entry["name"])
		button.tooltip_text = String(entry["name"])
		button.pressed.connect(_pick_ring_color.bind(i))
		# The glass button takes the focus when the mouse enters it, so this covers the
		# mouse, the keys and the pad.
		button.focus_entered.connect(_try_ring_color.bind(i))
		_color_ring.add_child(button)
	_color_ring.tints = tints
	_color_layer.add_child(_color_ring)
	# The current color's ball, flying between its button and the ring's middle.
	# It lives outside the layer so it also flies home after the layer hides.
	_color_ball = Panel.new()
	_color_ball.name = "ColorBall"
	_color_ball.visible = false
	_color_ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_color_ball.size = Vector2.ONE * COLOR_BALL_SIDE
	_color_ball.pivot_offset = _color_ball.size * 0.5
	add_child(_color_ball)


## Paints the flying ball with the current color.
func _refresh_color_ball() -> void:
	if _color_ball == null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = _color_current.swatch_color
	style.set_corner_radius_all(int(COLOR_BALL_SIDE))
	style.set_border_width_all(2)
	style.border_color = Color(1.0, 1.0, 1.0, 0.85)
	style.anti_aliasing = true
	_color_ball.add_theme_stylebox_override(&"panel", style)


## Caption beside the color button: the one swatch opens every color, and says so.
func _build_color_hint() -> void:
	var hint := VBoxContainer.new()
	hint.name = "ColorHint"
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_theme_constant_override(&"separation", 0)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_STOP
	hint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hint.tooltip_text = COLOR_HINT_ACTION
	var title := Label.new()
	title.name = "ColorHintTitle"
	title.text = COLOR_HINT_TITLE
	title.theme_type_variation = &"BoldLabel"
	title.add_theme_font_size_override(&"font_size", 23)
	title.add_theme_color_override(&"font_color", Palette.TEXT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(title)
	var action := Label.new()
	action.name = "ColorHintAction"
	action.text = COLOR_HINT_ACTION
	action.add_theme_font_size_override(&"font_size", 18)
	action.add_theme_color_override(&"font_color", Color(Palette.TEXT_MUTED, 0.95))
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(action)
	hint.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			open_color_ring()
			hint.accept_event())
	_hair_color_row.add_child(hint)
	_color_hint = hint
	# The caption makes the color row wider than the sex row: both share one slot
	# so nothing shifts between the identity and hair steps.
	var slot := maxf(_sex_row.get_combined_minimum_size().x, _hair_color_row.get_combined_minimum_size().x)
	_sex_row.custom_minimum_size.x = slot
	_hair_color_row.custom_minimum_size.x = slot


func get_color_hint() -> Control:
	return _color_hint


## Passing over a color wears it at once: no click per try. A click, Enter, Esc or a click
## outside only close the ring, on the color worn last. While the ring opens it changes
## nothing: a color growing under a still mouse was not chosen.
func _try_ring_color(index: int) -> void:
	var opening := _color_ring_tween != null and _color_ring_tween.is_running()
	if is_color_ring_open() and not opening and index != maxi(_hair_color_index, 0):
		select_hair_color(index)


func _pick_ring_color(index: int) -> void:
	select_hair_color(index)
	close_color_ring()


func _refresh_volume_label(animate := true) -> void:
	_volume_label.text = "%d%%" % roundi(_volume_slider.value * 100.0)
	if _speaker == null:
		return
	# The waves follow the level; at 0 % a cross pops in where they were.
	_speaker.set_level(_volume_slider.value, animate)
	var muted: bool = _speaker.is_muted()
	_volume_button.set_meta(&"muted", muted)
	_volume_button.tooltip_text = "Volumen (silenciado)" if muted else "Volumen"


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
		_share_selection(b)
		b.add_theme_stylebox_override(&"pressed", _pill_arrow_box(0.32))
		b.add_theme_stylebox_override(&"disabled", StyleBoxEmpty.new())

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

	_color_current.idle_kind = QuickShape.Kind.CIRCLE
	_color_current.active_kind = QuickShape.Kind.CIRCLE
	_color_current.has_swatch = true
	_color_current.spin_direction = 1.0

	_glass_buttons = [_back_button, _start_button, _male_button, _female_button, _color_current]
	if _volume_button != null:
		_glass_buttons.append(_volume_button)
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
	if _wardrobe_only:
		for hidden: Control in [_name_wrap, _sex_row, _hair_style_wrap, _hair_color_row]:
			hidden.visible = false
		if is_instance_valid(_outfit_grid):
			_outfit_grid.visible = false
		_back_button.tooltip_text = "Cerrar"
		_back_button.icon = _icon_back
		_start_button.tooltip_text = "Aplicar"
		_start_button.icon = _icon_play
		_chain_focus()
		_move_camera(0.0, animate)
		return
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
	_camera.look_at_from_position(_stage * from, _stage * at)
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

	if _wardrobe_only:
		_chain_wardrobe_focus()
		return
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
		_female_button.focus_neighbor_right = _female_button.get_path_to(_skin_button)
		_female_button.focus_neighbor_top = _female_button.get_path_to(_name_input)
		_female_button.focus_neighbor_bottom = _female_button.get_path_to(_name_input)

		_skin_button.focus_neighbor_left = _skin_button.get_path_to(_female_button)
		_skin_button.focus_neighbor_right = _skin_button.get_path_to(_start_button)
		_skin_button.focus_neighbor_top = _skin_button.get_path_to(_name_input)
		_skin_button.focus_neighbor_bottom = _skin_button.get_path_to(_name_input)

		_start_button.focus_neighbor_left = _start_button.get_path_to(_skin_button)
		_start_button.focus_neighbor_right = _start_button.get_path_to(_back_button)
		_start_button.focus_neighbor_top = _start_button.get_path_to(_name_input)
	else:
		_hair_prev.focus_neighbor_left = _hair_prev.get_path_to(_back_button)
		_hair_prev.focus_neighbor_right = _hair_prev.get_path_to(_hair_next)
		_hair_prev.focus_neighbor_bottom = _hair_prev.get_path_to(_color_current)
		_hair_prev.focus_neighbor_top = _hair_prev.get_path_to(_color_current)

		_hair_next.focus_neighbor_left = _hair_next.get_path_to(_hair_prev)
		_hair_next.focus_neighbor_right = _hair_next.get_path_to(_start_button)
		_hair_next.focus_neighbor_bottom = _hair_next.get_path_to(_color_current)
		_hair_next.focus_neighbor_top = _hair_next.get_path_to(_color_current)

		_back_button.focus_neighbor_right = _back_button.get_path_to(_color_current)
		_back_button.focus_neighbor_left = _back_button.get_path_to(_start_button)
		_back_button.focus_neighbor_top = _back_button.get_path_to(_hair_prev)

		_color_current.focus_neighbor_left = _color_current.get_path_to(_back_button)
		_color_current.focus_neighbor_right = _color_current.get_path_to(_start_button)
		_color_current.focus_neighbor_top = _color_current.get_path_to(_hair_next)
		_color_current.focus_neighbor_bottom = _color_current.get_path_to(_hair_next)

		_start_button.focus_neighbor_left = _start_button.get_path_to(_color_current)
		_start_button.focus_neighbor_right = _start_button.get_path_to(_back_button)
		_start_button.focus_neighbor_top = _start_button.get_path_to(_hair_next)


func _build_skin_button() -> void:
	_skin_button = Button.new()
	_skin_button.set_script(load("res://game/presentation/character_creator/scripts/creator_glass_button.gd"))
	_skin_button.name = "SkinButton"
	_skin_button.custom_minimum_size = Vector2(72, 72)
	_skin_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skin_button.tooltip_text = "Tono de piel"
	_skin_button.idle_kind = QuickShape.Kind.CIRCLE
	_skin_button.active_kind = QuickShape.Kind.CIRCLE
	_skin_button.has_swatch = true
	_sex_row.add_child(_skin_button)
	_skin_button.pressed.connect(open_skin_list)
	_build_skin_list()


## The tones, from lightest to darkest, hidden in the row of the sex buttons.
func _build_skin_list() -> void:
	for tone in range(1, SKIN_TONES + 1):
		var option := GlassButton.new()
		option.name = "SkinTone%d" % tone
		option.custom_minimum_size = SKIN_OPTION_SIZE
		option.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		option.toggle_mode = true
		option.tooltip_text = "Tono de piel %d" % tone
		option.idle_kind = QuickShape.Kind.CIRCLE
		option.active_kind = QuickShape.Kind.CIRCLE
		option.has_swatch = true
		option.swatch_color = RigOutfit.skin_color(tone)
		option.visible = false
		option.pressed.connect(func() -> void:
			select_skin(tone)
			close_skin_list())
		# The mouse, the keys and the pad all give it the focus, as in the hair ring.
		option.focus_entered.connect(_try_skin.bind(tone))
		_sex_row.add_child(option)
		_skin_options.append(option)
	# Left and right walk the tones and wrap; up and down stay while they are open.
	for i in SKIN_TONES:
		var option := _skin_options[i]
		var before := option.get_path_to(_skin_options[posmod(i - 1, SKIN_TONES)])
		var after := option.get_path_to(_skin_options[(i + 1) % SKIN_TONES])
		option.focus_neighbor_left = before
		option.focus_previous = before
		option.focus_neighbor_right = after
		option.focus_next = after
		option.focus_neighbor_top = option.get_path_to(option)
		option.focus_neighbor_bottom = option.get_path_to(option)


## Passing over a tone wears it at once, like the hair colors: the click, Enter or Esc
## only close the list, on the tone worn last. Nothing changes while the tones come in.
func _try_skin(tone: int) -> void:
	var opening := _skin_tween != null and _skin_tween.is_running()
	if _skin_open and not opening and tone != get_skin_tone():
		select_skin(tone)


## The sex buttons leave their row and the tones come in, on the current one.
func open_skin_list() -> void:
	if _skin_open:
		return
	close_volume(false)
	_skin_open = true
	_refresh_skin_list()
	_swap_sex_row(not reduce_motion)


## The tones leave and the sex buttons come back, with the focus on the skin button.
func close_skin_list(animate: bool = true) -> void:
	if not _skin_open:
		return
	_skin_open = false
	_swap_sex_row(animate and not reduce_motion)


func is_skin_list_open() -> bool:
	return _skin_open


## Shrinks away the buttons shown in the row and grows the others one after another.
## The row keeps its width in step, so home and next glide instead of jumping.
func _swap_sex_row(animate: bool) -> void:
	if _skin_tween != null:
		_skin_tween.kill()
	var usual: Array[Button] = [_male_button, _female_button, _skin_button]
	var entering: Array[Button] = _skin_options if _skin_open else usual
	var leaving: Array[Button] = usual if _skin_open else _skin_options
	var target: Button = _skin_options[get_skin_tone() - 1] if _skin_open else _skin_button
	if not animate:
		_sex_row.custom_minimum_size.x = 0.0
		_show_row_buttons(leaving, entering, 1.0)
		if target.is_visible_in_tree():
			target.grab_focus.call_deferred()
		return
	var gap := _sex_row.get_theme_constant(&"separation")
	var width := SKIN_OPTION_SIZE.x * entering.size() + gap * (entering.size() - 1)
	_sex_row.custom_minimum_size.x = _sex_row.size.x
	_skin_tween = create_tween()
	_skin_tween.tween_method(func(share: float) -> void:
		for button in leaving:
			_grow_row_button(minf(share, button.modulate.a), button), 1.0, 0.0, SKIN_SWAP_OUT) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_skin_tween.tween_callback(func() -> void:
		_show_row_buttons(leaving, entering, 0.0)
		target.grab_focus())
	_skin_tween.tween_property(_sex_row, ^"custom_minimum_size:x", width, SKIN_SWAP_IN) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in entering.size():
		_skin_tween.parallel().tween_method(_grow_row_button.bind(entering[i]), 0.0, 1.0, SKIN_SWAP_IN) \
			.set_delay(i * SKIN_SWAP_STEP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_skin_tween.tween_callback(func() -> void: _sex_row.custom_minimum_size.x = 0.0)


func _show_row_buttons(leaving: Array[Button], entering: Array[Button], share: float) -> void:
	for button in leaving:
		button.visible = false
		_grow_row_button(1.0, button)
	for button in entering:
		button.visible = true
		_grow_row_button(share, button)


## A button of the row at [param share] (0-1) of its size and opacity.
func _grow_row_button(share: float, button: Button) -> void:
	button.custom_minimum_size = SKIN_OPTION_SIZE * share
	button.modulate.a = share


## The buttons of the list, tone 1 first (for tests).
func get_skin_options() -> Array[Button]:
	return _skin_options


func _refresh_skin_list() -> void:
	for i in _skin_options.size():
		_skin_options[i].set_pressed_no_signal(i == get_skin_tone() - 1)
		_skin_options[i].refresh_visual(false)


## Skin tone of the look (1-5).
func get_skin_tone() -> int:
	return int(_look.get("skin", RigOutfit.DEFAULT_SKIN))


## Picks a skin tone (1-5).
func select_skin(tone: int) -> void:
	_look["skin"] = clampi(tone, 1, SKIN_TONES)
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	var sex := String(_look["sex"])
	_male_button.set_pressed_no_signal(sex == "male")
	_female_button.set_pressed_no_signal(sex == "female")
	_male_button.refresh_visual()
	_female_button.refresh_visual()
	if _skin_button != null:
		_skin_button.swatch_color = RigOutfit.skin_color(get_skin_tone())
		_refresh_skin_list()
	_refresh_color_carousel()
	_build_preview()
	if not get_hair_options().has(int(_look["hair"])):
		_look["hair"] = get_hair_options()[0]
		_build_preview()
	_hair_label.text = get_hair_name()
	for slot: String in _wardrobe_values:
		(_wardrobe_values[slot] as Label).text = _wardrobe_value(slot)
	for slot: String in _outfit_fields:
		var field: OptionButton = _outfit_fields[slot]
		var options: Dictionary = _avatar_factory.options(sex, slot)
		field.clear()
		for id: int in get_outfit_options(slot):
			field.add_item(options[id], id)
		field.select(field.get_item_index(int(_look[slot])))


## Text of a wardrobe pill: the hair style, the hair color or the piece worn.
func _wardrobe_value(slot: String) -> String:
	match slot:
		"hair":
			return get_hair_name()
		"hair_color":
			return String(HAIR_COLORS[maxi(_hair_color_index, 0)]["name"])
	return get_outfit_name(slot)


func _refresh_color_carousel() -> void:
	var index := _hair_color_index if _hair_color_index >= 0 else 0
	var entry: Dictionary = HAIR_COLORS[index]
	var swatch_color: Color = entry["swatch"]
	if _hair_color_index < 0 and _look.get("hair_color") is Color:
		swatch_color = _look["hair_color"]
	var glass_tint := swatch_color.lightened(0.32) if swatch_color.get_luminance() < 0.14 else swatch_color
	_color_current.swatch_color = swatch_color
	_color_current.idle_tint = glass_tint
	_color_current.active_tint = glass_tint
	_color_current.tooltip_text = "%s: toca para ver todos los colores" % String(entry["name"])
	_color_current.set_pressed_no_signal(true)
	_color_current.refresh_visual(false)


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
