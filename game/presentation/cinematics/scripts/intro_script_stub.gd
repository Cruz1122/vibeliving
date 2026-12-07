extends Resource
## STUB for playgrounds and tests only (descartable). The public scene never loads it.
## Mirrors the fields of CinematicScriptData (game/core/schemas/narrative/cinematic_script_data.gd,
## PR #214 / #194, R5, not merged yet) WITHOUT depending on that class. The text below is
## a COPY of game/content/narrative/intro_script.tres from PR #214 (is_provisional = true).
## When #194 lands, R1 passes the real resource to StoryCinematic.play_cinematic() and this
## stub can be deleted (or updated if the text changed).
## Lines 1, 2, 3, 5 and 9 differ from PR #214 (Camilo, 2/12): he is a brand-new
## graduate a few months into his FIRST job, broke and exploited. R5 should copy
## them into intro_script.tres.

@export var id: StringName = &"intro_resignation"
@export var title: String = "Introducción: la renuncia"
@export var scene_code: StringName = &"S01"
@export var subtitles: PackedStringArray = PackedStringArray([
	"Recién graduado de Ingeniería de Sistemas, veinteañero,\ny con tres meses de experiencia laboral: mi primer empleo.",
	"En BuroSoft llamaban familia a la explotación laboral:\nhoras extras sin pago y un sueldo de recién graduado.",
	"Exjefe: «Aquí somos familia y agradezca la oportunidad.\nEl reporte es para ayer; nada de desconectarse del chat».",
	"Cinco años estudiando algoritmos para terminar\npidiéndole cada solución a una herramienta de IA.",
	"Tres meses aquí y ya casi ni programo sin IA,\npero igual sostengo toda la operación del piso.",
	"Exjefe: «Excelente entrega. Como premio,\nte asigné tres clientes más para el lunes».",
	"Hasta aquí llegué. Si voy a vivir pegado a la IA,\nal menos que las ganancias sean mías.",
	"Protagonista: «Renuncio. Quédese con su oficina,\nsus reuniones eternas y su título de familia».",
	"Salí sin liquidación ni ahorros, fiando una suscripción de IA\ny dependiendo de esa tecnología para arrancar.",
	"Ahora estoy en mi casa con ochenta lukas en rojo,\nmi computador y la promesa de ser mi propio jefe.",
])
@export var estimated_duration_seconds: int = 60
@export_multiline var rights_note: String = "Guion original creado para VibeLiving (escena S01, NAR-004/NAR-015/NAR-016). Empresa y personajes estrictamente ficticios; sin personas ni marcas reales. Provisional hasta firma de R5."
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
