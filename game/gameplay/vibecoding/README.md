# Vibecoding (R2)

Domain rules for one vibecoding session and the protagonist attributes built on
it. Implements issues [#117](https://github.com/Cruz1122/vibeliving/issues/117)
and [#161](https://github.com/Cruz1122/vibeliving/issues/161).

A session turns the timing bar into a verdict. Each Enter resolves as a hit or a
miss: a hit adds work to the contract and ramps the sweep (the bar crosses
faster and the target zone narrows); a miss only resets the streak and lowers
the contract quality and raises stress. The ramp lasts the whole contract,
including a return after leaving the computer; only a different contract resets
it. The module owns the verdict, the work arithmetic, the sweep speed, the
effective zone and the session lifecycle. It never draws the bar, reads input,
or owns the bars: presentation reports the indicator position and injects the
collaborators.

Every rule number is injected as data (zone width, base sweep time, speed and
zone ramp factors, their floors, work per hit, tool and team factors, miss
penalties, zone jump). Nothing here is hardcoded, because the values are
provisional until R5 signs the balance data. The effects of the well-being state
(stress, sleep, dopamine, the buff and psychosis) arrive as one `StateModifiers`
snapshot from `game/gameplay/wellbeing/`; their numbers live only there.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `is_configured() -> bool` | config valid | A session with an invalid config cannot start. |
| `start(contract_id, station_id, contract, tool_level, team_level) -> bool` | `true` when the session opened | Requires the contract API below and known factor levels. |
| `attempt(position: float, crossing_index: int = NO_CROSSING) -> bool` | `true` when the attempt resolved | Position must be within `[0.0, 1.0]`. Every press resolves, except while the elucubración buff is active: then one attempt per `crossing_index` resolves and repeats return `false` with no work, quality, stress or streak change. `NO_CROSSING` is never gated. |
| `finish(reason: StringName = REASON_LEFT) -> bool` | `true` when an active session stopped | Keeps the work and quality already applied. |
| `is_active() -> bool` | session open | |
| `get_contract_id() / get_station_id()` | `StringName` | Identify the running session. |
| `get_effective_zone_ratio() -> float` | zone width after the hit ramp and the state modifiers | `StateModifiers.apply_zone()` on the ramped zone (held at `min_zone_ratio`) times the tool tier's optional `zone_factors` entry (`ToolTierData.zone_factor`, 1.0 to 1.3, VIB-019): floor `0.05` (the whole bar, centered, in the buff), never wider than the bar. |
| `get_crossing_seconds() -> float` | seconds one sweep takes now | The ramp, floored at `min_crossing_seconds` (0.9 s in the shipped data), times the state sweep multiplier (`x1.3` in the buff). |
| `get_zone_center() -> float` | center of the zone | Moved inward as needed, so the whole zone always fits in the bar. |
| `get_zone_bounds() -> Vector2` | inclusive `[start, end]` on the bar | Always inside `[0.0, 1.0]`; use it to draw the zone. |
| `set_zone_center(center: float) -> bool` | accepted | Rejects values outside the bar. |
| `set_state_modifiers(modifiers: StateModifiers) -> bool` | accepted | Rejects null. Send a fresh snapshot whenever the bars, the buff or psychosis change, then draw from the getters. |
| `has_decoy_zone() -> bool` | decoy shown | True during psychosis while the decoy fits beside the zone. |
| `get_decoy_center() -> float` | decoy center | `NAN` without a decoy; the decoy has the width of the zone. |
| `get_streak() -> int` | consecutive hits | Reset by a miss, by leaving, by completion or by an award. |
| `REASON_COMPLETED` / `REASON_LEFT` | `StringName` | Documented finish reasons. |

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `attempt_resolved(hit, work_added)` | Verdict and the work actually applied. | Emitted once per resolved attempt. Rejected attempts (invalid position or inactive session) emit nothing. |
| `session_finished(reason)` | `REASON_COMPLETED` or `REASON_LEFT`. | Emitted once when the session stops. |
| `streak_reached(streak, dopamine_added)` | The reached streak and the bonus applied. | Emitted when a full streak hits `streak_threshold`. |

## Rules

1. **Zone.** The zone is `[center - width/2, center + width/2]`, with the center
   moved inward so the zone fits fully in the bar. A position on an edge counts
   as a hit. Every session starts with the zone in the middle.
2. **Work.** A hit adds `hit_work_units * tool_factor * team_factor *
   attributes * state work multiplier` (dopamine and buff), capped at the work the
   contract still needs. The contract's `add_work()` return value is the
   authoritative amount reported by `attempt_resolved`.
3. **Miss.** No work. Quality receives `miss_quality_delta`; stress receives
   `miss_stress_delta` through the injected vitals collaborator, if present. The
   miss resets the streak but keeps the ramp.
4. **Every press counts, except under the buff.** There is no
   one-attempt-per-crossing limit: each call resolves while the session is
   active. While the elucubración buff is active (`ignores_zone_penalties`), only
   the first attempt of each `crossing_index` resolves (BAL-D1); the gate opens
   again when a buff starts and when a session starts.
5. **Ramp.** Every hit multiplies the sweep time by `speed_factor`, floored at
   `min_crossing_seconds`, and multiplies the working zone width by
   `zone_shrink_factor`, floored at `min_zone_ratio` (12 % in the shipped data). A contract listed in the optional `flat_contract_ids` config key (the introduction) never ramps. The state modifiers multiply the ramped zone afterwards and floor the product at 5 % of the bar. The ramp is contract state:
   it survives misses, streak awards, leaving and returning to the computer, and
   only a different contract resets it.
6. **Completion.** The hit that leaves the contract ready emits
   `session_finished(REASON_COMPLETED)` and closes the session.
7. **Leaving.** `finish()` closes the session without touching work or quality.
8. **State.** `set_state_modifiers()` applies the stress, sleep, dopamine, buff
   and psychosis rows of `StateModifiers` to the zone, the sweep and the work, in
   this one place.
9. **Streaks (#161).** Every hit grows the streak; a miss, leaving, completing or
   an award resets it. When it reaches `streak_threshold`, the session adds
   `streak_dopamine_bonus` to the dopamine bar through the vitals collaborator and
   emits `streak_reached`, then restarts the count. A threshold of 0 disables the
   award but still counts hits. The award does not reset the ramp.
10. **Work capacity (#161).** When the injected attributes expose
    `get_work_multiplier()`, every hit is multiplied by it.
11. **Zone jump (19_state_modifiers.md, section 4).** With `zone_jump_distance`
    in the config, every hit moves the zone to a random center at least that far
    from the previous one, fully inside the bar; when the bar has no such center
    the farther end wins. A miss never moves it. Without the key the zone stays.
    The injected `RandomNumberGenerator` (fourth `_init` argument) makes it
    repeatable in tests.
12. **Psychosis decoy.** During psychosis the session places a decoy zone of the
    same width that never overlaps the real one and moves with it after a hit.
    An attempt inside it is outside the real zone, so it is a miss. No decoy
    appears when it cannot fit. Presentation draws it flickering.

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

## Balance data (ECO-018)

The session tunables (`zone_ratio`, `min_zone_ratio`, `base_crossing_seconds`, `speed_factor`,
`min_crossing_seconds`, `zone_shrink_factor`, `hit_work_units`, `zone_jump_distance`,
`miss_quality_delta`, `miss_stress_delta`) live in `VibecodingConfigData`
(`game/content/balance/vibecoding_config.tres`). `SessionContent.vibecoding_config()` turns them
into the config dictionary of this module, so editing the `.tres` needs no code edit. The tool,
zone and team factors still come from the tier resources.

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
several attempts inside one crossing, zone edges kept inside the bar, the state
modifiers on zone, sweep and work (each applied once), the zone jump, its
fallback and its seeded path, the psychosis decoy, the speed and zone ramps with
their floors, a miss, a streak award and a
return to the same contract keeping the ramp, invalid positions, a miss without a
vitals collaborator, streak awards and resets, the attributes multiplier, and the
attribute levels read from data.
