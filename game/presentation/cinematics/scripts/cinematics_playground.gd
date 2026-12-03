extends Control
## Playground for the ending sequence (#139). A MOCK title menu starts the whole
## sequence with one button and comes back when ending_finished arrives, as R1
## will do with the real title menu. The script is the stub copy of PR #211
## (scripts/ending_script_stub.gd); ending_sequence.tscn never loads it. The 3D
## models are the stand-ins of game/presentation/_models/, injected here with
## set_model_library() as R1 will inject R3's real ones (scripts/model_library_stub.gd).
## It also counts the keys that reach the "world" (this node's _unhandled_input)
## while the ending plays: it must stay at 0.

const EndingScriptStub := preload("res://game/presentation/cinematics/scripts/ending_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")

var _world_keys: int = 0
var _plays: int = 0

@onready var _sequence: Control = %EndingSequence
@onready var _title: Control = %TitleMock
@onready var _play_button: Button = %PlayButton
@onready var _status: Label = %StatusLabel


func _ready() -> void:
	_sequence.set_model_library(ModelLibraryStub.load_all())
	_play_button.pressed.connect(_on_play_pressed)
	_sequence.ending_started.connect(func() -> void: _title.hide())
	_sequence.ending_finished.connect(_on_ending_finished)
	_update_status()
	_focus_play.call_deferred()


## Keys that reached the mock world while the ending was playing (must be 0).
func get_world_keys() -> int:
	return _world_keys


func _on_play_pressed() -> void:
	_world_keys = 0
	_sequence.show()
	_sequence.play_ending(EndingScriptStub.new())


func _on_ending_finished() -> void:
	# What R1 does with the real title menu: hide the ending, show the title.
	_plays += 1
	_sequence.hide()
	_title.show()
	_update_status()
	_focus_play.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _sequence.is_playing() and event is InputEventKey and event.is_pressed():
		_world_keys += 1


func _update_status() -> void:
	if _plays == 0:
		_status.text = "Pulsa el botón para ver noticia → montaje → créditos (Enter o Espacio adelantan)."
	else:
		_status.text = "Volviste al menú de título. Teclas que llegaron al mundo durante el final: %d" % _world_keys


func _focus_play() -> void:
	if is_instance_valid(_play_button) and _play_button.is_visible_in_tree():
		_play_button.grab_focus()
