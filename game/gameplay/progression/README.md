# Progression (R2)

Company stage and the hidden Enterprise ending countdown for one save game.
Implements issue [#120](https://github.com/Cruz1122/vibeliving/issues/120)
(PRG-014 to PRG-022, TIM-012, SAV-008).

`CompanyProgression` is a `RefCounted` created by `game/app/` with the save's
`EconomyState`. It is not an autoload and keeps no static state.

## Public API

| Member | Returns | Notes |
|---|---|---|
| `_init(economy: EconomyState)` | | The one account that pays the fees. |
| `get_stage() -> StringName` | `&"freelancer"`, `&"startup"` or `&"enterprise"` | A new game is Freelancer. |
| `has_reached(stage: StringName) -> bool` | `true` when `stage` or a later one is owned | Door state of each building (PRG-019). Unknown stages return `false`. |
| `get_next_stage() -> StringName` | The stage the next promotion buys | `&""` in Enterprise. |
| `get_promotion_fee(stage: StringName) -> int` | 5,000 for Startup, 100,000 for Enterprise | 0 for any other stage. For the door text (PRG-015). |
| `try_promote(target_stage: StringName, day: int) -> bool` | `true` when the stage was bought | See rules 1 to 4. |
| `advance_day(day: int) -> void` | | Call from `GameClock.day_changed(day)`. |
| `get_enterprise_day() -> int` | Day Enterprise was first reached, or `NO_DAY` | Saved. Read-only; the missions goal counts the days held. |
| `is_ending_triggered() -> bool` | `true` once the ending fired | Saved. Not the finished flag: see the wiring notes. |
| `to_save() -> Dictionary` | `{"stage": StringName, "enterprise_day": int, "ending_triggered": bool}` | Save provider (`docs/contracts/core_save.md`). No side effects. |
| `from_save(data: Dictionary) -> bool` | `true` when applied | Quiet restore. See rule 7. |

Constants: `STAGE_FREELANCER`, `STAGE_STARTUP`, `STAGE_ENTERPRISE`, `STAGES`,
`STAGE_FEES`, `ENDING_DELAY_DAYS` (14), `NO_DAY` (-1).

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `ending_triggered` | None | Emitted once per save, inside the `advance_day()` that completes 14 days after the Enterprise purchase. No payload, so no listener learns the remaining days (PRG-022). |

## Rules

1. Only the next stage can be bought: Freelancer to Startup, then Startup to
   Enterprise. Skipping, repeating or lowering a stage is rejected and charges
   nothing.
2. Paying the fixed fee is the only condition (PRG-014). The fee goes through
   `EconomyState.try_purchase(fee, &"progression_stage_<stage>")`, so 4,999 lucas
   are rejected and 5,000 lucas leave the balance at 0 (PRG-017).
3. The stage itself guards against a second charge. Repeated door input and a
   door press after a load are rejected before the economy is called, even
   though the economy's applied ids are not saved yet.
4. Debt never lowers the stage and never closes a bought building (PRG-018).
5. The day of the Enterprise purchase is the milestone. It is written once and
   never moves (PRG-020, SAV-008).
6. `advance_day(day)` fires the ending when `day - milestone >= 14`: buying
   Enterprise on day 10 fires it on the day change to day 24. The balance,
   contracts and staff are ignored (PRG-021). The flag is set before the signal
   is emitted, and a fired ending never fires again (TIM-012).
7. `from_save()` replaces the state, charges nothing and emits nothing. It
   rejects, without changes, any data that `to_save()` could not produce: an
   unknown stage, wrong types, a milestone that does not match the stage, or a
   fired ending before Enterprise. A reload on the ending day therefore never
   fires the ending twice.

## Wiring for `game/app/` (#112)

```gdscript
var progression := CompanyProgression.new(economy)
session.save_service.register_provider(&"progression", progression)
session.clock.day_changed.connect(progression.advance_day)
progression.ending_triggered.connect(_on_ending_triggered)  # cinematic, #139

func _on_door(stage: StringName) -> void:  # interaction_requested(&"door_startup")
	if progression.has_reached(stage) or progression.try_promote(stage, session.clock.get_day()):
		_open_building(stage)
	else:
		_show_missing(progression.get_promotion_fee(stage))
```

Two notes on the ending:

- `SaveService` reads `finished_source` on every save, and the autosave of the
  ending day runs right after `ending_triggered`. Pass an app flag that turns
  true when the credits end, not `is_ending_triggered`, or that autosave marks
  the run finished before the cinematic plays.
- A save that loads with `is_ending_triggered()` true never finished its
  credits (a finished save cannot be loaded). The app plays the ending again
  after such a load; `advance_day` will not emit it a second time.

## Limitations

- The milestone stores the day, not the hour. SAV-008 also mentions the hour,
  but only the day drives the trigger (TIM-012).
- The milestone is the purchase day. The purchase is the first moment the
  Enterprise interior can be entered (PRG-019).
- No `docs/contracts/` page yet: this README is the contract until R1 adds one.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/progression/tests/test_company_progression.gd
```

The script uses a real `EconomyState` and round-trips saves through
`var_to_bytes`, the encoding `SaveService` uses. `tools/validate_godot.py` also
runs it.
