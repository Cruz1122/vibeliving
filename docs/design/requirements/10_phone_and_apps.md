# Phone and applications (APP)

This file lists the requirements for the phone and its applications. See [the README](README.md) for field meanings.

### APP-001 Opening the phone

- Status: Confirmed
- Source: Tabla 17, Tabla 31, §3.4, Tabla 43, §5.3
- Description: The phone is an object in the quick access. The player opens it with P (the `open_phone` action) or selects it from the quick access. Opening the phone must not activate an object of the world at the same time. Closing the phone returns the camera control to the player.
- Acceptance: Pressing P opens the phone and triggers nothing else. Closing it restores the mouse look.

### APP-002 Six limited and independent applications

- Status: Confirmed
- Source: §3.4, Figura 13, §4.4, Tabla 8
- Description: The phone shows the time and six applications: Mensajes (Chateo), Crews, LinkedOut, ScrollTok, Stopify, and Linterna. Each application has a limited function and works independently of the others. The phone has parody icons and simple navigation.
- Acceptance: The home screen shows the clock and six icons, and each icon opens its application.

### APP-003 Time runs while the phone is open

- Status: Confirmed
- Source: §2.3.1
- Description: The world clock keeps running while the player uses the phone. It stops during explicit pause and at the [04:00 limit](07_time_and_save.md#tim-004-the-0400-limit).
- Acceptance: One real minute in LinkedOut advances the world clock as much as one real minute of exploration.

## Mensajes (Chateo)

Phone offers appear as cards in client conversations. On day 1, the tutorial client sends the first offer through Mensajes before the player hires employees. See [CON-007](03_contracts.md#con-007-offer-channels-and-conditions).

## Crews

### APP-004 Crews is the team channel, Mensajes carries the deadlines

- Status: Confirmed
- Source: §2.3, §2.8, §3.2.1, §3.4, Tabla 30
- Description: Crews shows team messages, the team view, and the daily meetings. Deadline warnings arrive in Mensajes, next to the project they concern.
- Acceptance: A contract close to its deadline produces a Mensajes warning.
- Resolution [OQ-14](16_resolved_questions.md#oq-14-place-of-the-contracts-screen): The personnel screen is a view inside Crews; the contracts view and the deadline warnings live in Mensajes (amended by GDD-D8, UX-D1 B).

### APP-005 Each Crews notification raises stress

- Status: Confirmed
- Source: §2.8, Tabla 18, Tabla 30, Figura 13
- Description: Each Crews notification raises estrés by a small amount. The amount is a balance value.
- Acceptance: The estrés bar rises by the configured amount when a notification arrives.

## LinkedOut

### APP-006 LinkedOut profile

- Status: Confirmed
- Source: §2.3, §3.2.1, Tabla 25, Tabla 30, S02
- Description: The player creates a fictional profile in LinkedOut. The creation of the profile is the first digital contact of the tutorial, as a proposed sequence. The screen shows the profile and no results.
- Acceptance: The player completes the profile creation on day 1, and the save records it.

### APP-007 LinkedOut never produces an opportunity

- Status: Confirmed
- Source: §2.3, §2.8, §3.4, Tabla 30, Figura 13
- Description: LinkedOut never generates a contract, a contact, or any other opportunity. No upgrade turns it into a source of contracts. The uselessness is deliberate.
- Acceptance: A 30-day test with a complete profile and the best phone records zero offers from LinkedOut.

## ScrollTok

### APP-008 ScrollTok content

- Status: Confirmed
- Source: §3.4, §4.4, Tabla 30, A31
- Description: ScrollTok shows fake clips, memes, and images that are heavily pixelated on purpose. The game plays a local set of animations. It has no adaptive algorithm, no access to real networks, and no real internet content.
- Acceptance: ScrollTok shows content with the network disabled, and every item comes from the game files.

### APP-009 ScrollTok effects

- Status: Confirmed
- Source: §2.8, Tabla 18, Tabla 19, Tabla 30, Tabla 31, Figura 13
- Description: The player changes the clip with the mouse wheel. ScrollTok raises dopamina and accelerates the clock, and the acceleration grows while the player stays. The acceleration respects deadlines and the 04:00 limit.
- Acceptance: A ScrollTok session raises dopamina, the clock speed after 30 seconds is higher than at the start, and the clock stops at 04:00.
- Resolution [OQ-32](16_resolved_questions.md#oq-32-time-multipliers-of-leisure) records the ScrollTok speed curve.

## Stopify

### APP-010 Stopify plays local music

- Status: Confirmed
- Source: §2.8, §3.4, §4.5, Tabla 30, Figura 13, A39
- Description: Stopify shows the available songs and plays the one that the player selects. The music is a local list included in the game: lo-fi, corporate, or ambient. The first catalog is the five AI-generated songs of the concept document, and it can grow according to licenses and availability.
- Acceptance: The player selects and hears each available song with the network disabled.
- Resolution [OQ-31](16_resolved_questions.md#oq-31-phone-and-vaper-levels): Each higher phone unlocks extra songs when the content exists.

## Devices

### APP-011 Higher phones

- Status: Confirmed
- Source: §2.8, §3.4, §4.5
- Description: A higher phone can recover more dopamina or unlock songs and appearances. The GDD does not list the phone levels or the unlocks of each.
- Acceptance: The data files define each phone level with its dopamina factor and its unlocks, and buying a higher phone applies them.
- Resolution [OQ-31](16_resolved_questions.md#oq-31-phone-and-vaper-levels): Three phone levels with ScrollTok dopamina x1.0, x1.5, and x2.0. Three vaper levels with +15, +25, and +40.

### APP-012 Upgrades never make a useless application useful

- Status: Confirmed
- Source: §2.8
- Description: No device upgrade turns a useless application into a source of contracts.
- Acceptance: The offer generator has no input from the phone level.

### APP-013 The computer is only a vibecoding station

- Status: Confirmed
- Source: §3.4
- Description: The computer is exclusively the vibecoding station. It is not a navigable operating system and it hosts no application.
- Acceptance: Interacting with a computer opens the vibecoding flow and nothing else.
