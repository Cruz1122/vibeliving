extends Node
## Stand-in for the reactions of #173 (R3, game/world/characters/, not merged yet):
## the 3D characters will expose `play_reaction(reaction_id)` with four reactions
## (awkward silence, looks, a question, carrying on indifferent).
##
## Only the El Aserrador playground and tests use it, as R1 would: on
## `reaction_requested` it picks a reaction, "plays" it and sends its subtitle back
## with `show_reaction()`. sawing_minigame.tscn never depends on it. Discard it when
## #173 lands. Which reaction follows which answer is not decided here: after a miss
## the stub just cycles, so two misses in a row differ (ASE-007); after a hit the
## people nod (a light reaction asked by the user for the 3D backdrop).

## Reaction ids as #173 lists them. # PROVISIONAL (R3/R5: final ids)
const REACTIONS: Array[StringName] = [&"awkward_silence", &"looks", &"question", &"indifferent"]
## Light reaction after a hit. # PROVISIONAL (R3/R5: hit reaction and its caption)
const HIT_REACTION: StringName = &"nod"
const HIT_CAPTION := "(Asienten)"
## What a question says, for the subtitle. Placeholder, not content. # PROVISIONAL (R5)
const QUESTIONS: PackedStringArray = ["¿Y eso qué significa?", "¿Perdón?", "¿Eso cuánto nos cuesta?"]

var _next: int = 0
var _last_played: StringName = &""


## Next reaction for an answer: a nod after a hit, the next of the four after a miss.
func pick_reaction(hit: bool) -> StringName:
	if hit:
		return HIT_REACTION
	var id: StringName = REACTIONS[_next % REACTIONS.size()]
	_next += 1
	return id


## What #173's characters will expose. The stub only remembers it.
func play_reaction(reaction_id: StringName) -> void:
	_last_played = reaction_id


func get_last_played() -> StringName:
	return _last_played


## Subtitle text for a reaction: words for a question, "" for the silent ones (the
## minigame captions those itself).
func reaction_text(reaction_id: StringName) -> String:
	if reaction_id == &"question":
		return QUESTIONS[(_next - 1) % QUESTIONS.size()]
	if reaction_id == HIT_REACTION:
		return HIT_CAPTION
	return ""
