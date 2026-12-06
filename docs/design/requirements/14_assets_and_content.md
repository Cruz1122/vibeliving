# Production assets and content (AST)

This file lists the 42 resources of the GDD production inventory as deliverables. See [the README](README.md) for field meanings.

The GDD marks the logo as provided, the four dashboard styles as a concept reference, and every other resource as "to verify". The inventory is a production list and certifies no finished file. The owner column of the GDD uses the roles R1 to R5.

## Rules for all assets

### AST-001 Review of AI-generated assets

- Status: Confirmed
- Source: §2.7, Tabla 38, §7.2
- Description: The team reviews each model and animation generated with AI for consistency, optimization, and usage rights. The review also covers quality, collisions, and topology.
- Acceptance: Each AI-generated asset has a review record with the five checks.

### AST-002 Local content only

- Status: Confirmed
- Source: §1.5.3, Tabla 38
- Description: The game ships every screen and every audiovisual resource. Contracts, phrases, and resources are local data.
- Acceptance: The exported build runs every asset with the network disabled.

## 2D and 3D environment

### AST-003 Logo VibeLiving (A01)

- Status: Confirmed
- Source: Tabla 24, A01, Figura 15, §6.1
- Description: The final logo, provided by the team. It shows four icons tied to the fictional tools and the name VibeLiving in light and yellow letters on a dark background. Type 2D. Used on the cover and the menu. Owner R4.
- Acceptance: The logo file is in the repository and appears in the main menu.

### AST-004 Street and sidewalks (A02)

- Status: Confirmed
- Source: Tabla 24, A02
- Description: The 3D street with sidewalks that connects every building. Owner R3.
- Acceptance: The model has collisions and connects every door.

### AST-005 House and room (A03)

- Status: Confirmed
- Source: Tabla 24, A03
- Description: The 3D house of one room for Freelancer. Owner R3.
- Acceptance: The interior holds the bed, the computer, and a shower slot.

### AST-006 Startup building and stairs (A04)

- Status: Confirmed
- Source: Tabla 24, A04
- Description: The 3D building of two floors with its stairs. Owner R3.
- Acceptance: Both floors are walkable and empty.

### AST-007 Enterprise building and stairs (A05)

- Status: Confirmed
- Source: Tabla 24, A05
- Description: The 3D building of three floors with its stairs. Owner R3.
- Acceptance: The three floors are walkable and empty.

### AST-008 D2 and shelves (A06)

- Status: Confirmed
- Source: Tabla 24, A06
- Description: The 3D food shop with shelves. Also the set of the epilogue. Owner R3.
- Acceptance: The shop has a purchase point and space for the epilogue scene.

### AST-009 Ntronix and counter (A07)

- Status: Confirmed
- Source: Tabla 24, A07
- Description: The 3D technology shop with its counter and displays. Owner R3.
- Acceptance: The shop has a purchase point.

### AST-010 Neighborhood shop and parking lot (A08)

- Status: Confirmed
- Source: Tabla 24, A08
- Description: The 3D neighborhood shop and the decorative parking lot. Owner R3.
- Acceptance: Both models are placed on the street with collisions.

### AST-011 Tables, chairs, and desks (A09)

- Status: Confirmed
- Source: Tabla 24, A09
- Description: The 3D furniture for stations and meetings. Owner R3.
- Acceptance: Each piece can be placed with the placement system.

### AST-012 Computers by level (A10)

- Status: Confirmed
- Source: Tabla 24, A10
- Description: The 3D computers, one model per equipment level. Owner R3.
- Acceptance: Each level is visually distinct.

### AST-013 Bed and shower (A11)

- Status: Confirmed
- Source: Tabla 24, A11
- Description: The 3D bed and the 3D installable shower. Owner R3.
- Acceptance: Both objects offer their interaction.

### AST-014 WasteStation (A12)

- Status: Confirmed
- Source: Tabla 24, A12
- Description: The 3D console and the interface of its leisure activity. Owners R3 and R4.
- Acceptance: The placed console opens its activity.

### AST-015 Phones and vapers (A13)

- Status: Confirmed
- Source: Tabla 24, A13
- Description: The 3D phones and vapers, with one variant per level. Owner R3.
- Acceptance: Each level has a model that shows in the hand of the avatar.

### AST-016 Papas and Speedmin (A14)

- Status: Confirmed
- Source: Tabla 24, A14
- Description: The 3D models and icons of the two consumables. Owners R3 and R4.
- Acceptance: Each consumable has a model and a quick access icon.

## Characters and animation

### AST-017 Base human model (A15)

- Status: Confirmed
- Source: Tabla 24, A15
- Description: The 3D base human model that every NPC variant reuses. Owner R3.
- Acceptance: The model is rigged and accepts the shared animations.

### AST-018 Client and vendor variants (A16)

- Status: Confirmed
- Source: Tabla 24, A16
- Description: The 3D variants of the base model for clients and vendors. Owner R3.
- Acceptance: Each named client and vendor has a variant.

### AST-019 Employee variants (A17)

- Status: Confirmed
- Source: Tabla 24, A17
- Description: The 3D variants of the base model for employees. Owner R3.
- Acceptance: Two employees hired in a row can look different.

### AST-020 Hands and button animation (A18)

- Status: Confirmed
- Source: Tabla 24, A18
- Description: The first-person hands and the animation of the button press for vibecoding. Owners R3 and R4.
- Acceptance: The animation plays at the start of a session.

### AST-021 Sit, work, and walk (A19)

- Status: Confirmed
- Source: Tabla 24, A19
- Description: The sit, work, and walk animations for the world and the NPCs. Owner R3.
- Acceptance: Employees and pedestrians use the three animations.

### AST-022 Hunched ScrollTok and startle (A20)

- Status: Confirmed
- Source: Tabla 24, A20
- Description: The hunched ScrollTok pose and the startle animation of employees. Owner R3.
- Acceptance: Both animations play in the supervision scene.

### AST-023 Full-bar animations (A21)

- Status: Confirmed
- Source: Tabla 24, A21
- Description: The visual effects and animations for full bars. Owner R4.
- Acceptance: A full dopamina bar and a full elucubración bar each play an effect.

### AST-024 Phone and leisure animations (A22)

- Status: Confirmed
- Source: Tabla 24, A22
- Description: The animations for the use of the phone and of the leisure objects. Owner R4.
- Acceptance: Opening the phone and using the vaper each play an animation.

### AST-025 Interlocutor reactions (A23)

- Status: Confirmed
- Source: Tabla 24, A23
- Description: The reaction animations of the interlocutors in El Aserrador. Owners R3 and R4.
- Acceptance: At least four reactions exist.

## Interface

### AST-026 HUD and four bars (A24)

- Status: Confirmed
- Source: Tabla 24, A24
- Description: The HUD with the four bars, the day and hour, and the balance. Owner R4.
- Acceptance: The HUD matches UIX-003.

### AST-027 Quick access and inventory (A25)

- Status: Confirmed
- Source: Tabla 24, A25
- Description: The quick access and inventory interface. Owner R4.
- Acceptance: The interface matches UIX-004.

### AST-028 Contract and policy screens (A26)

- Status: Confirmed
- Source: Tabla 24, A26
- Description: The contract screens and the policy screens. Owner R4.
- Acceptance: The screens match UIX-005 and UIX-006.

### AST-029 Dashboard in four styles (A27)

- Status: Confirmed
- Source: Tabla 24, A27, Figura 2
- Description: The dashboard interface and textures in four styles. The concept document provides the reference as an HTML recreation. Owner R4.
- Acceptance: The four styles match VIB-020.

### AST-030 Timing bar (A28)

- Status: Confirmed
- Source: Tabla 24, A28
- Description: The timing bar of vibecoding. Owner R4.
- Acceptance: The bar matches VIB-004.

### AST-031 Letter boxes and phrase timer (A29)

- Status: Confirmed
- Source: Tabla 24, A29
- Description: The letter boxes and the phrase timer of El Aserrador. Owner R4.
- Acceptance: The elements match ASE-006.

### AST-032 Phone application interfaces (A30)

- Status: Confirmed
- Source: Tabla 24, A30
- Description: The interfaces of Mensajes (Chateo), Crews, LinkedOut, ScrollTok, and Stopify. Owner R4.
- Acceptance: Each application opens from the phone home screen.

### AST-033 Menu, options, pause, and credits (A35)

- Status: Confirmed
- Source: Tabla 24, A35
- Description: The main menu, the options, the pause menu, and the credits. Owner R4.
- Acceptance: The four screens match UIX-002, UIX-007, UIX-008, and UIX-014.

## Written and recorded content

### AST-034 Pixelated ScrollTok clips (A31)

- Status: Confirmed
- Source: Tabla 24, A31
- Description: The local set of pixelated videos and animations for ScrollTok. Owners R4 and R5.
- Acceptance: ScrollTok cycles through the set with no immediate repetition.

### AST-035 Bank of 30 commissions (A32)

- Status: Confirmed
- Source: Tabla 24, A32
- Description: The data and texts of about 30 commissions. Owner R5.
- Acceptance: The catalog matches CON-005.

### AST-036 El Aserrador phrases and responses (A33)

- Status: Confirmed
- Source: Tabla 24, A33
- Description: The data and texts of the phrases and the failure responses. Owner R5.
- Acceptance: The bank matches ASE-021.

### AST-037 Vendors, dialogues, and prices (A34)

- Status: Confirmed
- Source: Tabla 24, A34
- Description: The data and texts of the vendors, their dialogues, and the prices of their products. Owner R5.
- Acceptance: Every product on sale has a price, and each vendor has dialogue lines.

### AST-038 Tutorial and contextual help (A42)

- Status: Confirmed
- Source: Tabla 24, A42
- Description: The interface and the texts of the tutorial and the contextual help. Owners R4 and R5.
- Acceptance: Each of the nine tutorial steps has its text.

## Audio and sequences

### AST-039 Street and office ambience (A36)

- Status: Confirmed
- Source: Tabla 24, A36
- Description: The ambience audio of the street and the office. Owner R4.
- Acceptance: Both loops play in their areas.

### AST-040 Chimes, hits, and errors (A37)

- Status: Confirmed
- Source: Tabla 24, A37
- Description: The audio of chimes, hits, and errors. Owner R4.
- Acceptance: The sounds match AUD-003.

### AST-041 Stylized vocalizations (A38)

- Status: Confirmed
- Source: Tabla 24, A38
- Description: The unintelligible vocalizations for NPC speech. Owner R4.
- Acceptance: Each speaking NPC plays a vocalization with its subtitle.

### AST-042 Stopify songs and ambient music (A39)

- Status: Confirmed
- Source: Tabla 24, A39
- Description: The Stopify songs and the ambient music. Owners R4 and R5.
- Acceptance: The five reference songs are playable and each has a recorded origin and terms of use.

### AST-043 Opening and tale cinematics (A40)

- Status: Confirmed
- Source: Tabla 24, A40
- Description: The sequences of the introduction and of the tale of the aserrador. Owners R4 and R5.
- Acceptance: Both sequences play with subtitles.

### AST-044 Admiria news, epilogue, and credits (A41)

- Status: Confirmed
- Source: Tabla 24, A41
- Description: The sequences of the Admiria news, the epilogue, and the credits. Owners R4 and R5.
- Acceptance: The three sequences play in order at the end of the game.
