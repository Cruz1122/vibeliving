class_name AserradorPhraseBankData
extends Resource
## Pure-data schema for the hand-written El Aserrador phrase bank (ADR-0002, ASE-012, ASE-021).
##
## Author `.tres` instances under `game/content/aserrador/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Ordered list of hand-written meeting phrases across project meetings and dailies.
@export var phrases: Array[AserradorPhraseData] = []
## Marks phrase bank data as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
