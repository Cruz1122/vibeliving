extends Control
## Playground for the sawing minigame: edit the start_match values (what R1 would get
## from R2) and start, cancel or restart a match. Logs both result signals.
## Not used by sawing_minigame.tscn. All numbers here are test values, not balance.

const MAX_LOG_LINES := 6
## [node name, label, min, max, step, default]
const FIELDS: Array = [
	["PlayerHeadStart", "Ventaja jugador", 0.0, 20.0, 0.5, 0.0],
	["OpponentHeadStart", "Ventaja oponente", 0.0, 20.0, 0.5, 0.0],
	["PlayerPower", "Potencia jugador", 0.1, 5.0, 0.1, 1.0],
	["OpponentPace", "Ritmo oponente (mad./s)", 0.0, 10.0, 0.05, 0.25],
	["WoodGoal", "Meta de maderas", 1.0, 20.0, 1.0, 5.0],
	["Duration", "Duración s (0 = sin límite)", 0.0, 300.0, 5.0, 30.0],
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
	context.add_item("Reunión con cliente")
	context.add_item("Reunión de equipo")
	_list.add_child(context)
	%Start.pressed.connect(start)
	%Cancel.pressed.connect(func() -> void: _game.cancel_match())
	_game.match_finished.connect(_on_finished)
	_game.match_cancelled.connect(_on_cancelled)


## Starts a match with the values in the form.
func start() -> void:
	_count += 1
	var context: StringName = &"client_meeting" if ($Controls/List/Context as OptionButton).selected == 0 else &"team_meeting"
	var opponent: String = "Cliente S.A." if context == &"client_meeting" else "Empleado dormido"
	_game.start_match(StringName("match_%d" % _count), context, "Tú", opponent,
		_value("PlayerHeadStart"), _value("OpponentHeadStart"), _value("PlayerPower"),
		_value("OpponentPace"), int(_value("WoodGoal")), _value("Duration"))
	_log_line("start_match(&\"match_%d\", &\"%s\")" % [_count, context])


func _value(field: String) -> float:
	return (_list.get_node(field) as SpinBox).value


func _on_finished(match_id: StringName, winner: StringName, player_woods: int, opponent_woods: int) -> void:
	_log_line("match_finished(&\"%s\", &\"%s\", %d, %d)" % [match_id, winner, player_woods, opponent_woods])


func _on_cancelled(match_id: StringName, reason: StringName) -> void:
	_log_line("match_cancelled(&\"%s\", &\"%s\")" % [match_id, reason])


func _log_line(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
