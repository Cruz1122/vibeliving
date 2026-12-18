class_name ContractData
extends Resource
## Pure-data schema for a commercial contract offer (ADR-0002, CON-001, CON-002).
##
## Author `.tres` instances under `game/content/contracts/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Stable unique identifier used to trace offers and projects across saves.
@export var id: StringName = &""
## Identifier of the `ClientProfileData` that offers this contract.
@export var client_id: StringName = &""
## Progression stage where this contract belongs: `&"freelancer"`, `&"startup"`, or `&"enterprise"`.
@export var stage: StringName = &"freelancer"
## True only for the mandatory introduction contract that clears the initial debt.
@export var is_intro: bool = false
## Short humorous contract title displayed in Mensajes and contract lists.
@export var title: String = ""
## Full humorous brief describing the requested dashboard and client quirks.
@export_multiline var description: String = ""
## Difficulty tier from 1 (easiest) to 5 (hardest).
@export_range(1, 5, 1) var difficulty: int = 1
## Quality (0 to 100) the client expects; a delivered quality below it lowers the payout (CON-001).
@export_range(0.0, 100.0, 0.5) var expected_quality: float = 80.0
## Base payment offered in lucas; must never be negative.
@export_range(0, 100000, 1, "or_greater") var base_price: int = 0
## Delivery deadline in game days.
@export_range(1, 30, 1, "or_greater") var deadline_days: int = 1
## Work units required to complete the dashboard.
@export_range(1, 10000, 1, "or_greater") var work_units: int = 1
## Tool or equipment eligibility requirement (`&"none"` when unrestricted; prepares for #192).
@export var eligibility: StringName = &"none"
## Marks balance numbers as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
