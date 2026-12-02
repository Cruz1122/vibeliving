# Vibecoding (R2)

Domain rules for one vibecoding session. Implements issue
[#117](https://github.com/Cruz1122/vibeliving/issues/117).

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
| `REASON_COMPLETED` / `REASON_LEFT` | `StringName` | Documented finish reasons. |

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `attempt_resolved(hit, work_added)` | Verdict and the work actually applied. | Emitted once per resolved attempt. Rejected attempts (duplicate crossing, invalid position, inactive session) emit nothing. |
| `session_finished(reason)` | `REASON_COMPLETED` or `REASON_LEFT`. | Emitted once when the session stops. |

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

## Pending

- Contract state (#116) and its quality scale: this module only forwards deltas.
- Balance data in `game/content/` (#146) with R5's signed values.
- Per-sweep limit in the view: while R4 keeps its own limit, `NO_CROSSING` is
  compatible; passing the sweep index moves the rule into the domain.
- Streaks (#161) and consumables (#158) build on top of this card.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_vibecoding_session.gd
```

Covers the accepted and failure paths: config validation, start rules, factors
read from data, work capped at the remaining amount, hits that never change
quality, miss penalties, completion and closing, leaving with state preserved,
one attempt per crossing, clipped zone edges, stress shrinking the zone, invalid
positions, and a miss without a vitals collaborator.
