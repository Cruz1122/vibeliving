class_name WorldInteractable
extends Area3D
## Shared world-interaction primitive (ADR-0003, docs/contracts/world_interaction.md).
##
## Reports only *what* was interacted with; never holds domain state.
## Two supported setups, both resolved by [method find_for_collider]:
## [br]- Use an [Area3D] (with a [CollisionShape3D]) as the interactable root or child volume.
## [br]- Place a [WorldInteractable] node as a direct child of a [StaticBody3D] or [CharacterBody3D].
## The collider must be on a physics layer the interaction ray can hit.

signal interaction_requested(interactable_id: StringName, interactor: Node)

const DEFAULT_INTERACTABLE_ID: StringName = &""
const DEFAULT_INTERACTION_KIND: StringName = &"default"
const DEFAULT_PROMPT_TEXT: String = ""
const DEFAULT_INTERACTION_ENABLED: bool = true
const EMPTY_ID_WARNING_TEMPLATE: String = "WorldInteractable at %s has an empty interactable_id; it will be ignored."
const EMPTY_PROMPT_WARNING_TEMPLATE: String = "WorldInteractable at %s has no prompt_text; it shows no prompt."
## Group that the first-person player body joins, so a world prop can tell the player apart
## from NPCs (employees, clients, pedestrians are also CharacterBody3D). See
## `docs/contracts/world_interaction.md`.
const PLAYER_GROUP: StringName = &"player"

## Stable semantic id (e.g. &"computer", &"phone", &"bed", &"door"). Required, non-empty.
@export var interactable_id: StringName = DEFAULT_INTERACTABLE_ID
## Optional category tag (e.g. &"workstation", &"device", &"sleep", &"portal").
@export var interaction_kind: StringName = DEFAULT_INTERACTION_KIND
## Prompt shown by R4's HUD. A prompt is required: when it is empty the HUD shows nothing and
## the world logs one warning, so a raw id never reaches the player (T-325, A04-013).
@export var prompt_text: String = DEFAULT_PROMPT_TEXT
## Price in lucas the prompt shows after its text with the money icon; 0 shows none.
@export var prompt_price: int = 0
## Whether the interaction ray may focus and activate this object.
@export var interaction_enabled: bool = DEFAULT_INTERACTION_ENABLED

## Ids already reported for a missing prompt, so a furniture-sized family of silent
## hold targets warns once instead of once per node.
static var _warned_prompt_ids: Dictionary[StringName, bool] = {}


func _ready() -> void:
	if interactable_id.is_empty():
		push_warning(EMPTY_ID_WARNING_TEMPLATE % get_path())


func can_interact() -> bool:
	return interaction_enabled and not interactable_id.is_empty()


## Returns the authored prompt, or an empty string when it is missing. The empty string hides
## the prompt in the HUD; [method String] of the id is never a fallback.
func get_prompt_text() -> String:
	if not prompt_text.is_empty():
		return prompt_text
	if not _warned_prompt_ids.has(interactable_id):
		_warned_prompt_ids[interactable_id] = true
		push_warning(EMPTY_PROMPT_WARNING_TEMPLATE % _path_label())
	return ""


## Path for a warning, safe before the node enters the tree.
func _path_label() -> String:
	return str(get_path()) if is_inside_tree() else String(name)


func request_interaction(interactor: Node = null) -> bool:
	if not can_interact():
		return false
	interaction_requested.emit(interactable_id, interactor)
	return true


## Returns the WorldInteractable for a ray collider: the collider itself or its first
## direct WorldInteractable child. Returns null for non-interactable geometry.
static func find_for_collider(collider: Object) -> WorldInteractable:
	if collider is WorldInteractable:
		return collider as WorldInteractable
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is WorldInteractable:
				return child as WorldInteractable
	return null
