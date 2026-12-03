# Wellbeing, leisure, and consumables (WEL)

This file lists the requirements for the four bars, the elucubración cycle, and the objects that change them. See [the README](README.md) for field meanings.

## Bars

### WEL-001 Four bars for the player and for each employee

- Status: Confirmed
- Source: §2.3.1, Tabla 18, Tabla 8, §2.3.2
- Description: The protagonist and each employee have four bars: dopamina, sueño, estrés, and elucubración. The names are fictional design variables. They are not diagnoses and not clinical models.
- Acceptance: The player and every hired employee expose four bar values.

### WEL-002 Uniform scale with limits

- Status: Proposed
- Source: §2.3.1, Tabla 43
- Description: The proposed scale is 0 to 100 for all four bars, with a different behavior and polarity for each. No bar can go below its minimum or above its maximum.
- Acceptance: A test that applies large positive and negative changes leaves each bar inside 0 to 100.
- Resolution [OQ-26](16_resolved_questions.md#oq-26-bar-scale-starting-values-and-rates): The 0 to 100 scale is final. Start values are dopamina 50, sueño 0, estrés 20, and elucubración 0. Rates are in 16_resolved_questions.md. Provisional.

### WEL-003 Bars change with time and activity

- Status: Confirmed
- Source: §2.3.1, Tabla 18
- Description: The bars update as time passes and as the character does activities. The rates are balance values.
- Acceptance: Each bar changes during a game hour with no player action, and each listed activity changes its bar.
- Resolution [OQ-26](16_resolved_questions.md#oq-26-bar-scale-starting-values-and-rates): The 0 to 100 scale is final. Start values are dopamina 50, sueño 0, estrés 20, and elucubración 0. Rates are in 16_resolved_questions.md. Provisional.

### WEL-004 Starting values

- Status: Resolved
- Source: §2.2
- Description: The bars start at neutral values. The GDD leaves the exact starting values to balance.
- Acceptance: The data files define a starting value for each bar of the protagonist and of a new employee.
- Resolution [OQ-26](16_resolved_questions.md#oq-26-bar-scale-starting-values-and-rates): Start values are dopamina 50, sueño 0, estrés 20, and elucubración 0. Provisional.

### WEL-005 Dopamina

- Status: Confirmed
- Source: Tabla 18, Tabla 14, §2.8
- Description: High dopamina is favorable. Dopamina rises with ScrollTok, the WasteStation, the vaper, and hit streaks. It drains with time and work. Low dopamina worsens treatment and communication, as the concept document states. High dopamina improves disposition. The GDD does not define the mechanical form of these effects.
- Acceptance: Each of the four sources raises the bar, and an hour of work lowers it.
- Resolution [OQ-27](16_resolved_questions.md#oq-27-effect-of-low-dopamina): Dopamina below 25 removes 1 second per phrase. Above 75 it adds 0.5 seconds. Provisional.

### WEL-006 Diminishing returns on dopamina

- Status: Resolved
- Source: §2.3.1
- Description: The concept document describes a resistance to dopamina. The GDD allows it as a decreasing return on consecutive uses of the same source. The formula was not closed in the interviews and stays a balance parameter. The feature must not read as a medical claim.
- Acceptance: With the feature enabled, the fifth consecutive use of a source raises dopamina less than the first.
- Resolution [OQ-29](16_resolved_questions.md#oq-29-resistance-to-dopamina): Each repeat of a source in one day gives 20 % less, with a floor of 20 %. Sleep resets it. Provisional.

### WEL-007 Sueño

- Status: Confirmed
- Source: Tabla 18, §4.4
- Description: Sueño measures tiredness, and a high value is unfavorable. It rises while the character is awake and falls when the character sleeps. Prolonged deprivation causes a fictional state of psychosis that worsens the interaction with NPCs. The GDD does not define the threshold or the mechanical effect on NPCs.
- Acceptance: Sueño rises through a waking day and falls after sleeping, and the psychosis state starts at the configured threshold.
- Resolution [OQ-28](16_resolved_questions.md#oq-28-fictional-psychosis): Sueño of 90 or more removes 2 seconds per phrase and shows the screen effects. A phrase never drops below 3 seconds. Provisional.

### WEL-008 Estrés

- Status: Confirmed
- Source: Tabla 18, Tabla 14, Tabla 30
- Description: High estrés is unfavorable. It rises with errors, pressure, Crews notifications, and workload. It falls with rest and leisure. High estrés makes vibecoding harder. In employees it also affects behavior and the probability of resignation.
- Acceptance: A vibecoding miss and a Crews notification each raise the bar, and sleep lowers it.

### WEL-009 Elucubración

- Status: Confirmed
- Source: Tabla 18, Tabla 33, Tabla 41, T09
- Description: Elucubración rises naturally and also rises with work and with the shower. When the bar is full it activates a general buff and starts to drain. The buff lasts about 30 real seconds and benefits vibecoding and El Aserrador until the bar is empty. The fill speed and the size of the buff are balance values.
- Acceptance: T09. A bar that fills naturally or through the shower activates the buff, and the discharge ends close to 30 seconds later.
- Resolution [OQ-26](16_resolved_questions.md#oq-26-bar-scale-starting-values-and-rates): Elucubración rises 3 per game hour, plus 6 while vibecoding. The buff multiplies work per hit by 1.5 and the zone by 1.25. Provisional.

### WEL-010 Elucubración cycle

- Status: Confirmed
- Source: §2.3.1, Figura 5
- Description: Elucubración follows a cycle: natural accumulation, activation at 100 %, a discharge of about 30 seconds, a restart at 0 %, and accumulation again. The player can seek the favorable state on purpose.
- Acceptance: After a discharge the bar reads 0 and starts to rise again.

### WEL-011 The shower forces the buff once per cycle

- Status: Confirmed
- Source: §2.3.1, Tabla 17, Figura 5, Tabla 43, §3.3.6
- Description: The player approaches an installed shower and interacts with it. The shower raises elucubración to the maximum and activates the performance state. The proposal against endless restarts is that a shower during the active state stacks no multiplier and does not restart the countdown until the cycle ends.
- Acceptance: A second shower 5 seconds into the buff leaves the remaining buff time and the multiplier unchanged.

### WEL-012 Wellbeing never ends the game

- Status: Confirmed
- Source: §2.2, §5.5
- Description: Poor wellbeing lowers performance and social interaction. It never ends the game. The loss of operating capacity must push the player to recover and must never leave the player with no way out.
- Acceptance: From the worst value of every bar, a tester returns to neutral values with the actions available in Freelancer.

### WEL-013 The cause of a productivity loss is visible

- Status: Confirmed
- Source: §2.6, §5.3
- Description: The player must understand the cause of each loss of productivity through immediate feedback. The four bars, the balance, and the notifications must be unambiguous.
- Acceptance: In a playtest, testers name the bar that made a vibecoding session harder.

### WEL-014 Opposed incentives between money and wellbeing

- Status: Confirmed
- Source: §2.6, §5.5, Tabla 36
- Description: The rules create tensions that the player resolves. Night work earns income and costs sueño and estrés. ScrollTok raises dopamina and consumes time. A shower prepares a burst of performance. Physical supervision raises productivity and uses the founder's time. Elucubración is a positive incentive that contrasts with the penalties of estrés and sueño.
- Acceptance: Each of the four trade-offs can be observed in one game day.

## Rest and leisure objects

### WEL-015 Sleeping in the bed

- Status: Confirmed
- Source: Tabla 17, §2.3.1, §3.3.6
- Description: The player interacts with the bed to sleep. Sleeping applies rest to the bars and ends the day. The player can sleep before the 04:00 limit to avoid the deterioration of sueño.
- Acceptance: Sleeping at 23:00 is allowed and lowers sueño.

### WEL-016 Vaper

- Status: Confirmed
- Source: Tabla 17, Tabla 18, §2.8, Tabla 31
- Description: The player selects an owned vaper and uses it with the right mouse button. The game plays an animation and raises dopamina as a simulated effect. Higher vapers only raise the size of the simulated effect and change the style.
- Acceptance: Using the vaper raises dopamina, and a higher vaper raises it more.
- Resolution [OQ-31](16_resolved_questions.md#oq-31-phone-and-vaper-levels): Three phone levels with ScrollTok dopamina x1.0, x1.5, and x2.0. Three vaper levels with +15, +25, and +40. Provisional.

### WEL-017 WasteStation

- Status: Confirmed
- Source: Tabla 17, §2.8, Tabla 19, §3.3.6
- Description: The WasteStation is a console that the player buys at Ntronix. It offers a leisure activity with an effect similar to ScrollTok: it raises dopamina and accelerates time. The acceleration respects deadlines and the 04:00 limit.
- Acceptance: A WasteStation session raises dopamina, advances the clock faster than normal, and stops at 04:00.
- Resolution [OQ-32](16_resolved_questions.md#oq-32-time-multipliers-of-leisure): ScrollTok runs from x2 to x8 over 60 seconds. The WasteStation runs at a fixed x4. Provisional.

### WEL-018 Consumables

- Status: Confirmed
- Source: Tabla 17, Tabla 8, §2.3.1, §2.8, Tabla 31
- Description: The consumables are papas, Speedmin, and Human. The player selects one in the quick access and uses it. The game removes one unit from the inventory and applies a temporary performance modifier. Consumables exist for temporary benefits and never to prevent death by hunger. The size and the duration of each modifier are not defined in the GDD.
- Acceptance: Using a consumable lowers its count by one and applies its modifier for its configured duration.
- Resolution [OQ-30](16_resolved_questions.md#oq-30-consumable-effects): Papas +10 % work for 2 hours. Speedmin +25 % for 2 hours, then estrés +10. Human +15 % work and a wider zone for 4 hours. Provisional.

### WEL-019 No real claims about health or consumption

- Status: Confirmed
- Source: §2.3.1, §5.5, §1.3, §6.3
- Description: The game does not present the effects of vaping, food, or the bars as real claims about health. The game does not represent mental health in a clinical way and does not present consumption as a recommendation. The game teaches no real practice of development, negotiation, or mental health.
- Acceptance: A review of item descriptions and tutorial texts finds no health advice and no medical claim.
