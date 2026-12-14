extends Control
## Team view (#138, UIX-006): the candidates of the day, the hired employees with their
## station, project and state, the stations (occupant and current tool only) and, at the
## end, the four Enterprise policies (#203), locked before Enterprise. Tool install is
## the computer dialog. It lives inside Crews
## (OQ-14) and does not know its host: the host gives it the phone's get_team() state
## with [method set_team] and forwards its intents. Nothing is decided here: no hires,
## no assignments, no payments.

signal hire_requested(candidate_id: StringName)
## [param project_id] `&""` asks to leave the employee without a project.
signal assign_requested(employee_id: StringName, project_id: StringName)
## Only after the player confirmed it.
signal fire_requested(employee_id: StringName)
## Kept so the phone wiring still connects. The view does not emit it: tool install
## lives on the computer dialog.
signal tool_change_requested(station_id: StringName, tool_level: int)
## "Fijar" on a policy with the value prepared in its stepper (#203).
signal policy_value_requested(policy_id: StringName, value: int)
signal policy_toggle_requested(policy_id: StringName, enabled: bool)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const MemberCard = preload("res://game/presentation/phone/apps/team/scripts/team_member_card.gd")
const StationCard = preload("res://game/presentation/phone/apps/team/scripts/station_card.gd")
const PolicyCard = preload("res://game/presentation/phone/apps/team/scripts/policy_card.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const KINDS: Array[StringName] = [&"candidate", &"employee", &"station", &"policy"]

## Period written after a salary. # PROVISIONAL (R5: payroll period, OQ-04 "per day")
@export var salary_period: String = "/día"
## Value of a full attribute bar. # PROVISIONAL (R5: attribute scale; the GDD proposes 0-100 for the bars)
@export var attribute_scale: float = 100.0

## Control that takes the focus when the focused card goes away (the host's back button).
var focus_fallback: Control = null

var _cards: Dictionary[String, PanelContainer] = {}   # "kind:id" -> card
var _state: Dictionary = {}
var _scroll: ScrollContainer
var _summary: Label
var _stage_label: Label
var _sections: Dictionary[StringName, VBoxContainer] = {}
var _titles: Dictionary[StringName, Label] = {}
var _empties: Dictionary[StringName, Label] = {}
var _policies_lock: Control
var _policy_log: VBoxContainer


func _ready() -> void:
	_build()
	set_team(_state)


## Shows [param state], the phone's get_team() dictionary. Cards are updated in place.
func set_team(state: Dictionary) -> void:
	_state = state
	if not is_node_ready():
		return
	var stage: StringName = state.get("stage", &"freelancer")
	var stations: Array = state.get("stations", [])
	var free: int = state.get("free_stations", 0)
	_stage_label.text = "Etapa: %s" % Style.text_or_dash(Style.STAGE_TEXT, stage)
	_summary.text = "Estaciones libres: %d de %d" % [free, stations.size()]
	var member_context: Dictionary = {
		"projects": state.get("projects", []), "can_hire": state.get("hire_slots", 0) > 0,
		"salary_period": salary_period, "attribute_scale": attribute_scale,
	}
	var station_context: Dictionary = {"tools": state.get("tools", [])}
	var alive: Dictionary[String, bool] = {}
	var candidates: Array = state.get("candidates", [])
	var employees: Array = state.get("employees", [])
	_update(MemberCard.CANDIDATE, candidates, member_context, alive)
	_update(MemberCard.EMPLOYEE, employees, member_context, alive)
	_update(&"station", stations, station_context, alive)
	var locked: bool = state.get("policies_locked", true)
	_update(&"policy", state.get("policies", []), {"locked": locked}, alive)
	var lost_focus: bool = false
	for key in _cards.keys():
		if alive.has(key):
			continue
		var card: PanelContainer = _cards[key]
		lost_focus = lost_focus or _has_focus_inside(card)
		_cards.erase(key)
		card.get_parent().remove_child(card)
		card.queue_free()
	_titles[&"candidate"].text = "Candidatos de hoy (%d)" % candidates.size()
	_titles[&"employee"].text = "Equipo (%d)" % employees.size()
	_titles[&"station"].text = "Estaciones (%d)" % stations.size()
	_titles[&"policy"].text = "Políticas · solo Enterprise"
	_policies_lock.visible = locked
	_empties[&"policy"].text = "Bloqueadas hasta Enterprise." if locked else "Las ofertas que cumplan las políticas activas se aceptan solas. Siempre puedes rechazar una a mano."
	_empties[&"policy"].add_theme_color_override(&"font_color", Style.MUTED)
	_show_policy_log(state.get("policy_log", []))
	_empties[&"candidate"].text = "Sin candidatos hoy." + (" Podrás contratar desde Startup." if stage == &"freelancer" else "")
	_empties[&"candidate"].visible = candidates.is_empty()
	_empties[&"employee"].visible = employees.is_empty()
	_empties[&"station"].visible = stations.is_empty()
	if lost_focus:
		focus_first()


## The Enterprise decision log under the policies (AUT-003): a title and one line per
## decision, newest first; hidden while empty.
func _show_policy_log(lines: Array) -> void:
	for child in _policy_log.get_children():
		_policy_log.remove_child(child)
		child.queue_free()
	_policy_log.visible = not lines.is_empty()
	if lines.is_empty():
		return
	var title := Style.label("Últimas decisiones", 18, Style.INK, true)
	title.name = "PolicyLogTitle"
	_policy_log.add_child(title)
	for text in lines:
		_policy_log.add_child(Style.wrapped(str(text), 16, Style.MUTED, false))


## Card of a candidate (kind `&"candidate"`), employee (`&"employee"`) or station
## (`&"station"`), or null.
func get_card(kind: StringName, id: StringName) -> Control:
	return _cards.get("%s:%s" % [kind, id], null)


## Back inside the view: closes an open question or list. false if there is none.
func handle_back() -> bool:
	for card in _cards.values():
		if card.handle_back():
			return true
	return false


func scroll_to_top() -> void:
	_scroll.scroll_vertical = 0


## One short line for the host (row and header): free stations and candidates.
func get_summary_text() -> String:
	return summary_text(_state)


static func summary_text(state: Dictionary) -> String:
	var free: int = state.get("free_stations", 0)
	var candidates: int = state.get("candidates", []).size()
	return "%d %s · %d %s" % [free, "estación libre" if free == 1 else "estaciones libres",
		candidates, "candidato" if candidates == 1 else "candidatos"]


## Focuses the first button that can be pressed, or [member focus_fallback].
func focus_first() -> void:
	if not is_visible_in_tree():
		return
	for kind in KINDS:
		for card in _sections[kind].get_children():
			var button: Button = card.get_first_button()
			if button != null:
				button.grab_focus()
				return
	if is_instance_valid(focus_fallback) and focus_fallback.is_visible_in_tree():
		focus_fallback.grab_focus()


func _update(kind: StringName, entries: Array, context: Dictionary, alive: Dictionary[String, bool]) -> void:
	var column: VBoxContainer = _sections[kind]
	for i in entries.size():
		var key: String = "%s:%s" % [kind, entries[i]["id"]]
		alive[key] = true
		var card: PanelContainer = _cards.get(key, null)
		if card == null:
			card = StationCard.new() if kind == &"station" else (PolicyCard.new() if kind == &"policy" else MemberCard.new())
			card.name = "%s_%s" % [String(kind).capitalize(), entries[i]["id"]]
			if kind == &"policy":
				card.value_chosen.connect(func(id: StringName, value: int) -> void: policy_value_requested.emit(id, value))
				card.toggle_chosen.connect(func(id: StringName, on: bool) -> void: policy_toggle_requested.emit(id, on))
			elif kind != &"station":
				card.hire_pressed.connect(func(id: StringName) -> void: hire_requested.emit(id))
				card.project_chosen.connect(func(id: StringName, project: StringName) -> void: assign_requested.emit(id, project))
				card.fire_confirmed.connect(func(id: StringName) -> void: fire_requested.emit(id))
			column.add_child(card)
			_cards[key] = card
		if kind == &"station" or kind == &"policy":
			card.show_entry(entries[i], context)
		else:
			card.show_entry(kind, entries[i], context)
		if card.get_index() != i:
			column.move_child(card, i)


func _has_focus_inside(card: Control) -> bool:
	var owner_control: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return owner_control != null and card.is_ancestor_of(owner_control)


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "TeamScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_top = UiTokens.SPACE_2   # a gap under the header: cards never scroll flush with it (#178)
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_4)
	_scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	margin.add_child(column)
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override(&"panel", Style.box(Style.CARD_SOFT, UiTokens.BORDER, Color(Style.ACCENT, 0.6), UiTokens.RADIUS_M, UiTokens.SPACE_2, UiTokens.SPACE_3))
	column.add_child(strip)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 0)
	strip.add_child(lines)
	_stage_label = Style.wrapped("", 17, Style.MUTED, true)
	_stage_label.name = "Stage"
	lines.add_child(_stage_label)
	_summary = Style.wrapped("", 18, Style.INK, true)
	_summary.name = "Summary"
	lines.add_child(_summary)
	for kind in KINDS:
		var title := Style.label("", 21, Style.INK, true)
		if kind == &"policy":   # title with a lock while the section is locked
			var header := HBoxContainer.new()
			header.name = "PoliciesHeader"
			header.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
			column.add_child(header)
			_policies_lock = Style.lock_icon(Style.INK)
			header.add_child(_policies_lock)
			header.add_child(title)
		else:
			column.add_child(title)
		_titles[kind] = title
		var empty := Style.wrapped("", 18, Style.MUTED, false)
		empty.name = "Empty_%s" % kind
		column.add_child(empty)
		_empties[kind] = empty
		var section := VBoxContainer.new()
		section.name = String(kind).capitalize() + "s"
		section.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
		column.add_child(section)
		_sections[kind] = section
	_policy_log = VBoxContainer.new()
	_policy_log.name = "PolicyLog"
	_policy_log.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	_policy_log.hide()
	column.add_child(_policy_log)
	_empties[&"employee"].text = "Aún no tienes empleados."
	_empties[&"station"].text = "Sin estaciones instaladas."
