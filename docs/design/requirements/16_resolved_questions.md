# Resolved open questions

The GDD v1.1.0 leaves these 52 points undefined or ambiguous. This file records the original resolutions from 2026-11-28 and later changes.

The tech lead (R1) recorded the original resolutions based on the GDD. Design (R5) reviewed and signed all 52 resolutions in #144, recording three corrections (retiring Human, routing phone offers through Mensajes/Chateo, and allowing multiple AI tools per computer with one selected per session) alongside the #152 and #154 revisions. Repository and external sources record facts; only the external copyright check in OQ-49 stays open outside design scope.

Three design corrections apply to the work tracked in [issue #144](https://github.com/Cruz1122/vibeliving/issues/144). The consumables are papas and Speedmin. Phone offers arrive in Mensajes (Chateo). Each computer can offer multiple AI tools, with one selected per vibecoding session.

## How each question was closed

| Basis | Meaning |
|---|---|
| GDD proposal | The GDD already proposes this value. The catalog adopts it unchanged. |
| GDD proposal, extended by the catalog | The GDD proposes part of the answer. The catalog adopts that part and decides the rest. |
| Catalog decision | The GDD gives no value. The catalog chose the option that contradicts no confirmed requirement and adds the fewest systems. |
| Repository fact | A fact read from the repository, not a design decision. |
| External source | A fact found in a public source, not a design decision. |

Each requirement that a question affects carries a one-sentence `Resolution` line. The text of this file governs when the line leaves out a detail.

The numbers are starting values to tune in tests. [18_balance_baseline.md](18_balance_baseline.md) holds the tables and the checks that they pass.

## Summary

| ID | Question | Basis | State |
|---|---|---|---|
| [OQ-01](#oq-01-renewal-of-a-subscription-with-a-low-balance) | Renewal of a subscription with a low balance | Catalog decision | Closed |
| [OQ-02](#oq-02-renewal-priority-and-grace-period) | Renewal priority and grace period | Catalog decision | Closed |
| [OQ-03](#oq-03-contingency-mode) | Contingency mode | Catalog decision | Closed |
| [OQ-04](#oq-04-salaries-settlement-and-unpaid-payroll) | Salaries, settlement, and unpaid payroll | GDD proposal, extended by the catalog | Closed |
| [OQ-05](#oq-05-prices) | Prices | Catalog decision | Closed |
| [OQ-06](#oq-06-resale-fraction) | Resale fraction | GDD proposal, extended by the catalog | Closed |
| [OQ-07](#oq-07-split-of-the-30-commissions) | Split of the 30 commissions | Catalog decision | Closed |
| [OQ-08](#oq-08-contacts-and-physical-encounters) | Contacts and physical encounters | Catalog decision | Closed |
| [OQ-09](#oq-09-contracts-gated-by-tool-or-equipment) | Contracts gated by tool or equipment | Catalog decision | Closed |
| [OQ-10](#oq-10-payment-and-esteem-amounts) | Payment and esteem amounts | Catalog decision | Closed |
| [OQ-11](#oq-11-esteem-target-reputation-and-fame) | Esteem target, reputation, and fame | Catalog decision | Closed |
| [OQ-12](#oq-12-change-requests) | Change requests | Catalog decision | Closed |
| [OQ-13](#oq-13-unexpected-events) | Unexpected events | Catalog decision | Closed |
| [OQ-14](#oq-14-place-of-the-contracts-screen) | Place of the contracts screen | Catalog decision | Closed |
| [OQ-15](#oq-15-name-of-the-esteem-field) | Name of the esteem field | Catalog decision | Closed |
| [OQ-51](#oq-51-state-after-a-failed-recovery) | State after a failed recovery | Catalog decision | Closed |
| [OQ-52](#oq-52-starting-quality-and-the-cost-of-a-miss) | Starting quality and the cost of a miss | Catalog decision | Closed |
| [OQ-16](#oq-16-leaving-a-session-early) | Leaving a session early | Catalog decision | Closed |
| [OQ-17](#oq-17-indicator-movement-and-difficulty) | Indicator movement and difficulty | GDD proposal, extended by the catalog | Closed |
| [OQ-18](#oq-18-effect-of-stress-on-the-bar) | Effect of stress on the bar | Catalog decision | Closed |
| [OQ-19](#oq-19-computer-levels) | Computer levels | Catalog decision | Closed |
| [OQ-50](#oq-50-protagonist-attributes) | Protagonist attributes | Catalog decision | Closed |
| [OQ-20](#oq-20-changing-the-tool-of-a-station) | Changing the tool of a station | Catalog decision | Closed |
| [OQ-21](#oq-21-unlock-day-of-el-aserrador) | Unlock day of El Aserrador | Catalog decision | Closed |
| [OQ-22](#oq-22-hint-letter) | Hint letter | GDD proposal | Closed |
| [OQ-23](#oq-23-perfect-victory-in-a-normal-meeting) | Perfect victory in a normal meeting | Catalog decision | Closed |
| [OQ-24](#oq-24-elucubración-in-el-aserrador) | Elucubración in El Aserrador | Catalog decision | Closed |
| [OQ-25](#oq-25-daily-meetings) | Daily meetings | Catalog decision | Closed |
| [OQ-26](#oq-26-bar-scale-starting-values-and-rates) | Bar scale, starting values, and rates | GDD proposal, extended by the catalog | Closed |
| [OQ-27](#oq-27-effect-of-low-dopamina) | Effect of low dopamina | Catalog decision | Closed |
| [OQ-28](#oq-28-fictional-psychosis) | Fictional psychosis | Catalog decision | Closed |
| [OQ-29](#oq-29-resistance-to-dopamina) | Resistance to dopamina | Catalog decision | Closed |
| [OQ-30](#oq-30-consumable-effects) | Consumable effects | Catalog decision | Closed |
| [OQ-31](#oq-31-phone-and-vaper-levels) | Phone and vaper levels | Catalog decision | Closed |
| [OQ-32](#oq-32-time-multipliers-of-leisure) | Time multipliers of leisure | Catalog decision | Closed |
| [OQ-33](#oq-33-length-of-the-game-day) | Length of the game day | GDD proposal, extended by the catalog | Closed |
| [OQ-34](#oq-34-employee-schedule) | Employee schedule | Catalog decision | Closed |
| [OQ-35](#oq-35-after-the-credits) | After the credits | Catalog decision | Closed |
| [OQ-36](#oq-36-hiring) | Hiring | Catalog decision | Closed |
| [OQ-37](#oq-37-coordination-and-acquisition-roles) | Coordination and acquisition roles | Catalog decision | Closed |
| [OQ-38](#oq-38-employee-effect-on-quality) | Employee effect on quality | Catalog decision | Closed |
| [OQ-39](#oq-39-employee-bars) | Employee bars | Catalog decision | Closed |
| [OQ-40](#oq-40-automation-in-startup) | Automation in Startup | Catalog decision | Closed |
| [OQ-41](#oq-41-policy-errors-in-enterprise) | Policy errors in Enterprise | Catalog decision | Closed |
| [OQ-42](#oq-42-neighborhood-shop) | Neighborhood shop | Catalog decision | Closed |
| [OQ-43](#oq-43-ntronix-catalog-by-stage) | Ntronix catalog by stage | Catalog decision | Closed |
| [OQ-44](#oq-44-quick-access-and-inventory) | Quick access and inventory | Catalog decision | Closed |
| [OQ-45](#oq-45-final-input-bindings) | Final input bindings | GDD proposal | Closed |
| [OQ-46](#oq-46-engine-version-and-renderer) | Engine version and renderer | Repository fact | Closed |
| [OQ-47](#oq-47-holders-of-r1-r3-and-r5) | Holders of R1, R3, and R5 | Repository fact | Closed |
| [OQ-48](#oq-48-scope-under-schedule-risk) | Scope under schedule risk | Catalog decision | Closed |
| [OQ-49](#oq-49-the-tale-and-its-rights) | The tale and its rights | External source | Partly closed |

## Economy

### OQ-01 Renewal of a subscription with a low balance

- State: Closed
- Basis: Catalog decision
- Source: §2.3
- Question: Is the renewal of a tool subscription an obligation that can push the balance further below zero?
- Resolution: No. A renewal buys a new 5-day period, and the game charges it only when the balance covers it. The initial debt of 80 lucas already paid the first 5 days of level I on the first station. A salary for a day already worked is always charged, even into a negative balance. At a day change the game charges payroll first and renewals second.
- Reason: The GDD is not consistent here. It lists subscriptions among the obligations, and its proposal lets a contracted obligation push the balance below zero. It also requires a station to degrade when money is missing, in ECO-011 and in test T04, and that can only happen when a renewal can be refused. The catalog picks the second reading. This resolution therefore narrows the sentence of ECO-006 that lists a subscription as an obligation: only a period that already started counts. Payroll goes first because it is the cost already accrued.
- Affects: ECO-006, ECO-010, ECO-011

### OQ-02 Renewal priority and grace period

- State: Closed
- Basis: Catalog decision
- Source: §2.3
- Question: Which stations keep their tool when money covers only some renewals, and is there a grace period?
- Resolution: Each station has its own 5-day period that starts when its tool is activated. On a day with several renewals the game runs two passes over the stations that are due, oldest station first. Pass one pays level I for every station. Pass two pays the difference to keep the configured level. A station that cannot pay level I enters contingency mode. There is no grace period. The player can pay the full price of any available level at any time, and that payment starts a new 5-day period. In the check of ECO-010, the fifth day is counted for each station from its own activation. Example for the check of ECO-011: with 2,240 lucas and 5 level IV stations due on one day, every station pays level I for 400 lucas, two stations pay the difference of 920 lucas each, and the balance ends at 0. Two stations keep level IV and three drop to level I.
- Reason: Two passes keep the largest number of stations working, which matches the GDD text that the remaining stations drop to the basic tool. A grace period would add a second timer for no gain.
- Affects: ECO-010, ECO-011

### OQ-03 Contingency mode

- State: Closed
- Basis: Catalog decision
- Source: §2.3, Tabla 43
- Question: What triggers contingency mode, how much lower is its performance, and which dashboard style does it show?
- Resolution: A station is in contingency mode while it has no active subscription. The player can still vibecode there with a tool factor of 0.5, half of level I, and the same 20 % zone. The screen shows the level I dashboard style. A developer employee cannot produce at a station in contingency mode.
- Reason: The GDD calls contingency individual work with no paid agent. Idle employees at a station with no tool fit the premise that the staff cannot work without AI, and the level I style needs no new art.
- Affects: ECO-012, VIB-018, EMP-009

### OQ-04 Salaries, settlement, and unpaid payroll

- State: Closed
- Basis: GDD proposal, extended by the catalog (amended by GDD-D1)
- Source: Tabla 11, Tabla 33
- Question: What are the salaries, the settlement period, and the policy that removes employees when payroll is unpaid?
- Resolution: Salaries are 150 lucas per day for a junior, 300 for an intermediate, and 550 for a senior. In physical offices (the shipped game, GDD-D1), payroll uses a per-employee prepaid pay box on each seated desk rather than automatic debt-creating settlement: deposits use `try_purchase` (payroll never pushes the company balance negative, diverging from the original OQ-01/OQ-04 auto-charge text, which remains only in the legacy non-physical test path). An Enterprise operations administrator auto-funds daily deficits from company cash. While a seated employee's pay box is unpaid for the day, that employee does not work, and at 09:00 Crews posts a warning naming the employee and the day deadline. At a day change, an unpaid pay box records a missed day; if pay boxes stay unpaid at a subsequent day change, only the most recently hired overdue unpaid employee resigns, one per day (refunding any partial box balance and keeping completed project work).
- Reason: Physical pay boxes make Startup payroll tangible on the office floor and teach the value of an Enterprise operations administrator, while the 09:00 Crews warning and one-per-day newest-first resignation preserve the recoverable gradual loss required by the GDD. The salaries make a staff that works profitable and a staff that never works a loss, as the balance baseline checks.
- Affects: ECO-013, ECO-014, EMP-003

### OQ-05 Prices

- State: Closed
- Basis: Catalog decision
- Source: Tabla 33
- Question: What are the prices of consumables, furniture, computers, phones, vapers, the shower, and the WasteStation?
- Resolution: Papas 35/120/375 and Speedmin 70/240/750 by stage (Freelancer/Startup/Enterprise). Desk 120, chair 40, meeting table 300, decoration items from 30 to 200. Computers: portátil básico 300, computador de escritorio 900, workstation 3,000, torre de alto rendimiento 9,000. Phone level 2 800 and level 3 4,000. Vaper levels 100, 400, and 1,500. Shower 500. WasteStation 1,200. All prices are in lucas.
- Reason: The prices sit between one hour and a few days of the income of the stage that unlocks each item, so each purchase delays the next stage fee by a visible amount.
- Affects: ECO-022, WLD-018, WLD-019

### OQ-06 Resale fraction

- State: Closed
- Basis: GDD proposal, extended by the catalog
- Source: Tabla 11
- Question: Is the resale fraction 50 % for every asset?
- Resolution: Yes. Every asset resells for 50 % of its purchase price at Ntronix, including an installed shower and a placed station. Consumables are not assets and cannot be resold. A subscription gives no refund.
- Reason: The GDD proposes 50 %. One fraction with no exception is the simplest rule that the player can predict.
- Affects: ECO-009

## Contracts

### OQ-07 Split of the 30 commissions

- State: Closed
- Basis: Catalog decision
- Source: Tabla 4, Tabla 33
- Question: How do the roughly 30 commissions split across the three stages and across clients?
- Resolution: Freelancer has 10 commissions, Startup 12, and Enterprise 8, across 12 clients. Four clients start in Freelancer and return in later stages with higher prices. Five more clients appear in Startup and three in Enterprise. A commission that was delivered or cancelled can be offered again after 3 game days, so offers never run out. Each day change draws new offers from the free commissions of the current stage and of earlier stages, weighted by client esteem: up to 3 per day in Freelancer and Startup, and up to 4 in Enterprise. An offer that the player does not accept expires at the next day change.
- Reason: The game fixes no length for a stage, so a finite list of single-use commissions would strand a slow player. Recycling keeps the content target of 30. The supply check of 18_balance_baseline.md confirms that these counts, the cooldown, and the offer rate cover the work of each reference case.
- Affects: CON-005, CON-025

### OQ-08 Contacts and physical encounters

- State: Closed
- Basis: Catalog decision
- Source: §2.3, Tabla 27
- Question: How do contacts and physical encounters deliver an offer?
- Resolution: A contact is a client with esteem of 50 or more and at least one delivered contract. Phone offers, including recurring offers from contacts and the tutorial offer, appear in the client conversation in Mensajes (Chateo). A physical encounter is one client NPC who stands at a fixed spot on the street between 09:00 and 17:00, at most one per day. The player presses E on the client to open the offer.
- Reason: Phone offers use client conversations. Street encounters use the interaction key.
- Affects: CON-007

### OQ-09 Contracts gated by tool or equipment

- State: Closed
- Basis: Catalog decision
- Source: §2.2
- Question: Which contracts require a minimum tool level or equipment level?
- Resolution: None. The stage and the client esteem are the only gates on an offer.
- Reason: The GDD says only that tools can condition contracts. A gate would strand the player after a degradation and would add a system that nothing else needs.
- Affects: CON-012

### OQ-10 Payment and esteem amounts

- State: Closed
- Basis: Catalog decision
- Source: §2.3, Tabla 13
- Question: What is the payment formula for low quality, and what are the amounts of the late penalty and of the esteem changes?
- Resolution: A delivery with quality at or above the expected quality pays 100 % and gives esteem +8. Quality up to 25 points below the expected value gives esteem -3 and pays a share that falls linearly from 100 % at the expected value to 70 % at 25 points below. Quality more than 25 points below pays 50 % and gives esteem -10. A late delivery with the penalty pays 60 % of that amount and gives esteem -8 in place of any gain. A perfect recovery counts as an on-time delivery. A partial recovery pays as on time and gives esteem -8. A failed recovery pays nothing and gives esteem -15. A cancellation gives esteem -12. A new client starts at esteem 50. A client offers contracts at esteem 20 or more, and esteem below 20 rises 2 points per day until it reaches 20.
- Reason: The GDD pays partially only for very low quality, so the middle band costs esteem and a graded share of the price. The slow recovery below 20 keeps a client from being lost for good, as the GDD requires.
- Affects: CON-019, CON-020, CON-021, CON-022, CON-023

### OQ-11 Esteem target, reputation, and fame

- State: Closed
- Basis: Catalog decision
- Source: §2.2
- Question: When does esteem refer to the person and when to the company, and how are reputation and fame computed?
- Resolution: Each client has one esteem value for the whole game. The interface labels it as trust in the protagonist during Freelancer and as trust in the company from the Startup purchase on. The value carries over unchanged. The aggregate reputation is the mean esteem of the clients with at least one accepted contract, and it is display only. Fame is a flag set by the Enterprise purchase. It unlocks the Enterprise commissions and raises the daily offers from 3 to 4, as OQ-07 states.
- Reason: A relabel changes no data and keeps the relationships that the player built. The GDD says the aggregate is informative and that fame widens opportunities.
- Affects: CON-023, CON-024

### OQ-12 Change requests

- State: Closed
- Basis: Catalog decision
- Source: §2.3
- Question: What triggers a change request, how often, and what does a rejection cost?
- Resolution: A project gets at most one change request. Each day change gives a 25 % chance while the project is between 30 % and 80 % of progress. The request arrives through Crews. It adds 20 % to the required work. The player can negotiate it in a normal meeting: a win adds 25 % to the price and a loss adds nothing but lowers esteem by 1. The player can also reject it, which keeps the conditions and gives esteem -3. The introduction contract and the days before El Aserrador unlocks have no change requests.
- Reason: One request per project keeps the event meaningful with a catalog of 30. The meeting reuses the phrase of the GDD about extra features at an extra price.
- Affects: CON-015

### OQ-13 Unexpected events

- State: Closed
- Basis: Catalog decision
- Source: §2.3.1
- Question: How often do unexpected events happen, how long do they last, and what does each one do?
- Resolution: From day 4 each day change gives a 15 % chance of one event, and 20 % from Startup. An AI outage lasts 2 game hours: every station works at the contingency factor and employees idle. An employee absence keeps one random employee away for the day with the salary still charged. A change of requirements triggers the change request of one active project. A connectivity problem lasts 1 game hour: Crews delivers nothing until it ends and ScrollTok is unavailable. A HUD notice announces each event.
- Reason: Each event reuses a rule that already exists, so the four events add no system. The notice goes to the HUD because Crews itself can be down.
- Affects: CON-026

### OQ-14 Place of the contracts screen

- State: Closed
- Basis: Catalog decision
- Source: §3.4, Tabla 30
- Question: From which device or place does the player open the contracts screen and deliver a project?
- Resolution: Crews holds three views: messages, contracts, and team. The contracts view is the contracts screen of the GDD, and the player accepts, cancels, and delivers from it. The team view is the personnel and policies screen. Opening a view adds no stress. Only a notification does.
- Reason: The GDD groups contract management with team and deadline communication. Crews stays the signed home for contract management, while phone offers arrive in Mensajes (Chateo) as specified in OQ-08.
- Affects: UIX-005, UIX-006, CON-018, APP-004

### OQ-15 Name of the esteem field

- State: Closed
- Basis: Catalog decision
- Source: Tabla 9
- Question: Which name does the data use for the esteem of a client?
- Resolution: The data uses `client_esteem`. The field `client_estimate` of Tabla 9 is the same field.
- Reason: In English an estimate is a calculation and esteem is trust. The GDD concept is estima.
- Affects: CON-001, CON-023

### OQ-51 State after a failed recovery

- State: Closed
- Basis: Catalog decision
- Source: Tabla 13
- Question: Which state does a contract take after a failed recovery?
- Resolution: The contract becomes lost. It pays nothing and its work is discarded.
- Reason: The GDD says a failure loses the payment and the esteem. The delivered state would report a delivery that the client did not accept.
- Affects: CON-016, CON-021

### OQ-52 Starting quality and the cost of a miss

- State: Closed
- Basis: Catalog decision
- Source: Tabla 9, Tabla 14
- Question: With which quality does a project start, and how much does a vibecoding miss lower it?
- Resolution: A project starts at quality 100. Each vibecoding miss lowers it by 0.5. The interface shows the rounded value. Hits do not raise quality. Phrases of El Aserrador and the daily staff effect of OQ-38 are the other sources of change; quality never exceeds 100, so upward changes only recover lost quality.
- Amendment (1.1): The start moved from 85 to 100. With per-contract expected quality of 70 to 90 (T-521), a start of 85 left difficulty-5 contracts (expecting 90) below expectation from the first minute. Starting perfect reads as "perfect until you make mistakes", and the expected quality is the difficulty knob.
- Reason: The GDD gives quality no starting value. At 0.5 per miss from 100, a player with 70 % accuracy ends a 100-unit contract near quality 79, enough for difficulty 1 to 2 (expected 70 to 75) and short of difficulty 5 (expected 90). A 90-hit tool I contract at 90 % accuracy ends near 95.5, above every expectation.
- Affects: CON-014, VIB-007

## Minigames

### OQ-16 Leaving a session early

- State: Closed
- Basis: Catalog decision
- Source: Tabla 14
- Question: Can the player leave a vibecoding session before the work is complete?
- Resolution: Yes. The E key stands the protagonist up. The project keeps all its work and quality. The hit streak resets.
- Reason: Work is already stored as units on the project, so nothing needs to be lost. Esc stays the pause key.
- Affects: VIB-012

### OQ-17 Indicator movement and difficulty

- State: Closed
- Basis: GDD proposal, extended by the catalog
- Source: §2.3.1
- Question: Does the indicator move back and forth, and how does difficulty change the bar?
- Resolution: The indicator moves back and forth. After a hit the zone moves to a new random center at least `zone_jump_distance` from the previous one (product decision 2026-12-05, recorded in [19_state_modifiers.md](19_state_modifiers.md) section 4); a config without that key keeps the zone fixed, as the GDD proposes. Each crossing allows one attempt. Difficulty runs from 1 to 5 and changes only the zone width: the multipliers are 1.0, 0.95, 0.9, 0.85, and 0.8. Difficulty does not change the speed.
- Reason: One variable per cause keeps the feedback readable: difficulty and stress change the zone, and nothing changes the 2-second crossing. The zone jump after a hit stops the player from holding one timing.
- Affects: VIB-005, VIB-008

### OQ-18 Effect of stress on the bar

- State: Closed
- Superseded in part by [19_state_modifiers.md](19_state_modifiers.md)
- Basis: Catalog decision
- Source: Tabla 14
- Question: Under high stress, does the zone shrink or does the indicator speed up?
- Resolution: The zone shrinks. Estrés of 70 or more multiplies the zone by 0.85, and 90 or more by 0.7. The effective zone never goes below 8 % of the bar.
- Reason: A narrower zone is visible on the bar, so the player can see the cause. A floor keeps the minigame winnable.
- Affects: VIB-010

### OQ-19 Computer levels

- State: Closed
- Basis: Catalog decision
- Source: §2.2
- Question: How many computer levels exist, and what is the equipment factor of each?
- Resolution: Four levels: portátil básico at x1.0, computador de escritorio at x1.25, workstation at x1.5, and torre de alto rendimiento at x2.0.
- Reason: Four levels mirror the four tool levels and give one upgrade to buy in each stage.
- Affects: VIB-022, VIB-023

### OQ-50 Protagonist attributes

- State: Closed
- Basis: Catalog decision
- Source: Tabla 8, §2.2
- Question: What do the communication and work-capacity attributes of the protagonist change, and do they grow?
- Resolution: Work capacity is the attribute factor of the work formula. It has levels 1 to 5, starts at 1, adds 0.05 per level above 1, and rises one level every 5 delivered contracts. Communication has levels 1 to 3, starts at 1, adds 0.5 seconds per phrase in El Aserrador per level above 1, and rises one level every 5 won meetings.
- Reason: The GDD says both start at a base level, which implies growth. Small steps tied to use mirror the experience of employees.
- Affects: PRG-028, VIB-015

### OQ-20 Changing the tool of a station

- State: Partly closed
- Basis: Catalog decision
- Source: §2.2, §3.3.2.2
- Question: How does the player change the tool level of a station, and does the stage gate the tool levels?
- Resolution: The player can have multiple workstations. Each computer can have multiple AI tools available. The station panel shows the project and tool selectors. The player chooses one available tool before starting a vibecoding session, and that tool applies until the session ends.
- Details: The team view of Crews provides tool selection for employee stations. Levels I and II are available in Freelancer, level III from Startup, and level IV from Enterprise. Each active tool subscription renews independently per station on its 5-day cycle under OQ-01 and OQ-02.
- Reason: The GDD lists new tool levels as a reward and says a stage fee unlocks better product categories. The station panel already exists for project selection and can show the available tools before a session starts.
- Affects: VIB-021, VIB-018, VIB-022, ECO-010

### OQ-21 Unlock day of El Aserrador

- State: Closed
- Basis: Catalog decision
- Source: Tabla 25, [#154](https://github.com/Cruz1122/vibeliving/issues/154)
- Question: When does El Aserrador unlock?
- Resolution: The player's acceptance schedules the acquisition for a later day at 09:00 and leaves the contract in negotiation. The sleep that enters that day plays S04 once. Finishing S04 unlocks El Aserrador and does not start the minigame. At 09:00 the client walks in. The player starts the meeting at the desk in Freelancer, or at the meeting table in Startup and Enterprise, when two chairs face each other.
- Reason: The cinematic is the dream before the first meeting. The meeting itself is the minijuego, played at the furniture after the client has arrived.
- Affects: ASE-001, NAR-007, NAR-008

### OQ-22 Hint letter

- State: Closed
- Basis: GDD proposal
- Source: §2.3.1
- Question: Is the hint always the first letter?
- Resolution: Yes. Every phrase reveals the first letter of the word.
- Reason: The GDD proposes one revealed letter, and its wireframe shows the first one.
- Affects: ASE-009

### OQ-23 Perfect victory in a normal meeting

- State: Closed
- Basis: Catalog decision
- Source: Tabla 15
- Question: Does a perfect victory in a normal meeting give anything beyond the phrase deltas?
- Resolution: It changes no contract condition beyond the three favorable deltas. It gives dopamina +5 as feedback.
- Reason: Each hit already applies its own favorable change, so a second reward would pay the same skill twice.
- Affects: ASE-015

### OQ-24 Elucubración in El Aserrador

- State: Closed
- Basis: Catalog decision
- Source: Tabla 18
- Question: What form does the elucubración benefit take in El Aserrador?
- Resolution: Each phrase that starts while the buff is active gets 2 more seconds.
- Reason: Time is the one resource of the minigame that the player already reads on screen.
- Affects: ASE-020

### OQ-25 Daily meetings

- State: Closed
- Basis: Catalog decision
- Source: §2.3.1
- Question: When and where do daily meetings happen, and how do skipping and delegating work?
- Resolution: From Startup, each active project generates a daily meeting at 09:00. The player starts it before 13:00 at a meeting table or by accepting its call in Crews. It is a normal meeting whose phrases change the quality or the required work of that project. A meeting that the player skips or lets expire gives quality -3 on that project and esteem -1 with its client. The number of meetings has no cap. In Startup the player can only attend or skip. In Enterprise the player can delegate a meeting to a coordination employee, who hits each phrase with a probability equal to the employee's social skill.
- Reason: The GDD gives the founder priority in Startup and lets employees resolve meetings in Enterprise. A cost per skipped meeting makes too many projects a real risk, as the GDD intends.
- Affects: ASE-023, ASE-024, ASE-025, WLD-012

## Wellbeing

### OQ-26 Bar scale, starting values, and rates

- State: Closed
- Superseded in part by [19_state_modifiers.md](19_state_modifiers.md)
- Basis: GDD proposal, extended by the catalog
- Source: §2.2, §2.3.1
- Question: What are the starting values, the rates, and the thresholds of the four bars?
- Resolution: The scale of 0 to 100 is final. A new game starts with dopamina 50, sueño 0, estrés 20, and elucubración 0. Per game hour awake: dopamina -3, or -5 while working. Sueño +4. Elucubración +3, plus 6 more while vibecoding. Sleep lowers sueño by 10 per hour slept and lowers estrés by 30. A vibecoding miss gives estrés +2, a Crews notification +1, a failed phrase +5, and each hour with a late project +3. Leisure lowers estrés by 4 per game hour. The elucubración buff lasts 30 real seconds and multiplies work per hit by 1.5 and the zone by 1.25.
- Revision #152: At 04:00, sueño reaches its effective capacity. See [TIM-004](07_time_and_save.md#tim-004-the-0400-limit).
- Reason: The GDD fixes the buff at about 30 real seconds.
- Affects: WEL-002, WEL-003, WEL-004, WEL-009

### OQ-27 Effect of low dopamina

- State: Closed
- Superseded in part by [19_state_modifiers.md](19_state_modifiers.md)
- Basis: Catalog decision
- Source: Tabla 18
- Question: What does low dopamina do in mechanical terms?
- Resolution: Dopamina below 25 removes 1 second from each phrase of El Aserrador. Dopamina above 75 adds 0.5 seconds.
- Reason: The GDD ties dopamina to treatment and communication, and El Aserrador is the communication mechanic.
- Affects: WEL-005

### OQ-28 Fictional psychosis

- State: Closed
- Superseded in part by [19_state_modifiers.md](19_state_modifiers.md)
- Basis: Catalog decision
- Source: Tabla 18
- Question: At which value does the fictional psychosis start, and how does it worsen NPC interaction?
- Resolution: The state is active while sueño is 90 or more. It removes 2 seconds from each phrase of El Aserrador and shows the screen effects of UIX-013. Sleeping below 90 ends it. A phrase never has less than 3 seconds.
- Reason: NPC interaction in the game is the meetings. The threshold of 90 needs at least one short night, which matches the prolonged deprivation of the GDD.
- Affects: WEL-007

### OQ-29 Resistance to dopamina

- State: Closed
- Basis: Catalog decision
- Source: §2.3.1
- Question: What is the formula of the resistance to dopamina?
- Resolution: Each consecutive use of the same source in one game day gives 20 % less than the use before it, down to a floor of 20 % of the base gain. Sleeping resets it. For ScrollTok and the WasteStation one use is 30 real seconds.
- Reason: The GDD allows a decreasing return and asks for nothing medical. A daily reset is simple to explain in one line of tutorial text.
- Affects: WEL-006

### OQ-30 Consumable effects

- State: Closed
- Basis: Catalog decision
- Source: Tabla 17
- Question: What are the effect and the duration of papas and Speedmin?
- Resolution: Papas give +10 % work per hit for 2 game hours. Speedmin gives +25 % work per hit for 2 game hours and estrés +10 when it ends. A new consumable replaces the active one.
- Reason: Papas give a smaller boost. Speedmin gives a larger boost with a stress cost. The player uses one boost at a time.
- Affects: WEL-018, VIB-024
- Superseded in part by [19_state_modifiers.md](19_state_modifiers.md)

### OQ-31 Phone and vaper levels

- State: Closed
- Basis: Catalog decision
- Source: §2.8
- Question: How many phone and vaper levels exist, and what does each one change?
- Resolution: Phones have 3 levels. Level 1 is the starting phone, with the 5 base songs. Level 2 multiplies the dopamina of ScrollTok by 1.5 and adds one appearance. Level 3 multiplies it by 2.0 and adds another appearance. Each higher phone unlocks extra songs when the content exists. Vapers have 3 levels that give dopamina +15, +25, and +40 per use.
- Reason: Three levels match the three stages. Extra songs depend on content and licenses that the GDD leaves open.
- Affects: APP-011, WEL-016, APP-010

### OQ-32 Time multipliers of leisure

- State: Closed
- Basis: Catalog decision
- Source: Tabla 19
- Question: What are the time multipliers of ScrollTok and the WasteStation?
- Resolution, revised by #152: ScrollTok ramps smoothly from 1× to 2.5× over 75 real seconds. Leaving ScrollTok restores 1×. ScrollTok grants 15 dopamina per 30 real seconds, subject to the phone factor in OQ-31. The WasteStation runs at a fixed 4× and grants 20 dopamina per 30 real seconds. The 04:00 clock limit applies to both activities.
- Affects: TIM-008, APP-009, WEL-017

## Time

### OQ-33 Length of the game day

- State: Closed
- Basis: GDD proposal, extended by the catalog
- Source: §2.3.1
- Question: Do 10 real minutes cover 24 game hours or the waking span?
- Resolution: The 10 real minutes cover the waking span from 08:00 to 04:00, which is 20 game hours. One game hour lasts 30 real seconds. The player wakes at 08:00, as the GDD proposes. Sleep skips the hours until 08:00.
- Reason: The player never plays the sleeping hours, so this reading makes a played day last the 10 minutes that the GDD states.
- Affects: TIM-001, TIM-006

### OQ-34 Employee schedule

- State: Closed
- Basis: Catalog decision
- Source: §2.3.1
- Question: At which hour do employees start work, and how are the departures spread?
- Resolution: Every employee starts at 09:00. Each employee has a fixed departure time set at hiring from discipline: 17:00 below 20, 17:30 from 20, 18:00 from 40, 18:30 from 60, and 19:00 from 80.
- Reason: A fixed time per employee is predictable and gives discipline a visible effect.
- Affects: TIM-010, EMP-005

### OQ-35 After the credits

- State: Closed
- Basis: Catalog decision
- Source: §2.3
- Question: Can the player continue after the credits, and what happens to the finished save?
- Resolution: The finished save stays on disk with its completion flag and cannot be continued. The main menu hides the continue entry for it. A new game replaces it after a confirmation.
- Reason: The GDD calls the ending irreversible and has one save.
- Affects: PRG-023, UIX-002

## Employees

### OQ-36 Hiring

- State: Closed
- Basis: Catalog decision
- Source: §2.3.2
- Question: Where and how does the player hire?
- Resolution: The team view of Crews lists 3 candidates and refreshes them at each day change. Hiring needs a free station and costs nothing up front. The employee arrives at 09:00 of the next day, and the salary starts that day. Candidates come from the archetype presets. Startup offers juniors and intermediates. Seniors appear from Enterprise.
- Reason: The GDD puts the hire action on the personnel screen. LinkedOut cannot be the channel, because it must never produce an opportunity.
- Affects: EMP-001, EMP-003, EMP-004

### OQ-37 Coordination and acquisition roles

- State: Closed
- Basis: Catalog decision
- Source: §2.3.2
- Question: What do the coordination and commercial acquisition roles do each day?
- Resolution: Both roles appear among the candidates from Enterprise, with the salary of their level, and both need a station. That station needs no tool subscription, because these employees do not vibecode. An acquisition employee evaluates each offer against the policies and accepts or discards it. A coordination employee assigns accepted projects to free developers and resolves delegated daily meetings. Neither produces work units. A policy runs only while an employee of its role is on staff. Startup offers only developers.
- Reason: The GDD gives delegation of acquisition and assignment to Enterprise, so the two roles are the staff that carry it out. In Startup they would have no task.
- Affects: EMP-002, AUT-001

### OQ-38 Employee effect on quality

- State: Closed
- Basis: Catalog decision
- Source: Tabla 13
- Question: How does employee work change the quality of a project?
- Resolution: At the end of each workday, each assigned employee changes the quality of the project once. The change is -2 when the employee spent more than half of the day distracted or ended it with estrés of 70 or more. The change is +1 for a senior with neither condition. Otherwise it is 0.
- Reason: One daily step per employee is cheap to compute and gives supervision and staff wellbeing an effect on the payment.
- Affects: EMP-012

### OQ-39 Employee bars

- State: Closed
- Basis: Catalog decision
- Source: Tabla 18
- Question: How do the four bars of an employee rise and fall?
- Resolution: Per game hour: estrés +1 while working, +3 while the project is late, and -2 while distracted. A startle gives estrés +3, an unpaid day +15, and a night -20. Dopamina falls 4 while working and rises 8 while distracted. Sueño rises 4 during the workday and resets each night. Elucubración rises 5 while working and gives x1.5 productivity for one game hour when full. At a day change, estrés of 85 or more gives a 50 % chance of resignation and estrés of 100 makes it certain. An unobserved employee is distracted with a probability of 20 % plus 0.6 points per point of ScrollTok dependence, minus 0.6 per point of discipline, plus 30 points when dopamina is below 25. The state factors are 1.1 for observed work, 1.0 for unobserved work, and 0.1 for distraction.
- Reason: The rates reuse the four bars of the player. Distraction lowers stress and work together, so supervision is a trade between output and resignations.
- Affects: EMP-020, EMP-010, EMP-014, EMP-017

### OQ-40 Automation in Startup

- State: Closed
- Basis: Catalog decision
- Source: Tabla 28, §2.3.2
- Question: Does Startup have any automation beyond assigned employees?
- Resolution: No. In Startup, automation means that assigned employees advance projects with no input from the player. Policies exist only in Enterprise.
- Reason: The GDD describes policies only under Enterprise, and the Startup tutorial step teaches assignment.
- Affects: AUT-006

### OQ-41 Policy errors in Enterprise

- State: Closed
- Basis: Catalog decision
- Source: §2.3.2, Tabla 21
- Question: Which employee applies the policies in Enterprise, and how do attributes turn into errors?
- Resolution: The acquisition employee with the highest social skill decides each offer. The coordination employee with the highest social skill makes each assignment. The chance of an error per decision is 5 %, plus 0.4 points per point of estrés above 50, plus 10 points while the employee is distracted, up to 50 %. An acquisition error accepts an offer that breaks a policy or discards a valid one. A coordination error assigns the project to the free developer with the lowest productivity.
- Reason: The GDD says the system can err through attributes and debuffs. A bounded chance keeps automation worth using and still worth supervising.
- Affects: AUT-003

## World and interface

### OQ-42 Neighborhood shop

- State: Closed
- Basis: Catalog decision
- Source: Tabla 22
- Question: What does the tienda de barrio sell or do?
- Resolution: It sells papas only, at the D2 price, through the normal shop screen.
- Reason: The GDD calls it a complementary shop. One product reuses the shop screen and adds no rule.
- Affects: WLD-015

### OQ-43 Ntronix catalog by stage

- State: Closed
- Basis: Catalog decision
- Source: Tabla 22
- Question: Which products unlock in each stage at Ntronix?
- Resolution: Freelancer: portátil básico, computador de escritorio, desk, chair, decoration, shower, WasteStation, phone level 2, and vaper levels 1 and 2. Startup adds the workstation, the meeting table, phone level 3, and vaper level 3. Enterprise adds the torre de alto rendimiento and the premium decoration.
- Reason: Each stage unlocks one computer level and the furniture that its systems need. The meeting table arrives with the daily meetings.
- Affects: WLD-018, WLD-014

### OQ-44 Quick access and inventory

- State: Closed
- Basis: Catalog decision
- Source: Figura 12
- Question: How many quick access slots and how much inventory does the player have?
- Resolution: The quick access has four fixed slots for the phone, vaper, papas, and Speedmin. Each consumable holds up to 9 units. A separate inventory screen holds the other owned items and the furniture; the quick access has no fifth slot.
- Reason: The four fixed slots cover the phone, vaper, and two consumables; everything else lives in the inventory.
- Affects: UIX-004, WLD-020

### OQ-45 Final input bindings

- State: Closed
- Basis: GDD proposal
- Source: Tabla 31
- Question: Are the proposed quick access input and the proposed confirm and close inputs final?
- Resolution: Yes. The wheel and keys 1 through 4 select the fixed slots. A click confirms and Esc closes the open screen. Esc pauses only when no screen is open.
- Reason: The number keys keep their order.
- Affects: CTL-005, CTL-010

## Technical and production

### OQ-46 Engine version and renderer

- State: Closed
- Basis: Repository fact
- Source: Tabla 38
- Question: Which exact Godot 4.x version and which renderer does the project use?
- Resolution: Godot 4.7 with the Compatibility renderer. `project.godot` declares `config/features=PackedStringArray("4.7", "GL Compatibility")` and `renderer/rendering_method="gl_compatibility"`. The file gives no patch version.
- Reason: The GDD asks to confirm the version against `project.godot`. This is a fact read from the repository on 2026-11-28 and not a design decision.
- Affects: TEC-003

### OQ-47 Holders of R1, R3, and R5

- State: Closed
- Basis: Repository fact
- Source: Tabla 7
- Question: Who holds the roles R1, R3, and R5?
- Resolution: `docs/roles_and_ownership.md` assigns R1 to `Cruz1122`, R3 to `juanDiegoR63`, and R5 to `altamayo02`. The file does not map each handle to a full name of the GDD cover.
- Reason: This is a fact read from the repository on 2026-11-28 and not a design decision.
- Affects: TEC-004

### OQ-48 Scope under schedule risk

- State: Closed
- Basis: Catalog decision
- Source: §7.1
- Question: If the schedule is at risk, which level of finish does the team deliver?
- Resolution: The goal stays the whole game, as REL-008 states, and this decision approves no reduced scope. It only orders the cuts if the date cannot be met. In that case the delivery must contain integration steps one and two of TEC-010 and the ending: the start, the contract loop, sleep and saving, both stage purchases, employees, the four tools, the 14-day interval, and the final sequence. The team cuts in this order, first item first: the neighborhood shop, extra phone and vaper levels, the WasteStation, dopamina resistance, unexpected events, change requests, policy errors, decoration variety, and commissions beyond 12.
- Reason: The GDD asks to integrate the loops and the narrative ending before polishing variety. Each cut item is optional for finishing the game. This decision needs the agreement of the whole team more than any other.
- Affects: REL-008, TEC-010

### OQ-49 The tale and its rights

- State: Partly closed
- Basis: External source
- Source: §8.2
- Question: What are the bibliographic data of the tale, and can the cinematic use its motif?
- Resolution: The author is Jesús del Corral. The Colombian Ministry of Culture published the tale as number 46 of its collection Leer es mi cuento: https://mng.mincultura.gov.co/areas/artes/literatura/Documents/LeerEsMiCuento/2022_46_Que_pase_el_aserrador_v11.pdf. The year of first publication and the rights status are not verified and stay open.
- Amendment (GDD-D7 / T-538): Shipped S04 subtitles (`game/content/narrative/aserrador_story_script.tres`) are rewritten as an original paraphrase of the motif with no verbatim dialogue and no regional epithets, guarded by an automated denylist test (`test_cinematic_scripts.gd`), so the release does not rely on reproducing quoted text of the tale.
- Reason: The author comes from the edition of the Ministry of Culture, found on 2026-11-28. A rights question needs a check by a person and is not a design decision.
- Affects: NAR-007, REL-007
