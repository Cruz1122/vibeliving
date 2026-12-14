extends Control
## LinkedOut: the deliberately useless professional profile (GCD). First a form
## (name and headline); once the domain confirms it, the finished profile and an
## inbox whose only message is the platform's own generic spam ("Melissa"):
## no client ever writes through LinkedOut (GCD). No reward logic, no game effect.
## The phone forwards [signal profile_submitted] as `linkedout_profile_submitted(display_name, headline)`
## (contract presentation_phone.md, #12) and feeds the state with set_profile_sent.

## The player sent the form. Name and headline are for display only.
signal profile_submitted(display_name: String, headline: String)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Header height shared with the other phone apps; one height for fields and the button (#178).
const HEADER_H := UiTokens.SPACE_6 * 3
const FIELD_H := UiTokens.SPACE_6 + UiTokens.SPACE_5
const BLUE := Color(0.184, 0.502, 0.929)  # 2F80ED, same as the home icon
const HEADLINE_PLACEHOLDER := "Vibecoder | Prompt Engineer | Open to work"
## The platform's automatic message. %s = the player's name. # PROVISIONAL (R5: copy)
const SPAM_TEMPLATE := "Hola, %s:\n\nMe llamo Melissa y formo parte del equipo de LinkedOut.\n\n¿Buscas un empleo en remoto? Prueba a filtrar tus búsquedas de empleo. Échale un vistazo hoy mismo."

var _sent: bool = false
var _pending: bool = false
var _display_name: String = ""
var _headline: String = ""

@onready var _form: Control = %Form
@onready var _profile: Control = %Profile
@onready var _name_input: LineEdit = %NameInput
@onready var _headline_input: LineEdit = %HeadlineInput
@onready var _create: Button = %CreateButton
@onready var _avatar_letter: Label = %AvatarLetter
@onready var _profile_name: Label = %ProfileName
@onready var _profile_headline: Label = %ProfileHeadline
@onready var _message_body: Label = %MessageBody


func _ready() -> void:
	_apply_design()
	_headline_input.placeholder_text = "Ej.: Prompt Engineer"
	_name_input.text_changed.connect(func(_t: String) -> void: _refresh())
	_name_input.text_submitted.connect(func(_t: String) -> void: _headline_input.grab_focus())
	_headline_input.text_submitted.connect(func(_t: String) -> void: _submit())
	_create.pressed.connect(_submit)
	_refresh()


## Design guide (#178): spacing, text sizes and radii from ui_tokens.gd.
func _apply_design() -> void:
	var header := $Header as PanelContainer
	header.offset_bottom = HEADER_H
	var header_box := (header.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	header_box.content_margin_left = UiTokens.SPACE_5
	header_box.content_margin_right = UiTokens.SPACE_5
	header.add_theme_stylebox_override(&"panel", header_box)
	($Header/Title as Label).add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	var body := $Body as MarginContainer
	body.offset_top = HEADER_H
	UiTokens.margin(body, UiTokens.SPACE_5)
	_form.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_profile.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	for path in ["Intro", "InboxTitle", "SenderName"]:
		var title := body.find_child(path, true, false) as Label
		title.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	for path in ["Pitch", "NameLabel", "HeadlineLabel"]:
		(body.find_child(path, true, false) as Label).add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	for path in ["ProfileHeadline", "Stats", "SenderRole", "MessageBody", "ClientCount"]:
		(body.find_child(path, true, false) as Label).add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	# A label sits closer to its field than to the previous field.
	for path in ["NameLabel", "HeadlineLabel"]:
		var label := body.find_child(path, true, false) as Label
		label.custom_minimum_size.y = UiTokens.SPACE_6
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for input: Control in [_name_input, _headline_input]:
		input.custom_minimum_size.y = FIELD_H
		input.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_create.custom_minimum_size.y = FIELD_H
	for path in ["Card", "Inbox"]:
		var panel := body.find_child(path, true, false) as PanelContainer
		var box := (panel.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.set_corner_radius_all(UiTokens.RADIUS_L)
		box.content_margin_left = UiTokens.SPACE_4
		box.content_margin_right = UiTokens.SPACE_4
		box.content_margin_top = UiTokens.SPACE_4
		box.content_margin_bottom = UiTokens.SPACE_4
		panel.add_theme_stylebox_override(&"panel", box)
	(body.find_child("Row", true, false) as BoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	(body.find_child("Info", true, false) as BoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	(body.find_child("Message", true, false) as BoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	(body.find_child("From", true, false) as BoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Shows the form (false) or the finished profile with the empty inbox (true).
func set_profile_sent(sent: bool) -> void:
	_sent = sent
	_pending = false
	if is_node_ready():
		_refresh()


## Name and headline shown on the finished profile (kept by the phone between visits).
func set_profile_text(display_name: String, headline: String) -> void:
	_display_name = display_name
	_headline = headline
	if is_node_ready():
		_refresh()


func is_profile_shown() -> bool:
	return _profile.visible


func _submit() -> void:
	var display_name: String = _name_input.text.strip_edges()
	if display_name.is_empty() or _pending or _sent:
		return
	var headline: String = _headline_input.text.strip_edges()
	if headline.is_empty():
		headline = HEADLINE_PLACEHOLDER
	_display_name = display_name
	_headline = headline
	_pending = true
	_refresh()
	profile_submitted.emit(display_name, headline)


func _refresh() -> void:
	_form.visible = not _sent
	_profile.visible = _sent
	_create.disabled = _name_input.text.strip_edges().is_empty() or _pending
	_create.text = "Creando…" if _pending else "Crear perfil"
	_name_input.editable = not _pending
	_headline_input.editable = not _pending
	var shown_name: String = _display_name if not _display_name.is_empty() else "Tú"
	_avatar_letter.text = shown_name.left(1).to_upper()
	_profile_name.text = shown_name
	_profile_headline.text = _headline if not _headline.is_empty() else HEADLINE_PLACEHOLDER
	_message_body.text = SPAM_TEMPLATE % shown_name
	if _form.visible and is_visible_in_tree() and not _pending:
		_focus_later.call_deferred(_name_input)


## Deferred focus that re-checks at execution time: the node may have left the
## tree (an app is freed when the player goes back) before the call runs.
func _focus_later(control: Variant) -> void:  # untyped: it may be freed by now
	if is_instance_valid(control) and control is Control and control.is_inside_tree() and control.is_visible_in_tree():
		(control as Control).grab_focus()
