class_name CharactersCatalogData
extends Resource
## Pure-data catalog aggregating all named clients, shop vendors, and employee archetype recipes (ADR-0002, #193).
##
## Author `.tres` instances under `game/content/characters/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Complete roster of 12 commercial clients (4 Freelancer, 5 Startup, 3 Enterprise).
@export var clients: Array[ClientProfileData] = []
## Complete roster of neighborhood shop vendors (`&"d2"` and `&"ntronix"`).
@export var vendors: Array[VendorProfileData] = []
## Complete roster of employee satirical archetype recipes (EMP-004).
@export var employee_recipes: Array[EmployeeCharacterRecipeData] = []
## Marks catalog values as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
