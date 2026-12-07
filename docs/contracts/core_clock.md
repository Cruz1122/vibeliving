# Module contract: core_clock

- Status: **proposed**
- Implementation owner: **R1 (`@Cruz1122`), `game/core/clock/`**
- Known consumers: **R1 composition in `game/app/` (#110) and the save module (#111). R2 (`@joseDanielRestrepoOrozco`) for subscriptions (#118), employees (#119), the ending countdown (#120), well-being rates (#122), and leisure (#160). R3 (`@juanDiegoR63`) for the day and night cycle (#132). R4 (`@GuzGuz0208`) for the phone status time. R1 connects every consumer.**
- Technical approval: **R1 (`@Cruz1122`) + R2 (`@joseDanielRestrepoOrozco`). R5 (`@altamayo02`) signs the provisional values.**
- Design reference: **requirements TIM-001, TIM-002, TIM-004, TIM-005, TIM-006, TIM-007, and TIM-009, and the resolution OQ-33, in `docs/design/requirements/`. The catalog lands with #108.**
- Issue: [#109](https://github.com/Cruz1122/vibeliving/issues/109) (`R1-14`)

## Single responsibility

`GameClock` owns the game time: the day number, the hour, and the minute. It advances the hour, freezes at 04:00, and starts the next day when the player sleeps. Every time-based system reads the same instance.

A game day is the waking span from 08:00 to 04:00. The player never plays the hours between 04:00 and 08:00, so the clock skips them.

**Out of scope:**

- The reaction to a day change: payroll, subscriptions, rest, opportunities, and meetings. Each consumer owns its reaction.
- The save file, its format and the moment of the save. The clock only hands its state to `SaveService` and takes it back ([`core_save.md`](core_save.md), #111).
- The sky and the lighting (#132).
- The pause menu and the `pause` input action. The clock only obeys the tree pause.
- The value of the leisure multiplier (#160). The clock only applies `time_scale`.

## Inputs

| Name | Type | Owner | Required | Description |
|---|---|---|---|---|
| `time_scale` | `float` property, default `1.0` | R2 through R1 | Optional | Multiplier applied to real time. Leisure raises it from 1.0 to 2.5. `0.0` holds the hour. |
| `sleep() -> void` | Method | R1 | Required to leave the lock | Ends the current day at any hour. The clock reads 08:00 of the next day. |
| `begin_day(day: int) -> bool` | Method | R1 | Optional | Starts `day` at 08:00 only when `day` is the current day plus one. Returns `true` when the clock changed. `sleep()` calls `begin_day(get_day() + 1)`. |
| `advance(real_seconds: float) -> void` | Method | The clock itself in `_process`, and tests | Optional | Moves the clock by `real_seconds * time_scale`. A test uses it to simulate time without waiting. |
| `SceneTree.paused` | Engine state | R1 | Optional | While the tree is paused, `_process` does not run and the hour does not advance. |

The values below are constants of `game_clock.gd`. They are provisional until R5 signs OQ-33.

| Constant | Value | Meaning |
|---|---|---|
| `WAKE_HOUR` | `8` | Hour at which every day starts. |
| `LOCK_HOUR` | `4` | Hour at which the clock freezes. |
| `REAL_SECONDS_PER_GAME_HOUR` | `30.0` | Real seconds per game hour at `time_scale` 1.0. A full day lasts 600 real seconds. |

A save stores the progress of the day in these units. Changing any of the three values changes what a saved progress means, so the same change bumps `SaveService.SAVE_VERSION`.

## Outputs, events, and signals

```gdscript
signal hour_changed(hour: int)
signal day_changed(day: int)
signal day_locked
```

| Signal | Emission condition | Ordering guarantee |
|---|---|---|
| `hour_changed(hour: int)` | Once for each game hour that elapses. `hour` is the wall-clock hour from 0 to 23, so the hours of a full day are 9 to 23 and then 0 to 4. A full day emits 20 signals. Waking up at 08:00 emits none, so one signal is always one elapsed hour. | In chronological order. A step that crosses several hours emits one signal per hour. |
| `day_changed(day: int)` | Once when `sleep()` or `begin_day(day)` starts a new day. `day` is the number of the day that begins. The clock already reads 08:00. | Never twice for the same day. |
| `day_locked` | Once when the clock reaches 04:00. | Right after `hour_changed(4)`. |

The clock updates its state before each emission. Inside a handler, the read methods already return the hour or the day that the signal carries. Emission is synchronous.

The clock emits nothing when it is created. A consumer reads the initial state with the methods below. A consumer that shows the hour also reads it again on `day_changed`, because the jump to 08:00 emits no `hour_changed`.

| Read method | Returns |
|---|---|
| `get_day() -> int` | Day number. The first day is `1`. |
| `get_hour() -> int` | Wall-clock hour from 0 to 23. |
| `get_minute() -> int` | Minute from 0 to 59. |
| `get_hour_float() -> float` | Continuous wall-clock hour in `[0.0, 24.0)`, e.g. `8.5` at 08:30. The sky and sun animate from this reading; the integer getters stay the HUD reading. |
| `is_locked() -> bool` | `true` from 04:00 until the next `sleep()`. |

### Save provider

`GameClock` follows the provider protocol of [`core_save.md`](core_save.md). R1 registers it under the section `clock`.

| Method | Returns | Behavior |
|---|---|---|
| `to_save() -> Dictionary` | `{"day": int, "elapsed": float}` | `day` is the day number. `elapsed` is the progress of the day: real seconds at `time_scale` 1.0 since 08:00, from `0.0` to `600.0`. The hour, the minute and the 04:00 lock derive from it, so the save keeps them exact. No side effects. |
| `from_save(data: Dictionary) -> bool` | `true` when applied | Sets the day and the progress that `to_save()` returned. Emits no signal. Returns `false` and changes nothing for invalid data. |

A restore is not a day change. It emits no `day_changed`, no `hour_changed` and no `day_locked`, also when it restores a locked clock, so no consumer processes a day or an hour twice. After `SaveService.load_game()` returns `OK`, R1 tells every consumer that shows or caches the time to read the clock again (#209).

`time_scale` is not saved. The module that sets it owns its value.

## Invariants

1. One `GameClock` instance holds the game time. It keeps no static or global state, so two instances never influence each other.
2. The hour stays inside the waking span from 08:00 to 04:00.
3. No `time_scale` and no step size moves the clock past 04:00.
4. A locked clock does not advance and emits no signal. Only `sleep()` or `begin_day()` unlocks it.
5. The day number only grows, one day at a time. The only exception is `from_save()`, which sets any saved day, also an earlier one: the save puts the previous reading back when a load is undone.
6. A day change is idempotent. `begin_day(day)` with the current day or a past day changes nothing and emits nothing.
7. `sleep()` is a new day change on every call. The caller sends one `sleep()` for each time the player sleeps.
8. `from_save()` emits no signal, and `begin_day()` with the restored day changes nothing. Loading a save never repeats a day change.

## Allowed dependencies

`GameClock` depends only on the Godot `Node` API. It references no other module and no SceneTree path.

Consumers receive the instance from R1. No consumer looks up the clock by a node path. The clock is not an autoload (ADR-0001).

## Lifecycle

1. **Creation.** R1 creates one `GameClock` per game session and adds it to the tree under `game/app/`. A new clock reads day 1 at 08:00.
2. **Injection.** R1 connects the signals to each consumer and passes the instance to the modules that set `time_scale`.
3. **Use.** Inside the tree, the clock advances in `_process`. The clock sets `process_mode` to `PROCESS_MODE_PAUSABLE`, so a paused tree stops it. Outside the tree, the clock advances only through `advance()`.
4. **Release.** R1 frees the node. A new game uses a new instance.
5. **Save and restore.** R1 registers the clock in `SaveService`. Each `day_changed(day)` saves the game once every listener has processed the day (see `core_save.md`). `SaveService.load_game()` calls `from_save()` on a new clock before the game starts.

## Errors and failures

| Input | Behavior |
|---|---|
| `time_scale` set to a negative value, `NAN`, or `INF` | `push_warning`. The previous value stays. |
| `advance()` with a negative value, `NAN`, or `INF` | `push_warning`. The clock does not change. |
| `advance()` on a locked clock | No change, no warning. |
| `begin_day(day)` with the current day or a past day | Returns `false`. No change, no warning. This is the replay of a day change. |
| `begin_day(day)` that skips a day | `push_warning` and returns `false`. Skipping a day would skip its payroll and renewals. |
| A handler of `hour_changed` calls `sleep()` | The new day begins. The clock drops the hours that were left in the step of the old day. |
| `from_save()` without an `int` day of 1 or more, or without a `float` progress from `0.0` to `600.0` | `push_warning` and returns `false`. The clock does not change and emits nothing. |

A consumer treats `day_changed(day)` as the only trigger for its day change. A consumer that applies money or state stores the last day that it processed, so that a replay after a load applies nothing twice.

## Acceptance tests

`game/core/clock/tests/test_game_clock.gd` covers every item. `python3 tools/validate_godot.py` runs it.

- [x] Normal case. 600 simulated seconds move the clock from 08:00 to 04:00, and one game hour lasts 30 real seconds.
- [x] Edge case. At 04:00 the clock emits `day_locked` once and stops, also at `time_scale` 2.5.
- [x] Edge case. Repeating the same day change has the effect of one.
- [x] Edge case. The hour does not advance while the tree is paused.
- [x] The module can be reused without the main scene. The test creates the clock with no other node.
- [x] The signals that `game_clock.gd` declares match this document.
- [x] A saved reading restores the day, the hour, the minute and the 04:00 lock on a new clock, with no signal.
- [x] After a restore, replaying the day change of the restored day changes nothing.
- [x] Invalid saved state is rejected and leaves the clock untouched.
- [x] With the real `SaveService`: sleeping writes the save, a new session loads it, and loading emits no clock signal (`tests/integration/test_game_session_autosave.gd`).
- [ ] Compatible with current consumers. No consumer exists yet. #110 connects the first ones.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-28 | Initial contract for `GameClock`. | Closes #109 | Pending R2 |
| 2026-11-28 | `GameClock` becomes a save provider: `to_save()` and `from_save()`, a restore that emits no signal, and the restore exception of invariant 5. | #206 (#111) | Pending R2 |
| 2026-12-07 | Align the leisure `time_scale` range with the OQ-32 revision (#152): 1.0 to 2.5. | #277 | R1 |
