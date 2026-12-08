class_name NpcDialogueCatalogData
extends Resource
## Every named NPC's dialogue bank, plus one bank for each sidewalk pedestrian.
##
## Author the instance at `game/content/characters/dialogue/npc_dialogue_catalog.tres`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

@export var banks: Array[NpcDialogueBankData] = []
@export var is_provisional: bool = true
