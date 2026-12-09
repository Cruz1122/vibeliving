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

## InputMap actions to draw after the text, in order (e.g. [&"interact"]).
@export var key_actions: Array[StringName] = []

## Fact that advances this task: `event:<name>` or `state:<name>`.
@export var fact: StringName = &""

## Value of [member fact] that completes the task. Must be greater than zero.
@export_range(0.0001, 1000000.0, 0.0001, "or_greater") var target: float = 1.0

## Optional suffix for countable tasks ("m", "lucas", "%"). Empty hides it.
@export var unit: String = ""

## Optional model override for this task; falls back to the mission's model.
@export var model_id: StringName = &""

## Marks copy as provisional until R5 signs it off (ADR-0002).
@export var is_provisional: bool = true
