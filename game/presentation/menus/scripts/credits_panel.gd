extends Control
## Credits and third-party attributions, shown from the title menu without finishing the
## game (AST-033). It only displays what R1 hands it: the contributor entries come from the
## ending script (`credits_entries`: role, handle and area) through [method set_entries].
## The third-party attributions are fixed here because they come from the rights registry
## (docs/qa/rights_and_licenses_registry.md), not from game content.
##
## The credits roll up on their own over the title's 3D room, like a film. Holding
## ui_accept / ui_down speeds them up, ui_up rolls them back, the mouse wheel scrolls them,
## and ui_cancel / ui_back or Saltar leave. At the end they return to the title by themselves.
## With reduce_motion nothing moves by itself: the player scrolls by hand.
## Internal to menus/ (used by title_menu.tscn).

## The player left the credits (Saltar, ui_cancel, ui_back or the end of the roll).
## Emitted once per open().
signal back_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Turns off the roll, the entrance fade and the button juice.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_apply_reduce_motion()
## Pixels per second the roll moves up on its own.
@export var roll_speed: float = 70.0
## How many times faster the roll moves while ui_accept / ui_down / ui_up is held.
@export var fast_factor: float = 4.0
## Seconds the roll waits after opening, so the first card can be read.
@export var start_hold_seconds: float = 1.0
## Seconds the end («¡Gracias por jugar!») stays before returning to the title.
@export var end_hold_seconds: float = 2.0

## Components that ship with the game, by kind. The rights registry and
## docs/qa/third_party_inventory.md list where each one comes from.
const THIRD_PARTY: Array[Dictionary] = [
	{"group": "Motor", "name": "Godot Engine", "terms": "Licencia MIT. © 2014-presente, contribuidores de Godot Engine; © 2007-2014, Juan Linietsky y Ariel Manzur."},
	{"group": "Fuentes", "name": "Fredoka (menús, HUD y cabinas)", "terms": "SIL Open Font License 1.1. © 2016 The Fredoka Project Authors."},
	{"group": "Fuentes", "name": "Jersey 10 (El Aserrador y cabinas)", "terms": "SIL Open Font License 1.1. © 2023 The Soft Type Project Authors."},
	{"group": "Sonidos", "name": "Kenney (kenney.nl)", "terms": "Sonidos CC0 1.0 de Impact Sounds, Interface Sounds y Digital Audio."},
	{"group": "Sonidos", "name": "Free SFX Library", "terms": "Ambientes y efectos CC0 1.0 (github.com/Robj1925/free-sfx-library)."},
	{"group": "Sonidos", "name": "Usuarios de Freesound", "terms": "Grabaciones CC0 1.0 de adh.dreaming, Aklemta, bbrocer, Beetlemuse, DiArchangeli, dreggsome, Filmsounduser, FunWithSound, Galbenshire, Garuda1982, IENBA, jeckkech, kijjaz, Kodack, Kraftaggregat, kyles, LudwigMueller, marchelonia, Profispiesser, Qvantor, Ryding, Sheyvan, TheBuilder15, tompallant, TshepangNcwane_200253, Vrymaa, waxsocks y yfjesse."},
]
## Engine components whose licence asks for a visible credit (Godot docs, "Complying with
## licenses"); their copyright lines come from Engine.get_copyright_info().
const ENGINE_NOTICES: Array[String] = ["The FreeType Project", "ENet", "Mbed TLS"]
const LICENSE_TEXT_SIZE := 22
## Tile colours of the title logo, one per contributor card in turn.
const ACCENTS: Array[Color] = [
	Color(0.435, 0.839, 0.722),
	Color(0.639, 0.533, 0.937),
	Color(0.957, 0.537, 0.29),
	Palette.BRAND_YELLOW,
	Palette.BUTTON,
]
const CARD_FILL := Color(0.106, 0.106, 0.141, 0.82)
const CARD_WIDTH := 940.0
const CARD_RADIUS := 28
const HANDLE_TEXT_SIZE := 44
const ROLE_TEXT_SIZE := 30
const ENTRY_TEXT_SIZE := 28
const SECTION_TEXT_SIZE := 52
const THANKS_TEXT_SIZE := 72
## Pixels one ui_up/ui_down press nudges the list before the hold takes over.
const SCROLL_STEP := 72
const FADE_SECONDS := 0.3

var _entries: Array = []
var _open_tween: Tween
## Exact roll position; ScrollContainer keeps whole pixels only.
var _position: float = 0.0
var _hold_fast: bool = false
var _hold_back: bool = false
var _start_left: float = 0.0
## Seconds the roll has rested at its end.
var _end_time: float = 0.0
var _left: bool = false
var _tail: Control
## Empty space before the last line, so it ends alone on screen.
var _lead: Control

@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _back: Button = %BackButton
@onready var _icons: Control = %Icons


func _ready() -> void:
	_back.pressed.connect(_leave)
	_scroll.resized.connect(_fit_tail)
	_apply_reduce_motion()
	_rebuild()
	set_process(false)


## Replaces the contributors. Each entry is a Dictionary with `role`, `handle` and `area`;
## anything else is skipped.
func set_entries(entries: Array) -> void:
	_entries.clear()
	for entry: Variant in entries:
		if entry is Dictionary and not str(entry.get("role", "")).strip_edges().is_empty():
			_entries.append(entry)
	if is_node_ready():
		_rebuild()


## Contributors currently listed.
func get_entry_count() -> int:
	return _entries.size()


## Third-party components currently listed.
func get_attribution_count() -> int:
	return THIRD_PARTY.size()


## Pixels per second the roll moves now: negative rolls back, 0 waits for the player.
func get_roll_speed() -> float:
	var speed := 0.0 if reduce_motion else roll_speed
	if _hold_back:
		return -roll_speed * fast_factor
	if _hold_fast:
		return roll_speed * fast_factor
	return speed


## Shows the credits from the top and starts the roll.
func open() -> void:
	show()
	_left = false
	_hold_fast = false
	_hold_back = false
	_position = 0.0
	_scroll.scroll_vertical = 0
	_start_left = start_hold_seconds
	_end_time = 0.0
	set_process(true)
	if _open_tween != null:
		_open_tween.kill()
	modulate.a = 1.0
	if reduce_motion:
		return
	modulate.a = 0.0
	_open_tween = create_tween()
	_open_tween.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)


## Hides the credits without emitting back_requested.
func close() -> void:
	hide()
	set_process(false)
	_hold_fast = false
	_hold_back = false


func is_open() -> bool:
	return visible


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(_scroll.scroll_vertical - _position) >= 1.0:
		_position = _scroll.scroll_vertical  # The wheel or a page key moved it.
	var speed := get_roll_speed()
	if speed > 0.0 and not _hold_fast and _start_left > 0.0:
		_start_left -= delta
		speed = 0.0
	var limit := _max_scroll()
	_position = clampf(_position + speed * delta, 0.0, limit)
	_scroll.scroll_vertical = int(_position)
	if reduce_motion or limit <= 0.0 or _position < limit - 1.0:
		_end_time = 0.0
		return
	_end_time += delta
	if _end_time >= end_hold_seconds:
		_leave()


## No control takes the focus here (Saltar is for the mouse), so the keyboard and the gamepad
## drive the roll from here: ui_accept is the natural "go faster" of the A button.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action(&"ui_accept") or event.is_action(&"ui_down"):
		_hold_fast = event.is_pressed()
		if event.is_pressed():
			_hold_back = false
			if event.is_action(&"ui_down") and not event.is_echo():
				_nudge(SCROLL_STEP)
	elif event.is_action(&"ui_up"):
		_hold_back = event.is_pressed()
		if event.is_pressed():
			_hold_fast = false
			if not event.is_echo():
				_nudge(-SCROLL_STEP)
	elif event.is_action_pressed(&"ui_page_down", true):
		_nudge(int(_scroll.size.y * 0.9))
	elif event.is_action_pressed(&"ui_page_up", true):
		_nudge(-int(_scroll.size.y * 0.9))
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_leave()


func _nudge(pixels: int) -> void:
	_position = clampf(_position + pixels, 0.0, _max_scroll())
	_scroll.scroll_vertical = int(_position)
	_start_left = 0.0


func _max_scroll() -> float:
	return maxf(_scroll.get_v_scroll_bar().max_value - _scroll.size.y, 0.0)


func _leave() -> void:
	if visible and not _left:
		_left = true
		set_process(false)
		back_requested.emit()


func _rebuild() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.add_child(_gap(48.0))
	_list.add_child(_text("Equipo", SECTION_TEXT_SIZE, true, Palette.TEXT))
	for index in _entries.size():
		var entry: Dictionary = _entries[index]
		var card := _card("CreditEntry", ACCENTS[index % ACCENTS.size()])
		var stack: VBoxContainer = card.get_child(0).get_child(0)
		stack.add_child(_text(str(entry.get("role", "")), ROLE_TEXT_SIZE, true, ACCENTS[index % ACCENTS.size()]))
		stack.add_child(_text(str(entry.get("handle", "")), HANDLE_TEXT_SIZE, true, Palette.TEXT))
		var area := str(entry.get("area", "")).strip_edges()
		if not area.is_empty():
			stack.add_child(_text(area, ENTRY_TEXT_SIZE, false, Palette.TEXT_MUTED))
		_list.add_child(card)
	_list.add_child(_gap(40.0))
	_list.add_child(_text("Atribuciones de terceros", SECTION_TEXT_SIZE, true, Palette.TEXT))
	var group := ""
	for item in THIRD_PARTY:
		if item["group"] != group:
			group = item["group"]
			_list.add_child(_text(group, ROLE_TEXT_SIZE, true, Palette.TEXT_MUTED))
		var card := _card("Attribution", Palette.PANEL_BORDER)
		var stack: VBoxContainer = card.get_child(0).get_child(0)
		stack.add_child(_text(item["name"], ROLE_TEXT_SIZE + 4, true, Palette.TEXT))
		stack.add_child(_text(item["terms"], ENTRY_TEXT_SIZE, false, Palette.TEXT_MUTED))
		_list.add_child(card)
	_list.add_child(_engine_license_card())
	_lead = _gap(0.0)
	_list.add_child(_lead)
	var thanks := _text("¡Gracias por jugar!", THANKS_TEXT_SIZE, true, Palette.BRAND_YELLOW)
	thanks.name = "Thanks"
	_list.add_child(thanks)
	_tail = _gap(0.0)
	_list.add_child(_tail)
	_fit_tail()


## Godot's MIT notice in full, the credits its components ask for and the list of the rest.
func _engine_license_card() -> PanelContainer:
	var card := _card("EngineLicense", Palette.PANEL_BORDER)
	var stack: VBoxContainer = card.get_child(0).get_child(0)
	stack.add_child(_text("Licencia de Godot Engine", ROLE_TEXT_SIZE + 4, true, Palette.TEXT))
	var license := _text(_unwrap(Engine.get_license_text()), LICENSE_TEXT_SIZE, false, Palette.TEXT_MUTED)
	license.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(license)
	var others: PackedStringArray = []
	for component: Dictionary in Engine.get_copyright_info():
		var component_name := str(component.get("name", ""))
		if component_name == "Godot Engine":
			continue
		if component_name in ENGINE_NOTICES:
			var lines: PackedStringArray = []
			for part: Dictionary in component.get("parts", []):
				for holder: String in part.get("copyright", []):
					lines.append("© " + holder)
			stack.add_child(_text("%s: %s" % [component_name, "; ".join(lines)], LICENSE_TEXT_SIZE, false, Palette.TEXT_MUTED))
		others.append(component_name)
	stack.add_child(_text("Godot incluye además estos componentes de código abierto, cada uno con su propia licencia: %s." % ", ".join(others), LICENSE_TEXT_SIZE, false, Palette.TEXT_MUTED))
	return card


## The engine wraps its licence at 80 columns: join the lines of each paragraph so the
## label wraps them to the card instead.
static func _unwrap(text: String) -> String:
	var paragraphs: PackedStringArray = []
	for paragraph in text.strip_edges().replace("
", "").split("

"):
		paragraphs.append(" ".join(paragraph.split("
")))
	return "

".join(paragraphs)


## The last line stops in the middle of the roll, not at its bottom edge, and the licences
## above it have left the screen by then: it ends alone with the logo and the tiles.
func _fit_tail() -> void:
	if _tail != null:
		_tail.custom_minimum_size.y = maxf(_scroll.size.y * 0.5 - THANKS_TEXT_SIZE, 0.0)
	if _lead != null:
		_lead.custom_minimum_size.y = maxf(_scroll.size.y * 0.6, 80.0)


func _card(card_name: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_FILL
	style.set_corner_radius_all(CARD_RADIUS)
	style.border_color = accent
	style.border_width_left = 8
	style.anti_aliasing = true
	card.add_theme_stylebox_override(&"panel", style)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 40)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override(&"separation", 4)
	margin.add_child(stack)
	card.add_child(margin)
	return card


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _text(text: String, font_size: int, bold: bool, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(CARD_WIDTH - 80.0, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if bold:
		label.theme_type_variation = &"BoldLabel"
	return label


func _apply_reduce_motion() -> void:
	_back.reduce_motion = reduce_motion
	for icon in _icons.get_children():
		icon.set(&"reduce_motion", reduce_motion)
