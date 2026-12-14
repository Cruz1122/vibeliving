# El Aserrador and meetings (ASE)

This file lists the requirements for the word-completion negotiation minigame and for the meetings that use it. See [the README](README.md) for field meanings.

## Unlock and start

### ASE-001 Unlock at the first client meeting

- Status: Confirmed
- Source: §2.3.1, §3.2.1, Tabla 25, Tabla 43, S04
- Description: S04 plays during the sleep that enters the day of a scheduled acquisition, and only if it has not played before. Finishing it unlocks El Aserrador. It does not start the minigame. A sleep with no scheduled acquisition does not play it.
- Acceptance: Sleep with no appointment does not start S04. The sleep that enters the first appointment day plays S04 once and leaves the appointment scheduled.
- Resolution [OQ-21](16_resolved_questions.md#oq-21-unlock-day-of-el-aserrador): El Aserrador unlocks at the end of S04.

### ASE-002 Starting a meeting

- Status: Confirmed
- Source: §2.2, Tabla 17
- Description: At 09:00 the client walks in and sits, using the same arrival as an employee starting a shift. The player starts the acquisition at the freelancer desk, or at the meeting table in Startup and Enterprise. The meeting needs a facing pair of chairs, the unlocked skill, and the hour. Escape does not leave it.
- Acceptance: Before 09:00 the furniture does not start the meeting. At 09:00 the client is walking in without a prompt. With two facing chairs the interact starts El Aserrador. One chair shows the missing-chair line and does not start it.

### ASE-003 Three meeting types

- Status: Confirmed
- Source: §2.3.1, Tabla 15, Tabla 41
- Description: El Aserrador resolves three meeting types. In an acquisition meeting the player talks to the shareholders or interlocutors of the client. In a daily meeting the player talks to employees. In a recovery meeting the player talks to the commercial interlocutor of the late project.
- Acceptance: Each meeting type seats the participants listed for it.

## Presentation

### ASE-004 Seated 3D meeting in first person

- Status: Confirmed
- Source: §2.3.1, §1.5.4, Tabla 31, Tabla 34
- Description: A meeting takes place in 3D with the protagonist seated. The camera stays in first person. The player can look around with the mouse and watch the reactions of the participants.
- Acceptance: During a meeting the mouse turns the camera within the seated view, and the movement keys do not move the protagonist.

### ASE-005 Stylized voices with subtitles

- Status: Confirmed
- Source: §2.3.1, §3.2.4, Tabla 34, §5.4, A38
- Description: Participants speak with stylized vocal sounds that are not intelligible. Readable subtitles carry the dialogue. The game needs no full voice acting.
- Acceptance: Every spoken line shows a subtitle, and the audio contains no intelligible words.

### ASE-006 Aserrador screen

- Status: Confirmed
- Source: Tabla 30, Figura 14, §4.8, A29
- Description: The screen shows the subtitle with the unfinished sentence, one box per letter of the missing word, the typed letters, a time bar, and the interlocutors. The wireframe shows the sentence above four boxes with the first letter filled and a time bar below. The boxes have enough contrast and size for fast reading.
- Acceptance: The screen shows all five elements at the lowest supported resolution with readable boxes.

### ASE-007 Varied reactions

- Status: Confirmed
- Source: §2.3.1, Tabla 30, Tabla 34, A23
- Description: The interlocutors react to each answer. The reactions vary among an awkward silence, looks, questions, and an indifferent continuation. The humor comes from responses that fit the context and never from random words.
- Acceptance: At least four distinct reactions exist, and two consecutive failures in a test can show different reactions.

## Phrase mechanic

### ASE-008 Complete the key word letter by letter

- Status: Confirmed
- Source: §2.3.1, Tabla 31, Figura 14, Tabla 41
- Description: Each phrase stops before a key word. The player completes the word letter by letter with the alphabetic keys. The boxes show the progress.
- Acceptance: Typing the correct letters in order fills the boxes and scores a hit for the phrase.

### ASE-009 Initial hint

- Status: Proposed
- Source: §2.3.1, Figura 14
- Description: Each phrase shows an initial hint. The proposed implementation reveals one letter, as the wireframe does with the first letter of "días".
- Acceptance: Each phrase starts with one letter revealed.
- Resolution [OQ-22](16_resolved_questions.md#oq-22-hint-letter): The hint is always the first letter.

### ASE-010 Failure by wrong letter or timeout

- Status: Confirmed
- Source: §2.3.1, Tabla 15
- Description: One wrong letter fails the phrase. Running out of time fails the phrase. A failure triggers an absurd response that the team wrote in advance, delivered through an alternative script line.
- Acceptance: A wrong letter ends the phrase at once and plays the failure response of that phrase. A timeout does the same.

### ASE-011 Each letter is evaluated once

- Status: Confirmed
- Source: §3.5, §5.2
- Description: The game evaluates each typed letter one time. During a phrase the alphabetic keys feed the word only and trigger no other action.
- Acceptance: One key press produces one letter evaluation, and pressing W, A, S, D, or E during a phrase moves nothing and interacts with nothing.

### ASE-012 No text generation at run time

- Status: Confirmed
- Source: §2.3.1, §1.5.3, Tabla 38
- Description: Every phrase, expected word, and failure response is written content stored in local data. The game generates no text at run time and calls no language model.
- Acceptance: A full meeting runs with the network disabled, and each line traces to an entry of the phrase data.

### ASE-013 Inferable words and tolerant matching

- Status: Confirmed
- Source: §2.3.1, §3.6, Tabla 37
- Description: The context must make the correct word inferable. No phrase can have a second reasonable answer that the game rejects. The proposed accessibility rule accepts any letter case and treats accented and unaccented vowels as equal. The first phrases must be inferable with no technical knowledge.
- Acceptance: Typing "dias" completes "días" under the proposed rule. In the Tabla 37 test, a player without technical knowledge passes the first meeting.

### ASE-014 Phrase difficulty

- Status: Confirmed
- Source: §2.3.1, Tabla 9, Tabla 33
- Description: The difficulty of a phrase depends on its word length, its time, and its vocabulary. The difficulty of the contract influences the vocabulary.
- Acceptance: The phrase data records word length and vocabulary level, and harder contracts draw from harder entries.
- Amendment (X-D4 / T-411, PROVISIONAL): Phrases whose keyword exceeds 8 letters use the long-word time tier (+2 s: 10 s in normal meetings, 7 s in recovery) computed by `AserradorRules.get_seconds_for_phrase()` before attribute bonuses, state modifiers, and the 3 s floor. No per-letter formula is used (#140).

## Scoring

### ASE-015 Normal meeting parameters

- Status: Confirmed
- Source: Tabla 15, Tabla 33
- Description: A normal meeting has 3 phrases with 8 seconds each. The player wins with at least 2 hits. A perfect victory is 3 hits.
- Acceptance: A normal meeting presents 3 phrases, each timer starts at 8 seconds, and 2 hits report a victory.
- Resolution [OQ-23](16_resolved_questions.md#oq-23-perfect-victory-in-a-normal-meeting): A perfect victory adds no contract effect and gives dopamina +5.
- Amendment (X-D4 / T-411, PROVISIONAL): Base phrase duration is 8 s for words up to 8 letters and 10 s for words over 8 letters (5 s / 7 s in recovery), owned by `AserradorRules` rather than a per-letter bonus.

### ASE-016 Recovery meeting parameters

- Status: Confirmed
- Source: Tabla 15, Tabla 33, T03
- Description: A recovery meeting for a late project has 5 phrases with 5 seconds each. The player wins with at least 3 hits. A perfect victory is 5 hits.
- Acceptance: T03. A recovery meeting presents 5 phrases with 5-second timers and separates the perfect, partial, and failure results.

### ASE-017 Each phrase changes one contract condition

- Status: Confirmed
- Source: §2.3.1, Tabla 16, Tabla 43, §5.1
- Description: A phrase can change the price, the deadline, the required work, or the quality of the associated project. A hit applies the favorable change and a failure applies the unfavorable one. The data stores the exact change of each phrase in lucas, work units, or hours. The player can read each consequence and tie it to the right project.
- Acceptance: After each phrase the screen names the condition that changed and its direction.

### ASE-018 Deltas commit once per meeting and to one contract

- Status: Confirmed
- Source: §2.3.1, Tabla 39, T03
- Description: The game accumulates the changes of the phrases as deltas and commits the result once when the meeting ends. The deltas apply only to the contract of that meeting.
- Acceptance: T03. After a meeting, the target contract changes by the sum of its deltas exactly once, and every other contract is unchanged.

### ASE-019 The global score resolves the meeting

- Status: Confirmed
- Source: §2.3.1, Tabla 13
- Description: The number of hits decides whether the meeting succeeds. A lost acquisition creates no active project. A recovery follows the payment and esteem rules of its result, even when phrases adjusted the contract during the meeting.
- Acceptance: A lost acquisition with one favorable phrase creates no project. A failed recovery loses the payment whatever the phrase deltas were.

### ASE-020 Elucubración helps in meetings

- Status: Confirmed
- Source: Tabla 18, Figura 5
- Description: The elucubración buff benefits El Aserrador while it is active. The form of the benefit is a balance decision.
- Acceptance: A meeting played during the buff shows the configured benefit.
- Resolution [OQ-24](16_resolved_questions.md#oq-24-elucubración-in-el-aserrador): The buff adds 2 seconds to each phrase.

## Content

### ASE-021 Phrase bank

- Status: Confirmed
- Source: §2.3.1, §2.3, A33
- Description: The team writes a bank of phrases. Each entry holds the sentence, the expected word, the failure response, and the deltas for the hit and for the failure. Each contract in the catalog links to its phrases.
- Acceptance: Every catalog contract resolves to enough phrases for a normal meeting and a recovery meeting.

### ASE-022 Reference phrases

- Status: Confirmed
- Source: Tabla 16, Figura 14
- Description: The GDD gives three reference phrases from the interviews and one implementation example. The deadline phrase lengthens the deadline on a hit and shortens it on a failure. The extra-feature phrase adds income without mandatory extra work on a hit and adds scope or a tighter deadline without pay on a failure. The AI-module phrase lowers the required work on a hit and raises it on a failure. The example is "El software estará listo dentro de cinco …" with the expected word "días" and the failure response "mañana".
- Acceptance: The phrase bank contains the four references with the consequences listed here.

## Daily meetings

### ASE-023 Daily meetings per active project

- Status: Confirmed
- Source: §2.3.1, Tabla 19, Tabla 41
- Description: The game generates daily meetings for each active project. Freelancer has no daily meetings with employees. The time and the place of a daily meeting are not defined in the GDD.
- Acceptance: In Startup, a day with two active projects generates a pending daily meeting for each, and a Freelancer day generates none.
- Resolution [OQ-25](16_resolved_questions.md#oq-25-daily-meetings): Daily meetings open at 09:00 and expire at 13:00, at a meeting table or by call. A skip costs 3 quality and 1 esteem. Delegation exists only in Enterprise.

### ASE-024 Skipping or delegating a daily meeting

- Status: Confirmed
- Source: §2.3.1
- Description: To avoid repetition, the player can skip or delegate a daily meeting according to the stage. Skipping or delegating has consequences for quality and esteem. A skipped meeting never grants a free improvement.
- Acceptance: A skipped daily meeting changes no condition in favor of the player.
- Resolution [OQ-25](16_resolved_questions.md#oq-25-daily-meetings): Daily meetings open at 09:00 and expire at 13:00, at a meeting table or by call. A skip costs 3 quality and 1 esteem. Delegation exists only in Enterprise.

### ASE-025 Who resolves meetings in each stage

- Status: Confirmed
- Source: §2.3.1, §2.3.2, Tabla 20
- Description: In Startup the founder is the main participant in meetings. In Enterprise employees can resolve meetings according to their attributes and the policies. The social skill of an employee sets the probability of resolving a meeting or a negotiation.
- Acceptance: In Enterprise, a delegated meeting resolves without the player, and its result varies with the social skill of the assigned employee.
- Resolution [OQ-25](16_resolved_questions.md#oq-25-daily-meetings): Daily meetings open at 09:00 and expire at 13:00, at a meeting table or by call. A skip costs 3 quality and 1 esteem. Delegation exists only in Enterprise.

### ASE-026 Time and saving during meetings

- Status: Confirmed
- Source: §2.3.1, §2.5, Tabla 19
- Description: The world clock keeps running during a meeting. Only the explicit pause stops it. The game offers no manual save in the middle of a meeting.
- Acceptance: A meeting advances the world clock, and the pause menu during a meeting shows no save action.
