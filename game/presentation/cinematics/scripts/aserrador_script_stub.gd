extends Resource
## STUB for playgrounds and tests only (descartable). The public scene never loads it.
## Mirrors the fields of CinematicScriptData (game/core/schemas/narrative/cinematic_script_data.gd,
## PR #214 / #194, R5) WITHOUT depending on that class. The text below is a COPY of
## game/content/narrative/aserrador_story_script.tres (is_provisional = true): original
## words that tell only the motif, no text quoted from the tale (rights: #150, pending
## verification). R1 passes the real resource to StoryCinematic.play_cinematic(); keep
## this copy identical to it (presentation may not reference content, so no test can).

@export var id: StringName = &"aserrador_story"
@export var title: String = "El cuento del aserrador"
@export var scene_code: StringName = &"S04"
@export var subtitles: PackedStringArray = PackedStringArray([
	"Esa noche, agotado por las entregas, recordé\nuna vieja historia que me contaron de niño.",
	"Un hombre sin plata necesitaba trabajo urgente\ny se presentó a un taller donde buscaban oficio.",
	"El dueño preguntó si sabía manejar la sierra,\naunque él jamás había cortado un solo tablón.",
	"Sin titubear, respondió que dominaba el oficio\ny que nadie trabajaba la madera mejor que él.",
	"Con tanta seguridad convenció al dueño,\nque le dio el puesto y lo mandó directo al patio.",
	"Al tomar la herramienta no tenía idea del ritmo,\npero observó a los demás y siguió el compás.",
	"Con cada intento corrigió la postura y el pulso,\naprendiendo el oficio sobre la marcha.",
	"Cuando cayó la tarde ya trabajaba como experto:\nno había mentido del todo, solo se adelantó.",
	"Desperté entendiendo la lección para mis clientes:\nsi uno suena seguro, le abren la puerta.",
	"Hablar con propiedad en una reunión también es\nun oficio: primero se acepta y luego se aprende.",
])
@export var estimated_duration_seconds: int = 58
@export_multiline var rights_note: String = "Motivo inspirado en el cuento «Que pase el aserrador» de Jesús del Corral (escena S04, NAR-007), narrado íntegramente en palabras originales sin citar el texto fuente. Año de primera publicación y estado de derechos sin verificar (abierto según #150 y OQ-49 / REL-007); no publicar sin cierre del registro de derechos."
@export var is_provisional: bool = true


## Same data as a plain Dictionary (the other shape play_cinematic() accepts).
func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"scene_code": scene_code,
		"subtitles": subtitles,
		"estimated_duration_seconds": estimated_duration_seconds,
		"rights_note": rights_note,
		"is_provisional": is_provisional,
	}
