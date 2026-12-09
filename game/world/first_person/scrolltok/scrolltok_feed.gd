extends VideoStreamPlayer

const CLIPS: Array[VideoStream] = [
	preload("res://game/world/first_person/scrolltok/sahur_echo.ogv"),
	preload("res://game/world/first_person/scrolltok/rap_cappuccino.ogv"),
	preload("res://game/world/first_person/scrolltok/meme_67_cartoon.ogv"),
	preload("res://game/world/first_person/scrolltok/meme_67_gesture.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_hades.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_laugh.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_meme.ogv"),
	preload("res://game/world/first_person/scrolltok/arabic_sing.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_01.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_02.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_03.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_04.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_05.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_06.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_07.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_08.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_09.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_10.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_11.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_12.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_13.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_14.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_15.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_16.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_17.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_18.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_19.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_20.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_21.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_22.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_23.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_24.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_25.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_26.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_27.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_28.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_29.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_30.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_31.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_32.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_33.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_34.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_35.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_36.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_37.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_38.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_39.ogv"),
	preload("res://game/world/first_person/scrolltok/tiktok_40.ogv"),
]
const SCREEN_SHADER := preload("res://game/world/first_person/scrolltok/phone_screen.gdshader")
const REPEAT_GAP := 10
const SHARED_POSTS := {
	"tiktok_01": ["@bufon_en_buffer", "Se me acabó el guion · #IdeasEnCola"],
	"tiktok_02": ["@mono_de_modem", "Grabado con una tostadora · #TostadoraHD"],
	"tiktok_03": ["@giro_de_pan", "El baile del router · #PasoSinSenal"],
	"tiktok_04": ["@pasillo_infinito", "Por la salida de atrás · #MapaPrestado"],
	"tiktok_05": ["@pixel_con_fiebre", "Se cortó el contexto · #CeroContextoHD"],
	"tiktok_06": ["@paloma_de_plomo", "Informe del aire · #AlaEnBeta"],
	"tiktok_07": ["@nube_desvelada", "Mensaje recibido a medias · #EcoDeBolsillo"],
	"tiktok_08": ["@chorro_de_bits", "Mi algoritmo del lunes · #ModoTorcido"],
	"tiktok_09": ["@pico_de_estatica", "Avistamiento sospechoso · #PajaroConLag"],
	"tiktok_10": ["@potro_en_pausa", "El galope de emergencia · #RelinchoEnRAM"],
	"tiktok_11": ["@wifi_de_la_abuela", "La reunión se salió de control · #FiestaEnModoAvion"],
	"tiktok_12": ["@casete_tostado", "El archivo que nadie pidió · #SubidoPorAccidente"],
	"tiktok_13": ["@duende_sin_senal", "Reporte de otro planeta · #SenalDelMicroondas"],
	"tiktok_14": ["@cocodrilo_de_cache", "Se escapó del servidor · #PantanoEnBuffer"],
	"tiktok_15": ["@zoologico_en_pausa", "El documental del turno de noche · #FaunaEnCache"],
	"tiktok_16": ["@antena_de_carton", "Se coló en la radio del vecino · #BandaDeRuido"],
	"tiktok_17": ["@duende_del_pasillo", "La cámara empezó a grabar sola · #PasilloSinPlan"],
	"tiktok_18": ["@paloma_con_mixer", "En directo desde el semáforo · #PicoEnEstereo"],
	"tiktok_19": ["@microchip_de_jabon", "La máquina recibió la instrucción al revés · #MontajeEnBeta"],
	"tiktok_20": ["@gato_desbrozador", "Hoy toca podar el jardín · #CespedEnBeta"],
	"tiktok_21": ["@paloma_de_cancha", "El fichaje llegó volando · #PartidoEnElCable"],
	"tiktok_22": ["@bicho_de_pasarela", "Grabado en el ensayo nocturno · #PasoMonstruoso"],
	"tiktok_23": ["@abuela_del_neon", "La pista abre después de cenar · #BailaEnPantuflas"],
	"tiktok_24": ["@muneco_del_congelador", "Parte meteorológico del balcón · #InviernoEnBuffer"],
	"tiktok_25": ["@michi_con_bufanda", "No me pagan por salir al frío · #MaullidoPolar"],
	"tiktok_26": ["@buho_del_pasillo", "Guardia nocturna sin novedades · #TurnoDePlumas"],
	"tiktok_27": ["@firulais_de_cinta", "El perro activó el eco · #LadridoEnBucle"],
	"tiktok_28": ["@duende_de_cobalto", "Coreografía para pasillos estrechos · #BaldosaAzul"],
	"tiktok_29": ["@gallina_del_buzon", "Comunicado oficial del corral · #PicoEnDirecto"],
	"tiktok_30": ["@vaca_con_subwoofer", "Prueba de sonido en el potrero · #MugidoEstereo"],
	"tiktok_31": ["@medialuna_en_orbita", "La panadería perdió la gravedad · #HojaldreGiratorio"],
	"tiktok_32": ["@antena_de_azotea", "Recibimos señal después del almuerzo · #PlatilloLocal"],
	"tiktok_33": ["@modem_con_hipo", "La traducción se quedó cargando · #BalbuceoDigital"],
	"tiktok_34": ["@raton_de_vinilo", "El roedor se adueñó de la pista · #BigotesAlRitmo"],
	"tiktok_35": ["@gato_sin_filtro", "Se le escapó la risa en directo · #BigotesEnVivo"],
	"tiktok_36": ["@chiqui_robot", "Se actualizó sin avisar · #VozDeLata"],
	"tiktok_37": ["@dino_del_casete", "Grabación del jurásico tardío · #ColaEnMovimiento"],
	"tiktok_38": ["@maiz_de_discoteca", "El maíz pidió otra canción · #GranoConRitmo"],
	"tiktok_39": ["@hongo_de_casete", "La ronda del bosque · #GiroDeSombrero"],
	"tiktok_40": ["@michi_del_megafono", "El vecino exigió explicaciones · #MaullidoOficial"],
}

var _screen: MeshInstance3D
var _screen_material := ShaderMaterial.new()
var _remaining: Array[VideoStream]
var _history: Array[VideoStream]
var _post_index := 0
var _scroll_step := 1
var _swapped := false


static func shared_streams() -> Array[VideoStream]:
	var streams: Array[VideoStream] = []
	for clip in CLIPS:
		if SHARED_POSTS.has(clip.resource_path.get_file().get_basename()):
			streams.append(clip)
	return streams


func _ready() -> void:
	finished.connect(_play_current)


func open_on(screen: MeshInstance3D) -> void:
	_screen = screen
	_screen_material.shader = SCREEN_SHADER
	_screen_material.set_shader_parameter("slide", 0.0)
	_screen.material_override = _screen_material
	if _history.is_empty():
		_history.append(_draw_next())
	_play_current()


func close_feed() -> void:
	stop()
	if is_instance_valid(_screen):
		_screen.material_override = null
	_screen = null


func begin_scroll(forward: bool) -> bool:
	if not forward and _post_index == 0:
		return false
	_scroll_step = 1 if forward else -1
	_swapped = false
	return true


func update_scroll(progress: float) -> void:
	if progress >= 0.5 and not _swapped:
		_post_index += _scroll_step
		if _post_index == _history.size():
			_history.append(_draw_next())
		_play_current()
		_swapped = true
	var slide := progress * 2.0 - (2.0 if _swapped else 0.0)
	_screen_material.set_shader_parameter("slide", slide * _scroll_step)


func _play_current() -> void:
	if not is_instance_valid(_screen):
		return
	stop()
	stream = _history[_post_index]
	play()
	_screen_material.set_shader_parameter("video_frame", get_video_texture())


func _draw_next() -> VideoStream:
	var recent := _history.slice(maxi(0, _history.size() - REPEAT_GAP))
	var previous_series := "" if recent.is_empty() else _series(recent.back())
	if _remaining.is_empty():
		_remaining = CLIPS.duplicate()
		_remaining.shuffle()
	# A clip skipped at the start of a round stays available for later in the round.
	var next_index := -1
	for index in range(_remaining.size() - 1, -1, -1):
		var candidate := _remaining[index]
		if recent.has(candidate):
			continue
		if _series(candidate) != previous_series:
			return _remaining.pop_at(index)
		if next_index < 0:
			next_index = index
	assert(next_index >= 0, "The shuffled feed needs more clips than its repeat gap.")
	return _remaining.pop_at(next_index)


func _series(clip: VideoStream) -> String:
	var name := clip.resource_path.get_file()
	return "meme_67" if name.begins_with("meme_67_") else name
