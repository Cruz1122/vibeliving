extends Control
## Compact sell panel: the player's sellable assets with the resale price already
## computed, a hold-to-sell button on each row and a short line of text with the answer. Selling has no object in the world, so R1
## opens it from a counter or wherever it decides. It paints what it receives and emits
## intents; it never changes the balance or the inventory.
## Public API: docs/contracts/presentation_shop.md.

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const ShopRow = preload("res://game/presentation/shop/scripts/shop_row.gd")
const ROW_SCENE: PackedScene = preload("res://game/presentation/shop/scenes/shop_row.tscn")

## The player held "Mantén E para vender" of [param asset_id] until it was full.
signal sale_requested(asset_id: StringName)
## The player wants to leave the panel (button or Esc). The owner hides the scene.
signal close_requested()

const CLOSE_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_back", &"pause"]
## Input action whose binding is printed on the hold buttons (Enter and the mouse hold them too).
@export var interact_action: StringName = &"interact"

## The list grows with its rows up to this height, then scrolls. # PROVISIONAL (R5)
@export var list_max_height: float = 360.0
## Height kept for the empty message (and a single row). # PROVISIONAL (R5)
@export var list_min_height: float = 140.0
## Seconds a row must be held to sell. # PROVISIONAL (R5: tiempo de mantener para vender)
@export var hold_seconds: float = 0.8

var _shop_id: StringName = &""
var _shop_name: String = ""
var _assets: Dictionary[StringName, Dictionary] = {}
var _rows: Dictionary[StringName, ShopRow] = {}
var _balance_text: String = "—"
var _motion_off: bool = false
var _notice_text: String = ""
var _notice_error: bool = false
var _requested_id: StringName = &""  # last asset sold: it may leave the list
var _requested_title: String = ""    # before its result arrives
var _open_tween: Tween
var _notice_rule: StyleBoxLine  # thin rule over the answer, only while there is one

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: Control = %Panel
@onready var _content: Control = %Content
@onready var _name_label: Label = %ShopName
@onready var _balance: Label = %Balance
@onready var _close: Button = %CloseButton
@onready var _scroll: ScrollContainer = %SellScroll
@onready var _list: Container = %SellList
@onready var _empty: Label = %SellEmpty
@onready var _notice_label: Label = %NoticeText


func _ready() -> void:
	_apply_tokens()
	_close.pressed.connect(func() -> void: close_requested.emit())
	visibility_changed.connect(_on_visibility_changed)
	_refresh_assets()
	_refresh_notice()
	set_reduce_motion(_motion_off)
	_on_visibility_changed()


## Says where the player is selling ([param shop_name], may be empty) and clears the
## assets and the notice.
func configure_shop(shop_id: StringName, shop_name: String) -> void:
	_shop_id = shop_id
	_shop_name = shop_name
	_assets = {}
	_notice_text = ""
	if is_node_ready():
		_refresh_assets()
		_refresh_notice()


## Replaces the sellable assets. Fields: `asset_id`, `display_name`, `resale_price`
## (already computed by the owner) and the optional `effect`, `description`, `level`.
func set_assets(assets: Array[Dictionary]) -> void:
	var was_empty: bool = _assets.is_empty()
	var before: Dictionary[StringName, Dictionary] = _assets
	_assets = _index_entries(assets)
	if is_node_ready():
		for id in _rows:
			if _assets.get(id, {}) != before.get(id, {}):
				_rows[id].cancel_hold()  # its price changed while it was being held
		_refresh_assets()
		if was_empty:
			_focus_first()


## Shows the balance. It can be negative.
func set_balance(balance: int) -> void:
	_balance_text = CurrencyFormat.format(balance)
	if is_node_ready():
		_balance.text = _balance_text


## Announces the answer to [signal sale_requested]. It changes nothing else. Valid before
## or after [method set_assets] removes the asset. No [param reason] has its own text yet.
func show_sale_result(asset_id: StringName, accepted: bool, reason: StringName = &"") -> void:
	var title: String = _title_of(asset_id)
	var named: bool = not title.is_empty()
	if accepted:
		_set_notice("Vendiste %s." % title if named else "Listo.", false)
	else:
		_set_notice("No se pudo vender%s." % (" " + title if named else ""), true)


## Turns the entrance animation off or on. The fill of the buttons always shows.
func set_reduce_motion(enabled: bool) -> void:
	_motion_off = enabled
	if not is_node_ready():
		return
	for row: ShopRow in _rows.values():
		row.set_reduce_motion(enabled)


func get_shop_id() -> StringName:
	return _shop_id


## Ids of the assets shown, in order.
func get_asset_ids() -> Array[StringName]:
	return _assets.keys()


## Row of an asset, or null (tests and playgrounds only).
func get_asset_row(asset_id: StringName) -> Control:
	return _rows.get(asset_id)


## Text of the visible notice; empty when there is none.
func get_notice() -> String:
	return _notice_text


func is_notice_error() -> bool:
	return _notice_error


## True while a row is being held.
func is_holding() -> bool:
	for row: ShopRow in _rows.values():
		if row.is_holding():
			return true
	return false


## _input instead of _unhandled_input: Esc must be consumed before any pause handler,
## wherever it sits in the tree.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or not _is_close_event(event):
		return
	get_viewport().set_input_as_handled()
	if not event.is_echo():
		close_requested.emit()


func _is_close_event(event: InputEvent) -> bool:
	for action in CLOSE_ACTIONS:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


func _index_entries(entries: Array[Dictionary]) -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for entry in entries:
		var id := StringName(str(entry.get("asset_id", "")))
		var price: Variant = entry.get("resale_price")
		if id == &"" or result.has(id):
			push_warning("SellPanel: asset with empty or repeated asset_id '%s' skipped." % id)
		elif typeof(price) != TYPE_INT or price < 0:
			push_warning("SellPanel: '%s' needs a non-negative integer resale_price; skipped." % id)
		else:
			result[id] = entry.duplicate(true)
	return result


func _refresh_assets() -> void:
	var focus_index: int = _sync_rows()
	for id in _assets:
		var entry: Dictionary = _assets[id]
		var tag: String = "Nivel %s" % entry["level"] if entry.has("level") else ""
		_rows[id].show_entry(_title_of(id), str(entry.get("effect", entry.get("description", ""))), tag,
			entry["resale_price"], ShopRow.key_text_of(interact_action), "para vender", false, "")
	_name_label.text = _shop_name
	_name_label.visible = not _shop_name.is_empty()
	_balance.text = _balance_text
	_scroll.visible = not _assets.is_empty()
	_empty.visible = _assets.is_empty()
	_fit_list_height()
	_restore_focus(focus_index)


## Sizes the list area to its rows (between list_min_height and list_max_height), so a
## couple of assets do not leave an empty block under them. Re-run once the new rows
## have their minimum size.
func _fit_list_height() -> void:
	_apply_list_height()
	if is_inside_tree() and not get_tree().process_frame.is_connected(_apply_list_height):
		get_tree().process_frame.connect(_apply_list_height, CONNECT_ONE_SHOT)


func _apply_list_height() -> void:
	if not is_instance_valid(_scroll):
		return
	var body: Control = _scroll.get_parent()
	var rows: float = _scroll.get_child(0).get_combined_minimum_size().y if _scroll.get_child_count() > 0 else 0.0
	var wanted: float = list_min_height if _assets.is_empty() else rows
	body.custom_minimum_size.y = clampf(wanted, list_min_height, list_max_height)


## Reuses the rows by id, so a refresh keeps the focus and the scroll position.
## Returns the index of the focused row when it left the list, or -1.
func _sync_rows() -> int:
	var focus_index: int = -1
	for id: StringName in _rows.keys():
		if _assets.has(id):
			continue
		var gone: ShopRow = _rows[id]
		if gone.has_action_focus():
			focus_index = gone.get_index()
		_rows.erase(id)
		_list.remove_child(gone)
		gone.queue_free()
	var index: int = 0
	for id in _assets:
		if not _rows.has(id):
			var row: ShopRow = ROW_SCENE.instantiate()
			_list.add_child(row)
			row.set_reduce_motion(_motion_off)
			row.set_hold_seconds(hold_seconds)
			row.action_pressed.connect(_on_sold.bind(id))
			row.selected.connect(_reveal_next_frame)
			_rows[id] = row
		_list.move_child(_rows[id], index)
		index += 1
	return focus_index


## Shows the whole selected row (follow_focus reveals only its button), once the layout
## has settled.
func _reveal_next_frame() -> void:
	if not get_tree().process_frame.is_connected(_reveal_selected):
		get_tree().process_frame.connect(_reveal_selected, CONNECT_ONE_SHOT)


func _reveal_selected() -> void:
	for row: ShopRow in _rows.values():
		if row.has_action_focus() and row.is_visible_in_tree():
			_scroll.ensure_control_visible(row)


func _restore_focus(focus_index: int) -> void:
	if focus_index < 0 or not is_visible_in_tree():
		return
	if _assets.is_empty():
		_close.grab_focus()
	else:
		_rows[_assets.keys()[mini(focus_index, _assets.size() - 1)]].focus_action()


func _title_of(id: StringName) -> String:
	if _assets.has(id):
		return str(_assets[id].get("display_name", id))
	return _requested_title if id == _requested_id else ""


func _on_sold(id: StringName) -> void:
	if not _assets.has(id):
		return
	_set_notice("", false)
	_requested_id = id
	_requested_title = _title_of(id)
	sale_requested.emit(id)


func _set_notice(text: String, is_error: bool) -> void:
	_notice_text = text
	_notice_error = is_error
	if is_node_ready():
		_refresh_notice()


func _refresh_notice() -> void:
	# The line keeps its height when empty, so the list does not jump.
	_notice_label.text = _notice_text
	if _notice_rule != null:
		_notice_rule.color = Color(UiTokens.Palette.PANEL_BORDER, 0.0 if _notice_text.is_empty() else 1.0)
	if _notice_text.is_empty() or _motion_off:
		_notice_label.modulate.a = 1.0
		return
	_notice_label.modulate.a = 0.0
	_notice_label.create_tween().tween_property(_notice_label, "modulate:a", 1.0, 0.15)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		for row: ShopRow in _rows.values():
			row.cancel_hold()
		return
	_focus_first.call_deferred()
	if _open_tween != null:
		_open_tween.kill()
	var blur := _backdrop.material as ShaderMaterial
	if _motion_off:
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		blur.set_shader_parameter(&"fade", 1.0)
		return
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.16)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.22)


func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	if _assets.is_empty():
		_close.grab_focus()
	else:
		_rows[_assets.keys()[0]].focus_action()


## Design guide (#178): panel, paddings, gaps and type from ui_tokens.gd. "Saldo" and
## "Cerrar (Esc)" share one height and one radius; the answer line sits under a thin rule.
func _apply_tokens() -> void:
	var header_height: float = UiTokens.BODY * 2 + UiTokens.SPACE_3 * 2  # one height for both
	_panel.add_theme_stylebox_override(&"panel", UiTokens.panel_style(0, true))
	UiTokens.margin(_content as MarginContainer, UiTokens.SPACE_6)
	var stack: Control = $Center/Panel/Content/Stack
	stack.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	stack.get_node("Header").add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	%Title.add_theme_font_size_override(&"font_size", UiTokens.TITLE)
	var pill: PanelContainer = stack.get_node("Header/BalancePill")
	var pill_style := UiTokens.box(UiTokens.Palette.BACKGROUND, UiTokens.RADIUS_L, UiTokens.SPACE_5, 0)
	pill_style.set_border_width_all(UiTokens.BORDER)
	pill_style.border_color = UiTokens.Palette.PANEL_BORDER
	pill.add_theme_stylebox_override(&"panel", pill_style)
	pill.custom_minimum_size.y = header_height
	pill.get_node("Line").add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_balance.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	for label: Label in [pill.get_node("Line/Caption"), _balance]:
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.custom_minimum_size.y = header_height
	_close.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var style := _close.get_theme_stylebox(state) as StyleBoxFlat
		if style != null:
			style.set_corner_radius_all(UiTokens.RADIUS_L)
	$Center/Panel/Content/Stack/Body/SellScroll/SellMargin.add_theme_constant_override(&"margin_right", UiTokens.SPACE_5)
	_list.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_empty.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_notice_label.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_notice_label.custom_minimum_size.y = UiTokens.SPACE_6 + UiTokens.SPACE_4
	var rule := StyleBoxLine.new()
	rule.color = UiTokens.Palette.PANEL_BORDER
	rule.thickness = UiTokens.BORDER_THIN
	rule.content_margin_top = UiTokens.SPACE_3
	_notice_rule = rule
	_notice_label.add_theme_stylebox_override(&"normal", rule)
