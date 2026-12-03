class_name DifficultyVocabularyTableData
extends Resource
## Pure-data schema for the contract-difficulty to phrase-vocabulary table (ADR-0002, ASE-014).
##
## Author `.tres` instances under `game/content/aserrador/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Ordered list of difficulty tiers (1..5) binding contracts to phrase vocabulary bands.
@export var tiers: Array[DifficultyVocabularyTierData] = []
## Marks difficulty-to-vocabulary balance bands as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
