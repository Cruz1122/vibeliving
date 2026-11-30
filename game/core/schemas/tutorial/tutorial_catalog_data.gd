class_name TutorialCatalogData
extends Resource
## Pure-data catalog holding the 9 tutorial steps and contextual help tips (R1+R5, #195).
##
## Read-only configuration resource instantiated in game/content/tutorial/ (ADR-0002).

## Ordered sequential tutorial steps (step_index 1..9 per TUT-002..TUT-010).
@export var steps: Array[TutorialStepData] = []

## Standalone contextual help tips for key interactions and systems (TUT-001, CTL-*, UIX-*).
@export var contextual_tips: Array[TutorialStepData] = []

## Marks catalog content as provisional until final R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
