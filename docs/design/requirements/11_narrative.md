# Narrative, scenes, and characters (NAR)

This file lists the requirements for the story, its eleven scenes, the characters, and the tone. See [the README](README.md) for field meanings.

## Structure

### NAR-001 Linear opening and ending around a systemic middle

- Status: Confirmed
- Source: §3.2, §3.2.1, Figura 8, Tabla 43
- Description: The story has a linear opening and a linear ending. The middle advances through the game systems. The player decides how to organize the company, how much to delegate, and how to manage the workday. The player cannot change the Admiria event. The autonomy reached depends on the playthrough, and the final loss is fixed. The ending is the collapse of Admiria and a job at D2, and it is not an open ending.
- Acceptance: Two playthroughs with different strategies see the same opening and the same ending.

### NAR-002 Narrative events fire on milestones and sleep

- Status: Confirmed
- Source: §3.3.4, Tabla 8, Tabla 19, Tabla 25
- Description: Narrative events fire on milestones and on sleep. They never depend on a list of collectibles. Each narrative element has a trigger, a sequence, a control lock, and a completion state.
- Acceptance: Each scene of Tabla 25 has one recorded trigger and plays once per playthrough.

### NAR-003 Cinematics

- Status: Confirmed
- Source: Tabla 30, Tabla 8, A40, A41
- Description: The game has four cinematics: the introduction, the unlock of El Aserrador, the Admiria news, and the epilogue. During a cinematic the player has limited control. Each cinematic has subtitles and a transition back to play or to the credits.
- Acceptance: Each cinematic shows subtitles, blocks movement, and ends with a transition.

## Scenes

### NAR-004 Scene S01, the resignation

- Status: Confirmed
- Source: Tabla 25, S01, §3.2.1, §1.1
- Description: A new game opens with a short cinematic. The graduate, at the software company, announces the decision to leave the job after experiencing labor exploitation. The introduction explains the resignation and the dependence on technology. The scene ends with the player in control in the house and a balance of −80.
- Acceptance: A new game plays the cinematic and then gives control in the house with −80 lucas.

### NAR-005 Scene S02, profile and first commission

- Status: Confirmed
- Source: Tabla 25, S02, §2.3, §3.2.1
- Description: The scene starts in the house. A contextual tutorial teaches the phone. LinkedOut produces nothing, and the first offer arrives in Mensajes (Chateo). The player learns acquisition and the dashboard. The sequence is kept as a tutorial proposal.
- Acceptance: After the scene the player has a LinkedOut profile and one offer in Mensajes (Chateo).

### NAR-006 Scene S03, the first dashboard

- Status: Confirmed
- Source: Tabla 25, S03
- Description: The scene starts when the player accepts the commission. It shows the sit-down animation, the button, the visual progress, and the delivery. The scene ends with the first payment and the first esteem change.
- Acceptance: After the first delivery the balance and the client esteem have changed.

### NAR-007 Scene S04, Que pase el aserrador

- Status: Confirmed
- Source: Tabla 25, S04, §2.3.1, §3.2.1, §8.2
- Description: The scene begins at the first client meeting after the protagonist slept on the previous game day. A short animation tells the motif of the Colombian tale "Que pase el aserrador": a person claims to know a trade, gets the chance, and learns. The scene does not reproduce the tale literally. It unlocks the minigame and its tutorial.
- Acceptance: The cinematic plays once, contains no quoted text of the tale, and sets the unlock.
- Resolution [OQ-49](16_resolved_questions.md#oq-49-the-tale-and-its-rights): The author is Jesús del Corral. The year of first publication and the rights status stay open.
- Amendment (GDD-D7 / T-538): S04 ships an original 15-beat paraphrase with no quoted dialogue and no regional epithets (NAR-022), verified by a denylist check in `test_cinematic_scripts.gd`.

### NAR-008 Scene S05, the first negotiation

- Status: Confirmed
- Source: Tabla 25, S05, Tabla 32
- Description: The negotiation starts in the same client meeting, after S04 unlocks El Aserrador. The interlocutors speak, the protagonist completes words, and the interlocutors react. The scene ends with negotiated conditions.
- Acceptance: The first meeting after the unlock runs with the tutorial hints and changes the contract conditions.

### NAR-009 Scene S06, Startup

- Status: Confirmed
- Source: Tabla 25, S06, §3.2.1
- Description: The scene starts when the player pays 5,000 lucas at the door. The player enters the empty building of two floors and can furnish it. The scene opens hiring and stations.
- Acceptance: After the payment the player enters the building and the hiring and placement systems are available.

### NAR-010 Scene S07, the office that pretends

- Status: Confirmed
- Source: Tabla 25, S07, §3.2.1, §5.4
- Description: The scene happens when the player enters a room with distracted employees. The employees sit hunched and look at their phones, show surprise, and return to work. The observed productivity is higher. The scene is a behavior of the system and needs no cinematic.
- Acceptance: The first entry into a room with a distracted employee shows the full reaction.

### NAR-011 Scene S08, Enterprise

- Status: Confirmed
- Source: Tabla 25, S08
- Description: The scene starts when the player pays 100,000 lucas at the door. It gives the building of three floors, better purchases, and automation. It starts the hidden final interval.
- Acceptance: After the payment the Enterprise systems are available and the milestone is recorded.

### NAR-012 Scene S09, normality

- Status: Confirmed
- Source: Tabla 25, S09, §3.2.1
- Description: For the 14 days after the milestone, contracts, purchases, and routines continue as usual. The game gives no explicit anticipation of the ending.
- Acceptance: No narrative event fires between the Enterprise purchase and day 14.

### NAR-013 Scene S10, Admiria

- Status: Confirmed
- Source: Tabla 25, S10, §3.2.1, §3.2.3, Tabla 43
- Description: The scene fires when the final interval ends. A fictional news item announces that Admiria fired its CEO for being unfaithful to his wife. The absurd event bursts the AI bubble in the fiction. An animated sequence shows the collapse of the industry. The protagonist and the staff cannot program by hand without the tools they depended on. The proposed script line is "Admiria destituye a su CEO tras una infidelidad; la burbuja de la inteligencia artificial se desploma".
- Acceptance: The scene plays on day 14 and states the firing, its fictional cause, and the collapse.

### NAR-014 Scene S11, D2

- Status: Confirmed
- Source: Tabla 25, S11, §3.2.1, §3.2.3, §1.5.5
- Description: After the Admiria scene, a final animation shows the former founder working at the D2 of the neighborhood, the shop that the protagonist used to visit. A montage shows the change from the office and its inoperative tools to the work at D2. The scene ends with the credits. The team decides the exact montage, voice, and shots in production.
- Acceptance: The epilogue shows the protagonist at D2 and is followed by the credits.

## Characters

### NAR-015 Protagonist

- Status: Confirmed
- Source: Tabla 26, §1.1, §1.5.5
- Description: The protagonist is a recent graduate of Systems Engineering in their twenties with earlier work experience who seeks independence. The narrative function is the move from exploited employee to someone who repeats the system that they criticized. The mechanical function is avatar, management, negotiation, and development.
- Acceptance: The introduction presents the three identity facts.

### NAR-016 Former boss

- Status: Proposed
- Source: Tabla 26
- Description: The former boss is a proposed corporate archetype who represents the exploitation of the introduction. The character appears only in the narrative sequence and adds no system.
- Acceptance: The former boss appears in the introduction and nowhere else.

### NAR-017 Clients and shareholders as characters

- Status: Confirmed
- Source: Tabla 26
- Description: Clients and shareholders are recurring interlocutors with absurd demands and briefs. They show the distance between the discourse and the product. They drive contracts, negotiation, quality, and esteem.
- Acceptance: At least one client recurs across several contracts with a consistent identity.

### NAR-018 Ntronix vendor and D2 vendor

- Status: Confirmed
- Source: Tabla 26
- Description: The Ntronix vendor sells technology, furniture, and leisure, and reinforces technological consumerism and aspiration. The D2 vendor sells food and connects daily life with the ending.
- Acceptance: Each shop has a vendor character who attends the purchase.

### NAR-019 Employees as characters

- Status: Confirmed
- Source: Tabla 26, §3.2.1
- Description: Employees are satirical archetypes with experience levels and visible behavior. They reflect the contradictions of the protagonist as a boss. The humor comes from the visible behavior of the NPCs and from the repeated product sold as innovation.
- Acceptance: A tester recognizes the pretending behavior without reading a dialogue line.

### NAR-020 CEO of Admiria

- Status: Confirmed
- Source: Tabla 26, §3.2.1, §5.4
- Description: The CEO of Admiria is a fictional character with no biographical relation to a real person. Admiria is a fictional company that parodies Nvidia. The CEO exists only as the final narrative event. The ending is not a prediction about Nvidia and makes no claim about real people.
- Acceptance: The final scene names no real person and attributes no event to one.

### NAR-021 Names and model reuse

- Status: Confirmed
- Source: §3.2.4, Tabla 38
- Description: The content catalog defines the names of clients, vendors, and employees. The team does not need thirty distinct character models. The team reuses base models with variations of clothes, color, hair, and dialogue.
- Acceptance: Every named NPC resolves to a base model plus a variation set.

## Tone and setting

### NAR-022 Satirical tone

- Status: Confirmed
- Source: §1.3, §1.5.4, §1.5.5, §3.1.1, §3.2.1
- Description: The humor is sarcastic. Characters use Colombian expressions, and no joke rests on stereotypes of a specific region. The humor comes from the contrast between an ordinary neighborhood and grandiose corporate talk. The final tone is ironic, absurd, and bittersweet. The meaning is not that entrepreneurship is useless. The meaning is that a large effort can stay exposed to an abrupt market change and to the loss of one's own skills.
- Acceptance: A content review finds no joke based on a regional stereotype.

### NAR-023 Satire carried by rules

- Status: Confirmed
- Source: §1.3, §3.2.2
- Description: The rules carry the criticism, and the dialogue is not its only carrier. The office that pretends to work, the useless LinkedOut, Crews as a source of stress, and the repeated dashboard are systems. The house stands for precarious independence and the company buildings for material aspiration.
- Acceptance: Each of the four satirical systems exists as a mechanic.

### NAR-024 Fictional brands

- Status: Confirmed
- Source: §3.1.1, §2.8, Tabla 10, §1.3
- Description: The world uses fictional parody brands: D2, Ntronix, Admiria, Crews, LinkedOut, ScrollTok, Stopify, WasteStation, Speedmin, and the four tools. The game copies no content, brand, or resource from its reference titles.
- Acceptance: Every brand that appears in the game is in this list or is another invented name.

### NAR-025 Slogan

- Status: Confirmed
- Source: §1.1, §6.1
- Description: The slogan of the game is "Estudiaste cinco años para terminar escribiendo prompts".
- Acceptance: The slogan appears in the store description and on the cover.
