# Time, workday, and saving (TIM, SAV)

This file lists the requirements for the world clock, the workday, the day change, and persistence. See [the README](README.md) for field meanings.

## World clock

### TIM-001 One central clock at ten minutes per day

- Status: Confirmed
- Source: §2.3.1, Tabla 33, Tabla 43, §7.1
- Description: One game day equals 10 real minutes as a pacing reference. The GDD recommends one central clock for every time-based system. The relation between the waking span and the 10 minutes is a parameter.
- Acceptance: With default settings and no acceleration, the clock completes one game day in the configured real time.
- Resolution [OQ-33](16_resolved_questions.md#oq-33-length-of-the-game-day): 10 real minutes cover 08:00 to 04:00. One game hour is 30 real seconds. The player wakes at 08:00.

### TIM-002 Clock policy per view

- Status: Confirmed
- Source: §2.3.1, Tabla 19; UX-D4
- Description: Amended by UX-D4 (1.1). The clock advances in World, Phone, Computer, Shop, Waste Station, Console Gesture, Meeting, and NPC dialogue. It stops in Title, Cinematic, Pause, Inventory, Office Assignment, Pay Box, and Mission Briefing.
- Acceptance: The clock advances in every clock-running view and stops in every menu-like or cinematic view.

### TIM-003 Visible day cycle

- Status: Confirmed
- Source: §2.3.1, §2.4, §3.1.1, §4.5
- Description: The visible cycle alternates dawn, day, afternoon, and night. The lighting and the ambience of the world follow the clock. The day shows warm light. The night shows the lights of shops and windows.
- Acceptance: The four phases are distinguishable by lighting at their hours.

### TIM-004 The 04:00 limit

- Status: Confirmed
- Source: §2.3.1, Tabla 14, Tabla 19, Tabla 33, Tabla 43, §5.2, T06
- Description: At 04:00 the clock stays at 04:00 until the player sleeps. Sueño reaches its effective capacity. The player can continue an active vibecoding session or start a new one (#152).
- Acceptance: T06, revised by #152. At 04:00 the clock stops, sueño reaches its capacity, vibecoding still adds work, and ScrollTok and the WasteStation do not move the clock.

### TIM-005 Sleeping ends the day

- Status: Confirmed
- Source: §2.3.1, Tabla 17, Tabla 19
- Description: Sleeping ends the workday, applies the rest, runs the day change, saves the game, and can trigger a cinematic. The day begins again with a dawn.
- Acceptance: After sleeping, the day number is one higher, the bars show the rest, and a save exists with the new day.

### TIM-006 Wake hour

- Status: Proposed
- Source: §2.3.1, Tabla 33, Tabla 43
- Description: The wake hour is a parameter. The proposed value is 08:00 of the next morning.
- Acceptance: With the proposed value, the clock reads 08:00 after sleeping.
- Resolution [OQ-33](16_resolved_questions.md#oq-33-length-of-the-game-day): 10 real minutes cover 08:00 to 04:00. One game hour is 30 real seconds. The player wakes at 08:00.

### TIM-007 Day change processing

- Status: Confirmed
- Source: Tabla 19, §7.1
- Description: The day change updates the day, the opportunities, the expired subscriptions, the obligations, and the pending meetings. The day change is an idempotent event: processing the same day twice has the effect of processing it once.
- Acceptance: Replaying the day change of one day against a save leaves the balance, the contracts, and the meetings as after the first run.

### TIM-008 Leisure accelerates time inside the rules

- Status: Confirmed
- Source: Tabla 19, §2.8, Tabla 30, Tabla 33
- Description: ScrollTok and the WasteStation accelerate time. ScrollTok accelerates it progressively the longer the player stays. The acceleration respects contract deadlines and the 04:00 limit. The leisure multiplier is a balance value.
- Acceptance: A contract whose deadline falls inside an accelerated ScrollTok session becomes late at its deadline hour.
- Resolution [OQ-32](16_resolved_questions.md#oq-32-time-multipliers-of-leisure) records the leisure multipliers.

### TIM-009 Pause

- Status: Confirmed
- Source: §2.3.1, Tabla 19, Tabla 30, Tabla 31
- Description: The Esc key opens the pause menu and stops the clock. Losing window focus opens Pause in every view where the clock runs. Resume returns to the interrupted view and keeps movement disabled while NPC dialogue remains open.
- Acceptance: A pause in the middle of a phrase of El Aserrador leaves the remaining time unchanged when the player resumes. Focus loss freezes every clock-running view and resume restores that view.

### TIM-010 Employees leave between 17:00 and 19:00

- Status: Confirmed
- Source: §2.3.1, Tabla 21, Tabla 33, Tabla 43, T06
- Description: Employees leave the office at staggered times between 17:00 and 19:00. No employee works after 19:00. The distribution of departure times is a balance value. The GDD does not define the hour at which employees arrive.
- Acceptance: T06. At 19:01 no employee is at a station and no project receives employee work.
- Resolution [OQ-34](16_resolved_questions.md#oq-34-employee-schedule): Employees start at 09:00 and leave between 17:00 and 19:00 according to discipline.

### TIM-011 No progress outside the session

- Status: Confirmed
- Source: §2.3.1, Tabla 38
- Description: Nothing advances while the game is closed. The game restores the last nightly save. The Enterprise interval counts elapsed game days and ignores real time.
- Acceptance: Closing the game for a real day and loading shows the same day, balance, and project progress as the save.

### TIM-012 The final interval fires once

- Status: Confirmed
- Source: Tabla 19, T10
- Description: Fourteen days after the first access to Enterprise, the clock fires the news and the epilogue a single time.
- Acceptance: T10. The event fires on the day change that completes day 14 and never fires again.

## Saving

### SAV-001 Automatic save when sleeping

- Status: Confirmed
- Source: §2.3.1, §2.5, Tabla 17, Tabla 38, Tabla 43, T07
- Description: The game saves automatically when the player sleeps. The save runs as one coherent transaction at the end of the day, after the game processes the events of that day.
- Acceptance: T07. Sleeping saves the balance, the day, the contracts, and the employees, and an interrupted save leaves the previous save loadable.

### SAV-002 Workday record

- Status: Confirmed
- Source: Tabla 23
- Description: The save holds the day, the hour, the state of the 04:00 block, and the obligations already processed.
- Acceptance: A loaded save restores the four values.

### SAV-003 Company record

- Status: Confirmed
- Source: Tabla 23, §2.5
- Description: The save holds the stage, the purchased buildings, the balance, the policies, the fame, the stations, the assets, and the position of each placed piece of furniture.
- Acceptance: After a load, each placed object is at its saved position and the balance and stage match.

### SAV-004 Contract record

- Status: Confirmed
- Source: Tabla 23, §2.5
- Description: The save holds, for each contract, its identifiers, final conditions, state, work, quality, client, and assignments. It also holds the esteem of each client.
- Acceptance: After a load, each project has the same state, work, quality, and assigned employees.

### SAV-005 Employee record

- Status: Confirmed
- Source: Tabla 23
- Description: The save holds, for each employee, the role, attributes, experience, bars, salary, station, and schedule.
- Acceptance: After a load, each employee has the same attributes, station, and schedule.

### SAV-006 Player record

- Status: Confirmed
- Source: Tabla 23
- Description: The save holds the inventory, the bars, the selected equipment, and the respawn location of the player.
- Acceptance: After a load, the player appears at the respawn location with the same inventory and bars.

### SAV-007 Tutorial record

- Status: Confirmed
- Source: Tabla 23
- Description: The save holds the tutorial milestones: the LinkedOut profile, the first delivery, and the unlock of El Aserrador.
- Acceptance: A load after the unlock does not replay the cinematic or the completed tutorial steps.

### SAV-008 Ending record

- Status: Confirmed
- Source: Tabla 23, §2.5, T10
- Description: The save holds the day and the hour of the first access to Enterprise and the completion flag. The automatic save preserves irreversible milestones.
- Acceptance: T10. A load never clears or moves the Enterprise milestone.

### SAV-009 Versioned save structure

- Status: Proposed
- Source: §2.5
- Description: The save file carries a version of its structure, so that a later build can read or reject an older save in a controlled way.
- Acceptance: The save file contains a version field, and a file with an unknown version produces a clear message.

### SAV-010 Loading repeats no charge

- Status: Confirmed
- Source: §2.5, §5.2, T07
- Description: Loading a save any number of times repeats no charge and no payment. The time, the subscriptions, the employee progress, and the save itself are never duplicated.
- Acceptance: T07. Three consecutive loads of one save give the same balance and the same list of processed obligations.

### SAV-011 Preferences are stored apart

- Status: Proposed
- Source: §2.5
- Description: The audio and sensitivity preferences are stored separately from the game save.
- Acceptance: Starting a new game keeps the volume and sensitivity that the player set.

### SAV-012 The save works on both platforms

- Status: Confirmed
- Source: Tabla 38, §5.2, T11
- Description: Saving and loading work on Windows and on Linux. The team tests load cases on both.
- Acceptance: T11. Start, interaction, save, and exit work in the Windows export and in the Linux export.
