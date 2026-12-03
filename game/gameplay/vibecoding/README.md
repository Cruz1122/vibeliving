# Vibecoding (R2)

Domain rules for one vibecoding session and the protagonist attributes built on
it. Implements issues [#117](https://github.com/Cruz1122/vibeliving/issues/117)
and [#161](https://github.com/Cruz1122/vibeliving/issues/161).

A session turns the timing bar into a verdict. Each Enter resolves as a hit or a
miss: a hit adds work to the contract, a miss lowers the contract quality and
raises stress. The module owns the verdict, the work arithmetic and the session
lifecycle. It never draws the bar, reads input, or owns the bars: presentation
reports the indicator position and injects the collaborators.

Every rule number is injected as data (zone width, work per hit, tool and team
factors, stress thresholds, miss penalties). Nothing here is hardcoded, because
the values are provisional until R5 signs the balance data.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `is_configured() -> bool` | config valid | A session with an invalid config cannot start. |
| `start(contract_id, station_id, contract, tool_level, team_level) -> bool` | `true` when the session opened | Requires the contract API below and known factor levels. |
| `attempt(position: float, crossing_index: int = NO_CROSSING) -> bool` | `true` when the attempt resolved | Position must be within `[0.0, 1.0]`. |
| `finish(reason: StringName = REASON_LEFT) -> bool` | `true` when an active session stopped | Keeps the work and quality already applied. |
| `is_active() -> bool` | session open | |
| `get_contract_id() / get_station_id()` | `StringName` | Identify the running session. |
| `get_effective_zone_ratio() -> float` | zone width after stress | Never below `min_zone_ratio`. |
| `get_zone_bounds() -> Vector2` | inclusive `[start, end]` on the bar | Clipped to `[0.0, 1.0]`; use it to draw the zone. |
| `set_zone_center(center: float) -> bool` | accepted | Rejects values outside the bar. |
| `set_stress(stress: float) -> bool` | accepted | GDD 0-100 scale; the config maps it to the zone multiplier. |
| `get_stress() -> float` | current stress | |
| `get_streak() -> int` | consecutive hits | Reset by a miss, by leaving, by completion or by an award. |
| `REASON_COMPLETED` / `REASON_LEFT` | `StringName` | Documented finish reasons. |

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `attempt_resolved(hit, work_added)` | Verdict and the work actually applied. | Emitted once per resolved attempt. Rejected attempts (duplicate crossing, invalid position, inactive session) emit nothing. |
| `session_finished(reason)` | `REASON_COMPLETED` or `REASON_LEFT`. | Emitted once when the session stops. |
| `streak_reached(streak, dopamine_added)` | The reached streak and the bonus applied. | Emitted when a full streak hits `streak_threshold`. |

## Rules

1. **Zone.** The zone is `[center - width/2, center + width/2]` clipped to the
   bar. A position on an edge counts as a hit.
2. **Work.** A hit adds `hit_work_units * tool_factor * team_factor`, capped at
   the work the contract still needs. The contract's `add_work()` return value is
   the authoritative amount reported by `attempt_resolved`.
3. **Miss.** No work. Quality receives `miss_quality_delta`; stress receives
   `miss_stress_delta` through the injected vitals collaborator, if present.
4. **One attempt per crossing.** Attempts sharing a `crossing_index` resolve
   once. Callers that cannot identify the sweep pass `NO_CROSSING` and every
   call resolves, so the view's own per-sweep limit still works.
5. **Completion.** The hit that leaves the contract ready emits
   `session_finished(REASON_COMPLETED)` and closes the session.
6. **Leaving.** `finish()` closes the session without touching work or quality.
7. **Stress.** The highest matching threshold from the config applies; the zone
   never drops below `min_zone_ratio`.
8. **Streaks (#161).** Every hit grows the streak; a miss, leaving, completing or
   an award resets it. When it reaches `streak_threshold`, the session adds
   `streak_dopamine_bonus` to the dopamine bar through the vitals collaborator and
   emits `streak_reached`, then restarts the count. A threshold of 0 disables the
   award but still counts hits.
9. **Work capacity (#161).** When the injected attributes expose
   `get_work_multiplier()`, every hit is multiplied by it.

## Protagonist attributes (#161)

`ProtagonistAttributes` counts delivered contracts and won meetings and derives
two levels from the injected config:

| Attribute | Range | Effect | Level cost |
|---|---|---|---|
| Work capacity | 1..`work_capacity_levels` (5) | `+work_bonus_per_level` (5 %) per level over 1 | `deliveries_per_level` (5) deliveries |
| Communication | 1..`communication_levels` (3) | `+communication_bonus_seconds` (0.5 s) per phrase per level over 1 | `meetings_per_level` (5) won meetings |

API: `register_delivery()`, `register_meeting_won()`, `get_work_capacity_level()`,
`get_communication_level()`, `get_work_multiplier()`,
`get_phrase_bonus_seconds()`, `get_delivered_contracts()`, `get_won_meetings()`.
Every threshold and bonus is read from config; the session receives the attributes
as an optional collaborator.

Save section (#207): `to_save()` returns `{"delivered_contracts": int,
"won_meetings": int}`, and `from_save(data) -> bool` restores both counters, or
rejects, changing nothing, any other keys or a value that is not a non-negative
int. Levels are derived from the counters, so they are not saved.

## Injected collaborators

`contract` (stand-in for #116) must expose:

| Method | Purpose |
|---|---|
| `get_remaining_work() -> float` | Work still needed. |
| `add_work(units: float) -> float` | Applies and returns the units accepted. |
| `apply_quality_delta(delta: float) -> void` | Miss penalty. |
| `is_ready() -> bool` | Completion check. |

`vitals` (optional, `VitalsState` from #35 already matches) must expose
`adjust_bar_value(bar_id, delta)`.

`attributes` (optional, `ProtagonistAttributes` from #161) must expose
`get_work_multiplier()`.

## Pending

- Contract state (#116) and its quality scale: this module only forwards deltas.
- Balance data in `game/content/` (#146) with R5's signed values.
- Per-sweep limit in the view: while R4 keeps its own limit, `NO_CROSSING` is
  compatible; passing the sweep index moves the rule into the domain.
- Consumables (#158) build on top of this card and wait for the balance data.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_vibecoding_session.gd
godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_protagonist_attributes.gd
godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_protagonist_attributes_save.gd
```

Covers the accepted and failure paths: config validation, start rules, factors
read from data, work capped at the remaining amount, hits that never change
quality, miss penalties, completion and closing, leaving with state preserved,
one attempt per crossing, clipped zone edges, stress shrinking the zone, invalid
positions, a miss without a vitals collaborator, streak awards and resets, the
attributes multiplier, and the attribute levels read from data.
