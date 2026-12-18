# World, buildings, shops, and assets (WLD)

This file lists the requirements for the street, the interiors, the shops, and the placement of purchased objects. See [the README](README.md) for field meanings.

## Street

### WLD-001 One connected street

- Status: Confirmed
- Source: §1.5, Tabla 4, §2.4, §3.1, Figura 7
- Description: The world is one connected street of a fictional Colombian city. The street is not a reproduction of a real city. It gives access to the house, the two company buildings, the shops, and a decorative parking lot. The proposed layout puts the house, D2, Ntronix, and the neighborhood shop on one side of the main street and Startup, Enterprise, and the parking lot on the other.
- Acceptance: The player walks from the house to every other location with no loading screen that breaks the street.

### WLD-002 Compact scale

- Status: Confirmed
- Source: §3.1, Tabla 38
- Description: The street has a compact scale. The distance between the house, the shops, and the offices matters to the player and does not turn a trip into a burden.
- Acceptance: The walk between the two farthest doors takes a small fraction of a game day at running speed.

### WLD-003 Movement on foot only

- Status: Confirmed
- Source: §2.4, §3.1, §4.7
- Description: The player moves on foot in first person. The game has no playable vehicles.
- Acceptance: No vehicle in the world accepts an interaction.

### WLD-004 Map boundary with a humorous message

- Status: Confirmed
- Source: §2.4
- Description: Barriers close the perimeter of the map. When the protagonist tries to leave, the game shows a humorous message that justifies the barrier.
- Acceptance: At each exit of the street the player is stopped and sees the message.

### WLD-005 The street stays stable through the story

- Status: Confirmed
- Source: §3.2.2
- Description: The street is a stable reference. The shops that the protagonist visits as a customer in Freelancer remain while the company grows. D2 becomes the workplace of the protagonist in the ending.
- Acceptance: The same shops are open in the three stages.

### WLD-006 Collisions

- Status: Confirmed
- Source: §5.2, Tabla 8
- Description: Collisions stop the player from passing through buildings and furniture.
- Acceptance: A walk test against every wall and every furniture type finds no pass-through.

### WLD-007 Readable world with signage

- Status: Confirmed
- Source: §4.5, §4.7, §4.2, Tabla 37
- Description: Doors, sidewalks, stairs, and interiors are easy to read. Signage lets the player find each place with no complex map on the screen. Interactive objects stand out by proximity and a contextual cue, and decoration must not confuse the player.
- Acceptance: In the Tabla 37 test, 4 of 5 testers identify the function of the key spaces.

## Buildings

### WLD-008 Freelancer house

- Status: Confirmed
- Source: Tabla 22, Tabla 27, Figura 9, §3.3.6, A03
- Description: The house has one room and is available from the start. It holds the bed, the computer, an installable shower, decoration, and leisure objects. The proposed layout has the computer and the entrance on one side, the bed and the shower slot on the other, and free space in the middle.
- Acceptance: A new game places the player in the house with a usable bed and computer.

### WLD-009 Startup building

- Status: Confirmed
- Source: Tabla 22, Tabla 28, Figura 10, §3.1.2, A04
- Description: Startup is a building of two empty floors joined by a staircase. It costs 5,000 lucas. Both floors are free space for stations, furniture, and meetings.
- Acceptance: After the purchase the player reaches both floors by the stairs and can place a station on each.

### WLD-010 Enterprise building

- Status: Confirmed
- Source: Tabla 22, Tabla 29, Figura 11, §3.1.2, A05
- Description: Enterprise is a building of three empty floors joined by stairs. It costs 100,000 lucas. It gives more surface and free decoration.
- Acceptance: After the purchase the player reaches the three floors and can place a station on each.

### WLD-011 Rooms for supervision

- Status: Confirmed
- Source: §2.3.2, Tabla 28
- Description: The company buildings are divided into work rooms. The supervision rule uses the room that the player is in.
- Acceptance: Each station belongs to exactly one room, and the game reports the room of the player.

### WLD-012 Meeting table

- Status: Confirmed
- Source: Tabla 17, Tabla 28, A09
- Description: A meeting table is an object of the world. The player approaches it to start a pending meeting.
- Acceptance: A placed meeting table offers the meeting interaction when a meeting is pending.
- Resolution [OQ-25](16_resolved_questions.md#oq-25-daily-meetings): Daily meetings open at 09:00 and expire at 13:00, at a meeting table or by call. A skip costs 3 quality and 1 esteem. Delegation exists only in Enterprise.

## Shops

### WLD-013 D2

- Status: Confirmed
- Source: Tabla 22, §3.3.6, §4.7, Tabla 26, A06
- Description: D2 is a food shop that is open from the start. It sells papas, Speedmin, and other foods. It reads as a recognizable food shop with products of fictional brands. It is also the setting of the epilogue.
- Acceptance: The player buys each of the three consumables at D2 on day 1, subject to the balance rule.
- Amendment (GDD-D2 "Shop lock", T-529): while the tutorial mission `m03_basic_consumerism` is open, D2 sells only Speedmin. Every other display stays closed and shows the sign "Disponible al terminar el tutorial" on its label and prompt; a refused purchase shows the same text, never "Producto no disponible". The shops open fully when the mission ends. The same lock applies to Ntronix and the tienda de barrio.

### WLD-014 Ntronix

- Status: Confirmed
- Source: Tabla 22, §3.3.6, §4.7, Tabla 26, A07
- Description: Ntronix is open from the start. It sells computers, furniture, phones, vapers, and the WasteStation, and it buys assets back. Its catalog grows with each stage. The shop shows its products on displays with prices.
- Acceptance: Ntronix offers all five categories, and its catalog is larger in Startup than in Freelancer.
- Resolution [OQ-43](16_resolved_questions.md#oq-43-ntronix-catalog-by-stage): Ntronix adds the workstation and the meeting table at Startup and the best computer at Enterprise.

### WLD-015 Neighborhood shop

- Status: Resolved
- Source: Tabla 22, Figura 7, A08
- Description: The tienda de barrio is a complementary shop that is open from the start. The GDD leaves its concrete function to the available catalog.
- Acceptance: The team records a function and a catalog for the shop, or records that it is decorative.
- Resolution [OQ-42](16_resolved_questions.md#oq-42-neighborhood-shop): The tienda de barrio sells papas only, at the D2 price.
- Amendment (2026-12-14, owner decision): the papas street stand added for GDD-D4 (#413) was removed in 1.1.0. It read as a placeholder dropped on the lawn. Papas stay on sale at D2 only, as in 1.0.0, and the tienda de barrio is not in the map until it has a real model and a place.

### WLD-016 Parking lot

- Status: Confirmed
- Source: §2.4, Tabla 22, §3.1, §3.3.6, §4.7, A08
- Description: The parking lot is decoration. It has no minigame, no reward, no mission, and no usable vehicle. It exists to make the urban setting coherent.
- Acceptance: The parking lot contains no interactive object.

### WLD-017 Buying and selling

- Status: Confirmed
- Source: Tabla 30, §4.8, Tabla 22
- Description: The shop screen shows the catalog, the price, the level, the balance, and the restrictions of each item. The player confirms each purchase. The player can sell an asset for a fraction of its price. An insufficient balance produces a short notice.
- Acceptance: Each purchase needs a confirmation, and a purchase above the balance shows the notice and changes nothing.

### WLD-018 Catalog unlocked by stage

- Status: Confirmed
- Source: §2.2, Tabla 8, Tabla 22, Tabla 26, Tabla 28, Tabla 29
- Description: Each asset has an availability by stage. The stage purchase unlocks better product categories. The GDD does not list which products belong to each stage.
- Acceptance: The data files give each product a minimum stage, and a product above the current stage cannot be bought.
- Resolution [OQ-05](16_resolved_questions.md#oq-05-prices): Prices are fixed in 18_balance_baseline.md, from 35 lucas for papas to 9,000 for the best computer.
- Resolution [OQ-43](16_resolved_questions.md#oq-43-ntronix-catalog-by-stage): Ntronix adds the workstation and the meeting table at Startup and the best computer at Enterprise.

## Assets and placement

### WLD-019 Asset data

- Status: Confirmed
- Source: §2.1, Tabla 8
- Description: The assets are laptops, computers, desks, furniture, the shower, the WasteStation, the phone, and the vaper. Each asset has an owner, a price, a level, a location, a benefit, and an availability by stage.
- Acceptance: Each asset in data has the six properties.
- Resolution [OQ-05](16_resolved_questions.md#oq-05-prices): Prices are fixed in 18_balance_baseline.md, from 35 lucas for papas to 9,000 for the best computer.

### WLD-020 Furniture placement

- Status: Confirmed
- Source: Tabla 17, §2.2, §3.1, §4.2, Tabla 30
- Description: The player places a purchased station or decoration in an owned interior. The placement needs free space and passes a collision check. Placed furniture must respect circulation, stairs, and the access space of each object.
- Acceptance: A placement that overlaps another object, a wall, or a staircase is refused, and a valid placement stays where the player put it.
- Resolution [OQ-44](16_resolved_questions.md#oq-44-quick-access-and-inventory): Furniture that is bought and not yet placed stays in the inventory until the player places it.

### WLD-021 Installable shower

- Status: Confirmed
- Source: Tabla 17, Tabla 22, §3.3.1.2, Figura 9
- Description: The shower is an asset that the player buys and installs. The house has a place for it. Installing showers is a secondary objective.
- Acceptance: A new game has no usable shower, and an installed shower offers its interaction.

### WLD-022 Free decoration

- Status: Confirmed
- Source: §2.6, §3.1, Tabla 29, Tabla 36
- Description: The player furnishes the house and the company buildings as they like. The game must let the player enjoy the furnished space and the freed time, so that the ending carries a loss that the player recognizes.
- Acceptance: Decoration items with no mechanical benefit can be bought and placed.

### WLD-023 Interaction table

- Status: Confirmed
- Source: Tabla 17
- Description: The world offers eleven interactions: the Startup and Enterprise doors, the computer, the meeting table or call, the selected phone, the selected vaper, the installed shower, the bed, the WasteStation, the consumables, the furniture, and the employee. Each interaction has the requirement and the result that Tabla 17 lists.
- Acceptance: Each of the eleven interactions is refused when its requirement is unmet and gives its listed result when the requirement is met.
