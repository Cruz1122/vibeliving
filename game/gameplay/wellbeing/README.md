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

The rates live in `WellbeingRatesData` (`game/content/balance/wellbeing_rates.tres`, ECO-018).
`WellbeingCycle.new(vitals, rates)` takes them by injection (`SessionContent.wellbeing_rates()`);
without `rates` the schema defaults, which equal the shipped values, apply. Editing the
`.tres` changes the rates with no code edit. `get_buff_duration_seconds()` exposes the
injected buff length.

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

- The buff is the full rumination bar. Whenever the bar sits at its capacity
  (natural rise, shower, debug write) the buff is active; it lasts `30.0` real
  seconds and the bar stays full the whole time (rumination pauses).
- When the 30 seconds run out the cycle empties the bar, so the next buff needs
  a fresh fill from 0. If anything lowers the bar during the buff, the buff ends
  at once and the bar keeps that value.
- Psychosis is active while sleep **and** stress are both at or above `0.90`.
  The cycle listens to `VitalsState.value_changed`, so any change of sleep or
  stress (an hour, a miss, a notification, the 04:00 lock) starts or ends it, not
  only the hourly tick. `is_psychotic()` reads the bars live; a load emits no
  `value_changed`, so the composition can call `refresh_psychosis()` to emit the
  edge it missed.

## State modifiers

`StateModifiers` (`state_modifiers.gd`) is the single source of what the state
does to vibecoding and El Aserrador
([19_state_modifiers.md](../../../docs/design/requirements/19_state_modifiers.md),
sections 2 and 3). One const table holds one row per threshold and effect; rows
that share a slot replace each other and the slots multiply (work, zone, sweep)
or add (phrase seconds). `get_state_modifiers()` evaluates it for the current
bars, buff and psychosis.

| State | Work per hit | Zone | Sweep | Seconds per phrase |
|---|---|---|---|---|
| Dopamine `>= 0.75` | `x1.20` | | | `+0.5` |
| Dopamine `< 0.25` | | | | `-1` |
| Stress `>= 0.70` / `>= 0.90` | | `x0.85` / `x0.70` | | `0` / `-1` |
| Sleep `>= 0.70` / `>= 0.90` | | `x0.90` / `x0.85` | | `0` / `-1` |
| Psychosis | | as above, plus a decoy zone | | `-2`, replaces the sleep `-1` |
| Buff | `x2.0` | whole bar (floor `1.0`), stress and sleep rows ignored, no decoy | `x1.3` (slower) | `+3` |

The zone floor is `0.05` (BAL-D2; the ramp holds its own 12 % floor before these rows apply), or `1.0` (the whole bar) during the buff, and the zone never exceeds
the bar. A phrase never lasts less than `3` seconds: `apply_phrase_seconds()`
floors the total of the base, the communication bonus and the state delta.

## Vaper, shower and dopamine resistance

- `use_vaper(level)` reads the approved `VaperTierData` resources from
  `game/content/balance/leisure/vapers/`: levels 1, 2 and 3 add `15`, `25` and
  `40` points of dopamine.
- Each source keeps its own `DopamineResistance` counter (OQ-29). Every
  consecutive use gives 20 % less than the previous one, with a floor of 20 % of
  the base gain. Sleeping resets every counter.
- `shower()` fills rumination, which activates the buff; the bar stays full. A second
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
| `get_state_modifiers() -> StateModifiers` | Fresh snapshot | Effects of the bars, buff and psychosis on vibecoding and El Aserrador. |
| `use_vaper(level) -> float` | Dopamine gain before clamping | Levels 1-3 give `0.15`, `0.25`, `0.40`; resistance applies. |
| `shower() -> bool` | `true` when it started the buff | A second shower during the buff returns `false` and changes nothing. |
| `get_consecutive_uses(source) -> int` | `int` | Uses recorded for a dopamine source since the last sleep. |
| `is_psychotic() -> bool` | `bool` | Sleep and stress both at or above `0.90`, read live. |
| `refresh_psychosis() -> void` | — | Emits a missed psychosis edge; bar changes call it already. |

## Signals

| Signal | Meaning |
|---|---|
| `buff_activated` | Rumination filled and the buff started. |
| `buff_ended` | The 30 real seconds elapsed. |
| `psychosis_started` | Sleep and stress both reached `0.90`. Fires inside `VitalsState.value_changed`: defer bar changes. |
| `psychosis_ended` | Sleep or stress fell below `0.90`. |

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
godot --headless --path . -s res://game/gameplay/wellbeing/tests/test_state_modifiers.gd
```
