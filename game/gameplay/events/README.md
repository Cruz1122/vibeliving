# Unexpected events (R2)

Scheduled interruptions of a workday (CON-026, OQ-13, R2-27, #164). The module
owns the daily roll, the four event definitions, their durations and the effect
queries that the rest of the game reads. It never draws a notice, reads input,
touches `world/` or `presentation/`, or opens a real network connection: the
connectivity problem is a fictional state.

No power-cut event exists, by design (CON-026).

## Data

`game/gameplay/events/data/events_config.tres` follows the typed resources in
`events_config_data.gd` and `unexpected_event_data.gd`:

| Event id | Duration | Effect |
|---|---|---|
| `ai_outage` | 2 game hours | Every station works at the contingency factor and employees are idle. |
| `employee_absence` | 1 game day | One random employee misses the day and the salary is still charged. |
| `requirements_change` | 1 game day | One active project carries a temporary quality modifier (`quality_delta`). |
| `connectivity` | 1 game hour | Crews and ScrollTok do not answer. |

Each definition also carries `start_stress_delta`, the stress its start adds on
the GDD 0-100 scale: `ai_outage` +5, `requirements_change` +5, `connectivity`
+3, `employee_absence` 0
([19_state_modifiers.md](../../../docs/design/requirements/19_state_modifiers.md)).

The config also holds `first_day` (4), `freelancer_chance` (0.15) and
`later_chance` (0.20). It also stores the bar deltas of other session moments,
which `SessionFlow` applies and these rules never read:
`crews_banner_stress_delta` (+10 per Crews banner while notifications are on),
`deadline_warning_stress_delta` (+20 once per contract per warning),
`meeting_perfect_dopamine_delta` (+5) and `meeting_failed_stress_delta` (+5). Every value is provisional pending R5 sign-off. A config
is valid only with exactly the four canonical ids, one definition each, a
duration of the right kind and the effect values the event needs.

## Public API

```gdscript
UnexpectedEvents.new(
	config: EventsConfigData,
	clock: GameClock,
	progression: CompanyProgression,
	company: CompanyState,
	contracts: ContractsState,
	rng: RandomNumberGenerator,
)
```

| Member | Returns | Notes |
|---|---|---|
| `advance_day(day: int) -> void` | | Connect to `GameClock.day_changed`. Ends every hour-based event that still has hours, ages day-based events and rolls at most one new event. With a run seed the RNG is reseeded from it and the day before the roll. |
| `set_run_seed(run_seed: int) -> void` / `get_run_seed() -> int` | | The seed of this run (`NO_SEED` = -1 until set). A new game sets a random one; a load restores the saved one. |
| `advance_hour(hour: int) -> void` | | Connect to `GameClock.hour_changed`. One call is one elapsed game hour. |
| `is_configured() -> bool` | valid config | An invalid config never rolls or starts. |
| `get_first_day() -> int` | day | First day whose change can roll. |
| `get_daily_chance() -> float` | 0.15 / 0.20 | Freelancer / Startup or later. |
| `get_active_events() -> Array[StringName]` | start order | At most one in normal play. |
| `is_event_active(event_id) -> bool` | | |
| `get_remaining_hours(event_id) -> int` | hours | 0 when inactive or day-based. |
| `get_remaining_days(event_id) -> int` | days | 0 when inactive or hour-based. |
| `get_event_detail(event_id) -> String` | text | The absent employee's name, else `""`. |
| `get_start_stress(event_id) -> float` | normalized stress | `start_stress_delta / 100` while active, else 0. Read it on `event_started`; a load restores events without that signal, so stress is never charged twice. |
| `trigger_event(event_id) -> bool` | started | Test build and `CON-026` acceptance: bypasses the day and the roll. It still needs the event's target. |
| `is_ai_outage_active() -> bool` | | |
| `get_station_work_factor(station_id) -> float` | factor | The station's tool factor, or the contingency factor during the outage. |
| `get_absent_employee_id() -> StringName` | id or `&""` | |
| `is_employee_absent(employee_id) -> bool` | | |
| `can_employee_work(employee_id) -> bool` | | False for the absent employee and for everyone during the outage. |
| `get_requirements_project_id() -> StringName` | id or `&""` | |
| `get_project_quality_delta(project_id) -> float` | points | The configured modifier while the event is active, else 0. |
| `has_extra_requirement(project_id) -> bool` | | |
| `get_blocked_services() -> Array[StringName]` | service ids | From the connectivity definition. |
| `is_service_available(service_id) -> bool` | | False for Crews and ScrollTok during the event. |

## Signals

| Signal | Meaning |
|---|---|
| `event_started(event_id)` | The event is active; read the effect queries. |
| `event_ended(event_id)` | Its duration elapsed and the effect queries no longer report it. |

Start and end are always announced. The signals carry no detail; the HUD reads
`get_event_detail()` for its notice line.

## Rules

1. **Roll.** From `first_day`, each day change rolls once with `randf()`. The
   chance is 15 % in Freelancer and 20 % from Startup. The same day replayed
   never rolls twice, and days before `first_day` never roll. With a run
   seed the RNG is reseeded with `run_seed * 1000003 + day` before the roll, so
   the same run and day give the same event after a reload while two runs
   differ. The session sets a random run seed for a new game; it is saved in the
   section. Without a run seed the injected RNG is used as is (tests).
2. **One start per roll.** After a successful chance, one id is picked from the
   events whose target exists: absence needs an employee, requirements need an
   active project. The other two always qualify.
3. **Durations.** Hour events count `advance_hour()` calls, not wall-clock time.
   Day events count `advance_day()` calls. Both end on the tick that reaches
   zero, after which `event_ended` fires once. An hour event never carries into
   the next day: `advance_day` ends every event that still has hours left
   (an AI outage left at 22:00 ends when the player sleeps), emitting
   `event_ended` once for each.
4. **AI outage.** `get_station_work_factor()` returns the contingency factor of
   `CompanyState` (tier 0) while the event is active, whatever the station's
   tool tier. The factor comes from `game/content/balance/tools/`, never from a
   constant in this module. `EventEffects` makes `CompanyState` work every
   station at that factor (staff keep producing, slower, and earn no tool
   quality bonus); `can_employee_work()` is a query for the player's own
   computer and is not what staff work uses.
5. **Absence.** One employee is picked with the injected RNG once, at the start.
   The event does not touch the economy: `CompanyState` keeps charging the full
   payroll, so the salary is paid. `get_event_detail()` names the employee.
   Through `EventEffects` the employee adds no work, shows as idle and cannot
   be given a project until the absence ends.
6. **Requirements.** One active project is picked with the injected RNG. The
   configured `quality_delta` is exposed while the event is active and is 0
   again after it ends. The module does not mutate `ContractsState`:
   `EventEffects` applies the delta to the project when the event starts and
   takes back what it actually changed (quality clamps to 0-100) when it ends.
7. **Connectivity.** `is_service_available()` is false only for the services in
   the definition, so other systems keep working. No real network is read.
8. **Offline.** The module has no HTTP client, no socket, no file and no
   `SceneTree` access. Every rule runs from injected state.

## Effects (`EventEffects`)

`EventEffects.new(events, company, contracts)` is the one place that turns the
queries into changes: it calls `CompanyState.use_event_effects(ai_outage,
absent)` and applies and reverts the requirements quality delta. After a load
call `adopt_active_events()` so an
event restored mid-way still reverts its change. `EventEffects` is a save
provider (section `event_effects`, `{"applied": {project_id: float}}`): it keeps
the quality each requirements change really took (it clamps to 0-100), so a load
gives back exactly that. A save without the section falls back to the configured
delta. The revert goes through `ContractsState.apply_negotiated_change`, which
also accepts late contracts: the session makes a contract late before the event
ends. Tests: `tests/integration/test_event_effects.gd`.

## Wiring for `game/app/`

```gdscript
const EVENTS_CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

var events := UnexpectedEvents.new(
	EVENTS_CONFIG, session.clock, progression, company, contracts, RandomNumberGenerator.new()
)
session.clock.day_changed.connect(events.advance_day)
session.clock.hour_changed.connect(events.advance_hour)
events.event_started.connect(func(id: StringName) -> void:
	hud.show_event_started(id, events.get_event_detail(id))
	vitals.adjust_bar_value(&"stress", events.get_start_stress(id)))
events.event_ended.connect(hud.show_event_ended)
```

## Save section (#207)

`UnexpectedEvents` is a `SaveService` provider (`docs/contracts/core_save.md`).
`to_save()` returns `{"last_day": int, "active": Array[Dictionary], "run_seed": int}`.
`run_seed` is optional on load: a v1.0.0 section without it restores the fixed
`LEGACY_RUN_SEED` (0), so such a save rolls the same events on every load. A
`run_seed` that is not an int, or below -1, rejects the section. Each
active event keeps its `id`, `remaining_hours`, `remaining_days`, `target`,
`detail`, `start_day` and `start_hour`; its effect values come back from the
config by id. The restored `last_day` keeps the saved day from rolling again.

`from_save()` emits neither start nor end. It rejects, changing nothing, an
invalid config, other keys, an unknown or repeated event, time left outside the
configured duration, and a target on an event that has none, or a missing one on
the absence and the requirements change.

### Integration gap (cross-owner)

`CompanyState` computes hourly work internally and does not accept an external
work factor, and `ContractsState` has no temporary-requirement section. Until
those owners expose an injection point (or composition consumes the queries
below when it applies work and quality), the event effects are visible through
this module but do not alter those two modules' arithmetic:

- `get_station_work_factor(station_id)` and `can_employee_work(employee_id)`
  must gate the hourly work.
- `get_project_quality_delta(project_id)` must be applied where project quality
  is computed.

Editing `company/` or `contracts/` is out of scope for #164.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/events/tests/test_events.gd
godot --headless --path . -s res://game/gameplay/events/tests/test_events_save.gd
```

The headless script forces each of the four events, asserts both signals for
every one, checks the configured durations, verifies the AI outage factor and
the absence payroll with the real `CompanyState`, and replays the day roll with
a seeded RNG and a real `GameClock`. It also asserts that no power-cut event
exists and that a bad config is rejected.
