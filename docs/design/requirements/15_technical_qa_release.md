# Technical, evaluation, and release requirements (TEC, QAS, REL)

This file lists the non-gameplay requirements: platform, architecture, technical acceptance, the playability evaluation, distribution, marketing, and legal limits. See [the README](README.md) for field meanings.

## Platform and technology

### TEC-001 Windows and Linux

- Status: Confirmed
- Source: §1.5.3, Tabla 38, §5.2, T11
- Description: The game targets PC with Windows and Linux. The team tests input, saving, performance, and export on both systems.
- Acceptance: T11. Start, interaction, save, and exit work in the Windows export and in the Linux export.

### TEC-002 Local execution with no external AI

- Status: Confirmed
- Source: §1.5.3, Tabla 38, §2.3.1
- Description: The game runs locally. It depends on no external AI service to resolve projects, generate phrases, or simulate employees. It calls no language-model API at run time. Contracts, phrases, and resources are local data. No game event depends on a real internet failure.
- Acceptance: The exported build completes a contract, a meeting, and a workday with the network disabled, and a traffic capture shows no outgoing request.

### TEC-003 Godot 4.x and Blender

- Status: Resolved
- Source: §1.7, Tabla 6, Tabla 38, §7.1
- Description: The tools are Godot 4.x, Blender, Git with GitHub, and resource generation with AI. The exact Godot version is pending confirmation against `project.godot` or with the team before export. The team mentioned version 4.7, and the GDD does not confirm it. The GDD fixes no renderer.
- Acceptance: The repository records the exact engine version and the renderer, and both exports use them.
- Resolution [OQ-46](16_resolved_questions.md#oq-46-engine-version-and-renderer): `project.godot` declares Godot 4.7 with the Compatibility renderer.

### TEC-004 Module layout by ownership area

- Status: Proposed
- Source: §7.1, §1.7, Tabla 7, §2.7
- Description: The proposed architecture follows the ownership areas. `game/app` and `game/core` coordinate startup, global state, time, and persistence. `game/gameplay` holds the rules of contracts, wellbeing, economy, and employees. `game/world` holds the 3D scenes and objects. `game/presentation` holds the HUD, the applications, and the feedback. `game/content` holds data, texts, and resources. `docs`, `tests`, and `tools` support design, integration, and validation. The roles R1 to R5 own these areas. The GDD marks the nominal assignment of R1, R3, and R5 as pending confirmation.
- Acceptance: Each system of this catalog lives in the area that this description assigns to it.
- Resolution [OQ-47](16_resolved_questions.md#oq-47-holders-of-r1-r3-and-r5): `docs/roles_and_ownership.md` assigns R1 to `Cruz1122`, R3 to `juanDiegoR63`, and R5 to `altamayo02`.

### TEC-005 Structural rules

- Status: Proposed
- Source: §7.1, §5.2
- Description: The GDD recommends four structural rules: one central clock, idempotent events for charges and day changes, stable identifiers for entities, and balance configuration separate from presentation.
- Acceptance: A code review finds one clock source, and replaying a charge event or a day change event has no second effect.

### TEC-006 Minimum requirements validated on real machines

- Status: Confirmed
- Source: §1.5.3, Tabla 38
- Description: The team validates the minimum requirements on real machines before publishing. The GDD reports no confirmed performance result and no confirmed rating.
- Acceptance: A record states the minimum machine on which each export was run.

### TEC-007 Zero budget

- Status: Confirmed
- Source: §1.7, Tabla 6, Tabla 38, §7.2
- Description: The planned direct spend is 0 COP. The team uses its own resources, generated resources, or resources with a compatible license. The project takes no paid dependency.
- Acceptance: The dependency and asset lists contain no paid item.

### TEC-008 Spanish first

- Status: Confirmed
- Source: §1.6
- Description: Spanish is the main language of the game. An English localization is a possible later addition with low priority.
- Acceptance: Every player-facing text exists in Spanish.

### TEC-009 Technical acceptance cases

- Status: Confirmed
- Source: Tabla 39, T01, T02, T03, T04, T05, T06, T07, T08, T09, T10, T11
- Description: The GDD defines eleven priority technical tests. T01 covers the start and the first contract. T02 covers timing. T03 covers El Aserrador. T04 covers subscriptions. T05 covers ascents. T06 covers the workday. T07 covers saving. T08 covers supervision. T09 covers elucubración. T10 covers the ending. T11 covers the exports. This catalog attaches each test to the requirements it verifies.
- Acceptance: Each of the eleven tests has an executed record with its expected result.

### TEC-010 Integration order

- Status: Proposed
- Source: §7, §7.1, Tabla 38, Tabla 40
- Description: The recommended integration order has four steps. First: start, contract, delivery, and rest. Second: ascents, employees, and tools. Third: wellbeing, applications, narrative, and ending. Fourth: tests, exports, and variety of content. The team integrates the loops and the narrative ending early, before polishing variety. The proposed split of 30 person-hours is 6 for R1, 8 for R2, 6 for R3, 6 for R4, and 4 for R5, and each figure doubles in the 60-hour case. The split is a planning limit and not a reliable estimate.
- Acceptance: The first integrated build plays step one end to end before work on step three starts.
- Resolution [OQ-48](16_resolved_questions.md#oq-48-scope-under-schedule-risk): The goal stays the whole game. If the date cannot be met, the core loop, both stage purchases, employees, tools, and the ending stay, and optional systems are cut in a fixed order. Provisional.

### TEC-011 Measured response, stability, and save coherence

- Status: Proposed
- Source: §5.2
- Description: The GDD recommends measuring response times, scene stability, and save coherence on both target platforms.
- Acceptance: A test record exists for each platform with the three measurements.

## Playability evaluation

### QAS-001 Formative test with five people

- Status: Proposed
- Source: §5, Tabla 37
- Description: The team runs a formative test with five people: two technology students, one professional or advanced student, one regular player of management games, and one person with no programming knowledge. The profiles are recruitment criteria. Sessions last 20 to 30 minutes with guided tasks and observation. The team collects observations, errors, time per task, and a short questionnaire on a 1 to 5 scale. The team reports no result before running the tests.
- Acceptance: Five session records exist, one per profile slot.

### QAS-002 Prepared save for Enterprise and the ending

- Status: Proposed
- Source: §5
- Description: To verify Enterprise and the ending, the team can use a prepared test save. The prepared save must not alter the experience of a normal game.
- Acceptance: A prepared save reaches the ending in a session, and a normal build exposes no shortcut to it.

### QAS-003 Eight evaluation tasks

- Status: Proposed
- Source: Tabla 37, §5.1, §5.2, §5.3, §5.4, §5.5, §5.6
- Description: The evaluation has eight tasks with an indicator and an initial acceptance criterion. Intrinsic: complete the first contract, and 4 of 5 finish and tell progress from quality. Mechanical: make 10 timing attempts with no reproducible registration error. Interactive: use the phone, buy, and sleep, and 4 of 5 need no extra help. Artistic: explore the street and watch NPCs, and 4 of 5 identify the function of the key spaces. Intrapersonal: negotiate, collect, and reinvest, with a median of at least 4 for the wish to continue. Simulated social: watch an employee on entering and leaving, and 4 of 5 understand the change. Accessibility: negotiate with no technical knowledge, and the non-technical player passes the first meeting. Narrative: watch the ending after a test game, and the tester identifies technological dependence and the fragility of the effort.
- Acceptance: The evaluation report gives a result for each of the eight criteria.

### QAS-004 Questionnaire

- Status: Proposed
- Source: §5
- Description: The questionnaire can include six items rated from 1, total disagreement, to 5, total agreement, followed by open comments: "Entendí qué debía hacer", "Los controles respondieron como esperaba", "Comprendí las consecuencias de mis errores", "Quise seguir haciendo crecer la empresa", "El humor y el mundo fueron coherentes", and "El desenlace me hizo pensar en la dependencia tecnológica". The thresholds are design targets. A sample of five people detects problems and does not generalize.
- Acceptance: Each tester returns the six ratings and the comments.

### QAS-005 Record of repetition and missing variety

- Status: Confirmed
- Source: §5
- Description: The main experience risk named by the team is too little content and repetition. The evaluation records which contracts, phrases, animations, and activities need more variety before publication.
- Acceptance: The evaluation report has a list of content that testers found repetitive.

### QAS-006 Experience priorities

- Status: Confirmed
- Source: §5, §5.5, Tabla 36, §3.3.7
- Description: The emotional priorities are autonomy, humor, satisfaction from growth, tension and challenge, discovery, and reflection. Reflection matters most in the ending. The ending uses the emotional investment in the buildings, objects, and company so that the collapse is significant.
- Acceptance: The questionnaire and the narrative task cover the six priorities.

## Distribution and marketing

### REL-001 Free distribution on itch.io

- Status: Confirmed
- Source: §1, §6, §7.2, Tabla 43
- Description: The game is free. The planned platform is itch.io, possibly after the academic delivery. Voluntary contributions give no advantage. The game has no integrated commercial advertising and no purchase that unlocks content. The in-game economy and subscriptions are fictional. Free distribution replaces the premium model of the concept document. Steam is not part of the current plan.
- Acceptance: The build contains no payment flow, no advertisement, and no content locked behind real money.

### REL-002 Cover and store description

- Status: Confirmed
- Source: §6.1, Figura 15
- Description: The commercial cover shows the logo with the slogan and a scene of the neighborhood or the office. No concept art is presented as a gameplay capture. The back cover or store description presents the progression of Freelancer, Startup, and Enterprise, the wellbeing management, and the satire of work with AI. It does not reveal the ending.
- Acceptance: The store page mentions neither Admiria nor the 14 days nor D2 as an ending.

### REL-003 Promotional text

- Status: Proposed
- Source: §6.1
- Description: The proposed promotional text is: "Estudiaste cinco años para terminar escribiendo prompts. Construye tu imperio de dashboards, negocia como si supieras lo que haces, contrata vibecoders y descubre cuánto vale tu tiempo. Una sátira de la industria tecnológica en primera persona".
- Acceptance: The store page uses this text or an approved revision.

### REL-004 Short video promotion

- Status: Confirmed
- Source: §6.2
- Description: The promotion uses short clips on TikTok, Instagram Reels, and YouTube Shorts. The priority scenes are the employee startled by the boss, the four dashboards, the responses of El Aserrador, LinkedOut with no messages, and the growth from one room to an office. The proposed teaser alternates the slogan, early work, a meeting, an employee reaction, and the rise of the buildings, and ends on the logo. The Admiria ending is never used as promotional material. Captures and videos come from the real version of the game.
- Acceptance: No published clip shows the ending, and every clip is recorded from a real build.

### REL-005 Target audience

- Status: Confirmed
- Source: §1.6, Tabla 5
- Description: The main audience is young adults from 18 to 35, in particular technology students and professionals, PC players, and fans of management simulators. The three personas of the GDD are design hypotheses: Valentina, 22, an engineering student; Andrés, 30, a developer; and Camila, 25, a tycoon fan with no technical training. The target audience is not an official age rating.
- Acceptance: The playtest recruitment covers the three persona types.

### REL-006 Age rating and content warning

- Status: Confirmed
- Source: §6.3
- Description: The game has no official PEGI rating. It includes fictional vaping as a dopamina mechanic and satirical references to wellbeing, labor exploitation, and infidelity, with no explicit sexual representation. The team plans no violence, gambling, alcohol, further tobacco, or profanity as central content. The team reviews the guidance rating against the current criteria of the platform and of PEGI after inspecting the final content, with attention to vaping and its incentives. The recommendation is a content warning that describes these references and does not read as real advice.
- Acceptance: The store page and the game show a content warning, and a final content review confirms the five excluded content types.

### REL-007 Rights and licenses

- Status: Confirmed
- Source: §7.2, §4.5, §2.7
- Description: Before distribution the team reviews the name, logos, font licenses, audio, models, and materials. A parody does not grant commercial authorization by itself. A resource generated with AI is not usable without restrictions by default. For AI-generated music the team keeps the origin and the terms of use. The team confirms the intellectual property and the license of the code before publishing the repository or a downloadable version.
- Acceptance: A rights register lists every external or generated resource with its origin and license.
- Resolution [OQ-49](16_resolved_questions.md#oq-49-the-tale-and-its-rights): The author is Jesús del Corral. The year of first publication and the rights status stay open.

### REL-008 Scope and delivery

- Status: Confirmed
- Source: §1.7, Tabla 6, §7, §7.2, Tabla 43
- Description: The declared goal is to implement the whole game for the academic delivery. The tentative delivery date is December 4, 2026. The estimated time is 30 person-hours, with a possible extension to 60. The GDD approves no reduced MVP. No function counts as implemented without verification. Public release can happen after the delivery.
- Acceptance: The delivery report separates verified functions from designed functions.
- Resolution [OQ-48](16_resolved_questions.md#oq-48-scope-under-schedule-risk): The goal stays the whole game. If the date cannot be met, the core loop, both stage purchases, employees, tools, and the ending stay, and optional systems are cut in a fixed order. Provisional.

### REL-009 Out of scope

- Status: Confirmed
- Source: §7.2, §1.5.2
- Description: The current scope promises no monetization, no multiplayer support, and no new worlds.
- Acceptance: The build and the store page offer none of the three.
