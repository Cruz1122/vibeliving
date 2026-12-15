# Contracts (R2)

Contract lifecycle for one save game. Implements issues
[#116](https://github.com/Cruz1122/vibeliving/issues/116),
[#123](https://github.com/Cruz1122/vibeliving/issues/123),
[#165](https://github.com/Cruz1122/vibeliving/issues/165) and
[#163](https://github.com/Cruz1122/vibeliving/issues/163).

One `ContractsState` instance represents exactly one save. There is no autoload.
The module owns the contract records, the work arithmetic, the money hand-off and
the client esteem that decides payouts and offers; it does not draw the contract
view, read input, own the clock or the client catalog. The current day arrives as
a parameter and client data is injected per contract.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `add_offer(definition) -> bool` | `true` when the offer was registered | Rejects duplicate ids and incomplete definitions. |
| `accept(contract_id, current_day) -> bool` | `true` when the offer became active | Fixes the deadline: the end of the workday (04:00) of day `current_day + deadline_days`, stored as `deadline_hour` with `deadline_day` derived from it. |
| `add_work(contract_id, units) -> float` | units actually applied | Caps at the missing work and moves the contract to ready. |
| `apply_quality_delta(contract_id, delta) -> bool` | `true` when quality changed | Active or ready only, clamped to 0..100. |
| `apply_negotiated_change(contract_id, condition, delta) -> bool` | `true` when accepted | Active, ready or late. `condition`: `price` (lucas), `deadline` (hours: moves the deadline by exactly that many game hours, never earlier than one day after the acceptance), `work_units` or `quality`. Added work on a ready contract reopens it as active. |
| `deliver(contract_id, economy) -> bool` | `true` when the price was credited | Only when `can_deliver` holds; pays by quality and lateness and updates esteem. |
| `deliver_recovered(contract_id, economy, outcome) -> bool` | `true` when the outcome was applied | A late contract with no work left, resolved by a recovery meeting (CON-021, OQ-10). `perfect`: on-time payout and esteem. `partial`: full agreed price, esteem `esteem_late_penalty` (-8). `failed`: lost, pays 0, esteem `esteem_recovery_fail_penalty` (-15). "Full agreed price" is the price at settlement: the recovery meeting applies its phrase deltas first (a price phrase changes the price, a quality phrase changes the on-time grade of a perfect recovery), so a missed price phrase can pay a partial recovery below the price first agreed. |
| `can_deliver(contract_id) -> bool` | `true` when deliverable | Ready or late, with no work left. |
| `advance_day(current_day) -> int` | contracts flipped to late | Judged from the start of the day; the deadline day itself is still on time. |
| `advance_hour(day, hour) -> int` | contracts flipped to late | Active or ready contracts whose deadline hour the clock passed. `hour` is the 0-23 clock hour; the deadline hour itself is still on time. |
| `get_deadline_hour(contract_id) -> int` | absolute game hour, -1 without a deadline | Hours count from 08:00 of day 1: day `D` starts at hour `(D - 1) * 24` and its workday ends at `(D - 1) * 24 + 20`. |
| `get_hours_until_deadline(contract_id, day, hour) -> int` | hours left, negative when passed | 0 for a contract with no deadline. |
| `decline_offer(contract_id) -> bool` | `true` when declined | Offer only; closes it as cancelled with `esteem_decline_delta` (free, BUG-D3). |
| `cancel(contract_id) -> bool` | `true` when cancelled | Active, ready or late; costs `esteem_cancel_penalty`. A contract in negotiation is cancelled with no esteem change (the session also drops its appointment). An offer is routed to `decline_offer`. |
| `mark_lost(contract_id) -> bool` | `true` when lost | Negotiation, active, ready or late. A negotiation lost at its meeting keeps its accepted day and has no deadline. |
| `create_view(contract_id) -> Object` | per-contract collaborator view | Exposes the four methods the vibecoding session (#117) requires. |
| `get_clients() -> ClientRelations` | client esteem registry | Shared by offers and consumers. |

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
| `quality_expected` | `float` | no | 0..100, defaults to `default_quality_expected`. |
| `client_esteem` | `float` | no | 0..100, defaults to `default_client_esteem`. |

The shipped payout, quality and esteem values live in `ContractRulesData` (`game/content/balance/contract_rules.tres`, ECO-018); `SessionContent.contract_rules_config()` hands them to the constructor, so editing the `.tres` needs no code edit. The defaults below equal the shipped values.

Config keys (all optional): `sawing_unlock_day` (default 3), `starting_quality`
(default 100), `default_quality_expected` (80), `default_client_esteem` (default 50), `late_payout_ratio` (0.6),
`poor_quality_payout_ratio` (0.5), `graded_payout_floor_ratio` (0.7),
`quality_tolerance` (25), `esteem_reward` (8),
`esteem_minor_penalty` (-3), `esteem_major_penalty` (-10),
`esteem_late_penalty` (-8), `esteem_recovery_fail_penalty` (-15), `esteem_cancel_penalty` (-12), `esteem_decline_delta` (0).

## Client esteem (#123)

`ClientRelations` owns one esteem value per client, 0..100, starting at 50. Any
consumer can reach it through `get_clients()`.

| Situation | Payout | Esteem |
|---|---|---|
| On time, quality >= expected | 100 % | +8 |
| On time, quality up to 25 below expected | linear from 100 % (at expected) to 70 % (25 below) | -3 |
| On time, quality more than 25 below expected | 50 % | -10 |
| Late (with or without quality) | 60 % | -8 |
| Cancelled after accepting | 0 | -12 |
| Offer declined | 0 | 0 |

A client below esteem 20 cannot offer and recovers 2 points per day. A later good
delivery raises a damaged relationship again. Payouts round half up.

Contacts (OQ-08, T-511): `ClientRelations.is_contact(client_id, delivered_contracts)` is
true at `contact_esteem` (50) or more with `contact_deliveries` (1) delivered contracts.
The deliveries come from `ContractsState.get_delivered_count(client_id)` (contract
records are never pruned), so the esteem save section keeps its v1.0.0 shape.

## Offers (#165)

`OfferBoard` publishes the daily contract offers. It needs the client catalog
(#193, stubbed until it lands), the `ClientRelations` registry and an optional
config:

```gdscript
var board := OfferBoard.new(clients, contracts.get_clients(), {})
board.roll_day(day, active_projects, seed)
```

| Method | Returns | Notes |
|---|---|---|
| `roll_day(day, active_projects = 0, seed = 0) -> Array` | published offers | 3 per day in Freelancer and Startup, 4 in Enterprise. Active projects never block an offer. Repeated rolls on the same day advance the per-day offer index so generated ids remain unique. |
| `get_offers_per_day(stage = &"") -> int` | configured daily offer count | Reads `offers_per_day` from board config (defaults to current stage). |
| `set_stage(stage) -> bool` | accepted | `freelancer`, `startup` or `enterprise`. |
| `is_fame_active() -> bool` | fame flag | On only in Enterprise. |
| `get_client_of_day() -> Dictionary` | the waiting client | At most one per day, 09:00 to 17:00. Kept in the shared `OfferLedger`, so a new board (stage change) and a reload still know it. |
| `ensure_client_of_day(day, seed = 0) -> Dictionary` | today's client, or `{}` | Publishes the day's client without rolling offers (T-526, CON-007): a full board skips `roll_day`, and the street client does not depend on a free slot. `OfferSupply.publish` calls it from `first_board_day`. A second roll the same day keeps the client and does not emit `client_of_day_changed` again. |
| `get_reputation() -> float` | average esteem | Display only. |
| `get_clients() -> Array` | client catalog copy | Each client has identity, catalog, conditions, availability and esteem. |
| `answer_outreach(client_id, day, seed = 0) -> Dictionary` | an offer, or `{}` for a decline | OQ-08 outreach from Mensajes: an offer from the client's catalog with a chance of esteem/100. Declines for a client off this board, below the offer threshold, or that already answered that day. Shares the per-day index with `roll_day`, so ids stay unique and keep the catalog id. |
| `make_client_offer(client_id, day, seed = 0) -> Dictionary` | an offer, or `{}` when ineligible | CON-007 / OQ-08 street client of the day: generates one offer from `client_id`'s catalog using the shared per-day ledger without an esteem roll. |
| `use_ledger(ledger: OfferLedger) -> void` | — | The per-day offer index and the outreach answers live in an `OfferLedger` the session saves as section `offer_ledger`, so a reload of the same day neither repeats ids nor lets a client answer twice. A save without the section (v1.0.0) keeps a fresh, empty ledger. Two optional keys, written only once used, hold today's `client_of_day` and the `street_encounter` (`day`, `offer_id`, `done`: the street client already offered, so a reload does not bring them back or let them offer twice); a section without them, or with malformed ones, loads with none. `from_save` requires both keys, `next_index` (int day -> int) and `outreach` (client id -> int day). |

Each client entry has `id`, `display_name`, `catalog` (contract definitions),
`conditions`, `availability` (empty means every day) and an optional initial
`esteem`. Offers are weighted by the client's own esteem; the aggregate
reputation is not used for the weight. `required_tool_level` and
`required_team_level` are stripped from every published offer.

Signals: `offers_rolled(day, offers)` and `client_of_day_changed(client)`.

## Offer supply cadence (X-D5, BAL-D3)

`OfferSupply` owns stage-aware offer publishing rules outside `SessionFlow`:

| Method | Returns | Notes |
|---|---|---|
| `slots_to_publish(contracts, board, day, stage, tutorial_cap_active = false) -> int` | offers to publish now | Day 1 returns 0. Freelancer before `m06` (`tutorial_cap_active = true`) caps at `tutorial_open_limit` (1) excluding `late`; after `m06` caps at `freelancer_open_limit` (3) including `late`. Startup/Enterprise top up to `board.get_offers_per_day(stage)` minus waiting `offer` contracts even while negotiations are pending. |
| `publish(contracts, board, day, stage, tutorial_cap_active = false, seed = 0) -> Array` | published offers | Rolls and registers offers via `contracts.add_offer`, called at day start and after a Freelancer delivery. |
| `publish(...)` price | catalog price | A published offer keeps the catalog price of its contract. Past deliveries add no factor (BAL-D4). |
| `count_open_freelancer(contracts, tutorial_cap_active = false) -> int` | open contract count | Excludes `late` while `tutorial_cap_active` is true; includes `late` afterwards. |

## Scope changes (#163)

`ScopeChanges` publishes the client change requests (CON-015, OQ-12). One
instance belongs to one save and never draws UI:

```gdscript
var scope := ScopeChanges.new(contracts)
scope.roll_day(day, aserrador_unlocked, seed)
scope.get_pending_requests()   # typed records: id, contract, client, day, state
```

- Each day change rolls a 25 % chance for every active project between 30 % and
  80 % of progress, and only after El Aserrador is unlocked. At most one request
  per project. The introduction contract never receives one; the default
  exemption is `&"intro_dashboard_chispazo"` and R1 may override
  `intro_contract_ids` in the constructor.
- The request is published through `scope_change_requested(request_id,
  contract_id, 20, 25, 3)` and is readable with `get_pending_requests()`, so
  composition can show it in Crews. No UI lives here.
- Accept: `+20 %` work required on that project only.
- Negotiate: `begin_negotiation(request_id)` publishes `negotiation_requested`;
  the app runs `AserradorMeeting` with context `&"scope_change"` (3 phrases of
  8 s) and calls `resolve_negotiation(request_id, won)`. A win applies the
  scope change (`+20 %` work) and adds `+25 %` price; a loss changes nothing but
  lowers the client's esteem by 1 (BAL-D8).
- Reject: the conditions stay unchanged and the client loses 3 esteem, once.
- Every answer is guarded by the request state and applies once.

States: `pending`, `negotiating`, `accepted`, `rejected`. Signals:
`scope_change_requested`, `negotiation_requested` and `request_answered`.

## Save sections (#207)

`ContractsState` and `ClientRelations` are two `SaveService` providers
(`docs/contracts/core_save.md`). Register the `ClientRelations` that
`get_clients()` returns, so the restored contracts read the restored esteem.

| Provider | `to_save()` | `from_save()` rejects, changing nothing |
|---|---|---|
| `ContractsState` | `{"contracts": Dictionary[StringName, Dictionary]}`: every record with the fields and types of `SAVE_RECORD_TYPES`. A v1.0.0 record without `deadline_hour` loads: it is derived from `deadline_day` as the end of that workday. A `lost` record with an accepted day and no deadline (a negotiation lost at its meeting, which v1.0.0 saved) loads too. | Other keys, a record with other fields or types, non-finite floats, values out of range, an unknown status, an id that differs from its key, and days that contradict the status. |
| `ClientRelations` | `{"esteem": Dictionary[StringName, float]}`. | Other keys, non-`StringName` or empty ids, and esteem that is not a float in `[0, 100]`. |

Neither saves its config: balance data comes from the constructor. `from_save()`
replaces every record or every client, emits no signal and pays nothing. A
delivered contract comes back delivered, so it cannot pay again.

`ScopeChanges` is a third provider. `to_save()` returns
`{"requests": Array[Dictionary]}` in arrival order, each request with its `id`,
`contract_id`, `client_id`, `day` and `state`. The projects that used their one
request and the id counter are rebuilt from that list. `from_save()` applies no
answer and emits nothing. A request saved during its negotiation comes back
`pending`, because the meeting that would resolve it is not saved. It rejects,
changing nothing, other keys or types, an unknown state, a day before 1, an
empty project, a repeated id and a second request for the same project.

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `contract_status_changed` | `contract_id`, `status` | Every accepted status change. |
| `work_added` | `contract_id`, `applied`, `remaining` | After work is applied. |
| `quality_changed` | `contract_id`, `quality` | After an accepted quality delta. |
| `conditions_changed` | `contract_id` | After a negotiated price, deadline or work-required change. |
| `meeting_requested` | `contract_id` | Accepting from `sawing_unlock_day` on. |
| `delivered` | `contract_id`, `payout` | After the economy credited the price. |

## Rules

1. States: offer, active, ready, late, delivered, cancelled, lost. Transitions
   outside the ones above are rejected without emitting.
2. Quality starts at `starting_quality` and is independent of progress: 100 % work
   with quality below 50 is a valid ready contract.
3. `add_work` never exceeds `work_required`; reaching it moves an active contract
   to ready. A late contract keeps taking work (player and staff) and stays late;
   it is delivered with the late payout once no work is left.
   A contract with work left is never delivered.
4. A deadline is an absolute game hour: accepted on day `D` with `deadline_days = N` it
   stays on time through the end of the workday of day `D + N` and flips to late
   afterwards, on the hour tick (`advance_hour`) or the day change (`advance_day`).
5. Delivery pays once. The movement id `contract_delivery:<contract_id>` is
   deterministic, and the delivered status blocks a second call.
6. Payout and esteem follow the #123 table; a rejected credit changes neither.
7. Accepting opens a meeting only from `sawing_unlock_day` on. The intro contract
   accepted on day 1 opens none.
8. `apply_negotiated_change` keeps the save invariants: positive price and work,
   `deadline_day` and `deadline_days` derived from `deadline_hour`, quality in 0..100.
   A deadline delta in hours moves `deadline_hour` by exactly that many hours.
9. Instances are independent: no static mutable state.

## Pending

- Client catalog data (#193) and contract catalog data (#145): this module only
  consumes the injected dictionaries.
- `OfferBoard` (stage, client of the day) is not saved yet.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/contracts/tests/test_contracts_state.gd
godot --headless --path . -s res://game/gameplay/contracts/tests/test_client_esteem.gd
godot --headless --path . -s res://game/gameplay/contracts/tests/test_offer_board.gd
godot --headless --path . -s res://game/gameplay/contracts/tests/test_contracts_save.gd
godot --headless --path . -s res://game/gameplay/contracts/tests/test_scope_changes.gd
godot --headless --path . -s res://game/gameplay/contracts/tests/test_scope_changes_save.gd
```

The scripts cover the full intro loop (offer → active → ready → delivered, balance
−80 → 120), double delivery, the work cap, 100 % work with low quality, deadline
flips, late delivery, the meeting unlock day, invalid transitions, cancel/lost,
the collaborator view, the esteem and payout table, low-esteem recovery, the offer
counts per stage, esteem weighting, the ten active projects, the client of the day
and seeded determinism. The save script restores a contract in every status and
the esteem, without signals or a second payment, rejects malformed sections, and
loads them from a real `SaveService` file. `tools/validate_godot.py` also runs them.
