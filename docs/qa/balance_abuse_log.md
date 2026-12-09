# Balance abuse probe (#198)

- **Card:** `#198 [R5-27] Prueba de balance: cinco abusos y curva de crecimiento`
- **Requirements:** ECO-019, ECO-021
- **Probe:** [`tests/integration/test_balance_abuses.gd`](../../tests/integration/test_balance_abuses.gd)
- **Model:** [`docs/design/requirements/18_balance_baseline.md`](../design/requirements/18_balance_baseline.md)
- **Build under test:** Godot `4.7.2-stable`, headless, current `dev` plus this probe.
- **Date:** 2026-12-07

The probe runs the real economy, contract, company, vibecoding and offer modules. It uses synthetic contracts only for the daily arithmetic, so the numbers are reproducible. Run it with:

```bash
GODOT_PATH=/home/cruz1122/.local/bin/godot \
  python3 tools/validate_godot.py --skip-import --kind test \
  --under tests/integration/test_balance_abuses.gd
# or, to print the table:
godot --headless --path . --script res://tests/integration/test_balance_abuses.gd
```

## 1. Five abuse attempts

| # | Abuse | Attempt in the probe | Current result | Proposed adjustment |
|---|---|---|---|---|
| 1 | Enter spam | 20 presses in the same crossing of the timing bar against the 20-unit introduction contract. | **20.0/20 work, contract ready.** `VibecodingSession.attempt()` accepts every call; the presentation deliberately emits one attempt per press. This contradicts VIB-008 ("one valid attempt per crossing"). | Gate attempts by `TimingBar.get_crossing_index()`: one accepted attempt per crossing, extra presses count as a miss (quality −0.5 and the configured stress penalty). It keeps the timing skill and the joke that hammering Enter only makes the client nervous. The integration tests that currently spam 20 presses must advance the bar between attempts. |
| 2 | Showers | Buy the 500-luca shower in Ntronix and look for a shower interaction. | **Purchase succeeds, 1 owned, 500 lucas left; no interaction exists.** The build has no installed-shower flow, so the abuse cannot be attempted yet. | Implement WEL-011 with a per-cycle flag: the first shower fills Elucubración and starts the buff; a second shower during the buff neither stacks nor restarts it. The joke writes itself: two showers in five seconds do not make you a genius, only wetter. |
| 3 | Debt | Start at −80, try a 500-luca purchase, charge a 550-luca salary, try again, then charge 1,000,000. | **The purchase is refused at −80 and at −630; the salary leaves exactly −630; the million-luca obligation leaves exactly −1,000,630; no interest and no bankruptcy.** Debt is a hole, not purchasing power (ECO-003/ECO-006). | Keep the rule. Add an unpaid-payroll notice and keep the second-negative-day resignation that `CompanyState` already applies. Nothing to tune; this abuse is already closed by design. |
| 4 | Mass acceptance | Roll the real Freelancer board for 5 days and accept every offer. | **15 offers accepted (1,120 work, 6,720 lucas), all 15 active at once, all 15 late after 6 more days.** The player can work 844 units in those 5 days, so the backlog is 1.33× capacity. Delivering everything late pays 60 % (4,032 lucas), not free money, but the player no longer chooses which offers to keep. | Expire unaccepted offers at the end of their `source_day` (the field is already on every offer) and show "vence hoy" in the phone. Alternatively cap active contracts at 3 in Freelancer/Startup and 4 in Enterprise. Either keeps the choice meaningful and the humor intact: clients do not wait in the dentist's chair. |
| 5 | Supervision | Run the 15-station/15-employee Enterprise team for 5 days with the player away, then with the player standing in the single room. | **Away: 3,565 work/day (57,042 gross). Watched: 4,477 work/day (71,632 gross). Gain: 14,590 lucas/day.** The player's own desk at tool IV with a high-end tower produces 900 work/day → 14,400 lucas/day. Supervising is 1.3 % better, so standing still is (barely) the dominant strategy when all 15 stations share one room. | Keep the 1.1 observed factor and the startle, but cap observation to the 5 nearest employees in the room, or spread the stations across the two floors/rooms of the Enterprise office. Model the station computer factor too (today `CompanyState.EQUIPMENT_FACTOR = 1.0`); both changes preserve the intended trade-off between output and the player's own work. The joke: your neck does not rotate 360°. |

## 2. Freelancer vs Enterprise growth

Reference run: 5 game days, tool II and a desktop computer for Freelancer (75 % accuracy, 8 game hours, 120 attempts/day); 15 stations at tool IV with 5 juniors, 7 intermediates and 3 seniors for Enterprise, unobserved, seeded distraction.

| Case | Work/day | Gross/day | Payroll/day | Renewals/day | Net/day |
|---|---:|---:|---:|---:|---:|
| Freelancer (gross before tool renewal) | 168.75 | 1,013 | 0 | 30 (150 every 5 days) | **983** |
| Enterprise (15 stations, tier IV) | 3,565.1 | 57,042 | 4,500 | 3,000 (15,000 every 5 days) | **49,542** |
| Model, Freelancer | — | ~1,012 | — | — | ~1,012 |
| Model, Enterprise (10–50 % policy errors) | — | — | — | — | 24,821–51,158 |

**Result:** the automated Enterprise team earns **50.4×** the Freelancer net per day. The Enterprise net (49,542) is 3.2 % below the model's best case (51,158) and far above the 10 %-error case (24,821). The gap is expected: the probe has no policy employees (#124 is out of scope), no policy errors, and `CompanyState` still uses `EQUIPMENT_FACTOR = 1.0` for station computers. The conclusion required by ECO-019 holds: automation out-earns Freelancer.

## 3. A run with no work

Five days with no contracts, no staff and no input leave the starting balance at **−80** and deliver nothing. The probe asserts it. There is no passive income, no interest and no daily grant.

## 4. Scope and follow-up

- **Policies (#124):** not implemented in this branch; the Enterprise case deliberately excludes acquisition/coordination employees, so it measures the employee work loop, not the policy loop.
- **Shower interaction (WEL-011):** the purchase exists, the install/use flow does not. The probe records "absent" rather than pretending to test it.
- **Station computers:** `CompanyState` counts every station as the basic laptop (`EQUIPMENT_FACTOR = 1.0`). Applying the workstation/tower factor will raise Enterprise output and keep the supervision finding relevant.
- **Follow-up:** the adjustments above are proposals for the balance tuning pass; this card records the attempts and the evidence. If an adjustment lands, rerun the probe and update this file. The probe is a characterization test: it fails when a recorded abuse changes, which is the signal to update the record.
