extends RefCounted
## OQ-08 contacts in Mensajes (T-511): which clients Redactar lists and how a client
## answers the player's outreach. SessionFlow decides when to call these.

const DECLINE_TEXT := "Gracias, pero ahora no tengo nada para ti. Te escribo si sale algo."


## Lists every contact in Redactar (relationship = esteem) and takes off a listed
## client that stopped being one. [param client_name] maps a client id to its display
## name ("" for a client the content does not know, which is skipped).
static func sync(phone: Control, contracts: ContractsState, client_name: Callable) -> void:
	var relations: ClientRelations = contracts.get_clients()
	var listed: Dictionary = {}
	for entry: Dictionary in phone.get_clients():
		listed[entry["id"]] = entry
	for client_id: StringName in relations.get_client_ids():
		if relations.is_contact(client_id, contracts.get_delivered_count(client_id)):
			var display_name: String = client_name.call(client_id)
			var esteem: int = roundi(relations.get_esteem(client_id))
			var shown: Dictionary = listed.get(client_id, {})
			if not display_name.is_empty() and (shown.is_empty() or shown["relationship"] != esteem):
				phone.show_client(client_id, display_name, esteem, true)
		elif listed.has(client_id):
			phone.remove_client(client_id)


## Answers an outreach to [param client_id]: the offer the board rolls is registered
## (its pitch reaches the client's thread through the normal offer flow and ends the
## wait), otherwise the client declines in its thread. [param open_slots] is how many
## offers the supply rules allow now; with none the client declines without a roll.
static func answer(phone: Control, contracts: ContractsState, board: OfferBoard, client_id: StringName,
		day: int, open_slots: int, seed: int) -> void:
	var offer: Dictionary = board.answer_outreach(client_id, day, seed) if open_slots > 0 else {}
	if not offer.is_empty() and contracts.add_offer(offer):
		return
	var replies: int = phone.get_chat_messages().filter(func(message: Dictionary) -> bool:
		return String(message["id"]).begins_with("outreach_reply:%s:" % client_id)).size()
	phone.add_client_reply(StringName("outreach_reply:%s:%d" % [client_id, replies]), client_id, DECLINE_TEXT)
