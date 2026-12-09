class_name NpcPlayerOptionData
extends Resource
## One answer the player can give, and the line the NPC replies with (ADR-0002).
##
## Author these only as sub-resources of an NpcDialogueBankData.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Spanish text of the player's choice.
@export var text: String = ""
## Spanish line the NPC says after the player picks this choice.
@export_multiline var npc_reply: String = ""
## New player choices after this reply. Empty means the conversation can close here.
@export var follow_up_options: Array[NpcPlayerOptionData] = []
