# Employees, automation, and NPC behavior (EMP, AUT, NPC)

This file lists the requirements for hired staff, the Enterprise policies, and the behavior of every other NPC. See [the README](README.md) for field meanings.

## Staff

### EMP-001 Hiring capacity depends on stations

- Status: Confirmed
- Source: §2.3.2, Tabla 25, Tabla 32, S06
- Description: The player can hire employees from Startup onward. The hiring capacity depends on the stations that are installed and free. The game sets no fixed limit of five or fifteen employees. The GDD does not define where the player hires or how candidates appear.
- Acceptance: With 3 free stations the player can hire 3 employees, and the fourth hire is refused until another station is free.
- Resolution [OQ-36](16_resolved_questions.md#oq-36-hiring): The team view of Crews lists 3 candidates per day. Hiring needs a free station and has no up-front cost.

### EMP-002 Roles

- Status: Confirmed
- Source: §2.3.2, Tabla 8
- Description: An employee can work in development, coordination, or commercial acquisition. The specialization affects the priorities of the employee. The GDD does not detail the behavior of the coordination and acquisition roles.
- Acceptance: Each employee has one role in data, and each role has a defined behavior.
- Resolution [OQ-37](16_resolved_questions.md#oq-37-coordination-and-acquisition-roles): Acquisition and coordination employees appear from Enterprise. They run the policies and produce no work units.

### EMP-003 Levels

- Status: Confirmed
- Source: §2.3.2, Tabla 20
- Description: An employee is junior, intermediate, or senior. The level affects performance, decisions, and salary.
- Acceptance: A senior and a junior with the same role differ in salary and base productivity.
- Resolution [OQ-04](16_resolved_questions.md#oq-04-salaries-settlement-and-unpaid-payroll): Salaries are 150, 300, and 550 lucas per day for junior, intermediate, and senior, settled through each seated employee's prepaid pay box in physical offices (GDD-D1; auto-funded by an Enterprise operations administrator when present).
- Resolution [OQ-36](16_resolved_questions.md#oq-36-hiring): Startup offers juniors and intermediates. Seniors appear from Enterprise.

### EMP-004 Humorous archetypes

- Status: Proposed
- Source: §2.3.2, Tabla 26
- Description: The proposed archetypes are the enthusiastic junior, the exhausted senior, the expert at looking productive, and the coordinator obsessed with meetings. They are configuration examples and not modeled characters.
- Acceptance: The employee data defines at least these four archetypes as attribute presets.
- Resolution [OQ-36](16_resolved_questions.md#oq-36-hiring): Candidates come from the archetype presets.

### EMP-005 Employee attributes

- Status: Confirmed
- Source: §2.3.2, Tabla 20, Tabla 8
- Description: Each employee has experience and level, productivity, social skill, discipline, salary, the four bars, and a dependence on ScrollTok. Productivity is the base work per unit of time. Social skill is the probability of resolving a meeting or a negotiation. Discipline is the tendency to keep working without supervision. The dependence on ScrollTok is the tendency to get distracted when the boss is absent. The bars modify performance, behavior, and permanence.
- Acceptance: Each attribute exists in the employee data and changes the behavior that this description assigns to it.
- Resolution [OQ-34](16_resolved_questions.md#oq-34-employee-schedule): Discipline sets the departure time, from 17:00 to 19:00 in steps of 30 minutes.

### EMP-006 One valid station per employee

- Status: Confirmed
- Source: §2.3.2, §5.2
- Description: Each employee has one valid station. An employee with no valid station produces nothing.
- Acceptance: Selling the station of an employee stops that employee's production at once.

### EMP-007 Interaction with an employee

- Status: Confirmed
- Source: Tabla 17, Tabla 30
- Description: The player interacts with a hired employee to check the employee's state, assign a task, or fire the employee.
- Acceptance: The three actions are available from the employee interaction.

### EMP-008 Assignment to projects

- Status: Confirmed
- Source: §2.3.2, Tabla 9, Tabla 13
- Description: An assigned employee advances the project during the employee's workday. In the first version each employee works on one project at a time, as a simplification. Several employees can work on the same project.
- Acceptance: Assigning an employee to a second project removes the first assignment, and two employees on one project both add work to it.

### EMP-009 Conditions for production

- Status: Confirmed
- Source: §2.3.2, §5.2, Tabla 21
- Description: An employee produces only during the workday, with a valid station, and with an assigned project. Automation never works outside working hours and never with a station that does not exist.
- Acceptance: An employee with no project, with no station, or outside the workday adds zero work in each of the three cases.
- Resolution [OQ-03](16_resolved_questions.md#oq-03-contingency-mode): A developer cannot produce at a station with no active subscription.

### EMP-010 Employee productivity formula

- Status: Resolved
- Source: §2.3.2
- Description: The proposed model is productivity per interval equals base productivity times the tool, equipment, experience, wellbeing, and state factors. The state factor for distraction is lower than the state factor for observed work.
- Acceptance: A unit test computes the work of one interval from the six values and matches the game result.
- Resolution [OQ-39](16_resolved_questions.md#oq-39-employee-bars): The state factors are 1.1 for observed work, 1.0 for unobserved work, and 0.1 for distraction.
- Resolution (GDD-D3, 2026-12-14, PROVISIONAL): One shared rate function computes work per hour for both production and project ETA as `work_units_per_hour x tool x equipment x (productivity / level_reference) x experience_factor x wellbeing_factor x state_factor`, with data in `game/gameplay/company/employee_vitals_config.tres`:
  - `experience_factor = 1 + 0.25 * min(experience / 40, 1)` (`experience_factor_cap = 0.25`, `experience_hours_to_cap = 40.0`).
  - `wellbeing_factor = 0.9` while `stress >= 70` (`stressed_productivity_threshold = 70.0`, `stressed_productivity_factor = 0.9`), multiplied by the rumination `x1.5` buff when active.
  - `Sueño` is display-only for staff productivity (rises during the workday and resets at night, with no productivity penalty).

### EMP-011 Experience grows with work

- Status: Confirmed
- Source: §2.3.2, Tabla 20
- Description: The experience of an employee rises while the employee works. It does not rise while the employee sits idle.
- Acceptance: An employee with no assignment gains no experience over a workday.

### EMP-012 Employee quality contribution

- Status: Resolved
- Source: Tabla 13
- Description: The contract transitions say that work by the player or by an assigned employee produces progress and possible changes of quality. The GDD does not define how an employee raises or lowers the quality of a project.
- Acceptance: The data and the rules state how employee work changes quality, and a test covers the rule.
- Resolution [OQ-38](16_resolved_questions.md#oq-38-employee-effect-on-quality): Per workday and employee: quality -2 after a mostly distracted or stressed day, +1 for a calm senior, otherwise 0.
- Amendment (BAL-D5 A, 2026-12-14): Employee working hours add no per-tier AI quality bonus; project quality changes from staff work occur exclusively through the OQ-38 day-close settlement.

## Behavior

### EMP-013 Employee behavior states

- Status: Confirmed
- Source: §2.3.2, Figura 6, Tabla 21
- Description: An employee who is assigned and inside the workday enters the working state. From there the employee can move to ScrollTok while the boss is absent, then to a startle when the boss walks up, then to observed work. An employee leaves the working state at the end of the workday. Stress or non-payment leads to resignation or dismissal. When the boss leaves, the employee evaluates discipline, stress, and distractions again.
- Acceptance: A test observes each state and each transition of Figura 6 for one employee.

### EMP-014 Distraction when the boss is absent

- Status: Confirmed
- Source: §2.3.2, Tabla 21, §4.1, A20
- Description: When the player is not in the room, an employee can become distracted. The distracted employee rests the head on the left arm on the desk, looks at a phone under the table, and sits hunched. The employee's computer keeps showing the dashboard. The decision uses discipline, stress, and the dependence on ScrollTok.
- Acceptance: With the player outside the room, a low-discipline employee enters the distracted pose and produces at the distraction factor.
- Resolution [OQ-39](16_resolved_questions.md#oq-39-employee-bars): An unobserved employee is distracted with a chance of 20 % plus 0.6 per point of ScrollTok dependence, minus 0.6 per point of discipline, plus 30 when dopamina is below 25.

### EMP-015 Startle and return to work

- Status: Confirmed
- Source: §2.3.2, Tabla 21, Tabla 25, S07, T08, Tabla 37
- Description: When the player walks within a few horizontal metres of a distracted employee on the same floor, the employee is startled, puts the phone away, and returns to work in front of the boss. Entering the room alone is not enough. The change raises productivity above the distracted level.
- Acceptance: T08. Walking up to the employee triggers the reaction and raises the measured productivity of the employee. In the Tabla 37 test, 4 of 5 testers explain the relation between supervision and productivity.

### EMP-016 Presence is detected by proximity on the same floor

- Status: Confirmed
- Source: §2.3.2
- Description: The game decides a startle by the horizontal distance between the player and the employee, on the same floor. Vertical distance never adds to that range, so the boss on another floor does not scare anyone. Room membership still decides observation and the productivity factor.
- Acceptance: A player within a few horizontal metres on the same floor triggers the startle. A player on another floor directly above does not. A player across the room, beyond the range, does not.

### EMP-017 Resignation from stress

- Status: Confirmed
- Source: §2.3.2, Tabla 18, Tabla 21, Figura 6
- Description: Excessive stress can make an employee resign. The employee evaluates continuity at extreme stress. A resignation keeps the work the employee already produced, releases the assignment, and frees the station.
- Acceptance: After a resignation, the project keeps its `work_done`, the employee is off the assignment list, and the station accepts a new hire.
- Resolution [OQ-39](16_resolved_questions.md#oq-39-employee-bars): At a day change, estrés of 85 or more gives a 50 % chance of resignation, and estrés of 100 makes it certain.

### EMP-018 Dismissal

- Status: Confirmed
- Source: §2.3.2, Tabla 17, Figura 6
- Description: The player can fire an employee. The freed station can be reused.
- Acceptance: A fired employee stops costing salary from the next settlement, and the station is free.

### EMP-019 No explicit moral choice

- Status: Confirmed
- Source: §3.2.1
- Description: The player can manage the team with care or with pressure. The game offers no explicit moral choice, and the management style does not alter the ending.
- Acceptance: No dialogue asks the player to choose a management morality, and both styles reach the same ending.

### EMP-020 Employee bar dynamics

- Status: Resolved
- Source: §2.3.1, Tabla 18, Tabla 20
- Description: Each employee has the four bars, and estrés affects resignation. The GDD does not define how the bars of an employee rise and fall during the workday or between days.
- Acceptance: The data and the rules define the sources and sinks of each employee bar.
- Resolution [OQ-39](16_resolved_questions.md#oq-39-employee-bars): Estrés rises with work, late projects, startles, and unpaid days. Estrés of 85 or more can cause a resignation at the day change. Per GDD-D3, estrés >= 70 applies a `x0.9` wellbeing factor to productivity and Sueño is display-only.

## Automation in Enterprise

### AUT-001 Delegation through policies

- Status: Confirmed
- Source: §2.3.2, Tabla 29, Tabla 30, Tabla 32
- Description: In Enterprise the player can delegate the acquisition of contracts and the assignments through policies. The founder can also keep operating as in Startup. Enterprise differs mainly in the physical scale of the building and in this option to delegate.
- Acceptance: With policies enabled, an offer is accepted and assigned with no action from the player.
- Resolution [OQ-37](16_resolved_questions.md#oq-37-coordination-and-acquisition-roles): Acquisition and coordination employees appear from Enterprise. They run the policies and produce no work units.

### AUT-002 Four proposed policies

- Status: Proposed
- Source: §2.3.2
- Description: The proposed policies are a minimum profitability, a viable deadline, a maximum difficulty, and a reserve of stations.
- Acceptance: The policy screen lets the player set the four values.

### AUT-003 Policies filter contracts and employees can err

- Status: Confirmed
- Source: §2.3.2, Tabla 21, Tabla 29
- Description: The system accepts only contracts that satisfy the policies. The responsible employee applies the policies with the employee's attributes. Attributes and debuffs can cause errors: the employee accepts, assigns, or discards wrongly.
- Acceptance: With strict policies, no accepted contract violates them when the responsible employee has no debuff. With a strong debuff, the log shows at least one wrong decision over many offers.
- Resolution [OQ-41](16_resolved_questions.md#oq-41-policy-errors-in-enterprise): The acquisition and coordination employees with the highest social skill decide. The error chance runs from 5 % to 50 % with stress and distraction.

### AUT-004 The player can always intervene

- Status: Confirmed
- Source: §2.3.2, §3.3.7
- Description: The player can change the policies, reject opportunities, and return to manual development at any time.
- Acceptance: The player rejects an offer that the policies would accept, and the offer is not taken.

### AUT-005 No Enterprise-only activity

- Status: Confirmed
- Source: §2.3.2, Tabla 43
- Description: Enterprise requires no exclusive activity and no award campaign. The continuity of a routine that looks successful is part of the construction of the ending.
- Acceptance: Enterprise adds no mandatory mission beyond the systems of Startup and the policies.

### AUT-006 Project work is automated from Startup

- Status: Resolved
- Source: Tabla 28, §3.6
- Description: The Startup chapter lists "automate project work" as a secondary objective. The GDD does not say what that automation is. The reading of this catalog is that Startup automation is the work that assigned employees do on projects, and that the policies for acquisition and assignment appear with Enterprise. The reading needs confirmation.
- Acceptance: Under this reading, an assigned employee in Startup completes a project without player input, and no policy screen is available.
- Resolution [OQ-40](16_resolved_questions.md#oq-40-automation-in-startup): Startup automation is only the work of assigned employees.

## Other NPC behavior

### NPC-001 NPC behavior is local simulation

- Status: Confirmed
- Source: §2.3.2, §1.5.3, Tabla 38, Tabla 41
- Description: The artificial intelligence of the NPCs is simulated behavior that runs locally. It executes no external generative model. The vibecoding tools are fictional content.
- Acceptance: Every NPC behavior works with the network disabled.

### NPC-002 Clients and shareholders

- Status: Confirmed
- Source: §2.3.2, Tabla 8, Tabla 21, Tabla 26
- Description: Commercial NPCs have an identity, an esteem, a catalog, contract conditions, and an availability. They take part in offers and meetings. Clients generate offers according to the catalog, the esteem, and the stage.
- Acceptance: Each client in data has the five properties and can appear in an offer and in a meeting.

### NPC-003 Vendors

- Status: Confirmed
- Source: §2.3.2, §2.4, Tabla 8, Tabla 26
- Description: Vendors attend the transactions of their shops. A vendor shows products according to the unlocks of the player.
- Acceptance: The Ntronix vendor shows more products after the Startup purchase than before it.

### NPC-004 Pedestrians

- Status: Confirmed
- Source: §2.3.2, Tabla 8, §2.4, Tabla 26
- Description: Pedestrians follow a random ambient route with a walking animation. They have no playable interaction. They exist to give life to the neighborhood.
- Acceptance: The interaction prompt never appears on a pedestrian.

### NPC-005 NPC reactions follow player decisions

- Status: Confirmed
- Source: §5.6, Tabla 21
- Description: Clients, vendors, and employees react to contracts, quality, and supervision. The player must perceive a causal relation between a decision and the NPC response.
- Acceptance: In a playtest, testers link a client response to the quality or the lateness of the last delivery.
