class_name EventsConfigData
extends Resource
## Balance data for the unexpected events of one save game (CON-026, OQ-13, #164).
##
## Owns the day the rolls start, the chance per day and the four event
## definitions. [UnexpectedEvents] validates this resource and never hardcodes
## any of these values.

## First day whose change can roll an event.
@export_range(1, 30, 1) var first_day: int = 4
## Chance of one event per day while the company is a Freelancer.
@export_range(0.0, 1.0, 0.01) var freelancer_chance: float = 0.15
## Chance of one event per day from Startup (Startup and Enterprise).
@export_range(0.0, 1.0, 0.01) var later_chance: float = 0.20
## The four event definitions, one per canonical id.
@export var events: Array[UnexpectedEventData] = []
## Free-form note for designers; the rules never read it.
@export var notes: String = ""
## Marks whether the values are still provisional pending R5 sign-off.
@export var is_provisional: bool = true
