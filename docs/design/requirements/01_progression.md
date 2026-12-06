# Progression and game flow (PRG)

This file lists the requirements for the start of a game, the three stages, stage purchases, and the ending. See [the README](README.md) for field meanings.

## Scope of play

### PRG-001 Single-player experience

- Status: Confirmed
- Source: §1.5.2, §5.6
- Description: The game supports exactly one human player. Employees, clients, vendors, and pedestrians are NPCs driven by local logic. The game has no multiplayer mode, no interaction with other real users, and no connected social service.
- Acceptance: The game runs a full session with no network connection and offers no option that involves another player.

### PRG-002 Three sequential stages on one shared street

- Status: Confirmed
- Source: §1.5, Tabla 4, §3, §3.1.2, §3.3
- Description: The game has three stages in a fixed order: Freelancer, Startup, and Enterprise. The stages are not separate levels. All three share the same street and differ in scale, capacity, pace, and autonomy. The player cannot jump from Freelancer to Enterprise.
- Acceptance: The Enterprise door refuses the purchase while the player is in Freelancer, even with 100,000 lucas or more.

### PRG-003 Complete core loop

- Status: Confirmed
- Source: §1.4, Tabla 3, Figura 1
- Description: The player can run the full contract loop: get a contract, negotiate its conditions when El Aserrador is unlocked, develop the dashboard, keep wellbeing under control, check the deadline, deliver, collect, and reinvest. Three nested loops feed each other. The moment loop is observe the zone, press Enter or complete a word, read the feedback, and attend the bars. The contract loop is get an offer, negotiate and develop, deliver and collect, and reinvest. The company loop is accumulate capital, buy and hire, automate and ascend, and reach Enterprise plus 14 days. Progress closes the contract, the payment funds the expansion, and the story closes the game.
- Acceptance: A tester completes each loop step in one session without a debug tool.

### PRG-004 Later stages add management to the loop

- Status: Confirmed
- Source: §1.4, Tabla 3, §3.3.3
- Description: Startup and Enterprise add hiring, equipment, supervision, and automation to the core loop. Delegation changes the challenge from individual execution to coordination of resources. The challenge does not disappear. In Freelancer the challenge is individual execution with a debt. In Startup the challenge is the balance between capacity and costs. In Enterprise the challenge is the efficiency of the policies and the continuity of the business.
- Acceptance: In Startup a project can reach the ready state with zero vibecoding hits by the player.

### PRG-005 The player can always work by hand

- Status: Confirmed
- Source: §1.4, §2.3.2, §3.3.7
- Description: The player can sit at a station and develop a project in every stage, including Enterprise. The game never removes manual work as an option, so a player who loses staff or tools can rebuild the operation.
- Acceptance: In Enterprise, with no employees and no paid tool, the player completes a contract by hand.

### PRG-006 Player-controlled pace and no fixed game length

- Status: Confirmed
- Source: §1.5, Tabla 4, §3, §3.7
- Description: The player decides when to advance. No timer forces a stage change before Enterprise. The GDD fixes no total game duration. The only forced event is the ending that follows the first access to Enterprise.
- Acceptance: A save that stays in Freelancer for 50 game days triggers no forced progression event.

### PRG-007 One difficulty and recoverable errors

- Status: Confirmed
- Source: §2.6, §3.5, §5.1
- Description: The game has one difficulty. It offers no difficulty modes. Every error is recoverable. An economic error costs capacity and time and never ends the game.
- Acceptance: The options menu has no difficulty setting. No sequence of economic errors produces a Game Over screen.

### PRG-008 Objectives by horizon

- Status: Confirmed
- Source: §1.2, Tabla 2
- Description: The design gives the player an objective at four horizons. In seconds, the player vibecodes, negotiates, and manages wellbeing. In minutes or days, the player completes dashboards, collects, and preserves esteem. Across the game, the player reaches Startup and Enterprise, automates, and lives the 14 final days. In the story, the player witnesses the fall of Admiria and the epilogue at D2. Money is a means to buy operating capacity. A financial score does not close the game.
- Acceptance: Each horizon has at least one observable feedback: progress or a bar change, a payment, a stage purchase, and the ending sequence.

### PRG-009 Primary objective of each stage

- Status: Confirmed
- Source: §3.3.1, §3.3.1.1, Tabla 27, Tabla 28, Tabla 29
- Description: In Freelancer the player learns to accept and deliver commissions, keeps performance up, and gathers 5,000 lucas. In Startup the player furnishes the building, installs stations, hires, assigns projects, and gathers 100,000 lucas. In Enterprise the player expands the operation, uses automation as they prefer, and continues until the 14-day interval ends. The ending requires no minimum balance and no active staff.
- Acceptance: Each stage can be completed by meeting only its primary objective.

### PRG-010 Secondary objectives are optional

- Status: Confirmed
- Source: §3.3.1.2, §3.3.4, §2.6
- Description: The secondary objectives are to recover esteem, upgrade tools and equipment, buy phones and vapers, decorate interiors, install showers, unlock songs, keep employees, and try workday strategies. No recreational purchase is needed to finish the game. Leisure, decoration, and object purchases are optional decisions and never mandatory missions. The systems allow several strategies and impose no single optimal one.
- Acceptance: A playthrough that buys no recreational item reaches the credits.

### PRG-011 Explicit and implicit rewards

- Status: Confirmed
- Source: §3.3.2, §3.3.2.1, §3.3.2.2
- Description: The explicit rewards are lucas for contracts, esteem gains, assets, extra stations, new tool levels, access to buildings, and automation. Consumables and leisure give temporary performance changes. The implicit rewards are independence, prestige, more attractive contracts, the satisfaction of arranging a space, the humor of the dialogue, and less manual work. The changing look of the dashboards gives visual feedback of progress while the product stays functionally the same.
- Acceptance: Each explicit reward listed here exists as a game effect that the player can observe.

## Start of a game

### PRG-012 Initial state of a new game

- Status: Confirmed
- Source: §1.1, §2.2, §2.3, Tabla 11, Tabla 12, Tabla 43, Figura 9, T01
- Description: A new game starts in Freelancer at no cost. The player owns a small one-room house, a basic laptop, and a balance of −80 lucas. The −80 is the debt for an AI subscription. It replaces the positive savings and the education credit of earlier documents. The player has no available money. Communication and work capacity start at a base level.
- Acceptance: T01. After the introduction, the HUD shows −80 lucas and the player can use the initial station to work.

### PRG-013 No health attribute and no death

- Status: Confirmed
- Source: §2.2, §2.3.1
- Description: The protagonist has no physical health attribute. The protagonist cannot die of hunger or of any other cause. Poor wellbeing lowers performance and social interaction. It never removes the ability to finish the game.
- Acceptance: A game day with every unfavorable bar at its worst value and no food eaten ends without a death or a Game Over.

## Stage purchases

### PRG-014 A fixed fee is the only ascent condition

- Status: Confirmed
- Source: §1, §2.3, Tabla 11, Tabla 33, Tabla 43, T05
- Description: The only economic condition to ascend is to hold the fixed fee of the next stage. Startup costs 5,000 lucas. Enterprise costs 100,000 lucas. The game requires no minimum number of clients, no accumulated income, and no other goal. Both fees are fixed by design.
- Acceptance: T05. A test save with exactly 5,000 lucas and one delivered contract can buy Startup.

### PRG-015 Physical purchase at the building door

- Status: Confirmed
- Source: §2.2, §2.3, Tabla 17, Tabla 11, T05
- Description: The player buys a stage by walking to the door of the next building and interacting with it. The purchase requires the previous stage and a balance at or above the fee. The purchase deducts the fee once, unlocks the building, and unlocks the higher purchase categories.
- Acceptance: T05. The purchase deducts exactly 5,000 or 100,000 lucas, charges once even with repeated input, and opens the building interior. A door with unmet requirements charges nothing and tells the player what is missing.

### PRG-016 Ascent grants an empty building

- Status: Confirmed
- Source: §2.2, §3.3.2.2, §4.6, Figura 10, Figura 11
- Description: A stage purchase grants access to an empty building. It includes no furniture and no stations. The fee unlocks better product categories for purchase. The player buys and places every station and decoration.
- Acceptance: The first entry into Startup or Enterprise shows floors with no placed furniture.

### PRG-017 Ascent without an operating reserve is allowed

- Status: Confirmed
- Source: Tabla 12
- Description: A player whose balance covers the fee but leaves no reserve can still ascend. The player takes the risk of not sustaining the staff afterwards. The game does not block or warn against the purchase for that reason.
- Acceptance: A purchase that leaves the balance at 0 lucas succeeds.

### PRG-018 No stage regression and no loss of buildings

- Status: Confirmed
- Source: §2.3, Tabla 43
- Description: Debt never moves the player back to an earlier stage and never removes a purchased building. A player who cannot pay employees or agents loses productivity and must do tasks personally again.
- Acceptance: A save with a large negative balance in Enterprise keeps both company buildings accessible.

### PRG-019 No access to interiors that are not purchased

- Status: Confirmed
- Source: §3.1.2, §3.1
- Description: The interiors of the Startup and Enterprise buildings are closed until the player buys them. After the purchase the player can enter and furnish them freely.
- Acceptance: Before the purchase, no route lets the player stand inside the Startup or Enterprise interior.

## Ending

### PRG-020 First access to Enterprise starts a 14-day interval

- Status: Confirmed
- Source: §1.2, §2.3, Tabla 19, Tabla 23, Tabla 33, Tabla 43, T10
- Description: The first access to Enterprise records its day and hour as a milestone and starts an interval of 14 game days. The interval is irreversible. Economic problems, staff loss, and reloads never restart or extend it. The game measures the interval in elapsed game days. Real time outside the session does not count.
- Acceptance: T10. The save file holds the milestone after the purchase, and the milestone value never changes afterwards.

### PRG-021 The ending fires once and cannot be avoided

- Status: Confirmed
- Source: §1, §1.2, §2.3, §3.3.1.1, Tabla 19, T10
- Description: When the 14 days end, the game fires the final sequence and the credits one time. The trigger ignores the balance, the state of the contracts, and the staff. The player cannot avoid the ending by accumulating money. A lost contract is recoverable. The narrative ending is not.
- Acceptance: T10. Test saves with a negative balance, with a high balance, and with no employees all reach the same ending on day 14, and a reload after the ending does not fire it again.

### PRG-022 The countdown stays hidden

- Status: Confirmed
- Source: §1.2, §3.2.1, §4.3, Tabla 25, Tabla 29, Tabla 33, Tabla 35, Tabla 43
- Description: The game never shows the Enterprise deadline. It shows no counter, no warning, and no early sign of crisis. Enterprise has no mandatory celebration, no prize, and no threat music. For 14 days contracts, purchases, and routines continue as normal. Success must look stable until it collapses.
- Acceptance: A review of every screen, notification, and audio cue in Enterprise finds no reference to the remaining days.

### PRG-023 The game closes after the credits

- Status: Proposed
- Source: §2.3, Tabla 23
- Description: The end of the story ends the game. After the credits the game returns to the main menu. The return to the menu is a proposed behavior. The save keeps a completion flag.
- Acceptance: After the credits the main menu appears and the save reports the game as finished.
- Resolution [OQ-35](16_resolved_questions.md#oq-35-after-the-credits): A finished save cannot be continued. A new game replaces it after a confirmation. Provisional.

## Genre

### PRG-024 Management simulation with direct agency

- Status: Confirmed
- Source: §1, §1.5.1, §1.3
- Description: VibeLiving is a satirical first-person management simulation, or tycoon, with elements of everyday-life simulation, a local open world, and incremental progression. The management of capital and staff decides growth. Physical interaction and the two minigames of precision and language keep the agency of the player. Satire is a narrative and artistic approach and does not replace the genre. The game combines people management, verbal negotiation, wellbeing, and automation.
- Acceptance: The four systems of people management, negotiation, wellbeing, and automation exist in the same build.

## Chapter flows

### PRG-025 Freelancer chapter flow

- Status: Confirmed
- Source: §3.3.5, Tabla 27, §3.3.7
- Description: The route of Freelancer goes from the one-room house to the street, to the shops and clients, and back to the computer and the bed. The flow is introduction, LinkedOut, first offer in Mensajes (Chateo), dashboard, delivery, sleep, unlock of El Aserrador, repeat and save money, and the Startup door. The challenges are the negative initial balance, individual work, the first negotiation, sleep, and deadlines. The special zones are the bed and the shower in the house, D2, Ntronix, and the street. The experience is discovery, gradual learning, direct control, and a tolerant difficulty, with an immediate understanding of the loop and satisfaction from the first income.
- Acceptance: A tester follows the flow in order from a new game to the Startup door.

### PRG-026 Startup chapter flow

- Status: Confirmed
- Source: §3.3.5, Tabla 28, §3.3.7
- Description: The route of Startup is the empty building of two floors, where the player arranges stations, tables, and circulation by the stairs. The flow is buy the building, buy furniture, install stations, hire, assign, supervise, deliver and collect, reinvest, and the Enterprise door. The challenges are payroll, subscriptions per station, daily meetings, distracted employees, and resignations. The special zones are the work rooms, the meeting table, the stairs, and the shops. The experience is the change from individual work to coordination, with the humor of supervision.
- Acceptance: A tester follows the flow in order from the Startup purchase to the Enterprise door.

### PRG-027 Enterprise chapter flow

- Status: Confirmed
- Source: §3.3.5, Tabla 29, §3.3.7
- Description: The route of Enterprise is the empty building of three floors with stairs, more surface, and free decoration. The flow is buy the building, furnish, hire and assign, set policies, supervise or enjoy free time, the Admiria news, the D2 epilogue, and the credits. The challenges are the costs of scale, autonomous errors, and the risk of losing staff and tools. The special zones are the three office floors, the house, D2, and Ntronix. The experience is exponential growth and a false stability with an ironic final break.
- Acceptance: A tester follows the flow in order from the Enterprise purchase to the credits.

## Protagonist data

### PRG-028 Protagonist attributes

- Status: Resolved
- Source: §2.1, Tabla 8, §2.2
- Description: The avatar has a position, an orientation, a stage, money, an inventory, a communication attribute, a work capacity, the four bars, and temporary states. Communication and work capacity start at a base level. The GDD does not say what the communication attribute changes or whether either attribute grows.
- Acceptance: The data and the rules define the effect and the growth of both attributes, or record that they are constants.
- Resolution [OQ-50](16_resolved_questions.md#oq-50-protagonist-attributes): Work capacity adds 5 % of work per level, up to level 5. Communication adds 0.5 seconds per phrase per level, up to level 3. Provisional.
