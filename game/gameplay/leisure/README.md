# Leisure (R2)

ScrollTok and WasteStation sessions for one worker (#160, TIM-008, WEL-017).
The module owns the session state, the clock multiplier and the dopamine
payout. It receives the clock and the vitals that the composition layer owns; it
does not use autoloads, absolute node paths or `OS.sleep`.

## Session rules

| Source | Time multiplier | Dopamine per 30 real seconds |
|---|---|---|
| ScrollTok | ramps smoothly from `x1` to `x2.5` over `75` real seconds | `+15` times the phone factor |
| WasteStation | fixed `x4` | `+20` |

LeisureState is the only owner of the ScrollTok curve (BUG-D8): `SessionFlow`
starts a `scrolltok` session when the feed opens, ticks it every frame and stops
it when the feed closes. The legacy `WellbeingCycle.scrolltok_tick` is deleted.
The clock never leaves `x1`-`x2.5`, immersed or not: the immersion focus is
visual only (BAL-D7).

Phone factors come from the approved `PhoneTierData` resources in
`game/content/balance/leisure/phones/`: level 1 is `1.0`, level 2 is `1.5` and
level 3 is `2.0`. The phone factor only changes ScrollTok dopamine.

Each 30-second pulse is one use of the source for the OQ-29 resistance (`x0.8` per
consecutive pulse, floor `x0.2` of the base gain), also for ScrollTok. The counter
spans sessions of the same day. Sleeping resets the counters and ends the session.

## Deadlines and 04:00

The module never calls `GameClock.advance()` and never edits the clock. It only
raises the public `time_scale`, so the clock keeps emitting `hour_changed` once
per game hour. A contract deadline that falls inside an accelerated session is
therefore still observed at its scheduled hour; nothing is skipped.

`day_locked` stops the session and restores `time_scale` to `1.0`. A locked
clock rejects a new session. `day_changed` also stops the session and resets the
dopamine resistance, because sleeping is the only way to start the next day.

The module has no save section (#207). The autosave runs after that day change,
so the session and the resistance counters are always empty when the game saves.
The phone level comes from the phone in the inventory: composition sets it with
`set_phone_level()`.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `_init(clock: GameClock, vitals: VitalsState, phone_level = 1)` | — | Injects the clock, the dopamine destination and the phone tier. |
| `start(source) -> bool` | `bool` | Unknown source, active session or a locked clock return `false`. |
| `stop() -> bool` | `bool` | Restores `time_scale` to `1.0`; `false` when inactive. |
| `tick(real_seconds) -> void` | — | Advances the session accumulator, multiplier and dopamine pulses. |
| `is_active() -> bool` | `bool` | Session state. |
| `get_source() -> StringName` | `StringName` | Active source or `&""`. |
| `get_elapsed_seconds() -> float` | `float` | Real seconds accumulated in the session. |
| `get_time_scale() -> float` | `float` | Multiplier the session applied. |
| `get_dopamine_awarded() -> float` | `float` | Requested dopamine of the current session. |
| `set_phone_level(level) -> bool` | `bool` | Unknown levels keep the previous tier. |
| `get_phone_level() -> int` | `int` | Current tier. |
| `get_phone_factor() -> float` | `float` | Current ScrollTok dopamine factor. |

## Signals

| Signal | Meaning |
|---|---|
| `session_started(source)` | A valid session opened. |
| `session_stopped(source)` | A session closed by `stop()` or by the clock. |
| `time_scale_changed(scale)` | The multiplier applied to the clock changed. |

## Tests

```bash
godot --headless --path . -s res://game/gameplay/leisure/tests/test_leisure_state.gd
```
