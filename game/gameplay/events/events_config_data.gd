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

## Bar deltas of other session moments, in points over 0..100
## (19_state_modifiers.md section 1). SessionFlow applies them; the event rules
## never read them.
## Stress for each Crews notification banner shown while notifications are on.
@export_range(-100.0, 100.0, 0.5) var crews_banner_stress_delta: float = 0.0
## Stress once per contract each time it enters the deadline warning.
@export_range(-100.0, 100.0, 0.5) var deadline_warning_stress_delta: float = 0.0
## Dopamine after a perfect El Aserrador meeting.
@export_range(-100.0, 100.0, 0.5) var meeting_perfect_dopamine_delta: float = 0.0
## Stress after a failed El Aserrador meeting.
@export_range(-100.0, 100.0, 0.5) var meeting_failed_stress_delta: float = 0.0
## Free-form note for designers; the rules never read it.
@export var notes: String = ""
## Marks whether the values are still provisional pending R5 sign-off.
@export var is_provisional: bool = true
