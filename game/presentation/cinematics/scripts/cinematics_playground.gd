extends Control
## Playground for the cinematics: the ending sequence (#139), the intro (#183) and
## the tale that unlocks El Aserrador (#184).
## A MOCK title menu starts each one with a button and comes back when it
## finishes (for the intro R1 will give control in the house instead). The
## scripts are stub copies of PR #211 (scripts/ending_script_stub.gd) and PR #214
## (scripts/intro_script_stub.gd, scripts/aserrador_script_stub.gd); the public
## scenes never load them. The tale plays once (play_once): the playground resets
## it so it can be watched again. The 3D
## models are the stand-ins of game/presentation/_models/, injected here with
## set_model_library() as R1 will inject R3's real ones (scripts/model_library_stub.gd).
## It also counts the keys that reach the "world" (this node's _unhandled_input)
## while a cinematic plays: it must stay at 0.

const EndingScriptStub := preload("res://game/presentation/cinematics/scripts/ending_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const IntroScriptStub := preload("res://game/presentation/cinematics/scripts/intro_script_stub.gd")
const TaleScriptStub := preload("res://game/presentation/cinematics/scripts/aserrador_script_stub.gd")

var _world_keys: int = 0
var _plays: int = 0
var _unlocked: PackedStringArray = PackedStringArray()

@onready var _sequence: Control = %EndingSequence
@onready var _title: Control = %TitleMock
@onready var _play_button: Button = %PlayButton
@onready var _intro: Control = %IntroCinematic
@onready var _intro_button: Button = %IntroButton
@onready var _tale: Control = %AserradorCinematic
@onready var _tale_button: Button = %TaleButton
@onready var _status: Label = %StatusLabel


func _ready() -> void:
	var models := ModelLibraryStub.load_all()
	_sequence.set_model_library(models)
	_intro.set_model_library(models)
	_tale.set_model_library(models)
	_tale_button.pressed.connect(_on_tale_pressed)
	_tale.cinematic_started.connect(func(_id: StringName) -> void: _title.hide())
	_tale.cinematic_finished.connect(_on_intro_finished)
	_tale.unlock_requested.connect(func(feature: StringName) -> void: _unlocked.append(String(feature)))
	_play_button.pressed.connect(_on_play_pressed)
	_intro_button.pressed.connect(_on_intro_pressed)
	_intro.cinematic_started.connect(func(_id: StringName) -> void: _title.hide())
	_intro.cinematic_finished.connect(_on_intro_finished)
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


func _on_intro_pressed() -> void:
	_world_keys = 0
	_intro.show()
	_intro.play_cinematic(IntroScriptStub.new())


## Features the cinematics asked to unlock (the tale: "aserrador").
func get_unlocked() -> PackedStringArray:
	return _unlocked


func _on_tale_pressed() -> void:
	_world_keys = 0
	_tale.set_already_played(false)  # the game plays it once; the playground can repeat it
	_tale.show()
	_tale.play_cinematic(TaleScriptStub.new())


func _on_intro_finished(_id: StringName) -> void:
	# In the game R1 hides the cinematic and gives control back (the intro: in the
	# house with -80 lucas; the tale: El Aserrador unlocked, #154).
	_plays += 1
	_intro.hide()
	_tale.hide()
	_title.show()
	_update_status()
	_focus_play.call_deferred()


func _on_ending_finished() -> void:
	# What R1 does with the real title menu: hide the ending, show the title.
	_plays += 1
	_sequence.hide()
	_title.show()
	_update_status()
	_focus_play.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if (_sequence.is_playing() or _intro.is_playing() or _tale.is_playing()) and event is InputEventKey and event.is_pressed():
		_world_keys += 1


func _update_status() -> void:
	if _plays == 0:
		_status.text = "Elige la secuencia final (noticia → montaje → créditos), la introducción o el cuento (Enter o Espacio adelantan)."
	else:
		_status.text = "Volviste al menú de título. Teclas que llegaron al mundo durante la cinemática: %d" % _world_keys
		if not _unlocked.is_empty():
			_status.text += ". Desbloqueado: El Aserrador"


func _focus_play() -> void:
	if is_instance_valid(_play_button) and _play_button.is_visible_in_tree():
		_play_button.grab_focus()
