# Meetings (R2)

El Aserrador rules and meeting consequences for one save game. Implements
[#121](https://github.com/Cruz1122/vibeliving/issues/121) (`R2-17`), and the
daily meetings of [#162](https://github.com/Cruz1122/vibeliving/issues/162)
(`R2-25`).

One instance of each module represents exactly one save. There are no autoloads
and no reads of presentation or world nodes. The view receives the lines and
reports one hit or miss per phrase; it computes no result.

## El Aserrador rules (#121)

`AserradorRules` owns the unlock and the fixed GDD 1.1.0 parameters:

| Context | Phrases | Seconds per phrase | Win | Perfect |
|---|---|---|---|---|
| `&"acquisition"` | 3 | 8 | 2 hits | 3 hits |
| `&"scope_change"` | 3 | 8 | 2 hits | 3 hits |
| `&"daily"` | 3 | 8 | 2 hits | 3 hits |
| `&"recovery"` | 5 | 5 | 3 hits | 5 hits |

Results are `&"perfect"`, `&"partial"` (won below perfect) or `&"failed"`.

In live sessions, El Aserrador and scope changes unlock only when the S04
cinematic finishes (`RunMilestones.is_aserrador_unlocked()` and
`AserradorRules.unlock_from_cinematic()`, `ASE-001`, `OQ-21`). `on_sleep(day)`
remains on `AserradorRules` for standalone unit tests that model the day-3 rule. A loaded session overwrites the saved flag with the milestone (`sync_unlock`), so a v1.0.0 save made before S04 does not unlock early, and scope requests it left open stay hidden from Crews until S04 ends:

```gdscript
var rules := AserradorRules.new({"unlock_day": 3})
rules.unlock_from_cinematic()    # live session unlock at the end of S04
rules.on_sleep(day)              # legacy day-threshold unlock for unit tests
rules.sync_unlock(milestones.is_aserrador_unlocked())  # session load: S04 is the source of truth, not the saved flag
rules.is_aserrador_unlocked()    # false before unlock
rules.get_phrase_count(&"recovery")
rules.get_result(&"recovery", 3) # partial
```

### One meeting

`AserradorMeeting` receives the approved typed phrase bank (default:
`game/content/aserrador/aserrador_phrases.tres`) and one contract:

```gdscript
var meeting := AserradorMeeting.new(contracts)  # a recovery also needs the economy as 4th argument
meeting.start(&"meeting_1", contract_id, &"acquisition")
meeting.get_lines()              # [{speaker, text, word, blurt, failure_response}, ...] for R1
meeting.get_seconds_per_phrase() # 8.0
meeting.resolve_phrase(0, true)  # one call per line, in any order
meeting.close()                  # applies every consequence once
```

- The module selects `phrase_count` typed `AserradorPhraseData` entries by
  `meeting_subcontext`; `seed` rotates the starting entry deterministically.
  Content is never hardcoded in gameplay.
- A hit applies `favorable_delta`; a miss applies `unfavorable_delta`. Deltas
  are applied to the meeting's contract and no other contract. A repeated index
  is rejected; unresolved phrases count as misses at close.
- Closing twice applies nothing the second time and returns the same result.
  `cancel()` stops without applying anything.
- An acquisition failure marks the contract lost (`ASE-019`, `OQ-51`). A
  recovery meeting resolves its late contract through
  `ContractsState.deliver_recovered` (`CON-021`, `OQ-10`): 5 hits deliver it as
  on time, a partial result pays the full price with esteem -8, a failure loses
  it, pays 0 and costs esteem -15. It needs the `economy` collaborator passed as
  the fourth constructor argument; without it a won recovery changes nothing.
  Recovery applies the bank deltas except added work: the project's work is
  already done. The deltas are applied before the
  settlement, so they negotiate the price and quality it settles on.
  `was_recovery_settled()` is false when the settlement was refused (the contract
  is no longer late with its work done, or the economy rejected the credit); a
  failed recovery then still loses the contract, as it did before the payout. A daily meeting never loses the
  contract. A scope change negotiation reports its result but leaves the +25 %
  price to the contracts module (`#163`), so this module applies no bank deltas
  in that context.
- Deadline deltas arrive in hours; the contract record tracks days, so
  `ContractsState` moves whole days in the delta direction (provisional).

## Daily meetings (#162)

`DailyMeetings` publishes the meetings of the active projects:

| Clock reading | Behavior |
|---|---|
| 09:00 | One `pending` meeting per `ContractsState` active project. Freelancer publishes none; Startup and Enterprise publish one each. Repeating the hour adds no duplicate. |
| 13:00 | Every still-pending meeting becomes `expired`, once. A jump from before 09:00 to after 13:00 publishes and expires in the same call. |

The app forwards the clock (`advance_hour(day, hour)`) and chooses per meeting:

```gdscript
var board := DailyMeetings.new(contracts, company)  # company is the injected CompanyState
board.set_stage(progression.get_stage())
board.advance_hour(day, hour)                        # publishes at 09, expires at 13

board.get_pending_meetings()                         # Array[DailyMeetings.DailyMeeting]
board.attend(meeting_id)                             # Startup/Enterprise: the app runs AserradorMeeting
board.skip(meeting_id)                               # quality -3, client esteem -1, once
board.delegate(meeting_id, employee_id)              # Enterprise only
```

- Attending only changes the state to `&"attended"`. With no pending meeting,
  `attend`, `skip` and `delegate` return false: no pending event starts no
  meeting.
- Skipping or expiring applies `skip_quality_delta` (-3) and
  `skip_esteem_delta` (-1) to that meeting's project and client, never to
  another project, and changes no other condition. A skipped meeting never
  improves anything.
- Delegation needs Enterprise and an employee returned by the injected
  company's `get_employees()`. Each of the 3 daily phrases hits with
  probability `employee["attributes"].get(&"social", 0.5)`, clamped to 0..1.
  The board resolves the daily meeting through `AserradorMeeting`, so the daily
  phrase deltas commit to that one project. The typed outcome carries result,
  hits and misses; the `meeting_delegated` signal announces it.
- The board does not edit `company/` or the core schemas; it reads employees
  through the injected collaborator only.
- A new day first expires whatever stayed pending from the previous day.

## Save sections (#207)

`AserradorRules` and `DailyMeetings` are two `SaveService` providers
(`docs/contracts/core_save.md`). Neither saves its config, and `from_save()`
applies no penalty and emits nothing.

| Provider | `to_save()` | `from_save()` rejects, changing nothing |
|---|---|---|
| `AserradorRules` | `{"unlocked": bool}`, so El Aserrador stays available right after Continue. | Other keys and a value that is not a `bool`. |
| `DailyMeetings` | `{"stage": StringName, "generated_day": int, "expired_day": int, "meetings": Array[Dictionary]}`. Each meeting keeps its `id`, `project_id`, `client_id`, `day` and `state`. | Other keys or types, an unknown stage or state, an expiry day other than 0 or the published day, a meeting of another day, a repeated id, and a pending meeting after the due hour. |

The restored days keep the saved 09:00 and 13:00 readings from running again, so
a skipped or expired meeting never costs quality twice. A meeting still pending
expires at the next reading, as before the save.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `AserradorRules.on_sleep(day)` | `true` on the unlocking sleep | Idempotent; later sleeps do nothing. |
| `AserradorRules.is_aserrador_unlocked()` | `bool` | Saved; see [Save sections](#save-sections-207). |
| `AserradorRules.get_phrase_count(context)` | `int` | 5 for recovery, 3 otherwise. |
| `AserradorRules.get_seconds_per_phrase(context)` | `float` | 5 for recovery, 8 otherwise. |
| `AserradorRules.get_min_hits(context)` | `int` | 3 for recovery, 2 otherwise. |
| `AserradorRules.get_result(context, hits)` | `StringName` | `perfect` / `partial` / `failed`. |
| `AserradorMeeting.start(id, contract, context, seed, also_contract_ids)` | `bool` | Only accepted contracts (active, ready or late). `also_contract_ids` (optional) are further accepted contracts that take the same phrase consequences: the team daily covers every pending project. |
| `AserradorMeeting.get_lines()` | `Array[Dictionary]` | The `presentation_sawing` line format. |
| `AserradorMeeting.resolve_phrase(index, hit)` | `bool` | Once per line. |
| `AserradorMeeting.close()` | `StringName` | Applies once; repeated calls return the result. |
| `AserradorMeeting.cancel()` | `bool` | Applies nothing. |
| `DailyMeetings.set_stage(stage)` | `bool` | `freelancer`, `startup` or `enterprise`. |
| `DailyMeetings.advance_hour(day, hour)` | `void` | Publishes at 09:00 and expires at 13:00, once each. |
| `DailyMeetings.get_pending_meetings()` | `Array[DailyMeeting]` | Typed records with id, project, client, day and state. |
| `DailyMeetings.attend(meeting_id)` | `bool` | Pending only; marks `attended`. The session calls it after the Aserrador session started, never before. |
| `DailyMeetings.team_meeting(day, hour)` | `DailyMeeting` or null | The table daily. Creates nothing: with no pending project it returns a detached meeting. Null outside 09:00-13:00 or when `is_team_meeting_done`. |
| `DailyMeetings.get_team_project_ids(day)` | `Array[StringName]` | Projects the one table meeting covers (BUG-D5). |
| `DailyMeetings.is_team_meeting_done(day)` | `bool` | Something was attended and no project waits. A Crews card attended alone leaves the table daily open. |
| `DailyMeetings.attend_team(day)` | `void` | Attends every pending meeting of the day, or records one attended `daily_team_N` meeting when none was pending. |
| `DailyMeetings.skip(meeting_id)` | `bool` | Pending only; quality -3 and esteem -1. |
| `DailyMeetings.expire_pending()` | `int` | Expires pending meetings with the same cost. |
| `DailyMeetings.delegate(meeting_id, employee_id, seed)` | `DelegateOutcome` | Enterprise only; social skill decides each phrase. |

Signals: `meeting_resolved(meeting_id, result, hits, misses)` once per close;
`meetings_generated(day, meetings)` at 09:00; `meeting_changed(meeting_id, state)`;
`meeting_delegated(meeting_id, employee_id, result, hits, misses)`.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/meetings/tests/test_aserrador_rules.gd
godot --headless --path . -s res://game/gameplay/meetings/tests/test_aserrador_meeting.gd
godot --headless --path . -s res://game/gameplay/meetings/tests/test_daily_meetings.gd
godot --headless --path . -s res://game/gameplay/meetings/tests/test_meetings_save.gd
```
