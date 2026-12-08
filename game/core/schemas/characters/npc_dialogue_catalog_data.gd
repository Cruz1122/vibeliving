class_name NpcDialogueCatalogData
extends Resource
## Every named NPC's dialogue bank, plus one bank for each sidewalk pedestrian.
##
## Author the instance at `game/content/characters/dialogue/npc_dialogue_catalog.tres`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

@export var banks: Array[NpcDialogueBankData] = []
@export var is_provisional: bool = true


func bank_for(character_id: StringName) -> NpcDialogueBankData:
	for bank in banks:
		if bank.character_id == character_id:
			return bank
	return null
