extends RefCounted
## STUB: COPIA LITERAL de los textos del catálogo de R5
## (`game/content/tutorial/tutorial_catalog.tres`, PR #212, issue #195), copiada el 2/12.
## Solo la usan el playground y las pruebas de `presentation/tutorial/`.
## La escena pública NUNCA carga este archivo: recibe los textos por
## `TutorialHelp.set_help_texts()`. Cuando R1 inyecte el catálogo real
## (`catalog.steps + catalog.contextual_tips`), este stub se borra.
## No editar los textos aquí: se cambian en el catálogo de R5.

## Mismos campos que `TutorialStepData` (game/core/schemas/tutorial/, PR #212).
const ENTRIES: Array[Dictionary] = [
	{
		"step_index": 1, "id": &"step_01_movement_phone", "trigger_context": &"quick_access",
		"title": "Muévete y abre el teléfono",
		"body": "Muévete con WASD. Elige el teléfono en el acceso rápido (rueda o 1-5) y ábrelo con clic derecho.",
		"is_contextual_help": false,
	},
	{
		"step_index": 2, "id": &"step_02_linkedout_crews", "trigger_context": &"phone_home",
		"title": "Perfil en LinkedOut y Crews",
		"body": "Crea tu perfil en LinkedOut, aunque no dé encargos, y luego abre Crews para revisar tus mensajes.",
		"is_contextual_help": false,
	},
	{
		"step_index": 3, "id": &"step_03_contract_laptop", "trigger_context": &"laptop_vibecoding",
		"title": "Primer encargo en el portátil",
		"body": "Acepta el encargo, revisa requisitos y plazo, y pulsa Enter en el portátil dentro de la zona activa.",
		"is_contextual_help": false,
	},
	{
		"step_index": 4, "id": &"step_04_complete_deliver", "trigger_context": &"contract_delivery",
		"title": "Completa y entrega el panel",
		"body": "Llena el avance y entrega el encargo. El pago y la relación con el cliente dependen de tu calidad.",
		"is_contextual_help": false,
	},
	{
		"step_index": 5, "id": &"step_05_bars_shop_rest", "trigger_context": &"hud_bars",
		"title": "Barras, compras y descanso",
		"body": "Observa tus cuatro barras. Comprar o descansar altera tus indicadores y tiene coste de dinero o tiempo.",
		"is_contextual_help": false,
	},
	{
		"step_index": 6, "id": &"step_06_sleep_days", "trigger_context": &"bed",
		"title": "Cierra la jornada en la cama",
		"body": "Acércate a la cama y pulsa E para dormir. Dormir guarda tu avance diario y abre nuevas jornadas.",
		"is_contextual_help": false,
	},
	{
		"step_index": 7, "id": &"step_07_first_meeting", "trigger_context": &"el_aserrador",
		"title": "Primera reunión: El Aserrador",
		"body": "Teclea la palabra antes de que acabe el reloj. Cada frase lograda mejora una condición del contrato.",
		"is_contextual_help": false,
	},
	{
		"step_index": 8, "id": &"step_08_startup_hiring", "trigger_context": &"startup_office",
		"title": "Etapa Startup y equipo",
		"body": "Compra Startup, coloca un puesto de trabajo y contrata. Solo puedes asignar personal con puesto libre.",
		"is_contextual_help": false,
	},
	{
		"step_index": 9, "id": &"step_09_enterprise_policies", "trigger_context": &"enterprise_policies",
		"title": "Etapa Enterprise y políticas",
		"body": "Al adquirir Enterprise desbloqueas políticas y delegación para dirigir varios encargos desde tu oficina.",
		"is_contextual_help": false,
	},
	{
		"step_index": 0, "id": &"tip_world_interact", "trigger_context": &"world_interact",
		"title": "Interactuar en el entorno",
		"body": "Cuando aparezca el aviso en pantalla, pulsa E para usar puertas, mesas, cama, ducha o hablar con personas.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_quick_access_use", "trigger_context": &"quick_access_use",
		"title": "Acceso rápido y uso",
		"body": "Cambia de ranura con la rueda o teclas 1 a 5. Usa el objeto elegido con clic derecho o coloca muebles.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_pause_and_close", "trigger_context": &"pause_close",
		"title": "Cerrar pantallas y pausa",
		"body": "Pulsa Esc para cerrar ventanas o pausar al explorar. Recuerda: tu partida se guarda solo al dormir.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_bars_polarity", "trigger_context": &"hud_bars_detail",
		"title": "Lectura de las cuatro barras",
		"body": "Dopamina y Elucubración impulsan tu ritmo al subir; Sueño y Estrés penalizan tu rendimiento al llenarse.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_shower_elucubracion", "trigger_context": &"shower",
		"title": "Ducha y ciclo de Elucubración",
		"body": "Usar la ducha llena Elucubración y activa un impulso temporal. No se acumula hasta vaciarse la barra.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_leisure_time", "trigger_context": &"scrolltok_feed",
		"title": "Ocio y paso del reloj",
		"body": "Desplaza con la rueda en ScrollTok. Las actividades de ocio suben Dopamina y aceleran el reloj del día.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_contracts_balance", "trigger_context": &"contracts_view",
		"title": "Encargos y saldo",
		"body": "Revisa plazo, pago y dificultad antes de aceptar un encargo. El signo menos marca saldo en deuda.",
		"is_contextual_help": true,
	},
	{
		"step_index": 0, "id": &"tip_team_supervision", "trigger_context": &"personnel_view",
		"title": "Supervisión y personal",
		"body": "Asigna empleados a encargos desde la oficina. Supervisar sus puestos mejora el ritmo pero ocupa tu tiempo.",
		"is_contextual_help": true,
	},
]


## Copia de los textos lista para `TutorialHelp.set_help_texts()`.
static func entries() -> Array:
	return ENTRIES.duplicate(true)
