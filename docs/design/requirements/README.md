# VibeLiving requirements catalog

This directory lists every requirement stated in the VibeLiving Game Design Document (GDD) version 1.1.0, dated 28/11/2026.

The `Source` and `Description` fields come from the GDD and from nothing else. The catalog does not describe the code, the existing issues, or the backlog, and it marks nothing as implemented.

The GDD leaves 52 points open. [16_resolved_questions.md](16_resolved_questions.md) closes 51 of them and closes one in part, and each affected requirement carries a `Resolution` line. A resolution is not GDD content. The design owner (R5) has not signed any of them. Two resolutions record facts read from repository files, `project.godot` and `docs/roles_and_ownership.md`, and one records a fact from a public source. One resolution, OQ-01, narrows a sentence of the GDD, and its reason says why.

## Files

| File | IDs | Content |
|---|---|---|
| [01_progression.md](01_progression.md) | PRG | Start of a game, the three stages, stage purchases, the ending, chapter flows |
| [02_economy.md](02_economy.md) | ECO | Balance, obligations, non-payment, resale, balance rules |
| [03_contracts.md](03_contracts.md) | CON | Offers, projects, quality, esteem, contract states, events |
| [04_vibecoding.md](04_vibecoding.md) | VIB | Timing minigame, tool levels, stations |
| [05_aserrador.md](05_aserrador.md) | ASE | Negotiation minigame and meetings |
| [06_wellbeing.md](06_wellbeing.md) | WEL | Four bars, elucubración, leisure, consumables |
| [07_time_and_save.md](07_time_and_save.md) | TIM, SAV | World clock, workday, day change, persistence |
| [08_employees_and_npcs.md](08_employees_and_npcs.md) | EMP, AUT, NPC | Staff, Enterprise policies, NPC behavior |
| [09_world.md](09_world.md) | WLD | Street, buildings, shops, assets, placement |
| [10_phone_and_apps.md](10_phone_and_apps.md) | APP | Phone, Crews, LinkedOut, ScrollTok, Stopify |
| [11_narrative.md](11_narrative.md) | NAR | Story, eleven scenes, characters, tone |
| [12_interface_controls_tutorial.md](12_interface_controls_tutorial.md) | UIX, CTL, TUT | Screens, options, input, tutorial |
| [13_art_and_audio.md](13_art_and_audio.md) | ART, AUD | Visual and sound direction |
| [14_assets_and_content.md](14_assets_and_content.md) | AST | The 42 production resources of the GDD |
| [15_technical_qa_release.md](15_technical_qa_release.md) | TEC, QAS, REL | Platform, architecture, evaluation, distribution, legal limits |
| [16_resolved_questions.md](16_resolved_questions.md) | OQ | The 52 points that the GDD leaves undefined or ambiguous, each with its resolution and reason |
| [17_traceability.md](17_traceability.md) | | Generated map from each GDD item and each resolved question to its requirements, with counts |
| [18_balance_baseline.md](18_balance_baseline.md) | | Starting balance values behind the resolutions, and the checks that they pass |

## How to read a requirement

Each requirement has an ID, a title, four fields, and zero or more `Resolution` lines.

- **Status.** One of four values, explained in the next section.
- **Source.** The GDD items that state the requirement. `§2.3` is a section. `Tabla 11` and `Figura 3` are a table and a figure. `A01` to `A42` are the resources of Tabla 24. `S01` to `S11` are the scenes of Tabla 25. `T01` to `T11` are the technical tests of Tabla 39.
- **Description.** What the game or the team must do, with the values that the GDD gives.
- **Acceptance.** An observable check. A check that starts with a `T` code or names Tabla 37 comes from the GDD. Every other check is derived from the description by this catalog and is not a GDD decision.
- **Resolution.** One line per resolved question that affects the requirement, with a link to the question and a one-sentence summary. The line ends with "Provisional." when the resolution is a design decision that R5 has not signed. When a description says that the GDD does not define something, the linked resolution is the value to build. The full text in [16_resolved_questions.md](16_resolved_questions.md) governs when the summary leaves out a detail, and it also governs an `Acceptance` check that a resolution makes more precise.

## Status values

The GDD separates approved rules from values that it only proposes. Section 1 of the GDD says that unfixed magnitudes are "initial proposed parameters, not balance results and not implemented features". The catalog keeps that line.

| Status | Meaning |
|---|---|
| Confirmed | The GDD states the rule as a decision. A confirmed rule can still contain a tunable value, and the description says so. |
| Proposed | The GDD labels the rule or its value as a proposal, a recommendation, or a reference specification. |
| Resolved | The GDD names the element and does not define the rule or the value needed to build it. A resolution of 2026-11-28 defines it. |
| Open | The GDD names the element and does not define it, and no resolution defines it either. No requirement has this status today. |

When the GDD contradicts an earlier document, the latest decision wins. The GDD names four such decisions: ascents by fixed payment, a negative balance with no bankruptcy, free distribution, and an irreversible ending after Enterprise.

## Priority

The catalog assigns no priority. The GDD approves no reduced scope: its goal is the whole game. The GDD does recommend an integration order in four steps, recorded in TEC-010:

1. Start, contract, delivery, and rest.
2. Ascents, employees, and tools.
3. Wellbeing, applications, narrative, and ending.
4. Tests, exports, and variety of content.

## Terms kept in Spanish

The catalog keeps the names that the game uses.

| Term | Meaning |
|---|---|
| Lucas | The fictional currency. One luca has no equivalence with the Colombian peso. |
| Vibecoding | Development through instructions to an AI, represented by a timing minigame. |
| El Aserrador | The minigame of completing words in meetings to negotiate. |
| Dailies | The daily meetings of the active projects. |
| Estima | The trust of one client in the person or the company. The catalog writes "esteem". |
| Dopamina, sueño, estrés, elucubración | The four wellbeing bars. Sueño measures tiredness. |
| Bufo | A favorable modifier. The catalog writes "buff". |
| Freelancer, Startup, Enterprise | The three stages: the house, the building of two floors, and the building of three floors. |
| D2, Ntronix, Admiria, Crews, LinkedOut, ScrollTok, Stopify, WasteStation, Speedmin, Human | Fictional parody brands of the game world. |

Quoted player-facing texts, such as the slogan and the reference phrases, stay in Spanish because Spanish is the language of the game.

## Coverage check

Three scripts wrote the generated parts of this directory on 2026-11-28: the matrix in [17_traceability.md](17_traceability.md), the `Resolution` lines with [16_resolved_questions.md](16_resolved_questions.md), and [18_balance_baseline.md](18_balance_baseline.md). The scripts are in `tools/requirements/`, and [its README](../../../tools/requirements/README.md) explains how to run them. Run them again when a requirement or a resolution changes. `decisions.py` holds the text of every resolution, so the next run overwrites a hand edit of [16_resolved_questions.md](16_resolved_questions.md) or of a `Resolution` line. The first script reads the `Source` lines and the GDD text, which is not in the repository. The script fails when a requirement cites an item that the GDD does not contain, when an ID is duplicated or out of order, when a cross-reference names a requirement that does not exist, when an acceptance check names a test that its `Source` line lacks, when a resolved question and a requirement that it affects do not cite each other, and when a GDD section, table, figure, resource, scene, or test has no requirement and no stated reason.

The check proves that every numbered GDD item is cited and that every resolution reaches its requirements. It does not prove that a resolution is a good design. It does not prove that every sentence of the GDD became a requirement. That part rests on a manual reading of the text and of the 15 figures.
