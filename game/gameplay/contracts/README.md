# Contracts (R2)

Contract lifecycle for one save game. Implements issue
[#116](https://github.com/Cruz1122/vibeliving/issues/116); client esteem and
quality-based payment (#123) and daily offers (#165) extend this module.

One `ContractsState` instance represents exactly one save. There is no autoload.
The module owns the contract records, the work arithmetic and the money hand-off;
it does not draw the contract view, read input, own the clock or the client
catalog. The current day arrives as a parameter and client data is injected per
contract.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `add_offer(definition) -> bool` | `true` when the offer was registered | Rejects duplicate ids and incomplete definitions. |
| `accept(contract_id, current_day) -> bool` | `true` when the offer became active | Fixes `deadline_day = current_day + deadline_days`. |
| `add_work(contract_id, units) -> float` | units actually applied | Caps at the missing work and moves the contract to ready. |
| `apply_quality_delta(contract_id, delta) -> bool` | `true` when quality changed | Active or ready only, clamped to 0..100. |
| `deliver(contract_id, economy) -> bool` | `true` when the price was credited | Ready or late only; the movement id is derived from the contract id. |
| `advance_day(current_day) -> int` | contracts flipped to late | The deadline day itself is still on time. |
| `cancel(contract_id) -> bool` | `true` when cancelled | Offer, active or ready only. |
| `mark_lost(contract_id) -> bool` | `true` when lost | Active, ready or late only. |
| `create_view(contract_id) -> Object` | per-contract collaborator view | Exposes the four methods the vibecoding session (#117) requires. |

Read-only helpers: `get_status`, `is_ready`, `get_work_required`, `get_work_done`,
`get_remaining_work`, `get_quality`, `get_quality_expected`, `get_agreed_price`,
`get_client_id`, `get_client_esteem`, `get_accepted_day`, `get_deadline_day`,
`get_contract`, `get_contract_ids`, `get_ids_with_status`, `has_contract`.

## Contract definition

`add_offer` expects a dictionary; the values come from the contract catalog
(#145, stubbed until it lands):

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | `StringName` | yes | Unique per save. |
| `client_id` | `StringName` | yes | Non-empty. |
| `work_required` | `float` | yes | Positive. |
| `agreed_price` | `int` | yes | Positive; paid on delivery. |
| `deadline_days` | `int` | yes | At least 1. |
| `quality_expected` | `float` | no | 0..100, defaults to `starting_quality`. |
| `client_esteem` | `float` | no | 0..100, defaults to `default_client_esteem`. |

Config keys (all optional): `sawing_unlock_day` (default 3), `starting_quality`
(default 80), `default_client_esteem` (default 50).

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `contract_status_changed` | `contract_id`, `status` | Every accepted status change. |
| `work_added` | `contract_id`, `applied`, `remaining` | After work is applied. |
| `quality_changed` | `contract_id`, `quality` | After an accepted quality delta. |
| `meeting_requested` | `contract_id` | Accepting from `sawing_unlock_day` on. |
| `delivered` | `contract_id`, `payout` | After the economy credited the price. |

## Rules

1. States: offer, active, ready, late, delivered, cancelled, lost. Transitions
   outside the ones above are rejected without emitting.
2. Quality starts at `starting_quality` and is independent of progress: 100 % work
   with quality below 50 is a valid ready contract.
3. `add_work` never exceeds `work_required`; reaching it moves the contract to
   ready.
4. A deadline is absolute: accepted on day `D` with `deadline_days = N` it stays on
   time through day `D + N` and flips to late afterwards.
5. Delivery pays once. The movement id `contract_delivery:<contract_id>` is
   deterministic, and the delivered status blocks a second call.
6. Accepting opens a meeting only from `sawing_unlock_day` on. The intro contract
   accepted on day 1 opens none.
7. Instances are independent: no static mutable state.

## Pending

- Client esteem per client, payout by quality and late/cancel costs: #123.
- Offers by esteem, client of the day and reputation: #165.
- Persistence: #207.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/contracts/tests/test_contracts_state.gd
```

The script covers the full intro loop (offer → active → ready → delivered, balance
−80 → 120), double delivery, the work cap, 100 % work with low quality, deadline
flips, late delivery, the meeting unlock day, invalid transitions, cancel/lost and
the collaborator view. `tools/validate_godot.py` also runs it.
