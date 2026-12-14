# Contracts and projects (CON)

This file lists the requirements for offers, projects, quality, esteem, contract states, and unexpected events. See [the README](README.md) for field meanings.

## Data and catalog

### CON-001 Contract and project data

- Status: Confirmed
- Source: §2.1, §2.2, Tabla 9, Tabla 8
- Description: A contract or project holds these fields: `id` and `client_id`, `title` and `brief`, `base_price` and `agreed_price`, `work_required` and `work_done`, `deadline`, `quality`, `difficulty` and `expected_quality`, `assigned_workers`, `state`, and `client_estimate`. The `brief` carries the requested dashboard, a humorous context, and requirements that can contradict each other. Prices are in lucas and are never negative.
- Acceptance: A contract loaded from data exposes every field, and a negative price fails validation.
- Resolution [OQ-15](16_resolved_questions.md#oq-15-name-of-the-esteem-field): The field is named `client_esteem` in data.

### CON-002 Stable and unique identifiers

- Status: Confirmed
- Source: Tabla 9, §7.1
- Description: Each contract and each client has a stable and unique identifier. The game uses the identifiers to trace an offer and its consequences across saves.
- Acceptance: Two loads of the same save resolve each project to the same contract and client records.

### CON-003 An accepted contract becomes a project

- Status: Confirmed
- Source: §2.2
- Description: A contract is the commercial offer. When the player accepts it, the game creates an active project that keeps the negotiated conditions.
- Acceptance: After acceptance, the project shows the agreed price, deadline, and work, and later changes to the catalog offer do not alter them.

### CON-004 Every contract produces a dashboard

- Status: Confirmed
- Source: §1.3, §1.5, Tabla 4, §2.3
- Description: Every contract asks for a dashboard with the same structure. Each catalog entry reuses the same dashboard pattern and needs no different functional application. The repetition is intentional satire.
- Acceptance: Two contracts from different clients render the same dashboard structure in the vibecoding screen.

### CON-005 Manual catalog of about 30 commissions

- Status: Confirmed
- Source: §1.5, Tabla 4, §2.3, Tabla 33, A32
- Description: The team writes by hand a catalog of about 30 dashboard commissions and clients. Each entry has a humorous title and description. The GDD recommends that each entry also has an identifier, a client, a difficulty, a base price, a deadline, a work amount, and a bank of associated phrases. The number 30 is a content target, and the distribution across stages is open. The catalog can reuse a client with rising prices and new descriptions.
- Acceptance: The data files hold about 30 valid entries, and at least one client appears in more than one entry with a higher price.
- Resolution [OQ-07](16_resolved_questions.md#oq-07-split-of-the-30-commissions): 10 Freelancer, 12 Startup, and 8 Enterprise commissions across 12 clients. A finished commission returns after 3 days. Up to 3 offers per day, and 4 in Enterprise.

### CON-006 Example commissions

- Status: Proposed
- Source: §2.3
- Description: The GDD proposes five commissions for the catalog: a metrics board for a course that sells courses, a productivity board for a company that measures no results, an orders board for a shop with contradictory requirements, a prediction board that promises AI without data, and an inventory board that must be minimalist and show every metric.
- Acceptance: The catalog includes these five commissions or records why one was dropped.

## Offers and acceptance

### CON-007 Offer channels and conditions

- Status: Confirmed
- Source: §2.3, §2.3.2, Tabla 21
- Description: Phone offers appear in client conversations in Mensajes (Chateo). Clients can also make offers in person. Clients generate offers from the catalog according to their esteem, the stage, and the fame of the company. A client with good esteem has a higher probability of offering a contract and offers better or recurring contracts.
- Acceptance: In a test with two clients, the client with higher esteem produces more offers over 10 game days.
- Resolution [OQ-08](16_resolved_questions.md#oq-08-contacts-and-physical-encounters): Recurring phone offers appear in Mensajes (Chateo). The contact threshold is 50 esteem and one delivered contract. Up to one client per day offers a contract on the street with E.

### CON-008 Full offer details before acceptance

- Status: Confirmed
- Source: §2.3, Tabla 13, Tabla 30
- Description: Before accepting, the player can read the client, base price, deadline, work, difficulty, expected quality, and description of an offer. Reading the conditions keeps the contract in the offer state.
- Acceptance: The contracts screen shows the seven items for an offer, and closing the screen leaves the offer available.

### CON-009 Simple acceptance before El Aserrador

- Status: Confirmed
- Source: §2.3, §3.6
- Description: The player's acceptance does not open an active project. It schedules an acquisition for a later day at 09:00 and leaves the contract in negotiation. No work and no delivery are possible until the meeting is won. Staff automation still uses `accept` and opens an active project without that meeting.
- Acceptance: On day 1, the player's acceptance leaves the intro contract in negotiation, with the meeting on day 2 and no minigame.

### CON-010 Acceptance through negotiation

- Status: Confirmed
- Source: §2.3.1, Tabla 13, Figura 3
- Description: A won acquisition opens the active project on the close day and then applies the phrase deltas. A lost acquisition, including a no-show when sleep ends the appointment day, leaves the contract lost and applies no phrase deltas.
- Acceptance: A won acquisition meeting yields an active project whose conditions include the meeting deltas, and a lost one yields no project.

### CON-011 No limit on concurrent projects

- Status: Confirmed
- Source: §2.3
- Description: The game sets no artificial limit on the number of active projects. Accepting more work than the player can manage is a strategic risk that the player takes.
- Acceptance: A tester holds 10 active projects at once with no refusal from the game.

### CON-012 Tools and equipment can gate contracts

- Status: Resolved
- Source: §2.2
- Description: The GDD says that the tool level and the equipment of a station can condition productivity and eligible contracts. It does not say which contracts require which tool or equipment.
- Acceptance: The catalog data states the eligibility rule for each contract, or states that the contract has none.
- Resolution [OQ-09](16_resolved_questions.md#oq-09-contracts-gated-by-tool-or-equipment): No contract requires a tool level or an equipment level.

## Progress and quality

### CON-013 Progress is work done against work required

- Status: Confirmed
- Source: Tabla 9, Tabla 13, §2.3.1
- Description: Work on a project raises `work_done` toward `work_required`. The visible percentage derives from both values. Work never exceeds the remaining amount. When `work_done` reaches `work_required`, the project becomes ready to deliver.
- Acceptance: A hit that would add 10 units to a project with 4 units left adds 4 and sets the project to ready.

### CON-014 Quality is separate from progress

- Status: Confirmed
- Source: §2.2, Tabla 9, §2.3, §2.5, §4.3, §5.1
- Description: Quality measures the result of the work on a proposed scale of 0 to 100. Quality is not the percentage of progress. Decisions and errors change quality. Quality does not raise speed. The interface shows quality and progress as two separate values.
- Acceptance: A project can show 100 % progress with quality below 50, and both values appear side by side.
- Resolution [OQ-52](16_resolved_questions.md#oq-52-starting-quality-and-the-cost-of-a-miss): A project starts at quality 100 (amended in 1.1: every contract starts perfect and only loses quality) and each miss lowers it by 0.5. The per-contract expected quality (70 to 90 by difficulty) is the difficulty knob.

### CON-015 Change requests

- Status: Confirmed
- Source: §2.3, §3.3.4
- Description: A client can send a change request for an active project. The player can negotiate it or reject it. When the player accepts it, the consequences apply to that specific project and change its price, deadline, or work. The trigger, the frequency, and the cost of a rejection are not defined in the GDD.
- Acceptance: An accepted change request alters one project only, and the other active projects keep their conditions.
- Resolution [OQ-12](16_resolved_questions.md#oq-12-change-requests): At most one per project, with a 25 % daily chance between 30 % and 80 % of progress. Rejecting costs 3 esteem.

## Delivery, lateness, and cancellation

### CON-016 Contract state machine

- Status: Confirmed
- Source: Tabla 9, Tabla 13, Figura 3
- Description: A contract is in one of eight states: offer, negotiation, active, ready, late, delivered, cancelled, or lost. The GDD lists these transitions: offer to active on a simple acceptance before El Aserrador is unlocked; offer to negotiation on acceptance with El Aserrador; negotiation to active or lost; active to ready when the work is complete; active or ready to late when the deadline passes with no delivery; ready to delivered on an on-time delivery; late to delivered through a penalty or a recovery; and active, ready, or late to cancelled. The GDD gives no end state for a recovery that fails.
- Acceptance: An automated test drives contracts through every listed transition.
- Resolution [OQ-51](16_resolved_questions.md#oq-51-state-after-a-failed-recovery): A failed recovery leaves the contract in the lost state.

### CON-017 Deadlines

- Status: Confirmed
- Source: Tabla 9, Tabla 13
- Description: The deadline is a day and an hour of the world clock. El Aserrador and negotiated changes can move it. A project that is active or ready when the deadline passes becomes late.
- Acceptance: A ready project that the player does not deliver becomes late at the deadline hour.

### CON-018 On-time delivery

- Status: Confirmed
- Source: Tabla 13, Figura 3, §2.3
- Description: Delivering a ready project on time sets it to delivered. The player receives the payment, and the client esteem changes according to the quality.
- Acceptance: An on-time delivery at the expected quality pays the agreed price and raises the client esteem.
- Resolution [OQ-14](16_resolved_questions.md#oq-14-place-of-the-contracts-screen): The player delivers from the contracts view of Crews.

### CON-019 Low quality reduces payment and esteem

- Status: Confirmed
- Source: §2.3, §5.1
- Description: A complete project with very low quality is paid in part and harms the personal or company esteem. The payment formula and the quality threshold are not defined in the GDD.
- Acceptance: A delivery with quality far below the expected value pays less than the agreed price and lowers the client esteem.
- Resolution [OQ-10](16_resolved_questions.md#oq-10-payment-and-esteem-amounts): Quality at or above expected pays 100 %. Up to 25 points below, the share falls linearly from 100 % to 70 %. More than 25 points below pays 50 %. A late penalty pays 60 %. Esteem changes run from +8 to -15.

### CON-020 Late delivery with a penalty

- Status: Confirmed
- Source: Tabla 13, Figura 3, §5.1
- Description: For a late project the player can accept a penalty. The project is delivered with a reduced payment and a reduced esteem. The penalty amounts are not defined in the GDD.
- Acceptance: A late delivery through the penalty pays less than the agreed price and lowers the esteem.
- Resolution [OQ-10](16_resolved_questions.md#oq-10-payment-and-esteem-amounts): A late delivery with the penalty pays 60 % and gives esteem -8.

### CON-021 Recovery of a late project

- Status: Confirmed
- Source: Tabla 13, Figura 3, §5.1, T03
- Description: For a late project the player can attempt a recovery meeting in place of the penalty. The recovery has three results. A perfect result recovers the payment and the relationship. A partial victory recovers the payment only. A failure loses the payment and the esteem. The game shows the risk of both options before the player chooses.
- Acceptance: T03. Three test meetings with 5, 3, and 1 hits produce the perfect, partial, and failure results.
- Resolution [OQ-10](16_resolved_questions.md#oq-10-payment-and-esteem-amounts): A perfect recovery counts as on time. A partial one pays in full with esteem -8. A failure pays nothing with esteem -15.
- Resolution [OQ-51](16_resolved_questions.md#oq-51-state-after-a-failed-recovery): A failed recovery leaves the contract in the lost state.

### CON-022 Cancellation

- Status: Confirmed
- Source: Tabla 13, Figura 3, §2.3
- Description: The player can cancel a project that is active, ready, or late. Cancelling lowers the client esteem and makes better offers harder to get. Cancelling never removes the client for good.
- Acceptance: After a cancellation the client esteem is lower and the client can still produce an offer later.
- Resolution [OQ-10](16_resolved_questions.md#oq-10-payment-and-esteem-amounts): A cancellation gives esteem -12. Esteem below 20 rises 2 points per day until the client offers again.

## Esteem and reputation

### CON-023 Esteem per client

- Status: Confirmed
- Source: §2.2, Tabla 9, §2.3, §2.5, Tabla 41
- Description: Esteem is the commercial trust of one client in the protagonist or in the company, depending on the stage. The value runs from 0 to 100 per client and is stored in `client_estimate`. Quality, compliance, cancellations, and recoveries change it. A later delivery of good quality repairs a damaged relationship. The rule that switches esteem from the person to the company is not defined in the GDD.
- Acceptance: A client whose esteem fell after a cancellation regains esteem after a quality delivery.
- Resolution [OQ-10](16_resolved_questions.md#oq-10-payment-and-esteem-amounts): Quality at or above expected pays 100 %. Up to 25 points below, the share falls linearly from 100 % to 70 %. More than 25 points below pays 50 %. A late penalty pays 60 %. Esteem changes run from +8 to -15.
- Resolution [OQ-11](16_resolved_questions.md#oq-11-esteem-target-reputation-and-fame): One esteem value per client, relabeled from person to company at Startup. Reputation is the mean esteem. Fame is a flag set at Enterprise.
- Resolution [OQ-15](16_resolved_questions.md#oq-15-name-of-the-esteem-field): The field is named `client_esteem` in data.

### CON-024 Aggregate reputation and fame

- Status: Confirmed
- Source: §2.2, §2.5
- Description: The game shows an aggregate reputation as information. The aggregate never replaces the value of each client relationship, and the individual relationships decide new offers. The fame associated with Enterprise widens the commercial opportunities. The fame formula is not defined in the GDD.
- Acceptance: The offers of one client depend on that client's esteem and not on the aggregate value.
- Resolution [OQ-11](16_resolved_questions.md#oq-11-esteem-target-reputation-and-fame): One esteem value per client, relabeled from person to company at Startup. Reputation is the mean esteem. Fame is a flag set at Enterprise.

## Missions and events

### CON-025 Contracts are repeatable missions

- Status: Confirmed
- Source: §3.3.4, §3.3.3
- Description: Contracts are the repeatable missions of the game. They vary by hand in client, description, and parameters. The player must judge whether the price of a contract pays for its work and its opportunity cost.
- Acceptance: The same client offers at least two contracts with different descriptions and parameters in one playthrough.
- Resolution [OQ-07](16_resolved_questions.md#oq-07-split-of-the-30-commissions): A delivered or cancelled commission can be offered again after 3 game days.

### CON-026 Unexpected events

- Status: Confirmed
- Source: §2.3.1, §3.3.4
- Description: The game includes four kinds of unexpected event: an outage of AI services, an employee absence, a change of requirements, and a fictional connectivity problem. Each event has a configurable duration and configurable consequences. The game tells the player when an event starts. No event depends on a real internet failure. The game has no power-cut system.
- Acceptance: Each of the four events can be triggered in a test build, shows a notice, and ends after its configured duration with the network cable unplugged.
- Resolution [OQ-13](16_resolved_questions.md#oq-13-unexpected-events): One event per day at most, with a 15 % chance from day 4 and 20 % from Startup. Durations run from 1 game hour to one day.
