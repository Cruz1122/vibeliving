class_name MannequinCast
extends "res://game/world/characters/mannequins/mannequin_avatar.gd"
## Packed cast entries for consumers that accept PackedScene rather than an avatar factory.

const CAST_IDS := [
	"rig_male", "rig_female", "protagonist", "anchor", "former_boss", "customer_f",
	"employee_m1", "employee_m2", "employee_f1", "employee_f2",
	"exec_m1", "exec_m2", "exec_f1", "exec_f2", "tale_newcomer", "tale_owner",
	"tale_indio", "tale_ferryman", "tale_count", "tale_lady", "tale_child", "tale_sawyer",
	"tale_girl", "tale_peon",
]

@export var outfit: Dictionary = {}


static func avatar_factory() -> Script:
	return preload("res://game/world/characters/mannequins/mannequin_avatar.gd")


func _ready() -> void:
	build(normalize(outfit))


func apply_outfit(look: Dictionary) -> void:
	dress(normalize(look))


static func scenes(only: PackedStringArray) -> Dictionary:
	var models := {}
	for id: String in CAST_IDS:
		if not only.is_empty() and not only.has(id):
			continue
		var female := id in ["rig_female", "customer_f", "tale_lady", "tale_girl"] \
			or id.begins_with("employee_f") or id.begins_with("exec_f")
		var formal := id == "former_boss" or id.begins_with("exec_")
		var member := MannequinCast.new()
		member.outfit = {"sex": "female" if female else "male",
			"top": 2 if female else (3 if formal else 4),
			"bottom": 6 if formal else 1, "hair": 1 if id.ends_with("1") else 2,
			"skin": 4 if id.ends_with("2") else 2}
		var packed := PackedScene.new()
		packed.pack(member)
		member.free()
		models[id] = packed
	return models
