class_name EmployeeVitalsConfig
extends Resource
## Balance data for the four employee bars, experience and daily quality (#166).
##
## The values are normalized to the `VitalsState` scale: 0.01 is one point of
## the 0-100 design scale. They are provisional until R5 signs the employee
## balance, so the resource carries `is_provisional`.

@export_group("Initial bars")
## Bar values of a new hire, normalized to [0, 1].
@export_range(0.0, 1.0, 0.01) var initial_dopamine: float = 0.50
@export_range(0.0, 1.0, 0.01) var initial_sleep: float = 0.0
@export_range(0.0, 1.0, 0.01) var initial_stress: float = 0.20
@export_range(0.0, 1.0, 0.01) var initial_rumination: float = 0.0

@export_group("Hourly rates")
## Dopamine change per game hour: -4 working, +8 distracted (OQ-39).
@export_range(-1.0, 1.0, 0.01) var dopamine_per_hour_working: float = -0.04
@export_range(-1.0, 1.0, 0.01) var dopamine_per_hour_distracted: float = 0.08
## Sleep rises during the workday and resets at night (OQ-39). Display-only
## for staff productivity (GDD-D3).
@export_range(-1.0, 1.0, 0.01) var sleep_per_hour_workday: float = 0.04
## Stress change per game hour: +1 working, +3 on a late project, -2 distracted.
@export_range(-1.0, 1.0, 0.01) var stress_per_hour_working: float = 0.01
@export_range(-1.0, 1.0, 0.01) var stress_per_hour_late_project: float = 0.03
@export_range(-1.0, 1.0, 0.01) var stress_per_hour_distracted: float = -0.02
## Rumination rises while working (OQ-39).
@export_range(-1.0, 1.0, 0.01) var rumination_per_hour_working: float = 0.05
## A startle raises stress by 3 (OQ-39).
@export_range(-1.0, 1.0, 0.01) var startle_stress: float = 0.03
## A day that ends with a negative balance raises stress by 15 (OQ-39).
@export_range(0.0, 1.0, 0.01) var unpaid_day_stress: float = 0.15
## A night lowers stress by 20 (OQ-39).
@export_range(-1.0, 0.0, 0.01) var night_stress: float = -0.20

@export_group("Experience")
## Experience gained per game hour actually working (EMP-011).
@export_range(0.0, 100.0, 0.1) var experience_per_hour: float = 1.0
## Maximum fractional work bonus from experience (EMP-010, GDD-D3, PROVISIONAL):
## 0.25 caps the experience factor at x1.25.
@export_range(0.0, 2.0, 0.05) var experience_factor_cap: float = 0.25
## Worked hours required to reach experience_factor_cap (EMP-010, GDD-D3, PROVISIONAL).
@export_range(0.0, 500.0, 1.0) var experience_hours_to_cap: float = 40.0

@export_group("Wellbeing productivity")
## Stress threshold, on the 0-100 scale, at or above which output is scaled by
## stressed_productivity_factor (EMP-010, GDD-D3, PROVISIONAL).
@export_range(0.0, 100.0, 1.0) var stressed_productivity_threshold: float = 70.0
## Work multiplier while stress is at or above stressed_productivity_threshold
## (EMP-010, GDD-D3, PROVISIONAL).
@export_range(0.1, 1.0, 0.05) var stressed_productivity_factor: float = 0.9

@export_group("Daily quality")
## Quality delta after a day with more than half of the shift distracted, or
## with stress at or above the threshold (OQ-38).
@export_range(-10.0, 0.0, 0.5) var poor_day_quality_delta: float = -2.0
## Quality delta for a calm senior: neither mostly distracted nor stressed.
@export_range(0.0, 10.0, 0.5) var calm_senior_quality_delta: float = 1.0
## Stress threshold, in 0-100 points, that makes the day a poor day.
@export_range(0.0, 100.0, 1.0) var stressed_quality_threshold: float = 70.0
## Work multiplier while the rumination buff is active (OQ-39).
@export_range(1.0, 5.0, 0.1) var rumination_productivity_multiplier: float = 1.5
## Game hours the rumination buff lasts once the bar is full.
@export_range(0, 5, 1) var rumination_buff_hours: int = 1

## Marks the balance values as provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
