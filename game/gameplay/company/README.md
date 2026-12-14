# Company (R2)

Stations, tool subscriptions and staff for one save game. Implements the parts
of issues [#118](https://github.com/Cruz1122/vibeliving/issues/118),
[#119](https://github.com/Cruz1122/vibeliving/issues/119),
[#124](https://github.com/Cruz1122/vibeliving/issues/124) and
[#166](https://github.com/Cruz1122/vibeliving/issues/166) that the Startup
integration [#112](https://github.com/Cruz1122/vibeliving/issues/112) needs.

`CompanyState` is a `RefCounted` created by `game/app/` at a new game. One
object owns the whole day settlement, so payroll is always charged before the
renewals (OQ-01), whatever order the app connects signals in. Every employee
owns an independent `EmployeeState` with its own `VitalsState`; the four bars
use the same ids and 0 to 1 scale as the player.

```gdscript
CompanyState.new(economy: EconomyState, progression: CompanyProgression,
		contracts: ContractsState, distraction_roll: Callable = Callable(),
		vitals_config: EmployeeVitalsConfig = null)
```

`distraction_roll` is `func(chance: float) -> bool`. Tests inject it. The game
leaves it empty and the state rolls its own `RandomNumberGenerator`.
`vitals_config` defaults to `employee_vitals_config.tres`; the resource holds the
provisional employee rates, experience and quality values (#166).

## Public API

| Member | Returns | Notes |
|---|---|---|
| `use_event_effects(ai_outage, employee_absent)` | | Callables from the events module (`EventEffects` wires them). An outage works every station at the contingency factor; an absent employee adds no work, is idle and cannot take a project, but is still paid. |
| `add_player_station(station_id, room_id) -> bool` | `true` when placed | The player's station: level I, first renewal 5 days later (day 6 in a new game), never free for a hire. |
| `add_station(station_id, room_id) -> bool` | `true` when placed | A bought and placed staff station. No tool (contingency) until `change_tool`. |
| `change_tool(station_id, tier: int) -> bool` | `true` when bought | `tier` 1 to 4 is level I to IV. Charges the full price and restarts the 5 days. Rejects the current tier and tiers locked by the stage. |
| `get_tool_tier(station_id) -> int` | 0 to 4, or -1 | 0 is contingency. Vibecoding reads the player's station here. |
| `set_station_computer(station_id, product_id) -> bool` | `true` when updated | Associates a placed computer product id with a station. Missing or unrecognised ids default to the basic laptop (tier 1, `x1.0`). |
| `get_station_computer_tier(station_id) -> int` | 1 to 4 | Computer tier from `ComputerTierData`, defaulting to 1 (basic laptop). |
| `get_station_equipment_factor(station_id) -> float` | `1.0`, `1.25`, `1.5` or `2.0` | Equipment work multiplier from `ComputerTierData`, defaulting to `1.0`. |
| `computer_tier_for_product(product_id) -> int` | 1 to 4 | Static canonical lookup from computer product id to tier, fallback `1`. |
| `computer_equipment_factor_for_product(product_id) -> float` | `1.0` to `2.0` | Static canonical lookup from computer product id to equipment factor, fallback `1.0`. |
| `get_stations() -> Array[Dictionary]` | `{id, room, tier, free}` | Placement order. |
| `get_candidates() -> Array[Dictionary]` | `{id, display_name, role, level, salary, attributes}` | Up to 3 a day (`CANDIDATES_PER_DAY`). None before Startup. Startup offers `&"development"` (varying by day with seeded names and ±10 % attribute jitter when `set_run_seed` is set, A06-021). Enterprise lists unhired policy roles first (matched by stable `archetype_id`, unaffected by `assign_admin_duty`), then fills remaining daily slots up to 3 with rotating developers (T-419, OQ-37). |
| `hire(candidate_id, station_id = &"") -> StringName` | New employee id, or `&""` | An empty station takes the first free one. No up-front cost. |
| `assign(employee_id, project_id) -> bool` | `true` when applied | Only active contracts and `&"development"` employees. `&""` leaves the employee without a project. |
| `fire(employee_id) -> bool` | `true` when fired | Frees the station. No salary from the next settlement. |
| `get_employees() -> Array[Dictionary]` | `{id, display_name, role, level, salary, station_id, project_id, status, attributes, experience, bars}` | Hire order. `display_name` is unique within the company: new hires store unique names ("Ana", "Ana 2"), and a name that is still duplicated (v1.0.0 saves) gets the same "Ana 2" suffix in hire order, with no new save field. A derived suffix can move if an earlier duplicate leaves the company. `status` is `&"working"`, `&"distracted"`, `&"idle"` or `&"off_shift"`. `bars` holds the four canonical ids; `experience` is measured in worked hours. |
| `get_employee_label(employee_id) -> String` | Unique display label | Same derived unique label exposed in `get_employees()`, `get_unpaid_pay_boxes()` and resignation notices. |
| `get_employee_role(employee_id) -> StringName` | `development`, `coordination` or `acquisition` | `&""` for an unknown employee. |
| `get_employee_social_skill(employee_id) -> float` | Social skill in `[0, 1]` | Falls back to 0.5; policies use it to pick the decision maker. |
| `is_employee_distracted(employee_id) -> bool` | Distraction state | Read by the policies for the error chance. |
| `get_employees_by_role(role) -> Array[Dictionary]` | Employees of one role | Hire order. |
| `get_free_developers() -> Array[Dictionary]` | Developers without a project | Includes off-shift staff and stations without a tool. |
| `get_eligible_developers() -> Array[Dictionary]` | Free developers on shift at a station with level I or more | The one list policies use to keep the `station_reserve` and to assign (#124, A06-011). |
| `estimate_offer_hours(employee_id, work_units) -> float` | Hours the developer would need | `-1.0` when it cannot produce. Nominal rate (includes tool, equipment and experience; intentionally ignores transient stress >= 70, distraction, observation, rumination buff, AI outage and daily boost). `estimate_project_hours` uses the live rate (including stress >= 70, outage, distraction, observation, buff and daily boost) and allows hypothetical assignment for any active project, but returns `-1.0` for an employee who cannot work now (absent, unpaid today or unready station), as `_work` does. Policies use `estimate_offer_hours` for `min_profit` and `viable_deadline` (AUT-002). |
| `estimate_project_days(employee_id, project_id) -> int` / `format_project_eta(employee_id, project_id) -> String` | Workdays (`-1` if unable) / `"Listo"` (no work left), `"1 día"`, `"N días"` or `"ETA sin definir"` | Converts hypothetical `estimate_project_hours` into workdays (`0` when no work is left) using the employee's 09:00..departure shift and today's remaining shift hours. |
| `get_employee_bars(employee_id) -> Dictionary[StringName, float]` | Four bar values in `[0, 1]` | Snapshot keyed by `dopamine`, `sleep`, `stress`, `rumination`. |
| `get_employee_bar_value(employee_id, bar_id) -> float` | One value in `[0, 1]` | Unknown employee warns and returns `0.0`. |
| `get_employee_experience(employee_id) -> float` | Experience points | Grows only during worked hours (EMP-011). |
| `get_employee_stress_points(employee_id) -> float` | Stress on 0 to 100 | Automation uses it for the error chance (#124). |
| `get_vitals_config() -> EmployeeVitalsConfig` | Injected balance rates | Provisional (#166). |
| `set_player_room(room_id) -> void` | | Updates observation. Entering alone does not startle anyone. |
| `startle_employee(employee_id) -> bool` | | A distracted employee returns to work and receives the startle stress. The session calls it within a few horizontal metres on the same floor. |
| `get_unpaid_pay_boxes() -> Array[Dictionary]` | `{id, display_name, salary, balance, deficit, day, missed_day}` | Seated employees at ready stations whose pay box has not covered today's salary, in hire order. Empty outside physical-office mode. At 09:00 (`PAY_BOX_WARNING_HOUR`), pre-deadline entries (`missed_day == 0`) post a Crews warning via `OfficeCrews.publish_payroll_warnings` (queued across Crews outages, one notification per day; overdue `missed_day > 0` boxes rely on the missed-pay notice; GDD-D1). |
| `deposit_pay_with_reason(employee_id, amount) -> StringName` | `DEPOSIT_OK` (`&""`) or reason constant | Transfers `amount` from cash to the employee's pay box. Failure reasons: `DEPOSIT_REASON_NO_OFFICES`, `DEPOSIT_REASON_UNKNOWN_EMPLOYEE`, `DEPOSIT_REASON_ZERO_AMOUNT`, `DEPOSIT_REASON_STATION_NOT_READY`, `DEPOSIT_REASON_INSUFFICIENT_FUNDS`. `deposit_pay(employee_id, amount) -> bool` wraps it. |
| `set_stress_resignation_roll(roll: Callable) -> void` | | Injects a `func() -> float` in `[0, 1)` for deterministic stress-resignation tests (EMP-017, OQ-39). Invalid callable restores the deterministic `(run_seed, day, employee_id)` roll. |
| `set_run_seed(run_seed: int) -> void` / `get_run_seed() -> int` | | Sets/reads the run seed used for deterministic stress-resignation rolls and daily candidate variation/±10 % attribute jitter (`NO_RUN_SEED = -1` disables candidate jitter and falls back to `LEGACY_RUN_SEED` for stress rolls). Saved as optional `run_seed` (v1.0.0 saves default to `NO_RUN_SEED`). |
| `get_last_resignation(employee_id) -> Dictionary` | `{id, display_name, reason, day}` | Metadata of the latest resignation (`&"unpaid"`, `&"stress"`, or `&"discipline"`), read by `SessionFlow` to post one Crews notice per resignation. |
| `advance_hour(hour: int) -> void` | | Connect to `GameClock.hour_changed`. |
| `advance_day(day: int) -> void` | | Connect to `GameClock.day_changed`. |
| `to_save() -> Dictionary` / `from_save(data) -> bool` | | Save provider (`docs/contracts/core_save.md`). Deep copies both ways. A restore emits nothing and charges nothing. |

`attributes` holds `productivity`, `social`, `discipline` and `scrolltok` on 0
to 100, the four values the phone team view expects. The social skill is
provisional balance data from the employee presets.

Every employee uses `VitalsState.BAR_IDS`: `dopamine`, `sleep`, `stress` and
`rumination`, normalized to `[0, 1]`. The same ids and scale as the player's
`VitalsState`; the values are independent per employee.

## Signals

| Signal | Meaning |
|---|---|
| `team_changed` | Anything the team view shows changed. Read the `get_*` methods again. |
| `employee_resigned(employee_id)` | Emitted when an employee resigns at day change: newest overdue unpaid employee (one per day in physical offices under GDD-D1, or second negative day in legacy mode), or extreme stress (`100` certain; `85–99` at 50 %; EMP-017, OQ-39). |

## Rules

1. **Renewals (#118).** A station with a tool renews every 5 days, only while
   the balance covers it (`try_purchase`). Pass 1 pays level I for every due
   station. Pass 2 pays the difference to keep each higher level, in placement
   order. A station pass 1 cannot pay drops to contingency. With 2,240 lucas
   and 5 level IV stations due, 2 keep level IV, 3 drop to level I, and the
   balance ends at 0.
   **Physical offices** bill through `OfficeBilling` (set with
   `use_office_billing`). Same cadence and rules: every licence lasts 5 days
   from the purchase or renewal; level I is paid with `try_purchase`, never into
   debt, and a station that cannot pay it falls to contingency until the player
   buys a tool again; a premium the balance cannot cover keeps level I. Only
   licences mapped to a current station renew; the licence of a removed
   station is dropped when its prepaid term ends. The offices charge no rent
   (X-D1): buying one costs only its promotion fee. A v1.0.0 section still
   loads (its `rent_stage` and `rent_day` are ignored, a due day up to 4 days
   ahead is kept) and the new save does not write them.
   **Eligibility.** Nobody produces below level I: a station in contingency
   (tier 0) leaves its developer idle (EMP-009, OQ-03).
   **Physical offices, staff (GDD-D1).** Shipped physical offices use a
   per-employee prepaid pay box instead of the legacy OQ-01/OQ-04 automatic
   obligation charge: `deposit_pay` spends available cash via `try_purchase`
   and never pushes the balance negative (an Enterprise operations
   administrator auto-funds daily deficits from company cash). A seated
   employee whose box is unpaid for the day cannot work, and at 09:00
   (`PAY_BOX_WARNING_HOUR`) Crews posts a warning naming the employee and the
   day deadline. A desk that is no longer ready (a chair or computer was picked
   up) unseats its employee, who stops being paid from the box; the balance
   stays for the next seat. `acknowledge_pay` only clears the notice
   (`get_pay_box().missed` reads negative); the missed day keeps counting. At a
   day change, if pay boxes remain unpaid from an earlier missed day, only the
   most recently hired overdue unpaid employee resigns, one per day
   (`MAX_PAY_BOX_RESIGNATIONS_PER_DAY = 1`), refunding any partial box balance
   and keeping project work (ECO-014, OQ-04). A save keeps this as
   `acknowledged` next to `missed`; a v1.0.0 negative `missed` loads as an
   acknowledged day, and a missing flag means not acknowledged. An invalid pay
   box rejects the whole section with a warning naming the box.
2. **Prices and stages** come from `game/content/balance/tools/`: 80, 150,
   300 and 1,000 lucas. Levels I and II from Freelancer, III from Startup, IV
   from Enterprise.
3. **Day change.** `advance_day(day)` runs once per day: quality deltas, then
   payroll (in physical offices, `fund_operational_payroll` + `_settle_pay_boxes`
   under GDD-D1, never creating debt and resigning at most one newest overdue
   unpaid employee per day; in the legacy non-physical path, `charge_obligation`
   which may leave the balance negative), then unpaid-day stress, renewals,
   legacy resignations and the night. A day already settled, also after a load,
   changes nothing.
4. **Hiring (#119, T-419, A06-021).** Needs Startup and a free staff station.
   Startup offers juniors and intermediates; seniors appear in Enterprise
   (OQ-36). Enterprise lists unhired policy roles first (`coordinador_reuniones`
   with `crews` duty and `experto_parecer_productivo` for acquisition/operations,
   which need no tool because they do not vibecode), then replaces each already
   employed policy role's candidate slot with another rotating developer so 3
   candidates remain available each day. When a run seed is set, Startup varies
   its daily pool and each candidate receives a distinct name and ±10 %
   attribute jitter (`CANDIDATE_ATTRIBUTE_JITTER = 0.10`), and duplicate hire
   names are suffixed so employees stay distinguishable.
5. **Work.** A developer works from 09:00 (`CompanyState.WORK_START_MINUTE`,
   shared by both office modes; BAL-D6, OQ-34) to a departure between 17:00 and
   19:00 set by discipline in 20-point thresholds (`< 20`: 17:00, `20–39`:
   17:30, `40–59`: 18:00, `60–79`: 18:30, `>= 80`: 19:00). Between 08:00 and
   09:00 employees are off shift and add no work. One shared rate function
   computes both hourly work and project ETA as
   `rate × tool factor × equipment factor × (productivity / level reference) × experience factor × wellbeing factor × state factor`,
   only with an active project and a station that has a tool (EMP-009, EMP-010,
   OQ-03, BAL-D5, OQ-19, GDD-D3). Equipment factors come from the computer
   placed on the station (`1.0`, `1.25`, `1.5`, `2.0`), falling back to `1.0`
   for missing or unrecognised computers. Experience multiplies output by
   `1 + 0.25 × min(experience / 40, 1)` (PROVISIONAL, `employee_vitals_config.tres`).
   Wellbeing applies `×0.9` while stress is at or above 70 (PROVISIONAL),
   multiplied by the rumination `×1.5` buff when active; `Sueño` is display-only.
   State factors: 1.1 observed, 1.0 unobserved, 0.1 distracted. Administrative
   employees work the shift and tick their bars, but add no work units, cannot
   take a project and gain no experience (OQ-37, EMP-011).
6. **Distraction.** Each unobserved working hour rolls
   `0.2 + 0.6 × (ScrollTok dependence − discipline)`, plus `0.3` while dopamine
   is below 25. The player walking within a few horizontal metres on the same
   floor ends it (EMP-015, EMP-016). Entering the room alone is not enough: the
   employee stays distracted, at the distracted output factor, until
   `startle_employee` runs at proximity. A boss on another floor never triggers it.
7. **Resignation.** In physical offices (GDD-D1, ECO-014, OQ-04), when pay
   boxes stay unpaid at a subsequent day change, only the most recently hired
   overdue unpaid employee resigns, one per day (refunding any partial box
   balance). In the legacy non-physical mode, from the second day in a row that
   ends with a negative balance, the last hire resigns, one per day. In both
   modes, before overnight stress recovery, any employee with stress at 100
   resigns certainly and any employee with stress from 85 to 99 resigns with a
   50 % chance derived deterministically from `(run_seed, day, employee_id)` so
   reloading an 08:00 save never rerolls the outcome
   (`STRESS_RESIGN_THRESHOLD = 85`, `STRESS_RESIGN_CERTAIN_THRESHOLD = 100`,
   `STRESS_RESIGN_CHANCE = 0.5`; EMP-017, OQ-39). Stress resignations are
   evaluated per employee and are independent of the 1/day pay-box cap
   (`MAX_PAY_BOX_RESIGNATIONS_PER_DAY = 1`): a single day change can resign one
   overdue unpaid employee and any employee who triggers stress resignation.
   Every resignation keeps the project's `work_done`, releases the assignment,
   frees the station, records `{id, display_name, reason, day}` for
   `get_last_resignation`, emits `employee_resigned`, and posts one Crews notice
   naming the employee and reason.
8. **Employee bars (#166).** Each worked hour, on the same ids as the player:
   dopamine −4, sleep +4, stress +1; a late project raises stress +3 instead of
   +1; a distracted hour raises dopamine +8 and lowers stress −2; rumination +5
   while working. A startle adds +3 stress, an unpaid day +15 and a night −20.
   Sleep resets at night and is display-only for productivity (GDD-D3). Stress
   at 70 or more multiplies productivity by `0.9` (PROVISIONAL). A full
   rumination bar gives x1.5 work for the next worked hour (OQ-39).
9. **Experience (#166, EMP-010, GDD-D3).** Grows by `experience_per_hour` for
   each hour actually worked on an assigned development project. Unassigned
   developers and administrative employees gain none (EMP-011). Feeds the shared
   rate function as `1 + experience_factor_cap × min(experience / experience_hours_to_cap, 1)`
   (PROVISIONAL: `+25 %` cap at 40 hours).
10. **Daily quality (#166).** At the day close each employee's step is judged
    once for the whole day: −2 after a day with more than half the shift
    distracted or with stress at 70 or more; +1 for a calm senior; otherwise 0
    (OQ-38). The step is split across the projects the employee worked on that
    day, in proportion to the hours on each, so reassigning or unassigning
    mid-day neither moves the effect to the new project nor erases it. A project
    with no hours takes nothing. `EmployeeState.project_hours` holds the split;
    it is saved as an optional `project_hours` field and a v1.0.0 record
    without it assigns the saved shift to the assigned project.
    A late contract rejects the delta because `ContractsState` only changes
    quality on active or ready contracts.

## Wiring for `game/app/` (#112)

```gdscript
var company := CompanyState.new(economy, progression, contracts)
company.add_player_station(&"apartment_desk", &"apartment")   # new game only
session.save_service.register_provider(&"company", company)
session.clock.hour_changed.connect(company.advance_hour)
session.clock.day_changed.connect(company.advance_day)
company.team_changed.connect(_push_team_to_phone)

phone.hire_requested.connect(func(id): company.hire(id))
phone.assign_requested.connect(company.assign)
phone.fire_requested.connect(company.fire)
# The phone counts tools 0 to 3 with -1 for none; the domain counts tiers 1 to 4.
phone.tool_change_requested.connect(func(id, level): company.change_tool(id, level + 1))
# For the phone's show_station: tool_level = station["tier"] - 1.
```

Call `company.add_station(id, room)` once a bought station is placed (#128,
#137), and `company.set_player_room(room)` when the player changes room.

## Limitations

- A late contract still receives work (`ContractsState.add_work` accepts
  active and late contracts, X-D2) so it can be delivered; its assigned
  employees get the late-project stress (+3 an hour). The day-close quality
  delta is rejected by the contract state for late contracts.
- Coordination and acquisition reuse the two intermediate presets; no new
  content archetypes were added (#124).
- Stations cannot be sold or moved yet.
- Sleeping early skips the rest of the day: `GameClock.sleep()` emits no
  `hour_changed` for the skipped hours, so the staff produce nothing in them
  and the payroll is still charged in full.
- No `docs/contracts/` page yet: this README is the contract until R1 adds one.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/company/tests/test_company_state.gd
godot --headless --path . -s res://game/gameplay/company/tests/test_employee_state.gd
```

The scripts use the real `EconomyState`, `CompanyProgression` and
`ContractsState`. The first covers the three #118 cases, the #119 cases, the
#112 path of a hire finishing a project alone, and binary and hand-built saves.
The second covers the four independent bars, the hourly rates, startle, unpaid
day and night stress, the rumination buff, experience, the daily quality deltas
and the save round trip of bars and experience.
