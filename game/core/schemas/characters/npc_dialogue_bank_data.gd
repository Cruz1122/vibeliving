class_name NpcDialogueBankData
extends Resource
## Lines one NPC can open with, plus the player's answer choices (ADR-0002).
##
## Author `.tres` instances under `game/content/characters/dialogue/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Same id the neighborhood cast stores as `character_id`.
@export var character_id: StringName = &""
## Name shown above the NPC's line.
@export var display_name: String = ""
## Opening lines. A visit shows one, then the next visit shows the next.
@export var npc_lines: PackedStringArray = PackedStringArray()
## Choices the player can answer with. Each one carries the NPC's reply.
@export var player_options: Array[NpcPlayerOptionData] = []
## Marks the lines as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
