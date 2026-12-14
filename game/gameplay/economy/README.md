# Economy (R2)

Authoritative money state for one save game. Implements issue
[#115](https://github.com/Cruz1122/vibeliving/issues/115).

One `EconomyState` instance represents exactly one save. There is no autoload and
no second wallet: contracts, shops, tool subscriptions and payroll all write
through the same balance. The module owns the arithmetic and the duplicate
protection; it does not know about shops or contract prices. It only learns the
day number, through `begin_day()`, to forget old movement ids.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `get_balance() -> int` | current balance in lucas | May be negative. A new game starts at `-80`. |
| `credit(amount: int, id: StringName) -> bool` | `true` when the credit applied | Requires `amount > 0` and a non-empty id. |
| `try_purchase(price: int, id: StringName) -> bool` | `true` when the balance covered the price | Rejects the purchase, without recording the id, when `balance < price`. |
| `charge_obligation(amount: int, id: StringName) -> bool` | `true` when the charge applied | Always charges, even when the balance ends negative. |
| `begin_day(day: int) -> void` | | `SessionFlow` calls it first on every clock day change. Today's ids become yesterday's and older ids are dropped. A replayed or past day does nothing. |

`STARTING_BALANCE` is exported as the new-game debt (`-80`). The constructor
accepts another starting balance; callers use the default for a new game.

## Save section (#207)

`EconomyState` is a `SaveService` provider (`docs/contracts/core_save.md`).

| Method | Notes |
|---|---|
| `to_save() -> Dictionary` | `{"balance": int, "applied_ids": Array[StringName], "previous_ids": Array[StringName], "day": int}`: today's ids in the order they were applied, yesterday's ids, and the day of the last `begin_day()` (`-1` before the first). No side effects. |
| `from_save(data: Dictionary) -> bool` | Replaces the balance, the ids and the day. `previous_ids` and `day` are optional: a VibeLiving 1.0 section holds only `balance` and `applied_ids`, and its ids count as applied today. Rejects, changing nothing, a section with other keys, a non-int balance, a day below `-1`, ids that are not distinct non-empty `StringName`s, or an id in both lists. Emits nothing. |

Saving the applied ids is what keeps a load from paying or charging twice
(SAV-010): after a load, a replayed id is still rejected.

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `balance_changed(balance)` | The new balance. | Emitted only after the balance actually changes. Rejected calls never emit. |

## Rules

1. Every movement carries a caller-owned `id`.
2. Replaying an `id` applied today or yesterday is rejected: within that window
   one id moves money at most once, in one direction. The id namespace is shared
   by credits, purchases and obligations. Older ids are forgotten, so the saved
   set stays bounded over a long run (A07-008). An id that must stay unique for
   the whole run carries a serial number or a day (`inventory_buy:<n>`,
   `company_payroll_<day>`), or the module that owns it guards it with its own
   state (a delivered contract, a reached stage, a removed pay box).
3. Only successful movements record their id. A purchase rejected for lack of
   funds keeps its id free, so the same purchase can succeed later.
4. `try_purchase` never allows the balance to go below zero; `credit` and
   `charge_obligation` are the only writers of the balance, besides `from_save`
   restoring it on a load.
5. There is no interest, no bankruptcy and no game over for debt.
6. Non-positive amounts and empty ids are rejected with a warning.
7. Instances are independent: no static mutable state.

## Pending

- Balance display, shop prices and payroll amounts belong to R4/R5 and to their
  own cards (#137, #119).

## Tests

```bash
godot --headless --path . -s res://game/gameplay/economy/tests/test_economy_state.gd
godot --headless --path . -s res://game/gameplay/economy/tests/test_economy_save.gd
```

The script covers the accepted path and the failure paths: invalid amounts,
empty ids, replayed ids, purchases without funds, retries after income, shared
ids across movements, twenty days of debt without interest, and instance
independence. The save script covers the round trip, a load that repeats no
movement, idempotent loads, malformed sections and a real `SaveService` file.
`tools/validate_godot.py` also runs both.
