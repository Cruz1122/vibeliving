class_name ClientProfileData
extends Resource
## Pure-data schema for a commercial client profile (ADR-0002, NPC-002, NAR-021).
##
## Author `.tres` instances under `game/content/contracts/<stage>/clients/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Stable unique identifier referenced by `ContractData.client_id`.
@export var id: StringName = &""
## Fictional display name shown in Chateo, contracts, and meetings.
@export var display_name: String = ""
## Fictional role or job title of the client.
@export var role_title: String = ""
## Fictional company or business represented by the client.
@export var company_name: String = ""
## Minimum progression stage at which this client starts appearing (`&"freelancer"`, `&"startup"`, `&"enterprise"`).
@export var stage_min: StringName = &"freelancer"
## Initial commercial esteem on the 0..100 scale (default 50).
@export_range(0, 100, 1) var initial_esteem: int = 50
## Narrative notes on how the client speaks and writes.
@export_multiline var speech_style: String = ""
## Narrative notes on when and where the client reaches out or appears.
@export_multiline var availability_note: String = ""
## Narrative notes on typical contract conditions, quirks, and expectations.
@export_multiline var conditions_note: String = ""
## Catalog of `ContractData.id` values offered by this client.
@export var contract_ids: Array[StringName] = []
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
