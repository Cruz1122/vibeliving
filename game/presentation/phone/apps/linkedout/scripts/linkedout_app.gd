extends Control
## LinkedOut: the deliberately useless professional profile (GCD). First a form
## (name and headline); once the domain confirms it, the finished profile and an
## inbox whose only message is the platform's own generic spam ("Melissa"):
## no client ever writes through LinkedOut (GCD). No reward logic, no game effect.
## The phone forwards [signal profile_submitted] as `linkedout_profile_submitted()`
## (contract presentation_phone.md, #12) and feeds the state with set_profile_sent.

## The player sent the form. Name and headline are for display only.
signal profile_submitted(display_name: String, headline: String)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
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
	_headline_input.placeholder_text = "Ej.: Prompt Engineer"
	_name_input.text_changed.connect(func(_t: String) -> void: _refresh())
	_name_input.text_submitted.connect(func(_t: String) -> void: _headline_input.grab_focus())
	_headline_input.text_submitted.connect(func(_t: String) -> void: _submit())
	_create.pressed.connect(_submit)
	_refresh()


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
