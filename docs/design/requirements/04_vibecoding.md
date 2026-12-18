# Vibecoding, tools, and stations (VIB)

This file lists the requirements for the timing minigame, the four tool levels, and the workstations. See [the README](README.md) for field meanings.

## Session

### VIB-001 Starting a session

- Status: Confirmed
- Source: §2.2, §2.3.1, Tabla 17
- Description: The player starts vibecoding by interacting with a station and selecting an active project. The session needs an active project. The protagonist sits down, and the camera stays in first person.
- Acceptance: With no active project, the station explains that no project is available and starts no session.

### VIB-002 Button press and progressive dashboard

- Status: Confirmed
- Source: §2.3.1, Tabla 34, A18
- Description: An animation shows the hands of the protagonist pressing a button. The dashboard appears on the station screen part by part as the work advances.
- Acceptance: Each hit reveals a further part of the dashboard, and a project at 100 % shows the complete dashboard.

### VIB-003 Skill is timing and never real code

- Status: Confirmed
- Source: §2.3.1, §1.6, Tabla 41
- Description: The player writes no code and no real prompts. Timing precision represents the skill. The audience needs no programming knowledge and no knowledge of APIs to advance.
- Acceptance: The session accepts one gameplay input, the Enter key, and shows no text field.

### VIB-004 Timing bar

- Status: Confirmed
- Source: §2.3.1, Tabla 14, Tabla 33, Figura 4
- Description: An indicator moves along a bar. The player presses Enter while the indicator crosses the target zone. The zone starts at 20 % of the travel. One full travel lasts 2 seconds. Both values are confirmed references, and modifiers change the effective tolerance and speed.
- Acceptance: With no modifiers, the zone measures 20 % of the bar width and the indicator takes 2 seconds to cross the bar.

### VIB-005 Fixed zone and back-and-forth movement

- Status: Proposed
- Source: §2.3.1
- Description: The zone keeps the same position for the whole session. The indicator moves back and forth across the bar. Difficulty adjusts the bar. These three points are proposed reference specifications.
- Acceptance: During one session the zone position does not change, and the indicator reverses direction at each end of the bar.
- Resolution [OQ-17](16_resolved_questions.md#oq-17-indicator-movement-and-difficulty): Back-and-forth movement with a fixed zone. Difficulty 1 to 5 narrows the zone from x1.0 to x0.8 and leaves the speed alone.
- Resolution [product decision 2026-12-05]: Hits now shorten the sweep per contract and relocate the zone to a new random center at least `zone_jump_distance` (0.25) from the previous one; this ramp and jump are not the difficulty setting above. The GDD acceptance remains the historical baseline.

### VIB-006 A hit adds work

- Status: Confirmed
- Source: Tabla 14, Figura 4, T02
- Description: Enter inside the zone raises the work done on the project and reveals another part of the dashboard.
- Acceptance: T02. A hit raises `work_done` by the computed amount and leaves quality unchanged.

### VIB-007 A miss costs quality, stress, and time

- Status: Confirmed
- Source: Tabla 14, T02
- Description: Enter outside the zone lowers the quality of the project, raises the stress of the player, and consumes time. A miss adds no work.
- Acceptance: T02. A miss lowers quality, raises stress, and leaves `work_done` unchanged.
- Resolution [OQ-52](16_resolved_questions.md#oq-52-starting-quality-and-the-cost-of-a-miss): A project starts at quality 100 (amended in 1.1: every contract starts perfect and only loses quality) and each miss lowers it by 0.5. The per-contract expected quality (70 to 90 by difficulty) is the difficulty knob.

### VIB-008 Spam gives no free progress

- Status: Confirmed
- Source: Tabla 14, §3.7, §5.2, T02, Tabla 37
- Description: Repeated presses outside the zone register as errors and never as free progress. The proposal is one valid attempt per crossing of the bar, so that extra presses in the same crossing do nothing. Enter registers valid attempts only.
- Acceptance: T02. Holding or hammering Enter for 10 seconds yields at most one attempt per crossing and no duplicate hit. The Tabla 37 test of 10 timing attempts shows no reproducible registration error.
- Resolution [OQ-17](16_resolved_questions.md#oq-17-indicator-movement-and-difficulty): One attempt per crossing is final.
- Resolution [product decision 2026-12-05]: The one-attempt-per-crossing limit is superseded. Every press counts; a hit accelerates the sweep and narrows the zone, a miss only resets the streak and keeps the ramp. The GDD acceptance above remains the historical baseline.
- Resolution [BAL-D1, 2026-12-13]: While the elucubración buff is active, one hit per timing-bar crossing resolves and further presses in that crossing are ignored. Outside the buff every press still counts.

### VIB-009 Hit streaks raise dopamine

- Status: Confirmed
- Source: Tabla 14, Tabla 18
- Description: A streak of consecutive hits raises the dopamine of the player. The streak threshold and its limits are configurable balance values.
- Acceptance: Reaching the configured streak length raises the dopamine bar, and a miss resets the streak.

### VIB-010 Stress makes the bar harder

- Status: Confirmed
- Source: Tabla 14, Tabla 18, Tabla 33
- Description: High stress makes vibecoding harder. The game shrinks the effective zone or makes the indicator more demanding. The choice between the two and its magnitude are balance parameters.
- Acceptance: At maximum stress the measured success window is smaller than at minimum stress.
- Resolution [OQ-18](16_resolved_questions.md#oq-18-effect-of-stress-on-the-bar): Estrés of 70 or more narrows the zone to x0.85, and 90 or more to x0.7, with a floor of 8 % of the bar. [BAL-D2, 2026-12-13]: the ramp floors are 0.9 s and 12 %, the penalty applies after the ramp floor, and the final zone floors at 5 % of the bar (see 19_state_modifiers.md section 3).

### VIB-011 Elucubración improves performance

- Status: Confirmed
- Source: Tabla 14, Tabla 18, Figura 5
- Description: While the elucubración buff is active, vibecoding performance improves. The improvement ends when the buff ends.
- Acceptance: A hit during the buff adds more work, or the zone is more favorable, than the same hit without the buff.

### VIB-012 End of a session

- Status: Confirmed
- Source: Tabla 14, Tabla 30
- Description: When the work is complete, the project becomes ready and the session ends or lets the player leave the station. The GDD does not say how the player leaves a session before the work is complete.
- Acceptance: The hit that completes the work sets the project to ready and returns control to the player.
- Resolution [OQ-16](16_resolved_questions.md#oq-16-leaving-a-session-early): The E key leaves the session and keeps all work and quality.

### VIB-013 Work at the 04:00 limit

- Status: Confirmed
- Source: Tabla 14, §2.3.1, §5.2, T06
- Description: At 04:00 the clock stops and sueño reaches its capacity. The player can keep adding work or start a new vibecoding session (#152). The HUD tells the player that sleeping starts the next day.
- Acceptance: T06, revised by #152. A hit at 04:00 or later adds work, and the HUD shows the 04:00 notice.

### VIB-014 The clock runs during a session

- Status: Confirmed
- Source: §2.3.1, Tabla 19
- Description: The world clock keeps running while the player vibecodes. Deadlines and the 04:00 limit apply during the session.
- Acceptance: A 60-second session advances the world clock by the same amount as 60 seconds of exploration.

## Work model

### VIB-015 Work formula

- Status: Proposed
- Source: §2, §2.3.1
- Description: The proposed model is work gained equals base progress times the tool factor, the equipment factor, the attribute factor, and the wellbeing factor. The game caps the result at the remaining work. The game updates quality separately and clamps it between 0 and 100. The formula is a reference for implementation and tests and is not measured data.
- Acceptance: A unit test computes the work of one hit from the five values and matches the game result.
- Resolution [OQ-50](16_resolved_questions.md#oq-50-protagonist-attributes): Work capacity adds 5 % of work per level, up to level 5. Communication adds 0.5 seconds per phrase per level, up to level 3.

### VIB-016 Bounded multipliers in data

- Status: Proposed
- Source: §2.3.1, §3.7
- Description: The multipliers are configured in data. Every multiplier is positive and has limits. No combination produces negative progress or an unbounded multiplier.
- Acceptance: A data file with a zero, negative, or out-of-range multiplier fails validation at load.

### VIB-017 Quality can cost money on a finished dashboard

- Status: Confirmed
- Source: §2.3.1
- Description: An advanced tool completes more units per press, but a bad streak lowers quality. A project can therefore finish with a lower payment because of its quality.
- Acceptance: Two test runs that finish the same contract, one with many misses, pay different amounts.

## Tools

### VIB-018 Four fictional tool levels

- Status: Confirmed
- Source: §2.2, Tabla 10, Tabla 43, Tabla 8
- Description: The game has four tool levels with parody names: level I Optical Studio con Copassanger, level II OpenVibe desde la terminal, level III Vibex, and level IV Pointer con Clawd. The AI agents are fictional and run as a local simulation. Each computer can have multiple tools available. One tool applies per vibecoding session.
- Acceptance: The four tools exist in data with their names and their per-station prices of 80, 150, 300, and 1,000 lucas.
- Resolution [OQ-03](16_resolved_questions.md#oq-03-contingency-mode): A station with no active subscription works at factor 0.5 for the player only, with the level I dashboard style.
- Resolution [OQ-20](16_resolved_questions.md#oq-20-changing-the-tool-of-a-station): The player chooses one available tool in the station panel before starting a session. The unlocks are levels I and II in Freelancer, III in Startup, and IV in Enterprise.

### VIB-019 A higher tool gives three mechanical gains

- Status: Confirmed
- Source: §2.2, Tabla 14
- Description: A higher tool level gives more progress per hit, a more favorable hit zone, and faster generation of the product. These are the only approved mechanical differences. The exact figures are set in tests.
- Acceptance: For each step up in tool level, the configured values for progress per hit, zone tolerance, and generation speed are equal or better.
- Resolution [GDD-D2 `zone_factor`, 2026-12-13]: Zone tolerance is `ToolTierData.zone_factor`, a multiplier of the zone width, PROVISIONAL until R5 signs it: contingency 1.0, I 1.0, II 1.1, III 1.2, IV 1.3. It multiplies the ramped zone before the wellbeing rows and never exceeds the bar.

### VIB-020 Four dashboard styles with one structure

- Status: Confirmed
- Source: §1.3, §2.2, Tabla 10, Figura 2, §4.1, §3.2.2, A27
- Description: The four levels produce the same dashboard structure with a different look. Level I is a light and conventional dashboard. Level II is a dark interface with a monospaced look. Level III adds gradients, rising saturation, and an "AI-Powered" badge. Level IV uses intense gradients and an exaggerated generated look. The reference dashboard is a debt-collection control panel with a side menu, four summary tiles, and seven status cards. The more expensive tools improve efficiency and the surface look and never the variety of the result.
- Acceptance: The four styles render the same tiles in the same layout, and each style matches its row of Tabla 10.

### VIB-021 The tool changes the screen and not the character

- Status: Confirmed
- Source: §2.2, §4.3
- Description: The selected tool changes what appears on the screen of the vibecoder. It does not change the character model. The game identifies each tool level by an icon and by the screen.
- Acceptance: On a computer with levels I and IV available, start one session with each tool. Each session uses the selected tool for its full duration and shows its dashboard. The character and computer models stay the same.
- Resolution [OQ-20](16_resolved_questions.md#oq-20-changing-the-tool-of-a-station): The player chooses one available tool in the station panel before starting a session. The unlocks are levels I and II in Freelancer, III in Startup, and IV in Enterprise.

## Stations

### VIB-022 Each station has its own equipment and available tools

- Status: Confirmed
- Source: §2.2, §2.3.1, §4.2, Tabla 8
- Description: A workstation is a desk with a computer. The player can have multiple workstations. Each station has its own equipment and can offer multiple tools. The computer affects productivity through the equipment factor.
- Acceptance: Two stations with the same tool and different computers produce different work per hit when the equipment factors differ.
- Resolution [OQ-19](16_resolved_questions.md#oq-19-computer-levels): Four computer levels with factors x1.0, x1.25, x1.5, and x2.0.
- Resolution [OQ-20](16_resolved_questions.md#oq-20-changing-the-tool-of-a-station): The selected tool applies for one vibecoding session.

### VIB-023 Physical equipment comes from Ntronix

- Status: Confirmed
- Source: §2.2, Tabla 22, §4.2, A10
- Description: The player upgrades the physical equipment with purchases at Ntronix. Computers of different levels are visibly different. The number of computer levels and their factors are not defined in the GDD.
- Acceptance: A computer bought at Ntronix can be placed as a station, and each level has a distinct model.
- Resolution [OQ-19](16_resolved_questions.md#oq-19-computer-levels): Four computer levels with factors x1.0, x1.25, x1.5, and x2.0.

### VIB-024 Consumables modify performance for a time

- Status: Confirmed
- Source: Tabla 17, §2.8, §3.3.2.2
- Description: A consumed item applies a temporary performance modifier that affects vibecoding. The modifier ends after its duration.
- Acceptance: A hit shortly after consuming an item uses the modified factor, and a hit after the duration uses the base factor.
- Resolution [OQ-30](16_resolved_questions.md#oq-30-consumable-effects): Papas +10 % work for 2 hours. Speedmin +25 % for 2 hours, then estrés +10.

### VIB-025 Vibecoding feedback

- Status: Confirmed
- Source: Tabla 3, Tabla 30, Tabla 34, §5.2
- Description: The session screen shows the dashboard, the timing bar, the progress, and the quality. A hit and a miss each have a short and distinct sound and a visual response. The feedback always matches the action that caused it.
- Acceptance: A tester with the screen recorded can tell each hit from each miss by sound alone and by image alone.
