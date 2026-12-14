# Economy (ECO)

This file lists the requirements for money, obligations, non-payment, resale, and balance rules. See [the README](README.md) for field meanings.

## Account and balance

### ECO-001 One currency and one account

- Status: Confirmed
- Source: §2.3, Tabla 41
- Description: The game uses one currency, the luca, and one account. The account pays personal and company expenses alike. A luca is fictional and has no exchange rate with the Colombian peso.
- Acceptance: A food purchase and a salary payment lower the same balance that the HUD shows.

### ECO-002 Balance equation

- Status: Confirmed
- Source: §2.3
- Description: The game computes the next balance as the previous balance plus collections and asset sales, minus purchases, salaries, and subscriptions.
- Acceptance: Over a recorded test day, the final balance equals the initial balance plus the sum of the logged movements.

### ECO-003 Negative balance without bankruptcy

- Status: Confirmed
- Source: §1, §2.3, Tabla 11, Tabla 12, Tabla 43, §3.3.3, T04
- Description: The balance can be negative with no limit set by the design. The game has no bankruptcy, no debt limit, no interest, and no new loans. A negative balance never produces a Game Over. The main punishment for economic errors is the loss of the capacity to delegate.
- Acceptance: T04. A save held at a negative balance for 20 game days shows no interest charge and no game-ending event.

### ECO-004 Recovery from a prolonged negative balance

- Status: Confirmed
- Source: Tabla 12, §3.7
- Description: A player with a prolonged negative balance can recover by selling assets and completing contracts. A degraded operation must always have a way back.
- Acceptance: From a save with a negative balance, no employees, and no paid tool, a tester returns to a positive balance through contracts and asset sales.

### ECO-005 Overflow-safe balance

- Status: Confirmed
- Source: Tabla 11, Tabla 38
- Description: Debt is unlimited within the numeric capacity of the system. The balance uses a numeric representation that does not overflow or lose precision at the values the game can reach, positive or negative.
- Acceptance: A test that forces the balance far below and far above the expected range reads back the exact value after a save and a load.

### ECO-006 Voluntary purchases need enough balance

- Status: Proposed
- Source: §2.3, §3.7, Tabla 38
- Description: The game separates two kinds of expense. A voluntary purchase requires a balance at or above its price. An obligation that is already contracted, such as the initial debt, a salary, or a subscription, can push the balance below zero. Unlimited debt must never allow unlimited free purchases.
- Acceptance: With a balance of 10 lucas, a 50-luca purchase is refused with an insufficient-balance notice. On the same day a due salary of 50 lucas is charged and leaves the balance at −40.
- Resolution [OQ-01](16_resolved_questions.md#oq-01-renewal-of-a-subscription-with-a-low-balance): A renewal counts as a new purchase and needs enough balance. This narrows the sentence that lists a subscription as an obligation.

### ECO-007 The initial debt does not block the first contract

- Status: Confirmed
- Source: Tabla 12, T01, §3.7
- Description: At −80 lucas the player can use the initial station to earn income. The game does not block the first contract because of the debt. The proposed balance target is that the introduction contract lets the player leave the negative balance after one reasonable delivery.
- Acceptance: T01. A new game accepts, develops, and delivers the first contract with no purchase, and the payment is at least 80 lucas in the proposed balance.

## Income

### ECO-008 Payment on delivery

- Status: Confirmed
- Source: §2.3, Tabla 13
- Description: The client pays a project when the player delivers it. The game pays no advance. The payment amount follows the agreed price and the rules for quality, lateness, and recovery in the contracts file.
- Acceptance: The balance does not change when the player accepts a contract and changes once when the player delivers it.

### ECO-009 Asset resale

- Status: Confirmed
- Source: §2.3, Tabla 11, Tabla 22, Tabla 30, Tabla 33
- Description: The player can sell an owned asset for a fraction of its purchase price. The proposed fraction is 50 %. The fraction is a balance parameter. Resale is one of the two ways to recover from a negative balance.
- Acceptance: Selling an asset bought for 200 lucas raises the balance by 100 lucas under the proposed fraction and removes the asset from the world or the inventory.
- Resolution [OQ-06](16_resolved_questions.md#oq-06-resale-fraction): Every asset resells for 50 %. Consumables and subscriptions return nothing.

## Obligations

### ECO-010 Tool subscriptions per station every five days

- Status: Confirmed
- Source: §2.2, §2.3, Tabla 10, Tabla 11, Tabla 33, Tabla 43, T04
- Description: Each station pays a subscription for its tool level every 5 game days. The prices are 80 lucas for level I, 150 for level II, 300 for level III, and 1,000 for level IV. The prices and the 5-day period are fixed by design. The cost scales with the number of stations: 15 stations at level IV cost 15,000 lucas every five days.
- Acceptance: T04. A save with stations at different levels is charged the sum of their prices on each fifth day and on no other day.
- Resolution [OQ-01](16_resolved_questions.md#oq-01-renewal-of-a-subscription-with-a-low-balance): A renewal is charged only when the balance covers it. Salaries for days already worked are always charged. Payroll is charged before renewals.
- Resolution [OQ-02](16_resolved_questions.md#oq-02-renewal-priority-and-grace-period): Stations renew on their own 5-day period. Level I is paid first for every due station, oldest first, then the upgrades. No grace period.
- Resolution [OQ-20](16_resolved_questions.md#oq-20-changing-the-tool-of-a-station): The prices and 5-day period apply to the single-tool baseline. Coverage and renewal for a station with multiple tools remain open.

### ECO-011 Unpaid subscriptions degrade stations to the basic tool

- Status: Confirmed
- Source: §2.3, Tabla 12, Tabla 43, T04
- Description: When the balance cannot fund the higher tool levels, the game keeps the stations that it can pay and degrades the others to the basic tool. The degradation follows a priority order. The priority criterion and any grace period for non-payment are open balance decisions. Degradation is never a Game Over.
- Acceptance: T04. With money for 2 of 5 level IV renewals, 2 stations keep level IV and 3 stations drop to level I.
- Resolution [OQ-01](16_resolved_questions.md#oq-01-renewal-of-a-subscription-with-a-low-balance): A renewal is charged only when the balance covers it. Salaries for days already worked are always charged. Payroll is charged before renewals.
- Resolution [OQ-02](16_resolved_questions.md#oq-02-renewal-priority-and-grace-period): Stations renew on their own 5-day period. Level I is paid first for every due station, oldest first, then the upgrades. No grace period.

### ECO-012 Contingency mode without a paid agent

- Status: Proposed
- Source: §2.3, Tabla 12, Tabla 43
- Description: When the player can sustain neither the basic AI nor the payroll, the player returns to individual contingency work. Contingency mode keeps the vibecoding minigame with lower performance and uses no paid agent. This mode is the proposed reading of two GDD statements that seem to conflict: degrade to the basic AI, and be left without AI.
- Acceptance: A save that cannot pay any subscription still lets the player progress a project, at a lower work rate than level I.
- Resolution [OQ-03](16_resolved_questions.md#oq-03-contingency-mode): A station with no active subscription works at factor 0.5 for the player only, with the level I dashboard style.

### ECO-013 Payroll

- Status: Confirmed
- Source: §2.3, Tabla 11, Tabla 33, Tabla 43
- Description: Each employee has a salary that depends on profile and level. The game charges salaries on their own period. The proposed period is a daily settlement. The amounts and the period are configurable and have no final values.
- Acceptance: With daily settlement, each seated employee's pay box settles its daily salary at day change (or immediately upon deposit for the current day).
- Resolution [OQ-04](16_resolved_questions.md#oq-04-salaries-settlement-and-unpaid-payroll): Daily salaries are 150, 300, and 550 lucas for junior, intermediate, and senior.
- Amendment (GDD-D1, 2026-12-14): Physical offices use per-employee prepaid pay boxes (`deposit_pay` via `try_purchase`, never creating debt; an Enterprise operations administrator auto-funds deficits from company cash). An employee whose pay box is unpaid for the day does not work, and at 09:00 Crews posts a warning naming the employee and the day deadline.

### ECO-014 Unpaid payroll removes staff

- Status: Confirmed
- Source: §2.3, §2.3.2, Tabla 12, Figura 6
- Description: When the balance cannot sustain agents or salaries, the game reduces services and employees according to a payroll policy, and the player works again at minimum capacity. The policy that decides which employees leave and when is not defined in the GDD.
- Acceptance: A save that cannot cover payroll loses employees according to the configured policy and keeps the work those employees already produced.
- Resolution [OQ-04](16_resolved_questions.md#oq-04-salaries-settlement-and-unpaid-payroll): From the second unpaid day change in a row, only the most recently hired unpaid employee resigns, one per day.
- Amendment (GDD-D1, 2026-12-14): In physical offices, an employee whose pay box misses a day-change settlement is marked unpaid; if pay boxes stay unpaid on a subsequent day change, only the most recently hired overdue unpaid employee resigns (one per day), refunding any partial pay-box balance and keeping completed project work. Acknowledging the notice does not reset the unpaid day count.

### ECO-015 Food is paid at purchase and is not survival

- Status: Confirmed
- Source: Tabla 11, §2.3.1
- Description: The player pays for consumables when buying them. Food is never a survival requirement and has no recurring charge.
- Acceptance: No periodic food charge appears in a 10-day log of a player who buys no food.

### ECO-016 Independent obligations

- Status: Confirmed
- Source: §2.3, Tabla 19
- Description: Subscriptions, salaries, and food purchases have their own periods. When several obligations fall due at the same time, the game resolves each one by its own rules. The game raises no global exception and applies no combined penalty.
- Acceptance: On a day with a salary charge and a subscription renewal, the log shows two separate movements with their own outcomes.

### ECO-017 Charges and payments are idempotent

- Status: Confirmed
- Source: §2.5, §5.2, §7.1, T05, T07
- Description: The game applies each charge and each payment once. Subscriptions, salaries, stage fees, and project payments are never duplicated by repeated input, by a reload, or by a repeated day change.
- Acceptance: T05 and T07. Loading the same save three times in a row yields the same balance each time, and a double interaction with a stage door charges the fee once.

## Balance configuration

### ECO-018 Balance values live in data

- Status: Confirmed
- Source: §1, §2, §3.7, §7.1, Tabla 33
- Description: The team keeps balance values in configurable data, separate from presentation. The fixed values are the stage fees, the subscription prices, and the initial balance. Every other value is tunable: timing tolerance, phrase deltas, elucubración speed, wake hour, leisure multiplier, employee schedules, contract parameters, resale fraction, payroll, and prices of consumables and furniture. A magnitude that the team did not fix is a proposed starting parameter. It is not a balance result and not an implemented feature.
- Acceptance: A change to a tunable value in the data files changes game behavior with no code edit.

### ECO-019 Exponential growth earned by work

- Status: Confirmed
- Source: §3.7
- Description: Company growth is exponential: slow at the start and fast once the company automates. Growth comes from productivity and investment. The game never generates money without work.
- Acceptance: In a simulated run, the income per day in automated Enterprise exceeds the income per day in Freelancer, and a run with no work earns nothing.

### ECO-020 Initial balance hypotheses

- Status: Proposed
- Source: §3.7
- Description: The first balance pass tests three hypotheses. The introduction contract clears the negative balance after one reasonable delivery. Startup contracts cover payroll and subscriptions with a staff that works adequately. Automation gives an income slope above Freelancer and stays exposed to errors. The team simulates at least one 5-day cycle and compares income with station renewals.
- Acceptance: A written 5-day simulation exists for each stage and reports income against renewal and payroll costs.

### ECO-021 Balance tests look for exploits

- Status: Confirmed
- Source: §3.7
- Description: Balance tests check whether the player can remove the challenge by abusing Enter spam, showers, debt, mass acceptance of contracts, or supervision. Fixes must keep the humor and the agency of the player and must not impose one optimal strategy.
- Acceptance: The test record contains one attempt for each of the five exploits with its outcome.

### ECO-022 Prices without final values

- Status: Resolved
- Source: Tabla 33, §3.7
- Description: The GDD gives no final values for payroll, consumables, furniture, equipment, phones, vapers, the shower, or the WasteStation. The values must let the player grow without removing the risk.
- Acceptance: Each purchasable item and each employee profile has a price or salary in the data files, and the 5-day simulations of ECO-020 pass with those values.
- Resolution [OQ-05](16_resolved_questions.md#oq-05-prices): Prices are fixed in 18_balance_baseline.md, from 35 lucas for papas to 9,000 for the best computer.
