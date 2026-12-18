# Automation (R2)

Enterprise acquisition and coordination policies for one save game. Implements
issue [#124](https://github.com/Cruz1122/vibeliving/issues/124) (AUT-001 to
AUT-004, OQ-37, OQ-41).

`EnterprisePolicies` is a `RefCounted` that consumes only the public APIs of
`CompanyState` and `ContractsState`. It does not own money, stations, contract
records or the clock. The current day arrives as a parameter and the module
never reads a scene or an input action.

```gdscript
EnterprisePolicies.new(company: CompanyState, contracts: ContractsState,
		error_roll: Callable = Callable(), initial: Dictionary = {})
```

`error_roll` is `func(chance: float) -> bool` or a `RandomNumberGenerator`.
Tests inject either; the game leaves it empty and the module rolls its own
generator. `initial` may hold `policy_id -> {value, enabled}` for a restored
save.

## Roles (#124, OQ-37)

Acquisition and coordination employees appear among the Enterprise candidates
of `CompanyState`. The module reuses the two intermediate presets, so no new
content archetype was added:

| Role | Candidate preset | Does |
|---|---|---|
| `coordination` | `coordinador_reuniones` | Assigns accepted projects to free developers. |
| `acquisition` | `experto_parecer_productivo` | Accepts or discards each offer. |

Neither role produces work units and neither station needs a tool. A policy
runs only while an employee of its role is on staff. The module requires **both
roles** for a full automatic run: without an acquisition or a coordination
employee `run_day` changes nothing and returns `[]`.

## Policies

The four provisional policies of the phone contract (`presentation_phone.md`,
#203):

| Id | Unit | Range | Rule |
|---|---|---|---|
| `min_profit` | lucas | 0-20,000 step 500 | `agreed_price` (or `base_price`) minus the estimated staff cost at least the value. |
| `viable_deadline` | days | 1-10 | `deadline_days` at least the value, and the estimated workdays fit `deadline_days`. |
| `max_difficulty` | tier | 1-5 | `difficulty` at most the value. Unknown difficulty is deferred while the filter is on. |
| `station_reserve` | employees | 0-10 | Keep that many free developers unassigned. |

All four start disabled: with no active policy the automation takes nothing,
and that includes Operations (`run_operations`). Turning the last policy off
stops acceptance instead of widening it. A policy set to its permissive value
(for example `min_profit` 0) is the explicit way to delegate unrestricted
acceptance.
`station_reserve` is interpreted over free developers because those are the
employees an assignment would occupy; the card calls them stations, but the
domain has no free station to assign at this point.

| Method | Returns | Notes |
|---|---|---|
| `set_policy(policy_id, value, enabled) -> bool` | `true` when applied | Rejects unknown ids and out-of-range values. |
| `get_policy(policy_id) -> Dictionary` | `{id, value, enabled, min, max, step}` | `{}` for an unknown id. |
| `get_policies() -> Array[Dictionary]` | All four in screen order | |
| `is_policy_enabled(policy_id) -> bool` | Enabled flag | |
| `has_active_policies() -> bool` | At least one enabled | |
| `matches_policies(offer) -> bool` | The active policies would take it | False with no active policy. |
| `get_policy_match(offer) -> bool` | Alias for the app's offer card | |
| `get_role_employee(role) -> StringName` | Highest social employee of the role | Earliest hire wins a tie. |
| `get_acquisition_employee() / get_coordination_employee() -> StringName` | Decision maker or `&""` | |
| `get_error_chance(employee_id) -> float` | One decision's error chance | See below. |
| `evaluate_offer(offer, current_day) -> Dictionary` | One decision | Registers a valid raw offer if it is not in `ContractsState` yet. |
| `run_day(current_day, offers = []) -> Array[Dictionary]` | Decisions of the day | Empty `offers` reads `ContractsState` open offers. |
| `run_operations(day, intro_id) -> Array[Dictionary]` | Operations-duty decisions | Needs an operations admin and an enabled policy; skips the intro. |
| `set_difficulty_source(callable)` | Where stored offers get their difficulty | `func(contract_id) -> int`, `-1` unknown. The session passes its content catalog. |
| `take_operations_idle_notice(day) -> bool` | `true` once per day | With an operations admin available and every policy off: the session shows why nothing is accepted. Not saved. |
| `get_last_decisions() -> Array[Dictionary]` | Copy of the latest `MAX_DECISIONS` (50) decisions | Older ones are dropped. |
| `accept_manually(offer_id, day) -> bool` | Delegates to `ContractsState.accept` | AUT-004. |
| `assign_manually(project_id, employee_id) -> bool` | Delegates to `CompanyState.assign` | AUT-004. |
| `cancel_manually(contract_id) -> bool` | Delegates to `ContractsState.cancel` | AUT-004. |

Signals: `policy_changed(policy_id, value, enabled)` and
`decision_made(decision)`.

`game/app/` listens to `decision_made` (both `run_day` and `run_operations` decisions)
and adds each one to the phone's policy log, naming the decision, the policy behind it,
the responsible employee and, for a wrong one, its debuff (AUT-003, T-514). Only wrong
decisions raise a banner, at most one per in-game hour; the log does not use the staff
Crews history.

## Error model (OQ-41)

The acquisition employee with the highest `social` skill decides each offer; the
coordination employee with the highest `social` skill makes each assignment.
The chance of a wrong decision is:

```text
5 % + 0.4 per stress point above 50 + 10 if distracted, capped at 50 %
```

Stress is read on the 0-100 scale through `CompanyState.get_employee_stress_points`.
An acquisition error accepts an offer that breaks a policy or discards a valid
one. A coordination error assigns the project to the free developer with the
lowest productivity instead of the highest.

A decision dictionary holds `offer_id`, `accepted`, `assigned_to`,
`matches_policies`, `failed_policy` (the first enabled policy, in `POLICY_IDS`
order, that the offer breaks, `&""` when none), `acquisition_employee`, `acquisition_error`,
`coordination_employee`, `coordination_error`, the two error chances, `wrong`
and `reason`. `reason` is one of `&"assigned"`, `&"policy_rejected"`,
`&"wrong_discard"`, `&"no_free_developer"`, `&"accept_failed"`,
`&"assign_failed"`, `&"not_an_offer"`, `&"missing_roles"`,
`&"no_active_policies"`, `&"invalid_offer"` or `&"invalid_day"`.

## Rules

1. With at least one active policy and both roles, each open offer gets one
   acquisition decision. Accepted offers are assigned in the same call.
2. An offer is never accepted without a free developer, so every automatic
   acceptance leaves an assignment.
3. A policy never touches a contract that is no longer an offer. A manual
   accept, assign or cancel before `run_day` wins (AUT-004).
4. The module keeps no static state: two saves never share policies or logs.
5. `max_difficulty` reads `difficulty` from the offer dictionary, else from the
   difficulty source. `ContractsState` does not store the field, so stored
   offers depend on the source; with the filter on, an offer whose difficulty is
   unknown is deferred (never accepted), including by Operations.
6. An offer that `min_profit`, `viable_deadline` or `max_difficulty` reject is
   declined through `ContractsState.decline_offer` (free, BUG-D3) so the daily
   board refills; this applies to Operations too. Nothing else declines: a
   `station_reserve` deferral, a lack of developers or nobody on shift (for
   example right after the day change, before staff arrives) and an acquisition
   mistake (`wrong_discard`) all leave the offer open.
7. Operations does not wait for a negotiation meeting: no offer field exempts an
   offer from it (the old `requires_meeting` guard had no writer and was
   removed). The player path through the meeting is unchanged.
8. **Estimate (AUT-002).** The staff cost and the viability come from
   `CompanyState.estimate_offer_hours(developer, work_required)` for the best
   free eligible developer (the one an assignment would pick). The estimate is
   nominal: the developer's own productivity, level and tool, ignoring transient
   state (distraction, observation, buffs), so a developer on their phone this
   hour does not turn valid offers down. Hours become salary days by
   `ceil(hours / STAFF_DAY_HOURS)` (8 h, the shortest workday), and the cost is
   days times that developer's daily salary. Example: 100 units take 25 h, so 4
   days, so 600 lucas of salary for a 150-lucas junior.
   **Fail-open by design.** With no eligible developer, with no `work_required`,
   or when the developer cannot produce, there is no estimate: the staff cost is
   0 and the offer counts as viable. Whether somebody can take the offer is a
   capacity question answered by `no_free_developer` (the offer stays open), not
   a policy rejection, so it must not decline the offer. The price check of
   `min_profit` and the days floor of `viable_deadline` still apply.
9. A decision records the policy match checked before the acceptance, not a
   re-evaluation after the assignment consumed a free developer.

## Wiring for `game/app/` (#124)

```gdscript
var policies := EnterprisePolicies.new(company, contracts)
phone.policy_value_requested.connect(func(id, value): policies.set_policy(id, value, policies.is_policy_enabled(id)))
phone.policy_toggle_requested.connect(func(id, enabled): policies.set_policy(id, policies.get_policy(id)["value"], enabled))
policies.policy_changed.connect(phone.set_policy)
# After the offers of the day are added to ContractsState:
policies.run_day(day)
# The phone can mark cards with policies.get_policy_match(offer).
```

## Save section (#207)

`EnterprisePolicies` is a `SaveService` provider (`docs/contracts/core_save.md`).
`to_save()` returns `{"policies": Dictionary[StringName, Dictionary]}` with the
`value` (`int`) and `enabled` (`bool`) of each of the four policies. The ranges
come from `DEFAULT_POLICIES`. `from_save()` emits no `policy_changed` and clears
the decision log. It rejects, changing nothing, other keys, a missing policy, a
value of another type and a value outside its range.

## Limitations

- Difficulty is not persisted by `ContractsState`; see rule 5.
- The module does not resolve daily meetings. `CompanyState` already exposes the
  coordination role for #162.
- Policy decision logs are not saved.
- No `docs/contracts/` page yet: this README is the contract until R1 adds one.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/automation/tests/test_enterprise_policies.gd
godot --headless --path . -s res://game/gameplay/automation/tests/test_enterprise_policies_save.gd
```

The script uses the real `EconomyState`, `CompanyProgression`, `CompanyState`
and `ContractsState`. It covers the Enterprise roles, hiring, the four policy
filters, automatic acceptance and assignment, the two missing-role cases, the
error chance, an always-wrong stressed employee over five offers, the manual
path and policy validation. The error roll is injected, so every run is
deterministic.
