extends Control
## Composition root for the El Aserrador playground.
##
## Presentation must not reference `res://game/content/`. This scene loads the
## authored phrase bank and injects it into the sawing playground.

const PLAYGROUND_SCENE: PackedScene = preload("res://game/presentation/sawing/sawing_playground.tscn")
const PHRASE_BANK: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")


func _ready() -> void:
	var playground: Control = PLAYGROUND_SCENE.instantiate()
	playground.name = "SawingPlayground"
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Before add_child, so the playground builds its meeting list from the bank.
	playground.set_phrase_bank(PHRASE_BANK)
	add_child(playground)
