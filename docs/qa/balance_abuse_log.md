# Balance abuse probe (#198)

- **Card:** `#198 [R5-27] Prueba de balance: cinco abusos y curva de crecimiento`
- **Requirements:** ECO-019, ECO-021
- **Probe:** [`tests/integration/test_balance_abuses.gd`](../../tests/integration/test_balance_abuses.gd)
- **Model:** [`docs/design/requirements/18_balance_baseline.md`](../design/requirements/18_balance_baseline.md)
- **Build under test:** Godot `4.7.2-stable`, headless, `release/1.1-hardening` at `a41f77c4` plus the T-425 probe rewrite.
- **Date:** 2026-12-13 (regenerated from the real-input probe; first written 2026-12-07)

The probe runs the real economy, contract, company, vibecoding and offer modules. The vibecoding scenarios (rows 1 and 5, section 2) boot the real `AppRoot`, open the laptop through the world interaction and press Enter as the `attempt` input action while the timing bar advances in 1/60 s steps, so the zone, the ramp, the state modifiers and the miss penalties are the ones a player gets. `VibecodingSession.attempt()` is never called directly. The zone placement is seeded (`ZONE_SEED = 20261207`), so two runs print the same numbers. Contracts are synthetic only for the work and price arithmetic. Run it with:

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
| 1 | Enter spam | Four real-input runs on a contract with no upper bound of work (zone seed fixed): 120 presses with the bar frozen inside the zone (one crossing); blind 15 presses/s for 30 s; the same mash under the elucubración buff (forced with a shower); an aimed player at 75 % accuracy for 30 s. | **Frozen bar: 1 hit in 120 presses, 1.0/20 work, contract not ready.** The zone jumps ≥ 25 % away after every hit, so a press train in one crossing cannot keep hitting; the old "20/20 in one crossing" result came from asking the session for the zone centre after each hit. **15 Hz mash: 450 presses, 35 hits (7.8 %), 35.0 work, quality −80.0, stress +0.80.** **Aimed: 43 presses, 33 hits (76.7 %), 33.0 work, quality −5.0, stress +0.20.** Mashing matches the aimed work (1.1×) only by burning the contract quality and the stress bar. **Mash under the buff: 450 presses over 23 crossings → 23 hits, 46.0 work, no quality or stress cost** (T-401). Before T-401 the same run was 450 presses over 39 crossings → **450 hits, 1,070.0 work**: every press hit because the whole bar is valid. | Closed for the buff by BAL-D1 (one hit per crossing while the buff is active; the 04_vibecoding.md resolution of 2026-12-05 still holds outside it). Blind mashing outside the buff is not free work: its quality and stress price is the limit. |
| 2 | Showers | Buy the 500-luca shower in Ntronix and look for a shower interaction. | **Purchase succeeds, 1 owned, 500 lucas left; no interaction exists.** The build has no installed-shower flow, so the abuse cannot be attempted yet. | Implement WEL-011 with a per-cycle flag: the first shower fills Elucubración and starts the buff; a second shower during the buff neither stacks nor restarts it. The joke writes itself: two showers in five seconds do not make you a genius, only wetter. **Outcome (T-400):** the flag is per wake cycle: after the buff expires a second shower returns false and leaves stress, rumination and the buff unchanged; only sleeping (or a new game) re-arms it. |
| 3 | Debt | Start at −80, try a 500-luca purchase, charge a 550-luca salary, try again, then charge 1,000,000. | **The purchase is refused at −80 and at −630; the salary leaves exactly −630; the million-luca obligation leaves exactly −1,000,630; no interest and no bankruptcy.** Debt is a hole, not purchasing power (ECO-003/ECO-006). | Keep the rule. Add an unpaid-payroll notice and keep the second-negative-day resignation that `CompanyState` already applies. Nothing to tune; this abuse is already closed by design. |
| 4 | Mass acceptance | Roll the real Freelancer board for 5 days and accept every offer. | **15 offers accepted (1,120 work, 6,720 lucas), all 15 active at once, all 15 late after 6 more days.** The player can work 844 units in those 5 days, so the backlog is 1.33× capacity. Delivering everything late pays 60 % (4,032 lucas), not free money, but the player no longer chooses which offers to keep. | Expire unaccepted offers at the end of their `source_day` (the field is already on every offer) and show "vence hoy" in the phone. Alternatively cap active contracts at 3 in Freelancer/Startup and 4 in Enterprise. Either keeps the choice meaningful and the humor intact: clients do not wait in the dentist's chair. |
| 5 | Supervision | Run the 15-station/15-employee Enterprise team for 5 days with the player away, then with the player standing in the single room. The player's desk uses the hits a day measured by the aimed run of section 2. | **Away: 3,001.7 work/day (48,027 gross). Watched: 4,613.0 work/day (73,808 gross). Gain: 25,781 lucas/day.** The player's own desk at tool IV with a high-end tower produces 292 hits × 5.0 × 2.0 = 2,920 work/day → 46,720 lucas/day. Supervising is 45 % **worse** than the desk after BAL-D5 removed the duplicate level factor and hidden high-dependency penalty (4,446.7 away / 7,036.2 watched, 11 % worse, before T-407). | Keep the 1.1 observed factor and the startle. `CompanyState` now resolves per-station `ComputerTierData.equipment_factor` (`x1.0`–`x2.0`); the probe's synthetic save leaves stations on the basic laptop (`x1.0`) and predates GDD-D3 experience scaling. |

## 2. Freelancer vs Enterprise growth

Reference run: 5 game days. Freelancer is the real starting laptop and tool I (the first tool the player owns), an aimed player at 75 % accuracy and 8 game hours (240 s) of bar time a day, through the real input path. Enterprise is 15 stations at tool IV with 5 juniors, 7 intermediates and 3 seniors, unobserved, seeded distraction.

| Case | Work/day | Gross/day | Payroll/day | Renewals/day | Net/day |
|---|---:|---:|---:|---:|---:|
| Freelancer (gross before tool renewal) | 292.00 | 1,753 | 0 | 30 (150 every 5 days) | **1,723** |
| Enterprise (15 stations, tier IV) | 3,001.7 | 48,027 | 4,500 | 3,000 (15,000 every 5 days) | **40,527** |
| Model, Freelancer | — | ~1,012 | — | — | ~1,012 |
| Model, Enterprise (10–50 % policy errors) | — | — | — | — | 24,821–51,158 |

**Result:** the automated Enterprise team earns **23.5×** the Freelancer net per day (36.9× before T-407 removed the duplicate level scale, 50.4× in the 2026-12-07 record). The Freelancer figure is 1.7× the model's ~1,012 because real timing lands 292 hits a day at the 0.9 s sweep floor, not the model's 90 at tool II. The Enterprise net (40,527) now sits inside the model's 24,821–51,158 band (before T-407 it was 63,648, 24 % above the model's best case). The probe has no policy employees (#124 is out of scope), no policy errors, and its synthetic Enterprise save omits `station_computers`, so stations use the basic laptop fallback (`x1.0`) of `ComputerTierData.equipment_factor` (and figures predate GDD-D3 experience). The conclusion required by ECO-019 holds: automation out-earns Freelancer.

## 3. A run with no work

Five days with no contracts, no staff and no input leave the starting balance at **−80** and deliver nothing. The probe asserts it. There is no passive income, no interest and no daily grant.

## 4. Scope and follow-up

- **Policies (#124):** not implemented in this branch; the Enterprise case deliberately excludes acquisition/coordination employees, so it measures the employee work loop, not the policy loop.
- **Shower interaction (WEL-011):** the purchase exists, the install/use flow does not. The probe records "absent" rather than pretending to test it.
- **Station computers:** `CompanyState` and `VibecodingSession` now apply `ComputerTierData.equipment_factor` (`x1.0` / `x1.25` / `x1.5` / `x2.0`) per station, falling back to `x1.0` for missing or unrecognised computers. The probe's synthetic Enterprise save omits `station_computers`, so its stations remain at `x1.0`; adding workstation/tower setups to the probe will raise Enterprise output and keep the supervision finding relevant.
- **Follow-up:** the adjustments above are proposals for the balance tuning pass; this card records the attempts and the evidence. If an adjustment lands, rerun the probe and update this file. The probe is a characterization test: it fails when a recorded abuse changes, which is the signal to update the record.
- **Limits of the real-input run:** the bar advances in 1/60 s steps without awaiting frames, so the game clock, sleep and dopamine do not move during a scenario; only the effects of a press (work, quality, stress and the zone modifiers they trigger) are measured. The aimed player is a deterministic model (central 60 % of the zone, every fourth press deliberately missed), not a human reaction-time curve.
