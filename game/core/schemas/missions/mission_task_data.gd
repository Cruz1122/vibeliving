class_name MissionTaskData
extends Resource
## One objective inside a mission (R1/R5 data, shown by the mission tracker).
##
## The copy never contains a key: [member key_actions] holds the InputMap
## actions and the tracker draws their real binding below the text. [member
## fact] is the game fact that feeds the progress bar: `event:*` counters come
## from MissionState, `state:*` facts are read live from the session.

## Stable identifier inside its mission (e.g. &"buy_speedmin").
@export var id: StringName = &""

## Short imperative line, at most two lines on screen.
@export_multiline var text: String = ""

## Optional guided steps with a HUD target, title and explanation.
@export var briefing_steps: Array[Dictionary] = []

## True for a task that only asks to read its briefing (the four bars): reading
## it completes the task. Otherwise reading a briefing only marks it read, and
## the task still waits for its [member fact].
@export var briefing_only: bool = false

## InputMap actions to draw after the text, in order (e.g. [&"interact"]).
@export var key_actions: Array[StringName] = []

## Fact that advances this task: `event:<name>` or `state:<name>`.
@export var fact: StringName = &""

## Value of [member fact] that completes the task. Must be greater than zero.
@export_range(0.0001, 1000000.0, 0.0001, "or_greater") var target: float = 1.0

## When true (default, v1.0 behaviour), progress only grows and later missions
## record it ahead of time. When false, the task shows the live value of
## [member fact] while it is the active mission's task, even when it drops (a
## balance, chairs placed), and completes the first time it reaches [member
## target]; it is never captured ahead of its mission.
@export var latch: bool = true

## Optional suffix for countable tasks ("m", "lucas", "%"). Empty hides it.
@export var unit: String = ""

## Optional interactable the objective marker points at while this task is
## the next one to do (`&"shop_d2"`, `&"bed"`, `&"meeting_table"`...). Empty
## shows no marker. Authored data only: it is never saved.
@export var target_anchor: StringName = &""

## Optional model override for this task; falls back to the mission's model.
@export var model_id: StringName = &""

## Marks copy as provisional until R5 signs it off (ADR-0002).
@export var is_provisional: bool = true
