# Economy (R2)

Authoritative money state for one save game. Implements issue
[#115](https://github.com/Cruz1122/vibeliving/issues/115).

One `EconomyState` instance represents exactly one save. There is no autoload and
no second wallet: contracts, shops, tool subscriptions and payroll all write
through the same balance. The module owns the arithmetic and the duplicate
protection; it does not know about days, shops or contract prices.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `get_balance() -> int` | current balance in lucas | May be negative. A new game starts at `-80`. |
| `credit(amount: int, id: StringName) -> bool` | `true` when the credit applied | Requires `amount > 0` and a non-empty id. |
| `try_purchase(price: int, id: StringName) -> bool` | `true` when the balance covered the price | Rejects the purchase, without recording the id, when `balance < price`. |
| `charge_obligation(amount: int, id: StringName) -> bool` | `true` when the charge applied | Always charges, even when the balance ends negative. |

`STARTING_BALANCE` is exported as the new-game debt (`-80`). The constructor
accepts another starting balance; callers use the default for a new game.

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `balance_changed(balance)` | The new balance. | Emitted only after the balance actually changes. Rejected calls never emit. |

## Rules

1. Every movement carries a caller-owned `id`.
2. Replaying an applied `id` is rejected: one id moves money at most once, in one
   direction. The id namespace is shared by credits, purchases and obligations.
3. Only successful movements record their id. A purchase rejected for lack of
   funds keeps its id free, so the same purchase can succeed later.
4. `try_purchase` never allows the balance to go below zero; `credit` and
   `charge_obligation` are the only writers of the balance.
5. There is no interest, no bankruptcy and no game over for debt.
6. Non-positive amounts and empty ids are rejected with a warning.
7. Instances are independent: no static mutable state.

## Pending

- Persistence of the applied-id list: part of the save work in #207, not this card.
- Balance display, shop prices and payroll amounts belong to R4/R5 and to their
  own cards (#137, #119).

## Tests

```bash
godot --headless --path . -s res://game/gameplay/economy/tests/test_economy_state.gd
```

The script covers the accepted path and the failure paths: invalid amounts,
empty ids, replayed ids, purchases without funds, retries after income, shared
ids across movements, twenty days of debt without interest, and instance
independence. `tools/validate_godot.py` also runs it.
