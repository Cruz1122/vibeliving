extends Resource
## STUB for playgrounds and tests only (descartable). The public scene never loads it.
## Mirrors the fields of CinematicScriptData (game/core/schemas/narrative/cinematic_script_data.gd,
## PR #214 / #194, R5) WITHOUT depending on that class. The subtitles are LITERAL
## fragments, in the tale's order, of «Que pase el aserrador» by Jesús del Corral
## (public domain; the user confirmed the permission for internal use). Each line is
## one contiguous piece of the text: shortened only by choosing fragments, never
## rewritten. One subtitle per beat of aserrador_cinematic.tscn (beat_shots).
## game/content/narrative/aserrador_story_script.tres (R5) must carry these same
## lines for the scene's beats to match (presentation may not reference content).

@export var id: StringName = &"aserrador_story"
@export var title: String = "El cuento del aserrador"
@export var scene_code: StringName = &"S04"
@export var subtitles: PackedStringArray = PackedStringArray([
	"Entre Antioquia y Sopetrán, en las orillas del río Cauca, estaba yo fundando una hacienda.",
	"Me acompañaba, en calidad de mayordomo, Simón Pérez, que era todo un hombre",
	"necesitábamos veinte tablas para construir unas canales en la acequia y que no había aserradores en el contorno",
	"Esas se las asierro ya en estos días.",
	"¿Cómo?, le pregunté, ¿sabe usted aserrar?",
	"Divinamente; soy aserrador graduado, y tal vez el que ha ganado más alto jornal en ese oficio.",
	"En la guerra del 85 me reclutaron y me llevaban para la Costa, por los llanos de Ayapel, cuando resolví desertar, en compañía de un indio boyacense.",
	"Una noche en que estábamos ambos de centinelas las emplumamos por una cañada, sin dejarle saludes al general Mateus.",
	"Cuatro días anduvimos por entre bosques, sin comer y con los pies heridos por las espinas de las chontas",
	"Compadre, le grité, ¿cómo se llama esto aquí? ¿La mina de Nus está muy lejos?",
	"tengo orden de no pasar a nadie, porque no se necesitan peones. Lo único que hace falta son aserradores.",
	"Ya lo sabía, y por eso he venido: yo soy aserrador; eche la oroya para este lado.",
	"Yo no sé de eso; apenas soy peón.",
	"el encargado de manejar la tarabita echó el cajón para este lado del río, después de gritar: ¡Que pase el aserrador!",
	"Me despedí del pobre indio y pasé.",
	"Pues, señor Conde, yo no trabajo a menos de doce reales",
	"quédese y le pagaremos los doce reales. Váyase a los cuarteles de peones a que le den de comer y el lunes empieza trabajos.",
	"Entré a la cocina y me comí hasta las cáscaras de plátano.",
	"El perro de la cocina me veía con extrañeza",
	"A las siete de la noche me fui para la casa del Conde, el cual vivía con su mujer y dos hijos pequeños.",
	"Un peón me dio tabaco y me prestó un tiple. Llegué echando humo y cantando la guabina.",
	"Y les canté todas las trovas que sabía.",
	"Lo primero que debemos hacer es dedicarnos a señalar árboles de comino, en el monte, que estén bien rectos y bien gruesos",
	"Y en la orilla de éste me pasé el día, fumando tabaco y lavando la ropita que me traje del cuartel del general Mateus.",
	"Cuando ya teníamos marcados unos mil, empezamos a echarlos al suelo, ayudados por cinco peones.",
	"Póngale tres con veinte, que es lo mandado entre buenos aserradores.",
	"¿Es usted de abajo o de arriba?",
	"El chorro de aserrín se vino sobre mí y yo corcoveaba a lado y lado, sin saber cómo defenderme.",
	"cuando yo iba a decir tres, me fui de cabeza y caí sobre mi compañero.",
	"Patas arriba quedamos ambos; él con las narices reventadas y yo con dos dientes menos y un ojo que parecía una berenjena.",
	"enséñeme a aserrar. En pago de eso, le prometo darle todos los días, durante tres meses, dos reales, de los doce que yo gano.",
	"Y duré un año trabajando en la mina como aserrador principal, con doce reales diarios",
	"Y la casa que tengo en Sopetrán la compré con plata que traje de allá.",
	"Y los quince bueyes que tengo aquí, marcados con un serrucho, del aserrío salieron…",
	"¡Y aquel pobre indio de Boyacá se murió de hambre… sin llegar a ser aserrador!…",
])
@export var estimated_duration_seconds: int = 165
@export_multiline var rights_note: String = "Subtítulos: fragmentos literales del cuento «Que pase el aserrador» de Jesús del Corral (escena S04, NAR-007), de dominio público; el usuario confirma el permiso para uso interno."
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
