extends PanelContainer
## One work station in the team view (#138): who sits there and which tool it already
## has. Installing or changing a tool happens on the computer dialog, not here.

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

var _entry: Dictionary = {}

var _label: Label
var _occupant: Label
var _tool: Label


## [param entry]: {id, label, tool_level, free, occupant}.
## [param context] is unused: the phone no longer lists tool options.
func show_entry(entry: Dictionary, _context: Dictionary) -> void:
	if _label == null:
		_build()
	_entry = entry.duplicate()
	var level: int = entry.get("tool_level", -1)
	_label.text = entry.get("label", Style.DASH)
	var occupant: String = entry.get("occupant", "")
	_occupant.text = "Libre" if entry.get("free", false) else ("Ocupada · %s" % occupant if not occupant.is_empty() else "Ocupada")
	_tool.text = "Herramienta: %s" % Style.tool_name(level)


func get_id() -> StringName:
	return _entry.get("id", &"")


## Nothing on the card opens a nested list.
func handle_back() -> bool:
	return false


func get_first_button() -> Button:
	return null


func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Style.box(Style.CARD, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4)
	style.shadow_color = Color(0.12, 0.1, 0.17, 0.18)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(column)
	_label = Style.wrapped("", 21, Style.INK, true)
	column.add_child(_label)
	_occupant = Style.wrapped("", 17, Style.MUTED, false)
	column.add_child(_occupant)
	_tool = Style.wrapped("", 18, Style.INK, true)
	column.add_child(_tool)
