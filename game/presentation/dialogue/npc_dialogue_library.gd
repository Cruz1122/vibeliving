extends RefCounted
## Picks the line for a visit or a player choice from an NPC dialogue bank.
##
## The bank is data handed in by the session; this script only reads it.


static func opening(bank: NpcDialogueBankData, visit: int) -> String:
	if bank == null or bank.npc_lines.is_empty():
		return ""
	return bank.npc_lines[posmod(visit, bank.npc_lines.size())]


static func reply(bank: NpcDialogueBankData, option_index: int) -> String:
	if bank == null or option_index < 0 or option_index >= bank.player_options.size():
		return ""
	return bank.player_options[option_index].npc_reply
