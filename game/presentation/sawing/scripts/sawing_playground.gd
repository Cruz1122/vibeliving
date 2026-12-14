extends Control
## Playground for "El Aserrador": pick the meeting type (normal 3 x 8 s or recovery
## 5 x 5 s, GDD 1.1.0 Tabla 15), edit the phrases and seconds per phrase (what R1
## would get from R2) and run a meeting with placeholder lines (R5 writes the real
## ones). Logs every signal. Who wins is not the view's call: the playground plays R2
## with a "gana con" field and logs its verdict. It also plays R1 for the reactions:
## on reaction_requested it asks the #173 stub and sends the subtitle back with
## show_reaction(). Not used by sawing_minigame.tscn.
## Behind the minigame it shows the low-poly 3D meeting (sawing_meeting_backdrop.tscn,
## stand-in for R3's room and #173's characters): the room follows the meeting type,
## the figure speaking follows get_active_speaker() and the reactions play on them.
## The playground plays R1 for the models too: it loads the stand-in copies of R3's
## models (presentation/_models) and injects them with set_model_library(); in the game
## R1 injects R3's own from game/world.
## While a meeting runs the form hides so the whole screen is visible; F11 toggles
## fullscreen.

const MAX_LOG_LINES := 8
const ReactionStub = preload("res://game/presentation/sawing/scripts/sawing_reaction_stub.gd")
## Placeholder lines, not content. # PROVISIONAL (R5: meeting lines)
## The missing word is always a software word and the blurts are unrelated words;
## all in neutral Spanish, no regional words (team feedback of 1/12). The recovery
## bank keeps the GDD 1.1.0 examples (Tabla 16: «días» / «Mañana.», «IA»).
const PROJECT_LINES: Array[Dictionary] = [
	{"speaker": "Accionista · Inversiones Horizonte", "text": "Queremos que todo se guarde en la", "word": "nube", "blurt": "¡Carpeta local!", "failure_response": "¿En una carpeta local? Así no sobrevivimos ni un apagón."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Y cada vez que cambiemos un color, hagan un", "word": "deploy", "blurt": "¡Reinicio manual!", "failure_response": "¿Reiniciar a mano por un color? Eso no inspira confianza."},
	{"speaker": "Accionista · Inversiones Horizonte", "text": "Todo tiene que conectarse con nuestra", "word": "API", "blurt": "¡Hoja de cálculo!", "failure_response": "No vamos a conectar todo el negocio copiando celdas a mano."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Si algo se cae un viernes, lo arreglan con un", "word": "hotfix", "blurt": "¡Correo de disculpa!", "failure_response": "Un correo bonito no levanta el sistema un viernes por la tarde."},
	{"speaker": "Accionista · Inversiones Horizonte", "text": "La app tiene que verse bien en el teléfono, o sea", "word": "responsive", "blurt": "¡Con lupa!", "failure_response": "Nuestros clientes no van a abrir la app con lupa."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Mi sobrino dice que todo eso lo hace un", "word": "chatbot", "blurt": "¡Buzón de voz!", "failure_response": "Si quería un buzón de voz no contrataba desarrollo a medida."},
	{"speaker": "Accionista · Inversiones Horizonte", "text": "Los datos de los clientes se consultan con", "word": "SQL", "blurt": "¡Memoria fotográfica!", "failure_response": "No podemos auditar millones de filas fiándonos de la memoria."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Antes de pagar queremos ver un", "word": "prototipo", "blurt": "¡Boceto en servilleta!", "failure_response": "Con una servilleta no aprobamos el anticipo."},
	{"speaker": "Accionista · Inversiones Horizonte", "text": "Que el login también funcione con", "word": "Google", "blurt": "¡Carta firmada!", "failure_response": "Nadie va a enviar una carta cada vez que inicia sesión."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Si hay muchos usuarios, que el sistema", "word": "escale", "blurt": "¡Haga fila!", "failure_response": "Una sala de espera virtual no es escalar el servicio."},
	{"speaker": "Accionista · Inversiones Horizonte", "text": "Cada cambio debe quedar guardado en", "word": "git", "blurt": "¡Un archivo comprimido!", "failure_response": "¿Versiones en carpetas comprimidas? Qué peligro para el proyecto."},
	{"speaker": "Accionista · Fondo Buitre", "text": "Y que la página cargue rápido con un", "word": "caché", "blurt": "¡Café doble!", "failure_response": "El café despierta al equipo, pero no acelera el navegador."},
]
const DAILY_LINES: Array[Dictionary] = [
	{"speaker": "Empleado dormido", "text": "El botón de pagar no funciona porque hay un", "word": "bug", "blurt": "¡Botón decorativo!", "failure_response": "Si el botón de pago es decorativo no cobramos hoy."},
	{"speaker": "Empleada con café", "text": "Propongo partir el monolito en", "word": "microservicios", "blurt": "¡Carpetas sueltas!", "failure_response": "Renombrar carpetas no divide el monolito."},
	{"speaker": "Empleado dormido", "text": "Antes de lanzar deberíamos escribir más", "word": "tests", "blurt": "¡Excusas previas!", "failure_response": "Las excusas no atrapan errores antes de publicar."},
	{"speaker": "Empleada con café", "text": "Ayer se cayó el servidor por culpa del", "word": "backend", "blurt": "¡Aire acondicionado!", "failure_response": "El clima de la oficina no escribió esa consulta rota."},
	{"speaker": "Empleado dormido", "text": "Estoy esperando que me aprueben el", "word": "merge", "blurt": "¡Permiso de siesta!", "failure_response": "Primero cerramos la rama y luego descansamos."},
	{"speaker": "Empleada con café", "text": "Hay que revisar esa consulta, está lenta la", "word": "query", "blurt": "¡Silla giratoria!", "failure_response": "Cambiar de silla no va a optimizar la base de datos."},
	{"speaker": "Empleado dormido", "text": "No toquen producción sin pasar por", "word": "staging", "blurt": "¡Suerte pura!", "failure_response": "Cruzar los dedos no reemplaza un ambiente de pruebas."},
	{"speaker": "Empleada con café", "text": "El diseño nuevo ya está en", "word": "Figma", "blurt": "¡Mi imaginación!", "failure_response": "No podemos maquetar pantallas que solo existen en tu cabeza."},
	{"speaker": "Empleado dormido", "text": "Se me olvidó hacer el", "word": "commit", "blurt": "¡Almuerzo!", "failure_response": "Sin guardar los cambios perdemos toda la mañana."},
	{"speaker": "Empleada con café", "text": "Esa contraseña no puede quedar en el", "word": "código", "blurt": "¡Pizarrón público!", "failure_response": "Eso sería todavía peor que dejarla en el repositorio."},
]
const RECOVERY_LINES: Array[Dictionary] = [
	{"speaker": "Interlocutora comercial", "text": "El software estará listo dentro de cinco", "word": "días", "blurt": "Mañana.", "failure_response": "¿Mañana? Perfecto, entonces lo revisamos a primera hora."},
	{"speaker": "Interlocutora comercial", "text": "Lo que falta ya está casi todo en el", "word": "repositorio", "blurt": "¡Borrador mental!", "failure_response": "Con borradores mentales no cerramos un retraso."},
	{"speaker": "Interlocutora comercial", "text": "El retraso fue por un problema con el", "word": "servidor", "blurt": "¡Clima nublado!", "failure_response": "El pronóstico del tiempo no explica una entrega vencida."},
	{"speaker": "Interlocutora comercial", "text": "Para recuperar el tiempo vamos a automatizar las", "word": "pruebas", "blurt": "¡Disculpas!", "failure_response": "Queremos software estable, no disculpas automáticas."},
	{"speaker": "Interlocutora comercial", "text": "Esta semana le mostramos una", "word": "demo", "blurt": "¡Promesa verbal!", "failure_response": "Ya agotamos el cupo de promesas sin pantalla que enseñar."},
	{"speaker": "Interlocutora comercial", "text": "Creemos que por ahora no necesita un módulo de", "word": "IA", "blurt": "Sí, nosotros le metemos IA.", "failure_response": "Si insisten en agregar más alcance, el plazo se complica aún más."},
]
## Meeting types of the GDD 1.1.0 (Tabla 15): [label, context, bank, phrases, seconds
## per phrase, wins with]. The numbers are what R2 would send; the view only receives them.
const MEETING_TYPES: Array = [
	["Tomar proyecto · normal", &"project_meeting", PROJECT_LINES, 3, 8.0, 2],
	["Recuperación de retraso", &"project_meeting", RECOVERY_LINES, 5, 5.0, 3],
	["Daily · normal", &"daily", DAILY_LINES, 3, 8.0, 2],
]
## Authored presets filled by set_phrase_banks. Same tuple as MEETING_TYPES, but the
## bank is grouped by meeting_subcontext. Counts follow Tabla 15 (normal 3×8, win 2;
## recovery 5×5, win 3) plus the scope-change meeting, which uses the normal timing.
const AUTHORED_PRESETS: Array = [
	["Tomar proyecto · adquisición", &"project_meeting", &"acquisition", 3, 8.0, 2],
	["Recuperación de retraso", &"project_meeting", &"recovery", 5, 5.0, 3],
	["Cambio de alcance", &"project_meeting", &"scope_change", 3, 8.0, 2],
	["Daily · normal", &"daily", &"daily", 3, 8.0, 2],
]
## [node name, label, min, max, step, default]
const FIELDS: Array = [
	["Phrases", "Frases", 1.0, 12.0, 1.0, 3.0],
	["SecondsPerPhrase", "Segundos por frase", 1.0, 30.0, 0.5, 8.0],
	["WinsWith", "Gana con (R2)", 1.0, 12.0, 1.0, 2.0],
]
## Nodes of the form that hide while a meeting runs.
const FORM_NODES: PackedStringArray = ["Title", "Help", "Controls", "Buttons", "FormShade"]
## Stand-in copies of R3's models (presentation/_models/README.md): id -> folder.
const MODELS_DIR := "res://game/presentation/_models/"
const STAND_IN_MODELS: Dictionary = {
	&"office_chair": "furniture", &"oval_conference_table": "furniture", &"computer_desk": "furniture", &"coffee_table": "furniture",
	&"laptop": "products", &"monitor": "products",
	&"small_plant": "decor", &"tall_plant": "decor", &"desk_lamp": "decor", &"floor_lamp": "decor",
	&"three_story_luxury_building": "environment", &"two_story_house": "environment",
	&"two_tier_tv_stand": "furniture", &"pouf": "furniture",
	&"monitor_without_stand": "products", &"speedmin": "products", &"potato_chips": "products",
	&"sawyers_poster": "decor", &"robot_workflow_poster": "decor", &"restart_engineer_poster": "decor",
}

var _log_lines: PackedStringArray = []
var _count: int = 0
var _reactions: Node   # stand-in for #173
## Active presets. Starts as the placeholder MEETING_TYPES so the playground still
## opens alone; set_phrase_banks replaces this with the injected phrase bank.
var _meeting_types: Array = MEETING_TYPES

@onready var _game: Control = %SawingMinigame
@onready var _backdrop: Control = %MeetingBackdrop
@onready var _list: GridContainer = $Controls/List
@onready var _log: Label = %ResultLog


func _ready() -> void:
	_backdrop.set_model_library(load_stand_in_models())
	var kind_label := Label.new()
	kind_label.text = "Reunión"
	kind_label.add_theme_font_size_override(&"font_size", 20)
	_list.add_child(kind_label)
	var kind := OptionButton.new()
	kind.name = "MeetingType"
	for meeting_type in _meeting_types:
		kind.add_item(meeting_type[0])
	_list.add_child(kind)
	for field in FIELDS:
		var label := Label.new()
		label.text = field[1]
		label.add_theme_font_size_override(&"font_size", 20)
		_list.add_child(label)
		var spin := SpinBox.new()
		spin.name = field[0]
		spin.min_value = field[2]
		spin.max_value = field[3]
		spin.step = field[4]
		spin.value = field[5]
		spin.custom_minimum_size = Vector2(150, 0)
		_list.add_child(spin)
	kind.item_selected.connect(_apply_preset)
	_apply_preset(0)
	%Start.pressed.connect(start)
	%Cancel.pressed.connect(func() -> void: _game.cancel_meeting())
	_game.word_resolved.connect(_on_word)
	_game.meeting_finished.connect(_on_finished)
	_game.meeting_cancelled.connect(_on_cancelled)
	_reactions = ReactionStub.new()
	_reactions.name = "ReactionStub"
	add_child(_reactions)
	_game.reaction_requested.connect(_on_reaction_requested)


## Replaces the placeholder meeting lines with injected line banks grouped by
## subcontext (`&"acquisition"`, `&"recovery"`, `&"scope_change"`, `&"daily"`),
## each value an Array of `{speaker, text, word, blurt}` dictionaries built by R1.
## Safe before or after [method _ready]: keeps presentation free of `core`/`content`
## references (presentation_sawing.md invariant 5).
func set_phrase_banks(banks: Dictionary) -> void:
	if banks.is_empty():
		push_warning("SawingPlayground.set_phrase_banks: received an empty dictionary; keeping the current lines.")
		return
	var built: Array = []
	for spec in AUTHORED_PRESETS:
		built.append([
			spec[0],
			spec[1],
			_sanitize_lines(banks.get(spec[2], [])),
			spec[3],
			spec[4],
			spec[5],
		])
	_meeting_types = built
	if is_node_ready():
		_rebuild_meeting_type_options()


## Copies valid `{speaker, text, word, blurt}` entries from [param raw] into a typed array.
func _sanitize_lines(raw: Variant) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if not (raw is Array):
		return lines
	for item in raw:
		if item is Dictionary:
			lines.append(item)
	return lines


func _rebuild_meeting_type_options() -> void:
	if _list == null:
		return
	var kind := _list.get_node_or_null("MeetingType") as OptionButton
	if kind == null or _meeting_types.is_empty():
		return
	var was_connected := kind.item_selected.is_connected(_apply_preset)
	if was_connected:
		kind.item_selected.disconnect(_apply_preset)
	kind.clear()
	for meeting_type in _meeting_types:
		kind.add_item(String(meeting_type[0]))
	kind.select(0)
	if was_connected:
		kind.item_selected.connect(_apply_preset)
	_apply_preset(0)


## Starts a meeting of the chosen type with the form values. The active lines are
## shuffled differently every meeting; the view plays the first [code]Phrases[/code].
func start() -> void:
	_count += 1
	var selected: int = ($Controls/List/MeetingType as OptionButton).selected
	if selected < 0 or selected >= _meeting_types.size():
		selected = 0
	var meeting_type: Array = _meeting_types[selected]
	var context: StringName = meeting_type[1]
	var bank: Array[Dictionary] = meeting_type[2]
	var lines: Array = pick_lines(bank, bank.size(), _count)
	var phrases: int = int(_value("Phrases"))
	var seconds: float = _value("SecondsPerPhrase")
	_game.start_meeting(StringName("meeting_%d" % _count), context, lines, phrases, seconds)
	_backdrop.set_context(context)
	var people: PackedStringArray = _game.get_interlocutors()
	if not people.is_empty():
		people.remove_at(people.size() - 1)   # the player is last: it is the camera
	_backdrop.set_interlocutors(people)
	sync_backdrop()
	_log_line("start_meeting(&\"meeting_%d\", &\"%s\", %d frases, %.1f s)" % [_count, context, phrases, seconds])
	get_viewport().gui_release_focus()  # so Enter/space do not press the form buttons while typing
	_set_form_visible(not _game.is_running())


## What R1 does with R3's models, from the stand-in copies: id -> PackedScene.
static func load_stand_in_models() -> Dictionary:
	var out := MannequinCast.scenes(PackedStringArray(["exec_m1", "exec_m2", "exec_f1", "exec_f2", "employee_m1", "employee_m2", "employee_f1", "employee_f2"]))
	for id in STAND_IN_MODELS:
		var path: String = "%s%s/%s.glb" % [MODELS_DIR, STAND_IN_MODELS[id], id]
		var scene := load(path) as PackedScene
		if scene != null:
			out[id] = scene
	return out


## [param count] lines from [param bank] in a shuffled order that depends on [param seed].
static func pick_lines(bank: Array[Dictionary], count: int, seed: int) -> Array:
	var order: Array = bank.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	return order.slice(0, clampi(count, 1, order.size()))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F11:
		var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	sync_backdrop()


## What R1 does with the real characters: the figure speaking is the interlocutor
## the minigame highlights, and reduce_motion is shared.
func sync_backdrop() -> void:
	_backdrop.reduce_motion = _game.reduce_motion
	_backdrop.set_active_speaker(_game.get_active_speaker())


## Fills the form with the GDD values of meeting type [param index] and shows its room
## with the speakers of its bank.
func _apply_preset(index: int) -> void:
	if index < 0 or index >= _meeting_types.size():
		return
	var meeting_type: Array = _meeting_types[index]
	_backdrop.set_context(meeting_type[1])
	var people := PackedStringArray()
	for line in meeting_type[2]:
		if not people.has(line["speaker"]):
			people.append(line["speaker"])
	_backdrop.set_interlocutors(people)
	(_list.get_node("Phrases") as SpinBox).value = meeting_type[3]
	(_list.get_node("SecondsPerPhrase") as SpinBox).value = meeting_type[4]
	(_list.get_node("WinsWith") as SpinBox).value = meeting_type[5]


## What R2 would decide with the result. Only for the playground log (R2 stub).
static func verdict(hits: int, misses: int, wins_with: int) -> String:
	if misses == 0:
		return "victoria perfecta"
	return "victoria" if hits >= wins_with else "derrota"


func _set_form_visible(on: bool) -> void:
	for node_name in FORM_NODES:
		(get_node(node_name) as CanvasItem).visible = on


func _value(field: String) -> float:
	return (_list.get_node(field) as SpinBox).value


func _on_word(meeting_id: StringName, line_index: int, hit: bool) -> void:
	_log_line("word_resolved(&\"%s\", %d, %s)" % [meeting_id, line_index, hit])


## What R1 will do: play the reaction on the characters (#173) and send its subtitle.
func _on_reaction_requested(meeting_id: StringName, line_index: int, hit: bool) -> void:
	var reaction: StringName = _reactions.pick_reaction(hit)
	_reactions.play_reaction(reaction)
	_backdrop.play_reaction(reaction)
	_game.show_reaction(meeting_id, line_index, reaction, _reactions.reaction_text(reaction))
	_log_line("reaction_requested(%d) -> play_reaction(&\"%s\") (stub #173)" % [line_index, reaction])


func _on_finished(meeting_id: StringName, hits: int, misses: int) -> void:
	_log_line("meeting_finished(&\"%s\", %d, %d)" % [meeting_id, hits, misses])
	_log_line("R2 (stub, gana con %d): %s" % [int(_value("WinsWith")), verdict(hits, misses, int(_value("WinsWith")))])
	_set_form_visible(true)


func _on_cancelled(meeting_id: StringName, reason: StringName) -> void:
	_log_line("meeting_cancelled(&\"%s\", &\"%s\")" % [meeting_id, reason])
	_set_form_visible(true)


func _log_line(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
