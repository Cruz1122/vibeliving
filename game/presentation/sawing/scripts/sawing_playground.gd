extends Control
## Playground for "El Aserrador": pick a context, edit the typing times (what R1 would
## get from R2) and run a meeting with placeholder lines (R5 writes the real ones).
## Logs every signal. Not used by sawing_minigame.tscn.

const MAX_LOG_LINES := 8
## Placeholder lines, not content. # PROVISIONAL (R5: meeting lines)
const PROJECT_LINES: Array[Dictionary] = [
	{"speaker": "Accionista · Inversiones Ñame", "text": "Queremos que todo se guarde en la", "word": "nube"},
	{"speaker": "Accionista · Fondo Buitre", "text": "Y cada vez que cambiemos un color, hagan un", "word": "deploy"},
	{"speaker": "Accionista · Inversiones Ñame", "text": "Todo tiene que conectarse con nuestra", "word": "API", "blurt": "¿Arepa?"},
	{"speaker": "Accionista · Fondo Buitre", "text": "Si algo se cae un viernes, lo arreglan con un", "word": "hotfix"},
]
const DAILY_LINES: Array[Dictionary] = [
	{"speaker": "Empleado dormido", "text": "El botón de pagar no funciona porque hay un", "word": "bug"},
	{"speaker": "Empleada con café", "text": "Propongo partir el monolito en", "word": "microservicios"},
	{"speaker": "Empleado dormido", "text": "Antes de lanzar deberíamos escribir más", "word": "tests"},
]
## [node name, label, min, max, step, default]
const FIELDS: Array = [
	["SecondsBase", "Segundos base", 0.0, 10.0, 0.1, 1.5],
	["SecondsPerLetter", "Segundos por letra", 0.0, 3.0, 0.05, 0.45],
]

var _log_lines: PackedStringArray = []
var _count: int = 0

@onready var _game: Control = %SawingMinigame
@onready var _list: GridContainer = $Controls/List
@onready var _log: Label = %ResultLog


func _ready() -> void:
	for field in FIELDS:
		var label := Label.new()
		label.text = field[1]
		label.add_theme_font_size_override(&"font_size", 20)
		_list.add_child(label)
		var spin := SpinBox.new()
		spin.name = field[0]
		spin.min_value = field[2]
		spin.max_value = field[3]
		spin.step = field[4]
		spin.value = field[5]
		spin.custom_minimum_size = Vector2(150, 0)
		_list.add_child(spin)
	var context_label := Label.new()
	context_label.text = "Contexto"
	context_label.add_theme_font_size_override(&"font_size", 20)
	_list.add_child(context_label)
	var context := OptionButton.new()
	context.name = "Context"
	context.add_item("Tomar proyecto (accionistas)")
	context.add_item("Daily (empleados)")
	_list.add_child(context)
	%Start.pressed.connect(start)
	%Cancel.pressed.connect(func() -> void: _game.cancel_meeting())
	_game.word_resolved.connect(_on_word)
	_game.meeting_finished.connect(_on_finished)
	_game.meeting_cancelled.connect(_on_cancelled)


## Starts a meeting with the form values and the placeholder lines.
func start() -> void:
	_count += 1
	var daily: bool = ($Controls/List/Context as OptionButton).selected == 1
	var context: StringName = &"daily" if daily else &"project_meeting"
	_game.start_meeting(StringName("meeting_%d" % _count), context, DAILY_LINES if daily else PROJECT_LINES,
		_value("SecondsBase"), _value("SecondsPerLetter"))
	_log_line("start_meeting(&\"meeting_%d\", &\"%s\")" % [_count, context])
	get_viewport().gui_release_focus()  # so Enter/space do not press the form buttons while typing


func _value(field: String) -> float:
	return (_list.get_node(field) as SpinBox).value


func _on_word(meeting_id: StringName, line_index: int, hit: bool) -> void:
	_log_line("word_resolved(&\"%s\", %d, %s)" % [meeting_id, line_index, hit])


func _on_finished(meeting_id: StringName, hits: int, misses: int) -> void:
	_log_line("meeting_finished(&\"%s\", %d, %d)" % [meeting_id, hits, misses])


func _on_cancelled(meeting_id: StringName, reason: StringName) -> void:
	_log_line("meeting_cancelled(&\"%s\", &\"%s\")" % [meeting_id, reason])


func _log_line(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
