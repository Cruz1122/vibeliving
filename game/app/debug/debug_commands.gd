class_name DebugCommands
extends RefCounted
## Standard battery of in-game debug commands wired to a [SessionFlow].
##
## To add ("ponchar") a new command, add a `reg.register(...)` call inside
## [method register_all] (or register your own module from another helper using
## the same `DebugCommandRegistry` contract).

const RunMilestones = preload("res://game/app/session/run_milestones.gd")

const VALID_STAGES: PackedStringArray = ["freelancer", "startup", "enterprise"]
const VITAL_NAMES: PackedStringArray = ["full", "dopamine", "sleep", "stress", "rumination"]
## Sleep and stress set by `psychosis on|off`. 0.95 passes both the old trigger (sleep
## >= 0.90) and the new one (sleep and stress >= 0.90); 0.50 passes neither.
const PSYCHOSIS_ON_LEVEL := 0.95
const PSYCHOSIS_OFF_LEVEL := 0.5
const AGENDA_OPEN_HOUR := 9
const MEETING_SLEEP_HOUR := 22
const TELEPORT_NAMES: PackedStringArray = [
	"home", "street", "d2", "ntronix", "startup", "startup_in", "enterprise", "enterprise_in",
]

var _console: DebugConsole
var _flow: Node
var _money_seq := 0
var _offer_seq := 0


static func register_all(console: DebugConsole, flow: Node) -> DebugCommands:
	var binder := DebugCommands.new(console, flow)
	binder._register_commands()
	return binder


func _init(console: DebugConsole, flow: Node) -> void:
	_console = console
	_flow = flow


func _register_commands() -> void:
	var reg := _console.registry

	# --- General ---
	reg.register(
		"help", "help [comando]",
		"Muestra la lista de comandos o el detalle de uno.",
		_cmd_help, PackedStringArray(["?"]), "general",
		func(_args: PackedStringArray) -> PackedStringArray: return reg.get_command_names(),
	)
	reg.register(
		"clear", "clear",
		"Limpia el historial visible de la consola.",
		_cmd_clear, PackedStringArray(["cls"]), "general",
	)
	reg.register(
		"status", "status",
		"Resumen del estado actual (fase, día, dinero, equipo, contratos, vitales).",
		_cmd_status, PackedStringArray(["info"]), "general",
	)
	reg.register(
		"play", "play",
		"Salta menú título / cinemática inicial directo al mundo jugable.",
		_cmd_play, PackedStringArray(["skip_intro", "start"]), "general",
	)
	reg.register(
		"aserrador", "aserrador",
		"Reproduce ya la cinemática del aserrador. Mantener Enter o Espacio la salta.",
		_cmd_aserrador, PackedStringArray(["cuento", "tale"]), "general",
	)

	# --- Economía ---
	reg.register(
		"money", "money <delta>",
		"Suma/resta dinero en lukas o palos (ej: 5000, -80, 5p, 1,5p).",
		_cmd_money, PackedStringArray(["lukas", "add_money", "plata"]), "economia",
		func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["500", "1p", "5p", "100p", "-100"]),
	)
	reg.register(
		"set_money", "set_money <monto>",
		"Fija el saldo exacto en lukas o palos (ej: 4999, 5p, -80).",
		_cmd_set_money, PackedStringArray(["balance"]), "economia",
		func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["0", "4999", "5p", "100p", "-80"]),
	)

	# --- Progresión ---
	reg.register(
		"stage", "stage <freelancer|startup|enterprise>",
		"Cambia directo a una fase y sincroniza puertas, ofertas y teléfono.",
		_cmd_stage, PackedStringArray(["phase", "fase"]), "progresion",
		func(_args: PackedStringArray) -> PackedStringArray: return VALID_STAGES,
	)

	# --- Ítems ---
	reg.register(
		"give", "give <item_id> [cantidad]",
		"Otorga ítems del catálogo por ID sin cobrar.",
		_cmd_give, PackedStringArray(["item", "add_item"]), "items",
		_complete_items,
	)
	reg.register(
		"items", "items [filtro]",
		"Lista los item_id disponibles, su precio y cuántos tienes.",
		_cmd_items, PackedStringArray(["catalog", "ls_items"]), "items",
	)

	# --- Tiempo ---
	reg.register(
		"day", "day [n]",
		"Avanza n días (por defecto 1) pasando por sleep() y liquidaciones.",
		_cmd_day, PackedStringArray(["next_day", "sleep"]), "tiempo",
	)
	reg.register(
		"hour", "hour [n]",
		"Avanza n horas de juego (por defecto 1) disparando trabajo y vitales.",
		_cmd_hour, PackedStringArray(["hours"]), "tiempo",
	)
	reg.register(
		"time", "time <HH>",
		"Avanza el reloj del día actual hasta la hora HH:00 (8..23 o 0..4).",
		_cmd_time, PackedStringArray(["set_hour"]), "tiempo",
	)
	reg.register(
		"meeting", "meeting",
		"Deja la reunión de mañana en Crews. Duerme, espera a las 09:00 y pulsa Atender.",
		_cmd_meeting, PackedStringArray(["reunion"]), "tiempo",
	)
	reg.register(
		"visit", "visit [now] [casa|startup|enterprise]",
		"Cita al cliente para las 09:00. Sale antes y camina desde la calle para llegar a esa hora. Hace falta mesa y una silla por persona.",
		_cmd_visit, PackedStringArray(["cliente"]), "tiempo",
		_complete_visit,
	)
	reg.register(
		"furnish", "furnish [startup|enterprise|all]",
		"Coloca una mesa de reuniones y dos sillas en la oficina. Sin argumento, en Startup y Enterprise. No toca la casa.",
		_cmd_furnish, PackedStringArray(["muebles"]), "tiempo",
		_complete_furnish,
	)

	# --- Empresa ---
	reg.register(
		"station", "station [startup|enterprise]",
		"Coloca una estación en el primer slot libre del edificio indicado.",
		_cmd_station, PackedStringArray(["add_station"]), "empresa",
		func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["startup", "enterprise"]),
	)
	reg.register(
		"hire", "hire [indice|candidate_id|list]",
		"Contrata un candidato del día (o lista candidatos con 'hire list').",
		_cmd_hire, PackedStringArray(["contratar"]), "empresa",
		_complete_candidates,
	)
	reg.register(
		"assign", "assign <employee_id|all> <contract_id|none>",
		"Asigna un empleado (o todos) a un contrato activo.",
		_cmd_assign, PackedStringArray(["asignar"]), "empresa",
		_complete_assign,
	)
	reg.register(
		"tool", "tool <station_id|all|computer> <1..4>",
		"Ajusta el nivel de herramienta IA (1..4) en una o todas las estaciones.",
		_cmd_tool, PackedStringArray(["herramienta"]), "empresa",
		_complete_tool,
	)
	reg.register(
		"distract", "distract <on|off|auto>",
		"Controla la distracción de empleados sin supervisión (on/off/auto).",
		_cmd_distract, PackedStringArray(), "empresa",
		func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["on", "off", "auto"]),
	)

	# --- Contratos ---
	reg.register(
		"contracts", "contracts",
		"Lista ofertas y contratos actuales con estado, progreso y pago.",
		_cmd_contracts, PackedStringArray(["ls_contracts"]), "contratos",
	)
	reg.register(
		"offer", "offer [contract_id]",
		"Agrega una oferta del catálogo (o genera ofertas del día actual).",
		_cmd_offer, PackedStringArray(["add_offer"]), "contratos",
		_complete_contract_templates,
	)
	reg.register(
		"accept", "accept <contract_id|first>",
		"Acepta una oferta disponible (o la primera con 'first').",
		_cmd_accept, PackedStringArray(), "contratos",
		_complete_offer_ids,
	)
	reg.register(
		"complete", "complete [contract_id|all]",
		"Completa al 100% un contrato activo (o todos) para dejarlo listo.",
		_cmd_complete, PackedStringArray(), "contratos",
		_complete_active_contracts,
	)
	reg.register(
		"deliver", "deliver [contract_id|all]",
		"Entrega uno o todos los contratos listos/tardíos y cobra el pago.",
		_cmd_deliver, PackedStringArray(), "contratos",
		_complete_ready_contracts,
	)

	# --- Jugador / Mundo ---
	reg.register(
		"vitals", "vitals <full|dopamine|sleep|stress|rumination> [0..100]",
		"Rellena barras en estado óptimo ('full') o fija una barra (0..100).",
		_cmd_vitals, PackedStringArray(["bars"]), "jugador",
		func(args: PackedStringArray) -> PackedStringArray:
			return VITAL_NAMES if args.size() <= 1 else PackedStringArray(["0", "50", "100"]),
	)
	reg.register(
		"psychosis", "psychosis [on|off]",
		"Fuerza la psicosis (sueño y estrés al 95 %) o la quita (al 50 %) al instante: alucinaciones sin párpados.",
		_cmd_psychosis, PackedStringArray(["psicosis"]), "jugador",
		func(_args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["on", "off"]),
	)
	reg.register(
		"tp", "tp <lugar|x y z>",
		"Teletransporta al jugador (home, street, d2, ntronix, startup, startup_in, enterprise, enterprise_in).",
		_cmd_tp, PackedStringArray(["teleport", "goto"]), "jugador",
		func(args: PackedStringArray) -> PackedStringArray:
			return TELEPORT_NAMES if args.size() <= 1 else PackedStringArray(),
	)
	reg.register(
		"room", "room [room_id|none]",
		"Muestra o fuerza la sala actual del jugador (distracción y audio).",
		_cmd_room, PackedStringArray(), "jugador",
	)


# --- General handlers ---


func _cmd_help(args: PackedStringArray) -> Dictionary:
	var topic := args[0] if not args.is_empty() else ""
	return DebugCommandRegistry.ok(_console.registry.format_help(topic))


func _cmd_clear(_args: PackedStringArray) -> Dictionary:
	_console.clear_log()
	return DebugCommandRegistry.ok("")


func _cmd_status(_args: PackedStringArray) -> Dictionary:
	var clock: GameClock = _flow.session.clock
	var vitals: VitalsState = _flow.app.get_player_vitals()
	var stations: Array[Dictionary] = _flow.company.get_stations()
	var employees: Array[Dictionary] = _flow.company.get_employees()
	var offers: int = _flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER).size()
	var active: int = _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size()
	var ready: int = _flow.contracts.get_ids_with_status(ContractsState.STATUS_READY).size()
	var delivered: int = _flow.contracts.get_ids_with_status(ContractsState.STATUS_DELIVERED).size()
	var lines := PackedStringArray([
		"Fase: %s | Día %d %02d:%02d%s" % [
			_flow.progression.get_stage(),
			clock.get_day(), clock.get_hour(), clock.get_minute(),
			" (BLOQUEADO)" if clock.is_locked() else "",
		],
		"Saldo: %s (%d lukas)" % [CurrencyFormat.format(_flow.economy.get_balance()), _flow.economy.get_balance()],
		"Sala actual: %s | Estaciones: %d | Empleados: %d" % [
			String(_flow.company.get_player_room()) if _flow.company.get_player_room() != &"" else "exterior",
			stations.size(), employees.size(),
		],
		"Contratos: %d ofertas · %d activos · %d listos · %d entregados" % [offers, active, ready, delivered],
		"Vitales: dopamina=%d%% · sueño=%d%% · estrés=%d%% · rumiación=%d%%" % [
			roundi(vitals.get_bar_value(&"dopamine") * 100.0),
			roundi(vitals.get_bar_value(&"sleep") * 100.0),
			roundi(vitals.get_bar_value(&"stress") * 100.0),
			roundi(vitals.get_bar_value(&"rumination") * 100.0),
		],
	])
	return DebugCommandRegistry.ok("\n".join(lines))


func _cmd_aserrador(_args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world) or _flow._view == _flow.View.TITLE:
		return DebugCommandRegistry.err("Entra al mundo primero (play).")
	if is_instance_valid(_flow._ending) or is_instance_valid(_flow._sawing):
		return DebugCommandRegistry.err("Hay otra secuencia en curso.")
	if is_instance_valid(_flow._creator):
		_flow._close_character_editor()
	if is_instance_valid(_flow._cinematic):
		_flow._finish_story(&"")
	_flow._play_story(
		RunMilestones.SCENE_ASERRADOR,
		_flow.ASERRADOR_SCRIPT,
		"AserradorCinematic",
		PackedStringArray(),
		_flow.ASERRADOR,
	)
	if not is_instance_valid(_flow._cinematic) or not _flow._cinematic.is_playing():
		return DebugCommandRegistry.err("No se pudo reproducir la cinemática del aserrador.")
	_console.close()
	return DebugCommandRegistry.ok("Cinemática del aserrador. Mantener Enter o Espacio la salta.")


func _cmd_play(_args: PackedStringArray) -> Dictionary:
	if _flow._view == _flow.View.TITLE:
		_flow._prepare_new()
		_flow._begin_play()
	if _flow._view == _flow.View.CINEMATIC:
		_flow._finish_story(&"")
	if _flow._view == _flow.View.PAUSE:
		_flow._resume()
	if _flow._view != _flow.View.WORLD and is_instance_valid(_flow._world):
		_flow._set_view(_flow.View.WORLD)
	if is_instance_valid(_flow._player):
		_flow._player.set_input_enabled(false)
	return DebugCommandRegistry.ok("En el mundo jugable (cierra la consola con '|').")


# --- Economía handlers ---


func _cmd_money(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: money <delta> (ej: money 5000, money 5p, money -80)")
	var parsed := DebugCommandRegistry.parse_lukas(args[0])
	if not bool(parsed["ok"]):
		return DebugCommandRegistry.err(String(parsed["error"]))
	var delta: int = int(parsed["value"])
	if delta == 0:
		return DebugCommandRegistry.ok("Saldo sin cambios: %s" % CurrencyFormat.format(_flow.economy.get_balance()))
	_apply_money_delta(delta)
	return DebugCommandRegistry.ok("Saldo: %s (%+d lukas)" % [
		CurrencyFormat.format(_flow.economy.get_balance()), delta,
	])


func _cmd_set_money(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: set_money <monto> (ej: set_money 4999, set_money 5p)")
	var parsed := DebugCommandRegistry.parse_lukas(args[0])
	if not bool(parsed["ok"]):
		return DebugCommandRegistry.err(String(parsed["error"]))
	var target: int = int(parsed["value"])
	var delta: int = target - int(_flow.economy.get_balance())
	if delta != 0:
		_apply_money_delta(delta)
	return DebugCommandRegistry.ok("Saldo fijado en %s (%d lukas)" % [
		CurrencyFormat.format(_flow.economy.get_balance()), _flow.economy.get_balance(),
	])


func _apply_money_delta(delta: int) -> void:
	_money_seq += 1
	var movement_id := StringName("debug_money_%d_%d" % [Time.get_ticks_usec(), _money_seq])
	if delta > 0:
		_flow.economy.credit(delta, movement_id)
	else:
		_flow.economy.charge_obligation(-delta, movement_id)
	if _flow._view == _flow.View.SHOP:
		_flow._refresh_shop()


# --- Progresión handlers ---


func _cmd_stage(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return DebugCommandRegistry.ok("Fase actual: %s. Uso: stage <freelancer|startup|enterprise>" % _flow.progression.get_stage())
	var raw := args[0].to_lower()
	var target := StringName(raw)
	if not CompanyProgression.STAGES.has(target):
		return DebugCommandRegistry.err("Fase inválida '%s'. Opciones: freelancer, startup, enterprise." % raw)
	var enterprise_day: int = int(_flow.session.clock.get_day()) if target == CompanyProgression.STAGE_ENTERPRISE else CompanyProgression.NO_DAY
	var applied: bool = _flow.progression.from_save({
		CompanyProgression.KEY_STAGE: target,
		CompanyProgression.KEY_ENTERPRISE_DAY: enterprise_day,
		CompanyProgression.KEY_ENDING_TRIGGERED: false,
	})
	if not applied:
		return DebugCommandRegistry.err("No se pudo cambiar a la fase '%s'." % raw)
	if _flow.progression.has_reached(CompanyProgression.STAGE_STARTUP):
		_flow._milestones.mark_scene(RunMilestones.SCENE_STARTUP)
	_flow._configure_stage()
	_flow._sync_doors()
	if _flow._view == _flow.View.SHOP:
		_flow._refresh_shop()
	return DebugCommandRegistry.ok("Fase cambiada a '%s' (puertas, ofertas y teléfono sincronizados)." % target)


# --- Ítems handlers ---


func _cmd_give(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: give <item_id> [cantidad] (usa 'items' para ver IDs)")
	var item_id := StringName(args[0].to_lower())
	var qty := 1
	if args.size() >= 2:
		var parsed := DebugCommandRegistry.parse_int(args[1])
		if not bool(parsed["ok"]) or int(parsed["value"]) <= 0:
			return DebugCommandRegistry.err("La cantidad debe ser un entero positivo.")
		qty = mini(int(parsed["value"]), 99)
	var added: int = _flow._inventory.grant(item_id, qty)
	if added == 0:
		return DebugCommandRegistry.err("Ítem desconocido: '%s'. Usa 'items' para ver el catálogo." % item_id)
	_flow._refresh_quick_inventory()
	_flow._sync_phone_appearance()
	_flow._sync_waste_console()
	if _flow._view == _flow.View.SHOP:
		_flow._refresh_shop()
	return DebugCommandRegistry.ok("Otorgado %dx '%s' (total poseído: %d)." % [
		added, item_id, _flow._inventory.count_owned(item_id),
	])


func _cmd_items(args: PackedStringArray) -> Dictionary:
	var needle := args[0].to_lower() if not args.is_empty() else ""
	var products: Array[Dictionary] = _flow._inventory.get_all_products(_flow.progression.get_stage())
	var lines := PackedStringArray(["Catálogo de ítems (give <id> [qty]):"])
	var shown := 0
	for p: Dictionary in products:
		var id_str := String(p["id"])
		var name_str := String(p["display_name"])
		var cat_str := String(p["category"])
		var shop_str := String(p["shop_id"])
		if not needle.is_empty():
			if not id_str.to_lower().contains(needle) \
					and not name_str.to_lower().contains(needle) \
					and not cat_str.to_lower().contains(needle) \
					and not shop_str.to_lower().contains(needle):
				continue
		lines.append("  %-24s %-24s %12s [%s · %s · %s] (tienes: %d)" % [
			id_str,
			name_str,
			CurrencyFormat.format(int(p["price"])),
			shop_str,
			cat_str,
			String(p["min_stage"]),
			int(p["owned"]),
		])
		shown += 1
	if shown == 0:
		return DebugCommandRegistry.err("Ningún ítem coincide con '%s'." % needle)
	return DebugCommandRegistry.ok("\n".join(lines))


# --- Tiempo handlers ---


func _cmd_day(args: PackedStringArray) -> Dictionary:
	if _flow._offers == null:
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play') para avanzar días.")
	var count := 1
	if not args.is_empty():
		var parsed := DebugCommandRegistry.parse_int(args[0])
		if not bool(parsed["ok"]) or int(parsed["value"]) <= 0:
			return DebugCommandRegistry.err("Uso: day [n] con n >= 1.")
		count = mini(int(parsed["value"]), 30)
	for _i: int in range(count):
		_flow.session.clock.sleep()
	_flow._refresh_clock()
	return DebugCommandRegistry.ok("Avanzado %d día(s) -> Día %d %02d:%02d | Saldo: %s" % [
		count, _flow.session.clock.get_day(), _flow.session.clock.get_hour(),
		_flow.session.clock.get_minute(), CurrencyFormat.format(_flow.economy.get_balance()),
	])


func _cmd_hour(args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play') para avanzar horas.")
	var count := 1
	if not args.is_empty():
		var parsed := DebugCommandRegistry.parse_int(args[0])
		if not bool(parsed["ok"]) or int(parsed["value"]) <= 0:
			return DebugCommandRegistry.err("Uso: hour [n] con n >= 1.")
		count = mini(int(parsed["value"]), GameClock.WAKING_HOURS)
	_flow.session.clock.advance(float(count) * GameClock.REAL_SECONDS_PER_GAME_HOUR)
	_flow._refresh_clock()
	return DebugCommandRegistry.ok("Reloj -> Día %d %02d:%02d%s" % [
		_flow.session.clock.get_day(), _flow.session.clock.get_hour(),
		_flow.session.clock.get_minute(),
		" (bloqueado: usa 'day' o duerme)" if _flow.session.clock.is_locked() else "",
	])


func _cmd_time(args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play').")
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: time <HH> (8..23 o 0..4)")
	var parsed := DebugCommandRegistry.parse_int(args[0])
	if not bool(parsed["ok"]):
		return DebugCommandRegistry.err(String(parsed["error"]))
	var target_hour := int(parsed["value"])
	if target_hour < 0 or target_hour >= 24 or (target_hour > GameClock.LOCK_HOUR and target_hour < GameClock.WAKE_HOUR):
		return DebugCommandRegistry.err("Hora fuera de jornada (válidas: 8..23 o 0..4).")
	var target_awake := (target_hour - GameClock.WAKE_HOUR + 24) % 24
	var current_awake: int = (int(_flow.session.clock.get_hour()) - GameClock.WAKE_HOUR + 24) % 24
	if target_awake < current_awake:
		return DebugCommandRegistry.err("Las %02d:00 ya pasaron hoy (son las %02d:%02d). Usa 'day' primero." % [
			target_hour, _flow.session.clock.get_hour(), _flow.session.clock.get_minute(),
		])
	var target_elapsed := float(target_awake) * GameClock.REAL_SECONDS_PER_GAME_HOUR
	var current_elapsed: float = float(_flow.session.clock.to_save()[GameClock.SAVE_KEY_ELAPSED])
	var delta := maxf(target_elapsed - current_elapsed, 0.0)
	if delta > 0.0:
		_flow.session.clock.advance(delta)
	_flow._refresh_clock()
	return DebugCommandRegistry.ok("Hora actual: Día %d %02d:%02d" % [
		_flow.session.clock.get_day(), _flow.session.clock.get_hour(), _flow.session.clock.get_minute(),
	])


func _complete_visit(_args: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(["now", "ya", "casa", "home", "startup", "enterprise"])


func _cmd_visit(args: PackedStringArray) -> Dictionary:
	var immediate := false
	var place := &""
	for token: String in args:
		var word := token.to_lower()
		if word == "now" or word == "ya":
			immediate = true
		elif word == "casa" or word == "home":
			place = &"home"
		elif word == "startup":
			place = &"startup"
		elif word == "enterprise":
			place = &"enterprise"
		else:
			return DebugCommandRegistry.err("Uso: visit [now] [casa|startup|enterprise]")
	var result: Dictionary = _flow.prepare_client_visit(immediate, place)
	if bool(result["ok"]):
		return DebugCommandRegistry.ok(String(result["output"]))
	return DebugCommandRegistry.err(String(result["output"]))


func _complete_furnish(_args: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(["startup", "enterprise", "all", "todos"])


func _cmd_furnish(args: PackedStringArray) -> Dictionary:
	var places: Array[StringName] = []
	if args.is_empty() or args[0].to_lower() == "all" or args[0].to_lower() == "todos":
		places = [&"startup", &"enterprise"]
	else:
		for token: String in args:
			var word := token.to_lower()
			if word == "casa" or word == "home":
				return DebugCommandRegistry.err("La casa no recibe la mesa de reuniones. Usa startup o enterprise.")
			elif word == "startup":
				places.append(&"startup")
			elif word == "enterprise":
				places.append(&"enterprise")
			else:
				return DebugCommandRegistry.err("Uso: furnish [startup|enterprise|all]")
	var result: Dictionary = _flow.furnish_meetings(places)
	if bool(result["ok"]):
		return DebugCommandRegistry.ok(String(result["output"]))
	return DebugCommandRegistry.err(String(result["output"]))


func _cmd_meeting(_args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play').")
	if _flow._view == _flow.View.MEETING or _flow._view == _flow.View.CINEMATIC:
		return DebugCommandRegistry.err("Ya hay una reunión o una cinemática en curso.")
	if _flow.progression.get_stage() == CompanyProgression.STAGE_FREELANCER:
		var promoted := _cmd_stage(PackedStringArray(["startup"]))
		if not bool(promoted["ok"]):
			return promoted
	if not _park_before_sleep():
		return DebugCommandRegistry.err("No se pudo dejar el reloj a las %02d:00." % MEETING_SLEEP_HOUR)
	var stage: StringName = _flow.progression.get_stage()
	var day: int = int(_flow.session.clock.get_day())
	var closed: bool = _flow.daily_meetings.from_save({
		"stage": stage,
		"generated_day": day,
		"expired_day": day,
		"meetings": [],
	})
	if not closed:
		return DebugCommandRegistry.err("No se pudo cerrar la agenda de hoy.")
	_flow._sync_daily_meetings()
	var contracted := _ensure_active_contract()
	if not bool(contracted["ok"]):
		return contracted
	var active: Array[StringName] = _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	var meeting_day: int = int(_flow.session.clock.get_day()) + 1
	_flow.daily_meetings.schedule_for_day(meeting_day)
	if _flow.daily_meetings.get_pending_meetings().is_empty():
		return DebugCommandRegistry.err("No se pudo anotar la reunión de mañana en la agenda.")
	_cmd_tp(PackedStringArray(["home"]))
	_flow._refresh_clock()
	return DebugCommandRegistry.ok(
		"Reunión de '%s' ya está en Crews, para mañana a las %02d:00. Duerme, espera a las %02d:00 y pulsa Atender." % [
			active[0], AGENDA_OPEN_HOUR, AGENDA_OPEN_HOUR,
		]
	)


## Puts the clock at the evening hour without walking through 09:00, so today
## does not publish and expire a meeting the player has not seen.
func _park_before_sleep() -> bool:
	var awake := MEETING_SLEEP_HOUR - GameClock.WAKE_HOUR
	var elapsed := float(awake) * GameClock.REAL_SECONDS_PER_GAME_HOUR
	var parked: bool = _flow.session.clock.from_save({
		GameClock.SAVE_KEY_DAY: int(_flow.session.clock.get_day()),
		GameClock.SAVE_KEY_ELAPSED: elapsed,
	})
	if parked:
		_flow._refresh_clock()
	return parked


func _ensure_active_contract() -> Dictionary:
	var active: Array[StringName] = _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	if not active.is_empty():
		return DebugCommandRegistry.ok("")
	var offers: Array[StringName] = _flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if offers.is_empty():
		var offered := _cmd_offer(PackedStringArray())
		if not bool(offered["ok"]):
			return offered
		offers = _flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if offers.is_empty():
		return DebugCommandRegistry.err("No hay un proyecto activo ni una oferta para agendar la reunión.")
	if not _accept_offer_quietly(offers[0]):
		return DebugCommandRegistry.err("No se pudo aceptar '%s' para agendar la reunión." % offers[0])
	return DebugCommandRegistry.ok("")


## Accepts without the acquisition meeting. That signal starts the first
## negotiation; this command has to reach the 09:00 agenda instead.
func _accept_offer_quietly(contract_id: StringName) -> bool:
	var handler := Callable(_flow, &"_on_meeting_requested")
	var linked: bool = _flow.contracts.meeting_requested.is_connected(handler)
	if linked:
		_flow.contracts.meeting_requested.disconnect(handler)
	var accepted: bool = _flow.contracts.accept(contract_id, _flow.session.clock.get_day())
	if linked:
		_flow.contracts.meeting_requested.connect(handler)
	return accepted


# --- Empresa handlers ---


func _cmd_station(args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play').")
	var building := args[0].to_lower() if not args.is_empty() else (
		"enterprise" if _flow.progression.get_stage() == CompanyProgression.STAGE_ENTERPRISE else "startup"
	)
	if building != "startup" and building != "enterprise":
		return DebugCommandRegistry.err("Edificio inválido '%s'. Usa 'startup' o 'enterprise'." % building)
	var prefix := building + "_"
	var placed_ids: Dictionary[StringName, bool] = {}
	for st: Dictionary in _flow.company.get_stations():
		placed_ids[st["id"]] = true
	var slot_keys: Array[StringName] = []
	for key: StringName in _flow._station_slots.keys():
		if String(key).begins_with(prefix) and not placed_ids.has(key):
			slot_keys.append(key)
	slot_keys.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	if slot_keys.is_empty():
		return DebugCommandRegistry.err("No quedan slots libres en '%s'." % building)
	var slot_id: StringName = slot_keys[0]
	var target: WorldInteractable = _flow._station_slots[slot_id]
	var room_id: StringName = target.get_meta(&"room_id")
	var comp_item: int = _flow._inventory.available_computer()
	if comp_item == 0:
		_flow._inventory.grant(&"computer_basic_laptop", 1)
		comp_item = _flow._inventory.available_computer()
	if not _flow.company.add_station(slot_id, room_id):
		return DebugCommandRegistry.err("No se pudo registrar la estación '%s'." % slot_id)
	_flow._inventory.install_computer(comp_item, slot_id)
	_flow._show_station(target)
	return DebugCommandRegistry.ok("Estación colocada en '%s' (sala '%s')." % [slot_id, room_id])


func _cmd_hire(args: PackedStringArray) -> Dictionary:
	var candidates: Array[Dictionary] = _flow.company.get_candidates()
	if candidates.is_empty():
		return DebugCommandRegistry.err("No hay candidatos disponibles hoy (requiere fase startup/enterprise).")
	if not args.is_empty() and args[0].to_lower() == "list":
		var lines := PackedStringArray(["Candidatos de hoy:"])
		for i: int in range(candidates.size()):
			var c: Dictionary = candidates[i]
			lines.append("  [%d] %s — %s (%s) · %s/día" % [
				i, c["id"], c["display_name"], c["level"], CurrencyFormat.format(int(c["salary"])),
			])
		return DebugCommandRegistry.ok("\n".join(lines))
	var chosen_id := &""
	if args.is_empty():
		chosen_id = candidates[0]["id"]
	else:
		var raw := args[0]
		if raw.is_valid_int():
			var idx := raw.to_int()
			if idx < 0 or idx >= candidates.size():
				return DebugCommandRegistry.err("Índice de candidato fuera de rango (0..%d)." % (candidates.size() - 1))
			chosen_id = candidates[idx]["id"]
		else:
			chosen_id = StringName(raw)
	var employee_id: StringName = _flow.company.hire(chosen_id)
	if employee_id == &"":
		return DebugCommandRegistry.err("No se pudo contratar '%s' (verifica que haya una estación libre)." % chosen_id)
	return DebugCommandRegistry.ok("Contratado '%s' (candidato '%s')." % [employee_id, chosen_id])


func _cmd_assign(args: PackedStringArray) -> Dictionary:
	if args.size() < 2:
		return DebugCommandRegistry.err("Uso: assign <employee_id|all> <contract_id|none>")
	var emp_arg := args[0].to_lower()
	var proj_arg := args[1]
	var project_id := &"" if proj_arg.to_lower() in ["none", "null", "-"] else StringName(proj_arg)
	var targets: Array[StringName] = []
	if emp_arg == "all":
		for emp: Dictionary in _flow.company.get_employees():
			targets.append(emp["id"])
		if targets.is_empty():
			return DebugCommandRegistry.err("No hay empleados contratados.")
	else:
		targets.append(StringName(args[0]))
	var assigned := 0
	for emp_id: StringName in targets:
		if _flow.company.assign(emp_id, project_id):
			assigned += 1
	if assigned == 0:
		return DebugCommandRegistry.err("No se pudo asignar (verifica employee_id y que el contrato esté activo).")
	return DebugCommandRegistry.ok("Asignado(s) %d empleado(s) -> '%s'." % [
		assigned, String(project_id) if project_id != &"" else "sin proyecto",
	])


func _cmd_tool(args: PackedStringArray) -> Dictionary:
	if args.size() < 2:
		return DebugCommandRegistry.err("Uso: tool <station_id|all|computer> <1..4>")
	var target_arg := args[0]
	var parsed := DebugCommandRegistry.parse_int(args[1])
	if not bool(parsed["ok"]):
		return DebugCommandRegistry.err(String(parsed["error"]))
	var tier := int(parsed["value"])
	if tier < 1 or tier >= CompanyState.TOOL_TIERS.size():
		return DebugCommandRegistry.err("El nivel de herramienta debe estar entre 1 y %d." % (CompanyState.TOOL_TIERS.size() - 1))
	var save_data: Dictionary = _flow.company.to_save()
	var stations: Dictionary = save_data["stations"]
	var updated := 0
	for id: StringName in stations.keys():
		if target_arg.to_lower() == "all" or id == StringName(target_arg):
			stations[id]["tier"] = tier
			stations[id]["renewal_day"] = int(save_data["day"]) + CompanyState.RENEWAL_DAYS
			updated += 1
	if updated == 0:
		return DebugCommandRegistry.err("Estación desconocida: '%s'." % target_arg)
	_flow.company.from_save(save_data)
	_flow.company.team_changed.emit()
	var tool_data: ToolTierData = CompanyState.TOOL_TIERS[tier]
	return DebugCommandRegistry.ok("Herramienta nivel %d (%s) aplicada a %d estación(es)." % [
		tier, tool_data.display_name, updated,
	])


func _cmd_distract(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: distract <on|off|auto>")
	match args[0].to_lower():
		"on":
			_flow.company.set_distraction_roll(func(_chance: float) -> bool: return true)
			return DebugCommandRegistry.ok("Distracción forzada: SIEMPRE (si no estás en la sala).")
		"off":
			_flow.company.set_distraction_roll(func(_chance: float) -> bool: return false)
			return DebugCommandRegistry.ok("Distracción forzada: NUNCA.")
		"auto":
			_flow.company.set_distraction_roll(Callable())
			return DebugCommandRegistry.ok("Distracción restaurada a RNG normal.")
		_:
			return DebugCommandRegistry.err("Valor inválido '%s'. Usa on, off o auto." % args[0])


# --- Contratos handlers ---


func _cmd_contracts(_args: PackedStringArray) -> Dictionary:
	var ids: Array[StringName] = _flow.contracts.get_contract_ids()
	if ids.is_empty():
		return DebugCommandRegistry.ok("No hay contratos registrados.")
	var lines := PackedStringArray(["Contratos:"])
	for id: StringName in ids:
		var status: StringName = _flow.contracts.get_status(id)
		var done: float = _flow.contracts.get_work_done(id)
		var req: float = _flow.contracts.get_work_required(id)
		var price: int = _flow.contracts.get_agreed_price(id)
		lines.append("  %-34s [%-9s] %.1f/%.1f · %s" % [
			String(id), String(status), done, req, CurrencyFormat.format(price),
		])
	return DebugCommandRegistry.ok("\n".join(lines))


func _cmd_offer(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		if _flow._offers == null:
			_flow._configure_stage()
		var rolled: Array = _flow._offers.roll_day(_flow.session.clock.get_day())
		var added := 0
		for def: Dictionary in rolled:
			if _flow.contracts.add_offer(def):
				added += 1
		if added == 0:
			var fallback := _first_unused_contract_def()
			if not fallback.is_empty() and _flow.contracts.add_offer(fallback):
				return DebugCommandRegistry.ok("Oferta añadida: '%s'." % fallback["id"])
			return DebugCommandRegistry.err("No se generaron ofertas nuevas (pasa un contract_id explícito).")
		return DebugCommandRegistry.ok("Generadas %d oferta(s) nuevas." % added)
	var template_id := StringName(args[0])
	var data: ContractData = _flow._content.get_contract(template_id)
	if data == null:
		return DebugCommandRegistry.err("Contrato desconocido en catálogo: '%s'." % template_id)
	var def: Dictionary = _flow._content.offer_definition(data)
	if _flow.contracts.get_status(def["id"]) != ContractsState.STATUS_NONE:
		_offer_seq += 1
		def["id"] = StringName("debug:%s:%d:%d" % [data.id, _flow.session.clock.get_day(), _offer_seq])
	if not _flow.contracts.add_offer(def):
		return DebugCommandRegistry.err("No se pudo registrar la oferta '%s'." % def["id"])
	return DebugCommandRegistry.ok("Oferta añadida: '%s' (%s)." % [
		def["id"], CurrencyFormat.format(int(def["agreed_price"])),
	])


func _first_unused_contract_def() -> Dictionary:
	for key: StringName in _flow._content._contracts.keys():
		var data: ContractData = _flow._content._contracts[key]
		var def: Dictionary = _flow._content.offer_definition(data)
		if _flow.contracts.get_status(def["id"]) == ContractsState.STATUS_NONE:
			return def
	return {}


func _cmd_accept(args: PackedStringArray) -> Dictionary:
	var offers: Array[StringName] = _flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if offers.is_empty():
		return DebugCommandRegistry.err("No hay ofertas pendientes (usa 'offer' para agregar una).")
	var target_id: StringName = offers[0] if (args.is_empty() or args[0].to_lower() == "first") else StringName(args[0])
	if not _flow.contracts.accept(target_id, _flow.session.clock.get_day()):
		return DebugCommandRegistry.err("No se pudo aceptar '%s'." % target_id)
	return DebugCommandRegistry.ok("Contrato aceptado: '%s'." % target_id)


func _cmd_complete(args: PackedStringArray) -> Dictionary:
	var targets: Array[StringName] = []
	if args.is_empty() or args[0].to_lower() == "all":
		targets = _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
		if targets.is_empty():
			return DebugCommandRegistry.err("No hay contratos activos para completar.")
	else:
		targets.append(StringName(args[0]))
	var completed := 0
	for id: StringName in targets:
		var rem: float = _flow.contracts.get_remaining_work(id)
		if rem > 0.0 and _flow.contracts.add_work(id, rem) > 0.0:
			completed += 1
	if completed == 0:
		return DebugCommandRegistry.err("No se completó ningún contrato (verifica que esté activo).")
	return DebugCommandRegistry.ok("Completado(s) %d contrato(s) -> listos para entregar." % completed)


func _cmd_deliver(args: PackedStringArray) -> Dictionary:
	var targets: Array[StringName] = []
	if args.is_empty() or args[0].to_lower() == "all":
		targets.append_array(_flow.contracts.get_ids_with_status(ContractsState.STATUS_READY))
		targets.append_array(_flow.contracts.get_ids_with_status(ContractsState.STATUS_LATE))
		if targets.is_empty():
			return DebugCommandRegistry.err("No hay contratos listos para entregar.")
	else:
		targets.append(StringName(args[0]))
	var delivered := 0
	for id: StringName in targets:
		if _flow.contracts.deliver(id, _flow.economy):
			_flow._phone.set_contract_state(id, _flow.contracts.get_status(id))
			delivered += 1
	if delivered == 0:
		return DebugCommandRegistry.err("No se pudo entregar el contrato (debe estar en estado ready o late).")
	return DebugCommandRegistry.ok("Entregado(s) %d contrato(s). Saldo: %s" % [
		delivered, CurrencyFormat.format(_flow.economy.get_balance()),
	])


# --- Jugador / Mundo handlers ---


func _cmd_vitals(args: PackedStringArray) -> Dictionary:
	var vitals: VitalsState = _flow.app.get_player_vitals()
	if args.is_empty() or args[0].to_lower() == "full":
		vitals.set_bar_value(&"dopamine", vitals.get_bar_capacity(&"dopamine"))
		vitals.set_bar_value(&"sleep", 0.0)
		vitals.set_bar_value(&"stress", 0.0)
		vitals.set_bar_value(&"rumination", 0.0)
		return DebugCommandRegistry.ok("Vitales restaurados al óptimo (dopamina=100%, sueño/estrés/rumiación=0%).")
	var bar_id := StringName(args[0].to_lower())
	if not VitalsState.BAR_IDS.has(bar_id):
		return DebugCommandRegistry.err("Barra inválida '%s'. Usa: full, dopamine, sleep, stress, rumination." % args[0])
	if args.size() < 2:
		return DebugCommandRegistry.ok("%s = %d%%" % [bar_id, roundi(vitals.get_bar_value(bar_id) * 100.0)])
	var parsed := DebugCommandRegistry.parse_float(args[1])
	if not bool(parsed["ok"]):
		return DebugCommandRegistry.err(String(parsed["error"]))
	var raw := float(parsed["value"])
	var normalized := raw / 100.0 if raw > 1.0 else raw
	vitals.set_bar_value(bar_id, clampf(normalized, 0.0, 1.0))
	return DebugCommandRegistry.ok("%s -> %d%%" % [bar_id, roundi(vitals.get_bar_value(bar_id) * 100.0)])


## Sets sleep and stress past the psychosis threshold in one command; WellbeingCycle
## reacts to both bar changes at once.
func _cmd_psychosis(args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play').")
	var vitals: VitalsState = _flow.app.get_player_vitals()
	if not args.is_empty():
		var mode := args[0].to_lower()
		if mode != "on" and mode != "off":
			return DebugCommandRegistry.err("Uso: psychosis [on|off].")
		var level := PSYCHOSIS_ON_LEVEL if mode == "on" else PSYCHOSIS_OFF_LEVEL
		vitals.set_bar_value(&"sleep", level)
		vitals.set_bar_value(&"stress", level)
		_flow._sync_psychosis()
	return DebugCommandRegistry.ok("Psicosis: %s (sueño %d%%, estrés %d%%)." % [
		"sí" if _flow._wellbeing.is_psychotic() else "no",
		roundi(vitals.get_bar_value(&"sleep") * 100.0),
		roundi(vitals.get_bar_value(&"stress") * 100.0),
	])


func _cmd_tp(args: PackedStringArray) -> Dictionary:
	if not is_instance_valid(_flow._player) or not is_instance_valid(_flow._world):
		return DebugCommandRegistry.err("Entra al mundo primero (o ejecuta 'play') para teletransportarte.")
	if args.is_empty():
		return DebugCommandRegistry.err("Uso: tp <%s | x y z>" % "|".join(TELEPORT_NAMES))
	if args.size() == 3:
		var px := DebugCommandRegistry.parse_float(args[0])
		var py := DebugCommandRegistry.parse_float(args[1])
		var pz := DebugCommandRegistry.parse_float(args[2])
		if not (bool(px["ok"]) and bool(py["ok"]) and bool(pz["ok"])):
			return DebugCommandRegistry.err("Coordenadas inválidas. Uso: tp <x> <y> <z>")
		var pos := Vector3(float(px["value"]), float(py["value"]), float(pz["value"]))
		_flow._player.global_position = pos
		_flow._player.velocity = Vector3.ZERO
		return DebugCommandRegistry.ok("Teletransportado a (%.1f, %.1f, %.1f)." % [pos.x, pos.y, pos.z])
	var dest := args[0].to_lower()
	var target_pos := _resolve_teleport_position(dest)
	if target_pos == Vector3.INF:
		return DebugCommandRegistry.err("Destino desconocido '%s'. Opciones: %s" % [dest, ", ".join(TELEPORT_NAMES)])
	_flow._player.global_position = target_pos
	_flow._player.velocity = Vector3.ZERO
	return DebugCommandRegistry.ok("Teletransportado a '%s' (%.1f, %.1f, %.1f)." % [
		dest, target_pos.x, target_pos.y, target_pos.z,
	])


func _resolve_teleport_position(dest: String) -> Vector3:
	var world: Node3D = _flow._world
	match dest:
		"home":
			var spawn := world.get_node_or_null(^"Spawn") as Node3D
			return spawn.global_position if spawn != null else Vector3(-22.0, 0.1, 11.0)
		"street":
			return Vector3(-10.0, 0.1, 0.0)
		"d2":
			var d2 := world.get_node_or_null(^"D2") as Node3D
			return Vector3(d2.global_position.x, 0.1, d2.global_position.z - 1.8) if d2 != null else Vector3(-9.0, 0.1, 5.2)
		"ntronix":
			var nt := world.get_node_or_null(^"Ntronix") as Node3D
			return Vector3(nt.global_position.x, 0.1, nt.global_position.z - 1.8) if nt != null else Vector3(5.0, 0.1, 5.2)
		"startup":
			var door := world.get_node_or_null(^"CompanyDoors/StartupDoor") as Node3D
			return Vector3(door.global_position.x, 0.1, door.global_position.z + 2.0) if door != null else Vector3(-19.0, 0.1, -5.0)
		"startup_in":
			var office := world.get_node_or_null(^"StartupOffice") as Node3D
			return Vector3(office.global_position.x, 0.1, office.global_position.z - 3.0) if office != null else Vector3(-19.0, 0.1, -10.0)
		"enterprise":
			var edoor := world.get_node_or_null(^"CompanyDoors/EnterpriseDoor") as Node3D
			return Vector3(edoor.global_position.x, 0.1, edoor.global_position.z + 2.0) if edoor != null else Vector3(3.0, 0.1, -5.0)
		"enterprise_in":
			var eoffice := world.get_node_or_null(^"EnterpriseOffice") as Node3D
			return Vector3(eoffice.global_position.x, 0.1, eoffice.global_position.z - 3.0) if eoffice != null else Vector3(3.0, 0.1, -10.0)
	return Vector3.INF


func _cmd_room(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		var current: StringName = _flow.company.get_player_room()
		return DebugCommandRegistry.ok("Sala actual: %s" % (String(current) if current != &"" else "exterior"))
	var raw := args[0]
	var room_id := &"" if raw.to_lower() in ["none", "null", "exterior", "-"] else StringName(raw)
	_flow._room = room_id
	_flow.company.set_player_room(room_id)
	return DebugCommandRegistry.ok("Sala forzada a: %s" % (String(room_id) if room_id != &"" else "exterior"))


# --- Autocomplete helpers ---


func _complete_items(args: PackedStringArray) -> PackedStringArray:
	if args.size() > 1:
		return PackedStringArray(["1", "2", "5"])
	var ids := PackedStringArray()
	for p: Dictionary in _flow._inventory.get_all_products():
		ids.append(String(p["id"]))
	return ids


func _complete_candidates(_args: PackedStringArray) -> PackedStringArray:
	var ids := PackedStringArray(["list"])
	for c: Dictionary in _flow.company.get_candidates():
		ids.append(String(c["id"]))
	return ids


func _complete_assign(args: PackedStringArray) -> PackedStringArray:
	if args.size() <= 1:
		var ids := PackedStringArray(["all"])
		for emp: Dictionary in _flow.company.get_employees():
			ids.append(String(emp["id"]))
		return ids
	var projects := PackedStringArray(["none"])
	for id: StringName in _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		projects.append(String(id))
	return projects


func _complete_tool(args: PackedStringArray) -> PackedStringArray:
	if args.size() <= 1:
		var ids := PackedStringArray(["all"])
		for st: Dictionary in _flow.company.get_stations():
			ids.append(String(st["id"]))
		return ids
	return PackedStringArray(["1", "2", "3", "4"])


func _complete_contract_templates(_args: PackedStringArray) -> PackedStringArray:
	var ids := PackedStringArray()
	for key: StringName in _flow._content._contracts.keys():
		ids.append(String(key))
	return ids


func _complete_offer_ids(_args: PackedStringArray) -> PackedStringArray:
	var ids := PackedStringArray(["first"])
	for id: StringName in _flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
		ids.append(String(id))
	return ids


func _complete_active_contracts(_args: PackedStringArray) -> PackedStringArray:
	var ids := PackedStringArray(["all"])
	for id: StringName in _flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		ids.append(String(id))
	return ids


func _complete_ready_contracts(_args: PackedStringArray) -> PackedStringArray:
	var ids := PackedStringArray(["all"])
	for id: StringName in _flow.contracts.get_ids_with_status(ContractsState.STATUS_READY):
		ids.append(String(id))
	for id: StringName in _flow.contracts.get_ids_with_status(ContractsState.STATUS_LATE):
		ids.append(String(id))
	return ids
