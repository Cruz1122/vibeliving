extends Control
## Composition root for the El Aserrador playground.
##
## Presentation must not reference `res://game/content/` or `res://game/core/`
## (docs/contracts/presentation_sawing.md invariant 5). This scene loads the
## authored phrase bank, maps each entry to plain line dictionaries grouped by
## subcontext, and injects them into the sawing playground.

const PLAYGROUND_SCENE: PackedScene = preload("res://game/presentation/sawing/sawing_playground.tscn")
const PHRASE_BANK: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")


func _ready() -> void:
	var playground: Control = PLAYGROUND_SCENE.instantiate()
	playground.name = "SawingPlayground"
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Before add_child, so the playground builds its meeting list from the bank.
	playground.set_phrase_banks(build_phrase_banks(PHRASE_BANK))
	add_child(playground)


## Groups authored phrases by `meeting_subcontext` as `{speaker, text, word, blurt}` dictionaries.
static func build_phrase_banks(bank: AserradorPhraseBankData) -> Dictionary:
	var grouped: Dictionary = {}
	if bank == null:
		return grouped
	for phrase: AserradorPhraseData in bank.phrases:
		if phrase == null:
			continue
		var subcontext: StringName = phrase.meeting_subcontext
		if not grouped.has(subcontext):
			grouped[subcontext] = []
		(grouped[subcontext] as Array).append({
			"speaker": phrase.speaker,
			"text": phrase.text,
			"word": phrase.keyword,
			"blurt": phrase.blurt,
			"failure_response": phrase.failure_response,
		})
	return grouped
