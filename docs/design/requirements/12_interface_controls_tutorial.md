# Interface, controls, and tutorial (UIX, CTL, TUT)

This file lists the requirements for the screens, the input, the options, and the teaching of the game. See [the README](README.md) for field meanings.

## Screens

### UIX-001 Interface structure

- Status: Confirmed
- Source: §3.4, §4.8, Tabla 30
- Description: The interface combines a persistent HUD, a quick access at the bottom, and contextual screens integrated into the world. The wireframes of the GDD are functional proposals and not implemented screens.
- Acceptance: Each screen of Tabla 30 exists and opens from its context.

### UIX-002 Main menu

- Status: Confirmed
- Source: Tabla 30, A35, A01
- Description: The main menu shows the logo and four entries: new game, continue, options, and exit. The continue entry appears only when a save exists. The player selects and confirms an entry.
- Acceptance: With no save the menu shows no continue entry. With a save, continue loads it.
- Resolution [OQ-35](16_resolved_questions.md#oq-35-after-the-credits): The main menu hides the continue entry for a finished save.

### UIX-003 HUD

- Status: Confirmed
- Source: Tabla 30, Figura 12, §2.3.1, A24
- Description: The HUD shows the day and hour, the balance, and the four bars of the player at all times, with the quick access at the bottom. The wireframe puts the four bars at the top, the day, hour, and balance below them, the interaction prompt in the center, and five numbered slots at the bottom. States produce visual and sound effects on the HUD.
- Acceptance: During exploration the HUD shows the seven values and the quick access.

### UIX-004 Inventory and quick access

- Status: Confirmed
- Source: Tabla 30, Tabla 8, Figura 12, A25
- Description: The quick access holds the phone, the vaper, the consumables, and the other available objects. The player can select, use, consume, or place an object. The four fixed slots hold the phone, vaper, papas, and Speedmin.
- Acceptance: Each object type in the quick access supports its listed action, and consumables show their count.
- Resolution [OQ-44](16_resolved_questions.md#oq-44-quick-access-and-inventory): Four fixed slots (phone, vaper, papas, Speedmin). The capacity is 9 units per consumable.

### UIX-005 Contracts screen

- Status: Confirmed
- Source: Tabla 30, A26
- Description: The contracts screen shows the client, the brief, the price, the deadline, the work, the expected quality, the difficulty, and the state of each contract. The actions are accept, negotiate, assign, cancel, and deliver. The GDD does not say from which device or place the player opens this screen.
- Acceptance: The screen lists every offer and project with the eight values and enables only the actions that the contract state allows.
- Resolution [OQ-14](16_resolved_questions.md#oq-14-place-of-the-contracts-screen): The contracts screen and the personnel screen are views inside Crews.

### UIX-006 Personnel and policies screen

- Status: Confirmed
- Source: Tabla 30, A26
- Description: The personnel screen shows the employees, their stations, their attributes, their assignments, and the policies. The actions are hire, assign, fire, and delegate.
- Acceptance: The screen lists every employee with station and assignment and supports the four actions.
- Resolution [OQ-14](16_resolved_questions.md#oq-14-place-of-the-contracts-screen): The contracts screen and the personnel screen are views inside Crews.

### UIX-007 Pause and options

- Status: Confirmed
- Source: Tabla 30, A35
- Description: The pause menu offers continue, settings, and exit. It stops time. It warns the player that the game saves when the protagonist sleeps, so that an exit loses the progress of the current day.
- Acceptance: The exit entry shows the warning before leaving.

### UIX-008 Credits

- Status: Confirmed
- Source: §2.3, §3.2.1, A35, A41
- Description: The game has a credits screen that closes the story after the epilogue.
- Acceptance: The credits play after the epilogue and list the team.

## Visual language of the interface

### UIX-009 Cartoon style inspired by the logo

- Status: Confirmed
- Source: §3.4, §4.8
- Description: The interface is cartoonish, colorful, and readable, inspired by the logo. It uses simple icons and a clear hierarchy. The recommended elements are a sans serif typeface, consistent selection states, purchase confirmations, and short error notices.
- Acceptance: A style review confirms one typeface family and one selection style across all screens.

### UIX-010 Bars with icon, name, and polarity

- Status: Confirmed
- Source: §4.3, Figura 12, A21
- Description: The four bars stay visible with an icon, a name, and a clear polarity. Dopamina and elucubración give positive feedback when they fill. Sueño and estrés signal danger at high values. No signal depends on color alone: the interface combines icons, text, animation, and sound.
- Acceptance: A tester using a grayscale filter identifies each bar and its danger state.

### UIX-011 Negative balance with a sign

- Status: Confirmed
- Source: §4.3
- Description: The HUD shows a negative balance with an explicit minus sign.
- Acceptance: A new game shows "−80". The HUD never shows a debt as "80" marked by color alone.

### UIX-012 Tool level by icon and screen

- Status: Confirmed
- Source: §4.3
- Description: The interface identifies each tool level by an icon and by the station screen.
- Acceptance: Each of the four tool levels has a distinct icon.

### UIX-013 Wellbeing screen effects

- Status: Confirmed
- Source: §4.4, §5.3
- Description: Wellbeing states can add screen and sound effects. Elucubración adds a short rise of saturation or brightness. Extreme sueño and the fictional psychosis add a vignette, a light distortion, or unsettling sounds. Estrés adds visual tension. The proposal is to limit the intensity of the effects and to let the player reduce camera effects to avoid discomfort.
- Acceptance: Each state shows its effect, and the option to reduce effects lowers or removes them.

## Options and accessibility

### UIX-014 Adjustable options

- Status: Proposed
- Source: §3.5, §5.3, §4.4
- Description: The GDD recommends these options: mouse sensitivity, subtitles, independent volume controls, an adjustable field of view, and a reduction of visual effects. The options add no separate difficulty modes.
- Acceptance: The options menu contains the five settings, and each one takes effect at once.

### UIX-015 Adjustable Crews volume

- Status: Confirmed
- Source: §4.8
- Description: Interface sounds are short and distinguishable. The Crews sound can be annoying on purpose, and the player can adjust its volume so that the satire does not become an accessibility barrier.
- Acceptance: A volume control silences Crews notifications without muting the rest of the game.

### UIX-016 Understandable without outside instructions

- Status: Confirmed
- Source: §5.3, §1.6, §5, Tabla 37
- Description: The interface lets the player identify objects, use the phone, and understand contracts without memorizing outside instructions. The audience must understand the rules with no programming knowledge.
- Acceptance: In the Tabla 37 test, 4 of 5 testers use the phone, buy, and sleep with no extra help.

## Controls

### CTL-001 Keyboard and mouse

- Status: Confirmed
- Source: §1.5.3, Tabla 31
- Description: The game takes input from the keyboard and the mouse. The GDD plans no other input device.
- Acceptance: Every action of the game is reachable with keyboard and mouse.

### CTL-002 Movement

- Status: Confirmed
- Source: Tabla 31, §5.3
- Description: The player moves with W, A, S, and D in first person, runs with Shift, and jumps with Space. Standard first-person controls ease learning.
- Acceptance: The four movement keys, Shift, and Space behave as described during exploration.

### CTL-003 Look and aim

- Status: Confirmed
- Source: Tabla 31
- Description: The mouse turns the camera during exploration and during the observation of meetings.
- Acceptance: The mouse turns the view in exploration and in a seated meeting.

### CTL-004 Interact

- Status: Confirmed
- Source: Tabla 31, Figura 12, §4.2
- Description: E interacts with doors, people, tables, beds, showers, and stations. The right mouse button is not bound. The HUD shows the interact prompt when an interactive object is in reach.
- Acceptance: The prompt appears near each interactive object type, and E triggers its interaction.

### CTL-005 Quick access selection

- Status: Proposed
- Source: Tabla 31, Figura 12
- Description: The player selects a quick access slot with the mouse wheel or with the number keys. Holding 1-4 opens the variant wheel of that slot. The assignment of wheel and number keys is a proposal.
- Acceptance: The wheel and keys 1 through 4 select the fixed slots; holding 1-4 opens the variants of the slot.
- Resolution [OQ-45](16_resolved_questions.md#oq-45-final-input-bindings): The proposed bindings are final: wheel and number keys 1-4, click to confirm, Esc to close.

### CTL-006 Use the selected object

- Status: Confirmed
- Source: Tabla 31, Tabla 43
- Description: The F key uses or places the selected object: the phone, the vaper, a consumable, or furniture, according to the context. F confirms a placement. Q and R rotate furniture while placing.
- Acceptance: Pressing F with each object type selected performs its use, and F confirms a placement.

### CTL-007 Develop with Enter

- Status: Confirmed
- Source: Tabla 31
- Description: The Enter key is the input of the precision minigame.
- Acceptance: Enter registers an attempt in a vibecoding session and does nothing during exploration.

### CTL-008 Negotiate with the alphabetic keys

- Status: Confirmed
- Source: Tabla 31
- Description: The alphabetic keys complete the word in El Aserrador.
- Acceptance: Each alphabetic key enters its letter during a phrase.

### CTL-009 Scroll content

- Status: Confirmed
- Source: Tabla 31
- Description: The mouse wheel scrolls the content while ScrollTok is open.
- Acceptance: With ScrollTok open, the wheel changes the clip and does not change the quick access slot.

### CTL-010 Pause, confirm, and close

- Status: Confirmed
- Source: Tabla 31
- Description: Esc opens the pause menu and stops the clock. The proposal for interface screens and dialogues is to confirm with a click and to close with Esc according to the context.
- Acceptance: Esc pauses during exploration and closes an open contextual screen without pausing.
- Resolution [OQ-45](16_resolved_questions.md#oq-45-final-input-bindings): The proposed bindings are final: wheel and number keys 1-4, click to confirm, Esc to close.

### CTL-011 One input, one context

- Status: Confirmed
- Source: §3.5, §5.2, §5.3
- Description: One input event never affects the world and an interface at the same time. When the phone or a contextual menu opens, the camera control and the wheel belong to the active context. When it closes, exploration recovers them. The controls respond consistently.
- Acceptance: With the phone open, moving the mouse does not turn the camera, and E interacts with nothing in the world.

## Tutorial

### TUT-001 Contextual help

- Status: Confirmed
- Source: §3.6, A42
- Description: The game teaches with contextual help in the style of Driver.js. The help highlights the relevant element, shows a short instruction, and waits for the action. Driver.js is an interaction reference and not a web dependency.
- Acceptance: Each tutorial step highlights one element and advances only after the player performs the action.

### TUT-002 Step 1, movement and phone

- Status: Confirmed
- Source: Tabla 32
- Description: The player moves in the house and interacts with the phone. The help highlights the quick access. The player learns selection and the right click.
- Acceptance: The step completes when the player opens the phone.

### TUT-003 Step 2, LinkedOut and Crews

- Status: Confirmed
- Source: Tabla 32, S02
- Description: The player creates the LinkedOut profile and opens Crews. The player understands the difference between a useless application and the work channel.
- Acceptance: The step completes when the profile exists and the player has opened Crews.

### TUT-004 Step 3, first contract and laptop

- Status: Confirmed
- Source: Tabla 32, S03
- Description: The player accepts the first contract and uses the laptop. The help shows the requirements, the deadline, the zone, and the Enter key.
- Acceptance: The step completes on the first registered attempt.

### TUT-005 Step 4, completion and delivery

- Status: Confirmed
- Source: Tabla 32, Tabla 37, T01
- Description: The player completes and delivers the dashboard and observes the payment, the quality, and the commercial relationship.
- Acceptance: In the Tabla 37 test, 4 of 5 testers finish the first contract with no outside help and explain the difference between progress and quality.

### TUT-006 Step 5, bars, shopping, and rest

- Status: Confirmed
- Source: Tabla 32
- Description: The player checks the bars and buys something or rests. The player learns the costs of leisure and rest.
- Acceptance: The step completes after a purchase or a rest action.

### TUT-007 Step 6, sleeping several days

- Status: Confirmed
- Source: Tabla 32, S04
- Description: The player sleeps on several days. The cinematic of the tale plays and the tutorial of El Aserrador starts.
- Acceptance: The step completes when the unlock cinematic ends.

### TUT-008 Step 7, first meeting

- Status: Confirmed
- Source: Tabla 32, S05
- Description: The player resolves a first meeting. The help explains the word, the timer, and the individual effect of each phrase.
- Acceptance: The step completes when the first meeting ends, whatever its result.

### TUT-009 Step 8, Startup

- Status: Confirmed
- Source: Tabla 32, S06
- Description: The player buys Startup, places a station, and hires. The help explains assignment and physical capacity.
- Acceptance: The step completes after the first assignment of an employee.

### TUT-010 Step 9, Enterprise

- Status: Confirmed
- Source: Tabla 32, S08
- Description: The player buys Enterprise. The help introduces policies and delegation. The help does not show the final counter.
- Acceptance: The step text contains no reference to the 14 days.

### TUT-011 Order of teaching

- Status: Confirmed
- Source: §3.6
- Description: The tutorial teaches individual work first. Negotiation unlocks after the cinematic of the tale. Hiring and policies appear when the player buys their stages. The learning curve goes from one isolated action, to the coordination of several projects, to policies at scale.
- Acceptance: No help about hiring appears in Freelancer, and none about policies appears before Enterprise.

### TUT-012 Closable help that reveals no ending

- Status: Confirmed
- Source: §3.6
- Description: The player can close each help once it is understood. The tutorial never reveals the ending.
- Acceptance: Each help has a close action, and a text review finds no hint of the ending.
