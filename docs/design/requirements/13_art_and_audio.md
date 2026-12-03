# Art and audio direction (ART, AUD)

This file lists the requirements for the visual style, the animation, and the sound. See [the README](README.md) for field meanings.

## Visual direction

### ART-001 Stylized low poly 3D

- Status: Confirmed
- Source: §1.5.4, §4, §4.1, §5.4
- Description: The game uses a stylized low poly 3D style. Human proportions are close to natural. Buildings and furniture use simple geometry. Models use few polygons, consistent materials, and reused variants. The coherence of the style supports immersion.
- Acceptance: An art review confirms that every model follows the low poly style.

### ART-002 First person at all times

- Status: Confirmed
- Source: §1.5.4, Tabla 34
- Description: The camera stays in first person, including the seated interaction in meetings. The hands of the avatar are visible during interactions.
- Acceptance: No gameplay moment shows the protagonist from outside, apart from cinematics.

### ART-003 Contrast between neighborhood and technology

- Status: Confirmed
- Source: §1.5.4, §3.1.1, §5.4
- Description: The world combines an everyday Colombian street, cartoonish digital interfaces, and a corporate dashboard look that gets more saturated. Neighborhood facades and shops recognizable by their parodies contrast with corporate spaces built from simple furniture. The palette of the GDD document does not set the palette of the game.
- Acceptance: The art bible defines a game palette of its own.

### ART-004 No invented captures and no copied resources

- Status: Confirmed
- Source: §4, §4.1, §1.3
- Description: The team presents no concept figure as a capture of the finished game. The team copies no resource from Schedule I or from any other reference title.
- Acceptance: Every published image is a real capture or is labeled as concept art.

### ART-005 Avatar

- Status: Confirmed
- Source: Tabla 34, A18, A19
- Description: The avatar is shown in first person with visible hands and natural proportions. Its sounds and animations are steps, the use of objects, sitting down, and pressing the button.
- Acceptance: Each of the four actions has an animation and a sound.

### ART-006 Employees

- Status: Confirmed
- Source: Tabla 34, §4.1, A17, A19, A20
- Description: Employees are low poly humans with varied clothes and silhouettes and distinct postures. They have animations for work, distraction, surprise, walking, and leaving. The scene of distracted employees must read with no dialogue: the arm on the desk, the tilted head, the hidden phone, and the abrupt return to a working posture.
- Acceptance: A tester watching with no sound and no text identifies distraction and the return to work.

### ART-007 Clients and vendors

- Status: Confirmed
- Source: Tabla 34, A16, A23
- Description: Clients and vendors use simple and readable models. They express themselves through posture and gesture. They have stylized vocalizations, subtitles, and meeting reactions.
- Acceptance: Each client and vendor model has at least one reaction animation.

### ART-008 Vibecoding presentation

- Status: Confirmed
- Source: Tabla 34, A27, A28
- Description: The dashboard builds up by parts. The timing bar has strong contrast. The sounds are a short hit or error sound, the click of the button, and a fan or ambient sound.
- Acceptance: The bar and its zone remain readable over each of the four dashboard styles.

### ART-009 El Aserrador presentation

- Status: Confirmed
- Source: Tabla 34, Figura 14, A29
- Description: El Aserrador uses letter boxes, a timer, subtitles, and a seated camera. Its sound uses unintelligible voices, awkward pauses, and humorous reactions.
- Acceptance: A meeting shows the four visual elements and plays a pause or a reaction after each answer.

### ART-010 Consumables and leisure objects

- Status: Confirmed
- Source: Tabla 34, A12, A13, A14, A22
- Description: Consumables and leisure objects have simple silhouettes and parody labels. The phone and the console are recognizable. Each has a use animation, a short sound, and feedback on the bars.
- Acceptance: Each consumable and leisure object has a model or icon, a use animation, and a sound.

### ART-011 Buildings and modular reuse

- Status: Confirmed
- Source: §4.2, Tabla 38
- Description: Buildings use neighborhood facades, windows, doors, commercial signs, and simple furniture. The recommendation is to limit the materials and to reuse wall, floor, and ceiling modules to cut production work.
- Acceptance: The buildings share one module kit and one material set.

### ART-012 Day and night look

- Status: Confirmed
- Source: §4.5, §3.1.1
- Description: The day shows the everyday character of the street. The night uses the lights of shops and windows with discreet ambient variations.
- Acceptance: Shop and window lights turn on at night.

## Identity of each chapter

### ART-013 Freelancer identity

- Status: Confirmed
- Source: Tabla 35, §4.6
- Description: Freelancer shows a small house, a desk, and a basic laptop in an intimate and limited space. Its sound is domestic ambience, clicks, and Crews chimes.
- Acceptance: The house matches the description at the start of a new game.

### ART-014 Startup identity

- Status: Confirmed
- Source: Tabla 35, §4.6
- Description: Startup shows a building of two floors that starts empty. The player places the stations and the decoration. Its sound has more keyboards, stylized voices, and notices.
- Acceptance: The office ambience gets denser as the number of working employees rises.

### ART-015 Enterprise identity

- Status: Confirmed
- Source: Tabla 35, §4.6
- Description: Enterprise shows a building of three floors that starts empty, with a larger scale, more stations, and free furnishing. Its sound is a corporate ambience with employee activity and no anticipated threat music.
- Acceptance: The Enterprise soundtrack has no cue that hints at the ending.

### ART-016 Ending identity

- Status: Confirmed
- Source: Tabla 35, §5.4
- Description: The ending shows a fictional news item and a montage that goes from success to the job at D2. The sound changes ambience and closes with music in an ironic contrast. The final scene keeps the satirical tone.
- Acceptance: The ending has its own ambience and closing music.

### ART-017 Stages differ by space and purchases

- Status: Confirmed
- Source: §4.6
- Description: The visual difference between stages comes from the purchased space and the purchases of the player. A stage never swaps in a fully furnished interior.
- Acceptance: A Startup with no purchases looks empty.

### ART-018 Special areas

- Status: Confirmed
- Source: §4.7, Tabla 37
- Description: D2 reads as a food shop with products of fictional brands such as Speedmin and Human. Ntronix shows technology, furniture, and devices on displays with prices. The shower, the bed, and the console are clearly different by function.
- Acceptance: In the Tabla 37 test, 4 of 5 testers identify the function of each special area.

## Audio

### AUD-001 Music

- Status: Confirmed
- Source: §4.5, A39
- Description: The music combines lo-fi, deliberately absurd corporate music, and variations by establishment.
- Acceptance: At least two establishments have a distinct music variation.

### AUD-002 Ambience

- Status: Confirmed
- Source: §3.1.1, §4.5, A36
- Description: The world has urban ambience and office sounds. Street sounds, steps, doors, computers, and chimes build the everyday feel.
- Acceptance: The street and the office each have an ambience loop, and the five sound types exist.

### AUD-003 Interface and minigame sounds

- Status: Confirmed
- Source: §4.8, Tabla 34, A37
- Description: The game has chimes, hit sounds, and error sounds. Interface sounds are short and distinguishable.
- Acceptance: A hit, an error, a purchase, and a notification each have a different sound.

### AUD-004 Sound matches the action

- Status: Confirmed
- Source: §5.2
- Description: Each audiovisual effect corresponds to the action that generates it. No effect plays for an action that did not happen.
- Acceptance: A recorded session shows no feedback without its cause.
