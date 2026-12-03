# Wellbeing (R2)

Hourly well-being rules for one worker on top of `VitalsState` (#122). The module
owns the provisional rates signed in OQ-26, the elucubración (rumination) cycle
and the fictional psychosis state. It never ends the game: the worst value of a
bar only changes performance.

One `WellbeingCycle` instance wraps one `VitalsState`; there is no autoload,
singleton or shared state. The composition layer injects the state, drives the
hourly calls from `GameClock.hour_changed` and drives the real-time buff timer
from its process loop.

## Hourly rates (OQ-26)

All values are normalized from the 0-100 scale that the GDD uses.

| Bar | Awake hour | Additional |
|---|---|---|
| `dopamine` | `-0.03` | `-0.05` while working |
| `sleep` | `+0.04` | `-0.10` per hour slept |
| `stress` | `0.0` | `-0.30` per sleep, `+0.03` with a late project, `-0.04` at leisure |
| `rumination` | `+0.03` | `+0.06` while vibecoding |

New-game values: dopamine `0.50`, sleep `0.0`, stress `0.20`, rumination `0.0`.
`VitalsState` clamps every result to `[0.0, capacity]`, so no bar can leave its
range even after a hundred hours.

## Elucubración and psychosis

- When rumination reaches its capacity, the cycle empties the bar and starts the
  buff. The buff lasts `30.0` real seconds.
- Rumination pauses while the buff is active, so the bar is empty at activation
  and at expiry. A second buff needs a fresh fill from 0; it never re-triggers
  from a bar that sat at capacity during the buff.
- Buff multipliers: work per hit `x1.5`, timing zone `x1.25`.
- `get_phrase_time_bonus_seconds()` returns `2.0` while the buff is active, so a
  phrase of El Aserrador that starts during the buff can add its two seconds.
- Psychosis is active while sleep is at or above `0.90` and ends when sleeping
  lowers it below the threshold.

## Vaper, shower and dopamine resistance

- `use_vaper(level)` reads the approved `VaperTierData` resources from
  `game/content/balance/leisure/vapers/`: levels 1, 2 and 3 add `15`, `25` and
  `40` points of dopamine.
- Each source keeps its own `DopamineResistance` counter (OQ-29). Every
  consecutive use gives 20 % less than the previous one, with a floor of 20 % of
  the base gain. Sleeping resets every counter.
- `shower()` fills rumination, activates the buff and empties the bar. A second
  shower while the buff is active is a no-op: it changes neither the remaining
  time nor the multipliers (WEL-011).
- Sleeping resets the resistance counters and ends an active buff, because the
  next waking day starts a new cycle.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `begin_new_game() -> void` | — | Restores the four starting values and clears buff and psychosis. |
| `advance_hour(working, vibecoding, late_project = false, at_leisure = false) -> void` | — | Applies one elapsed awake hour. |
| `awake_hour(working, late_project, at_leisure) -> void` | — | Compatibility wrapper for the current `SessionFlow`; its `working` flag is the active vibecoding session. |
| `sleep_until(hour, minute, wake_hour) -> void` | — | Applies sleep hours, the stress drop and the psychosis transition. |
| `advance_real_time(delta) -> void` | — | Decrements the buff timer; tests use it instead of waiting. |
| `is_buff_active() -> bool` | `bool` | Buff state. |
| `get_buff_remaining_seconds() -> float` | `float` | Real seconds left. |
| `get_work_multiplier() -> float` | `1.5` or `1.0` | Work per hit for vibecoding. |
| `get_zone_multiplier() -> float` | `1.25` or `1.0` | Timing-zone multiplier. |
| `get_phrase_time_bonus_seconds() -> float` | `2.0` or `0.0` | El Aserrador phrase bonus. |
| `use_vaper(level) -> float` | Dopamine gain before clamping | Levels 1-3 give `0.15`, `0.25`, `0.40`; resistance applies. |
| `shower() -> bool` | `true` when it started the buff | A second shower during the buff returns `false` and changes nothing. |
| `get_consecutive_uses(source) -> int` | `int` | Uses recorded for a dopamine source since the last sleep. |
| `is_psychotic() -> bool` | `bool` | Derived from the sleep bar. |
| `scrolltok_tick(delta) -> float` | `float` | Legacy entry point used by the current `SessionFlow`; the leisure module owns the new session API. |

## Signals

| Signal | Meaning |
|---|---|
| `buff_activated` | Rumination filled and the buff started. |
| `buff_ended` | The 30 real seconds elapsed. |
| `psychosis_started` | Sleep reached `0.90`. |
| `psychosis_ended` | Sleep fell below `0.90`. |

## Invariants

1. Every bar stays inside `[0.0, 1.0]` and below its effective capacity.
2. The buff timer is real time driven by the caller, never by `OS.sleep`.
3. Rumination does not accumulate while the buff is active; every buff starts
   from an empty bar and the next one requires a fresh fill from 0.
4. Dopamine resistance never goes below 20 % of the base gain and resets on sleep.
5. Well-being never ends the game.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/wellbeing/tests/test_wellbeing_cycle.gd
```
