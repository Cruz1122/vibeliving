class_name VendorProfileData
extends Resource
## Pure-data schema for a neighborhood shop vendor profile (ADR-0002, NAR-018, NAR-021, NPC-003).
##
## Author `.tres` instances under `game/content/characters/vendors/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Stable unique identifier for this vendor profile.
@export var id: StringName = &""
## Fictional display name shown in shop UI and dialogue.
@export var display_name: String = ""
## Shop identifier attended by this vendor (`&"d2"` or `&"ntronix"`).
@export var shop_id: StringName = &""
## Display name of the fictional shop (`"D2"` or `"Ntronix"`).
@export var shop_name: String = ""
## Fictional role or position inside the shop.
@export var role_title: String = ""
## Narrative notes on how the vendor speaks to the player.
@export_multiline var speech_style: String = ""
## Narrative notes on shop schedule, presence, and catalog unlock reactions.
@export_multiline var availability_note: String = ""
## Base 3D character model identifier for visual assembly (#173, #193).
@export var base_model_id: StringName = &""
## Outfit variation identifier for visual assembly.
@export var outfit_id: StringName = &""
## Color palette variation identifier for visual assembly.
@export var color_palette_id: StringName = &""
## Hair variation identifier for visual assembly.
@export var hair_id: StringName = &""
## Marks profile values as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
