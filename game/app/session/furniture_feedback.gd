extends RefCounted
## Player-facing furniture feedback (T-313): which placed furniture is stored by holding
## interact, the hold hint, and the Spanish reason a placement preview is red.

## Holding interact on these never stores them (UX-D8): the bed is used by holding, and
## storing it by accident breaks the home. Computers are stored by holding (a tap opens
## them), so a desk with one on top can be cleared.
const HOLD_STORE_EXCLUDED: Array[StringName] = [
	&"cama_individual", &"cama_doble",
]
const HOLD_STORE_SECONDS := 0.8
const PLACEMENT_HINTS := {
	&"outside": "Fuera de la habitación: coloca solo dentro de Freelancer, Startup o Enterprise",
	&"collision": "Colisión: choca con otro objeto",
	&"wall": "Pared: apunta a una pared libre",
	&"floor": "Suelo: apunta a suelo plano, no encima de un mueble",
}


static func can_hold_to_store(product: StringName) -> bool:
	return product not in HOLD_STORE_EXCLUDED


## The hold gesture and its effect, e.g. "Mantén E · Guardar".
static func store_hint(interact_glyph: String) -> String:
	return "Mantén %s · Guardar" % interact_glyph


## Adds the store hint to a focus prompt; a prompt-less target shows only the hint.
static func with_store_hint(text: String, interact_glyph: String) -> String:
	var hint := store_hint(interact_glyph)
	return hint if text.is_empty() else "%s  |  %s" % [text, hint]


## Spanish reason for a red preview; [param reason] is a FurniturePlacement REASON_* value.
static func placement_hint(reason: StringName) -> String:
	return PLACEMENT_HINTS.get(reason, "Busca un espacio libre")
