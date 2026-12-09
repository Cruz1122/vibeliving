extends Control
## Isolated test of «Crea tu personaje»: injects the stand-in rigs of
## game/presentation/_models/ (as R1 injects the real ones) and shows the signals.

const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")

@onready var _creator: Control = %CharacterCreator
@onready var _log: Label = %Log


func _ready() -> void:
	_creator.set_avatar_factory(MannequinCast.avatar_factory())
	# With the avatar factory the creator needs no models; an empty filter loads them all.
	if not _creator.get_model_ids().is_empty():
		_creator.set_model_library(ModelLibraryStub.load_all(_creator.get_model_ids()))
	_creator.look_confirmed.connect(func(look: Dictionary) -> void: _log.text = "look_confirmed(%s)" % look)
	_creator.back_requested.connect(func() -> void: _log.text = "back_requested()")
