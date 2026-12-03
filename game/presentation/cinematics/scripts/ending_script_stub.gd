extends Resource
## STUB for playgrounds and tests only (descartable). The public scene never loads it.
## Mirrors the fields of EndingScriptData (game/core/schemas/narrative/ending_script_data.gd,
## PR #211 / #148, R5, not merged yet) WITHOUT depending on that class. The text below is
## a copy of game/content/narrative/ending_admiria_d2.tres from PR #211 (is_provisional = true).
## When #148 lands, R1 passes the real resource to EndingSequence.play_ending() and this
## stub can be deleted (or updated if the schema changed).

@export var id: StringName = &"ending_admiria_d2"
@export var news_headline: String = "Admiria destituye a su CEO tras una infidelidad; la burbuja de la inteligencia artificial se desploma"
@export var news_lines: PackedStringArray = PackedStringArray([
	"Última hora: la junta de Admiria destituyó a su CEO tras destaparse una infidelidad conyugal.",
	"Un chisme de alcoba bastó para desatar el pánico bursátil y reventar la burbuja de la IA.",
	"En cuestión de horas caen los servidores, cierran los agentes y toda la industria se apaga.",
])
@export var montage_lines: PackedStringArray = PackedStringArray([
	"En los tres pisos de tu empresa, las pantallas muestran el mismo error y nadie toca un teclado.",
	"Sin las herramientas de IA, ni tú ni tu equipo saben programar una sola línea a mano.",
	"Los clientes cuelgan, los contratos se esfuman y el edificio corporativo queda en silencio.",
	"Poco después, cambias el edificio de tres pisos por el delantal del D2 del barrio.",
	"Cobras el mercado donde antes comprabas café; al menos la caja registradora no pide prompts.",
])
@export var epilogue_location: String = "D2"
@export var credits_entries: Array[Dictionary] = [
	{
		"area": "Arquitectura, motor, contratos técnicos, CI y co-propiedad de diseño/contenido",
		"handle": "@Cruz1122",
		"role": "R1 — Líder técnico e integración",
	},
	{
		"area": "Reglas de dominio, estado del juego, APIs de sistemas y pruebas unitarias",
		"handle": "@joseDanielRestrepoOrozco",
		"role": "R2 — Ingeniería de jugabilidad",
	},
	{
		"area": "Escenas de entorno, modelos, materiales, iluminación y animación 3D",
		"handle": "@juanDiegoR63",
		"role": "R3 — Mundo 3D y arte técnico",
	},
	{
		"area": "Interfaces, retroalimentación visual, escenas de menú y minijuegos",
		"handle": "@GuzGuz0208",
		"role": "R4 — UI/UX y minijuegos",
	},
	{
		"area": "Diseño de juego, narrativa, balance, criterios de aceptación y pruebas",
		"handle": "@altamayo02",
		"role": "R5 — Diseño de juego, contenido y QA",
	},
]
@export_multiline var disclaimer: String = "Admiria, su CEO y los hechos de este final son completamente ficticios; no representan ni predicen nada sobre personas ni empresas reales."
@export var estimated_duration_seconds: int = 65
@export var is_provisional: bool = true


## Same data as a plain Dictionary (the other shape play_ending() accepts).
func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"news_headline": news_headline,
		"news_lines": news_lines,
		"montage_lines": montage_lines,
		"epilogue_location": epilogue_location,
		"credits_entries": credits_entries,
		"disclaimer": disclaimer,
		"estimated_duration_seconds": estimated_duration_seconds,
		"is_provisional": is_provisional,
	}
