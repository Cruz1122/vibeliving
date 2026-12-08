extends RefCounted
## Looks up an NPC dialogue bank and picks the line for a visit or a player choice.
##
## The catalog is data. This script only reads it.

const CATALOG: NpcDialogueCatalogData = preload("res://game/content/characters/dialogue/npc_dialogue_catalog.tres")


static func bank_for(character_id: StringName) -> NpcDialogueBankData:
	for bank in CATALOG.banks:
		if bank.character_id == character_id:
			return bank
	return null


static func opening(bank: NpcDialogueBankData, visit: int) -> String:
	if bank == null or bank.npc_lines.is_empty():
		return ""
	return bank.npc_lines[posmod(visit, bank.npc_lines.size())]


static func reply(bank: NpcDialogueBankData, option_index: int) -> String:
	if bank == null or option_index < 0 or option_index >= bank.player_options.size():
		return ""
	return bank.player_options[option_index].npc_reply
