class_name EndingScriptData
extends Resource
## Pure-data schema for the VibeLiving ending sequence (NAR-013, NAR-014, NAR-020, NAR-022).
## Holds breaking news lines, montage subtitles, D2 epilogue metadata, credits, and disclaimer.
## Zero gameplay logic per ADR-0002; consumed by R4 presentation and R1/R2 ending orchestration.

@export var id: StringName = &""

@export_group("Breaking News")
## Exact headline displayed for the fictional Admiria news flash (NAR-013).
@export var news_headline: String = ""
## Three breaking-news broadcast lines explaining the scandal and AI bubble collapse.
@export var news_lines: PackedStringArray = PackedStringArray()

@export_group("Montage and Epilogue")
## Four to six subtitle lines covering the stalled office through working at D2 (NAR-014).
@export var montage_lines: PackedStringArray = PackedStringArray()
## Canonical location label for the epilogue scene (neighborhood D2 store).
@export var epilogue_location: String = ""

@export_group("Credits and Legal")
## Five contributor entries, each a Dictionary with keys: "role", "handle", and "area".
@export var credits_entries: Array[Dictionary] = []
## Fiction disclaimer clarifying that Admiria and its CEO are entirely fictional (NAR-020).
@export_multiline var disclaimer: String = ""

@export_group("Pacing and Approval")
## Estimated read-aloud runtime in seconds (must stay strictly under 90 seconds).
@export_range(0, 89, 1) var estimated_duration_seconds: int = 0
## Provisional flag per ADR-0002 until final R5 sign-off.
@export var is_provisional: bool = true
