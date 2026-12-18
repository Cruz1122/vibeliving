extends Node

const StartupTrace := preload("res://game/core/startup_trace.gd")
const SHOWER_REFUSED_USED := "Ya te bañaste: duerme para otra ducha"
const SHOWER_REFUSED_BUFF := "Ya estás elucubrando: la ducha no suma nada ahora"
const InputBindings = preload("res://game/core/settings/input_bindings.gd")
const ControlsRemap = preload("res://game/presentation/menus/scripts/controls_remap.gd")
const OPTIONS_MENU := preload("res://game/presentation/menus/scripts/options_menu.gd")
const SUBTITLE_BAR := preload("res://game/presentation/audio/subtitle_bar.tscn")
const COMPUTER_SCREEN_SCRIPT := preload("res://game/presentation/computer/scripts/computer_screen.gd")
const OFFICE_ACTIONS := preload("res://game/presentation/office/scripts/office_actions.gd")
const OFFICE_LAPTOP_DISPLAY := preload("res://game/app/session/office_laptop_display.gd")
## Emitted when the player switches between keyboard/mouse and a gamepad, so the
## on-screen prompts show the buttons of the device in use (user, 7/12).
signal input_device_changed(using_pad: bool)
## The active view changed (values of [enum View]). The mission manager uses it
## to read phone/inventory/computer/meeting facts without touching private state.
signal view_changed(view: int)
const TeamBinding = preload("res://game/app/session/team_binding.gd")
const OfficeLayout = preload("res://game/app/session/office_layout.gd")
const OfficeWorker = preload("res://game/app/session/office_worker.gd")
const OfficeScrolltok = preload("res://game/app/session/office_scrolltok.gd")
const OFFICE_ASSIGN_HOLD := 0.65
## Shown whenever a Crews action is refused because the connectivity event is on.
const CREWS_DOWN_TEXT := "Crews no responde ahora. Vuelve a intentarlo en un rato."
## Horizontal metres at which a distracted employee notices the boss (EMP-016).
const OFFICE_STARTLE_RADIUS := 3.0
## Busts reused by the desk nameplate and the employee menu. Index follows employee_N.
const OFFICE_LOOKS: Array[Dictionary] = [
	{"sex": "female", "top": 2, "bottom": 1, "hair": 1, "glasses": 2, "skin": 2},
	{"sex": "male", "top": 2, "bottom": 4, "hair": 1, "glasses": 0, "skin": 3},
	{"sex": "female", "top": 1, "bottom": 3, "hair": 4, "glasses": 0, "skin": 4},
	{"sex": "male", "top": 5, "bottom": 6, "hair": 2, "glasses": 1, "skin": 1},
]
const RunMilestones = preload("res://game/app/session/run_milestones.gd")
const SessionContent = preload("res://game/app/session/session_content.gd")
const CinematicModels = preload("res://game/app/session/cinematic_models.gd")
## Where the creator's character stands in the playtest house (house-local): in
## the free floor between the desk and the entrance, turned so the creator's
## camera (~4.9 m in front, slightly right) stays inside, near the back-left corner.
const HOME_PREVIEW_STAND := Transform3D(Basis(Vector3.UP, -2.30), Vector3(1.85, 0.115, -0.05))
const MISSION_TRACKER := preload("res://game/presentation/missions/mission_tracker.tscn")
const OBJECTIVE_MARKER := preload("res://game/presentation/missions/scripts/objective_marker.gd")
const TITLE := preload("res://game/presentation/menus/title_menu.tscn")
const CONTENT_WARNING := preload("res://game/presentation/menus/content_warning.tscn")
const PAUSE := preload("res://game/presentation/menus/pause_menu.tscn")
const LOADING := preload("res://game/presentation/menus/loading_screen.tscn")
const SHOP_TUTORIAL_MISSION: StringName = &"m03_basic_consumerism"
const OFFER_TUTORIAL_MISSION: StringName = &"m06_boss_does_not_love_you"
const SHOP_TUTORIAL_MESSAGE := "Disponible al terminar el tutorial"
const PHONE := preload("res://game/presentation/phone/phone.tscn")
const COMPUTER := preload("res://game/presentation/computer/computer_screen.tscn")
const STATION := preload("res://game/world/placement/office_station.tscn")
const STATION_LAPTOPS := {
	&"computer_basic_laptop": preload("res://game/world/environment/playtest_assets/laptop.glb"),
	&"computer_desktop": preload("res://game/world/environment/playtest_assets/laptop_tier2.glb"),
	&"computer_workstation": preload("res://game/world/environment/playtest_assets/laptop_tier3.glb"),
	&"computer_high_end_tower": preload("res://game/world/environment/playtest_assets/laptop_tier4_behemoth.glb"),
}
const SCREEN_PRODUCTS: Array[StringName] = [&"televisor", &"monitor"]
const SCREEN_WALLPAPER := preload("res://game/presentation/computer/assets/screen_wallpaper.gdshader")
const SCREEN_IMAGES: Array[Texture2D] = [null,
	preload("res://game/presentation/computer/assets/dashboard_wallpaper.svg"),
	preload("res://game/world/environment/playtest_assets/token_guard_poster_token_guard_poster.png"),
	preload("res://game/presentation/computer/assets/d2_wallpaper.svg")]
const SCREEN_NAMES: Array[String] = ["Apagada", "Dashboard IA", "Token Quota Protected", "D2"]
const SLEEP_FADE_IN := 0.65
const SLEEP_HOLD := 0.35
const SLEEP_FADE_OUT := 0.80
const PURCHASE_ERROR_COLOR := Color(0.941, 0.227, 0.227)
const PLAYER := preload("res://game/app/player/fps_controller.tscn")
const VIEWMODEL := preload("res://game/world/first_person/viewmodel.tscn")
const VIEWMODEL_SCRIPT := preload("res://game/world/first_person/viewmodel.gd")
const SUN_GLARE := preload("res://game/presentation/hud/sun_glare.tscn")
const PsychosisHallucinations := preload("res://game/presentation/hud/psychosis_hallucinations.gd")
const WASTE_SCREEN := preload("res://game/presentation/hud/waste_station_screen.tscn")
const WASTE_MODEL := preload("res://game/presentation/_models/products/waste_station.glb")
const ScreenPointer := preload("res://game/app/session/screen_pointer.gd")
const SCROLLTOK_MEDIA := preload("res://game/world/first_person/scrolltok/scrolltok_feed.gd")
const PROMPT := preload("res://game/presentation/interaction/interaction_prompt.tscn")
const NpcTalkPanelScript := preload("res://game/presentation/dialogue/npc_talk_panel.gd")
const ClientVisits := preload("res://game/app/session/client_visits.gd")
const StreetClient := preload("res://game/app/session/street_client.gd")
const MeetingFurniture := preload("res://game/app/session/meeting_furniture.gd")
const PolicyLog := preload("res://game/app/session/policy_log.gd")
const ClientContacts := preload("res://game/app/session/client_contacts.gd")
const ContractMessages := preload("res://game/app/session/contract_messages.gd")
const NPC_DIALOGUE: NpcDialogueCatalogData = preload("res://game/content/characters/dialogue/npc_dialogue_catalog.tres")
const PromptLabel := preload("res://game/presentation/interaction/scripts/interaction_prompt.gd")
const SHOP := preload("res://game/presentation/shop/sell_panel.tscn")
const INVENTORY_UI := preload("res://game/presentation/inventory/inventory.tscn")
const PRODUCT_MODELS := "res://game/presentation/_models/products/"
const LaptopRgb := preload("res://game/world/visuals/laptop_rgb.gd")
const FURNITURE_PLACEMENT := preload("res://game/world/placement/furniture_placement.gd")
const FurnitureFeedback := preload("res://game/app/session/furniture_feedback.gd")
const AUDIO := preload("res://game/presentation/audio/audio_director.tscn")
const INTRO := preload("res://game/presentation/cinematics/intro_cinematic.tscn")
# «Crea tu personaje» (R4): a new game picks the protagonist's sex and hair before S01.
const CHARACTER_CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")
const MANNEQUIN_AVATAR := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FaceMood := preload("res://game/world/characters/mannequins/face_mood.gd")
const INTRO_SCRIPT := preload("res://game/content/narrative/intro_script.tres")
const ASERRADOR_SCRIPT := preload("res://game/content/narrative/aserrador_story_script.tres")
# S04 has its own cinematic (#184): «Que pase el aserrador» with its own sets.
const ASERRADOR := preload("res://game/presentation/cinematics/aserrador_cinematic.tscn")
const SAWING := preload("res://game/presentation/sawing/sawing_minigame.tscn")
const ENDING := preload("res://game/presentation/cinematics/ending_sequence.tscn")
const ENDING_SCRIPT := preload("res://game/content/narrative/ending_admiria_d2.tres")
## What each save space shows on the title for its file's state.
const SLOT_SUMMARIES := {
	SaveService.Status.NO_SAVE: "Vacío",
	SaveService.Status.READY: "Partida guardada",
	SaveService.Status.FINISHED: "Partida terminada",
	SaveService.Status.CORRUPT: "Archivo dañado",
	SaveService.Status.INCOMPATIBLE: "Otra versión",
}
## Where the intro hands over (house-local, model_playtest_map.starting_furniture()): the
## desk chair and the middle of the laptop screen; the view holds on the screen from the
## seated eyes, rises to the room, then the player stands up.
const START_DESK_CHAIR := Vector3(1.62, 0.115, -1.42)
const START_LAPTOP_SCREEN := Vector3(2.47, 1.0, -1.42)
const START_HOLD_SECONDS := 1.0
const START_BACK_SECONDS := 0.9
const START_RISE_SECONDS := 0.7
const EVENTS_CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")
## _consume_portion result: the consumable's effect is full, nothing was spent.
const PORTION_REFUSED := -2
const SCROLLTOK_FOCUS_SECONDS := 16.0
const SCROLLTOK_RELEASE_SECONDS := 0.35

enum View { TITLE, CINEMATIC, WORLD, PHONE, COMPUTER, SHOP, PAUSE, CONSOLE_GESTURE, WASTE_STATION, MEETING, INVENTORY, OFFICE_ASSIGNMENT, PAY_BOX, MISSION_BRIEFING }

## Views that open over the world and keep the mission tracker, docked at the left.
const TRACKER_DOCKED_VIEWS: Array[int] = [View.PHONE, View.INVENTORY, View.COMPUTER]

const CLOCK_RUNS_IN_VIEW := {
	View.TITLE: false,
	View.CINEMATIC: false,
	View.WORLD: true,
	View.PHONE: true,
	View.COMPUTER: true,
	View.SHOP: true,
	View.PAUSE: false,
	View.CONSOLE_GESTURE: true,
	View.WASTE_STATION: true,
	View.MEETING: true,
	View.INVENTORY: false,
	View.OFFICE_ASSIGNMENT: false,
	View.PAY_BOX: false,
	View.MISSION_BRIEFING: false,
}


## Work capacity and consumable factors. The buff and dopamine reach the session
## through StateModifiers in _sync_computer_zone(), so they never apply twice.
class WorkMultiplierSource extends RefCounted:
	var _attributes: ProtagonistAttributes
	var _consumables: ConsumablesInventory

	func _init(
		attributes_source: ProtagonistAttributes,
		consumables_source: ConsumablesInventory
	) -> void:
		_attributes = attributes_source
		_consumables = consumables_source

	func get_work_multiplier() -> float:
		return _attributes.get_work_multiplier() * _consumables.get_work_multiplier()


var app: AppRoot
var hud: Control
var world_scene: PackedScene
var save_path: String = SaveService.DEFAULT_SAVE_PATH
var physical_displays := false
var preview_all_shop_items := false
var skip_intro_after_creation := false
## Builds the run in named stages with a drawn frame between them, so the loading
## screen shows real progress (the logo lights its letters as stages finish) instead of a
## single frozen frame. Off under the headless dummy renderer: tests read the
## world right after _begin_play(), and a test that needs the stages turns it on.
var staged_loading := DisplayServer.get_name() != "headless"
## Names of _begin_play's stages, in order (loading screen copy).
const PLAY_STAGES: PackedStringArray = ["Levantando la casa", "Ordenando la partida", "Conectando la interfaz", "Repartiendo las misiones"]  # PROVISIONAL (R5: copy)
## Progress each stage starts at, from the time it takes: the world is most of the load.
const PLAY_STAGE_PROGRESS: Array[float] = [0.0, 80.0, 87.0, 94.0]
## True while _begin_play waits between stages: the half-built run must not tick.
var _building := false
## Test seam: overrides [method default_debug_tools_enabled] for the next flow.
static var debug_tools_gate := Callable()
## Test seam: overrides [method content_warning_disabled] for the next flow.
static var content_warning_gate := Callable()
## Test seam: where the next flow reads and writes its settings.
static var preferences_path := PlayerPreferences.DEFAULT_PATH
## Pause > Cargar partida (A01-004): the save the next flow continues from after
## the scene reloads. One-shot: that flow clears it in _ready().
static var _continue_after_reload := ""
## The save space picked on the title (0-2), kept across a scene reload.
static var _last_slot := 0
## The first space's file (the injected save_path); spaces 2 and 3 add _2 and _3.
var _slot_base := ""
var waste_station_model: PackedScene = WASTE_MODEL:
	set(value):
		waste_station_model = value
		if is_instance_valid(_waste_screen):
			_waste_screen.set_model_library({&"waste_station": value})

var session := GameSession.new()
var economy := EconomyState.new()
var progression := CompanyProgression.new(economy)
# Every acceptance asks for a meeting; the narrative decides which meetings play
# (#154): El Aserrador stays locked until S04, which needs a night's sleep, not a
# fixed day.
var _content := SessionContent.new()
var contracts := ContractsState.new(_contract_config())
var company := CompanyState.new(economy, progression, contracts)
var _office_billing := OfficeBilling.new(economy, progression)
var _office_crews := OfficeCrews.new()
var _legacy_office_stations: Dictionary = {}
var attributes := ProtagonistAttributes.new()
var aserrador_rules := AserradorRules.new({"unlock_day": GameClock.FIRST_DAY})
var aserrador_meeting: AserradorMeeting
var events: UnexpectedEvents
var _event_effects: EventEffects
var daily_meetings: DailyMeetings
var appointments: Appointments
var scope_changes: ScopeChanges
var consumables: ConsumablesInventory
var policies: EnterprisePolicies

var _inventory := ShopInventory.new(economy, _content.shop_catalog())
var _phone_tiers: Array[PhoneTierData] = _content.phone_tiers()
var _offers: OfferBoard
## Offer indexes and outreach answers; outlives the board and joins the save (T-511).
var _offer_ledger := OfferLedger.new()
var _offer_supply := OfferSupply.new()
var _vibecoding: VibecodingSession
var _wellbeing: WellbeingCycle
## The player's face emotion last shown (cinematics and wardrobe), for FaceMood's hold.
var _player_mood := ""
var _leisure: LeisureState
var _work_source: WorkMultiplierSource
var _scrolltok := false
var _view := View.TITLE
var _new_game := true
var _ending_complete := false
var _last_clock_minute := -1
var _preferences := PlayerPreferences.new(preferences_path)
var _cached_shadow_lights: Array[DirectionalLight3D] = []
var _cached_shadow_receivers: Array[Node] = []
## Player key and gamepad bindings (Opciones > Controles), saved apart (7/12).
var _input_bindings := InputBindings.new()
## The last input came from a gamepad (prompts show pad buttons).
## A stick must pass this to switch the prompts to the pad (resting sticks drift a little).
const PAD_SWITCH_DEADZONE: float = 0.6
var _using_pad := false
var _focus_id: StringName = &""
var _focus_text := ""
## Price the focused interactable shows with the money icon (0 = none).
var _focus_price := 0
var _milestones := RunMilestones.new()
var _current_project: StringName
var _mission_manager: MissionManager
var _mission_tracker: CanvasLayer
var _subtitle_bar: Control
## World marker toward the current objective (TUT-001, UX-D6).
var _objective_marker: Control
var _objective_driver := ObjectiveMarkerDriver.new()
var _last_meeting_context: StringName = &""
var _last_meeting_result: StringName = &""
var _watching_employee := false
var _title: Control
var _content_warning: Control
var _loading: CanvasLayer
var _phone: Control
var _shop: Control
var _shop_id: StringName
var _computer: Control
var _pause: Control
## The story cinematic (S01, S04) or the ending on screen. One sequence at a time.
var _cinematic: Control
## Undo of the last [method _stop_world_render_for] and the cover that asked for it.
var _world_render_restore := Callable()
var _world_render_cover: Node
var _cinematic_scene: StringName
var _creator: Control
## The placed wardrobe whose doors stand open while its clothes menu is shown.
var _wardrobe_model: Node3D
var _ending: Control
var _ending_script: Resource = ENDING_SCRIPT
## Bumped on every console gesture, so a fallback timer only ends its own gesture.
var _console_gesture_serial := 0
## Contract of the meeting that S04 opened or the negotiation is running for.
var _meeting_contract: StringName
var _active_meeting_mode: StringName = &""
var _active_scope_request_id: StringName = &""
var _sawing: Control
var _prompt: PromptLabel
var _npc_talk: NpcTalkPanel
var _client_visits := ClientVisits.new()
var _street_client := StreetClient.new(_offer_ledger)
var _failed_seat_approaches: Array[Vector3] = []
var _client_meeting_open := false
var _npc_attention: Node
var _npc_visits: Dictionary = {}
var _npc_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _purchase_notice: Label
var _purchase_notice_tween: Tween
var _player: FpsController
var _world: Node3D
var _company_doors: Dictionary[StringName, Node3D] = {}
var _station_slots: Dictionary[StringName, WorldInteractable] = {}
var _physical_doors: Dictionary = {}
var _office_layout: Dictionary = {}
## Last MeetingFurniture.assess() verdict for the venue in [member _meeting_setup_place].
## The mission chain reads it every frame; furniture changes clear it.
var _meeting_setup_cache: Dictionary = {}
var _meeting_setup_place: StringName = &""
## Banner text per office while its team meeting waits for chairs; rebuilt when
## the layout, the team, the daily agenda or the clock minute changes.
var _office_banner: Dictionary[StringName, String] = {}
var _daily_table: Node3D
var _daily_pending: DailyMeetings.DailyMeeting
var _daily_staff: Dictionary[StringName, OfficeWorker] = {}
var _daily_seats: Array[Node3D] = []
var _daily_wait := 0.0
var _pause_resume_view := View.WORLD
var _pause_resume_scrolltok := false
var _office_ready: Dictionary = {}
var _office_station_computers: Dictionary = {}
var _office_markers: Dictionary = {}
var _office_video: OfficeScrolltok
var _active_computer_station: StringName = &"computer"
var _active_computer_unit := 0
var _pending_employee_takeover_unit := -1
var _office_actions: Control
var _office_action_employee: StringName = &""
var _office_action_mode: StringName = &""
var _office_portraits: Dictionary = {}
## Day and minute the laptop texts last showed; -1 after a team change (A01-005).
var _office_schedule_stamp := -1
## Laptop text refreshes so far; the polling test counts them.
var _office_schedule_refreshes := 0
## "<glyph> · Levantarse", built once per device and bindings (A04-006).
var _stand_prompt_text := ""
var _stand_prompt_pad := false
var _pay_messages: Dictionary = {}
## PolicyLog.hour_tick of the last policy-error banner: one banner per in-game hour.
var _policy_alert_tick := -1
## Employees whose pay box was already synced this session: only a notice that appears
## after that is announced, so a load rebuilds old notices quietly.
var _pay_synced: Dictionary = {}
## Day whose 09:00 unpaid pay-box warning is queued waiting for Crews (T-506).
var _payroll_warning_pending_day: int = 0
var _office_assignment: PopupMenu
var _office_status: Label
var _office_hold_unit := 0
var _office_hold_time := 0.0
## Furniture hint glyphs, cached when the placement starts (not every frame).
var _furniture_place_glyph := ""
var _furniture_left_glyph := ""
var _furniture_right_glyph := ""
var _room: StringName
var _rooms: Array[StringName] = []
var _team: TeamBinding
var _audio: Node
var _viewmodel: CanvasLayer
var _sun_glare: CanvasLayer
var _hallucinations: PsychosisHallucinations
var _day_night: Node = null
var _day_night_cycle: Node = null
var _waste_screen: Control
var _waste_console: WorldInteractable
var _placing_station: WorldInteractable
var _inventory_ui: Control
var _product_descriptions: Dictionary[StringName, String] = {}
var _furniture_placement: Node3D
var _furniture_hint: Label
var _placed_furniture: Dictionary[int, Node3D] = {}
var _phone_viewport: SubViewport
var _tv_viewport: SubViewport
var _tv_surface: MeshInstance3D
var _tv_idle_material: Material
var _physical_phone_mesh: MeshInstance3D
var _player_camera: Camera3D
## The viewport whose size_changed reframes the TV camera; held to disconnect it on free.
var _framed_viewport: Viewport
var _saved_camera_pose := Transform3D.IDENTITY
var _tv_camera_active := false
var _physical_phone_item := &"phone_tier1"
## Vaper tier the player picked by pressing its slot again (0: the best one owned).
var _vaper_tier := 0
## Names shown in the item wheel. # PROVISIONAL (R5: catalogue names)
const VAPER_NAMES := {1: "Vaper clásico", 2: "Vaper gato", 3: "Vaper cromado"}
## use_item (F or R2) is held; a trigger repeats motion events while pressed.
var _use_held := false
## The use_item key or trigger is physically down (edge detection for the toggle mode).
var _use_key_down := false
## Models the quick access slots spin (R3 world models), by viewmodel item id.
const SLOT_MODELS := {
	&"phone_tier1": preload("res://game/world/environment/playtest_assets/phone_tier1.glb"),
	&"phone_tier2": preload("res://game/world/environment/playtest_assets/phone_tier2.glb"),
	&"phone_tier3": preload("res://game/world/environment/playtest_assets/phone_tier3.glb"),
	&"potato_chips": preload("res://game/world/environment/playtest_assets/potato_chips.glb"),
	&"speedmin": preload("res://game/world/environment/playtest_assets/speedmin.glb"),
	&"vape_tier1": preload("res://game/world/environment/playtest_assets/vape_tier1.glb"),
	&"vape_tier2": preload("res://game/world/environment/playtest_assets/vape_tier2.glb"),
	&"vape_tier3": preload("res://game/world/environment/playtest_assets/vape_tier3.glb"),
}
## Small low-poly models for the mission tracker. Presentation cannot reference
## world/ or content/, so the composition root owns this map. They are paths, not
## preloads, so the tracker keeps loading the active mission's model on demand;
## `_warm_models` loads them on a thread while the world builds, so that load is
## a cache hit during play.
const MISSION_MODEL_PATHS := {
	&"phone_tier1": "res://game/world/environment/playtest_assets/phone_tier1.glb",
	&"phone_tier2": "res://game/world/environment/playtest_assets/phone_tier2.glb",
	&"speedmin": "res://game/world/environment/playtest_assets/speedmin.glb",
	&"laptop": "res://game/world/environment/playtest_assets/laptop.glb",
	&"laptop_tier2": "res://game/world/environment/playtest_assets/laptop_tier2.glb",
	&"vape_tier1": "res://game/world/environment/playtest_assets/vape_tier1.glb",
	&"single_bed": "res://game/world/environment/playtest_assets/single_bed.glb",
	&"office_chair": "res://game/world/environment/playtest_assets/office_chair.glb",
	&"two_story_house": "res://game/world/environment/playtest_assets/two_story_house.glb",
	&"three_story_luxury_building": "res://game/world/environment/playtest_assets/three_story_luxury_building.glb",
	&"waste_station": "res://game/world/environment/playtest_assets/waste_station.glb",
	&"oval_conference_table": "res://game/presentation/_models/furniture/oval_conference_table.glb",
	&"pouf": "res://game/presentation/_models/furniture/pouf.glb",
	&"furniture_box": "res://game/world/first_person/models/furniture_box.tscn",
}
var _model_warmup := ModelWarmup.new()
## True while a threaded warm-up request is still loading: `_process` keeps
## collecting until the last one is taken.
var _warmup_polling := false
var _phone_press_uv := Vector2(-2, -2)
var _scrolltok_focus := 0.0
var _debug_console: DebugConsole
var _debug_commands: DebugCommands
var _screen_units: Dictionary[int, MeshInstance3D] = {}
var _fade: ColorRect
var _sleeping := false
var _fade_running := false
const MissionBriefing := preload("res://game/presentation/missions/scripts/mission_briefing.gd")


func _ready() -> void:
	StartupTrace.boot()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# A pad already plugged in when the game starts counts as in use (user, 7/12).
	_using_pad = not Input.get_connected_joypads().is_empty()
	if not Input.get_connected_joypads().is_empty():
		_using_pad = true
	var vitals := app.get_player_vitals()
	_wellbeing = WellbeingCycle.new(vitals, _content.wellbeing_rates())
	_wellbeing.buff_activated.connect(_sync_computer_zone)
	_wellbeing.buff_ended.connect(_sync_computer_zone)
	_wellbeing.buff_activated.connect(_sync_bar_debuffs)
	_wellbeing.buff_ended.connect(_sync_bar_debuffs)
	_leisure = LeisureState.new(session.clock, vitals)
	_leisure.session_stopped.connect(_on_leisure_stopped)
	# Any bar change (misses, hours, notifications, psychosis) reaches the open
	# session at once, so the zone it judges is always the zone on screen.
	vitals.value_changed.connect(_sync_computer_zone.unbind(6))
	vitals.value_changed.connect(_sync_bar_debuffs.unbind(6))
	consumables = ConsumablesInventory.new(_content.shop_catalog())
	consumables.stress_penalty_requested.connect(func(amount: float) -> void: vitals.adjust_bar_value(&"stress", amount))
	consumables.bar_deltas_requested.connect(
		func(deltas: Dictionary) -> void:
			for bar_id: StringName in deltas:
				vitals.adjust_bar_value(bar_id, deltas[bar_id])
	)
	consumables.effect_started.connect(_sync_computer_zone.unbind(2))
	consumables.effect_ended.connect(_sync_computer_zone.unbind(1))
	_work_source = WorkMultiplierSource.new(attributes, consumables)
	_vibecoding = VibecodingSession.new(_content.vibecoding_config(), vitals, _work_source)
	_vibecoding.attempt_resolved.connect(_on_attempt_resolved)
	_vibecoding.session_finished.connect(_on_work_finished)

	events = UnexpectedEvents.new(EVENTS_CONFIG, session.clock, progression, company, contracts, RandomNumberGenerator.new())
	# A load replaces this with the saved seed; a new game keeps the random one.
	var run_seed: int = randi() & 0x7FFFFFFF
	events.set_run_seed(run_seed)
	company.set_run_seed(run_seed)
	_event_effects = EventEffects.new(events, company, contracts)
	events.event_started.connect(_on_event_started)
	events.event_ended.connect(_on_event_ended)
	aserrador_meeting = AserradorMeeting.new(contracts, SessionContent.PHRASES, aserrador_rules, economy)
	daily_meetings = DailyMeetings.new(contracts, company, SessionContent.PHRASES)
	appointments = Appointments.new()
	daily_meetings.meetings_generated.connect(_on_daily_meetings_generated)
	daily_meetings.meeting_changed.connect(_on_daily_meeting_changed)
	scope_changes = ScopeChanges.new(contracts, {"intro_contract_ids": [SessionContent.INTRO.id]})
	scope_changes.scope_change_requested.connect(_on_scope_change_requested)
	scope_changes.negotiation_requested.connect(_on_scope_negotiation_requested)
	scope_changes.request_answered.connect(_on_scope_request_answered)
	policies = EnterprisePolicies.new(company, contracts)
	policies.set_difficulty_source(_contract_difficulty)
	policies.policy_changed.connect(_on_policy_changed)
	policies.decision_made.connect(_on_policy_decision)

	var continue_after_reload := _continue_after_reload
	_continue_after_reload = ""
	_slot_base = save_path
	if not continue_after_reload.is_empty():
		save_path = continue_after_reload
	else:
		save_path = _slot_path(_last_slot)
	session.save_service.save_path = save_path
	var providers := {
		&"economy": economy,
		&"vitals": vitals,
		&"contracts": contracts,
		&"client_relations": contracts.get_clients(),
		&"attributes": attributes,
		&"progression": progression,
		&"company": self,
		&"inventory": _inventory,
		&"milestones": _milestones,
		&"events": events,
		&"event_effects": _event_effects,
		&"aserrador": aserrador_rules,
		&"meetings": daily_meetings,
		&"appointments": appointments,
		&"scope_changes": scope_changes,
		&"consumables": consumables,
		&"policies": policies,
		&"offer_ledger": _offer_ledger,
	}
	for id: StringName in providers:
		session.save_service.register_provider(id, providers[id])
	session.save_service.finished_source = func() -> bool: return _ending_complete
	session.save_service.save_failed.connect(_on_save_failed)
	_client_visits.visit_missed.connect(_on_visit_missed)
	progression.ending_triggered.connect(_play_ending)
	add_child(session)
	session.clock.set_process(false)
	session.clock.day_changed.connect(_on_day_changed)
	session.clock.hour_changed.connect(_on_hour_changed)
	session.clock.day_locked.connect(_on_day_locked)
	economy.balance_changed.connect(hud.set_balance)
	economy.balance_changed.connect(_on_shop_balance_changed)
	contracts.contract_status_changed.connect(_refresh_contract)
	contracts.contract_status_changed.connect(_release_recovery_booking)
	contracts.contract_status_changed.connect(func(_id: StringName, _status: StringName) -> void: _refresh_project_picker())
	contracts.conditions_changed.connect(_on_contract_conditions_changed)
	contracts.work_added.connect(_on_work_added)
	contracts.work_added.connect(func(_id: StringName, _applied: float, _remaining: float) -> void: _refresh_project_picker())
	contracts.delivered.connect(_on_delivered)
	contracts.get_clients().esteem_changed.connect(func(_id: StringName, _esteem: float) -> void: _sync_contacts())
	company.team_changed.connect(_sync_offer_policy_matches)

	_audio = AUDIO.instantiate()
	add_child(_audio)
	# Home and street music follow the real day (6:00-17:59) and night. The director
	# reads the clock itself: Dormir moves it to the morning without hour_changed.
	_audio.follow_clock(session.clock)
	var _trace_title := StartupTrace.mark()
	_title = _mount(TITLE)
	StartupTrace.section("title_menu", _trace_title)
	_title.set_save_status(SaveService.Status.find_key(session.save_service.get_status()))
	_title.set_selected_slot(_last_slot)
	_refresh_slot_summaries()
	_title.slot_selected.connect(_select_slot)
	_title.start_requested.connect(_prepare_new)
	_title.new_game_requested.connect(_prepare_new)
	_title.continue_requested.connect(_prepare_continue)
	_title.exit_transition_finished.connect(_begin_play)
	_title.quit_requested.connect(_quit_game)
	_title.set_credits(ENDING_SCRIPT.credits_entries)
	_loading = LOADING.instantiate() as CanvasLayer
	app.presentation_mount.add_child(_loading)

	var _trace_pause := StartupTrace.mark()
	_pause = _mount(PAUSE)
	StartupTrace.section("options_menu", _trace_pause)
	_pause.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_pause.resume_requested.connect(_resume)
	_pause.load_game_requested.connect(_load_game_from_pause)
	_pause.quit_requested.connect(_quit_game)
	_pause.title_requested.connect(_back_to_title)
	for menu: Control in [_title, _pause]:
		menu.volume_change_requested.connect(_save_volume)
		menu.mouse_sensitivity_change_requested.connect(_save_slider_preference.bind(&"sensitivity"))
		menu.fov_change_requested.connect(_save_slider_preference.bind(&"fov"))
		menu.ui_scale_change_requested.connect(_save_slider_preference.bind(&"ui_scale"))
		menu.subtitles_change_requested.connect(_save_preference.bind(&"subtitles"))
		menu.reduce_motion_change_requested.connect(_save_preference.bind(&"reduce_motion"))
		menu.bar_values_change_requested.connect(_on_bar_values_changed)
		menu.invert_y_change_requested.connect(_save_preference.bind(&"invert_y"))
		menu.fullscreen_change_requested.connect(_save_preference.bind(&"fullscreen"))
		menu.vsync_change_requested.connect(_save_preference.bind(&"vsync"))
		# The graphics intents belong to the options screen; wire them straight to
		# the embedded OptionsMenu instead of widening the title/pause contract.
		var options := _embedded_options(menu)
		if options != null:
			_wire_graphics_options(options)
			options.input_binding_change_requested.connect(_on_input_binding_change)
			options.objective_markers_change_requested.connect(_on_objective_markers_changed)
			options.pad_sensitivity_change_requested.connect(_save_slider_preference.bind(&"pad_sensitivity"))
			options.hold_toggle_change_requested.connect(_on_hold_toggle_changed)
			options.input_bindings_reset_requested.connect(_on_input_bindings_reset)
	_input_bindings.load_saved()
	_refresh_input_bindings()

	if physical_displays:
		_phone_viewport = _device_viewport(Vector2i(480, 960))
		_phone = PHONE.instantiate()
		_phone_viewport.add_child(_phone)
		_phone.set_scrolltok_streams(SCROLLTOK_MEDIA.shared_streams(), SCROLLTOK_MEDIA.SHARED_POSTS)
		_phone.use_physical_screen_layout()
		_phone.scrolltok_swiped.connect(_on_phone_swiped)
	else:
		_phone = _mount(PHONE)
	_phone.phone_close_requested.connect(_close_overlay)
	_phone.crews_message_opened.connect(_phone.set_crews_message_read.bind(true))
	_phone.chat_message_opened.connect(_phone.set_chat_message_read.bind(true))
	_phone.contract_accept_requested.connect(_accept_contract)
	_phone.contract_reject_requested.connect(_reject_contract)
	_phone.contract_cancel_requested.connect(_cancel_contract)
	_phone.delivery_requested.connect(_deliver_contract)
	_phone.recovery_requested.connect(_on_recover_requested)
	_phone.set_contract_locked(ContractsState.INTRO_CONTRACT_ID, true)
	_phone.scrolltok_start_requested.connect(_set_scrolltok.bind(true))
	_phone.scrolltok_stop_requested.connect(_set_scrolltok.bind(false))
	_phone.mute_requested.connect(_audio.set_notifications_muted)
	_phone.mute_requested.connect(_phone.set_muted)
	_phone.flashlight_change_requested.connect(_on_phone_flashlight_requested)
	_phone.notification_posted.connect(_on_phone_notification_posted)
	_phone.outreach_requested.connect(_on_outreach_requested)
	_phone.deadline_warning_raised.connect(_on_deadline_warning_raised)
	_phone.linkedout_profile_submitted.connect(_submit_profile)
	_phone.policy_value_requested.connect(_on_policy_value_requested)
	_phone.policy_toggle_requested.connect(_on_policy_toggle_requested)
	_phone.meeting_attend_requested.connect(_on_meeting_attend_requested)
	_phone.meeting_skip_requested.connect(_on_meeting_skip_requested)
	_phone.meeting_delegate_requested.connect(_on_meeting_delegate_requested)
	_phone.change_request_accept_requested.connect(_on_change_accept_requested)
	_phone.change_request_negotiate_requested.connect(_on_change_negotiate_requested)
	_phone.change_request_reject_requested.connect(_on_change_reject_requested)
	_team = TeamBinding.new(company, _phone, _audio, _crews_available)
	_phone.set_stopify_tracks(_audio.get_stopify_titles())
	_audio.bind_phone(_phone)
	_audio.stopify_state_changed.connect(_phone.set_stopify_state)
	_computer = _mount(COMPUTER)
	_computer.attempt_requested.connect(_on_attempt_requested)
	_computer.computer_close_requested.connect(_close_computer)
	_computer.project_selected.connect(_on_computer_project_selected)
	_audio.bind_computer(_computer)
	_shop = _mount(SHOP)
	_shop.sale_requested.connect(_sell_item)
	_shop.close_requested.connect(_close_overlay)
	var _trace_waste := StartupTrace.mark()
	if physical_displays:
		_tv_viewport = _device_viewport(Vector2i(1280, 720))
		_framed_viewport = get_viewport()
		_framed_viewport.size_changed.connect(_frame_waste_display)
		_waste_screen = WASTE_SCREEN.instantiate()
		_tv_viewport.add_child(_waste_screen)
		_waste_screen.enable_tv_catalog()
	else:
		_waste_screen = _mount(WASTE_SCREEN)
	StartupTrace.section("waste_station", _trace_waste)
	_waste_screen.set_model_library({&"waste_station": waste_station_model})
	_waste_screen.session_start_requested.connect(_on_waste_session_start_requested)
	_waste_screen.session_end_requested.connect(_on_waste_session_end_requested)
	_waste_screen.close_requested.connect(_close_overlay)
	_prompt = _mount(PROMPT) as PromptLabel
	_npc_talk = NpcTalkPanelScript.new() as NpcTalkPanel
	_npc_talk.name = "NpcTalk"
	app.presentation_mount.add_child(_npc_talk)
	_npc_talk.dismissed.connect(_on_npc_talk_dismissed)
	_mission_manager = MissionManager.new()
	_mission_manager.name = "MissionManager"
	add_child(_mission_manager)
	_subtitle_bar = SUBTITLE_BAR.instantiate() as Control
	app.presentation_mount.add_child(_subtitle_bar)
	_audio.subtitle_requested.connect(_subtitle_bar.show_line)
	_mission_tracker = MISSION_TRACKER.instantiate() as CanvasLayer
	app.presentation_mount.add_child(_mission_tracker)
	_mission_manager.mission_started.connect(func(_mission: MissionData) -> void: _sync_mission_tracker_visibility())
	_mission_manager.mission_finished.connect(_on_shop_tutorial_mission_finished)
	_mission_tracker.bind(_mission_manager)
	_mission_tracker.set_model_library(MISSION_MODEL_PATHS)
	_mission_tracker.set_glyph_provider(_tracker_glyph)
	input_device_changed.connect(_mission_tracker.refresh_glyphs.unbind(1))
	_objective_marker = OBJECTIVE_MARKER.new() as Control
	_objective_marker.name = "ObjectiveMarker"
	app.presentation_mount.add_child(_objective_marker)
	_mission_manager.mission_started.connect(func(_mission: MissionData) -> void: _refresh_objective_anchor())
	_mission_manager.task_changed.connect(func(_mission_id: StringName, _task_id: StringName, _current: float,
			_target: float, _completed: bool) -> void: _refresh_objective_anchor())
	_mission_manager.chain_finished.connect(_refresh_objective_anchor)
	_preferences.resolve_quality_preset({
		"type": RenderingServer.get_video_adapter_type(),
		"name": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
	})
	_apply_preferences()
	# Benchmarks and tools run the game from a script and own the window: do not
	# undo the mode/VSync they set before mounting the scene.
	if not startup_display_is_script_owned():
		apply_display_preferences(_preferences.read(&"fullscreen"), _preferences.read(&"vsync"))
		if _preferences.has_key(&"window_size") and not _preferences.read(&"fullscreen"):
			var window_size_applied := apply_saved_window_size(_preferences)
			_set_window_size_hint_visible(not window_size_applied and _window_size_mode_blocks_resize())

	hud.quick_slot_select_requested.connect(_on_quick_slot)
	hud.set_balance(economy.get_balance())
	if _debug_tools_enabled():
		_debug_console = DebugConsole.new()
		add_child(_debug_console)
		_debug_commands = DebugCommands.register_all(_debug_console, self)
		_debug_console.opened.connect(_on_debug_console_opened)
		_debug_console.closed.connect(_on_debug_console_closed)
	_fade = ColorRect.new()
	_fade.name = "SleepFade"
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.hide()
	app.presentation_mount.add_child(_fade)
	_set_view(View.TITLE)
	# The title was silent: it has the home's sound, which crosses over to wherever the
	# player stands once the world exists.
	_audio.set_place(&"home")
	_show_content_warning_once(not continue_after_reload.is_empty())
	if not continue_after_reload.is_empty():
		_continue_from_reload.call_deferred()


## REL-006: the card stands in for the title until the player skips it, once per install.
## A reload that continues a run (debug) and automated runs never show it.
func _show_content_warning_once(continuing_run: bool) -> void:
	_content_warning = _mount(CONTENT_WARNING)
	var seen: bool = _preferences.read(&"content_warning_acknowledged") or continuing_run \
			or _content_warning_disabled()
	_content_warning.set_acknowledged(seen)
	_content_warning.acknowledged.connect(_on_content_warning_acknowledged)
	if _content_warning.is_pending():
		_title.hide()


func _content_warning_disabled() -> bool:
	if content_warning_gate.is_valid():
		return content_warning_gate.call()
	return content_warning_disabled()


## Automated runs have nobody to read the card, and it would consume their first input:
## the headless display server, a script-owned run (tests, benchmarks, captures) and an
## explicit `--skip-content-warning` never show it. Nothing is written to the settings.
static func content_warning_disabled(args: PackedStringArray = PackedStringArray(), driver_name: String = "") -> bool:
	var effective := args if not args.is_empty() else OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if effective.has("--skip-content-warning") or startup_display_is_script_owned(effective):
		return true
	var driver := driver_name if not driver_name.is_empty() else DisplayServer.get_name()
	return driver == "headless"


func _on_content_warning_acknowledged() -> void:
	_persist_content_warning_acknowledged()
	if _view == View.TITLE:
		_title.reset_title()


## Stores the acknowledgement. A failed write only repeats the card next launch, so it is a
## warning rather than an error; the flag stays set for this session.
func _persist_content_warning_acknowledged() -> bool:
	_preferences.set_value(&"content_warning_acknowledged", true)
	if _preferences.flush():
		return true
	push_warning("SessionFlow: could not store the content warning acknowledgement; the card will show again next launch.")
	return false


func get_debug_console() -> DebugConsole:
	return _debug_console


static func default_debug_tools_enabled() -> bool:
	return OS.is_debug_build() or OS.has_feature("vibeliving_debug")


func _debug_tools_enabled() -> bool:
	if debug_tools_gate.is_valid():
		return debug_tools_gate.call()
	return default_debug_tools_enabled()


func _on_debug_console_opened() -> void:
	if is_instance_valid(_player):
		_player.set_input_enabled(false)
	hud.set_quick_access_input_enabled(false)


func _on_debug_console_closed() -> void:
	var in_world := _view == View.WORLD
	if is_instance_valid(_player):
		_player.set_input_enabled(in_world)
	hud.set_quick_access_input_enabled(in_world)


func _mount(scene: PackedScene) -> Control:
	var ui := scene.instantiate() as Control
	app.presentation_mount.add_child(ui)
	return ui


## The OptionsMenu each menu scene embeds. The title and the pause only forward the
## pre-existing options signals; the graphics intents come straight from here.
func _on_input_binding_change(action: StringName, event: InputEvent) -> void:
	_input_bindings.set_binding(action, event)
	_refresh_input_bindings()


func _on_input_bindings_reset() -> void:
	_input_bindings.reset()
	_refresh_input_bindings()


## Sends the current bindings to both options screens (title and pause).
func _refresh_input_bindings() -> void:
	_stand_prompt_text = ""
	for menu: Control in [_title, _pause]:
		var options := _embedded_options(menu)
		if options != null:
			options.set_input_bindings(InputBindings.get_labels(), _input_bindings.get_bindings())
	if is_instance_valid(_creator):
		_creator.set_input_bindings(InputBindings.get_labels(), _input_bindings.get_bindings())


func _stand_prompt() -> String:
	if _stand_prompt_text.is_empty() or _stand_prompt_pad != _using_pad:
		_stand_prompt_pad = _using_pad
		_stand_prompt_text = "%s · Levantarse" % action_glyph(&"run")
	return _stand_prompt_text


func _embedded_options(menu: Control) -> Control:
	return menu.find_child("OptionsMenu", true, false) as Control


func _set_window_size_hint_visible(visible: bool) -> void:
	for menu: Control in [_title, _pause]:
		if menu == null:
			continue
		var options := _embedded_options(menu)
		if options != null:
			options.set_window_size_hint_visible(visible)


func _device_viewport(resolution: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = resolution
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	return viewport


func _exit_tree() -> void:
	BuildPacer.end()
	_model_warmup.finish()
	_preferences.flush()


func _process(delta: float) -> void:
	if _building:
		return
	if _warmup_polling:
		_warmup_polling = _model_warmup.collect() > 0
	_advance_office_work(true)
	_process_item_wheel(delta)
	_update_office_hold(delta)
	if is_instance_valid(_player) and _world.has_method(&"audio_place_at"):
		var place: StringName = _world.audio_place_at(_player.global_position + Vector3.UP * 0.35)
		if _audio.get_place() != place:
			_audio.set_place(place)
	_update_office_schedule()
	_update_daily_gathering(delta)
	_maybe_show_mission_briefing()
	_sync_mission_tracker_visibility()
	_update_objective_marker(delta)
	if _is_furnishing():
		if _viewmodel.is_equipping():
			_furniture_hint.text = "Equipando caja…   |   Esc · Cancelar"
		else:
			if _furniture_placement.valid:
				_furniture_hint.text = "%s · Colocar   |   %s · Girar izq.   |   %s · Girar der.   |   Esc · Cancelar" \
					% [_furniture_place_glyph, _furniture_left_glyph, _furniture_right_glyph]
			else:
				var restriction := FurnitureFeedback.placement_hint(_furniture_placement.reason)
				_furniture_hint.text = "%s   |   %s · Girar izq.   |   %s · Girar der.   |   Esc · Cancelar" \
					% [restriction, _furniture_left_glyph, _furniture_right_glyph]
	if _view == View.WORLD and is_instance_valid(_player) and _player.is_seated() and _player.input_enabled \
			and not _player.is_lying() and not _player.has_interaction_focus() and not _is_furnishing():
		_prompt.text = _stand_prompt()
		_prompt.show()
	_sync_visit_prompt()
	var running := _view == View.WORLD and is_instance_valid(_player) \
		and _player.is_running() and not is_instance_valid(_placing_station)
	if is_instance_valid(_viewmodel):
		_viewmodel.set_running(running)
	if is_instance_valid(_player):
		_player.set_run_fov_active(running)
	_sync_sun_glare(delta)
	_advance_client_visit()
	if physical_displays and _view == View.PHONE and (_scrolltok or _scrolltok_focus > 0.0):
		var duration := SCROLLTOK_FOCUS_SECONDS if _scrolltok else SCROLLTOK_RELEASE_SECONDS
		_scrolltok_focus = move_toward(_scrolltok_focus, 1.0 if _scrolltok else 0.0, delta / duration)
		var focus := smoothstep(0.0, 1.0, _scrolltok_focus)
		_phone.set_scrolltok_focus(focus)
		_viewmodel.set_phone_focus(_physical_phone_mesh, focus, _preferences.read(&"reduce_motion"))
	if _scrolltok and _leisure != null and _leisure.get_source() == LeisureState.SOURCE_SCROLLTOK:
		_leisure.tick(delta)
	if _view == View.WASTE_STATION and _leisure != null and _leisure.is_active() \
			and _leisure.get_source() == LeisureState.SOURCE_WASTESTATION:
		_leisure.tick(delta)
	if CLOCK_RUNS_IN_VIEW.get(_view, false):
		_wellbeing.advance_real_time(delta)
		_refresh_clock()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Input and the root viewport outlive every reload_current_scene (A23-001, A23-002).
		if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
			Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
		if is_instance_valid(_framed_viewport) and _framed_viewport.size_changed.is_connected(_frame_waste_display):
			_framed_viewport.size_changed.disconnect(_frame_waste_display)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		session.flush_autosave()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and CLOCK_RUNS_IN_VIEW.get(_view, false):
		_pause_game()


func _input(event: InputEvent) -> void:
	_track_input_device(event)
	if _building:
		return
	if is_instance_valid(_debug_console) and _debug_console.is_open():
		return
	if is_instance_valid(_npc_talk) and _npc_talk.visible:
		# The hotbar reads 1–5 in _unhandled_input. Take the number row here so
		# it chooses a dialogue option instead of swapping the item in hand.
		if event is InputEventKey and event.pressed and not event.echo:
			var talk_event := event as InputEventKey
			var talk_key: Key = talk_event.physical_keycode
			if talk_key == KEY_NONE:
				talk_key = talk_event.keycode
			if _npc_talk.try_number(talk_key):
				get_viewport().set_input_as_handled()
		return
	if _view == View.CONSOLE_GESTURE and event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		_set_view(View.WORLD)
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"assign") and not event.is_echo():
		var toggled := bool(_preferences.read(&"hold_toggle"))
		# Toggle mode: the second press ends the hold as releasing the key would.
		var ends_hold := (event.is_action_pressed(&"assign") and toggled and _office_hold_unit != 0) \
			or (event.is_action_released(&"assign") and not toggled and _office_hold_unit != 0)
		if ends_hold:
			# A tap shorter than the assign hold is the use_item press it shares F with (A04-014).
			_cancel_office_hold()
			_use_selected_item(true)
			_use_selected_item(false)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"assign") and _view == View.WORLD and not _is_furnishing():
			_office_hold_unit = _focused_office_desk()
			_office_hold_time = 0.0
			if _office_hold_unit != 0:
				get_viewport().set_input_as_handled()
				return
	# Seated, Shift (run) stands up: E stays free for what the player looks at, like the PC.
	if _view == View.WORLD and not _sleeping and is_instance_valid(_player) and _player.is_seated() \
			and _player.input_enabled \
			and not _player.is_lying() and not _is_furnishing() \
			and event.is_action_pressed(&"run") and not event.is_echo():
		_player.stand_up()
		_prompt.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_inventory_ui) and not event.is_echo():
		if _view == View.INVENTORY and (event.is_action_pressed(&"inventory") or event.is_action_pressed(&"ui_cancel")):
			_set_view(View.WORLD)
			get_viewport().set_input_as_handled()
			return
		if _view == View.WORLD and event.is_action_pressed(&"inventory"):
			_configure_inventory()
			_set_view(View.INVENTORY)
			get_viewport().set_input_as_handled()
			return
	if _view == View.WORLD and _is_furnishing() and _handle_furniture_input(event):
		get_viewport().set_input_as_handled()
		return
	if _view == View.WORLD and event.is_action_pressed(&"hands_free") and not event.is_echo():
		_on_quick_slot(&"")
		get_viewport().set_input_as_handled()
		return
	if _handle_item_wheel_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"quick_wheel_up") or event.is_action_pressed(&"quick_wheel_down"):
		if _view == View.PHONE and _phone.get_current_app() == &"scrolltok":
			_phone.scroll_feed(event.is_action_pressed(&"quick_wheel_down"))
			get_viewport().set_input_as_handled()
			return
		if _view == View.WASTE_STATION:
			get_viewport().set_input_as_handled()
			return
	if physical_displays and _view == View.WORLD and not _is_furnishing() \
			and event.is_action_pressed(&"assign_waste_display") and not event.is_echo():
		var ray := _player_camera.get_node("InteractionRay") as RayCast3D
		ray.force_raycast_update()
		var target := ray.get_collider() as WorldInteractable
		if target != null and target.interactable_id == &"waste_display":
			assign_waste_display(target.get_parent() as MeshInstance3D)
			get_viewport().set_input_as_handled()
			return
	if _view == View.WORLD and event.is_action(&"use_item") and not event.is_echo() and is_instance_valid(_viewmodel):
		# F or R2: a trigger sends many motion events, so act only when held changes.
		var down := event.get_action_strength(&"use_item") > 0.5
		if bool(_preferences.read(&"hold_toggle")):
			# "Alternar en vez de mantener": a press edge ends a pose that is really being
			# held (Speedmin, vaper) and otherwise is a plain tap; every other item
			# finishes its use on its own, so nothing stays latched for a second press.
			var pressed := down and not _use_key_down
			# Recorded first: a use that opens a view (the phone) resets it in _set_view.
			_use_key_down = down
			if pressed:
				if _viewmodel.is_use_holding():
					_use_selected_item(false)
					_use_held = false
				else:
					_use_selected_item(true)
					_use_held = _viewmodel.is_use_holding()
		elif down != _use_held:
			_use_held = down
			_use_selected_item(down)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"open_phone") and not event.is_echo():
		if _view == View.WORLD:
			_open_phone()
			get_viewport().set_input_as_handled()
		elif _view == View.PHONE:
			var focus_owner := _phone.get_viewport().gui_get_focus_owner()
			if focus_owner is LineEdit or focus_owner is TextEdit:
				return
			_phone.request_close()
			get_viewport().set_input_as_handled()
		return
	if physical_displays and _view == View.PHONE and not _viewmodel.is_phone_ready():
		if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
			_phone.request_close()
		get_viewport().set_input_as_handled()
		return
	if _view == View.PHONE and event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		var quick_key := (key >= KEY_0 and key <= KEY_5) or (key >= KEY_KP_0 and key <= KEY_KP_5)
		if quick_key:
			var focus_owner := _phone.get_viewport().gui_get_focus_owner()
			if not (focus_owner is LineEdit or focus_owner is TextEdit):
				get_viewport().set_input_as_handled()
				return
	if physical_displays and _view in [View.PHONE, View.WASTE_STATION]:
		_route_screen_input(event)
		return
	if _view == View.WORLD and event.is_action_pressed(&"pause") and not event.is_echo():
		_pause_game()
		get_viewport().set_input_as_handled()


func _use_selected_item(pressed: bool) -> void:
	if not pressed:
		if is_instance_valid(_viewmodel):
			_viewmodel.release_use()
		return
	if _is_furnishing() or is_instance_valid(_placing_station):
		return
	var product := _selected_quick_product()
	if _is_placeable(product):
		_start_furnishing(product)
		return
	if product == &"phone":
		_open_phone()
		return
	if is_instance_valid(_viewmodel) and _viewmodel.visible:
		var item: StringName = _viewmodel.get_equipped_item()
		if physical_displays and item.begins_with("phone_"):
			_physical_phone_item = item
			_open_phone()
		else:
			_viewmodel.use_equipped(true, _inventory.hold_tick_seconds(_selected_quick_product()))


## The file of save space `slot`: the first is the injected save_path, the others
## add _2 and _3 before the extension.
func _slot_path(slot: int) -> String:
	if slot <= 0:
		return _slot_base
	return "%s_%d.%s" % [_slot_base.get_basename(), slot + 1, _slot_base.get_extension()]


## The title picked another save space: New game and Continue act on its file now.
func _select_slot(slot: int) -> void:
	_last_slot = slot
	save_path = _slot_path(slot)
	session.save_service.save_path = save_path
	_title.set_save_status(SaveService.Status.find_key(session.save_service.get_status()))


## One line per save space for the title, read from each file's header.
func _refresh_slot_summaries() -> void:
	var texts := PackedStringArray()
	var statuses := PackedStringArray()
	var service: SaveService = session.save_service
	for slot in 3:
		service.save_path = _slot_path(slot)
		var status := service.get_status()
		texts.append(SLOT_SUMMARIES.get(status, ""))
		statuses.append(SaveService.Status.find_key(status))
	service.save_path = save_path
	_title.set_slot_summaries(texts)
	_title.set_slot_statuses(statuses)


func _prepare_new() -> void:
	_new_game = true
	_start_loading(10.0)


func _prepare_continue() -> bool:
	if session.save_service.load_game() != OK:
		_refresh_slot_summaries()
		_title.set_save_status(&"CORRUPT")
		_title.reset_title()
		return false
	_new_game = false
	_start_loading(25.0)  # the save is already read
	return true


## The title's Continue path, without waiting for the title's exit transition.
func _continue_from_reload() -> void:
	if _prepare_continue():
		_begin_play()


## Covers the title's exit and the world build below (see _begin_play's stages).
func _start_loading(progress: float) -> void:
	_loading.start_loading("Construyendo el mundo", _title.exit_duration)  # PROVISIONAL (R5: copy)
	_loading.set_progress(progress)


## Builds the run in PLAY_STAGES. Each stage is announced on the loading screen
## before it runs; with staged_loading the screen draws it (and lights the letters
## the stages before earned) between stages, so its progress is the real one.
func _begin_play() -> void:
	if is_instance_valid(_world) or _building:
		return  # The title's exit and a Continue reload can both arrive (A01-021).
	var stages: Array[Callable] = [_play_stage_world, _play_stage_run, _play_stage_interface, _play_stage_missions]
	for i in stages.size():
		_loading.set_stage(i, stages.size(), PLAY_STAGES[i])
		_loading.set_progress(PLAY_STAGE_PROGRESS[i])
		if staged_loading:
			_building = true
			await get_tree().create_timer(_loading.get_stage_pause(), true, false, true).timeout
			await get_tree().process_frame
			if not is_inside_tree():
				return
			BuildPacer.begin(get_tree())
		await stages[i].call()
		BuildPacer.end()
		_building = false
	_finish_play_start()


func _play_stage_world() -> void:
	_phone.set_day(session.clock.get_day())
	await _mount_world()
	# The static pass ends the map; paced, it needs frames of its own too.
	if BuildPacer.is_pacing() and _world.has_signal(&"batched") and not _world.is_batched():
		await _world.batched


func _play_stage_run() -> void:
	_sync_doors()
	_configure_stage()
	if _new_game:
		_wellbeing.begin_new_game()
		company.add_player_station(&"computer", &"home")
		contracts.add_offer(_content.offer_definition(SessionContent.INTRO))
	else:
		# Saves are only written after the introduction (on sleep), so a loaded run
		# has seen S01 even when its section predates the scene record.
		_milestones.mark_scene(RunMilestones.SCENE_RESIGNATION)
		# One source of truth (T-543): S04 in the milestones, not the flag a v1.0.0 save set at the first sleep.
		aserrador_rules.sync_unlock(_milestones.is_aserrador_unlocked())
		_phone.set_linkedout_profile_text(_milestones.profile_name, _milestones.profile_headline)
		_phone.set_linkedout_profile_sent(_milestones.profile_submitted)
		for id: StringName in contracts.get_contract_ids():
			_refresh_contract(id, contracts.get_status(id))
		_sync_daily_meetings()
		_sync_scope_changes()
		_phone.set_reputation(roundi(contracts.get_clients().get_reputation()))
		_event_effects.adopt_active_events()
		for event_id: StringName in events.get_active_events():
			hud.restore_event(event_id, events.get_event_detail(event_id))   # a chip, no toast
		_complete_profile_scene()
		if progression.has_reached(CompanyProgression.STAGE_STARTUP):
			_milestones.mark_scene(RunMilestones.SCENE_STARTUP)
		if session.clock.is_locked():
			_on_day_locked()
		_wellbeing.refresh_psychosis()

	_restore_stations()
	if not _physical_doors.is_empty():
		var home_tier := int(_legacy_office_stations.get(&"computer", {}).get("tier", 1))
		_office_billing.register_station(&"computer", OfficeBilling.PERSONAL_UNIT, home_tier)
		_refresh_office_layout()
		_legacy_office_stations.clear()
		for entry: Dictionary in _office_crews.get_messages():
			_phone.add_staff_crews_message(entry, false)


func _play_stage_interface() -> void:
	_sync_waste_console()
	_sync_phone_appearance()
	_refresh_quick_inventory()
	_team.refresh()
	app.bind_vitals_to_hud(app.get_player_vitals(), hud)
	hud.set_balance(economy.get_balance())


func _play_stage_missions() -> void:
	_mission_manager.bind({
		"session_flow": self,
		"player": _player,
		"hud": hud,
		"phone": _phone,
		"inventory": _inventory,
		"economy": economy,
		"consumables": consumables,
		"contracts": contracts,
		"appointments": appointments,
		"vibecoding": _vibecoding,
		"company": company,
		"progression": progression,
		"clock": session.clock,
		"attributes": attributes,
		"milestones": _milestones,
		"daily_meetings": daily_meetings,
		"policies": policies,
		"wellbeing": _wellbeing,
		"waste_screen": _waste_screen,
	})
	_objective_driver.setup(_objective_marker, _world)
	if _new_game:
		_mission_manager.start_new_run()
	else:
		_mission_manager.restore_or_bootstrap()
	_refresh_objective_anchor()
	if not _new_game:
		_restore_tutorial_speedmin_budget()
		_label_shop_displays()
		appointments.retry_interrupted(session.clock.get_day())
	_refresh_clock()


func _finish_play_start() -> void:
	if _new_game:
		_create_character()
	elif progression.is_ending_triggered():
		# Only an unfinished ending reaches here: a finished run saves as FINISHED,
		# which cannot be continued.
		_play_ending()
	else:
		_set_view(View.WORLD)
	_warmup_polling = _model_warmup.collect() > 0
	_loading.finish_loading()
	# After the first frame: the deferred static batch already ran, so the trace
	# can close the book on the boot and record the boot-to-first-frame total.
	StartupTrace.finish.call_deferred()


## Whether narrative scene [param scene] (`&"S01"` to `&"S11"`) is complete in this
## run. Scenes another provider already records are read from it.
func is_scene_completed(scene: StringName) -> bool:
	match scene:
		&"S03":
			return attributes.get_delivered_contracts() > 0
		&"S08":
			return progression.has_reached(CompanyProgression.STAGE_ENTERPRISE)
		&"S09":
			return progression.is_ending_triggered()
		&"S10", &"S11":
			# One ending sequence plays both; the finished save records it.
			return _ending_complete
	return _milestones.has_scene(scene)


func _sequence_active() -> bool:
	return is_instance_valid(_creator) or is_instance_valid(_cinematic) or is_instance_valid(_ending) \
			or is_instance_valid(_sawing) or _meeting_contract != &""


## Plays the story cinematic of [param scene] and blocks control until it ends.
## [param shots] replaces the scene's own shots, [param packed] its scene.
## Callers check _sequence_active().
## New game only: «Crea tu personaje» before the intro. The look is stored in the
## run milestones (saved with the run) and handed to every cinematic with the
## protagonist (intro, ending). «Atrás» asks first, then reloads the scene: back to
## the title, and nothing of the new run was saved yet.
func _create_character(editing := false) -> void:
	if is_instance_valid(_creator):
		return
	_creator = CHARACTER_CREATOR.instantiate() as Control
	_creator.name = "CharacterCreator"
	app.presentation_mount.add_child(_creator)
	_creator.set_reduce_motion(_preferences.read(&"reduce_motion"))
	_creator.set_avatar_factory(MANNEQUIN_AVATAR, editing)
	_creator.set_volume(clampf(float(_preferences.read(&"master")), 0.0, 1.0))
	_creator.volume_change_requested.connect(_save_volume)
	_creator.preferences_commit_requested.connect(_flush_preferences)
	# The creator's «Controles» remaps like the options screen, through the same bindings.
	_creator.input_binding_change_requested.connect(_on_input_binding_change)
	_creator.input_bindings_reset_requested.connect(_on_input_bindings_reset)
	_creator.set_input_bindings(InputBindings.get_labels(), _input_bindings.get_bindings())
	# With the avatar factory the creator needs no model ids, and an empty
	# filter would load the whole cinematic catalog.
	var model_ids: PackedStringArray = _creator.get_model_ids()
	if not model_ids.is_empty():
		_creator.set_model_library(CinematicModels.build(model_ids))
	_mount_creator_room()
	if editing:
		_creator.set_look(_mood_look(_milestones.protagonist_look))
		if not progression.has_reached(CompanyProgression.STAGE_ENTERPRISE):
			_creator.set_locked_outfits(MANNEQUIN_AVATAR.TUXEDO)
		_creator.look_confirmed.connect(func(look: Dictionary) -> void:
			var kept := look.duplicate(true)
			# The mood is shown, not chosen: the character keeps its own face.
			if _milestones.protagonist_look.get("face") is Dictionary:
				kept["face"] = (_milestones.protagonist_look["face"] as Dictionary).duplicate(true)
			else:
				kept.erase("face")
			_milestones.protagonist_look = kept
			_apply_player_appearance()
			_close_character_editor())
		_creator.back_requested.connect(_close_character_editor)
	else:
		_creator.look_confirmed.connect(_confirm_look)
		_creator.set_confirm_exit(true)
		_creator.back_requested.connect(get_tree().reload_current_scene, CONNECT_DEFERRED)
	_set_view(View.CINEMATIC)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The creator's preview renders the live house of the running world (its real
## furniture, lights and time of day): the creator shares the world's World3D and
## stands its character and camera at HOME_PREVIEW_STAND. While it is open the
## main viewport skips 3D (the creator covers it) and the viewmodel hides; both
## come back, with the furniture the creator hid, when the creator leaves the tree.
## Worlds without the playtest house layout keep the creator's own studio.
func _mount_creator_room() -> void:
	var house := _world.get_node_or_null(^"House") as Node3D if is_instance_valid(_world) else null
	if house == null or not _world.has_method(&"starting_furniture"):
		return
	var furniture: Array[Node3D] = []
	for unit: int in _placed_furniture:
		var model := _placed_furniture[unit]
		if is_instance_valid(model):
			furniture.append(model)
	# The viewmodel's held layer is drawn by its own camera only; the preview must
	# not show the first-person arms floating in the room.
	_creator.use_live_room(_world.get_world_3d(), house.global_transform * HOME_PREVIEW_STAND, furniture,
		_player_camera.cull_mask & ~VIEWMODEL_SCRIPT.HELD_LAYER)
	_aim_creator_exit()
	_stop_world_render_for(_creator)
	if is_instance_valid(_viewmodel):
		_viewmodel.visible = false
	var restore := func() -> void:
		if is_instance_valid(_viewmodel):
			# The creator may have already handed over to WORLD (confirming the
			# look), which showed the hands; do not restore the stale hidden state.
			_viewmodel.visible = _view == View.WORLD
	_creator.tree_exited.connect(restore, CONNECT_ONE_SHOT)


## The new-game creator leaves into the story through the home laptop: its camera
## glides in front of the screen (EXIT_SCREEN_DISTANCE off the glass) until the
## screen fills the view. Without a placed computer the creator just fades out.
const EXIT_SCREEN_DISTANCE := 0.24
const EXIT_COMPUTERS: Array[StringName] = [&"computer_basic_laptop", &"computer_desktop",
	&"computer_workstation", &"computer_high_end_tower"]
func _aim_creator_exit() -> void:
	for unit: int in _placed_furniture:
		var model := _placed_furniture[unit]
		if not is_instance_valid(model) or _inventory.item_product(unit) not in EXIT_COMPUTERS:
			continue
		var screen := model.find_child("Vidrio frontal*", true, false) as MeshInstance3D
		if screen == null:
			continue
		var center := screen.global_transform * screen.get_aabb().get_center()
		# The screen faces the keyboard, which lies between the hinge and the model's
		# origin, whatever way the model was turned.
		var facing := Vector3(model.global_position.x - center.x, 0.0, model.global_position.z - center.z)
		if facing.is_zero_approx():
			continue
		_creator.set_exit_view(center + facing.normalized() * EXIT_SCREEN_DISTANCE + Vector3.UP * 0.02, center)
		return


## A fullscreen cover (character creator, story or ending cinematic) hides the main
## 3D view, so the world behind it is not rendered for nothing (T-211, A13-003). The
## state it had is restored when the cover finishes (explicitly, see
## [method _resume_world_render]) or leaves the tree, whichever comes first.
func _stop_world_render_for(cover: Node) -> void:
	_resume_world_render()  # a new cover takes over from the old one: never stack the saved state
	var viewport := get_viewport()
	var had_3d_disabled := viewport.disable_3d
	viewport.disable_3d = true
	_world_render_cover = cover
	_world_render_restore = func() -> void: viewport.disable_3d = had_3d_disabled
	cover.tree_exited.connect(func() -> void:
		# A later cover owns the saved state now; this one must not undo it.
		if _world_render_cover == cover:
			_resume_world_render(), CONNECT_ONE_SHOT)


## Gives the main 3D view back to what it was before [method _stop_world_render_for].
func _resume_world_render() -> void:
	if not _world_render_restore.is_valid():
		return
	var restore := _world_render_restore
	_world_render_restore = Callable()
	_world_render_cover = null
	restore.call()


## The doors swing open first so the player sees the 3D wardrobe open; then the
## creator covers the view with only the clothing rows. Closing it, by applying
## or going back, shuts the doors again (_close_character_editor).
func _open_wardrobe(model: Node3D) -> void:
	if model == null or is_instance_valid(_wardrobe_model) or _view != View.WORLD \
			or _is_furnishing() or _sequence_active():
		return
	_wardrobe_model = model
	var swing: Tween = _world.set_wardrobe_open(model, true)
	if swing != null:
		await swing.finished
	if not is_instance_valid(model) or _view != View.WORLD or _sequence_active():
		# The player opened another view during the swing: shut the doors again.
		_world.set_wardrobe_open(model, false)
		_wardrobe_model = null
		return
	_create_character(true)
	_creator.open_wardrobe()


func _close_character_editor() -> void:
	_creator.queue_free()
	_creator = null
	if is_instance_valid(_wardrobe_model):
		_world.set_wardrobe_open(_wardrobe_model, false)
	_wardrobe_model = null
	_set_view(View.WORLD)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE


func _confirm_look(look: Dictionary) -> void:
	_milestones.protagonist_look = look.duplicate()
	_apply_player_appearance()
	if skip_intro_after_creation:
		_milestones.mark_scene(RunMilestones.SCENE_RESIGNATION)
		_close_character_editor()
		return
	if is_instance_valid(_creator):
		_creator.queue_free()
		_creator = null
	_play_story(RunMilestones.SCENE_RESIGNATION, INTRO_SCRIPT, "IntroCinematic")


## [param look] wearing the face of the player's mood now (FaceMood over the four
## bars and the psychosis state). Only the cinematics and the wardrobe show it;
## the stored look keeps the character's own face. No mood: [param look] as is.
func _mood_look(look: Dictionary) -> Dictionary:
	var vitals: VitalsState = app.get_player_vitals()
	if vitals == null:
		return look
	var bars := {}
	for bar: StringName in VitalsState.BAR_IDS:
		bars[String(bar)] = vitals.get_bar_value(bar)
	bars["psychosis"] = 1.0 if _wellbeing != null and _wellbeing.is_psychotic() else 0.0
	_player_mood = FaceMood.pick(bars, _player_mood)
	var parts := FaceMood.parts(_player_mood)
	if parts.is_empty():
		return look
	var moody := look.duplicate(true)
	moody["face"] = parts
	return moody


func _apply_player_appearance() -> void:
	var look := _milestones.protagonist_look
	if is_instance_valid(_viewmodel) and look.get("mannequin", false):
		_viewmodel.set_avatar_appearance(MANNEQUIN_AVATAR.skin_color(int(look["skin"])),
			MANNEQUIN_AVATAR.wears_long_sleeves(look),
			MANNEQUIN_AVATAR.garment_color(look, "top", Color(0, 0, 0, 0)))


func _play_story(scene: StringName, script: CinematicScriptData, node_name: String,
		shots := PackedStringArray(), packed: PackedScene = INTRO) -> void:
	var story := packed.instantiate() as Control
	story.name = node_name
	if not shots.is_empty():
		story.cinematic_id = script.id
		story.beat_shots = shots
	app.presentation_mount.add_child(story)
	story.set_reduce_motion(_preferences.read(&"reduce_motion"))
	_apply_cinematic_quality(story)
	# R3's real models (rigged people, furniture); without them the story shows block figures.
	story.set_model_library(CinematicModels.build(story.get_model_ids()))
	story.set_protagonist_look(_mood_look(_milestones.protagonist_look), MANNEQUIN_AVATAR)
	story.beat_changed.connect(_speak_story)
	story.cinematic_finished.connect(_finish_story)
	_cinematic = story
	_cinematic_scene = scene
	_audio.set_cinematic(true)
	_stop_world_render_for(story)
	_set_view(View.CINEMATIC)
	if not story.play_cinematic(script):
		_finish_story(&"")


## A cinematic draws its stage in its own SubViewport, which the graphics options of the
## main view never reach: it gets the player's antialiasing and 3D scale here.
func _apply_cinematic_quality(cinematic: Control) -> void:
	cinematic.set_render_quality(int(_preferences.read(&"msaa")), float(_preferences.read(&"render_scale")))


func _speak_story(beat: int) -> void:
	_audio.speak("Protagonista", _cinematic.get_subtitle_text(), false)
	_audio.play_story_beat(_cinematic.cinematic_id, beat)


func _finish_story(_id: StringName) -> void:
	if not is_instance_valid(_cinematic):
		return
	var scene := _cinematic_scene
	_audio.set_cinematic(false)
	_resume_world_render()
	_cinematic.hide()
	_cinematic.queue_free()
	_cinematic = null
	_cinematic_scene = &""
	_milestones.mark_scene(scene)
	match scene:
		RunMilestones.SCENE_RESIGNATION:
			_set_view(View.WORLD)
			_start_at_desk()
		RunMilestones.SCENE_ASERRADOR:
			aserrador_rules.unlock_from_cinematic()
			_sync_scope_changes()
			if is_instance_valid(_player):
				_player.wake_up()
			_set_view(View.WORLD)
			_say_self("Vaya sueño. Hoy me toca ser el aserrador.")


## The intro ends on the laptop screen of the starter room; the game picks up there:
## the player sits on the desk chair of the house looking down at the laptop, the view
## rises, and then the player stands up, inside the house. Headless or with reduce
## motion it is immediate.
func _start_at_desk() -> void:
	var house := _world.get_node_or_null(^"House") as Node3D if is_instance_valid(_world) else null
	if house == null or not is_instance_valid(_player):
		return
	var seat := _seat_near(house.global_transform * START_DESK_CHAIR)
	if seat == null:
		return
	var swivel: Node3D = seat.get_meta(&"seat_swivel") as Node3D if seat.has_meta(&"seat_swivel") else null
	var pose: Transform3D = seat.get_meta(&"seat_pose", Transform3D.IDENTITY)
	# Standing on the room's floor first, so standing up later stays inside the house.
	_player.reset_pose(Transform3D(Basis(Vector3.UP, pose.basis.get_euler().y), pose.origin))
	_player.sit_at(pose, float(seat.get_meta(&"seat_eye", 1.15)), swivel, seat.get_parent() as Node3D)
	if _world.has_method(&"refresh_interior_culling"):
		_world.call(&"refresh_interior_culling")
	if DisplayServer.get_name() == "headless" or _preferences.read(&"reduce_motion"):
		_player.stand_up()
		return
	_player.set_input_enabled(false)
	_player.settle_view()
	# The first frame is the protagonist's own view from the chair, looking down at the
	# laptop as the intro ended; then the view rises to the room and he stands up.
	var rest := _player_camera.transform
	var screen := house.global_transform * START_LAPTOP_SCREEN
	var eye := _player_camera.global_position
	var looking := Transform3D(Basis.IDENTITY, eye).looking_at(screen, Vector3.UP)
	var start := _player_camera.get_parent_node_3d().global_transform.affine_inverse() * looking
	_player_camera.transform = start
	var tween := create_tween()
	tween.tween_interval(START_HOLD_SECONDS)
	tween.tween_method(func(k: float) -> void:
		if is_instance_valid(_player_camera):
			_player_camera.transform = start.interpolate_with(rest, k), 0.0, 1.0, START_BACK_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_stand_from_desk.bind(rest))


## Stands up from the desk chair, the eye rising from the seated height.
func _stand_from_desk(rest: Transform3D) -> void:
	if not is_instance_valid(_player):
		return
	var seated_eye := _player_camera.global_position.y
	_player.stand_up()
	var rise := seated_eye - _player_camera.global_position.y
	_player_camera.transform = Transform3D(rest.basis, rest.origin + Vector3(0, rise, 0))
	var tween := create_tween()
	tween.tween_property(_player_camera, ^"transform", rest, START_RISE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		if is_instance_valid(_player) and _view == View.WORLD:
			_player.set_input_enabled(true))


## The sit target of the world nearest to `point` (within 0.9 m), or null.
func _seat_near(point: Vector3) -> WorldInteractable:
	var best: WorldInteractable = null
	var best_distance := 0.9
	for node: Node in _world.find_children("*", "Area3D", true, false):
		var seat := node as WorldInteractable
		if seat == null or seat.interaction_kind != &"sit" or not seat.has_meta(&"seat_pose"):
			continue
		var pose: Transform3D = seat.get_meta(&"seat_pose")
		var distance := Vector2(pose.origin.x - point.x, pose.origin.z - point.z).length()
		if distance < best_distance:
			best = seat
			best_distance = distance
	return best


func _begin_sawing_meeting(
	meeting_id: StringName,
	contract_id: StringName,
	context: StringName,
	also_contract_ids: Array[StringName] = []
) -> bool:
	if not aserrador_meeting.start(meeting_id, contract_id, context, session.clock.get_day(), also_contract_ids):
		push_warning("SessionFlow: could not start meeting '%s' for '%s'" % [meeting_id, contract_id])
		return false
	var lines := aserrador_meeting.get_lines()
	if lines.is_empty():
		aserrador_meeting.cancel()
		push_warning("SessionFlow: no meeting lines for contract '%s'" % contract_id)
		return false
	var phrase_bonus: float = attributes.get_phrase_bonus_seconds()
	var state_modifiers := _wellbeing.get_state_modifiers()
	for i: int in lines.size():
		lines[i]["seconds"] = state_modifiers.apply_phrase_seconds(
			aserrador_meeting.get_phrase_seconds(i) + phrase_bonus
		)
	var seconds: float = state_modifiers.apply_phrase_seconds(
		aserrador_meeting.get_seconds_per_phrase() + phrase_bonus
	)
	_active_meeting_mode = context
	_last_meeting_context = context
	_last_meeting_result = &""
	_sawing = SAWING.instantiate() as Control
	app.presentation_mount.add_child(_sawing)
	_sawing.reduce_motion = _preferences.read(&"reduce_motion")
	_audio.bind_sawing(_sawing)
	_sawing.word_resolved.connect(_on_sawing_word_resolved)
	_sawing.meeting_finished.connect(_finish_negotiation)
	_sawing.meeting_cancelled.connect(_cancel_negotiation)
	_set_view(View.MEETING)
	var sawing_context := &"daily" if context == AserradorRules.CONTEXT_DAILY else &"project_meeting"
	_sawing.set_first_time_hint(not _milestones.has_scene(RunMilestones.SCENE_FIRST_NEGOTIATION))
	_sawing.start_meeting(meeting_id, sawing_context, lines, aserrador_meeting.get_phrase_count(), seconds)
	_sawing.set_player_can_leave(false)
	return true


func _on_sawing_word_resolved(_meeting_id: StringName, line_index: int, hit: bool) -> void:
	aserrador_meeting.resolve_phrase(line_index, hit)


func _finish_negotiation(_meeting_id: StringName, _hits: int, _misses: int) -> void:
	if not is_instance_valid(_sawing):
		return
	var mode := _active_meeting_mode
	var scope_req_id := _active_scope_request_id
	var result := aserrador_meeting.close(session.clock.get_day())
	if appointments.get_state(_meeting_contract) == Appointments.STATE_IN_PROGRESS:
		appointments.finish(_meeting_contract)
	_last_meeting_context = mode
	_last_meeting_result = result
	if result in [AserradorRules.RESULT_PERFECT, AserradorRules.RESULT_PARTIAL]:
		attributes.register_meeting_won()
	if result == AserradorRules.RESULT_PERFECT:
		_shift_bar(&"dopamine", EVENTS_CONFIG.meeting_perfect_dopamine_delta)
	elif result == AserradorRules.RESULT_FAILED:
		_shift_bar(&"stress", EVENTS_CONFIG.meeting_failed_stress_delta)
	if mode == AserradorRules.CONTEXT_DAILY and is_instance_valid(_daily_table):
		_finish_office_daily(result)
	else:
		_tell_meeting_result(mode, result)
	if mode == AserradorRules.CONTEXT_ACQUISITION:
		_milestones.mark_scene(RunMilestones.SCENE_FIRST_NEGOTIATION)
	elif mode == AserradorRules.CONTEXT_SCOPE_CHANGE and scope_req_id != &"":
		scope_changes.resolve_negotiation(scope_req_id, result != AserradorRules.RESULT_FAILED)
	_end_meeting()


func _cancel_negotiation(_meeting_id: StringName, _reason: StringName) -> void:
	if is_instance_valid(_sawing):
		var mode := _active_meeting_mode
		var scope_req_id := _active_scope_request_id
		_last_meeting_result = &""
		aserrador_meeting.cancel()
		if appointments.get_state(_meeting_contract) == Appointments.STATE_IN_PROGRESS:
			appointments.retry(_meeting_contract)
			_client_meeting_open = false
		if mode == AserradorRules.CONTEXT_SCOPE_CHANGE and scope_req_id != &"":
			scope_changes.resolve_negotiation(scope_req_id, false)
		_end_meeting()


func _end_meeting() -> void:
	_release_daily_staff()
	if is_instance_valid(_sawing):
		_sawing.hide()
		_sawing.queue_free()
	_sawing = null
	_meeting_contract = &""
	_active_meeting_mode = &""
	_active_scope_request_id = &""
	var release_client := _client_meeting_open
	_client_meeting_open = false
	if release_client:
		_send_client_away()
	_set_view(View.WORLD)


## Context and result of the last meeting that finished. Empty result means the
## meeting was cancelled or never reached its end. Read by the mission manager.
func get_last_meeting_context() -> StringName:
	return _last_meeting_context


func get_last_meeting_result() -> StringName:
	return _last_meeting_result


## Mission-chain manager of this run (tests and future composition points).
func get_mission_manager() -> MissionManager:
	return _mission_manager


func _play_ending() -> void:
	if is_instance_valid(_ending) or _ending_complete:
		return
	_ending = _mount(ENDING)
	_ending.set_reduce_motion(_preferences.read(&"reduce_motion"))
	_apply_cinematic_quality(_ending)
	_ending.set_model_library(CinematicModels.build(_ending.get_model_ids()))
	_ending.set_protagonist_look(_mood_look(_milestones.protagonist_look), MANNEQUIN_AVATAR)
	_ending.ending_finished.connect(_finish_ending)
	_audio.set_cinematic(true)
	_audio.set_stage(&"ending")
	_stop_world_render_for(_ending)
	_set_view(View.CINEMATIC)
	if not _ending.play_ending(_ending_script):
		# A script the ending cannot play must not leave the run in a hidden cinematic (A13-004).
		push_warning("SessionFlow: the ending could not play; finishing the run without it.")
		_ending.queue_free()
		_ending = null
		_set_view(View.WORLD)
		_finish_ending()


func _finish_ending() -> void:
	_resume_world_render()  # the root viewport outlives the scene reload below
	if _ending_complete:
		return
	_ending_complete = true
	if session.save_service.save_now() != OK:
		push_error("Unable to save the finished VibeLiving run.")
	get_tree().reload_current_scene.call_deferred()


## Keeps the saved D2 shelves (A20-014) equal to the world's at every change,
## so the autosave never needs to ask the world.
func _record_d2_stock() -> void:
	if _world.has_method(&"get_d2_stock_state"):
		_milestones.d2_stock = _world.get_d2_stock_state()


## Starts loading the furniture and mission models on the loader thread, so the
## map build and the first purchase find them cached instead of blocking on them.
func _warm_models() -> void:
	var paths := PackedStringArray()
	if _world != null and _world.has_method(&"furniture_model_paths"):
		paths.append_array(_world.furniture_model_paths())
	for path: String in MISSION_MODEL_PATHS.values():
		paths.append(path)
	_model_warmup.request(paths)


func _mount_world() -> void:
	var _trace_load := StartupTrace.mark()
	_world = world_scene.instantiate() as Node3D
	StartupTrace.section("scene_load", _trace_load)
	_warm_models()
	if _world.has_signal(&"door_motion"):
		_world.connect(&"door_motion", _play_door_motion)
	if _world.has_signal(&"build_advanced"):
		var from: float = _loading.get_progress()
		_world.connect(&"build_advanced", func(share: float) -> void:
			_loading.set_progress(lerpf(from, PLAY_STAGE_PROGRESS[1], share)))
	var _trace_build := StartupTrace.mark()
	app.world_mount.add_child(_world)
	if _world.has_method(&"is_built") and not _world.is_built():
		await _world.built
	StartupTrace.section("map_build", _trace_build)
	if _world.has_method(&"office_entrance"):
		_mount_physical_offices()
	if _world.has_method(&"restock_d2"):
		# The saved shelves first, so a restock day that has come refills them.
		if _world.has_method(&"set_d2_stock_state"):
			_world.set_d2_stock_state(_milestones.d2_stock)
		_world.restock_d2(session.clock.get_day())
		_record_d2_stock()
	_purchase_notice = _mount(PROMPT) as Label
	_purchase_notice.offset_top += 38
	_purchase_notice.offset_bottom += 38
	_purchase_notice.hide()
	_label_shop_displays()
	if physical_displays:
		for panel: Node in get_tree().get_nodes_in_group(&"waste_display_surface"):
			if _world.is_ancestor_of(panel) and panel.get_meta(&"default_waste_display", false):
				assign_waste_display(panel as MeshInstance3D, false)
				break
	for target: Node3D in get_tree().get_nodes_in_group(&"world_interaction_target"):
		if not _world.is_ancestor_of(target):
			continue
		var interaction := WorldInteractable.new()
		interaction.interactable_id = StringName(target.get_meta(&"interactable_id"))
		# No id fallback: a target without prompt_text shows nothing (T-325, A04-013).
		interaction.prompt_text = String(target.get_meta(&"prompt_text", ""))
		interaction.interaction_kind = StringName(target.get_meta(&"interaction_kind", &"default"))
		target.add_child(interaction)
		match interaction.interactable_id:
			&"door_startup":
				_company_doors[&"startup"] = target
			&"door_enterprise":
				_company_doors[&"enterprise"] = target

	for room: Area3D in get_tree().get_nodes_in_group(&"world_room"):
		if _world.is_ancestor_of(room):
			room.player_entered_room.connect(_enter_room)
			room.player_left_room.connect(_leave_room)
	for marker: Marker3D in get_tree().get_nodes_in_group(&"world_station_slot"):
		if _physical_doors.is_empty() and _world.is_ancestor_of(marker):
			_mount_station_slot(marker)

	_player = PLAYER.instantiate()
	_player.set_input_enabled(false)
	app.world_mount.add_child(_player)
	_player.interaction_triggered.connect(_on_interaction)
	_player.hold_progress.connect(_on_hold_progress)
	_player.hold_completed.connect(_on_hold_completed)
	_player.hold_cancelled.connect(_on_hold_cancelled)
	_player.interactable_focused.connect(_on_focus)
	_player.interactable_unfocused.connect(_on_unfocus)
	_player.walked.connect(_audio.notify_walked)
	_viewmodel = VIEWMODEL.instantiate()
	_player_camera = _player.get_node("Head/Camera3D")
	_player_camera.add_child(_viewmodel)
	_viewmodel.flashlight_toggled.connect(_phone.set_flashlight_state)
	_apply_player_appearance()
	_viewmodel.hide()
	_viewmodel.action_finished.connect(_on_viewmodel_action)
	_viewmodel.hold_ticked.connect(_on_viewmodel_hold_ticked)
	_viewmodel.throw_finished.connect(_on_viewmodel_throw_finished)
	_sun_glare = SUN_GLARE.instantiate()
	app.presentation_mount.add_child(_sun_glare)
	_sun_glare.hide()
	# World-fixed figures, so they live in the world mount, not under the camera.
	_hallucinations = PsychosisHallucinations.new()
	app.world_mount.add_child(_hallucinations)
	_hallucinations.set_camera(_player_camera, _player)
	_hallucinations.set_reduce_motion(_preferences.read(&"reduce_motion"))
	_wellbeing.psychosis_started.connect(_sync_psychosis)
	_wellbeing.psychosis_ended.connect(_sync_psychosis)
	_sync_psychosis()
	_viewmodel.phone_raised.connect(_on_phone_raised)
	_audio.bind_avatar(_player)
	reset_player_position()
	if _world.has_method(&"make_furniture"):
		_mount_furnishing()
	_audio.set_place(&"home")
	_bind_day_night_clock()
	_apply_camera_preferences()
	_apply_graphics_preferences()


## The shared visual profile mounts the day/night cycle. It follows the session
## clock, and the profile is a singleton, so bind the live instance instead of a
## duplicate a wrapper scene may have queued for deletion.
func _bind_day_night_clock() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"vibeliving_visual_profile"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.has_method(&"bind_clock"):
			_day_night = node
			_day_night_cycle = node.get_node_or_null(^"DayNightCycle")
			if _day_night_cycle == null and node.has_method(&"play_sunrise_transition"):
				_day_night_cycle = node
			node.bind_clock(session.clock)
			return


## The glare reads the same sky uniforms that draw the sun disk, so its screen
## position matches the visible sun. It only runs in the world view, and the
## room state hard-gates interiors before the physics ray does the rest.
func _sync_sun_glare(delta: float) -> void:
	if not is_instance_valid(_sun_glare):
		return
	var active := _view == View.WORLD and is_instance_valid(_player_camera) and is_instance_valid(_day_night)
	_sun_glare.visible = active
	if not active:
		return
	_sun_glare.update_from_profile(_player_camera, _day_night, _room != &"", delta)


## Marks the HUD bars that carry a negative state modifier (stress or sleep zone
## penalties, a dopamine slump). StateModifiers owns which bars; this only forwards the
## change, and only the bars whose state flipped.
func _sync_bar_debuffs() -> void:
	if not is_instance_valid(hud) or _wellbeing == null:
		return
	var debuffed := _wellbeing.get_debuffed_bars()
	for bar_id: StringName in VitalsState.BAR_IDS:
		var active: bool = debuffed.has(bar_id)
		if active != hud.is_bar_debuffed(bar_id):
			hud.set_bar_debuff(bar_id, active, 1.0)


## Psychosis (state modifiers 5) belongs to WellbeingCycle. This pushes its current
## answer to the hallucinations and to the HUD, which stops the eyelid effect. It is
## idempotent, so a loaded psychotic save and the debug console reuse it.
func _sync_psychosis() -> void:
	var active := _wellbeing.is_psychotic()
	hud.set_psychosis_active(active)
	_sync_bar_debuffs()
	if is_instance_valid(_hallucinations):
		_hallucinations.set_active(active)


func _save_volume(channel: StringName, value: float) -> void:
	_save_slider_preference(value, channel)


func _save_slider_preference(value: Variant, key: StringName) -> void:
	_preferences.set_value(key, value)
	match key:
		&"master", &"music", &"ambience", &"sfx", &"crews":
			var volume := clampf(float(_preferences.read(key)), 0.0, 1.0)
			_audio.set_channel_volume(key, volume)
			_title.set_volume(key, volume)
			_pause.set_volume(key, volume)
		&"sensitivity":
			var sensitivity := clampf(float(_preferences.read(key)), 0.25, 2.0)
			_title.set_mouse_sensitivity(sensitivity)
			_pause.set_mouse_sensitivity(sensitivity)
			if is_instance_valid(_player):
				_player.mouse_sensitivity = FpsController.DEFAULT_MOUSE_SENSITIVITY * sensitivity
		&"pad_sensitivity":
			var pad := float(_preferences.read(key))
			for menu: Control in [_title, _pause]:
				var embedded := _embedded_options(menu)
				if embedded != null:
					embedded.set_pad_sensitivity(pad)
			if is_instance_valid(_player):
				_player.set_pad_sensitivity(pad)
		&"fov":
			var fov := float(_preferences.read(key))
			_title.set_fov(fov)
			_pause.set_fov(fov)
			if is_instance_valid(_player):
				_player.set_field_of_view(fov)
		&"ui_scale":
			var scale := clampf(float(_preferences.read(key)), PlayerPreferences.UI_SCALE_MIN, PlayerPreferences.UI_SCALE_MAX)
			if is_instance_valid(_subtitle_bar):
				_subtitle_bar.set_ui_scale(scale)
			_title.set_ui_scale(scale)
			_pause.set_ui_scale(scale)
			hud.set_ui_scale(scale)
			if is_instance_valid(_mission_tracker):
				_mission_tracker.set_ui_scale(scale)


func _flush_preferences() -> void:
	_preferences.flush()


func _wire_graphics_options(options: Control) -> void:
	options.preferences_commit_requested.connect(_flush_preferences)
	options.quality_preset_change_requested.connect(_save_quality_preset)
	options.msaa_change_requested.connect(_save_graphics_preference.bind(&"msaa"))
	options.shadow_distance_change_requested.connect(_save_slider_graphics_preference.bind(&"shadow_distance"))
	options.shadow_quality_change_requested.connect(_save_graphics_preference.bind(&"shadow_quality"))
	options.render_scale_change_requested.connect(_save_slider_graphics_preference.bind(&"render_scale"))
	options.shadows_enabled_change_requested.connect(_save_graphics_preference.bind(&"shadows_enabled"))
	options.fps_cap_change_requested.connect(_save_graphics_preference.bind(&"fps_cap"))
	options.window_size_change_requested.connect(_save_graphics_preference.bind(&"window_size"))


func _save_preference(value: Variant, key: StringName) -> void:
	_preferences.write(key, value)
	# The window mode and VSync are display-wide: only touch the one that changed,
	# never on every slider tick and never one setting from the other's control.
	if key == &"fullscreen":
		apply_fullscreen(_preferences.read(&"fullscreen"))
		if _preferences.read(&"fullscreen"):
			_set_window_size_hint_visible(_preferences.has_key(&"window_size"))
		elif _preferences.has_key(&"window_size"):
			var window_size_applied := apply_saved_window_size(_preferences)
			_set_window_size_hint_visible(not window_size_applied and _window_size_mode_blocks_resize())
		else:
			_set_window_size_hint_visible(false)
	elif key == &"vsync":
		apply_vsync(_preferences.read(&"vsync"))
	_apply_preferences()


## A quality preset writes every knob it owns, so the file and the screen agree.
func _save_quality_preset(preset: StringName) -> void:
	if _preferences.write_preset(preset):
		_apply_preferences()


## One graphics knob moved: it no longer matches a preset, so mark the rest custom.
func _save_graphics_preference(value: Variant, key: StringName) -> void:
	if not _preferences.set_graphics_value(key, value):
		return
	_preferences.flush()
	_sync_graphics_option_controls(key)
	_apply_graphics_option(key)


func _save_slider_graphics_preference(value: Variant, key: StringName) -> void:
	if not _preferences.set_graphics_value(key, value):
		return
	_sync_graphics_option_controls(key)
	_apply_graphics_option(key)


func _sync_graphics_option_controls(key: StringName) -> void:
	for menu: Control in [_title, _pause]:
		var options := _embedded_options(menu)
		if options == null:
			continue
		options.set_quality_preset(PlayerPreferences.CUSTOM_PRESET)
		match key:
			&"msaa":
				options.set_msaa(int(_preferences.read(key)))
			&"shadow_distance":
				options.set_shadow_distance(float(_preferences.read(key)))
			&"shadow_quality":
				options.set_shadow_quality(int(_preferences.read(key)))
				options.set_shadows_enabled(bool(_preferences.read(&"shadows_enabled")))
			&"render_scale":
				options.set_render_scale(float(_preferences.read(key)))
			&"shadows_enabled":
				options.set_shadows_enabled(bool(_preferences.read(key)))
			&"fps_cap":
				options.set_fps_cap(int(_preferences.read(key)))
			&"window_size":
				options.set_window_size(Vector2i(_preferences.read(key)))


func _apply_graphics_option(key: StringName) -> void:
	if key == &"window_size":
		var window_size_applied := apply_window_size(Vector2i(_preferences.read(key)))
		_set_window_size_hint_visible(not window_size_applied and _window_size_mode_blocks_resize())
	else:
		PlayerPreferences.apply_graphics_setting(
			get_viewport(), _active_shadow_lights(), key, _preferences.read(key), _active_shadow_receivers())
	if key in [&"msaa", &"render_scale"]:
		_apply_title_quality()
	if key in [&"shadow_distance", &"shadow_quality", &"shadows_enabled"]:
		PlayerPreferences.apply_shadow_distance(
			_active_shadow_receivers(),
			float(_preferences.read(&"shadow_distance")),
			bool(_preferences.read(&"shadows_enabled")))
	if key in [&"shadow_quality", &"shadows_enabled"] and is_instance_valid(_viewmodel):
		_viewmodel.set_flashlight_shadows(
			int(_preferences.read(&"shadow_quality")) >= 2 and bool(_preferences.read(&"shadows_enabled")))


## The room behind the title is drawn in its own SubViewport, like the cinematics.
func _apply_title_quality() -> void:
	_title.set_render_quality(int(_preferences.read(&"msaa")), float(_preferences.read(&"render_scale")))


func _apply_preferences() -> void:
	for channel: StringName in OPTIONS_MENU.CHANNELS:
		var volume := clampf(_preferences.read(channel), 0.0, 1.0)
		_audio.set_channel_volume(channel, volume)
		_title.set_volume(channel, volume)
		_pause.set_volume(channel, volume)
	var sensitivity := clampf(_preferences.read(&"sensitivity"), 0.25, 2.0)
	var fov := float(_preferences.read(&"fov"))
	var scale := clampf(_preferences.read(&"ui_scale"), PlayerPreferences.UI_SCALE_MIN, PlayerPreferences.UI_SCALE_MAX)
	var subtitles: bool = _preferences.read(&"subtitles")
	var reduced: bool = _preferences.read(&"reduce_motion")
	var bar_values: bool = _preferences.read(&"bar_values")
	var invert_y: bool = _preferences.read(&"invert_y")
	var fullscreen: bool = _preferences.read(&"fullscreen")
	var vsync: bool = _preferences.read(&"vsync")
	var preset := StringName(_preferences.read(&"quality_preset"))
	var msaa := int(_preferences.read(&"msaa"))
	var shadow_distance := float(_preferences.read(&"shadow_distance"))
	var shadow_quality := int(_preferences.read(&"shadow_quality"))
	var render_scale := float(_preferences.read(&"render_scale"))
	var shadows_enabled := bool(_preferences.read(&"shadows_enabled"))
	var fps_cap := int(_preferences.read(&"fps_cap"))
	var window_size: Vector2i = _preferences.read(&"window_size")
	for menu: Control in [_title, _pause]:
		menu.set_mouse_sensitivity(sensitivity)
		menu.set_fov(fov)
		menu.set_ui_scale(scale)
		menu.set_subtitles(subtitles)
		menu.set_reduce_motion(reduced)
		menu.set_bar_values(bar_values)
		var embedded := _embedded_options(menu)
		if embedded != null:
			embedded.set_objective_markers(_preferences.read(&"objective_markers"))
			embedded.set_pad_sensitivity(_preferences.read(&"pad_sensitivity"))
			embedded.set_hold_toggle(_preferences.read(&"hold_toggle"))
		menu.set_invert_y(invert_y)
		menu.set_fullscreen(fullscreen)
		menu.set_vsync(vsync)
		var options := _embedded_options(menu)
		if options == null:
			continue
		options.set_quality_preset(preset)
		options.set_msaa(clampi(msaa, Viewport.MSAA_DISABLED, Viewport.MSAA_8X))
		options.set_shadow_distance(clampf(shadow_distance, 20.0, 120.0))
		options.set_shadow_quality(clampi(shadow_quality, 0, 2))
		options.set_render_scale(clampf(render_scale, 0.5, 1.0))
		options.set_shadows_enabled(shadows_enabled)
		options.set_fps_cap(fps_cap)
		options.set_window_size(window_size)
	hud.set_ui_scale(scale)
	hud.set_reduce_motion(reduced)
	_apply_bar_labels_mode()
	_audio.set_subtitles_enabled(subtitles)
	_subtitle_bar.set_ui_scale(scale)
	_loading.set_reduce_motion(reduced)
	_phone.reduce_motion = reduced
	_computer.reduce_motion = reduced
	_waste_screen.reduce_motion = reduced
	if is_instance_valid(_hallucinations):
		_hallucinations.set_reduce_motion(reduced)
	if is_instance_valid(_mission_tracker):
		_mission_tracker.set_reduce_motion(reduced)
		_mission_tracker.set_ui_scale(scale)
	if is_instance_valid(_objective_marker):
		_objective_marker.set_reduce_motion(reduced)
		_objective_marker.set_ui_scale(scale)
	_objective_driver.set_enabled(_preferences.read(&"objective_markers"))
	_apply_camera_preferences()
	_apply_graphics_preferences()


func _on_hold_toggle_changed(enabled: bool) -> void:
	_save_preference(enabled, &"hold_toggle")
	if is_instance_valid(_player):
		_player.set_hold_toggle(enabled)
	# A hold that was already running ends with the mode it started in.
	_cancel_office_hold()
	_use_held = false
	_use_key_down = false


func _on_objective_markers_changed(enabled: bool) -> void:
	_save_preference(enabled, &"objective_markers")
	_objective_driver.set_enabled(enabled)


## Points the objective marker at the next task's anchor. Cheap to call on every
## progress signal: the driver rescans the world only when the next task changes.
func _refresh_objective_anchor() -> void:
	if not is_instance_valid(_mission_manager):
		return
	var from := _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	_objective_driver.select_next(_mission_manager.get_current_mission(), _mission_manager.get_task_current, from)


## The marker shows only in the world view, toward a resolved anchor the player
## is not already looking at (TUT-001).
func _update_objective_marker(delta: float) -> void:
	var focused: Node = _player.get_focused_interactable() if is_instance_valid(_player) else null
	_objective_driver.update(_view == View.WORLD, _player_camera, focused, delta)


## The objective marker driver, for tests and tools.
func get_objective_driver() -> ObjectiveMarkerDriver:
	return _objective_driver


func _on_bar_values_changed(enabled: bool) -> void:
	_save_preference(enabled, &"bar_values")


## «Mostrar valores de barras»: the HUD bars keep their name and percentage on.
func _apply_bar_labels_mode() -> void:
	hud.set_bar_labels_mode(hud.BarLabelsMode.ALWAYS if _preferences.read(&"bar_values") else hud.BarLabelsMode.ON_CHANGE)


## The inventory and the item wheel are the player's "show details" moments: the bar
## labels stay on while either is open.
func _sync_bar_labels_hold() -> void:
	hud.set_bar_labels_held(_view == View.INVENTORY or not _wheel_slot.is_empty())


func _apply_camera_preferences() -> void:
	if is_instance_valid(_player):
		var sensitivity := clampf(_preferences.read(&"sensitivity"), 0.25, 2.0)
		_player.mouse_sensitivity = FpsController.DEFAULT_MOUSE_SENSITIVITY * sensitivity
		_player.set_field_of_view(float(_preferences.read(&"fov")))
		_player.set_invert_look_y(_preferences.read(&"invert_y"))
		_player.set_pad_sensitivity(float(_preferences.read(&"pad_sensitivity")))
		_player.set_hold_toggle(bool(_preferences.read(&"hold_toggle")))


## Applies MSAA, render scale and the sun/moon shadow profile. The world profile is
## mounted after the options are created (see _mount_world), so this runs again there.
func _apply_graphics_preferences() -> void:
	var viewport := get_viewport()
	PlayerPreferences.apply_graphics_setting(
		viewport, _cached_shadow_lights, &"fps_cap", _preferences.read(&"fps_cap"))
	if viewport == null:
		return
	_refresh_shadow_lights()
	_refresh_shadow_receivers()
	_apply_title_quality()
	PlayerPreferences.apply_graphics(
		viewport,
		_cached_shadow_lights,
		int(_preferences.read(&"msaa")),
		float(_preferences.read(&"shadow_distance")),
		int(_preferences.read(&"shadow_quality")),
		float(_preferences.read(&"render_scale")),
		bool(_preferences.read(&"shadows_enabled")),
		_cached_shadow_receivers)
	# The flashlight spot shadow is an extra depth pass; only high shadow quality
	# may enable it, and the player's global shadow toggle still applies.
	if is_instance_valid(_viewmodel):
		_viewmodel.set_flashlight_shadows(
			int(_preferences.read(&"shadow_quality")) >= 2 and bool(_preferences.read(&"shadows_enabled")))
	var sky_quality := _sky_quality_for_preset(StringName(_preferences.read(&"quality_preset")))
	if sky_quality >= 0 and is_instance_valid(_day_night_cycle) \
			and _day_night_cycle.has_method(&"set_sky_quality"):
		_day_night_cycle.set_sky_quality(sky_quality)


## The visual cycle accepts only the quality level, keeping preference storage
## and preset parsing in the session composition root.
func _sky_quality_for_preset(preset: StringName) -> int:
	match preset:
		&"low":
			return 0
		&"medium":
			return 1
		&"high":
			return 2
		&"epic":
			return 3
	return -1


## Refreshes the world light cache after a world mount or profile rebuild.
func _refresh_shadow_lights(tree: SceneTree = null) -> void:
	_cached_shadow_lights = _shadow_lights(tree)


## Refreshes the world shadow-receiver cache (such as MeadowForest) after a mount.
func _refresh_shadow_receivers(tree: SceneTree = null) -> void:
	_cached_shadow_receivers = _shadow_receivers(tree)


## Drops freed or detached instances without walking the world on a slider tick.
func _active_shadow_lights() -> Array[DirectionalLight3D]:
	var active: Array[DirectionalLight3D] = []
	for candidate: Variant in _cached_shadow_lights:
		if not is_instance_valid(candidate) or not candidate is DirectionalLight3D:
			continue
		var light := candidate as DirectionalLight3D
		if light.is_inside_tree():
			active.append(light)
	_cached_shadow_lights = active
	return active


func _active_shadow_receivers() -> Array[Node]:
	var active: Array[Node] = []
	for candidate: Variant in _cached_shadow_receivers:
		if not is_instance_valid(candidate) or not candidate is Node:
			continue
		var receiver := candidate as Node
		if receiver.is_inside_tree() and not receiver.is_queued_for_deletion():
			active.append(receiver)
	_cached_shadow_receivers = active
	return active


## The profile's shadow-casting sun and moon, wherever the world mounted it.
func _shadow_lights(tree: SceneTree = null) -> Array[DirectionalLight3D]:
	var lights: Array[DirectionalLight3D] = []
	var active_tree := tree if tree != null else get_tree()
	if active_tree == null:
		return lights
	for profile: Node in active_tree.get_nodes_in_group(&"vibeliving_visual_profile"):
		if not is_instance_valid(profile) or profile.is_queued_for_deletion():
			continue
		for child: Node in profile.find_children("*", "DirectionalLight3D", true, false):
			var light := child as DirectionalLight3D
			if light != null and not lights.has(light):
				lights.append(light)
	if lights.is_empty() and is_instance_valid(_day_night):
		for child: Node in _day_night.find_children("*", "DirectionalLight3D", true, false):
			var fallback_light := child as DirectionalLight3D
			if fallback_light != null and not lights.has(fallback_light):
				lights.append(fallback_light)
	return lights


## World nodes that adjust shadow casters when the active preset or shadow
## distance changes (for example MeadowForest).
func _shadow_receivers(tree: SceneTree = null) -> Array[Node]:
	var receivers: Array[Node] = []
	var active_tree := tree if tree != null else get_tree()
	if active_tree == null:
		return receivers
	for candidate: Node in active_tree.get_nodes_in_group(PlayerPreferences.SHADOW_DISTANCE_RECEIVER_GROUP):
		if not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
			continue
		if candidate.has_method(&"apply_shadow_distance") and not receivers.has(candidate):
			receivers.append(candidate)
	return receivers


## True when the driver has a real window: the headless driver must never receive
## window-mode or VSync calls (they would error and fail the smoke test).
static func display_applies(driver_name: String) -> bool:
	return driver_name != "headless"


## True when a script launched the game (`-s`/`--script`, as the FPS benchmark
## does). Those runs set the window themselves before mounting the scene.
static func startup_display_is_script_owned(args: PackedStringArray = PackedStringArray()) -> bool:
	var effective := args if not args.is_empty() else OS.get_cmdline_args()
	return effective.has("-s") or effective.has("--script")


## Applies both display options (startup); each one only touches its own setting.
static func apply_display_preferences(fullscreen: bool, vsync: bool, driver_name: String = "") -> void:
	apply_fullscreen(fullscreen, driver_name)
	apply_vsync(vsync, driver_name)


## Windowed/fullscreen through DisplayServer, only when the mode actually changes.
static func apply_fullscreen(fullscreen: bool, driver_name: String = "") -> void:
	var driver := driver_name if not driver_name.is_empty() else DisplayServer.get_name()
	if not display_applies(driver):
		return
	var mode := DisplayServer.window_get_mode()
	var is_fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen and not is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and mode != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## Applies a saved size only when a player selected one.
func apply_saved_window_size(preferences: PlayerPreferences, driver_name: String = "") -> bool:
	if not preferences.has_key(&"window_size"):
		return false
	return apply_window_size(Vector2i(preferences.read(&"window_size")), driver_name)


## Keeps the requested window inside a screen's usable area and centres it.
func window_rect_for_usable_rect(requested_size: Vector2i, usable_rect: Rect2i) -> Rect2i:
	if usable_rect.size.x <= 0 or usable_rect.size.y <= 0:
		return Rect2i(usable_rect.position, Vector2i.ZERO)
	var size := Vector2i(
		clampi(requested_size.x, 1, usable_rect.size.x),
		clampi(requested_size.y, 1, usable_rect.size.y))
	var position := usable_rect.position + Vector2i(
		(usable_rect.size.x - size.x) / 2,
		(usable_rect.size.y - size.y) / 2)
	return Rect2i(position, size)


func window_mode_allows_resize(mode: int) -> bool:
	return mode == DisplayServer.WINDOW_MODE_WINDOWED


func _window_size_mode_blocks_resize() -> bool:
	var driver := DisplayServer.get_name()
	return display_applies(driver) and not window_mode_allows_resize(DisplayServer.window_get_mode())


## Applies a selected size only when a real window is in windowed mode.
func apply_window_size(size: Vector2i, driver_name: String = "") -> bool:
	var driver := driver_name if not driver_name.is_empty() else DisplayServer.get_name()
	if not display_applies(driver) or not window_mode_allows_resize(DisplayServer.window_get_mode()):
		return false
	var requested := size if PlayerPreferences.WINDOW_SIZE_OPTIONS.has(size) else Vector2i(1920, 1080)
	var geometry := window_rect_for_usable_rect(
		requested, DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()))
	if geometry.size == Vector2i.ZERO:
		return false
	if DisplayServer.window_get_size() != geometry.size:
		DisplayServer.window_set_size(geometry.size)
	if DisplayServer.window_get_position() != geometry.position:
		DisplayServer.window_set_position(geometry.position)
	return true


## Vertical sync through DisplayServer, only when it actually changes.
static func apply_vsync(vsync: bool, driver_name: String = "") -> void:
	var driver := driver_name if not driver_name.is_empty() else DisplayServer.get_name()
	if not display_applies(driver):
		return
	var desired_vsync := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != desired_vsync:
		DisplayServer.window_set_vsync_mode(desired_vsync)


func _set_view(view: View) -> void:
	if _view == View.COMPUTER and view not in [View.COMPUTER, View.PAUSE]:
		_pending_employee_takeover_unit = -1
	if _view == View.PHONE and view != View.PHONE:
		_set_scrolltok(false)
	if view not in [View.WASTE_STATION, View.PAUSE]:
		_stop_waste_session()
	if view != View.WORLD and _is_furnishing():
		_cancel_furnishing()
	if view != View.WORLD and is_instance_valid(_placing_station):
		_finish_station_install()
	_view = view
	# A press that changes the view (E opens the phone or the shop) leaves no held
	# state behind; the next use in the world must start fresh. The key release that
	# follows is ignored outside the world, so the toggle edge detector resets too.
	_use_held = false
	_use_key_down = false
	hud.set_timing_band_active(view == View.COMPUTER)  # keep the vibecoding bar readable only there
	if view != View.WORLD and is_instance_valid(_player):
		# A pause during a sprint must show the base FOV and let the options
		# slider preview the configured value instead of the 1.10x boost.
		_player.set_run_fov_active(false)
		_player.set_field_of_view(float(_preferences.read(&"fov")))
	if is_instance_valid(_sun_glare):
		_sun_glare.visible = view == View.WORLD
		if view != View.WORLD:
			_sun_glare.reset()
	if physical_displays:
		_phone_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if view == View.PHONE else SubViewport.UPDATE_DISABLED
		_tv_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if view == View.WASTE_STATION else SubViewport.UPDATE_DISABLED
		if view != View.PHONE:
			if is_instance_valid(_physical_phone_mesh):
				_viewmodel.lower_phone_ui(_physical_phone_mesh)
				_viewmodel.set_phone_focus(null, 0.0, false)
				_phone.set_scrolltok_focus(0.0)
			_scrolltok_focus = 0.0
			_physical_phone_mesh = null
			_phone_press_uv = Vector2(-2, -2)
			if is_instance_valid(_viewmodel):
				_viewmodel.get_display_camera().fov = 49.5
		if view != View.WASTE_STATION and _tv_camera_active:
			_player_camera.transform = _saved_camera_pose
			_tv_camera_active = false
			if is_instance_valid(_tv_surface):
				_tv_surface.material_override = _tv_idle_material
			_tv_idle_material = null
	_title.visible = view == View.TITLE
	# Outside the title the card must not stay on screen or consume input (Esc, Enter).
	if view != View.TITLE and is_instance_valid(_content_warning):
		_content_warning.hide()
	_pause.visible = view == View.PAUSE
	_phone.visible = view == View.PHONE
	_computer.visible = view == View.COMPUTER
	_shop.visible = view == View.SHOP
	_waste_screen.visible = view == View.WASTE_STATION
	if is_instance_valid(_inventory_ui):
		_inventory_ui.visible = view == View.INVENTORY
	_prompt.hide()
	if is_instance_valid(_purchase_notice) and view != View.WORLD:
		_purchase_notice.hide()
	hud.set_reticle_view_active(view == View.WORLD)
	_sync_bar_labels_hold()
	hud.visible = view in [View.WORLD, View.PHONE, View.COMPUTER, View.SHOP, View.MEETING, View.MISSION_BRIEFING]
	# The held physical phone hides only the HUD panels: sleep, stress and dopamine
	# keep coloring the view while the player looks at it.
	hud.set_panels_visible(not (physical_displays and view == View.PHONE))
	var console_open := is_instance_valid(_debug_console) and _debug_console.is_open()
	hud.set_quick_access_input_enabled(view == View.WORLD and not console_open)
	if is_instance_valid(_player):
		var dialogue_open := is_instance_valid(_npc_talk) and _npc_talk.visible
		_player.set_input_enabled(view == View.WORLD and not console_open and not dialogue_open)
	if is_instance_valid(_viewmodel):
		if view == View.WORLD:
			_sync_quick_viewmodel()
		elif view != View.CONSOLE_GESTURE and not (physical_displays and view in [View.PHONE, View.WASTE_STATION]):
			# Equipping hands frees the model that would emit throw_finished,
			# so an in-flight throw is completed before the view changes.
			if _viewmodel.is_throwing():
				_finish_consumable()
			elif _inventory.discard_empty_consumables():
				_refresh_quick_inventory()
				hud.set_selected_quick_slot(&"")
			_viewmodel.equip(&"hands")
			_viewmodel.hide()
	session.clock.set_process(CLOCK_RUNS_IN_VIEW.get(view, false))
	_sync_mission_tracker_visibility()
	_sync_subtitle_visibility()
	view_changed.emit(view)


## Subtitles follow what the player hears, so they hide on the title and under the pause
## menu and come back with the world.
func _sync_subtitle_visibility() -> void:
	if not is_instance_valid(_subtitle_bar):
		return
	var hidden := _view == View.TITLE or _view == View.PAUSE
	_subtitle_bar.visible = not hidden
	if hidden:
		_subtitle_bar.clear()


## The tracker stays visible beside the phone, the inventory and the computer; other
## overlays block it.
func _sync_mission_tracker_visibility() -> void:
	if not is_instance_valid(_mission_tracker):
		return
	var console_open := is_instance_valid(_debug_console) and _debug_console.is_open()
	var docked := _view in TRACKER_DOCKED_VIEWS
	_mission_tracker.set_blocked(
		(_view != View.WORLD and not docked) or hud.is_employee_panel_open() or console_open
		or _pending_mission_briefing() != null
	)
	_mission_tracker.set_overlay_open(docked, _tracker_free_width())


## Room between the screen edge and the view the docked tracker sits beside: the inventory
## panel or the computer monitor, both centered. The tracker narrows to it, then collapses
## to a compact form, then hides (see [method MissionTracker.set_overlay_open]).
## 0 = no limit (the phone keeps its own side).
func _tracker_free_width() -> float:
	var screen := get_viewport().get_visible_rect().size.x
	var ui_scale := clampf(_preferences.read(&"ui_scale"), PlayerPreferences.UI_SCALE_MIN, PlayerPreferences.UI_SCALE_MAX)
	if _view == View.COMPUTER:
		return computer_tracker_free_width(screen, ui_scale)
	if _view != View.INVENTORY or not is_instance_valid(_inventory_ui):
		return 0.0
	var panel := _inventory_ui.get_node_or_null(^"Center/Panel") as Control
	if panel == null:
		return 0.0
	return maxf((screen - panel.get_combined_minimum_size().x) * 0.5 - 48.0, 1.0)


## Pixels left for the docked tracker between the screen edge and the centered monitor of
## the computer view, once its own left margin and a gap to the monitor are kept. Never
## 0, which would mean "no limit": a monitor that fills the screen yields 1.0, and the
## tracker hides.
static func computer_tracker_free_width(viewport_width: float, ui_scale: float) -> float:
	var strip: float = (viewport_width - COMPUTER_SCREEN_SCRIPT.SCREEN_SIZE.x) * 0.5
	return maxf(strip - (MissionTracker.LEFT_MARGIN + 24.0) * ui_scale, 1.0)


## Key cap text for a tracker task: the binding of the device in use. An action outside
## the remappable list, or without a binding on the pad, shows its keyboard or mouse
## binding from the InputMap, so the sentence never loses its key.
func _tracker_glyph(action: StringName) -> String:
	var glyph := action_glyph(action)
	if glyph != "?":
		return glyph
	if InputMap.has_action(action):
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				return ControlsRemap.describe(event)
	return ""


func _pending_mission_briefing() -> MissionTaskData:
	if not is_instance_valid(_mission_manager):
		return null
	return _mission_manager.pending_briefing()


## Screen rect a briefing step highlights: a HUD bar, the quick access bar, or
## the reticle for something in the world or on the phone (T-512).
func _briefing_target_rect(target: StringName) -> Rect2:
	if target == &"quick_access":
		var quick := hud.get_node_or_null(^"QuickAccess") as Control
		if quick != null and quick.is_visible_in_tree():
			return quick.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, quick.size)
	elif target != &"reticle":
		var bar: Rect2 = hud.get_bar_tour_rect(target)
		if bar.has_area():
			return bar
	var center := get_viewport().get_visible_rect().get_center()
	return Rect2(center - Vector2(70, 70), Vector2(140, 140))


func _maybe_show_mission_briefing() -> void:
	if _view != View.WORLD or _fade_running or (is_instance_valid(_debug_console) and _debug_console.is_open()) \
			or (is_instance_valid(_npc_talk) and _npc_talk.visible) \
			or _is_furnishing() or (is_instance_valid(_player) and _player.is_holding()) or _use_held \
			or is_instance_valid(_placing_station) or not _wheel_slot.is_empty() \
			or _daily_pending != null or _sequence_active() \
			or (is_instance_valid(_client_visits.visitor) and _client_visits.visitor.is_seated()):
		return
	var task := _pending_mission_briefing()
	if task == null:
		return
	var dialog := MissionBriefing.new()
	dialog.name = "MissionBriefing"
	dialog.theme = hud.theme
	var acknowledge := func() -> void:
		_mission_manager.acknowledge_briefing(task)
		_set_view(View.WORLD)
		dialog.queue_free()
	dialog.completed.connect(acknowledge)
	app.presentation_mount.add_child(dialog)
	dialog.setup(task.briefing_steps, _briefing_target_rect)
	_set_view(View.MISSION_BRIEFING)


## Pause → Título (concept B, 7/12): back to the title without saving; the day is
## lost, as the pause warns (the game only saves when sleeping).
func _back_to_title() -> void:
	# A sleep in this same frame has only queued its autosave; the reload frees it.
	session.flush_autosave()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _quit_game() -> void:
	session.flush_autosave()
	get_tree().quit()


func _pause_game() -> void:
	if _view != View.PAUSE:
		_pause_resume_view = _view
		_pause_resume_scrolltok = _view == View.PHONE and _scrolltok
	# The cached verdict: opening the pause must not parse the save (A25-016). Load rechecks the file.
	_pause.set_can_load_game(session.save_service.get_cached_status() == SaveService.Status.READY)
	_pause.show_main()
	_set_view(View.PAUSE)
	get_tree().paused = true


## Reloads the scene and continues from the save through the title's Continue
## path, so furniture, stations, the player, ScrollTok and the clock are rebuilt
## exactly as a Continue builds them. If the load then fails, the player lands
## on the title with the save marked as damaged, as after a failed Continue.
func _load_game_from_pause() -> void:
	if _view != View.PAUSE:
		return
	if not session.save_service.can_continue():
		_pause.set_can_load_game(false)
		return
	_continue_after_reload = save_path
	get_tree().paused = false
	if get_tree().reload_current_scene() != OK:
		_continue_after_reload = ""
		get_tree().paused = true
		_pause.set_can_load_game(false)


func _resume() -> void:
	if _view != View.PAUSE:
		return
	var resume_view: View = _pause_resume_view if _pause_resume_view != View.PAUSE else View.WORLD
	var resume_scrolltok := _pause_resume_scrolltok
	_pause_resume_view = View.WORLD
	_pause_resume_scrolltok = false
	get_tree().paused = false
	match resume_view:
		View.PHONE:
			_open_phone()
			if resume_scrolltok:
				_set_scrolltok(true)
		View.WASTE_STATION:
			_open_waste_station(false)
		View.CONSOLE_GESTURE:
			_set_view(View.WORLD)
			_on_interaction(&"wastestation", &"resume", null)
		_:
			_set_view(resume_view)


func _open_phone() -> void:
	_set_view(View.PHONE)
	if is_instance_valid(_viewmodel):
		_phone.set_flashlight_state(_viewmodel.is_flashlight_on())
	# Physical displays keep the viewmodel when entering PHONE, so the guard
	# inside _set_view does not run for them.
	if _viewmodel.is_throwing():
		_finish_consumable()
	if physical_displays:
		var equipped: StringName = _viewmodel.get_equipped_item()
		if equipped.begins_with("phone_"):
			_physical_phone_item = equipped
			_refresh_slot_previews()
		_physical_phone_mesh = _viewmodel.show_phone_ui(_physical_phone_item, _phone_viewport.get_texture())
		_viewmodel.get_display_camera().fov = 40.0
		return


func _on_phone_raised() -> void:
	if _view == View.PHONE and _phone.get_current_app() == &"scrolltok":
		_set_scrolltok(true)


## The Linterna app asked for the camera light. The viewmodel keeps it off unless a
## phone is equipped, so the app mirrors the effective state back.
func _on_phone_flashlight_requested(on: bool) -> void:
	if not is_instance_valid(_viewmodel):
		return
	_viewmodel.set_flashlight(on)
	_phone.set_flashlight_state(_viewmodel.is_flashlight_on())
	_audio.play_cue(&"ui_click")


## The defaults keep zero-argument emitters (older tests and tools) working.
func _submit_profile(display_name := "", headline := "") -> void:
	_milestones.profile_submitted = true
	_milestones.profile_name = display_name
	_milestones.profile_headline = headline
	_phone.set_linkedout_profile_sent(true)
	_complete_profile_scene()


## S02 ends once the LinkedOut profile is sent and Crews holds a first offer.
func _complete_profile_scene() -> void:
	if _milestones.profile_submitted and not contracts.get_contract_ids().is_empty():
		_milestones.mark_scene(RunMilestones.SCENE_PROFILE)


## A late close from a screen that is no longer on top (e.g. during a cinematic
## or a meeting) must not hand control back.
func _close_overlay() -> void:
	if _view not in [View.PHONE, View.SHOP, View.WASTE_STATION]:
		return
	_set_view(View.WORLD)


func _on_focus(id: StringName, _kind: StringName, text: String) -> void:
	if _is_furnishing():
		return
	if id == &"waste_display":
		if physical_displays:
			var key := action_glyph(&"assign_waste_display")
			if key == "?":
				key = action_glyph_on(&"assign_waste_display", InputBindings.KEYBOARD)
			text += "  |  %s · Asignar WasteStation" % key
		hud.set_reticle_focus(text)
	elif id == &"pickup":
		if _focused_office_desk() != 0:
			text = "Mantén %s · Asignar empleado" % action_glyph_on(&"assign", InputBindings.KEYBOARD)
		else:
			text = ""
		text = _with_store_hint(text)
		hud.clear_reticle_focus()
	else:
		if _focused_office_desk() != 0:
			text = "%s  |  Mantén %s · Asignar empleado" % [text, action_glyph_on(&"assign", InputBindings.KEYBOARD)]
		text = _with_store_hint(text)
		hud.set_reticle_focus(text)
	_focus_id = id
	_focus_text = text
	_focus_price = _player.get_focused_prompt_price()
	_refresh_focus_prompt()
	_prompt.visible = _view == View.WORLD and not text.is_empty()


## Placed furniture that holding interact stores says so in its prompt (A04-004).
func _with_store_hint(text: String) -> String:
	var target: WorldInteractable = _player.get_focused_interactable()
	if target == null or not target.has_meta(&"hold_seconds") or not target.has_meta(&"furniture_unit"):
		return text
	return FurnitureFeedback.with_store_hint(text, action_glyph(&"interact"))


func _refresh_focus_prompt() -> void:
	var shortfall: bool = _focus_id == &"shop_product" and _focus_text.begins_with("Te faltan ")
	if shortfall:
		_prompt.text = _focus_text
		_prompt.add_theme_color_override(&"font_color", PURCHASE_ERROR_COLOR)
	else:
		_prompt.remove_theme_color_override(&"font_color")
	if _focus_text.is_empty():
		_prompt.text = ""
		_prompt.set_price("", 0)
		return
	if not shortfall:
		_prompt.text = _focus_text if _focus_id == &"pickup" else "%s · %s" % [action_glyph(&"interact"), _focus_text]
	_prompt.set_price(_prompt.text, _focus_price)


## Name of the key or pad button bound to [param action] for the device in use.
func action_glyph(action: StringName) -> String:
	return action_glyph_on(action, InputBindings.PAD if _using_pad else InputBindings.KEYBOARD)


## Name of the binding of [param action] on [param device] (keyboard or pad).
func action_glyph_on(action: StringName, device: StringName) -> String:
	var row: Dictionary = _input_bindings.get_bindings().get(action, {})
	var event: InputEvent = row.get(device)
	return ControlsRemap.describe(event) if event != null else "?"


func is_using_pad() -> bool:
	return _using_pad


func _track_input_device(event: InputEvent) -> void:
	var pad: bool = _using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > PAD_SWITCH_DEADZONE):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if pad != _using_pad:
		_using_pad = pad
		_refresh_focus_prompt()
		input_device_changed.emit(pad)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		_using_pad = true
		_refresh_focus_prompt()
		input_device_changed.emit(true)
		_flash_prompt("Mando conectado: %s" % Input.get_joy_name(device))
	elif Input.get_connected_joypads().is_empty():
		_using_pad = false
		_refresh_focus_prompt()
		input_device_changed.emit(false)
		_flash_prompt("Mando desconectado")


## A short notice in the prompt line; the focus prompt comes back afterwards.
func _flash_prompt(text: String) -> void:
	if not is_instance_valid(_prompt):
		return
	_prompt.text = text
	_prompt.show()
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(_prompt) or _prompt.text != text:
		return
	if _focus_text.is_empty() or _view != View.WORLD:
		_prompt.hide()
	else:
		_refresh_focus_prompt()


func _on_unfocus(_id: StringName) -> void:
	hud.clear_reticle_focus()
	_focus_id = &""
	_focus_text = ""
	_focus_price = 0
	_prompt.hide()


func reset_player_position(at_center := false) -> void:
	if _is_furnishing():
		_cancel_furnishing()
	if is_instance_valid(_player) and _player.is_lying():
		_player.wake_up()
	elif is_instance_valid(_player) and _player.is_seated():
		_player.stand_up()
	var marker := _world.get_node("PlayerReset" if at_center else "Spawn") as Marker3D
	_player.reset_pose(marker.global_transform)
	if _world.has_method(&"refresh_interior_culling"):
		_world.call(&"refresh_interior_culling")


func _mount_furnishing() -> void:
	_furniture_placement = FURNITURE_PLACEMENT.new()
	_world.add_child(_furniture_placement)
	_furniture_placement.setup(_world, _player, _player_camera)
	_furniture_placement.confirmed.connect(_confirm_furniture)
	_furniture_placement.rejected.connect(func(_reason: StringName) -> void: _audio.play_cue(&"ui_error"))
	_furniture_hint = _mount(PROMPT) as Label
	_furniture_hint.offset_top += 36
	_furniture_hint.offset_bottom += 36
	_furniture_hint.hide()
	_inventory_ui = INVENTORY_UI.instantiate()
	_inventory_ui.theme = hud.theme
	_inventory_ui.show_store_action = false
	_inventory_ui.hide()
	_inventory_ui.set_hotbar_size(hud.get_quick_slot_ids().size())
	app.presentation_mount.add_child(_inventory_ui)
	_inventory_ui.close_requested.connect(_set_view.bind(View.WORLD))
	_inventory_ui.hotbar_assign_requested.connect(_assign_quick_item)
	_inventory_ui.place_requested.connect(_start_furnishing)
	if _world.has_method(&"starting_furniture"):
		_inventory.furnish_starting_home(_world.starting_furniture())
	var placements := _inventory.placed_furniture()
	var house := _world.get_node_or_null(^"House") as Node3D
	for unit: int in placements:
		var product := _inventory.item_product(unit)
		if _is_placeable(product):
			var pose: Transform3D = placements[unit]
			var wall_mounted := _inventory.is_placed_on_wall(unit)
			if _world.has_method(&"resolve_saved_furniture_pose"):
				var adjusted: Transform3D = _world.resolve_saved_furniture_pose(product, pose)
				if adjusted != pose:
					_inventory.store_furniture(unit)
					_inventory.place_furniture(unit, adjusted, wall_mounted)
					pose = adjusted
			var model: Node3D = _world.mount_furniture(product, pose, wall_mounted)
			_placed_furniture[unit] = model
			_tag_furniture_hold(model, unit)
			if product in SCREEN_PRODUCTS:
				var panel := model.get_meta(&"screen_surface", null) as MeshInstance3D
				if panel != null:
					_screen_units[unit] = panel
					if product == &"televisor" and house != null \
							and model.global_position.distance_to(house.global_position) < 4.0:
						panel.set_meta(&"default_waste_display", true)
	_restore_default_display()
	_refresh_office_layout()


func _is_placeable(product: StringName) -> bool:
	return is_instance_valid(_furniture_placement) and _world.can_furnish(product)


func _is_furnishing() -> bool:
	return is_instance_valid(_furniture_placement) and _furniture_placement.item != 0


func _quick_item_name(product: StringName) -> String:
	match product:
		&"":
			return "Vacío"
		&"phone":
			return "Celular"
		&"vaper":
			return "Vapeador"
		_:
			return _inventory.product_name(product)


func _configure_inventory() -> void:
	var items: Array[Dictionary] = [_inventory_entry(&"phone", "Celular",
		"Se usa desde el acceso rápido o con %s." % action_glyph(&"open_phone"), 1, false)]
	var vapers := 0
	for tier in range(1, 4):
		vapers += _inventory.available_units(StringName("vaper_nivel_%d" % tier)).size()
	var equipped := _inventory.quick_items()
	if vapers > 0:
		items.append(_inventory_entry(&"vaper", "Vapeador",
			"Usa el mejor vapeador que tengas.", vapers, false))
	var owned := _inventory.owned_products()
	# Sorted for the grid: carried items (phones, vapers, consumables) first, then the
	# furniture, each group by name.
	owned.sort_custom(func(a: StringName, b: StringName) -> bool:
		var group_a := 1 if _is_placeable(a) else 0
		var group_b := 1 if _is_placeable(b) else 0
		if group_a != group_b:
			return group_a < group_b
		return _quick_item_name(a).naturalnocasecmp_to(_quick_item_name(b)) < 0)
	for product in owned:
		var available := _inventory.available_units(product).size()
		if available == 0:
			continue
		items.append(_inventory_entry(product, _quick_item_name(product),
			_product_description(product), available, _is_placeable(product)))
	var stocked_ids := items.map(func(entry: Dictionary) -> StringName: return entry.id)
	for index in equipped.size():
		if equipped[index] not in stocked_ids:
			equipped[index] = &""
	_inventory_ui.set_reduce_motion(_preferences.read(&"reduce_motion"))
	_inventory_ui.set_items(items)
	_inventory_ui.set_hotbar(equipped)


func _inventory_entry(id: StringName, title: String, description: String, count: int,
		placeable: bool, product: StringName = id) -> Dictionary:
	return {"id": id, "display_name": title, "description": description, "count": count,
		"placeable": placeable and count > 0, "model": _product_model(product),
		"stand_flat": product == &"papas"}


func _product_description(product: StringName) -> String:
	if _product_descriptions.is_empty():
		for data: ShopItemData in _content.shop_catalog():
			_product_descriptions[data.id] = data.description
	if not String(_product_descriptions.get(product, "")).is_empty():
		return _product_descriptions[product]
	var available := _inventory.available_units(product).size()
	return "%d disponible(s) en el inventario" % available


func _product_model(product: StringName) -> Resource:
	match product:
		&"phone":
			return SLOT_MODELS.get(_physical_phone_item, SLOT_MODELS[&"phone_tier1"])
		&"celular_nivel_2":
			return SLOT_MODELS[&"phone_tier2"]
		&"celular_nivel_3":
			return SLOT_MODELS[&"phone_tier3"]
		&"vaper":
			var tier := _current_vaper_tier()
			return SLOT_MODELS.get(StringName("vape_tier%d" % maxi(tier, 1)), SLOT_MODELS[&"vape_tier1"])
		&"vaper_nivel_1":
			return SLOT_MODELS[&"vape_tier1"]
		&"vaper_nivel_2":
			return SLOT_MODELS[&"vape_tier2"]
		&"vaper_nivel_3":
			return SLOT_MODELS[&"vape_tier3"]
		&"papas":
			return SLOT_MODELS[&"potato_chips"]
		&"speedmin":
			return SLOT_MODELS[&"speedmin"]
		&"wastestation":
			return load(PRODUCT_MODELS + "waste_station.glb")
	if _world.has_method(&"furniture_model"):
		return _world.furniture_model(product)
	return null


func _assign_quick_item(index: int, product: StringName) -> void:
	var before := _inventory.quick_items()
	_inventory.assign_quick_item(index, product)
	var after := _inventory.quick_items()
	if product != &"" and after != before:
		# One slot per item, as the inventory hotbar contract asks.
		for other in after.size():
			if other != index and after[other] == product:
				_inventory.assign_quick_item(other, &"")
	_refresh_quick_inventory()
	if is_instance_valid(_inventory_ui):
		_configure_inventory()


func _start_furnishing(product: StringName) -> void:
	if not _is_placeable(product):
		return
	var units := _inventory.available_units(product)
	if units.is_empty():
		return
	if is_instance_valid(_player) and _player.is_lying():
		_player.wake_up()
	_furniture_placement.start(units[0], product)
	_set_view(View.WORLD)
	_furniture_place_glyph = action_glyph(&"use_item")
	_furniture_left_glyph = action_glyph(&"rotate_left")
	_furniture_right_glyph = action_glyph(&"rotate_right")
	_furniture_hint.show()


func _handle_furniture_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_cancel"):
		_cancel_furnishing()
		_sync_quick_viewmodel()
		return true
	if event.is_action_pressed(&"rotate_left") and not event.is_echo():
		_furniture_placement.rotate_preview(1)
		return true
	if event.is_action_pressed(&"rotate_right") and not event.is_echo():
		_furniture_placement.rotate_preview(-1)
		return true
	if event.is_action_pressed(&"use_item") and not event.is_echo():
		if not _viewmodel.is_equipping():
			_furniture_placement.request_confirmation()
		return true
	return false


func _cancel_furnishing() -> void:
	_furniture_placement.cancel()
	_furniture_hint.hide()


func _confirm_furniture(unit: int, pose: Transform3D, wall_mounted := false) -> void:
	var product := _inventory.item_product(unit)
	if _inventory.place_furniture(unit, pose, wall_mounted):
		var model: Node3D = _world.mount_furniture(product, pose, wall_mounted)
		_placed_furniture[unit] = model
		_tag_furniture_hold(model, unit)
		if product in SCREEN_PRODUCTS:
			var panel := model.get_meta(&"screen_surface", null) as MeshInstance3D
			if panel != null:
				_screen_units[unit] = panel
				assign_waste_display(panel)
		elif product == &"wastestation":
			_sync_waste_console()
		_refresh_office_layout()
	_cancel_furnishing()
	_refresh_quick_inventory()
	_sync_quick_viewmodel()


func _on_hold_progress(_id: StringName, progress: float) -> void:
	if progress < 0.15:
		return
	_prompt.text = ""
	_prompt.set_hold_progress(inverse_lerp(0.15, 1.0, progress))
	_prompt.show()


func _on_hold_cancelled(_id: StringName) -> void:
	_prompt.set_hold_progress(-1.0)
	_refresh_focus_prompt()
	_prompt.visible = _view == View.WORLD and not _focus_text.is_empty()


func _on_hold_completed(_id: StringName, _kind: StringName, target: Node) -> void:
	_prompt.set_hold_progress(-1.0)
	var unit := int(target.get_meta(&"furniture_unit", 0)) if target != null else 0
	if unit != 0:
		if _store_furniture(unit):
			_prompt.text = "Mueble guardado en el inventario"
		else:
			_prompt.text = "Guarda primero los objetos que están encima"
		_prompt.show()


## Marks every interaction of a player-placed model as a hold-to-store target.
## Shop displays are never tagged.
func _tag_furniture_hold(model: Node3D, unit: int) -> void:
	var is_meeting_table := _inventory.item_product(unit) == &"mesa_reuniones"
	var storable := FurnitureFeedback.can_hold_to_store(_inventory.item_product(unit))
	var table: bool = is_meeting_table and _world.has_method(&"office_room_at") \
		and _world.office_room_at(model.global_position + Vector3.UP * 0.18) != &""
	var pickup_id := &"daily_table" if table else &"pickup"
	var pickup_prompt := "Iniciar reunión diaria · 09:00 a 13:00" if table else ("Guardar" if storable else "")
	var tagged := 0
	for target: WorldInteractable in model.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id in [&"shop_product", &"shop_ntronix", &"shop_d2"]:
			continue
		target.set_meta(&"furniture_unit", unit)
		if storable:
			target.set_meta(&"hold_seconds", FurnitureFeedback.HOLD_STORE_SECONDS)
		if is_meeting_table:
			target.set_meta(FpsController.INTERACTION_MAX_DISTANCE_META, FpsController.MEETING_INTERACTION_DISTANCE)
		tagged += 1
	var bodies := model.find_children("*", "StaticBody3D", true, false)
	for body: StaticBody3D in bodies:
		if WorldInteractable.find_for_collider(body) != null:
			continue
		# A model that cannot be stored and already has its own use (the PC) gets no
		# empty target on its body: the ray passes on to that use.
		if not storable and not table and tagged > 0:
			continue
		var pickup := WorldInteractable.new()
		pickup.interactable_id = pickup_id
		pickup.prompt_text = pickup_prompt
		pickup.collision_layer = 0
		pickup.collision_mask = 0
		pickup.monitoring = false
		pickup.set_meta(&"furniture_unit", unit)
		if storable:
			pickup.set_meta(&"hold_seconds", FurnitureFeedback.HOLD_STORE_SECONDS)
		if is_meeting_table:
			pickup.set_meta(FpsController.INTERACTION_MAX_DISTANCE_META, FpsController.MEETING_INTERACTION_DISTANCE)
		body.add_child(pickup)
	if bodies.is_empty() and tagged == 0:
		var pickup: WorldInteractable = _world._target(model, _world._bounds(model), pickup_id,
			pickup_prompt, Vector3(0.2, 0.2, 0.2))
		pickup.set_meta(&"furniture_unit", unit)
		if storable:
			pickup.set_meta(&"hold_seconds", FurnitureFeedback.HOLD_STORE_SECONDS)
		if is_meeting_table:
			pickup.set_meta(FpsController.INTERACTION_MAX_DISTANCE_META, FpsController.MEETING_INTERACTION_DISTANCE)


func _store_furniture(unit: int) -> bool:
	var model: Node3D = _placed_furniture.get(unit)
	if not is_instance_valid(model):
		return false
	if model == _daily_table or _daily_seats.has(model):
		return false
	if is_instance_valid(_client_visits.visitor) and _client_visits.visitor.reserves(model):
		_flash_prompt("Silla ocupada")
		return false
	var support: AABB = _world._bounds(model)
	for other_unit: int in _placed_furniture:
		if other_unit == unit or _inventory.is_placed_on_wall(other_unit):
			continue
		var other: Node3D = _placed_furniture[other_unit]
		var foot := model.to_local(other.global_position)
		if absf(foot.y - support.end.y) < 0.07 \
				and foot.x > support.position.x and foot.x < support.end.x \
				and foot.z > support.position.z and foot.z < support.end.z:
			if is_instance_valid(_inventory_ui):
				_inventory_ui.show_status("Guarda primero los objetos que están encima.")
			return false
	if not _inventory.store_furniture(unit):
		return false
	if _player.is_sitting_on(model):
		_player.stand_up()
	_placed_furniture.erase(unit)
	model.get_parent().remove_child(model)
	model.queue_free()
	_refresh_office_layout()
	if _screen_units.has(unit):
		var panel := _screen_units[unit]
		_screen_units.erase(unit)
		if is_instance_valid(panel) and panel == _tv_surface:
			_tv_surface = null
			_restore_default_display()
	_sync_waste_console()
	_refresh_quick_inventory()
	_configure_inventory()
	return true


func _on_interaction(id: StringName, _kind: StringName, target: Node) -> void:
	if _daily_pending != null:
		return
	match id:
		&"daily_table":
			_start_office_daily(int(target.get_meta(&"furniture_unit", 0)))
		&"waste_display":
			_cycle_screen_wallpaper(target as WorldInteractable)
		&"office_pay_box":
			_open_pay_box(target.get_meta(&"employee"))
		&"use_furniture_shower":
			# Read the reason before showering: shower() also refuses while a buff from
			# a full rumination bar is running, and that player has not showered yet.
			var buff_running := _wellbeing.is_buff_active()
			if not _wellbeing.shower():
				_flash_prompt(SHOWER_REFUSED_BUFF if buff_running else SHOWER_REFUSED_USED)
		&"use_furniture_wardrobe":
			_open_wardrobe(target.get_meta(&"wardrobe_model", null) as Node3D)
		&"bed":
			_begin_sleep(target)
		&"sit":
			if _player.is_seated():
				_player.stand_up()
				return
			var seat := target as WorldInteractable
			if seat != null and _view == View.WORLD:
				var unit := int(seat.get_meta(&"furniture_unit", 0))
				for marker: Node3D in _office_markers.values():
					if is_instance_valid(marker) and marker.get_meta(&"chair", 0) == unit:
						_flash_prompt("Silla ocupada")
						return
				var swivel: Node3D = null
				if seat.has_meta(&"seat_swivel"):
					swivel = seat.get_meta(&"seat_swivel") as Node3D
				var pose: Transform3D = seat.get_meta(&"seat_pose", Transform3D.IDENTITY)
				if _daily_seats.has(seat.get_parent()):
					_flash_prompt("Silla reservada para la reunión")
					return
				if is_instance_valid(_client_visits.visitor) and _client_visits.visitor.reserves(seat.get_parent() as Node3D):
					_flash_prompt("Silla ocupada")
					return
				_player.sit_at(pose, float(seat.get_meta(&"seat_eye", 1.15)), swivel, seat.get_parent() as Node3D)
		&"computer":
			_open_computer_actions(int(target.get_meta(&"furniture_unit", 0)) if target != null else 0)
		&"shop_d2":
			_open_shop(&"d2", "D2")
		&"shop_ntronix":
			_open_shop(&"ntronix", "Ntronix")
		&"shop_product":
			_buy_display_product(target as WorldInteractable)
		&"door_startup":
			_open_office(&"startup")
		&"door_enterprise":
			_open_office(&"enterprise")
		&"station_slot":
			_install_station(target as WorldInteractable)
		&"npc_talk":
			_open_npc_talk(target)
		&"client_visit":
			_open_client_visit(target)
		&"street_client":
			_open_street_client_offer(target)
		&"wastestation":
			if _view == View.WORLD and not is_instance_valid(_placing_station):
				if physical_displays and not is_instance_valid(_tv_surface):
					_prompt.text = "Compra una pantalla y asigna con %s" % action_glyph_on(&"assign_waste_display", InputBindings.KEYBOARD)
					return
				_set_view(View.CONSOLE_GESTURE)
				_viewmodel.show()
				if not _viewmodel.play_gesture(&"waste_station_controller"):
					_open_waste_station()
				else:
					_arm_console_gesture_timeout()


## A gesture whose clip never reports its end returns to the world (A01-023).
## The timer stops while the tree is paused, so a pause does not eat the clip.
func _arm_console_gesture_timeout() -> void:
	_console_gesture_serial += 1
	var seconds: float = _viewmodel.get_gesture_seconds() + 0.5
	get_tree().create_timer(seconds, false).timeout.connect(_end_stalled_console_gesture.bind(_console_gesture_serial))


func _end_stalled_console_gesture(serial: int) -> void:
	if serial == _console_gesture_serial and _view == View.CONSOLE_GESTURE:
		_set_view(View.WORLD)


## Schedules a face-to-face client visit, or brings them in immediately.
## Freelancer meetings are at home. Startup and Enterprise meetings are in that office.
func prepare_client_visit(immediate: bool, requested_place: StringName) -> Dictionary:
	if not is_instance_valid(_world):
		return {"ok": false, "output": "Entra al mundo primero (o ejecuta 'play')."}
	var place := ClientVisits.place_for_stage(progression.get_stage())
	if requested_place != &"":
		place = requested_place
	if place != &"home" and place != &"startup" and place != &"enterprise":
		return {"ok": false, "output": "Lugar inválido. Usa casa, startup o enterprise."}
	if place != &"home" and not progression.has_reached(place):
		return {"ok": false, "output": "Esa oficina todavía no es tuya. La visita en freelancer es en casa."}
	var active: Array[StringName] = contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	if active.is_empty():
		return {"ok": false, "output": "No hay un proyecto activo. Acepta uno con 'accept' o usa 'meeting'."}
	var project_id: StringName = active[0]
	var profile := _content.get_client(contracts.get_client_id(project_id))
	if profile == null:
		return {"ok": false, "output": "El proyecto activo no tiene un cliente en el catálogo."}
	var where := ClientVisits.place_label(place)
	if immediate:
		_client_visits.schedule(session.clock.get_day(), project_id, profile, place)
		if not _client_visits.spawn(_world, false):
			return {"ok": false, "output": "No se pudo sacar al cliente a la calle."}
		_listen_for_client()
		_stand_near_client()
		return {"ok": true, "output": "%s salió a caminar hacia %s. Hace falta una mesa y una silla para cada uno." % [profile.display_name, where]}
	var visit_day := session.clock.get_day()
	var hour := int(session.clock.get_hour())
	if hour >= ClientVisits.ARRIVE_HOUR or hour < GameClock.WAKE_HOUR:
		visit_day += 1
	_client_visits.schedule(visit_day, project_id, profile, place)
	if visit_day == session.clock.get_day():
		return {"ok": true, "output": "%s llega hoy a las 09:00 y ya va caminando hacia %s. Hace falta una mesa y una silla para cada uno." % [profile.display_name, where]}
	return {"ok": true, "output": "%s llega mañana a las 09:00. Sale antes y camina hasta %s. Hace falta una mesa y una silla para cada uno." % [profile.display_name, where]}


func _advance_client_visit() -> void:
	if not is_instance_valid(_world):
		return
	var clock := session.clock
	if not _sleeping:
		_street_client.tick(_world, clock.get_day(), clock.get_hour_float())
	if not _client_visits.is_scheduled() and _view in [View.WORLD, View.PHONE] and not _sleeping:
		var day := clock.get_day()
		if _view == View.WORLD and appointments.has_scheduled_on(day) \
				and not _milestones.has_scene(RunMilestones.SCENE_ASERRADOR) and not _sequence_active():
			_play_story(RunMilestones.SCENE_ASERRADOR, ASERRADOR_SCRIPT, "AserradorCinematic", PackedStringArray(), ASERRADOR)
			return
		# A visitor sent off at closing time stays off: the appointment or request is still
		# pending, and spawning again would only bring a client that never leaves.
		if clock.get_hour_float() >= float(ClientVisits.LEAVE_HOUR):
			return
		var upcoming := appointments.due(day, Appointments.HOUR)
		if not upcoming.is_empty() and (clock.get_hour_float() >= float(Appointments.HOUR) - 0.5 \
				or clock.get_hour() < GameClock.WAKE_HOUR):
			_spawn_negotiation_visitor(upcoming[0])
			return
		for request: ScopeChanges.ScopeChangeRequest in scope_changes.get_requests():
			if request.get_state() == ScopeChanges.STATE_NEGOTIATING and _milestones.is_aserrador_unlocked():
				_spawn_negotiation_visitor(request.get_contract_id(), request.get_id())
				return
	var change := _client_visits.tick(_world, clock.get_day(), clock.get_hour_float())
	if change == "walking":
		_listen_for_client()
	elif change == "leave" and not _client_meeting_open:
		var scope_request := _client_visits.scope_request_id
		if scope_request != &"":
			scope_changes.cancel_negotiation(scope_request)
		_send_client_away()


func _on_client_of_day_changed(client: Dictionary) -> void:
	_schedule_street_client(client, false)


func _schedule_street_client(client: Dictionary, force: bool) -> void:
	_street_client.on_client_of_day(
		client, _content, ClientVisits.place_for_stage(progression.get_stage()),
		_world, session.clock.get_day(), session.clock.get_hour_float(), force
	)


## A new board (stage change) or a reload forgets nothing the player saw today: the
## client of the day lives in the ledger, so put them back on the street (T-526).
func _restore_street_client() -> void:
	var client := _offers.get_client_of_day()
	if not client.is_empty() and int(client.get("day", 0)) == session.clock.get_day():
		_schedule_street_client(client, true)


func _open_street_client_offer(target: Node) -> void:
	if _view != View.WORLD or _is_furnishing():
		return
	var day := session.clock.get_day()
	var slots := _offer_supply.slots_to_publish(contracts, _offers, day, progression.get_stage(), _offer_tutorial_cap_active())
	var offer_id := _street_client.request_offer(target, _offers, contracts, day, slots)
	if offer_id == &"":
		var line := _street_client.refusal_line(target)
		if not line.is_empty():
			_flash_prompt("%s: «%s»" % [_street_client.visits.display_name, line])
		return
	_open_phone()
	_phone.open_app(_phone.contracts_app)


## The sleep fade covers the HUD, so a notice raised by a day change waits for it.
## clock.sleep() emits the day change before _begin_sleep marks the fade as running,
## so wait one frame before looking at the flag.
func _announce_after_fade(text: String) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	while _fade_running and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		_flash_prompt(text)


func _on_save_failed(_error: Error) -> void:
	_announce_after_fade("No se pudo guardar la partida. Revisa el espacio del disco.")


func _on_visit_missed(project: StringName, client_name: String) -> void:
	_phone.add_chat_message(
		StringName("visit_missed:%s:%d" % [project, session.clock.get_day()]),
		client_name,
		"Fui a la reunión y no pude hablar contigo. Se cancela el encargo."
	)
	_announce_after_fade("%s se cansó de esperar. Se perdió el encargo." % client_name)


func _client_name_of(project: StringName) -> String:
	var profile := _content.get_client(contracts.get_client_id(project))
	return "El cliente" if profile == null else profile.display_name


func _spawn_negotiation_visitor(project: StringName, scope_request: StringName = &"") -> void:
	var profile := _content.get_client(contracts.get_client_id(project))
	if profile == null:
		return
	_client_visits.schedule(session.clock.get_day(), project, profile, _current_meeting_place(), scope_request)
	if _client_visits.spawn(_world, false):
		_listen_for_client()
	else:
		_client_visits.on_day(session.clock.get_day() + 1)


func _listen_for_client() -> void:
	var visitor := _client_visits.visitor
	_failed_seat_approaches.clear()
	# The same visitor can be handed over again by the walk tick (A01-022).
	for pair: Array in [[visitor.reached_door, _on_client_reached_door], [visitor.sat_down, _on_client_sat],
			[visitor.route_blocked, _on_client_route_blocked], [visitor.exit_blocked, _on_client_exit_blocked]]:
		var visitor_signal: Signal = pair[0]
		if not visitor_signal.is_connected(pair[1]):
			visitor_signal.connect(pair[1])
	_flash_prompt("%s va camino a %s" % [_client_visits.display_name, ClientVisits.place_label(_client_visits.place)])


func _on_client_reached_door() -> void:
	if _send_client_to_seat():
		return
	_client_visits.visitor.abandon_seat()
	var setup := _visit_setup()
	var line := String(setup["line"])
	var hint := String(setup["hint"])
	if line.is_empty():
		line = "Deja libre una silla y el paso hasta ella."
	_flash_prompt(hint if not hint.is_empty() else line)
	_audio.speak(_client_visits.display_name, line)


func _on_client_sat() -> void:
	_set_meeting_ray_clearance(true)
	_sync_visit_prompt()
	_flash_prompt("%s ya está en su silla. Mira al cliente y pulsa %s para empezar." % [
		_client_visits.display_name, action_glyph(&"interact"),
	])


func _set_meeting_ray_clearance(ignored: bool) -> void:
	if not is_instance_valid(_player):
		return
	_player.clear_interaction_exceptions()
	if not ignored:
		return
	var visitor := _client_visits.visitor
	var chair := visitor.get_chair() if is_instance_valid(visitor) else null
	if is_instance_valid(chair):
		# The chair's solid box and seat prompt overlap the seated mannequin.
		for collider: CollisionObject3D in chair.find_children("*", "CollisionObject3D", true, false):
			_player.ignore_interaction(collider, true)
	for unit: int in _placed_furniture:
		if _inventory.item_product(unit) not in MeetingFurniture.TABLES:
			continue
		var table: Node3D = _placed_furniture[unit]
		if not is_instance_valid(table):
			continue
		for body: StaticBody3D in table.find_children("*", "StaticBody3D", true, false):
			_player.ignore_interaction(body, true)


func _on_client_route_blocked() -> void:
	var visitor := _client_visits.visitor
	_failed_seat_approaches.append(visitor.approach_point())
	_on_client_reached_door()


func _send_client_away() -> void:
	_set_meeting_ray_clearance(false)
	var visitor := _client_visits.visitor
	if is_instance_valid(visitor) and not visitor.is_leaving():
		_client_visits.begin_exit(_client_visits.exit_goals(_world, visitor.exit_anchor()))


func _on_client_exit_blocked() -> void:
	var visitor := _client_visits.visitor
	if _world.has_method(&"meeting_walk"):
		visitor.reroute_inside_exit(_world.meeting_walk(
			_client_visits.place, visitor.global_position, visitor.exit_anchor(), visitor.get_rid()
		))


func _send_client_to_seat() -> bool:
	var visitor := _client_visits.visitor
	if not is_instance_valid(visitor) or visitor.is_seated() or visitor.is_leaving():
		return false
	var routes := MeetingFurniture.seat_routes(
		_world, _placed_furniture, _inventory, _client_visits.place, visitor.global_position,
		_player.get_seated_furniture(), _reserved_chairs()
	)
	for route: Dictionary in routes:
		var chair: Node3D = route["chair"]
		if _meeting_chair_occupied(chair):
			continue
		var approach: Vector3 = route["approach"]
		if _approach_failed(approach):
			continue
		var points := PackedVector3Array([approach])
		if _world.has_method(&"meeting_walk"):
			points = _world.meeting_walk(_client_visits.place, visitor.global_position, approach, visitor.get_rid())
		if points.is_empty():
			continue
		visitor.continue_to_seat(points, route["seat"], chair)
		return true
	return false


func _meeting_chair_occupied(chair: Node3D) -> bool:
	if _player.is_sitting_on(chair):
		return true
	var unit: Variant = _placed_furniture.find_key(chair)
	for marker: Node3D in _office_markers.values():
		if is_instance_valid(marker) and marker.get_meta(&"chair", 0) == unit:
			return true
	return false


func _approach_failed(approach: Vector3) -> bool:
	for failed: Vector3 in _failed_seat_approaches:
		if failed.distance_to(approach) < 0.25:
			return true
	return false


func _stand_near_client() -> void:
	var visitor := _world.get_node_or_null(^"ClientVisitor") as Node3D
	if visitor == null or not is_instance_valid(_player):
		return
	var beside := visitor.global_position - visitor.global_basis.z * 1.3
	beside.y = visitor.global_position.y
	_player.global_position = beside
	_player.reset_physics_interpolation()
	_player.velocity = Vector3.ZERO
	if _world.has_method(&"refresh_interior_culling"):
		_world.call(&"refresh_interior_culling")


func _visit_setup() -> Dictionary:
	var feminine: bool = String(_client_visits.look.get("sex", "")) == "female"
	return MeetingFurniture.assess(
		_world, _placed_furniture, _inventory, _client_visits.place, 2, feminine, _reserved_chairs()
	)


## Places one meeting table and a chair for the player and the client.
## Only the offices. The house keeps the furniture the player already has.
func furnish_meetings(places: Array[StringName]) -> Dictionary:
	if not is_instance_valid(_world):
		return {"ok": false, "output": "Entra al mundo primero (o ejecuta 'play')."}
	if not _world.has_method(&"mount_furniture"):
		return {"ok": false, "output": "Este mundo no puede colocar muebles."}
	var lines: PackedStringArray = []
	var ok := true
	for place: StringName in places:
		var result: Dictionary = _furnish_meeting(place)
		lines.append(String(result["output"]))
		ok = ok and bool(result["ok"])
	return {"ok": ok, "output": "\n".join(lines)}


func _furnish_meeting(place: StringName) -> Dictionary:
	if place == &"home":
		return {"ok": false, "output": "La casa no recibe la mesa de reuniones."}
	var where := ClientVisits.place_label(place)
	var building := _meeting_building(place)
	if building == null:
		return {"ok": false, "output": "No está el edificio de %s." % where}
	_raise_meeting_tables(place)
	var ready: Dictionary = MeetingFurniture.assess(
		_world, _placed_furniture, _inventory, place, 2, false, _reserved_chairs())
	if bool(ready["ready"]):
		return {"ok": true, "output": "Ya hay mesa y sillas para la reunión en %s." % where}
	var anchor := _meeting_anchor(building, place)
	var yaw := building.global_rotation.y
	var table := _place_meeting_piece(&"mesa_reuniones", Transform3D(Basis(Vector3.UP, yaw), anchor))
	if table == null:
		return {"ok": false, "output": "No se pudo colocar la mesa en %s." % where}
	var bounds := AABB()
	var measured: Variant = _world.call(&"_bounds", table)
	if measured is AABB:
		bounds = measured
	# The model origin sits on the floor, so any mesh below it is sunk. Lift
	# until the legs rest on the floor and the top is above a person's step.
	if bounds.position.y < -0.01:
		var lift := -bounds.position.y
		table.global_position.y += lift
		var unit := int(table.get_meta(&"meeting_unit", 0))
		_inventory.move_placed(unit, table.global_transform)
		bounds.position.y = 0.0
	var mid_z := 0.0
	var left_x := -0.9
	var right_x := 0.9
	if bounds.size.x > 0.05:
		mid_z = (bounds.position.z + bounds.end.z) * 0.5
		left_x = bounds.position.x - 0.42
		right_x = bounds.end.x + 0.42
	for side: float in [left_x, right_x]:
		var at := table.global_transform * Vector3(side, 0.0, mid_z)
		at.y = anchor.y
		var toward := table.global_position - at
		toward.y = 0.0
		var chair_yaw := atan2(toward.x, toward.z)
		if _place_meeting_piece(&"silla", Transform3D(Basis(Vector3.UP, chair_yaw), at)) == null:
			return {"ok": false, "output": "No se pudo colocar una silla en %s." % where}
	ready = MeetingFurniture.assess(_world, _placed_furniture, _inventory, place, 2, false, _reserved_chairs())
	if not bool(ready["ready"]):
		return {"ok": false, "output": "La mesa quedó en %s, pero las sillas no cuentan para la reunión." % where}
	return {"ok": true, "output": "Mesa y dos sillas colocadas en %s." % where}


## Lifts a sunk meeting table so its legs rest on the floor. A low top is under
## the 0.6 m step check, and the client then stands on the table.
func _raise_meeting_tables(place: StringName) -> void:
	if not _world.has_method(&"_bounds"):
		return
	for unit: int in _placed_furniture:
		if _inventory.item_product(unit) != &"mesa_reuniones":
			continue
		var table := _placed_furniture[unit]
		if not is_instance_valid(table):
			continue
		var here: Dictionary = {unit: table}
		var report: Dictionary = MeetingFurniture.assess(_world, here, _inventory, place, 1, false)
		if int(report.get("tables", 0)) < 1:
			continue
		var measured: Variant = _world.call(&"_bounds", table)
		if not measured is AABB:
			continue
		var bounds := measured as AABB
		if bounds.position.y >= -0.01:
			continue
		table.global_position.y += -bounds.position.y
		_inventory.move_placed(unit, table.global_transform)


func _meeting_building(place: StringName) -> Node3D:
	var node_name := ""
	if place == &"startup":
		node_name = "StartupOffice"
	elif place == &"enterprise":
		node_name = "EnterpriseOffice"
	else:
		return null
	return _world.get_node_or_null(NodePath(node_name)) as Node3D


func _meeting_anchor(building: Node3D, place: StringName) -> Vector3:
	var room := _meeting_room(building, place)
	if room != null:
		var volume := room.get_node_or_null(^"Volume") as CollisionShape3D
		if volume != null:
			var center := volume.global_position
			var outward := building.global_basis.z
			outward.y = 0.0
			if outward.length_squared() > 0.0001:
				outward = outward.normalized()
				var depth := 0.9
				if volume.shape is BoxShape3D:
					depth = minf(1.05, maxf((volume.shape as BoxShape3D).size.z * 0.5 - 0.7, 0.35))
				# Further from the door, so the entrance walk does not end inside the table.
				center -= outward * depth
			center.y = building.to_global(Vector3(0.0, 0.115, 0.0)).y
			return center
	if building.get_node_or_null(^"Floor") != null:
		return building.to_global(Vector3(0.0, 0.05, -4.0))
	return building.to_global(Vector3(1.85, 0.115, 1.25))


func _meeting_room(building: Node3D, place: StringName) -> Node:
	if place == &"home":
		return null
	var rooms := building.get_node_or_null(^"Rooms")
	if rooms == null:
		return null
	var prefix := "startup_" if place == &"startup" else "enterprise_"
	var fallback: Node = null
	for room: Node in rooms.get_children():
		var raw: Variant = room.get(&"room_id")
		if raw == null:
			continue
		var id := String(raw)
		if not id.begins_with(prefix):
			continue
		if id.contains("f0") and id.contains("front"):
			return room
		if fallback == null:
			fallback = room
	return fallback


func _place_meeting_piece(product: StringName, pose: Transform3D) -> Node3D:
	var units: Array[int] = _inventory.available_units(product)
	if units.is_empty():
		if _inventory.grant(product, 1) < 1:
			return null
		units = _inventory.available_units(product)
	if units.is_empty():
		return null
	var unit := units[0]
	_confirm_furniture(unit, pose)
	var placed := _placed_furniture.get(unit) as Node3D
	if placed != null:
		placed.set_meta(&"meeting_unit", unit)
	return placed


func _open_client_visit(target: Node) -> void:
	if _view != View.WORLD or _is_furnishing() or not is_instance_valid(_client_visits.visitor):
		return
	var visitor := _client_visits.visitor
	if target.get_parent() != visitor:
		return
	var blocked := _visit_block_reason()
	if not blocked.is_empty():
		_flash_prompt(blocked)
		return
	if not visitor.is_seated():
		if visitor.gave_up_seat():
			_failed_seat_approaches.clear()
			_on_client_reached_door()
		return

	var project := _client_visits.contract_id
	var scope_request := _client_visits.scope_request_id
	if scope_request != &"":
		_meeting_contract = project
		_active_scope_request_id = scope_request
		_client_meeting_open = _begin_sawing_meeting(
			StringName("scope:%s" % scope_request), project, AserradorRules.CONTEXT_SCOPE_CHANGE
		)
		if not _client_meeting_open:
			scope_changes.resolve_negotiation(scope_request, false)
			_send_client_away()
			_end_meeting()
		return
	var booked := appointments.get_state(project) == Appointments.STATE_SCHEDULED
	if booked:
		if not appointments.begin(project):
			_flash_prompt("La reunión con %s no se pudo empezar. Inténtalo de nuevo." % _client_visits.display_name)
			return
	else:
		for meeting: DailyMeetings.DailyMeeting in daily_meetings.get_pending_meetings():
			if meeting.get_project_id() == project and _daily_meeting_is_open(meeting):
				_on_meeting_attend_requested(meeting.get_id())
				_client_meeting_open = _view == View.MEETING
				return
	_meeting_contract = project
	var recovery := appointments.get_context(project) == Appointments.CONTEXT_RECOVERY
	_client_meeting_open = _begin_sawing_meeting(
		StringName("recovery:%s" % project) if recovery else StringName("negotiation:%s" % project),
		project, AserradorRules.CONTEXT_RECOVERY if recovery else AserradorRules.CONTEXT_ACQUISITION
	)
	if not _client_meeting_open:
		appointments.retry(project)
		_end_meeting()
		_flash_prompt("La reunión no pudo empezar. Inténtalo de nuevo.")


## Why the client's meeting cannot start now, or "" when it can. The visit
## prompt and the refusal prompt both read it so they never disagree.
func _visit_block_reason() -> String:
	var visitor := _client_visits.visitor
	if not is_instance_valid(visitor):
		return ""
	var client := _client_visits.display_name
	if visitor.is_leaving():
		return "%s ya se va." % client
	if not visitor.is_seated():
		return "" if visitor.gave_up_seat() else "%s todavía va a su silla." % client
	if _client_visits.scope_request_id != &"":
		return "" if _crews_available() else CREWS_DOWN_TEXT
	var project := _client_visits.contract_id
	if appointments.get_state(project) == Appointments.STATE_SCHEDULED \
			and appointments.get_day(project) != session.clock.get_day():
		return "La reunión con %s es el día %d." % [client, appointments.get_day(project)]
	return ""


func _sync_visit_prompt() -> void:
	var visitor := _client_visits.visitor
	if _view != View.WORLD or not is_instance_valid(visitor):
		return
	var talk := WorldInteractable.find_for_collider(visitor)
	if talk == null:
		return
	if visitor.is_leaving():
		talk.prompt_text = "Ya me voy."
	elif visitor.is_seated():
		var blocked := _visit_block_reason()
		talk.prompt_text = blocked if not blocked.is_empty() else "Empezar a aserrar"
	elif visitor.gave_up_seat():
		talk.prompt_text = "Ofrecer una silla a %s" % _client_visits.display_name
	else:
		talk.prompt_text = "Va camino a la reunión"
	if visitor.is_seated():
		talk.set_meta(FpsController.INTERACTION_MAX_DISTANCE_META, FpsController.MEETING_INTERACTION_DISTANCE)
	elif talk.has_meta(FpsController.INTERACTION_MAX_DISTANCE_META):
		talk.remove_meta(FpsController.INTERACTION_MAX_DISTANCE_META)


func _open_npc_talk(target: Node) -> void:
	if _view != View.WORLD or not is_instance_valid(_npc_talk) or _npc_talk.visible or target == null:
		return
	var character_id := StringName(target.get_meta(&"character_id", &""))
	var bank := NPC_DIALOGUE.bank_for(character_id)
	if bank == null:
		return
	var visit := int(_npc_visits.get(character_id, 0))
	_npc_visits[character_id] = visit + 1
	_npc_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_player):
		if target is Node3D:
			_player.turn_to_world(_npc_face_point(target))
		_player.set_input_enabled(false)
	hud.set_reticle_view_active(false)
	_prompt.hide()
	_hold_npc(target)
	_npc_talk.open_bank(bank, visit, _npc_top_color(target))


func _npc_face_point(target: Node) -> Vector3:
	var host := _npc_host(target)
	if host is Node3D:
		var face := host.find_child("Face", true, false)
		if face is Node3D:
			return (face as Node3D).global_position
		var skeletons := host.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			var skeleton := skeletons[0] as Skeleton3D
			var bone := skeleton.find_bone("head")
			if bone >= 0:
				return skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
		return (host as Node3D).global_position + Vector3.UP * 1.55
	return Vector3.UP * 1.55


## Dominant colour of the shirt the NPC is actually wearing.
func _npc_top_color(target: Node) -> Color:
	var shirts := _npc_host(target).find_children("top_*", "MeshInstance3D", true, false)
	if shirts.is_empty():
		return NpcTalkPanel.FALLBACK_NAME
	var shirt := shirts[0] as MeshInstance3D
	var tint: Variant = shirt.get_meta(&"tint", false)
	if tint is Color:
		return tint
	var material := shirt.material_override as BaseMaterial3D
	if material == null and shirt.mesh != null:
		material = shirt.get_active_material(0) as BaseMaterial3D
	if material == null:
		return NpcTalkPanel.FALLBACK_NAME
	var color := material.albedo_color
	if material.albedo_texture != null:
		var image := material.albedo_texture.get_image()
		if image != null:
			if image.is_compressed():
				image.decompress()
			image.resize(8, 8, Image.INTERPOLATE_BILINEAR)
			var sum := Color(0, 0, 0, 0)
			for y in 8:
				for x in 8:
					sum += image.get_pixel(x, y)
			color *= sum / 64.0
	color.a = 1.0
	return color


func _npc_host(target: Node) -> Node:
	var node := target
	while node != null:
		if not node.find_children("top_*", "MeshInstance3D", true, false).is_empty():
			return node
		if node.find_child("Face", true, false) != null:
			return node
		node = node.get_parent()
	return target


func _hold_npc(target: Node) -> void:
	_release_npc()
	var attention := _find_attention(target)
	if attention == null:
		return
	_npc_attention = attention
	var focus := Vector3.ZERO
	if target is Node3D:
		focus = (target as Node3D).global_position
	if is_instance_valid(_player):
		focus = _player.global_position
	attention.call(&"hold_for_conversation", focus)


func _release_npc() -> void:
	if is_instance_valid(_npc_attention) and _npc_attention.has_method(&"release_conversation"):
		_npc_attention.call(&"release_conversation")
	_npc_attention = null


func _find_attention(target: Node) -> Node:
	var node := target
	while node != null:
		if node.has_method(&"hold_for_conversation"):
			return node
		var attention := node.get_node_or_null(^"Attention")
		if attention != null and attention.has_method(&"hold_for_conversation"):
			return attention
		node = node.get_parent()
	return null


func _on_npc_talk_dismissed() -> void:
	_release_npc()
	var in_world := _view == View.WORLD
	if is_instance_valid(_player):
		_player.set_input_enabled(in_world)
	hud.set_reticle_view_active(in_world)
	if in_world:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = _npc_mouse_mode


## The domain transition (clock, well-being, autosave) happens immediately, as
## it always did. The fade and the lowered camera are a detached visual layer,
## so a day-14 ending or a test never waits on a cosmetic tween.
func _begin_sleep(target: Node = null) -> void:
	# The fade is the only cosmetic lock: a second E on the bed while it runs must not
	# skip another day (A01-011).
	if _sleeping or _fade_running or _view != View.WORLD or not is_instance_valid(_player) or _fade == null:
		return
	_sleeping = true
	_prompt.hide()
	var sleep_pose := _player.global_transform
	var sleep_eye := 0.16
	if target != null:
		sleep_pose = target.get_meta(&"sleep_pose", sleep_pose)
		sleep_eye = float(target.get_meta(&"sleep_eye", sleep_eye))
	_player.lie_on_bed(sleep_pose, sleep_eye)
	if is_instance_valid(_viewmodel):
		_viewmodel.hide()
	var clock := session.clock
	var sleep_hour := clock.get_hour_float()
	_advance_office_work()
	_wellbeing.sleep_until(clock.get_hour(), clock.get_minute(), GameClock.WAKE_HOUR)
	# clock.sleep() emits no hour_changed, so the night must age the active consumable
	# here or its bonus and end penalty would dodge the sleep (A09-004).
	consumables.advance_game_hours(_hours_until_wake(sleep_hour))
	_report_sleep_objectives(clock.get_day() + 1)
	clock.sleep()
	if not _milestones.has_scene(RunMilestones.SCENE_ASERRADOR) \
			and appointments.has_scheduled_on(clock.get_day()):
		if is_instance_valid(_player):
			_player.wake_up()
		_sleeping = false
		_play_story(RunMilestones.SCENE_ASERRADOR, ASERRADOR_SCRIPT, "AserradorCinematic", PackedStringArray(), ASERRADOR)
		return
	# The workday wakes at 08:00. If the player sleeps at night, show a
	# short 04:00-08:00 sunrise so 06:00 is visible; sleeping during the
	# day just wakes into the existing morning sky.
	if (sleep_hour < 6.0 or sleep_hour >= 18.0) and is_instance_valid(_day_night_cycle) \
			and _day_night_cycle.has_method(&"play_sunrise_transition"):
		var dawn_from := minf(sleep_hour, 5.0) if sleep_hour < 6.0 else 4.0
		_day_night_cycle.play_sunrise_transition(dawn_from, GameClock.WAKE_HOUR, 4.0)
	# The domain state is already advanced, so a second sleep or a scripted test
	# never waits on the visual fade. Only one fade runs at a time.
	_sleeping = false
	if _view != View.WORLD or not is_inside_tree():
		if is_instance_valid(_player):
			_player.set_sleeping(false)
		_sync_quick_viewmodel()
		return
	if not _fade_running:
		_fade_running = true
		await _play_sleep_fade()


## Game hours between [param from_hour] and the next wake-up hour; a full day when
## the player lies down exactly at wake-up.
func _hours_until_wake(from_hour: float) -> float:
	var hours := fposmod(float(GameClock.WAKE_HOUR) - from_hour, float(GameClock.HOURS_PER_DAY))
	return hours if hours > 0.0 else float(GameClock.HOURS_PER_DAY)


func _report_sleep_objectives(next_day: int) -> void:
	if not is_instance_valid(_mission_manager):
		return
	if contracts.get_status(ContractsState.INTRO_CONTRACT_ID) == ContractsState.STATUS_DELIVERED \
			and _mission_manager.get_task_progress(&"m05_sleep_for_the_weak", &"sleep_after_delivery") < 1.0:
		_mission_manager.report(&"event:tutorial_sleep")
	if appointments.has_scheduled_on(next_day) \
			and _mission_manager.get_task_progress(&"m07_home_showroom", &"sleep_before_meeting") < 1.0:
		_mission_manager.report(&"event:meeting_prep_sleep")


func _play_sleep_fade() -> void:
	_fade.color = Color(0, 0, 0, 0)
	_fade.show()
	var fade_in := create_tween()
	fade_in.tween_interval(0.35)
	fade_in.tween_property(_fade, ^"color:a", 1.0, SLEEP_FADE_IN)
	await fade_in.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(SLEEP_HOLD).timeout
	if not is_inside_tree():
		return
	if is_instance_valid(_player):
		_player.wake_up()
	_sync_quick_viewmodel()
	var fade_out := create_tween()
	fade_out.tween_property(_fade, ^"color:a", 0.0, SLEEP_FADE_OUT)
	await fade_out.finished
	_fade.hide()
	_fade_running = false


func _play_door_motion(opened: bool, position: Vector3, kind: StringName) -> void:
	var cue := &"door" if opened else &"door_close"
	if kind == &"automatic":
		cue = &"door_auto_open" if opened else &"door_auto_close"
	elif kind == &"glass":
		cue = &"door_glass_open" if opened else &"door_glass_close"
	_audio.play_cue(cue, position)


func _enter_room(id: StringName) -> void:
	if not is_inside_tree():
		return
	_rooms.erase(id)
	_rooms.append(id)
	_room = id
	_advance_office_work()
	company.set_player_room(id)
	if not _world.has_method(&"audio_place_at"):
		_audio.set_place(&"office")


func _leave_room(id: StringName) -> void:
	if not is_inside_tree():
		return
	_rooms.erase(id)
	var active: StringName = _rooms.back() if not _rooms.is_empty() else &""
	if _room == active:
		return
	_room = active
	_advance_office_work()
	company.set_player_room(active)
	if not _world.has_method(&"audio_place_at"):
		_audio.set_place(&"office" if active != &"" else &"street")


func _mount_station_slot(marker: Marker3D) -> void:
	var room: StringName = marker.get_meta(&"room_id")
	var id := StringName("%s/%s" % [room, marker.name])
	var target := WorldInteractable.new()
	target.interactable_id = &"station_slot"
	target.prompt_text = "Colocar estación"
	target.set_meta(&"slot_id", id)
	target.set_meta(&"room_id", room)
	target.collision_layer = 1
	target.collision_mask = 0
	target.monitoring = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.9, 0.8)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.45
	target.add_child(collision)
	marker.add_child(target)
	_station_slots[id] = target


func _install_station(target: WorldInteractable) -> void:
	if is_instance_valid(_placing_station):
		return
	var id: StringName = target.get_meta(&"slot_id")
	var room: StringName = target.get_meta(&"room_id")
	if String(room).begins_with("startup_") and not progression.has_reached(CompanyProgression.STAGE_STARTUP):
		return
	if String(room).begins_with("enterprise_") and not progression.has_reached(CompanyProgression.STAGE_ENTERPRISE):
		return
	var item := _inventory.available_computer()
	if item == 0:
		_prompt.text = "Compra un computador en Ntronix"
		_prompt.show()
		return
	if company.add_station(id, room):
		_inventory.install_computer(item, id)
		target.interaction_enabled = false
		target.collision_layer = 0
		_placing_station = target
		_viewmodel.show()
		if not _viewmodel.play_gesture(&"furniture_box"):
			_finish_station_install()
			_sync_quick_viewmodel()


func _finish_station_install() -> void:
	_show_station(_placing_station)
	_placing_station = null


func _show_station(target: WorldInteractable) -> void:
	target.interaction_enabled = false
	target.collision_layer = 0
	var station := STATION.instantiate() as Node3D
	target.get_parent().add_child(station)
	var monitor := station.get_node_or_null(^"Monitor") as MeshInstance3D
	if monitor != null:
		monitor.hide()
	_add_station_laptop(station, _inventory.station_product(StringName(target.get_meta(&"slot_id"))))


## Every installed station shows the player-authored laptop of the purchased
## tier. The authored GLB is x10, so it lands on the 76 cm desk at 0.1 scale.
func _add_station_laptop(station: Node3D, product: StringName) -> void:
	var packed: PackedScene = STATION_LAPTOPS.get(product, STATION_LAPTOPS[&"computer_basic_laptop"])
	var holder := Node3D.new()
	holder.name = "StationLaptop"
	holder.position = Vector3(0.0, 0.765, 0.0)
	station.add_child(holder)
	var laptop := packed.instantiate() as Node3D
	laptop.scale = Vector3.ONE * 0.1
	holder.add_child(laptop)
	var animated := LaptopRgb.prepare(laptop, product)
	LaptopRgb.attach_driver(holder, animated)


func _restore_stations() -> void:
	if not _physical_doors.is_empty():
		return
	for station: Dictionary in company.get_stations():
		var target: WorldInteractable = _station_slots.get(station["id"])
		if target != null:
			_show_station(target)


func _shop_stage() -> StringName:
	return &"enterprise" if preview_all_shop_items else progression.get_stage()


func _tutorial_shops_locked() -> bool:
	return not preview_all_shop_items and not _mission_manager.get_completed_missions().has(SHOP_TUTORIAL_MISSION)


func _on_shop_tutorial_mission_finished(id: StringName) -> void:
	if id == SHOP_TUTORIAL_MISSION:
		_label_shop_displays()


## Saves paid before the minimum was added can reach D2 short of one Speedmin.
func _restore_tutorial_speedmin_budget() -> void:
	if not _tutorial_shops_locked() or contracts.get_status(ContractsState.INTRO_CONTRACT_ID) != ContractsState.STATUS_DELIVERED \
			or _inventory.count_owned(&"speedmin") > 0 \
			or _mission_manager.get_task_progress(SHOP_TUTORIAL_MISSION, &"consume") >= 1.0:
		return
	var shortfall := consumables.get_price(&"speedmin") - economy.get_balance()
	if shortfall > 0:
		economy.credit(shortfall, &"tutorial_speedmin_shortfall")


func _on_shop_balance_changed(_balance: int) -> void:
	if is_instance_valid(_world):
		_label_shop_displays()


func _label_shop_displays() -> void:
	if not is_instance_valid(_world):
		return
	var tutorial_locked := _tutorial_shops_locked()
	var products := {}
	for shop in [&"d2", &"ntronix"]:
		for entry in _inventory.get_products(shop, _shop_stage()):
			products[entry.id] = entry
	for target: WorldInteractable in get_tree().get_nodes_in_group(&"playtest_shop_product"):
		if not _world.is_ancestor_of(target):
			continue
		var entry: Dictionary = products.get(target.get_meta(&"product_id"), {})
		var label := target.get_node_or_null("Price") as Label3D
		if entry.is_empty():
			target.interaction_enabled = false
			target.prompt_text = "Producto no disponible"
			target.prompt_price = 0
			if label != null:
				label.text = "Producto no disponible"
				label.modulate = Color(0.72, 0.72, 0.76)
			continue
		var display_name: String = entry.display_name
		var price: int = int(entry.price)
		target.set_meta(&"product_name", display_name)
		target.set_meta(&"product_price", price)
		if entry.get("owned", false):
			target.interaction_enabled = false
			target.prompt_text = "Ya tienes %s" % display_name
			target.prompt_price = 0
			if label != null:
				label.text = "%s\nYa lo tienes" % display_name
				label.modulate = Color(0.72, 0.72, 0.76)
			continue
		var locked_by_tutorial: bool = tutorial_locked and entry.id != &"speedmin"
		if locked_by_tutorial or entry.get("locked", false):
			var message := SHOP_TUTORIAL_MESSAGE if locked_by_tutorial else "Disponible más adelante"
			target.interaction_enabled = false
			target.prompt_text = message
			target.prompt_price = 0
			if label != null:
				label.text = "%s\n%s" % [display_name, message]
				label.modulate = Color(0.72, 0.72, 0.76)
			continue
		target.interaction_enabled = true
		var shortfall := maxi(price - economy.get_balance(), 0)
		if shortfall > 0:
			target.prompt_text = "Te faltan %s para este producto" % CurrencyFormat.format(shortfall)
			target.prompt_price = 0
			if label != null:
				label.text = "%s\nTe faltan %s para este producto" % [display_name, CurrencyFormat.format(shortfall)]
				label.modulate = PURCHASE_ERROR_COLOR
			continue
		target.prompt_text = "Comprar %s" % display_name
		target.prompt_price = price
		if label != null:
			label.text = "%s\n%s" % [display_name, CurrencyFormat.format(price)]
			label.modulate = Color.WHITE


func _open_shop(shop_id: StringName, display_name: String) -> void:
	_shop_id = shop_id
	_set_view(View.SHOP)
	_shop.configure_shop(shop_id, display_name)
	_refresh_shop()


func _buy_display_product(target: WorldInteractable) -> void:
	if _view != View.WORLD or not target.can_interact():
		return
	var shop: StringName = target.get_meta(&"shop_id")
	var item_id: StringName = target.get_meta(&"product_id")
	var product_name: String = String(target.get_meta(&"product_name", item_id))
	var product_price: int = int(target.get_meta(&"product_price", 0))
	var result := _purchase_item(shop, item_id)
	if _purchase_notice_tween != null:
		_purchase_notice_tween.kill()
	match result:
		&"":
			if target.has_meta(&"d2_stock_unit"):
				_world.take_d2_unit(target)
				_record_d2_stock()
			_purchase_notice.text = "Compraste %s" % product_name
			_purchase_notice.remove_theme_color_override(&"font_color")
			_label_shop_displays()
		&"insufficient_balance":
			_label_shop_displays()
			var shortfall := maxi(product_price - economy.get_balance(), 0)
			var message := "Te faltan %s para este producto" % CurrencyFormat.format(shortfall)
			target.prompt_text = message
			target.prompt_price = 0
			_focus_id = target.interactable_id
			_focus_text = message
			_focus_price = 0
			_refresh_focus_prompt()
			_prompt.show()
			_purchase_notice.hide()
			return
		&"already_owned":
			_purchase_notice.text = "Ya tienes este producto"
			_purchase_notice.remove_theme_color_override(&"font_color")
		&"stage_locked":
			_purchase_notice.text = "Este producto aún no está disponible"
			_purchase_notice.remove_theme_color_override(&"font_color")
		&"tutorial_locked":
			_purchase_notice.text = SHOP_TUTORIAL_MESSAGE
			_purchase_notice.remove_theme_color_override(&"font_color")
		_:
			_purchase_notice.text = "Producto no disponible"
			_purchase_notice.remove_theme_color_override(&"font_color")
	_purchase_notice.modulate.a = 1.0
	_purchase_notice.show()
	_purchase_notice_tween = create_tween()
	_purchase_notice_tween.tween_interval(1.2)
	_purchase_notice_tween.tween_property(_purchase_notice, ^"modulate:a", 0.0, 0.25)
	_purchase_notice_tween.tween_callback(_purchase_notice.hide)


func _purchase_item(shop: StringName, item_id: StringName) -> StringName:
	var result := &"tutorial_locked" if item_id != &"speedmin" and _tutorial_shops_locked() \
		else _inventory.purchase(shop, item_id, _shop_stage())
	_audio.play_purchase_result(result == &"")
	if result == &"":
		if item_id in [&"papas", &"speedmin"]:
			consumables.add(item_id, 1)
		_auto_assign_quick_slot(item_id)
		_refresh_quick_inventory()
		_sync_phone_appearance()
		if item_id == &"wastestation":
			_sync_waste_console()
	return result


func _auto_assign_quick_slot(item_id: StringName) -> void:
	# No tutorial-lock check: the purchase already succeeded, and Speedmin (the first buy of a
	# new game) is the one product sold while the shops are still locked.
	if _is_placeable(item_id):
		return
	var items := _inventory.quick_items()
	if items.has(item_id):
		return
	var free_slot := items.find(&"")
	if free_slot < 0:
		return
	_assign_quick_item(free_slot, item_id)
	if _inventory.quick_items()[free_slot] == item_id:
		_flash_prompt("%s en la ranura %d" % [_quick_item_name(item_id), free_slot + 1])


func _sell_item(asset_id: StringName) -> void:
	var result := _inventory.sell(asset_id)
	_shop.show_sale_result(asset_id, result == &"", result)
	_refresh_quick_inventory()
	_sync_phone_appearance()
	_sync_waste_console()
	_refresh_shop()


## The balance rules from content plus the session's own sawing unlock day.
func _contract_config() -> Dictionary:
	var config := _content.contract_rules_config()
	config["sawing_unlock_day"] = GameClock.FIRST_DAY
	return config


func _active_phone_tier() -> PhoneTierData:
	var best: PhoneTierData = null
	for tier: PhoneTierData in _phone_tiers:
		if tier.shop_item_id == &"" or _inventory.count_owned(tier.shop_item_id) > 0:
			if best == null or tier.level > best.level:
				best = tier
	return best


func _sync_phone_appearance() -> void:
	var tier := _active_phone_tier()
	if tier == null:
		return
	for feature: String in tier.unlocked_features:
		if feature.begins_with("phone_tier"):
			_physical_phone_item = StringName(feature)
			_refresh_slot_previews()
			return


func _on_quick_slot(slot: StringName) -> void:
	# The talk panel no longer swallows number keys that pick nothing, so key 4 reaches the
	# hotbar; an open dialogue must not swap the item in hand (T-326).
	if _view != View.WORLD or (is_instance_valid(_npc_talk) and _npc_talk.visible):
		return
	if _is_furnishing():
		_cancel_furnishing()
	# A throw interrupted by switching slots must still discard its empty
	# instance; finish it before equipping whatever the player selected.
	if _viewmodel.is_throwing():
		_finish_consumable()
	elif _inventory.discard_empty_consumables():
		_refresh_quick_inventory()
	# Selecting the slot that is already equipped puts the item away. Checked
	# after the throw cleanup above, which already clears the selection.
	if slot != &"" and slot == hud.get_selected_quick_slot():
		slot = &""
	hud.set_selected_quick_slot(slot)
	if slot != &"" and _slot_product(slot) == &"":
		_flash_prompt("Ranura vacía: abre el inventario (%s) para asignar" % action_glyph(&"inventory"))
	if not is_instance_valid(_placing_station):
		_sync_quick_viewmodel()


func _refresh_quick_inventory() -> void:
	var vapers := 0
	for tier in range(1, 4):
		vapers += _inventory.count_owned(StringName("vaper_nivel_%d" % tier))
	var slots: Array[StringName] = hud.get_quick_slot_ids()
	var items := _inventory.quick_items()
	for index in slots.size():
		# The HUD can show more slots than the inventory holds; extra slots are empty.
		var product: StringName = items[index] if index < items.size() else &""
		var count := _inventory.available_units(product).size()
		var show_count := true
		match product:
			&"":
				show_count = false
			&"phone", &"celular_nivel_2", &"celular_nivel_3":
				count = 1 if product == &"phone" else count
				show_count = false
			&"vaper", &"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3":
				count = vapers if product == &"vaper" else count
				show_count = false
		hud.configure_quick_slot(slots[index], _quick_item_name(product), show_count, product == &"papas")
		hud.set_quick_slot_count(slots[index], count)
	_refresh_slot_previews()


func _owned_vaper_tiers() -> Array[int]:
	var tiers: Array[int] = []
	for tier in range(1, 4):
		if _inventory.count_owned(StringName("vaper_nivel_%d" % tier)) > 0:
			tiers.append(tier)
	return tiers


## The vaper in use: the one picked, else the best owned; 0 when none.
func _current_vaper_tier() -> int:
	var tiers := _owned_vaper_tiers()
	if tiers.is_empty():
		return 0
	return _vaper_tier if tiers.has(_vaper_tier) else tiers.back()


# --- Item wheel (user, 7/12) ------------------------------------------------------
# A tap on a slot key takes out the variant chosen last; holding it (or holding the
# pad's quick_variant button on the selected slot) opens a ring with every variant
# owned. The mouse or a stick points, releasing takes the one pointed at.

const WHEEL_HOLD_SECONDS := 0.3
const WHEEL_SLOTS: Array[StringName] = [&"phone", &"vaper"]
const QUICK_ACTIONS: Array[StringName] = [&"quick_1", &"quick_2", &"quick_3", &"quick_4"]
var _hold_slot: StringName = &""
var _hold_action: StringName = &""
var _hold_time := 0.0
var _wheel_slot: StringName = &""
var _wheel_pointer := Vector2.ZERO


## Starts, aims and closes the wheel; true when the event was used.
func _handle_item_wheel_input(event: InputEvent) -> bool:
	if _view != View.WORLD:
		return false
	if not _wheel_slot.is_empty():
		if event is InputEventMouseMotion:
			_wheel_pointer = (_wheel_pointer + (event as InputEventMouseMotion).screen_relative / 120.0).limit_length(1.0)
			hud.point_item_wheel(_wheel_pointer)
			return true
		var released: bool = (_hold_action != &"" and event.is_action_released(_hold_action)) \
			or (_hold_action == &"" and event.is_action_released(&"quick_variant"))
		if released:
			_close_item_wheel()
			return true
		return event is InputEventJoypadMotion or event is InputEventMouseButton
	var ids: Array[StringName] = hud.get_quick_slot_ids()
	for i in QUICK_ACTIONS.size():
		if event.is_action(QUICK_ACTIONS[i]):
			if event.is_action_pressed(QUICK_ACTIONS[i]) and i < ids.size():
				_hold_slot = ids[i]
				_hold_action = QUICK_ACTIONS[i]
				_hold_time = 0.0
			elif event.is_action_released(QUICK_ACTIONS[i]) and _hold_action == QUICK_ACTIONS[i]:
				_hold_slot = &""
			return false
	if event.is_action_pressed(&"quick_variant") and not event.is_echo():
		var selected: StringName = hud.get_selected_quick_slot()
		if _slot_kind(selected) in WHEEL_SLOTS:
			_hold_slot = selected
			_hold_action = &""
			_hold_time = WHEEL_HOLD_SECONDS  # the pad button is only for the wheel
		return true
	if event.is_action_released(&"quick_variant"):
		_hold_slot = &""
		return true
	return false


func _process_item_wheel(delta: float) -> void:
	if not _wheel_slot.is_empty():
		var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if stick.length() < 0.3:
			stick = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
		if stick.length() >= 0.3:
			hud.point_item_wheel(stick)
		return
	if _hold_slot.is_empty() or _view != View.WORLD:
		return
	_hold_time += delta
	if _hold_time < WHEEL_HOLD_SECONDS:
		return
	var options := _wheel_options(_hold_slot)
	if options.size() < 2:
		_hold_slot = &""
		_hold_action = &""
		return
	_wheel_slot = _hold_slot
	_wheel_pointer = Vector2.ZERO
	hud.open_item_wheel(options, _wheel_current(_wheel_slot))
	_sync_bar_labels_hold()
	_player.set_input_enabled(false)


func _close_item_wheel() -> void:
	var chosen: StringName = hud.close_item_wheel()
	var slot := _wheel_slot
	_wheel_slot = &""
	_hold_slot = &""
	_hold_action = &""
	_sync_bar_labels_hold()
	_player.set_input_enabled(_view == View.WORLD)
	if chosen.is_empty():
		return
	if _slot_kind(slot) == &"vaper":
		_vaper_tier = int(String(chosen).trim_prefix("vape_tier"))
	elif _slot_kind(slot) == &"phone":
		_physical_phone_item = chosen
	_refresh_slot_previews()
	if hud.get_selected_quick_slot() != slot:
		_on_quick_slot(slot)
	elif is_instance_valid(_viewmodel) and not is_instance_valid(_placing_station):
		_sync_quick_viewmodel()


## Variants owned for the wheel of [param slot]: id, label and model.
func _wheel_options(slot: StringName) -> Array:
	var options := []
	if _slot_kind(slot) == &"vaper":
		for tier in _owned_vaper_tiers():
			var id := StringName("vape_tier%d" % tier)
			options.append({"id": id, "label": VAPER_NAMES.get(tier, "Vaper %d" % tier), "model": _wheel_model(id, &"vape_tier1")})
	elif _slot_kind(slot) == &"phone":
		for tier: PhoneTierData in _phone_tiers:
			if tier.shop_item_id == &"" or _inventory.count_owned(tier.shop_item_id) > 0:
				for feature: String in tier.unlocked_features:
					if feature.begins_with("phone_tier"):
						options.append({"id": StringName(feature), "label": "Celular nivel %d" % tier.level, "model": _wheel_model(StringName(feature), &"phone_tier1")})
	return options


## Model of a wheel cell: the variant's own, else the base model of its kind, so a tier
## missing from [constant SLOT_MODELS] never draws an empty cell.
func _wheel_model(id: StringName, fallback: StringName) -> Resource:
	return SLOT_MODELS.get(id, SLOT_MODELS[fallback])


func _wheel_current(slot: StringName) -> StringName:
	if _slot_kind(slot) == &"vaper":
		return StringName("vape_tier%d" % _current_vaper_tier())
	return _physical_phone_item


## Wheel and test hooks.
func is_item_wheel_open() -> bool:
	return not _wheel_slot.is_empty()


## Each slot spins the 3D model of what it holds; an empty or unowned slot draws nothing.
func _refresh_slot_previews() -> void:
	var slots: Array[StringName] = hud.get_quick_slot_ids()
	var items := _inventory.quick_items()
	for index in slots.size():
		var product: StringName = items[index] if index < items.size() else &""
		var model: Resource = _slot_preview_model(product)
		if hud.get_slot_preview(slots[index]) != model:
			hud.set_slot_preview(slots[index], model)


func _slot_preview_model(product: StringName) -> Resource:
	if product == &"":
		return null
	if _is_placeable(product):
		return _product_model(product) if not _inventory.available_units(product).is_empty() else null
	match product:
		&"phone":
			return _product_model(&"phone")
		&"vaper":
			return _product_model(&"vaper") if _current_vaper_tier() > 0 else null
		&"celular_nivel_2", &"celular_nivel_3", &"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3", \
				&"papas", &"speedmin":
			return _product_model(product) if _inventory.count_owned(product) > 0 else null
	return _product_model(product) if not _inventory.available_units(product).is_empty() else null


## Product of a quick slot ("phone", "vaper", a tier or a consumable).
func _slot_product(slot: StringName) -> StringName:
	var index: int = hud.get_quick_slot_ids().find(slot)
	var items := _inventory.quick_items()
	return items[index] if index >= 0 and index < items.size() else &""


## "phone" or "vaper" when the slot holds the rotating item; the wheel only opens there.
func _slot_kind(slot: StringName) -> StringName:
	return _slot_product(slot)


## Viewmodel item a product shows in the hand and in its slot; &"hands" when none.
func _product_item(product: StringName) -> StringName:
	match product:
		&"phone":
			return _physical_phone_item if physical_displays else &"hands"
		&"celular_nivel_2", &"celular_nivel_3":
			if physical_displays and _inventory.count_owned(product) > 0:
				return StringName("phone_tier" + String(product).get_slice("_", 2))
		&"papas":
			if _inventory.count_owned(&"papas") > 0:
				return &"potato_chips"
		&"speedmin":
			if _inventory.count_owned(&"speedmin") > 0:
				return &"speedmin"
		&"vaper":
			var tier := _current_vaper_tier()
			if tier > 0:
				return StringName("vape_tier%d" % tier)
		&"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3":
			if _inventory.count_owned(product) > 0:
				return StringName("vape_tier" + String(product).get_slice("_", 2))
		_:
			if _is_placeable(product) and not _inventory.available_units(product).is_empty():
				return &"furniture_box"
	return &"hands"


func _selected_quick_product() -> StringName:
	var slots: Array[StringName] = hud.get_quick_slot_ids()
	var index := slots.find(hud.get_selected_quick_slot())
	var items := _inventory.quick_items()
	return items[index] if index >= 0 and index < items.size() else &""


func _sync_quick_viewmodel() -> void:
	if not is_instance_valid(_viewmodel):
		return
	var item := &"furniture_box" if _is_furnishing() else _product_item(_selected_quick_product())
	_viewmodel.equip(item)
	_viewmodel.show()


func _on_viewmodel_action(item: StringName) -> void:
	match item:
		&"furniture_box":
			if is_instance_valid(_placing_station):
				_finish_station_install()
				_sync_quick_viewmodel()
		&"waste_station_controller":
			if _view == View.CONSOLE_GESTURE:
				_open_waste_station()
		&"vape_tier1", &"vape_tier2", &"vape_tier3":
			_wellbeing.use_vaper(int(String(item).trim_prefix("vape_tier")))
		&"potato_chips", &"speedmin":
			var product: StringName = &"papas" if item == &"potato_chips" else &"speedmin"
			var left := -1
			if _inventory.hold_tick_seconds(product) <= 0.0:
				left = _consume_portion(product)
				if left == PORTION_REFUSED:
					return
			elif _inventory.count_owned(product) > 0:
				# Held sips were applied per tick; the clip end only decides the throw.
				left = _inventory.get_remaining_uses(product)
			if left > 0:
				# The packet still has bites: keep it equipped and open.
				return
			if left == 0 and _viewmodel.play_throw():
				# The instance leaves the inventory when the throw ends.
				return
			_finish_consumable()


## One completed tick of a held Speedmin: one sip. The last sip ends the hold so
## the use clip finishes and [method _on_viewmodel_action] throws the can.
func _on_viewmodel_hold_ticked(item: StringName) -> void:
	if item != &"speedmin" or _inventory.hold_tick_seconds(item) <= 0.0:
		return
	if _consume_portion(item) <= 0:
		_viewmodel.release_use()


## Spends one bite or sip of [param product] and applies its share of the
## effect; the first one of a packet or can also takes its effect unit.
## Returns the portions left, -1 when none is owned or [constant PORTION_REFUSED]
## when the effect is already full.
func _consume_portion(product: StringName) -> int:
	# A full effect refuses the portion before the bite is spent, so it stays in the
	# packet (A09-005).
	if _inventory.count_owned(product) > 0 and consumables.is_effect_full(product):
		_flash_prompt("Ya sientes todo el efecto: espera a que baje")
		return PORTION_REFUSED
	var left := _inventory.use_consumable(product)
	if left < 0:
		return left
	if left == _inventory.max_uses(product) - 1:
		if consumables.get_count(product) <= 0:
			consumables.add(product, 1)
		consumables.open_unit(product)
	consumables.use_portion(product)
	return left


func _on_viewmodel_throw_finished(_item: StringName) -> void:
	_finish_consumable()


## Removes the empty consumable once, then returns the viewmodel to hands.
func _finish_consumable() -> void:
	_inventory.discard_empty_consumables()
	_refresh_quick_inventory()
	hud.set_selected_quick_slot(&"")
	if is_instance_valid(_viewmodel):
		_viewmodel.equip(&"hands")
		if _view == View.WORLD:
			_viewmodel.show()


func _cycle_screen_wallpaper(target: WorldInteractable) -> void:
	var panel := target.get_parent() as MeshInstance3D
	var index := (int(panel.get_meta(&"wallpaper_index", 0)) + 1) % SCREEN_IMAGES.size()
	if not panel.has_meta(&"screen_off_material"):
		panel.set_meta(&"screen_off_material", panel.material_override)
	panel.set_meta(&"wallpaper_index", index)
	var image := SCREEN_IMAGES[index]
	if image == null:
		panel.material_override = panel.get_meta(&"screen_off_material") as Material
	else:
		var material := ShaderMaterial.new()
		material.shader = SCREEN_WALLPAPER
		material.set_shader_parameter(&"wallpaper", image)
		var panel_aspect := (panel.mesh as QuadMesh).size.aspect()
		var ratio := panel_aspect / image.get_size().aspect()
		material.set_shader_parameter(&"fit_scale", Vector2(maxf(1.0, ratio), maxf(1.0, 1.0 / ratio)))
		panel.material_override = material
	target.prompt_text = "Cambiar fondo · %s" % SCREEN_NAMES[index]
	_on_focus(target.interactable_id, target.interaction_kind, target.prompt_text)


func assign_waste_display(panel: MeshInstance3D, announce := true) -> void:
	if not is_instance_valid(panel) or panel == _tv_surface or _tv_camera_active:
		return
	_tv_surface = panel
	if announce:
		_prompt.text = "Pantalla asignada a la Waste Station"
		_prompt.show()


## After a placed screen is stored, link the authored house TV again when it is
## still in the world. With no surfaces left, the console opens without rendering
## on a physical display.
func _restore_default_display() -> void:
	for panel: Node in get_tree().get_nodes_in_group(&"waste_display_surface"):
		if is_instance_valid(panel) and _world.is_ancestor_of(panel) \
				and panel.get_meta(&"default_waste_display", false):
			assign_waste_display(panel as MeshInstance3D, false)
			return
	for panel: MeshInstance3D in _screen_units.values():
		if is_instance_valid(panel) and panel.is_inside_tree():
			assign_waste_display(panel, false)
			return
	_tv_surface = null


## [param power_on]: the player switches the console on (the boot chime plays); a
## return from the pause passes false and reopens it silently.
func _open_waste_station(power_on: bool = true) -> void:
	_set_view(View.WASTE_STATION)
	if power_on:
		_waste_screen.power_on()
	_viewmodel.hide()
	if not physical_displays or not is_instance_valid(_tv_surface):
		return
	_tv_idle_material = _tv_surface.material_override
	var unlit := StandardMaterial3D.new()
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unlit.albedo_texture = _tv_viewport.get_texture()
	_tv_surface.material_override = unlit
	_viewmodel.get_display_camera().fov = 55.0
	_saved_camera_pose = _player_camera.transform
	_tv_camera_active = true
	_frame_waste_display()


func _frame_waste_display() -> void:
	if not _tv_camera_active or not is_instance_valid(_tv_surface) or not is_instance_valid(_player_camera):
		return
	# The head still carries the view smoothing offset (up to ~12 cm at run speed). The
	# camera is a child of the head, so clear it before placing the camera by hand.
	if is_instance_valid(_player):
		_player.snap_view_smoothing()
	var bounds := _tv_surface.get_aabb()
	var aspect := _player_camera.get_viewport().get_visible_rect().size.aspect()
	var height := maxf(bounds.size.y * _tv_surface.global_basis.y.length(),
		bounds.size.x * _tv_surface.global_basis.x.length() / aspect)
	# 0.75 leaves the TV bezel visible around the embedded interface.
	# The player camera keeps its width, so its fov is horizontal: the screen has to
	# fit the vertical half-angle, which is that tangent divided by the aspect.
	var half_tan := tan(deg_to_rad(_player_camera.fov) * 0.5)
	if _player_camera.keep_aspect == Camera3D.KEEP_WIDTH:
		half_tan /= aspect
	var distance := height * 0.5 / (0.75 * half_tan)
	var target := _tv_surface.to_global(bounds.get_center())
	_player_camera.global_position = target + _tv_surface.global_basis.z.normalized() * distance
	_player_camera.look_at(target, _tv_surface.global_basis.y.normalized())


func _route_screen_input(event: InputEvent) -> void:
	var phone_active := _view == View.PHONE
	var viewport := _phone_viewport if phone_active else _tv_viewport
	var panel := _physical_phone_mesh if phone_active else _tv_surface
	if not is_instance_valid(panel):
		return
	if event is InputEventMouse:
		var camera: Camera3D = _viewmodel.get_display_camera() if phone_active else _player_camera
		var point: Vector2 = event.position * camera.get_viewport().get_visible_rect().size / get_viewport().get_visible_rect().size
		var uv := ScreenPointer.uv_at(camera, panel, point)
		var local_event := event.duplicate() as InputEventMouse
		local_event.position = uv * Vector2(viewport.size)
		local_event.global_position = local_event.position
		viewport.push_input(local_event, true)
		if phone_active and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_phone_press_uv = uv if Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv) else Vector2(-2, -2)
			elif _view == View.PHONE and uv.distance_to(_phone_press_uv) < 0.06:
				_viewmodel.play_phone_tap()
	else:
		viewport.push_input(event, true)
	get_viewport().set_input_as_handled()


func _on_phone_swiped(forward: bool) -> void:
	if _view == View.PHONE and is_instance_valid(_physical_phone_mesh) and not _preferences.read(&"reduce_motion"):
		_viewmodel.play_phone_swipe(forward)


func _sync_waste_console() -> void:
	if not is_instance_valid(_world):
		return
	if _world.has_method(&"starting_furniture"):
		return
	# Once the player places the owned console, the authored TV-stand prop must
	# step aside so there is only one playable WasteStation in the world.
	if _inventory.count_owned(&"wastestation") == 0 or _inventory.is_product_placed(&"wastestation"):
		if is_instance_valid(_waste_console):
			_waste_console.interaction_enabled = false
			_waste_console.queue_free()
			_waste_console = null
		return
	if is_instance_valid(_waste_console):
		return
	var spot := _world.find_child("WasteStationSpot", true, false) as Marker3D
	if spot == null:
		return
	_waste_console = WorldInteractable.new()
	_waste_console.interactable_id = &"wastestation"
	_waste_console.prompt_text = "Jugar en la Waste Station"
	_waste_console.collision_mask = 0
	_waste_console.monitoring = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.66, 0.58, 0.64)
	var volume := CollisionShape3D.new()
	volume.shape = shape
	volume.position.y = 0.29
	_waste_console.add_child(volume)
	spot.add_child(_waste_console)
	var model := waste_station_model.instantiate() as Node3D
	_waste_console.add_child(model)
	var bounds := AABB()
	var inverse := model.global_transform.affine_inverse()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := inverse * mesh.global_transform * mesh.get_aabb()
		bounds = box if not bounds.has_volume() else bounds.merge(box)
	if bounds.has_volume():
		var fit := 0.52 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		model.scale = Vector3.ONE * fit
		model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit


func _refresh_shop() -> void:
	_shop.set_assets(_inventory.get_sellable_assets())
	_shop.set_balance(economy.get_balance())


func _open_office(stage: StringName) -> void:
	if not progression.has_reached(stage):
		if progression.get_next_stage() != stage:
			_prompt.text = "Compra primero la oficina de Startup"
			_prompt.show()
			return
		if not progression.try_promote(stage, session.clock.get_day()):
			_prompt.text = "Necesitas %s" % CurrencyFormat.format(progression.get_promotion_fee(stage))
			_prompt.show()
			return
		if stage == CompanyProgression.STAGE_STARTUP and not _milestones.has_scene(RunMilestones.SCENE_STARTUP):
			_milestones.mark_scene(RunMilestones.SCENE_STARTUP)
		_configure_stage()
	_sync_doors()
	_refresh_office_layout()
	_advance_office_work()


func _mount_physical_offices() -> void:
	company.use_physical_offices()
	company.use_office_billing(_office_billing)
	_mount_office_video()
	company.staff_project_finished.connect(_on_staff_project_finished)
	company.employee_startled.connect(_on_employee_startled)
	company.employee_resigned.connect(_on_employee_resigned)
	_phone.team_app = &"crews"
	_phone.crews_reply_chosen.connect(_on_pay_reply)
	for stage in [&"startup", &"enterprise"]:
		var door: Node3D = _world.office_entrance(stage)
		door.access_requested.connect(_open_office.bind(stage))
		_physical_doors[stage] = door
	_sync_doors()
	_office_status = _mount(PROMPT) as Label
	_office_status.anchor_top = 0.0
	_office_status.anchor_bottom = 0.0
	_office_status.offset_top = 16.0
	_office_status.offset_bottom = 62.0
	_office_status.hide()
	_office_assignment = PopupMenu.new()
	app.presentation_mount.add_child(_office_assignment)
	_office_assignment.popup_hide.connect(func() -> void:
		if _view == View.OFFICE_ASSIGNMENT:
			_set_view(View.WORLD))
	_office_assignment.id_pressed.connect(_assign_office_employee)
	_office_actions = OFFICE_ACTIONS.new()
	app.presentation_mount.add_child(_office_actions)
	_office_actions.closed.connect(_close_office_actions)
	_office_actions.action_requested.connect(_on_office_action)
	company.team_changed.connect(_sync_office_team)


## One video pair at a time: each OfficeScrolltok keeps two decoders alive (A02-020).
func _mount_office_video() -> void:
	if is_instance_valid(_office_video):
		_office_video.queue_free()
	_office_video = OfficeScrolltok.new()
	add_child(_office_video)


func _refresh_office_layout() -> void:
	_meeting_setup_cache.clear()
	if is_instance_valid(_mission_manager):
		_mission_manager.notify_state_changed()  # Meeting facts are read from this layout.
	if _world.has_method(&"invalidate_office_navigation"):
		_world.invalidate_office_navigation()  # Placed or stored furniture changes the walkable cells.
	if _physical_doors.is_empty():
		_sync_office_banner()
		return
	_office_layout = OfficeLayout.scan(_world, _placed_furniture, _inventory)
	for unit: int in _office_layout.desks:
		var desk: Dictionary = _office_layout.desks[unit]
		if not desk.has("computer") or not desk.has("chair"):
			continue
		var computer: Node3D = _placed_furniture.get(desk.computer)
		var chair: Node3D = _placed_furniture.get(desk.chair)
		if is_instance_valid(computer) and is_instance_valid(chair):
			OfficeLayout.face_chair(computer, chair)
	_office_ready = {}
	_office_station_computers = {}
	for unit: int in _office_layout.desks:
		var desk: Dictionary = _office_layout.desks[unit]
		var stage := StringName(String(desk.room).get_slice("_", 0))
		if desk.missing.is_empty() and progression.has_reached(stage):
			var station_id := _office_station_id(unit)
			_office_ready[station_id] = desk.room
			_office_station_computers[station_id] = _inventory.item_product(int(desk.computer))
	var billing_mapping: Dictionary = {&"computer": OfficeBilling.PERSONAL_UNIT}
	for station: StringName in _office_ready:
		var unit := String(station).trim_prefix("desk_unit_").to_int()
		billing_mapping[station] = int(_office_layout.desks[unit].computer)
		if _legacy_office_stations.has(station):
			_office_billing.register_station(station, billing_mapping[station], _legacy_office_stations[station].tier)
	_office_billing.sync_stations(billing_mapping)
	_sync_office_team()


func _enterprise_furniture_missing() -> String:
	var staff := 0
	var stations := {}
	for station: Dictionary in company.get_stations():
		stations[station.id] = station.room
	for employee: Dictionary in company.get_employees():
		if String(stations.get(employee.station_id, "")).begins_with("enterprise_"):
			staff += 1
	var seats := maxi(1, staff)
	var missing: Array[String] = []
	if _office_layout.get("meeting_tables", 0) == 0:
		missing.append("mesa de reuniones grande")
	if int(_office_layout.get("meeting_chairs", 0)) < seats:
		missing.append("%d silla(s) de reunión" % (seats - int(_office_layout.get("meeting_chairs", 0))))
	return "" if missing.is_empty() else "Enterprise · Falta %s" % " y ".join(missing)


func _sync_office_team() -> void:
	_office_schedule_stamp = -1
	_sync_office_banner()
	company.sync_workstations(_office_ready, true, _office_station_computers)
	var employees := company.get_employees()
	_free_departed_portraits(employees)
	for employee: StringName in _pay_messages.keys():
		if not employees.any(func(entry: Dictionary) -> bool: return entry.id == employee):
			_phone.set_reply_options(_pay_messages[employee], PackedStringArray())
			_pay_messages.erase(employee)
	var active := {}
	for employee: Dictionary in employees:
		_sync_pay_message(employee)
		var id: StringName = employee.station_id
		if not _office_ready.has(id):
			continue
		var unit := String(id).trim_prefix("desk_unit_").to_int()
		active[unit] = employee.id
		var chair: int = _office_layout.desks[unit].get("chair", 0) if _office_layout.desks.has(unit) else 0
		if chair == 0:
			continue
		if _office_markers.has(unit) and is_instance_valid(_office_markers[unit]) \
				and _office_markers[unit].get_meta(&"employee") == employee.id \
				and _office_markers[unit].get_meta(&"chair") == chair:
			_office_markers[unit].set_meta(&"staff_state", employee)
			continue
		if _office_markers.has(unit) and is_instance_valid(_office_markers[unit]):
			_office_markers[unit].queue_free()
		_office_markers[unit] = _mark_office_desk(_placed_furniture[unit], employee, chair)
	for unit: int in _office_markers.keys():
		if not active.has(unit):
			if is_instance_valid(_office_markers[unit]):
				_office_markers[unit].queue_free()
			_office_markers.erase(unit)


func _update_office_schedule() -> void:
	# Nothing here is on screen outside the world view (A01-005).
	if not is_instance_valid(_office_video) or _view != View.WORLD:
		return
	var minute := session.clock.get_hour() * 60 + session.clock.get_minute()
	# Laptop texts follow the minute's work and the team; shifts and startles stay per frame.
	var stamp := session.clock.get_day() * 24 * 60 + minute
	var refresh_displays := stamp != _office_schedule_stamp
	if refresh_displays:
		_office_schedule_stamp = stamp
		_office_schedule_refreshes += 1
	var play_video := false
	var working_count := 0
	var office_prefix := ""
	match _audio.get_place():
		&"startup_office": office_prefix = "startup_"
		&"enterprise_office": office_prefix = "enterprise_"
	for marker: Node3D in _office_markers.values():
		var employee: Dictionary = marker.get_meta(&"staff_state")
		var actor := marker.get_node(^"SeatedEmployee") as OfficeWorker
		var on_shift: bool = minute >= CompanyState.WORK_START_MINUTE and minute < int(employee.departure_minute)
		actor.update_shift(on_shift, employee.status == CompanyState.STATUS_DISTRACTED, employee.can_work)
		var desk_unit := String(employee.station_id).trim_prefix("desk_unit_").to_int()
		var computer_unit := int(_office_layout.desks.get(desk_unit, {}).get("computer", 0))
		var computer: Node3D = _placed_furniture.get(computer_unit)
		if is_instance_valid(computer):
			var display: Node3D = computer.get_meta(&"employee_display") \
				if computer.has_meta(&"employee_display") else null
			if _staff_uses_computer(employee):
				if not office_prefix.is_empty() and String(actor.get_room()).begins_with(office_prefix):
					working_count += 1
				if not is_instance_valid(display):
					display = OFFICE_LAPTOP_DISPLAY.attach(computer)
					computer.set_meta(&"employee_display", display)
					refresh_displays = true
				if refresh_displays:
					display.show_work(_effective_tool(employee.station_id), _project_progress(employee.project_id))
			elif is_instance_valid(display):
				display.hide()
		if actor.is_showing_phone() and _within_startle_reach(actor):
			company.startle_employee(employee.id)
		play_video = play_video or (actor.is_showing_phone() and _player.global_position.distance_squared_to(actor.global_position) < 225.0)
	_office_video.set_active(play_video)
	if _audio.get_working_employees() != working_count:
		_audio.set_working_employees(working_count)


## The boss startles a worker only on the same floor and within a few horizontal
## metres. Vertical distance alone never crosses a floor, so a player upstairs
## does not scare the employees below.
func _within_startle_reach(actor: OfficeWorker) -> bool:
	if actor.get_room() != _room:
		return false
	var offset := actor.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length_squared() <= OFFICE_STARTLE_RADIUS * OFFICE_STARTLE_RADIUS


func _on_employee_startled(employee: StringName) -> void:
	for marker: Node3D in _office_markers.values():
		if marker.get_meta(&"employee") == employee:
			(marker.get_node(^"SeatedEmployee") as OfficeWorker).catch_phone()
			break
	# S07 (NAR-010): the first startle of the run is the full reaction. Later
	# startles still switch the employee back to work, they record nothing.
	if _milestones.mark_scene(RunMilestones.SCENE_OFFICE_PRETENDS):
		_audio.speak("Equipo", "¡Ah! Ya volvemos al trabajo.")


## A portrait viewport stays only while an employee on the team wears its look (A23-005).
func _free_departed_portraits(employees: Array[Dictionary]) -> void:
	var worn := {}
	for employee: Dictionary in employees:
		worn[_office_look_index(employee.id)] = true
	for index: int in _office_portraits.keys():
		if worn.has(index):
			continue
		if is_instance_valid(_office_portraits[index]):
			_office_portraits[index].queue_free()
		_office_portraits.erase(index)


func _office_portrait(index: int, look: Dictionary) -> Texture2D:
	if _office_portraits.has(index):
		return _office_portraits[index].get_texture()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(192, 192)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_world.add_child(viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("ded7c5")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.75
	viewport.add_child(environment)
	var avatar := MANNEQUIN_AVATAR.new()
	viewport.add_child(avatar)
	avatar.build(look)
	var rig := avatar.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	var head := rig.to_global(rig.get_bone_global_rest(rig.find_bone("head")).origin)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.52
	viewport.add_child(camera)
	camera.position = head + Vector3(0, 0.04, 1.2)
	camera.look_at(head + Vector3.UP * 0.03)
	camera.current = true
	_office_portraits[index] = viewport
	return viewport.get_texture()


func _open_pay_box(employee_id: StringName) -> void:
	if _view != View.WORLD:
		return
	for employee: Dictionary in company.get_employees():
		if employee.id != employee_id:
			continue
		var box := company.get_pay_box(employee_id)
		_office_action_employee = employee_id
		_office_action_mode = &"employee"
		_office_actions.show_employee(_employee_menu_data(employee), _office_projects(), box.balance, economy.get_balance())
		_set_view(View.PAY_BOX)
		return


func _office_projects() -> Array[Dictionary]:
	var projects: Array[Dictionary] = []
	var employee := _office_action_employee
	var open := contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	open.append_array(contracts.get_ids_with_status(ContractsState.STATUS_LATE))
	for id: StringName in open:
		if not contracts.needs_development(id):
			continue
		projects.append({"id": id, "title": _project_title(id), "eta": company.format_project_eta(employee, id)})
	return projects


func _close_office_actions() -> void:
	var mode := _office_action_mode
	_office_action_employee = &""
	_office_action_mode = &""
	if _view == View.PAY_BOX:
		if mode == &"computer":
			_set_view(View.WORLD)
		else:
			_set_view(View.WORLD)


func _on_office_action(action: StringName, value: Variant) -> void:
	if _view == View.PAY_BOX and _office_action_mode == &"employee":
		_advance_office_work()
		match action:
			&"deposit":
				var reason := company.deposit_pay_with_reason(_office_action_employee, int(value))
				if reason == CompanyState.DEPOSIT_OK:
					_run_office_operations()
				_refresh_employee_actions(_deposit_feedback(reason))
				return
			&"assign_project":
				var project := StringName(str(value))
				var assigned := company.assign(_office_action_employee, project)
				if assigned:
					_publish_staff_assignment(_office_action_employee, project)
				_refresh_employee_actions("Asignación actualizada" if assigned else "No se pudo asignar")
				return
			&"assign_duty":
				var duty := StringName(str(value))
				var assigned := company.assign_admin_duty(_office_action_employee, duty)
				if assigned and duty == CompanyState.DUTY_OPERATIONS:
					_run_office_operations()
				_refresh_employee_actions("Tarea actualizada" if assigned else "No se pudo asignar")
				return
	elif _view == View.PAY_BOX and _office_action_mode == &"computer":
		match action:
			&"watch_work":
				var unit := _active_computer_unit
				_office_actions.close_dialog()
				_open_computer(unit, true)
				return
			&"vibecode":
				var unit := _active_computer_unit
				_office_actions.close_dialog()
				_open_computer(unit)
				return
			&"install_tool":
				var changed := _office_billing.change_tool(_active_computer_station, int(value))
				_open_computer_actions(_active_computer_unit)
				_office_actions.set_feedback("Herramienta instalada" if changed else "No se pudo instalar")


func _deposit_feedback(reason: StringName) -> String:
	match reason:
		CompanyState.DEPOSIT_OK:
			return "Depósito recibido"
		CompanyState.DEPOSIT_REASON_INSUFFICIENT_FUNDS:
			return "Sin fondos suficientes en tu cartera"
		CompanyState.DEPOSIT_REASON_STATION_NOT_READY:
			return "El puesto del empleado no está listo"
		CompanyState.DEPOSIT_REASON_ZERO_AMOUNT:
			return "Ingresa un monto mayor a 0"
		_:
			return "No se pudo depositar"


func _tool_effect_text(tool_data: ToolTierData) -> String:
	# es-CO writes the decimal separator as a comma ("×2,5").
	var speed := str(int(tool_data.work_factor)) if is_equal_approx(tool_data.work_factor, roundf(tool_data.work_factor)) \
		else ("%.1f" % tool_data.work_factor).replace(".", ",")
	var zone_bonus := roundi((tool_data.zone_factor - 1.0) * 100.0)
	var zone := "zona +%d%%" % zone_bonus if zone_bonus > 0 else "zona base"
	return "Avance ×%s · %s" % [speed, zone]


func _computer_furniture_unit() -> int:
	return _active_computer_unit


func _refresh_employee_actions(feedback: String) -> void:
	for employee: Dictionary in company.get_employees():
		if employee.id == _office_action_employee:
			var box := company.get_pay_box(_office_action_employee)
			_office_actions.show_employee(_employee_menu_data(employee), _office_projects(), box.balance, economy.get_balance())
			_office_actions.set_feedback(feedback)
			return


func _open_computer_actions(unit: int) -> void:
	if _physical_doors.is_empty():
		_open_computer(unit)
		return
	if not _resolve_computer_station(unit):
		_flash_prompt("No se encontró una estación para este computador")
		return
	_office_action_mode = &"computer"
	var tool := _office_billing.get_tool_tier(_active_computer_station, CompanyState.BASE_TIER)
	var wallet := economy.get_balance()
	var worker := _computer_worker(_active_computer_station)
	var entries: Array[Dictionary] = []
	for tier: int in range(1, OfficeBilling.TOOLS.size()):
		var tool_data: ToolTierData = OfficeBilling.TOOLS[tier]
		var reason := ""
		if not progression.has_reached(tool_data.min_stage):
			reason = "Requiere Enterprise" if tool_data.min_stage == &"enterprise" else "Requiere Startup"
		elif wallet < tool_data.price_per_5_days:
			reason = "Faltan %s" % CurrencyFormat.format(tool_data.price_per_5_days - wallet)
		entries.append({"tier": tier, "name": tool_data.display_name, "effect": _tool_effect_text(tool_data),
			"price": tool_data.price_per_5_days, "selected": tier == tool, "available": reason.is_empty(),
			"reason": reason, "renewal_day": _office_billing.get_renewal_day(_active_computer_station)})
	var computer_name := "Equipo personal" if unit == 0 else "Equipo de oficina"
	var worker_name := String(worker.get("display_name", ""))
	var busy := "%s está trabajando en este equipo" % worker_name if not worker.is_empty() else ""
	_office_actions.show_computer(computer_name, entries, busy, wallet, not worker.is_empty(), worker_name)
	_set_view(View.PAY_BOX)


func _employee_menu_data(employee: Dictionary) -> Dictionary:
	employee.operations_unlocked = progression.has_reached(CompanyProgression.STAGE_ENTERPRISE)
	if employee.role == CompanyState.ROLE_ADMINISTRATIVE:
		employee.hint = "Coordinación de equipo atiende Crews. %s" % OFFICE_ACTIONS.OPERATIONS_DUTY_CAPTION
	if employee.project_id != &"":
		employee.project_title = _project_title(employee.project_id)
		employee.progress = "%d%%" % roundi(_project_progress(employee.project_id) * 100.0)
	if is_instance_valid(_world):
		var index := _office_look_index(employee.id)
		employee.portrait = _office_portrait(index, MANNEQUIN_AVATAR.normalize(OFFICE_LOOKS[index]))
	return employee


func _office_look_index(employee_id: StringName) -> int:
	return posmod(String(employee_id).get_slice("_", 1).to_int() - 1, OFFICE_LOOKS.size())


func _resolve_computer_station(unit: int) -> bool:
	_active_computer_unit = unit
	if unit == 0:
		_active_computer_station = &"computer"
		return true
	for desk: int in _office_layout.get("desks", {}):
		if int(_office_layout.desks[desk].get("computer", 0)) == unit:
			_active_computer_station = _office_station_id(desk)
			if not _office_ready.has(_active_computer_station):
				_active_computer_station = StringName("computer_unit_%d" % unit)
				_office_billing.register_station(_active_computer_station, unit)
			return true
	_active_computer_station = StringName("computer_unit_%d" % unit)
	return _office_billing.register_station(_active_computer_station, unit)


func _sync_pay_message(employee: Dictionary) -> void:
	var missed: int = company.get_pay_box(employee.id).missed
	var current: StringName = _pay_messages.get(employee.id, &"")
	var announce: bool = _pay_synced.has(employee.id) and _crews_available()
	_pay_synced[employee.id] = true
	if missed == 0:
		if current != &"":
			_phone.set_reply_options(current, PackedStringArray())
			_pay_messages.erase(employee.id)
		return
	var id := StringName("pay_notice_%s_%d" % [employee.id, absi(missed)])
	# The notice shares Crews' bounded staff history: once newer messages push it out,
	# post it again (quietly) so the pay box can still be acknowledged from the phone.
	if id == current and _phone.has_crews_message(id):
		return
	announce = announce and id != current
	_pay_messages[employee.id] = id
	# UX-D1 B: an employee talks to the player in Crews, never in the client app.
	_phone.add_staff_crews_message({"id": id, "author": employee.display_name, "unread": missed > 0,
		"body": "Jefe, no hay fondos en mi caja. Me faltan recursos para trabajar. ¿Pasa algo?",
		"notify": missed > 0}, announce)
	if missed > 0:
		_phone.set_reply_options(id, PackedStringArray(["Ya lo vi. Voy a revisar tu caja."]))


func _on_pay_reply(message_id: StringName, _option: int) -> void:
	for employee: StringName in _pay_messages:
		if _pay_messages[employee] == message_id and company.acknowledge_pay(employee):
			_phone.set_reply_options(message_id, PackedStringArray())
			return


func _mark_office_desk(desk: Node3D, employee: Dictionary, chair: int) -> Node3D:
	var bounds: AABB = _world._bounds(desk)
	var marker := Node3D.new()
	marker.name = "EmployeeDeskMarker"
	marker.set_meta(&"employee", employee.id)
	marker.set_meta(&"chair", chair)
	marker.set_meta(&"staff_state", employee)
	# Keep the markers out of the desk's geometry and collision measurements.
	desk.get_parent().add_child(marker)
	marker.global_transform = desk.global_transform
	marker.global_position = desk.to_global(Vector3(bounds.end.x - 0.17, bounds.end.y, bounds.position.z + 0.18))
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.23, 0.12, 0.15)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("a46f42")
	mesh.material = material
	box.mesh = mesh
	marker.add_child(box)
	box.position.y = 0.06
	var pay: WorldInteractable = _world._target(marker, AABB(Vector3(-0.115, 0, -0.075), mesh.size),
		&"office_pay_box", "Caja de nómina · %s" % employee.display_name, Vector3.ZERO)
	pay.set_meta(&"employee", employee.id)
	var pole := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.008
	rod.bottom_radius = 0.012
	rod.height = 0.33
	pole.mesh = rod
	marker.add_child(pole)
	pole.position = Vector3(-0.23, 0.165, -0.02)
	var portrait := Sprite3D.new()
	var index := _office_look_index(employee.id)
	var look := MANNEQUIN_AVATAR.normalize(OFFICE_LOOKS[index])
	portrait.texture = _office_portrait(index, look)
	portrait.pixel_size = 0.001
	portrait.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(portrait)
	portrait.position = Vector3(-0.23, 0.43, 0)
	var nameplate := Label3D.new()
	nameplate.text = employee.display_name
	nameplate.font_size = 24
	nameplate.pixel_size = 0.0018
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(nameplate)
	nameplate.position = Vector3(-0.23, 0.57, 0)
	var actor := OfficeWorker.new()
	actor.name = "SeatedEmployee"
	marker.add_child(actor)
	var desk_unit := String(employee.station_id).trim_prefix("desk_unit_").to_int()
	var desk_data: Dictionary = _office_layout.desks[desk_unit]
	actor.setup(_world, desk, _placed_furniture[chair], _placed_furniture[desk_data.computer],
		desk_data.room, look, _office_video.get_texture())
	return marker


func _focused_office_desk() -> int:
	if _office_layout.is_empty() or not is_instance_valid(_player_camera):
		return 0
	if not is_instance_valid(_player):
		return 0
	# The controller's own per-tick target is limited to the interaction reach. The ray
	# is not read here: it is disabled and its last cast can be the 8 m meeting probe.
	var target := _player.get_focused_interactable()
	var unit := int(target.get_meta(&"furniture_unit", 0)) if target != null else 0
	if unit == 0:
		# A desk missing a computer or a chair has no such key; matching unit 0
		# here would tag every non-furniture target (shop products included).
		return 0
	if _office_layout.desks.has(unit):
		return unit
	# Looking at the computer or the chair of a ready desk also assigns to it.
	for desk_unit: int in _office_layout.desks:
		var desk: Dictionary = _office_layout.desks[desk_unit]
		if int(desk.get(&"computer", 0)) == unit or int(desk.get(&"chair", 0)) == unit:
			return desk_unit
	return 0


func _update_office_hold(delta: float) -> void:
	if is_instance_valid(_office_status):
		var office := StringName(String(_room).get_slice("_", 0))
		_office_status.visible = _view == View.WORLD and _office_banner.has(office)
		if _office_status.visible:
			_office_status.text = _office_banner[office]
	if _office_hold_unit == 0:
		return
	if _view != View.WORLD or _focused_office_desk() != _office_hold_unit or _player.is_holding():
		_cancel_office_hold()
		return
	_office_hold_time += delta
	_prompt.text = ""
	_prompt.set_hold_progress(minf(_office_hold_time / OFFICE_ASSIGN_HOLD, 1.0))
	_prompt.show()
	if _office_hold_time >= OFFICE_ASSIGN_HOLD:
		var unit := _office_hold_unit
		_cancel_office_hold()
		_open_office_assignment(unit)


func _cancel_office_hold() -> void:
	_office_hold_unit = 0
	_on_hold_cancelled(&"pickup")


func _open_office_assignment(unit: int) -> void:
	var desk: Dictionary = _office_layout.desks[unit]
	if not desk.missing.is_empty():
		_flash_prompt("Al puesto le falta %s" % " y ".join(desk.missing))
		return
	var station := _office_station_id(unit)
	if not _office_ready.has(station):
		_flash_prompt("Primero desbloquea este edificio")
		return
	var employees := company.get_employees()
	for employee: Dictionary in employees:
		if employee.station_id == station:
			_flash_prompt("Puesto de %s" % employee.display_name)
			return
	if employees.is_empty():
		_flash_prompt("Contrata primero en %s → Equipo" % _phone.APP_NAMES[_phone.team_app])
		return
	_office_assignment.clear()
	_office_assignment.set_meta(&"station", station)
	for employee: Dictionary in employees:
		_office_assignment.add_item(employee.display_name)
		_office_assignment.set_item_metadata(_office_assignment.item_count - 1, employee.id)
	_set_view(View.OFFICE_ASSIGNMENT)
	_office_assignment.popup_centered()


func _assign_office_employee(index: int) -> void:
	var employee: StringName = _office_assignment.get_item_metadata(index)
	var station: StringName = _office_assignment.get_meta(&"station")
	var assigned := company.assign_workstation(employee, station)
	_set_view(View.WORLD)
	_flash_prompt("Puesto asignado a %s" % company.get_employee_label(employee) if assigned else "Puesto ocupado o edificio al límite")


func _office_station_id(unit: int) -> StringName:
	return StringName("desk_unit_%d" % unit)


func _sync_doors() -> void:
	for stage: StringName in _company_doors:
		_company_doors[stage].set_open(progression.has_reached(stage))
	for stage: StringName in _physical_doors:
		_physical_doors[stage].access_locked = not progression.has_reached(stage)
		_physical_doors[stage].locked_prompt = "Comprar %s" % String(stage).capitalize()
		_physical_doors[stage].locked_price = progression.get_promotion_fee(stage)


func _configure_stage() -> void:
	var stage := progression.get_stage()
	_offers = OfferBoard.new(_content.clients_for_stage(stage), contracts.get_clients())
	_offers.use_ledger(_offer_ledger)
	_offers.set_stage(stage)
	_offers.client_of_day_changed.connect(_on_client_of_day_changed)
	daily_meetings.set_stage(stage)
	_phone.set_company_stage(stage)
	_sync_contacts()
	_audio.set_stage(stage)
	_team.refresh()
	_sync_all_policies()
	_sync_offer_policy_matches()
	# Promotion pays the fee (and relabels) before the stage changes; shelf prices are per stage.
	_label_shop_displays()
	_restore_street_client()


func to_save() -> Dictionary:
	var data := company.to_save()
	data["office_billing"] = _office_billing.to_save()
	data["office_crews"] = _office_crews.to_save()
	return data


func from_save(data: Dictionary) -> bool:
	var state := data.duplicate()
	var billing: Variant = state.get("office_billing", {})
	var crews: Variant = state.get("office_crews", {})
	var legacy := not state.has("office_billing")
	if not billing is Dictionary or not crews is Dictionary:
		return false
	state.erase("office_billing")
	state.erase("office_crews")
	var previous_billing := _office_billing.to_save()
	var previous_crews := _office_crews.to_save()
	if not (legacy or _office_billing.from_save(billing)):
		return false
	if not _office_crews.from_save(crews if data.has("office_crews") else OfficeCrews.new().to_save()) \
			or not company.from_save(state):
		_office_billing.from_save(previous_billing)
		_office_crews.from_save(previous_crews)
		return false
	_legacy_office_stations = state.stations if legacy else {}
	if legacy:
		_office_billing.initialize_legacy(int(state.day))
	return true


func _advance_office_work(whole_minutes := false) -> void:
	if _physical_doors.is_empty():
		return
	var hour := session.clock.get_hour_float()
	var minute := (hour if hour >= GameClock.WAKE_HOUR else hour + 24.0) * 60.0
	company.advance_work_to(floorf(minute) if whole_minutes else minute)


func _on_day_changed(day: int) -> void:
	# First, so the day's charges below are recorded under the new day.
	economy.begin_day(day)
	_phone.set_day(day)
	_set_meeting_ray_clearance(false)
	_client_visits.on_day(day, _world)
	_street_client.on_day(day, _world)
	_advance_client_visit()
	for lost_id: StringName in appointments.lose_expired(day):
		_client_visits.report_missed(lost_id, _client_name_of(lost_id))
		# A missed recovery meeting leaves the project late; the player can ask again.
		if appointments.get_context(lost_id) != Appointments.CONTEXT_RECOVERY:
			contracts.mark_lost(lost_id)
		_refresh_contract(lost_id, contracts.get_status(lost_id))
	daily_meetings.expire_before(day)
	if is_instance_valid(_world) and _world.has_method(&"restock_d2"):
		_world.restock_d2(day)
		_record_d2_stock()
	contracts.advance_day(day)
	contracts.get_clients().recover_day()
	company.advance_day(day)
	_publish_daily_offers(day)
	_run_office_operations()
	scope_changes.roll_day(day, _milestones.is_aserrador_unlocked(), day)
	events.advance_day(day)
	_refresh_clock()
	progression.advance_day(day)
	_refresh_project_picker()


func _on_hour_changed(hour: int) -> void:
	company.advance_hour(hour)
	_run_office_operations()
	if _view == View.COMPUTER and not _watching_employee and not _physical_doors.is_empty():
		var worker := _computer_worker(_active_computer_station)
		if not worker.is_empty():
			if _vibecoding.is_active():
				_pending_employee_takeover_unit = _active_computer_unit
				_flash_prompt("Empieza el turno de %s. Termina este intento para ceder el computador." % worker.display_name)
			else:
				_open_computer(_active_computer_unit, true)
	if not _physical_doors.is_empty():
		if hour == CompanyState.PAY_BOX_WARNING_HOUR:
			_payroll_warning_pending_day = session.clock.get_day()
		_flush_payroll_warnings()
	if not _physical_doors.is_empty() and hour in [9, 12, 15, 17]:
		_send_staff_update(hour)
	daily_meetings.advance_hour(session.clock.get_day(), hour)
	_advance_client_visit()
	consumables.advance_game_hours(1.0)
	events.advance_hour(hour)
	contracts.advance_hour(session.clock.get_day(), hour)
	var late := not contracts.get_ids_with_status(ContractsState.STATUS_LATE).is_empty()
	_wellbeing.awake_hour(_vibecoding.is_active(), late, _scrolltok)
	_sync_deadline_hours(hour)
	_sync_computer_zone()
	_refresh_project_picker()


func _run_office_operations() -> void:
	if _physical_doors.is_empty():
		return
	company.fund_operational_payroll()
	if session.clock.get_day() > GameClock.FIRST_DAY and not _milestones.has_scene(RunMilestones.SCENE_FIRST_NEGOTIATION):
		return
	for decision: Dictionary in policies.run_operations(session.clock.get_day(), SessionContent.INTRO.id):
		if decision.assigned_to != &"":
			_publish_staff_assignment(decision.assigned_to, decision.offer_id)
	if policies.take_operations_idle_notice(session.clock.get_day()):
		_announce_after_fade("Operaciones no acepta contratos: activa una política en Equipo.")


## Feeds the phone the hours left on every contract it shows, so its deadline
## warning (and the stress of 19_state_modifiers.md section 1) can fire. A contract
## is late once the clock passes its deadline hour.
func _sync_deadline_hours(hour: int) -> void:
	var day := session.clock.get_day()
	for shown: Dictionary in _phone.get_contracts():
		var id: StringName = shown["id"]
		if contracts.get_status(id) not in [ContractsState.STATUS_ACTIVE, ContractsState.STATUS_READY]:
			continue
		_phone.set_contract_hours_left(id, float(contracts.get_hours_until_deadline(id, day, hour)))


func _on_employee_resigned(employee_id: StringName) -> void:
	var info: Dictionary = company.get_last_resignation(employee_id)
	if info.is_empty():
		return
	_show_staff_messages(_office_crews.publish_resignation_notice(info))


func _on_staff_project_finished(project: StringName, employee: StringName) -> void:
	var balance_before := economy.get_balance()
	if not contracts.deliver(project, economy):
		return
	if _view == View.COMPUTER and _current_project == project:
		_vibecoding.finish()
		_computer.set_session_active(false, "El equipo ya entregó este proyecto")
	for entry: Dictionary in company.get_employees():
		if entry.id == employee:
			_publish_staff(StringName("staff_delivered_%s" % project), &"delivered", entry, project,
				{"payment": CurrencyFormat.format(economy.get_balance() - balance_before)})
			return


func _send_staff_update(hour: int) -> void:
	if not _crews_available():
		return
	var staff := _active_crews_staff()
	_show_staff_messages(_office_crews.advance(staff))
	var active: Array[Dictionary] = []
	for employee: Dictionary in staff:
		if employee.role == CompanyState.ROLE_DEVELOPMENT:
			active.append(employee)
	if active.is_empty():
		return
	var day := session.clock.get_day()
	var sender: Dictionary = active[posmod(hour + day, active.size())]
	var kind: StringName = &"idle"
	var project: StringName = sender.project_id
	match contracts.get_status(project) if project != &"" else &"":
		ContractsState.STATUS_LATE:
			kind = &"late"
		ContractsState.STATUS_ACTIVE:
			kind = &"blocked" if company.get_tool_tier(sender.station_id) <= 0 else &"progress"
	_publish_staff(StringName("staff_update_%d_%d" % [day, hour]), kind, sender, project)


func _active_crews_staff() -> Array[Dictionary]:
	var staff: Array[Dictionary] = []
	var minute := session.clock.get_hour() * 60 + session.clock.get_minute()
	for employee: Dictionary in company.get_employees():
		if employee.can_work and minute >= CompanyState.WORK_START_MINUTE and minute < employee.departure_minute:
			staff.append(employee)
	return staff


## AUT-003: every policy decision is visible, in Crews and on the policy screen.
func _on_policy_decision(decision: Dictionary) -> void:
	var data := _content.get_contract(decision.get("offer_id", &""))
	var title := String(decision.get("offer_id", "")) if data == null else data.title
	var who := PolicyLog.responsible(decision)
	var cause := PolicyLog.error_cause(company, who) if decision.get("wrong", false) else ""
	var enabled := policies.get_policies().filter(func(policy: Dictionary) -> bool: return policy.enabled).map(
		func(policy: Dictionary) -> StringName: return policy.id)
	var text := PolicyLog.line(decision, title, _employee_name(decision.get("assigned_to", &""), "un desarrollador"),
		cause, PolicyLog.policy_text(decision, enabled))
	var author := _employee_name(who, "Encargado de políticas")
	var day := session.clock.get_day()
	var tick := PolicyLog.hour_tick(day, session.clock.get_hour())
	var alert := PolicyLog.should_alert(decision, tick, _policy_alert_tick) and _crews_available()
	if alert:
		_policy_alert_tick = tick
	_phone.add_policy_log("Día %d · %s: %s" % [day, author, text], alert)


func _employee_name(employee_id: StringName, fallback: String) -> String:
	for employee: Dictionary in company.get_employees():
		if employee.id == employee_id:
			return employee.display_name
	return fallback


func _publish_staff_assignment(employee_id: StringName, project: StringName) -> void:
	if project == &"":
		return
	for employee: Dictionary in _active_crews_staff():
		if employee.id == employee_id:
			var id := StringName("staff_start_%s_%s_%d" % [employee_id, project, session.clock.get_day()])
			_publish_staff(id, &"start", employee, project)
			return


func _publish_staff(id: StringName, kind: StringName, sender: Dictionary, project: StringName, details: Dictionary = {}) -> void:
	var staff := _active_crews_staff()
	if not staff.any(func(entry: Dictionary) -> bool: return entry.id == sender.id):
		# Work can finish on the exact boundary of the shift.
		if kind != &"delivered":
			return
		staff.append(sender)
	var context := {"title": "el equipo"}
	context.merge(details)
	if project != &"":
		var data := _content.get_contract(project)
		if data != null:
			context.title = data.title
		context.progress = roundi(100.0 * contracts.get_work_done(project) / maxf(1.0, contracts.get_work_required(project)))
	_show_staff_messages(_office_crews.publish(id, kind, sender, staff, context))


## One batch (an event and its replies, or OfficeCrews.advance() follow-ups, up to
## MAX_PENDING) notifies at most once: the rest arrive unread but quiet. Stress is
## charged by the phone's notification_posted, so also once per batch (BAL-D7).
func _show_staff_messages(messages: Array[Dictionary]) -> void:
	var notified := false
	for entry: Dictionary in messages:
		var notify: bool = entry.notify and not notified and _crews_available()
		_phone.add_staff_crews_message(entry, notify)
		if notify:
			notified = true
			_audio.play_cue(&"notification")


## The clock stays at 04:00 until sleep; work goes on, but the protagonist is
## as sleepy as the bar allows. Also called on Continue, because restoring a
## locked clock emits no day_locked.
func _on_day_locked() -> void:
	_stop_waste_session()
	var vitals := app.get_player_vitals()
	vitals.set_bar_value(&"sleep", vitals.get_bar_capacity(&"sleep"))
	_refresh_clock()


## ScrollTok is a LeisureState session (BUG-D8): it owns the x1-x2.5 clock curve
## and the dopamine pulses with DopamineResistance. The immersion focus is
## visual only and never raises the clock.
func _set_scrolltok(active: bool) -> void:
	if active and not events.is_service_available(UnexpectedEvents.SERVICE_SCROLLTOK):
		_scrolltok = false
		_phone.set_scrolltok_active(false)
		_stop_scrolltok_session()
		return
	_scrolltok = active
	_phone.set_scrolltok_active(active)
	if active:
		_start_scrolltok_session()
	else:
		_stop_scrolltok_session()


func _start_scrolltok_session() -> void:
	if _leisure == null or _leisure.is_active() or session.clock.is_locked():
		return
	var phone_tier := _active_phone_tier()
	if phone_tier != null:
		_leisure.set_phone_level(phone_tier.level)
	_leisure.start(LeisureState.SOURCE_SCROLLTOK)


func _stop_scrolltok_session() -> void:
	if _leisure != null and _leisure.is_active() \
			and _leisure.get_source() == LeisureState.SOURCE_SCROLLTOK:
		_leisure.stop()
	if _leisure == null or not _leisure.is_active():
		session.clock.time_scale = 1.0


func _on_waste_session_start_requested() -> void:
	if _leisure == null or session.clock.is_locked():
		if is_instance_valid(_waste_screen):
			_waste_screen.set_session_active(false)
		return
	if _leisure.is_active() and _leisure.get_source() == LeisureState.SOURCE_WASTESTATION:
		_waste_screen.set_session_active(true)
		return
	if _leisure.start(LeisureState.SOURCE_WASTESTATION):
		_waste_screen.set_session_active(true)
	else:
		_waste_screen.set_session_active(false)


func _on_waste_session_end_requested() -> void:
	_stop_waste_session()


func _stop_waste_session() -> void:
	if _leisure != null and _leisure.is_active() \
			and _leisure.get_source() == LeisureState.SOURCE_WASTESTATION:
		_leisure.stop()
	elif is_instance_valid(_waste_screen) \
			and (_waste_screen.is_session_active() or _waste_screen.is_start_pending()):
		_waste_screen.set_session_active(false)


func _on_leisure_stopped(source: StringName) -> void:
	if source == LeisureState.SOURCE_WASTESTATION and is_instance_valid(_waste_screen) \
			and (_waste_screen.is_session_active() or _waste_screen.is_start_pending()):
		_waste_screen.set_session_active(false)


func _refresh_clock() -> void:
	var clock := session.clock
	var minute := clock.get_day() * 1440 + clock.get_hour() * 60 + clock.get_minute()
	if minute == _last_clock_minute:
		return
	_last_clock_minute = minute
	_sync_office_banner()
	hud.set_day(clock.get_day())
	hud.set_time(clock.get_hour(), clock.get_minute())
	hud.set_day_locked(clock.is_locked())
	_phone.set_status_time("%02d:%02d" % [clock.get_hour(), clock.get_minute()])


func _current_meeting_place() -> StringName:
	return ClientVisits.place_for_stage(progression.get_stage())


## Desk chairs that complete workstations hold; they are never meeting seats.
func _reserved_chairs() -> Dictionary:
	return _office_layout.get("reserved_chairs", {})


## Public for the mission chain: whether the current venue can host a meeting.
func is_meeting_ready() -> bool:
	return _meeting_pair_ready()


func _meeting_pair_ready() -> bool:
	return bool(_meeting_setup()["ready"])


## Chairs that serve the best meeting table of the current venue (0 to 2+),
## from the same verdict as [method is_meeting_ready] and contract acceptance.
func get_meeting_chair_count() -> int:
	return int(_meeting_setup()["chairs"])


## The shared meeting-furniture verdict for the venue the next meeting uses.
## Reuses the last verdict until furniture changes; [param fresh] forces a new
## one for decisions that must not trust it, such as accepting a contract.
func _meeting_setup(fresh := false) -> Dictionary:
	if not is_instance_valid(_world):
		return {"ready": false, "tables": 0, "chairs": 0, "reason": &"no_table", "line": "", "hint": ""}
	var place := _current_meeting_place()
	if fresh or _meeting_setup_cache.is_empty() or _meeting_setup_place != place:
		_meeting_setup_place = place
		_meeting_setup_cache = MeetingFurniture.assess(
			_world, _placed_furniture, _inventory, place, 2, false, _reserved_chairs()
		)
	return _meeting_setup_cache


func _accept_contract(id: StringName) -> void:
	var day := session.clock.get_day()
	var data := _content.get_contract(id)
	# S02/S03: the intro commission is worked before the first meeting (S04), so
	# it opens directly. Every other offer waits for its acquisition meeting.
	if data != null and data.is_intro:
		if contracts.schedule_offer(id, day) and contracts.open_project(id, day):
			_refresh_contract(id, contracts.get_status(id))
			_flash_prompt("Proyecto abierto. A trabajar.")
		else:
			_refresh_contract(id, contracts.get_status(id))
		return
	var setup := _meeting_setup(true)
	if not bool(setup["ready"]):
		_refresh_contract(id, ContractsState.STATUS_OFFER)
		var where := ClientVisits.place_label(_current_meeting_place())
		if data != null:
			_phone.add_chat_message(StringName("offer_blocked:%s" % id), _content.client_name(data.client_id),
				ContractMessages.refusal_line(setup, where), false)
		_flash_prompt(ContractMessages.refusal_prompt(setup, where))
		return
	if not contracts.schedule_offer(id, day):
		_refresh_contract(id, contracts.get_status(id))
		return
	_street_client.on_offer_resolved(id, _world)
	var when := appointments.schedule(id, day, progression.get_stage())
	_refresh_contract(id, ContractsState.STATUS_NEGOTIATION)
	if when < 1:
		return
	var client := "El cliente" if data == null else _content.client_name(data.client_id)
	_phone.add_chat_message(
		StringName("meeting_booked:%s" % id), client,
		"Listo. Nos vemos el día %d a las 9. Todavía no trabajes: primero la reunión. Si ese día duermes sin hacerla, se pierde." % when
	)
	_flash_prompt("Reunión el día %d a las 9." % when)


## One plain line in Mensajes and on the prompt: what the meeting did to the contract.
func _tell_meeting_result(mode: StringName, result: StringName) -> void:
	var data := _content.get_contract(_meeting_contract)
	var client := "El cliente" if data == null else _content.client_name(data.client_id)
	var body := ""
	var flash := ""
	if mode == AserradorRules.CONTEXT_ACQUISITION:
		if result == AserradorRules.RESULT_FAILED:
			body = "Eso fue un papelón. No me gustó ni un segundo. Se pierde el contrato: no hay proyecto."
			flash = "%s: se perdió el contrato. No hay proyecto." % client
		else:
			var until := contracts.get_deadline_day(_meeting_contract)
			var tone := "Quedó." if result == AserradorRules.RESULT_PERFECT else "Pasó raspando, pero quedó."
			body = "%s El proyecto arranca hoy. Tienes hasta el día %d. Ábrelo en el computador." % [tone, until]
			flash = "%s: proyecto hasta el día %d. Ábrelo en el computador." % [client, until]
	elif mode == AserradorRules.CONTEXT_RECOVERY:
		if not aserrador_meeting.was_recovery_settled():
			body = "La reunión terminó, pero el proyecto ya no se puede cerrar así. Queda como estaba. Revisa %s." % _phone.APP_NAMES[_phone.contracts_app]
			flash = "%s: la recuperación no se pudo registrar." % client
		elif result == AserradorRules.RESULT_PERFECT:
			body = "Salvado: cobras como si hubieras entregado a tiempo y tu clientela confía más en ti."
			flash = "%s: recuperación perfecta, cobras como a tiempo." % client
		elif result == AserradorRules.RESULT_PARTIAL:
			body = "Se salvó a medias: cobras el precio completo, pero perdiste 8 de confianza."
			flash = "%s: cobro completo, -8 de confianza." % client
		else:
			body = "No se pudo salvar: el contrato se pierde y perdiste 15 de confianza."
			flash = "%s: se perdió el contrato." % client
	elif result == AserradorRules.RESULT_FAILED:
		body = "Eso no salió. El encargo sigue como estaba. Revisa %s." % _phone.APP_NAMES[_phone.contracts_app]
		flash = "La reunión no salió."
	else:
		body = "Listo. La reunión quedó. Revisa el encargo en %s." % _phone.APP_NAMES[_phone.contracts_app]
		flash = "Reunión lista. Revisa %s." % _phone.APP_NAMES[_phone.contracts_app]
	_phone.add_chat_message(
		StringName("meeting_result:%s:%d" % [_meeting_contract, session.clock.get_day()]),
		client, body
	)
	_flash_prompt(flash)


## Publishes offers according to the stage supply rules owned by OfferSupply:
## tutorial 1-contract cap until m06 (excluding LATE, X-D5), then up to 3 open
## Freelancer contracts, or daily top-up to offers_per_day in later stages.
func _publish_daily_offers(day: int) -> void:
	var published: Array[Dictionary] = _offer_supply.publish(
		contracts, _offers, day, progression.get_stage(), _offer_tutorial_cap_active()
	)
	if not published.is_empty():
		policies.run_day(day, published)


func _offer_tutorial_cap_active() -> bool:
	return is_instance_valid(_mission_manager) \
		and not _mission_manager.get_completed_missions().has(OFFER_TUTORIAL_MISSION)


func _say_self(line: String) -> void:
	_audio.speak("Protagonista", line)


## The tutorial contract cannot be dropped: missions and the shop unlock wait on it.
func _reject_contract(id: StringName) -> void:
	if id == ContractsState.INTRO_CONTRACT_ID:
		return
	if contracts.cancel(id):
		_street_client.on_offer_resolved(id, _world)


func _cancel_contract(id: StringName) -> void:
	if id != ContractsState.INTRO_CONTRACT_ID:
		var negotiating := contracts.get_status(id) == ContractsState.STATUS_NEGOTIATION
		if negotiating and appointments.get_state(id) == Appointments.STATE_IN_PROGRESS:
			_flash_prompt("Estás en plena reunión. Termínala primero.")
		elif contracts.cancel(id) and negotiating:
			_drop_booked_meeting(id)
	_phone.set_contract_state(id, contracts.get_status(id))


## A cancelled negotiation takes its appointment, and its visitor if one is
## already on the way, with it.
func _drop_booked_meeting(id: StringName) -> void:
	appointments.cancel(id)
	if _client_visits.contract_id != id:
		return
	if is_instance_valid(_client_visits.visitor):
		_send_client_away()
	else:
		_client_visits.clear()


## A recovery meeting that was booked but not held belongs to a late project. If the
## project is delivered or cancelled another way first, the booking goes with it.
func _release_recovery_booking(id: StringName, status: StringName) -> void:
	if status != ContractsState.STATUS_LATE \
			and appointments.get_context(id) == Appointments.CONTEXT_RECOVERY \
			and appointments.get_state(id) == Appointments.STATE_SCHEDULED:
		_drop_booked_meeting(id)


func _deliver_contract(id: StringName) -> void:
	contracts.deliver(id, economy)
	_phone.set_contract_state(id, contracts.get_status(id))


## The player chose to try to save a late project (CON-021): book the recovery
## meeting and tell them the risk of each outcome. The contract stays late until
## the meeting resolves it to delivered or lost.
func _on_recover_requested(id: StringName) -> void:
	if not _crews_available() \
			or contracts.get_status(id) != ContractsState.STATUS_LATE \
			or contracts.get_remaining_work(id) > 0.0:
		_phone.set_contract_state(id, contracts.get_status(id))
		_flash_prompt(CREWS_DOWN_TEXT if not _crews_available() else "Para recuperar un atraso, termina el trabajo primero.")
		return
	if appointments.get_state(id) == Appointments.STATE_SCHEDULED \
			and appointments.get_context(id) == Appointments.CONTEXT_RECOVERY:
		_phone.set_contract_state(id, contracts.get_status(id))
		_flash_prompt("Ya pediste la reunión de recuperación.")
		return
	var when := appointments.schedule_recovery(id, session.clock.get_day() + 1)
	_phone.set_contract_state(id, contracts.get_status(id))
	if when < 1:
		return
	var data := _content.get_contract(id)
	var client := "El cliente" if data == null else _content.client_name(data.client_id)
	_phone.add_chat_message(
		StringName("recovery_booked:%s" % id), client,
		"Intentemos salvarlo. Ganas la reunión y cobras el precio completo; sale a medias y cobras completo pero pierdes 8 de confianza; fracasa y se pierde el contrato y 15 de confianza. Nos vemos el día %d a las 9." % when
	)
	_flash_prompt("Reunión de recuperación el día %d a las 9." % when)


func _refresh_contract(id: StringName, state: StringName) -> void:
	var data := _content.get_contract(id)
	if data == null:
		return
	var client := _content.client_name(data.client_id)
	var expected := roundi(contracts.get_quality_expected(id))
	var payment := contracts.get_agreed_price(id)
	if state == ContractsState.STATUS_NEGOTIATION:
		for offer: Dictionary in _phone.get_contract_offers():
			if offer["id"] == id:
				_phone.remove_contract_offer(id)
				break
		var when := appointments.get_day(id)
		_phone.show_contract(
			id, client, data.title, payment,
			"Día %d · 09:00" % when,
			roundi(contracts.get_work_required(id)), roundi(contracts.get_work_done(id)),
			expected, data.difficulty, state
		)
		return
	if state == ContractsState.STATUS_OFFER:
		_complete_profile_scene()
		var pitch_id := StringName("offer_pitch:%s" % id)
		# Re-showing a pitch (a refused Aceptar) keeps the read state the player left.
		_phone.add_chat_message(pitch_id, client, ContractMessages.pitch(data.title, payment, data.deadline_days,
			data.is_intro, _phone.APP_NAMES[_phone.contracts_app]), _chat_unread(pitch_id))
		_phone.show_contract_offer(id, client, data.title, payment, "%d días" % data.deadline_days, data.work_units, expected, data.difficulty)
		_sync_offer_policy_match(id)
		return
	for offer: Dictionary in _phone.get_contract_offers():
		if offer["id"] == id:
			_phone.remove_contract_offer(id)
			break
	if state == ContractsState.STATUS_CANCELLED and contracts.get_accepted_day(id) < 0:
		return
	_phone.show_contract(
		id, client, data.title, payment, _deadline(id), roundi(contracts.get_work_required(id)),
		_shown_work_done(id), expected, data.difficulty, state
	)


## Rounded work done that never reads as complete while work is left, so a late
## card offers Entregar only when the domain will accept it.
func _shown_work_done(id: StringName) -> int:
	var shown := roundi(contracts.get_work_done(id))
	if contracts.get_remaining_work(id) > 0.0:
		shown = mini(shown, roundi(contracts.get_work_required(id)) - 1)
	return shown


func _on_contract_conditions_changed(id: StringName) -> void:
	if contracts.has_contract(id):
		_refresh_contract(id, contracts.get_status(id))


func _on_delivered(id: StringName, amount: int) -> void:
	attributes.register_delivery()
	_sync_contacts()
	_phone.set_reputation(roundi(contracts.get_clients().get_reputation()))
	var quality := roundi(contracts.get_quality(id))
	_phone.add_delivery_reply(StringName("delivery:%s" % id), id, "Pago recibido: %s." % CurrencyFormat.format(amount),
		ContractMessages.late_label(-contracts.get_hours_until_deadline(id, session.clock.get_day(), session.clock.get_hour())), quality,
		quality < roundi(contracts.get_quality_expected(id)))
	if progression.get_stage() == OfferBoard.STAGE_FREELANCER:
		_publish_daily_offers(session.clock.get_day())


## OQ-08: Redactar lists the clients with 50 esteem and a delivered contract.
func _sync_contacts() -> void:
	ClientContacts.sync(_phone, contracts, func(client_id: StringName) -> String:
		var client := _content.get_client(client_id)
		return "" if client == null else client.display_name)


func _on_outreach_requested(client_id: StringName) -> void:
	var day := session.clock.get_day()
	var slots := _offer_supply.slots_to_publish(contracts, _offers, day, progression.get_stage(), _offer_tutorial_cap_active())
	ClientContacts.answer(_phone, contracts, _offers, client_id, day, slots, events.get_run_seed())


## Whether [param message_id] is unread in Mensajes; a message not shown yet counts as unread.
func _chat_unread(message_id: StringName) -> bool:
	for message: Dictionary in _phone.get_chat_messages():
		if message["id"] == message_id:
			return message["unread"]
	return true


func _deadline(id: StringName) -> String:
	if contracts.get_deadline_hour(id) < 0:
		return "Día %d" % contracts.get_deadline_day(id)
	var clock_hour: int = (ContractsState.DAY_START_HOUR + contracts.get_deadline_hour(id)) % ContractsState.HOURS_PER_DAY
	var day := contracts.get_deadline_day(id)
	# A deadline that ends the workday (04:00) reads as the day alone.
	if clock_hour == GameClock.LOCK_HOUR:
		return "Día %d" % day
	return "Día %d, %02d:00" % [day, clock_hour]


func _staff_uses_computer(employee: Dictionary) -> bool:
	var minute := session.clock.get_hour() * 60 + session.clock.get_minute()
	return employee.role == CompanyState.ROLE_DEVELOPMENT and employee.can_work \
		and minute >= CompanyState.WORK_START_MINUTE and minute < int(employee.departure_minute) \
		and not _daily_staff.has(employee.id) and contracts.needs_development(employee.project_id)


func _computer_worker(station: StringName) -> Dictionary:
	for employee: Dictionary in company.get_employees():
		if employee.station_id == station and _staff_uses_computer(employee):
			return employee
	return {}


func _effective_tool(station: StringName) -> int:
	return CompanyState.CONTINGENCY_TIER if events.is_ai_outage_active() else company.get_tool_tier(station) if _physical_doors.is_empty() else _office_billing.get_tool_tier(station, CompanyState.BASE_TIER)


func _project_title(id: StringName) -> String:
	var data := _content.get_contract(id)
	return data.title if data != null else String(id)


func _project_progress(id: StringName) -> float:
	var total := contracts.get_work_required(id)
	return contracts.get_work_done(id) / total if total > 0.0 else 0.0


func _active_computer_tier() -> int:
	var product: StringName = _inventory.item_product(_active_computer_unit) if _active_computer_unit > 0 else &""
	return CompanyState.computer_tier_for_product(product)


func _open_computer(unit := 0, watch_only := false, preferred_project: StringName = &"") -> void:
	_active_computer_unit = unit
	if not _physical_doors.is_empty() and not _resolve_computer_station(unit):
		_flash_prompt("No se encontró una estación para este computador")
		return
	var worker := _computer_worker(_active_computer_station) if not _physical_doors.is_empty() else {}
	if watch_only and worker.is_empty():
		_flash_prompt("El equipo ya está libre")
		return
	_watching_employee = not worker.is_empty()
	_set_view(View.COMPUTER)
	var tool := _effective_tool(_active_computer_station)
	_computer.set_tool_level(maxi(tool - 1, 0))
	if _watching_employee:
		_vibecoding.finish()
		_computer.set_project_choices([])
		_current_project = worker.project_id
		_computer.set_contract(_current_project, _content.client_name(contracts.get_client_id(_current_project)), _project_title(_current_project), _deadline(_current_project))
		_refresh_computer()
		_computer.set_session_active(false, "%s está trabajando · Solo lectura" % worker.display_name)
		return
	var workable := _workable_projects()
	if workable.is_empty():
		_computer.set_project_choices([])
		_computer.clear_contract()
		_computer.set_session_active(false, "Acepta una oferta desde el celular")
	elif preferred_project != &"" and preferred_project in workable:
		_computer.set_project_choices([])
		_start_computer_project(preferred_project, tool)
	elif workable.size() == 1:
		_computer.set_project_choices([])
		_start_computer_project(workable[0], tool)
	else:
		_vibecoding.finish()
		_current_project = &""
		_computer.clear_contract()
		_computer.set_project_choices(_computer_project_choices(workable))
		_computer.set_session_active(false, "Elige un proyecto para empezar")


# Active projects first, then late ones that still need work (X-D2, T-524).
func _workable_projects() -> Array[StringName]:
	var ids := contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	ids.append_array(contracts.get_ids_with_status(ContractsState.STATUS_LATE).filter(contracts.needs_development))
	return ids


func _computer_project_choices(ids: Array[StringName]) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for id: StringName in ids:
		var data := _content.get_contract(id)
		var client_id := data.client_id if data != null else contracts.get_client_id(id)
		choices.append({
			"id": id,
			"client": _content.client_name(client_id),
			"title": data.title if data != null else _project_title(id),
			"deadline": _deadline(id),
			"progress": _project_progress(id),
			"late": contracts.get_status(id) == ContractsState.STATUS_LATE,
		})
	return choices


func _start_computer_project(project_id: StringName, tool: int) -> void:
	_current_project = project_id
	var data := _content.get_contract(_current_project)
	var client_id := data.client_id if data != null else contracts.get_client_id(_current_project)
	var title := data.title if data != null else _project_title(_current_project)
	_computer.set_contract(_current_project, _content.client_name(client_id), title, _deadline(_current_project))
	if _vibecoding.start(_current_project, _active_computer_station, contracts.create_view(_current_project), StringName(str(tool)), _active_computer_tier()):
		_sync_computer_zone()
		_refresh_computer()
		_computer.set_session_active(true)


## Keeps the picker honest while it is open (T-524): a project that ended, went late
## or lost its work since the picker was built must not stay as a row. One survivor
## starts, as it does when the station opens; none leaves the "accept an offer" hint.
func _refresh_project_picker() -> void:
	if _view != View.COMPUTER or _watching_employee or not _computer.is_project_picker_visible():
		return
	var workable := _workable_projects()
	var previous_ids: Array[StringName] = []
	for entry: Dictionary in _computer.get_project_choices():
		previous_ids.append(entry["id"])
	if workable.size() < previous_ids.size():
		_flash_prompt("Un proyecto de la lista ya no está disponible")
	if workable.is_empty():
		_computer.set_project_choices([])
		_computer.clear_contract()
		_computer.set_session_active(false, "Acepta una oferta desde el celular")
	elif workable.size() == 1:
		_computer.set_project_choices([])
		_start_computer_project(workable[0], _effective_tool(_active_computer_station))
	else:
		_computer.set_project_choices(_computer_project_choices(workable))


func _on_computer_project_selected(project_id: StringName) -> void:
	if _view != View.COMPUTER or _watching_employee:
		return
	if project_id not in _workable_projects():
		_flash_prompt("Ese proyecto ya no está disponible")
		_refresh_project_picker()
		return
	_start_computer_project(project_id, _effective_tool(_active_computer_station))


func _on_work_added(id: StringName, _applied: float, _remaining: float) -> void:
	_refresh_contract(id, contracts.get_status(id))
	if _view == View.COMPUTER and _watching_employee and _current_project == id:
		_refresh_computer()


## A press the session ignores (a repeat in a buffed crossing) gets no result, so the
## screen drops its pending mark instead of waiting for one.
func _on_attempt_requested(indicator_position: float, crossing_index: int) -> void:
	if not _vibecoding.attempt(indicator_position, crossing_index) and _vibecoding.is_active():
		_computer.discard_pending_attempt()


func _on_attempt_resolved(hit: bool, _work_added: float) -> void:
	_refresh_computer()
	_computer.show_attempt_result(hit)
	_sync_computer_zone()
	if _pending_employee_takeover_unit >= 0:
		var unit := _pending_employee_takeover_unit
		_pending_employee_takeover_unit = -1
		_complete_employee_takeover.call_deferred(unit)


func _complete_employee_takeover(unit: int) -> void:
	if _view != View.COMPUTER or _watching_employee or unit != _active_computer_unit \
			or _computer_worker(_active_computer_station).is_empty():
		return
	_open_computer(unit, true)


## Sends the current state modifiers to the session, then draws exactly what the
## session will judge: the zone (moved after a hit), the psychosis decoy and the
## sweep time. The center goes before the width so a width change slides.
func _sync_computer_zone() -> void:
	if _view != View.COMPUTER or not _vibecoding.is_active():
		return
	_vibecoding.set_state_modifiers(_wellbeing.get_state_modifiers())
	var width := _vibecoding.get_effective_zone_ratio()
	_computer.set_zone_center(_vibecoding.get_zone_center())
	_computer.set_zone(width * consumables.get_zone_factor())
	_computer.set_decoy_zone(width if _vibecoding.has_decoy_zone() else 0.0, _vibecoding.get_decoy_center())
	_computer.set_crossing_seconds(_vibecoding.get_crossing_seconds())
	_computer.set_elucubration_active(_wellbeing.is_buff_active())


func _refresh_computer() -> void:
	_computer.set_progress(contracts.get_work_done(_current_project) / contracts.get_work_required(_current_project))
	_computer.set_quality(contracts.get_quality(_current_project) / 100.0)


func _on_work_finished(reason: StringName) -> void:
	var message := ""
	if reason == VibecodingSession.REASON_COMPLETED:
		message = "Proyecto listo: entrégalo desde el celular"
	_computer.set_session_active(false, message)


func _close_computer() -> void:
	_watching_employee = false
	_vibecoding.finish()
	_computer.set_project_choices([])
	if is_instance_valid(_office_actions):
		_office_actions.hide()
	if _view == View.COMPUTER:
		_set_view(View.WORLD)


func _crews_available() -> bool:
	return events.is_service_available(UnexpectedEvents.SERVICE_CREWS)


func _on_event_started(event_id: StringName) -> void:
	hud.show_event_started(event_id, events.get_event_detail(event_id))
	app.get_player_vitals().adjust_bar_value(&"stress", events.get_start_stress(event_id))
	if _scrolltok and not events.is_service_available(UnexpectedEvents.SERVICE_SCROLLTOK):
		_set_scrolltok(false)
	if event_id == UnexpectedEvents.EVENT_AI_OUTAGE and _view == View.COMPUTER and _vibecoding.is_active():
		var unit := _computer_furniture_unit()
		var project := _current_project
		_vibecoding.finish()
		_open_computer(unit, false, project)


## A Crews notification stresses the player even with the phone put away; a muted
## phone posts nothing (19_state_modifiers.md section 1). The title screen replays
## saved state, which must not charge stress again.
func _on_phone_notification_posted(app_id: StringName) -> void:
	if app_id == &"crews" and _view != View.TITLE:
		_shift_bar(&"stress", EVENTS_CONFIG.crews_banner_stress_delta)


func _on_deadline_warning_raised(_contract_id: StringName) -> void:
	_shift_bar(&"stress", EVENTS_CONFIG.deadline_warning_stress_delta)


## Adds [param points] on the GDD 0-100 scale to a normalized player bar.
func _shift_bar(bar_id: StringName, points: float) -> void:
	app.get_player_vitals().adjust_bar_value(bar_id, points / 100.0)


func _flush_payroll_warnings() -> void:
	if _physical_doors.is_empty() or _payroll_warning_pending_day != session.clock.get_day():
		return
	if not _crews_available():
		return
	_payroll_warning_pending_day = 0
	_show_staff_messages(_office_crews.publish_payroll_warnings(
		session.clock.get_day(), company.get_unpaid_pay_boxes()))


func _on_event_ended(event_id: StringName) -> void:
	hud.show_event_ended(event_id)
	if event_id == UnexpectedEvents.EVENT_CONNECTIVITY:
		_flush_payroll_warnings()
	if event_id == UnexpectedEvents.EVENT_AI_OUTAGE and _view == View.COMPUTER and _vibecoding.is_active():
		var unit := _computer_furniture_unit()
		var project := _current_project
		_vibecoding.finish()
		_open_computer(unit, false, project)


## Chairs that serve the best meeting table of [param stage]'s office. Read from
## the layout scan, so it changes only when the furniture does.
func get_daily_seat_count(stage: StringName) -> int:
	return int(_office_layout.get("seats_by_office", {}).get(stage, 0))


## True while an office team meeting can still be held today: in the 09:00 to
## 13:00 window, from Startup on, and not yet attended. Unlike
## [method DailyMeetings.team_meeting] it creates nothing, so it is safe to poll.
func _team_meeting_pending() -> bool:
	var clock := session.clock
	var hour := clock.get_hour()
	if progression.get_stage() == CompanyProgression.STAGE_FREELANCER \
			or hour < DailyMeetings.OPEN_HOUR or hour >= DailyMeetings.DUE_HOUR:
		return false
	return not daily_meetings.is_team_meeting_done(clock.get_day())


## The office banner only shows when a team meeting is pending, the company has
## staff and the table is not yet served by two chairs facing it.
func _sync_office_banner() -> void:
	_office_banner.clear()
	if company == null or daily_meetings == null or not _team_meeting_pending() \
			or company.get_employees().is_empty():
		return
	for office: StringName in [&"startup", &"enterprise"]:
		var seats := get_daily_seat_count(office)
		if seats < 2:
			_office_banner[office] = "Reunión diaria · Sillas junto a la mesa: %d/2" % seats
		elif office == &"enterprise":
			var missing := _enterprise_furniture_missing()
			if not missing.is_empty():
				_office_banner[office] = "Reunión diaria · %s" % missing


func _start_office_daily(unit: int) -> void:
	if _view != View.WORLD or _is_furnishing() or is_instance_valid(_daily_table) \
			or progression.get_stage() == CompanyProgression.STAGE_FREELANCER:
		return
	var table: Node3D = _placed_furniture.get(unit)
	if not is_instance_valid(table):
		return
	var room: StringName = _world.office_room_at(table.global_position + Vector3.UP * 0.18)
	var office := String(room).get_slice("_", 0)
	if office not in ["startup", "enterprise"]:
		return
	var point := table.to_local(_player.global_position)
	var bounds: AABB = _world._bounds(table)
	var nearest := point.clamp(bounds.position, bounds.end)
	if point.distance_to(nearest) > 2.0:
		_flash_prompt("Acércate a la mesa para iniciar la reunión")
		return
	var seats: Array = _office_layout.get("daily_chairs", {}).get(unit, [])
	if seats.size() < 2:
		var setup: Dictionary = MeetingFurniture.assess(
			_world, _placed_furniture, _inventory, StringName(office), 2, false, _reserved_chairs())
		var hint := String(setup["hint"])
		_flash_prompt(hint if not hint.is_empty() else "Coloca dos sillas mirando esta mesa.")
		return
	var clock := session.clock
	var hour := clock.get_hour()
	if hour < DailyMeetings.OPEN_HOUR or hour >= DailyMeetings.DUE_HOUR:
		_flash_prompt("La reunión diaria es de 09:00 a 13:00")
		return
	var daily := daily_meetings.team_meeting(clock.get_day(), hour)
	if daily == null:
		_flash_prompt("La reunión diaria de hoy ya se hizo")
		return
	for marker: Node3D in _office_markers.values():
		var actor := marker.get_node(^"SeatedEmployee") as OfficeWorker
		if not String(actor.get_room()).begins_with(office + "_"):
			continue
		for seat: int in seats:
			var chair: Node3D = _placed_furniture[seat]
			var client := _client_visits.visitor
			if _daily_seats.has(chair) or _player.is_sitting_on(chair) \
					or (is_instance_valid(client) and client.reserves(chair)):
				continue
			if actor.join_daily(table, chair):
				_daily_staff[marker.get_meta(&"employee")] = actor
				_daily_seats.append(chair)
				break
		if _daily_seats.size() == seats.size():
			break
	if _daily_staff.is_empty():
		_flash_prompt("Aún no hay empleados disponibles con paso hasta la mesa")
		return
	_daily_table = table
	_daily_pending = daily
	_daily_wait = 20.0


func _update_daily_gathering(delta: float) -> void:
	if _daily_pending == null:
		return
	if not is_instance_valid(_daily_table):
		_cancel_daily_gathering("La mesa ya no está disponible.")
		return
	if _is_furnishing():
		_cancel_daily_gathering("El amueblado interrumpió la reunión.")
		return
	if _view != View.WORLD:
		return
	var seated := _daily_attendees().size()
	_daily_wait -= delta
	if seated < _daily_staff.size() and _daily_wait > 0.0:
		_prompt.text = "El equipo va hacia la mesa (%d/%d) · Escribe las letras en El Aserrador" % [
			seated, _daily_staff.size(),
		]
		_prompt.show()
		return
	if seated == 0:
		_cancel_daily_gathering("No llegaron empleados. Deja libre el paso a las sillas.")
		return
	var meeting := _daily_pending
	_daily_pending = null
	_meeting_contract = meeting.get_project_id()
	# One table meeting covers every pending project (BUG-D5).
	var also := daily_meetings.get_team_project_ids(session.clock.get_day())
	if not _begin_sawing_meeting(meeting.get_id(), _meeting_contract, AserradorRules.CONTEXT_DAILY, also):
		_end_meeting()


func _cancel_daily_gathering(reason: String) -> void:
	_release_daily_staff()
	_flash_prompt("Reunión diaria cancelada. %s" % reason)


func _daily_attendees() -> Array[StringName]:
	var seated: Array[StringName] = []
	for id: StringName in _daily_staff:
		var actor := _daily_staff[id]
		if is_instance_valid(actor) and actor.is_seated_at_daily():
			seated.append(id)
	return seated


## The team always counts as having met; the productivity boost is the reward for
## winning the meeting (BAL-D8 A), so a failed one gives none and says so.
func _finish_office_daily(result: StringName) -> void:
	var attendees := _daily_attendees()
	daily_meetings.attend_team(session.clock.get_day())
	if result == AserradorRules.RESULT_FAILED:
		_flash_prompt("Reunión fallida · %d asistentes: sin bonus de productividad" % attendees.size())
		return
	company.boost_daily_attendees(attendees)
	_flash_prompt("Reunión lista · %d asistentes: +25 %% de productividad durante 2 horas" % attendees.size())


func _release_daily_staff() -> void:
	for actor: OfficeWorker in _daily_staff.values():
		if is_instance_valid(actor):
			actor.return_from_daily()
	_daily_staff.clear()
	_daily_seats.clear()
	_daily_pending = null
	_daily_table = null


func _on_daily_meetings_generated(_day: int, _meetings: Array) -> void:
	_sync_daily_meetings()


func _sync_daily_meetings() -> void:
	var current := daily_meetings.get_meetings()
	var keep: Dictionary[StringName, bool] = {}
	for meeting: DailyMeetings.DailyMeeting in current:
		if not meeting.get_project_id().is_empty():
			keep[meeting.get_id()] = true
	for existing: Dictionary in _phone.get_daily_meetings():
		if not keep.has(existing["id"]):
			_phone.remove_daily_meeting(existing["id"])
	for meeting: DailyMeetings.DailyMeeting in current:
		if keep.has(meeting.get_id()):
			_phone.show_daily_meeting(meeting.get_id(), meeting.get_project_id(), "09:00 a 13:00", meeting.get_state())


func _on_daily_meeting_changed(meeting_id: StringName, state: StringName) -> void:
	_sync_office_banner()
	if _has_phone_daily_meeting(meeting_id):
		_phone.set_daily_meeting_state(meeting_id, state)
	if state in [DailyMeetings.STATE_SKIPPED, DailyMeetings.STATE_EXPIRED, DailyMeetings.STATE_DELEGATED]:
		_phone.set_reputation(roundi(contracts.get_clients().get_reputation()))


func _has_phone_daily_meeting(meeting_id: StringName) -> bool:
	for entry: Dictionary in _phone.get_daily_meetings():
		if entry["id"] == meeting_id:
			return true
	return false


func _sync_daily_meeting_state(meeting_id: StringName) -> void:
	var meeting := daily_meetings.get_meeting(meeting_id)
	if meeting != null and _has_phone_daily_meeting(meeting_id):
		_phone.set_daily_meeting_state(meeting_id, meeting.get_state())


## A meeting scheduled for a later morning stays on the agenda, but Atender,
## Saltar and Delegar wait until 09:00 of its day.
func _refuse_closed_meeting(meeting_id: StringName) -> bool:
	var meeting: DailyMeetings.DailyMeeting = daily_meetings.get_meeting(meeting_id)
	if meeting == null or _daily_meeting_is_open(meeting):
		return false
	_sync_daily_meeting_state(meeting_id)
	_flash_prompt("La reunión abre a las 09:00")
	return true


func _daily_meeting_is_open(meeting: DailyMeetings.DailyMeeting) -> bool:
	if meeting.get_day() > session.clock.get_day():
		return false
	var hour: int = int(session.clock.get_hour())
	return not (meeting.get_day() == session.clock.get_day() and hour >= GameClock.WAKE_HOUR and hour < 9)


## Crews Atender starts the Aserrador meeting even in a physical office, without
## the table and its +25 % boost (OQ-25, X-D8). The meeting counts as attended
## only once it has started, so a failed start leaves the card pending.
func _on_meeting_attend_requested(meeting_id: StringName) -> void:
	if _refuse_closed_meeting(meeting_id):
		return
	if not _crews_available() or _view in [View.CINEMATIC, View.MEETING]:
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt(CREWS_DOWN_TEXT if not _crews_available() else "Termina lo que estás haciendo primero.")
		return
	var meeting := daily_meetings.get_meeting(meeting_id)
	if meeting == null or not meeting.is_pending():
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt("Esa reunión ya no está disponible.")
		return
	if _view == View.PHONE:
		_close_overlay()
	var cancelled_gathering := _daily_pending != null
	_release_daily_staff()
	# The result message is filed under this project; _end_meeting clears it (also on a failed start).
	_meeting_contract = meeting.get_project_id()
	if not _begin_sawing_meeting(meeting_id, _meeting_contract, AserradorRules.CONTEXT_DAILY):
		_end_meeting()
		_sync_daily_meeting_state(meeting_id)
		var message := "La reunión no pudo empezar. Inténtalo de nuevo."
		if cancelled_gathering:
			message = "Reunión diaria cancelada. Atendiste una tarjeta de Crews. La reunión no pudo empezar."
		_flash_prompt(message)
		return
	daily_meetings.attend(meeting_id)
	if cancelled_gathering:
		_flash_prompt("Reunión diaria cancelada. Atendiste una tarjeta de Crews.")


func _on_meeting_skip_requested(meeting_id: StringName) -> void:
	if _refuse_closed_meeting(meeting_id):
		return
	if not _crews_available() or not daily_meetings.skip(meeting_id):
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt(CREWS_DOWN_TEXT if not _crews_available() else "Esa reunión ya no se puede saltar.")


func _on_meeting_delegate_requested(meeting_id: StringName) -> void:
	if _refuse_closed_meeting(meeting_id):
		return
	if not _crews_available():
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt(CREWS_DOWN_TEXT)
		return
	var coordinator := policies.get_coordination_employee()
	if coordinator == &"":
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt("Necesitas un coordinador para delegar la reunión.")
	elif daily_meetings.delegate(meeting_id, coordinator, session.clock.get_day()) == null:
		_sync_daily_meeting_state(meeting_id)
		_flash_prompt("No se pudo delegar esa reunión.")


func _on_scope_change_requested(
	request_id: StringName,
	contract_id: StringName,
	work_percent: int,
	price_percent: int,
	esteem_cost: int
) -> void:
	_phone.show_change_request(
		request_id,
		contract_id,
		"El cliente pide ampliar el alcance del proyecto.",
		work_percent,
		price_percent,
		esteem_cost,
		ScopeChanges.STATE_PENDING
	)


func _on_scope_negotiation_requested(_request_id: StringName, _contract_id: StringName) -> void:
	if _view == View.PHONE:
		_close_overlay()
	_flash_prompt("El cliente vendrá a negociar en %s." % ClientVisits.place_label(_current_meeting_place()))
	_advance_client_visit()


func _on_scope_request_answered(request_id: StringName, state: StringName) -> void:
	if _has_phone_change_request(request_id):
		_phone.set_change_request_state(request_id, state)
	_phone.set_reputation(roundi(contracts.get_clients().get_reputation()))


## Requests still open (pending or negotiating) in a save made before S04 stay out of
## the phone until El Aserrador unlocks (T-543): nobody can answer one before the story
## introduces the scope meetings. Answered requests are history and always show.
func _scope_request_visible(request: ScopeChanges.ScopeChangeRequest) -> bool:
	return _milestones.is_aserrador_unlocked() or request.get_state() in ScopeChanges.FINAL_STATES


func _sync_scope_changes() -> void:
	var current := scope_changes.get_requests().filter(_scope_request_visible)
	var keep: Dictionary[StringName, bool] = {}
	for req: ScopeChanges.ScopeChangeRequest in current:
		keep[req.get_id()] = true
	for existing: Dictionary in _phone.get_change_requests():
		if not keep.has(existing["id"]):
			_phone.remove_change_request(existing["id"])
	for req: ScopeChanges.ScopeChangeRequest in current:
		_phone.show_change_request(
			req.get_id(),
			req.get_contract_id(),
			"El cliente pide ampliar el alcance del proyecto.",
			ScopeChanges.WORK_PERCENT,
			ScopeChanges.PRICE_PERCENT,
			ScopeChanges.ESTEEM_COST,
			req.get_state()
		)


func _has_phone_change_request(request_id: StringName) -> bool:
	for entry: Dictionary in _phone.get_change_requests():
		if entry["id"] == request_id:
			return true
	return false


func _sync_change_request_state(request_id: StringName) -> void:
	var req := scope_changes.get_request(request_id)
	if req != null and _has_phone_change_request(request_id):
		_phone.set_change_request_state(request_id, req.get_state())


func _scope_request_blocked(request_id: StringName) -> bool:
	var request := scope_changes.get_request(request_id)
	return request != null and not _scope_request_visible(request)


func _on_change_accept_requested(request_id: StringName) -> void:
	if _scope_request_blocked(request_id):
		return
	if not _crews_available() or not scope_changes.accept(request_id):
		_sync_change_request_state(request_id)
		_flash_prompt(CREWS_DOWN_TEXT if not _crews_available() else "Ese cambio ya no se puede aceptar.")


func _on_change_negotiate_requested(request_id: StringName) -> void:
	if _scope_request_blocked(request_id):
		return
	if not _crews_available() or _view in [View.CINEMATIC, View.MEETING] or not scope_changes.begin_negotiation(request_id):
		_sync_change_request_state(request_id)
		if not _crews_available():
			_flash_prompt(CREWS_DOWN_TEXT)
		elif _view in [View.CINEMATIC, View.MEETING]:
			_flash_prompt("Termina lo que estás haciendo primero.")
		else:
			_flash_prompt("Ese cambio ya no se puede negociar.")


func _on_change_reject_requested(request_id: StringName) -> void:
	if _scope_request_blocked(request_id):
		return
	if not _crews_available() or not scope_changes.reject(request_id):
		_sync_change_request_state(request_id)
		_flash_prompt(CREWS_DOWN_TEXT if not _crews_available() else "Ese cambio ya no se puede rechazar.")


func _on_policy_value_requested(policy_id: StringName, value: int) -> void:
	if not _crews_available() or not policies.set_policy(policy_id, value, policies.is_policy_enabled(policy_id)):
		_sync_policy(policy_id)


func _on_policy_toggle_requested(policy_id: StringName, enabled: bool) -> void:
	var current := policies.get_policy(policy_id)
	if not _crews_available() or current.is_empty() or not policies.set_policy(policy_id, int(current["value"]), enabled):
		_sync_policy(policy_id)


func _on_policy_changed(policy_id: StringName, value: int, enabled: bool) -> void:
	_phone.set_policy(policy_id, value, enabled)
	_sync_offer_policy_matches()


func _sync_policy(policy_id: StringName) -> void:
	var current := policies.get_policy(policy_id)
	if not current.is_empty():
		_phone.set_policy(policy_id, int(current["value"]), bool(current["enabled"]))


## Canonical difficulty for the max-difficulty policy; contract records omit it.
func _contract_difficulty(contract_id: StringName) -> int:
	var data := _content.get_contract(contract_id)
	return data.difficulty if data != null else EnterprisePolicies.UNKNOWN_DIFFICULTY


func _sync_all_policies() -> void:
	for policy_id: StringName in EnterprisePolicies.POLICY_IDS:
		_sync_policy(policy_id)


func _sync_offer_policy_matches() -> void:
	if not is_instance_valid(_phone):
		return
	for offer: Dictionary in _phone.get_contract_offers():
		_sync_offer_policy_match(offer["id"])


func _sync_offer_policy_match(offer_id: StringName) -> void:
	var record := contracts.get_contract(offer_id)
	if record.is_empty():
		return
	var data := _content.get_contract(offer_id)
	var offer_dict := {
		"id": offer_id,
		"agreed_price": record.get("agreed_price", 0),
		"deadline_days": record.get("deadline_days", 0),
		"work_required": record.get("work_required", 0.0),
		"difficulty": data.difficulty if data != null else 1,
	}
	_phone.set_offer_policy_match(offer_id, policies.matches_policies(offer_dict))
