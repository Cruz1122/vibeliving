extends Resource
## STUB for playgrounds and tests only (descartable). The public scene never loads it.
## Mirrors the fields of CinematicScriptData (game/core/schemas/narrative/cinematic_script_data.gd,
## PR #214 / #194, R5) WITHOUT depending on that class. The 15 subtitles retell «Que pase el
## aserrador» by Jesús del Corral (public domain; the user confirmed the permission for
## internal use) in short, simple Spanish, ~70 s in all (team decision, 6/12: the 35
## literal fragments of 165 s were far too long). One subtitle per beat of
## aserrador_cinematic.tscn (beat_shots), in this order.
## game/content/narrative/aserrador_story_script.tres (R5) must carry these same lines
## and estimated_duration_seconds = 70 for the scene's beats to match (presentation may
## not reference content).

@export var id: StringName = &"aserrador_story"
@export var title: String = "El cuento del aserrador"
@export var scene_code: StringName = &"S04"
@export var subtitles: PackedStringArray = PackedStringArray([
	"En una hacienda a orillas del río Cauca necesitábamos veinte tablas, y no había aserradores.",
	"Simón, el mayordomo, dijo: \"Yo se las asierro. Soy aserrador graduado\".",
	"Le pregunté cómo aprendió. En la guerra del 85 desertó con un indio de Boyacá.",
	"Anduvieron cuatro días por el monte, sin comer, hasta el río de la mina de Nus.",
	"Desde la otra orilla les gritaron: \"Aquí no se necesitan peones, solo aserradores\".",
	"Simón gritó: \"¡Yo soy aserrador!\". El indio, honrado, dijo: \"Yo apenas soy peón\".",
	"Y el de la tarabita gritó: \"¡Que pase el aserrador!\". Simón pasó; el indio se quedó.",
	"El Conde, dueño de la mina, aceptó pagarle doce reales diarios.",
	"Simón comió como nunca y esa noche les cantó guabinas al Conde y a su familia.",
	"Pasó los días marcando árboles, fumando tabaco y lavando su ropa en la quebrada.",
	"Hasta que tocó aserrar. \"¿Es usted de abajo o de arriba?\", le preguntó el compañero.",
	"Le cayó todo el aserrín encima y terminaron los dos en el suelo, golpeados.",
	"Entonces Simón le propuso: \"Enséñeme a aserrar y le doy dos reales diarios de mi sueldo\".",
	"Así duró un año como aserrador principal, y con esa plata compró casa y quince bueyes.",
	"¡Y aquel pobre indio de Boyacá se murió de hambre… sin llegar a ser aserrador!",
])
@export var estimated_duration_seconds: int = 70
@export_multiline var rights_note: String = "Subtítulos: versión breve y en lenguaje sencillo del cuento «Que pase el aserrador» de Jesús del Corral (escena S04, NAR-007), de dominio público; el usuario confirma el permiso para uso interno."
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
