"""Write 16_resolved_questions.md and inject the Decision lines into the requirement files.

Usage: python3 -I decisions.py <requirements_dir>
Idempotent: it removes the Resolution lines it finds before writing them again.
"""

import re
import sys
from pathlib import Path

GDD = "GDD proposal"
EXT = "GDD proposal, extended by the catalog"
CAT = "Catalog decision"
REPO = "Repository fact"
WEB = "External source"

SOURCES = {
    "OQ-01": "§2.3",
    "OQ-02": "§2.3",
    "OQ-03": "§2.3, Tabla 43",
    "OQ-04": "Tabla 11, Tabla 33",
    "OQ-05": "Tabla 33",
    "OQ-06": "Tabla 11",
    "OQ-07": "Tabla 4, Tabla 33",
    "OQ-08": "§2.3, Tabla 27",
    "OQ-09": "§2.2",
    "OQ-10": "§2.3, Tabla 13",
    "OQ-11": "§2.2",
    "OQ-12": "§2.3",
    "OQ-13": "§2.3.1",
    "OQ-14": "§3.4, Tabla 30",
    "OQ-15": "Tabla 9",
    "OQ-16": "Tabla 14",
    "OQ-17": "§2.3.1",
    "OQ-18": "Tabla 14",
    "OQ-19": "§2.2",
    "OQ-20": "§2.2, §3.3.2.2",
    "OQ-21": "Tabla 25",
    "OQ-22": "§2.3.1",
    "OQ-23": "Tabla 15",
    "OQ-24": "Tabla 18",
    "OQ-25": "§2.3.1",
    "OQ-26": "§2.2, §2.3.1",
    "OQ-27": "Tabla 18",
    "OQ-28": "Tabla 18",
    "OQ-29": "§2.3.1",
    "OQ-30": "Tabla 17",
    "OQ-31": "§2.8",
    "OQ-32": "Tabla 19",
    "OQ-33": "§2.3.1",
    "OQ-34": "§2.3.1",
    "OQ-35": "§2.3",
    "OQ-36": "§2.3.2",
    "OQ-37": "§2.3.2",
    "OQ-38": "Tabla 13",
    "OQ-39": "Tabla 18",
    "OQ-40": "Tabla 28, §2.3.2",
    "OQ-41": "§2.3.2, Tabla 21",
    "OQ-42": "Tabla 22",
    "OQ-43": "Tabla 22",
    "OQ-44": "Figura 12",
    "OQ-45": "Tabla 31",
    "OQ-46": "Tabla 38",
    "OQ-47": "Tabla 7",
    "OQ-48": "§7.1",
    "OQ-49": "§8.2",
    "OQ-50": "Tabla 8, §2.2",
    "OQ-51": "Tabla 13",
    "OQ-52": "Tabla 9, Tabla 14",
}

SHORT_FOR = {  # summary for one requirement when the general summary leaves out its part
    ("OQ-01", "ECO-006"): "A renewal counts as a new purchase and needs enough balance. This narrows the sentence that lists a subscription as an obligation.",
    ("OQ-20", "ECO-010"): "Raising a tool level charges the full price of the new level and starts a new 5-day period.",
    ("OQ-03", "EMP-009"): "A developer cannot produce at a station with no active subscription.",
    ("OQ-04", "EMP-003"): "Salaries are 150, 300, and 550 lucas per day for junior, intermediate, and senior.",
    ("OQ-36", "EMP-003"): "Startup offers juniors and intermediates. Seniors appear from Enterprise.",
    ("OQ-36", "EMP-004"): "Candidates come from the archetype presets.",
    ("OQ-07", "CON-025"): "A delivered or cancelled commission can be offered again after 3 game days.",
    ("OQ-10", "CON-020"): "A late delivery with the penalty pays 60 % and gives esteem -8.",
    ("OQ-10", "CON-021"): "A perfect recovery counts as on time. A partial one pays in full with esteem -8. A failure pays nothing with esteem -15.",
    ("OQ-10", "CON-022"): "A cancellation gives esteem -12. Esteem below 20 rises 2 points per day until the client offers again.",
    ("OQ-14", "CON-018"): "The player delivers from the contracts view of Crews.",
    ("OQ-17", "VIB-008"): "One attempt per crossing is final.",
    ("OQ-26", "WEL-004"): "Start values are dopamina 50, sueño 0, estrés 20, and elucubración 0.",
    ("OQ-26", "WEL-009"): "Elucubración rises 3 per game hour, plus 6 while vibecoding. The buff multiplies work per hit by 1.5 and the zone by 1.25.",
    ("OQ-31", "APP-010"): "Each higher phone unlocks extra songs when the content exists.",
    ("OQ-34", "EMP-005"): "Discipline sets the departure time, from 17:00 to 19:00 in steps of 30 minutes.",
    ("OQ-35", "UIX-002"): "The main menu hides the continue entry for a finished save.",
    ("OQ-39", "EMP-010"): "The state factors are 1.1 for observed work, 1.0 for unobserved work, and 0.1 for distraction.",
    ("OQ-39", "EMP-014"): "An unobserved employee is distracted with a chance of 20 % plus 0.6 per point of ScrollTok dependence, minus 0.6 per point of discipline, plus 30 when dopamina is below 25.",
    ("OQ-39", "EMP-017"): "At a day change, estrés of 85 or more gives a 50 % chance of resignation, and estrés of 100 makes it certain.",
    ("OQ-44", "WLD-020"): "Furniture that is bought and not yet placed sits in a sixth quick access slot.",
}


def slug(oid: str, title: str) -> str:
    """GitHub heading anchor: lower case, punctuation dropped, spaces to hyphens, letters with accents kept."""
    return re.sub(r"[^\w\- ]", "", f"{oid} {title}".lower()).replace(" ", "-")


SECTIONS = ["Economy", "Contracts", "Minigames", "Wellbeing", "Time", "Employees", "World and interface", "Technical and production"]

# id, section, title, basis, state, question, decision, short, reason, affects
D = [
 ("OQ-01", 0, "Renewal of a subscription with a low balance", CAT, "Closed",
  "Is the renewal of a tool subscription an obligation that can push the balance further below zero?",
  "No. A renewal buys a new 5-day period, and the game charges it only when the balance covers it. The initial debt of 80 lucas already paid the first 5 days of level I on the first station. A salary for a day already worked is always charged, even into a negative balance. At a day change the game charges payroll first and renewals second.",
  "A renewal is charged only when the balance covers it. Salaries for days already worked are always charged. Payroll is charged before renewals.",
  "The GDD is not consistent here. It lists subscriptions among the obligations, and its proposal lets a contracted obligation push the balance below zero. It also requires a station to degrade when money is missing, in ECO-011 and in test T04, and that can only happen when a renewal can be refused. The catalog picks the second reading. This resolution therefore narrows the sentence of ECO-006 that lists a subscription as an obligation: only a period that already started counts. Payroll goes first because it is the cost already accrued.",
  ["ECO-006", "ECO-010", "ECO-011"]),
 ("OQ-02", 0, "Renewal priority and grace period", CAT, "Closed",
  "Which stations keep their tool when money covers only some renewals, and is there a grace period?",
  "Each station has its own 5-day period that starts when its tool is activated. On a day with several renewals the game runs two passes over the stations that are due, oldest station first. Pass one pays level I for every station. Pass two pays the difference to keep the configured level. A station that cannot pay level I enters contingency mode. There is no grace period. The player can pay the full price of any available level at any time, and that payment starts a new 5-day period. In the check of ECO-010, the fifth day is counted for each station from its own activation. Example for the check of ECO-011: with 2,240 lucas and 5 level IV stations due on one day, every station pays level I for 400 lucas, two stations pay the difference of 920 lucas each, and the balance ends at 0. Two stations keep level IV and three drop to level I.",
  "Stations renew on their own 5-day period. Level I is paid first for every due station, oldest first, then the upgrades. No grace period.",
  "Two passes keep the largest number of stations working, which matches the GDD text that the remaining stations drop to the basic tool. A grace period would add a second timer for no gain.",
  ["ECO-010", "ECO-011"]),
 ("OQ-03", 0, "Contingency mode", CAT, "Closed",
  "What triggers contingency mode, how much lower is its performance, and which dashboard style does it show?",
  "A station is in contingency mode while it has no active subscription. The player can still vibecode there with a tool factor of 0.5, half of level I, and the same 20 % zone. The screen shows the level I dashboard style. A developer employee cannot produce at a station in contingency mode.",
  "A station with no active subscription works at factor 0.5 for the player only, with the level I dashboard style.",
  "The GDD calls contingency individual work with no paid agent. Idle employees at a station with no tool fit the premise that the staff cannot work without AI, and the level I style needs no new art.",
  ["ECO-012", "VIB-018", "EMP-009"]),
 ("OQ-04", 0, "Salaries, settlement, and unpaid payroll", EXT, "Closed",
  "What are the salaries, the settlement period, and the policy that removes employees when payroll is unpaid?",
  "Salaries are 150 lucas per day for a junior, 300 for an intermediate, and 550 for a senior. The game settles payroll at each day change for the day worked, which is the GDD proposal. The charge always applies. A day change that leaves the balance negative after settlement counts as an unpaid day, and Crews warns the player. From the second unpaid day in a row, each unpaid day makes the most recently hired employee resign.",
  "Daily settlement at 150, 300, and 550 lucas. From the second unpaid day in a row, the newest employee resigns at each day change with a negative balance.",
  "A gradual loss keeps the operation recoverable, which the GDD requires. The salaries make a staff that works profitable and a staff that never works a loss, as the balance baseline checks.",
  ["ECO-013", "ECO-014", "EMP-003"]),
 ("OQ-05", 0, "Prices", CAT, "Closed",
  "What are the prices of consumables, furniture, computers, phones, vapers, the shower, and the WasteStation?",
  "Papas 35/120/375 and Speedmin 70/240/750 by stage (Freelancer/Startup/Enterprise), Human 60. Desk 120, chair 40, meeting table 300, decoration items from 30 to 200. Computers: portátil básico 300, computador de escritorio 900, workstation 3,000, torre de alto rendimiento 9,000. Phone level 2 800 and level 3 4,000. Vaper levels 100, 400, and 1,500. Shower 500. WasteStation 1,200. All prices are in lucas.",
  "Prices are fixed in 18_balance_baseline.md, from 35 lucas for papas to 9,000 for the best computer.",
  "The prices sit between one hour and a few days of the income of the stage that unlocks each item, so each purchase delays the next stage fee by a visible amount.",
  ["ECO-022", "WLD-018", "WLD-019"]),
 ("OQ-06", 0, "Resale fraction", EXT, "Closed",
  "Is the resale fraction 50 % for every asset?",
  "Yes. Every asset resells for 50 % of its purchase price at Ntronix, including an installed shower and a placed station. Consumables are not assets and cannot be resold. A subscription gives no refund.",
  "Every asset resells for 50 %. Consumables and subscriptions return nothing.",
  "The GDD proposes 50 %. One fraction with no exception is the simplest rule that the player can predict.",
  ["ECO-009"]),

 ("OQ-07", 1, "Split of the 30 commissions", CAT, "Closed",
  "How do the roughly 30 commissions split across the three stages and across clients?",
  "Freelancer has 10 commissions, Startup 12, and Enterprise 8, across 12 clients. Four clients start in Freelancer and return in later stages with higher prices. Five more clients appear in Startup and three in Enterprise. A commission that was delivered or cancelled can be offered again after 3 game days, so offers never run out. Each day change draws new offers from the free commissions of the current stage and of earlier stages, weighted by client esteem: up to 3 per day in Freelancer and Startup, and up to 4 in Enterprise. An offer that the player does not accept expires at the next day change.",
  "10 Freelancer, 12 Startup, and 8 Enterprise commissions across 12 clients. A finished commission returns after 3 days. Up to 3 offers per day, and 4 in Enterprise.",
  "The game fixes no length for a stage, so a finite list of single-use commissions would strand a slow player. Recycling keeps the content target of 30. The supply check of 18_balance_baseline.md confirms that these counts, the cooldown, and the offer rate cover the work of each reference case.",
  ["CON-005", "CON-025"]),
 ("OQ-08", 1, "Contacts and physical encounters", CAT, "Closed",
  "How do contacts and physical encounters deliver an offer?",
  "A contact is a client with esteem of 50 or more and at least one delivered contract. A contact sends recurring offers through Crews. A physical encounter is one client NPC who stands at a fixed spot on the street between 09:00 and 17:00, at most one per day. The player presses E on the client to open the offer.",
  "A contact is a client with esteem of 50 or more who writes through Crews. One client per day waits on the street and offers a contract with E.",
  "Both channels reuse systems that already exist: Crews, esteem, and the interaction key.",
  ["CON-007"]),
 ("OQ-09", 1, "Contracts gated by tool or equipment", CAT, "Closed",
  "Which contracts require a minimum tool level or equipment level?",
  "None. The stage and the client esteem are the only gates on an offer.",
  "No contract requires a tool level or an equipment level.",
  "The GDD says only that tools can condition contracts. A gate would strand the player after a degradation and would add a system that nothing else needs.",
  ["CON-012"]),
 ("OQ-10", 1, "Payment and esteem amounts", CAT, "Closed",
  "What is the payment formula for low quality, and what are the amounts of the late penalty and of the esteem changes?",
  "A delivery with quality at or above the expected quality pays 100 % and gives esteem +8. Quality up to 25 points below the expected value gives esteem -3 and pays a share that falls linearly from 100 % at the expected value to 70 % at 25 points below. Quality more than 25 points below pays 50 % and gives esteem -10. A late delivery with the penalty pays 60 % of that amount and gives esteem -8 in place of any gain. A perfect recovery counts as an on-time delivery. A partial recovery pays as on time and gives esteem -8. A failed recovery pays nothing and gives esteem -15. A cancellation gives esteem -12. A new client starts at esteem 50. A client offers contracts at esteem 20 or more, and esteem below 20 rises 2 points per day until it reaches 20.",
  "Quality at or above expected pays 100 %. Up to 25 points below, the share falls linearly from 100 % to 70 %. More than 25 points below pays 50 %. A late penalty pays 60 %. Esteem changes run from +8 to -15.",
  "The GDD pays partially only for very low quality, so the middle band costs esteem and a graded share of the price. The slow recovery below 20 keeps a client from being lost for good, as the GDD requires.",
  ["CON-019", "CON-020", "CON-021", "CON-022", "CON-023"]),
 ("OQ-11", 1, "Esteem target, reputation, and fame", CAT, "Closed",
  "When does esteem refer to the person and when to the company, and how are reputation and fame computed?",
  "Each client has one esteem value for the whole game. The interface labels it as trust in the protagonist during Freelancer and as trust in the company from the Startup purchase on. The value carries over unchanged. The aggregate reputation is the mean esteem of the clients with at least one accepted contract, and it is display only. Fame is a flag set by the Enterprise purchase. It unlocks the Enterprise commissions and raises the daily offers from 3 to 4, as OQ-07 states.",
  "One esteem value per client, relabeled from person to company at Startup. Reputation is the mean esteem. Fame is a flag set at Enterprise.",
  "A relabel changes no data and keeps the relationships that the player built. The GDD says the aggregate is informative and that fame widens opportunities.",
  ["CON-023", "CON-024"]),
 ("OQ-12", 1, "Change requests", CAT, "Closed",
  "What triggers a change request, how often, and what does a rejection cost?",
  "A project gets at most one change request. Each day change gives a 25 % chance while the project is between 30 % and 80 % of progress. The request arrives through Crews. It adds 20 % to the required work. The player can negotiate it in a normal meeting: a win adds 25 % to the price and a loss adds nothing. The player can also reject it, which keeps the conditions and gives esteem -3. The introduction contract and the days before El Aserrador unlocks have no change requests.",
  "At most one per project, with a 25 % daily chance between 30 % and 80 % of progress. Rejecting costs 3 esteem.",
  "One request per project keeps the event meaningful with a catalog of 30. The meeting reuses the phrase of the GDD about extra features at an extra price.",
  ["CON-015"]),
 ("OQ-13", 1, "Unexpected events", CAT, "Closed",
  "How often do unexpected events happen, how long do they last, and what does each one do?",
  "From day 4 each day change gives a 15 % chance of one event, and 20 % from Startup. An AI outage lasts 2 game hours: every station works at the contingency factor and employees idle. An employee absence keeps one random employee away for the day with the salary still charged. A change of requirements triggers the change request of one active project. A connectivity problem lasts 1 game hour: Crews delivers nothing until it ends and ScrollTok is unavailable. A HUD notice announces each event.",
  "One event per day at most, with a 15 % chance from day 4 and 20 % from Startup. Durations run from 1 game hour to one day.",
  "Each event reuses a rule that already exists, so the four events add no system. The notice goes to the HUD because Crews itself can be down.",
  ["CON-026"]),
 ("OQ-14", 1, "Place of the contracts screen", CAT, "Closed",
  "From which device or place does the player open the contracts screen and deliver a project?",
  "Crews holds three views: messages, contracts, and team. The contracts view is the contracts screen of the GDD, and the player accepts, cancels, and delivers from it. The team view is the personnel and policies screen. Opening a view adds no stress. Only a notification does.",
  "The contracts screen and the personnel screen are views inside Crews.",
  "Offers already arrive through Crews, and the GDD describes Crews as the channel for the team, contracts, and deadlines. The computer must stay a vibecoding station, and a fifth application would break the list of four.",
  ["UIX-005", "UIX-006", "CON-018", "APP-004"]),
 ("OQ-15", 1, "Name of the esteem field", CAT, "Closed",
  "Which name does the data use for the esteem of a client?",
  "The data uses `client_esteem`. The field `client_estimate` of Tabla 9 is the same field.",
  "The field is named `client_esteem` in data.",
  "In English an estimate is a calculation and esteem is trust. The GDD concept is estima.",
  ["CON-001", "CON-023"]),
 ("OQ-51", 1, "State after a failed recovery", CAT, "Closed",
  "Which state does a contract take after a failed recovery?",
  "The contract becomes lost. It pays nothing and its work is discarded.",
  "A failed recovery leaves the contract in the lost state.",
  "The GDD says a failure loses the payment and the esteem. The delivered state would report a delivery that the client did not accept.",
  ["CON-016", "CON-021"]),
 ("OQ-52", 1, "Starting quality and the cost of a miss", CAT, "Closed",
  "With which quality does a project start, and how much does a vibecoding miss lower it?",
  "A project starts at quality 85 and the client expects 80. Each vibecoding miss lowers it by 0.5. The interface shows the rounded value. Hits do not raise quality. Phrases of El Aserrador and the daily staff effect of OQ-38 are the other sources of change.",
  "A project starts at quality 85, five points above the expected quality of 80, and each miss lowers it by 0.5.",
  "The GDD gives quality no starting value. At 0.5 per miss, a player with 70 % accuracy ends a 100-unit contract near quality 64, inside the graded band below the expected quality of an early contract. A 90-hit tool I contract at 90 % accuracy ends at 80.5, above it.",
  ["CON-014", "VIB-007"]),

 ("OQ-16", 2, "Leaving a session early", CAT, "Closed",
  "Can the player leave a vibecoding session before the work is complete?",
  "Yes. The E key stands the protagonist up. The project keeps all its work and quality. The hit streak resets.",
  "The E key leaves the session and keeps all work and quality.",
  "Work is already stored as units on the project, so nothing needs to be lost. Esc stays the pause key.",
  ["VIB-012"]),
 ("OQ-17", 2, "Indicator movement and difficulty", EXT, "Closed",
  "Does the indicator move back and forth, and how does difficulty change the bar?",
  "The indicator moves back and forth and the zone stays fixed during a session, as the GDD proposes. Each crossing allows one attempt. Difficulty runs from 1 to 5 and changes only the zone width: the multipliers are 1.0, 0.95, 0.9, 0.85, and 0.8. Difficulty does not change the speed.",
  "Back-and-forth movement with a fixed zone. Difficulty 1 to 5 narrows the zone from x1.0 to x0.8 and leaves the speed alone.",
  "One variable per cause keeps the feedback readable: difficulty and stress change the zone, and nothing changes the 2-second crossing.",
  ["VIB-005", "VIB-008"]),
 ("OQ-18", 2, "Effect of stress on the bar", CAT, "Closed",
  "Under high stress, does the zone shrink or does the indicator speed up?",
  "The zone shrinks. Estrés of 70 or more multiplies the zone by 0.85, and 90 or more by 0.7. The effective zone never goes below 8 % of the bar.",
  "Estrés of 70 or more narrows the zone to x0.85, and 90 or more to x0.7, with a floor of 8 % of the bar.",
  "A narrower zone is visible on the bar, so the player can see the cause. A floor keeps the minigame winnable.",
  ["VIB-010"]),
 ("OQ-19", 2, "Computer levels", CAT, "Closed",
  "How many computer levels exist, and what is the equipment factor of each?",
  "Four levels: portátil básico at x1.0, computador de escritorio at x1.25, workstation at x1.5, and torre de alto rendimiento at x2.0.",
  "Four computer levels with factors x1.0, x1.25, x1.5, and x2.0.",
  "Four levels mirror the four tool levels and give one upgrade to buy in each stage.",
  ["VIB-022", "VIB-023"]),
 ("OQ-50", 2, "Protagonist attributes", CAT, "Closed",
  "What do the communication and work-capacity attributes of the protagonist change, and do they grow?",
  "Work capacity is the attribute factor of the work formula. It has levels 1 to 5, starts at 1, adds 0.05 per level above 1, and rises one level every 5 delivered contracts. Communication has levels 1 to 3, starts at 1, adds 0.5 seconds per phrase in El Aserrador per level above 1, and rises one level every 5 won meetings.",
  "Work capacity adds 5 % of work per level, up to level 5. Communication adds 0.5 seconds per phrase per level, up to level 3.",
  "The GDD says both start at a base level, which implies growth. Small steps tied to use mirror the experience of employees.",
  ["PRG-028", "VIB-015"]),
 ("OQ-20", 2, "Changing the tool of a station", CAT, "Closed",
  "How does the player change the tool level of a station, and does the stage gate the tool levels?",
  "The panel that opens when the player interacts with a station shows the project selector and the tool of the station. The team view of Crews shows the same control for stations that employees use. Levels I and II are available in Freelancer, level III from Startup, and level IV from Enterprise. Raising the level charges the full price of the new level and starts a new 5-day period. Lowering it is free and gives no refund.",
  "The station panel and the team view of Crews change the tool. Levels I and II come with Freelancer, III with Startup, and IV with Enterprise.",
  "The GDD lists new tool levels as a reward and says a stage fee unlocks better product categories. The station panel already exists for project selection.",
  ["VIB-021", "VIB-018", "ECO-010"]),
 ("OQ-21", 2, "Unlock day of El Aserrador", GDD, "Closed",
  "On which day does El Aserrador unlock?",
  "The sleep that ends day 3.",
  "El Aserrador unlocks with the sleep that ends day 3.",
  "The GDD proposes day 3.",
  ["ASE-001"]),
 ("OQ-22", 2, "Hint letter", GDD, "Closed",
  "Is the hint always the first letter?",
  "Yes. Every phrase reveals the first letter of the word.",
  "The hint is always the first letter.",
  "The GDD proposes one revealed letter, and its wireframe shows the first one.",
  ["ASE-009"]),
 ("OQ-23", 2, "Perfect victory in a normal meeting", CAT, "Closed",
  "Does a perfect victory in a normal meeting give anything beyond the phrase deltas?",
  "It changes no contract condition beyond the three favorable deltas. It gives dopamina +5 as feedback.",
  "A perfect victory adds no contract effect and gives dopamina +5.",
  "Each hit already applies its own favorable change, so a second reward would pay the same skill twice.",
  ["ASE-015"]),
 ("OQ-24", 2, "Elucubración in El Aserrador", CAT, "Closed",
  "What form does the elucubración benefit take in El Aserrador?",
  "Each phrase that starts while the buff is active gets 2 more seconds.",
  "The buff adds 2 seconds to each phrase.",
  "Time is the one resource of the minigame that the player already reads on screen.",
  ["ASE-020"]),
 ("OQ-25", 2, "Daily meetings", CAT, "Closed",
  "When and where do daily meetings happen, and how do skipping and delegating work?",
  "From Startup, each active project generates a daily meeting at 09:00. The player starts it before 13:00 at a meeting table or by accepting its call in Crews. It is a normal meeting whose phrases change the quality or the required work of that project. A meeting that the player skips or lets expire gives quality -3 on that project and esteem -1 with its client. The number of meetings has no cap. In Startup the player can only attend or skip. In Enterprise the player can delegate a meeting to a coordination employee, who hits each phrase with a probability equal to the employee's social skill.",
  "Daily meetings open at 09:00 and expire at 13:00, at a meeting table or by call. A skip costs 3 quality and 1 esteem. Delegation exists only in Enterprise.",
  "The GDD gives the founder priority in Startup and lets employees resolve meetings in Enterprise. A cost per skipped meeting makes too many projects a real risk, as the GDD intends.",
  ["ASE-023", "ASE-024", "ASE-025", "WLD-012"]),

 ("OQ-26", 3, "Bar scale, starting values, and rates", EXT, "Closed",
  "What are the starting values, the rates, and the thresholds of the four bars?",
  "The scale of 0 to 100 is final. A new game starts with dopamina 50, sueño 0, estrés 20, and elucubración 0. Per game hour awake: dopamina -3, or -5 while working. Sueño +4. Elucubración +3, plus 6 more while vibecoding. Sleep lowers sueño by 10 per hour slept and lowers estrés by 30. A vibecoding miss gives estrés +2, a Crews notification +1, a failed phrase +5, and each hour with a late project +3. Leisure lowers estrés by 4 per game hour. The elucubración buff lasts 30 real seconds and multiplies work per hit by 1.5 and the zone by 1.25.",
  "The 0 to 100 scale is final. Start values are dopamina 50, sueño 0, estrés 20, and elucubración 0. Rates are in 16_resolved_questions.md.",
  "Sueño at +4 per hour reaches 80 at 04:00 after a full night, so only a short night pushes it into the danger range. The GDD fixes the buff at about 30 real seconds.",
  ["WEL-002", "WEL-003", "WEL-004", "WEL-009"]),
 ("OQ-27", 3, "Effect of low dopamina", CAT, "Closed",
  "What does low dopamina do in mechanical terms?",
  "Dopamina below 25 removes 1 second from each phrase of El Aserrador. Dopamina above 75 adds 0.5 seconds.",
  "Dopamina below 25 removes 1 second per phrase. Above 75 it adds 0.5 seconds.",
  "The GDD ties dopamina to treatment and communication, and El Aserrador is the communication mechanic.",
  ["WEL-005"]),
 ("OQ-28", 3, "Fictional psychosis", CAT, "Closed",
  "At which value does the fictional psychosis start, and how does it worsen NPC interaction?",
  "The state is active while sueño is 90 or more. It removes 2 seconds from each phrase of El Aserrador and shows the screen effects of UIX-013. Sleeping below 90 ends it. A phrase never has less than 3 seconds.",
  "Sueño of 90 or more removes 2 seconds per phrase and shows the screen effects. A phrase never drops below 3 seconds.",
  "NPC interaction in the game is the meetings. The threshold of 90 needs at least one short night, which matches the prolonged deprivation of the GDD.",
  ["WEL-007"]),
 ("OQ-29", 3, "Resistance to dopamina", CAT, "Closed",
  "What is the formula of the resistance to dopamina?",
  "Each consecutive use of the same source in one game day gives 20 % less than the use before it, down to a floor of 20 % of the base gain. Sleeping resets it. For ScrollTok and the WasteStation one use is 30 real seconds.",
  "Each repeat of a source in one day gives 20 % less, with a floor of 20 %. Sleep resets it.",
  "The GDD allows a decreasing return and asks for nothing medical. A daily reset is simple to explain in one line of tutorial text.",
  ["WEL-006"]),
 ("OQ-30", 3, "Consumable effects", CAT, "Closed",
  "What are the effect and the duration of papas, Speedmin, and Human?",
  "Papas give +10 % work per hit for 2 game hours. Speedmin gives +25 % work per hit for 2 game hours and estrés +10 when it ends. Human gives +15 % work per hit and a zone 10 % wider for 4 game hours. A new consumable replaces the active one.",
  "Papas +10 % work for 2 hours. Speedmin +25 % for 2 hours, then estrés +10. Human +15 % work and a wider zone for 4 hours.",
  "Three price points with three distinct effects give the player a real choice. No stacking closes an exploit.",
  ["WEL-018", "VIB-024"]),
 ("OQ-31", 3, "Phone and vaper levels", CAT, "Closed",
  "How many phone and vaper levels exist, and what does each one change?",
  "Phones have 3 levels. Level 1 is the starting phone, with the 5 base songs. Level 2 multiplies the dopamina of ScrollTok by 1.5 and adds one appearance. Level 3 multiplies it by 2.0 and adds another appearance. Each higher phone unlocks extra songs when the content exists. Vapers have 3 levels that give dopamina +15, +25, and +40 per use.",
  "Three phone levels with ScrollTok dopamina x1.0, x1.5, and x2.0. Three vaper levels with +15, +25, and +40.",
  "Three levels match the three stages. Extra songs depend on content and licenses that the GDD leaves open.",
  ["APP-011", "WEL-016", "APP-010"]),
 ("OQ-32", 3, "Time multipliers of leisure", CAT, "Closed",
  "What are the time multipliers of ScrollTok and the WasteStation?",
  "ScrollTok starts at x2 and adds 1 every 10 real seconds, up to x8 after 60 seconds. It gives dopamina +15 per 30 real seconds, times the phone factor. The WasteStation runs at a fixed x4 and gives dopamina +20 per 30 real seconds.",
  "ScrollTok runs from x2 to x8 over 60 seconds. The WasteStation runs at a fixed x4.",
  "At x8 a full game day passes in 75 real seconds, so the player can cross the 14 final days in about 20 minutes. The 04:00 limit still stops each day.",
  ["TIM-008", "APP-009", "WEL-017"]),

 ("OQ-33", 4, "Length of the game day", EXT, "Closed",
  "Do 10 real minutes cover 24 game hours or the waking span?",
  "The 10 real minutes cover the waking span from 08:00 to 04:00, which is 20 game hours. One game hour lasts 30 real seconds. The player wakes at 08:00, as the GDD proposes. Sleep skips the hours until 08:00.",
  "10 real minutes cover 08:00 to 04:00. One game hour is 30 real seconds. The player wakes at 08:00.",
  "The player never plays the sleeping hours, so this reading makes a played day last the 10 minutes that the GDD states.",
  ["TIM-001", "TIM-006"]),
 ("OQ-34", 4, "Employee schedule", CAT, "Closed",
  "At which hour do employees start work, and how are the departures spread?",
  "Every employee starts at 09:00. Each employee has a fixed departure time set at hiring from discipline: 17:00 below 20, 17:30 from 20, 18:00 from 40, 18:30 from 60, and 19:00 from 80.",
  "Employees start at 09:00 and leave between 17:00 and 19:00 according to discipline.",
  "A fixed time per employee is predictable and gives discipline a visible effect.",
  ["TIM-010", "EMP-005"]),
 ("OQ-35", 4, "After the credits", CAT, "Closed",
  "Can the player continue after the credits, and what happens to the finished save?",
  "The finished save stays on disk with its completion flag and cannot be continued. The main menu hides the continue entry for it. A new game replaces it after a confirmation.",
  "A finished save cannot be continued. A new game replaces it after a confirmation.",
  "The GDD calls the ending irreversible and has one save.",
  ["PRG-023", "UIX-002"]),

 ("OQ-36", 5, "Hiring", CAT, "Closed",
  "Where and how does the player hire?",
  "The team view of Crews lists 3 candidates and refreshes them at each day change. Hiring needs a free station and costs nothing up front. The employee arrives at 09:00 of the next day, and the salary starts that day. Candidates come from the archetype presets. Startup offers juniors and intermediates. Seniors appear from Enterprise.",
  "The team view of Crews lists 3 candidates per day. Hiring needs a free station and has no up-front cost.",
  "The GDD puts the hire action on the personnel screen. LinkedOut cannot be the channel, because it must never produce an opportunity.",
  ["EMP-001", "EMP-003", "EMP-004"]),
 ("OQ-37", 5, "Coordination and acquisition roles", CAT, "Closed",
  "What do the coordination and commercial acquisition roles do each day?",
  "Both roles appear among the candidates from Enterprise, with the salary of their level, and both need a station. That station needs no tool subscription, because these employees do not vibecode. An acquisition employee evaluates each offer against the policies and accepts or discards it. A coordination employee assigns accepted projects to free developers and resolves delegated daily meetings. Neither produces work units. A policy runs only while an employee of its role is on staff. Startup offers only developers.",
  "Acquisition and coordination employees appear from Enterprise. They run the policies and produce no work units.",
  "The GDD gives delegation of acquisition and assignment to Enterprise, so the two roles are the staff that carry it out. In Startup they would have no task.",
  ["EMP-002", "AUT-001"]),
 ("OQ-38", 5, "Employee effect on quality", CAT, "Closed",
  "How does employee work change the quality of a project?",
  "At the end of each workday, each assigned employee changes the quality of the project once. The change is -2 when the employee spent more than half of the day distracted or ended it with estrés of 70 or more. The change is +1 for a senior with neither condition. Otherwise it is 0.",
  "Per workday and employee: quality -2 after a mostly distracted or stressed day, +1 for a calm senior, otherwise 0.",
  "One daily step per employee is cheap to compute and gives supervision and staff wellbeing an effect on the payment.",
  ["EMP-012"]),
 ("OQ-39", 5, "Employee bars", CAT, "Closed",
  "How do the four bars of an employee rise and fall?",
  "Per game hour: estrés +1 while working, +3 while the project is late, and -2 while distracted. A startle gives estrés +3, an unpaid day +15, and a night -20. Dopamina falls 4 while working and rises 8 while distracted. Sueño rises 4 during the workday and resets each night. Elucubración rises 5 while working and gives x1.5 productivity for one game hour when full. At a day change, estrés of 85 or more gives a 50 % chance of resignation and estrés of 100 makes it certain. An unobserved employee is distracted with a probability of 20 % plus 0.6 points per point of ScrollTok dependence, minus 0.6 per point of discipline, plus 30 points when dopamina is below 25. The state factors are 1.1 for observed work, 1.0 for unobserved work, and 0.1 for distraction.",
  "Estrés rises with work, late projects, startles, and unpaid days. Estrés of 85 or more can cause a resignation at the day change.",
  "The rates reuse the four bars of the player. Distraction lowers stress and work together, so supervision is a trade between output and resignations.",
  ["EMP-020", "EMP-010", "EMP-014", "EMP-017"]),
 ("OQ-40", 5, "Automation in Startup", CAT, "Closed",
  "Does Startup have any automation beyond assigned employees?",
  "No. In Startup, automation means that assigned employees advance projects with no input from the player. Policies exist only in Enterprise.",
  "Startup automation is only the work of assigned employees.",
  "The GDD describes policies only under Enterprise, and the Startup tutorial step teaches assignment.",
  ["AUT-006"]),
 ("OQ-41", 5, "Policy errors in Enterprise", CAT, "Closed",
  "Which employee applies the policies in Enterprise, and how do attributes turn into errors?",
  "The acquisition employee with the highest social skill decides each offer. The coordination employee with the highest social skill makes each assignment. The chance of an error per decision is 5 %, plus 0.4 points per point of estrés above 50, plus 10 points while the employee is distracted, up to 50 %. An acquisition error accepts an offer that breaks a policy or discards a valid one. A coordination error assigns the project to the free developer with the lowest productivity.",
  "The acquisition and coordination employees with the highest social skill decide. The error chance runs from 5 % to 50 % with stress and distraction.",
  "The GDD says the system can err through attributes and debuffs. A bounded chance keeps automation worth using and still worth supervising.",
  ["AUT-003"]),

 ("OQ-42", 6, "Neighborhood shop", CAT, "Closed",
  "What does the tienda de barrio sell or do?",
  "It sells papas only, at the D2 price, through the normal shop screen.",
  "The tienda de barrio sells papas only, at the D2 price.",
  "The GDD calls it a complementary shop. One product reuses the shop screen and adds no rule.",
  ["WLD-015"]),
 ("OQ-43", 6, "Ntronix catalog by stage", CAT, "Closed",
  "Which products unlock in each stage at Ntronix?",
  "Freelancer: portátil básico, computador de escritorio, desk, chair, decoration, shower, WasteStation, phone level 2, and vaper levels 1 and 2. Startup adds the workstation, the meeting table, phone level 3, and vaper level 3. Enterprise adds the torre de alto rendimiento and the premium decoration.",
  "Ntronix adds the workstation and the meeting table at Startup and the best computer at Enterprise.",
  "Each stage unlocks one computer level and the furniture that its systems need. The meeting table arrives with the daily meetings.",
  ["WLD-018", "WLD-014"]),
 ("OQ-44", 6, "Quick access and inventory", CAT, "Closed",
  "How many quick access slots and how much inventory does the player have?",
  "The quick access has 5 fixed slots: phone, vaper, papas, Speedmin, and Human. Each consumable holds up to 9 units. A sixth slot appears while the player holds furniture that is bought and not yet placed. The game has no other inventory.",
  "Five fixed slots, 9 units per consumable, and a sixth slot for furniture waiting to be placed.",
  "The wireframe shows these five slots. The GDD lists placing as an inventory action, so bought furniture needs one slot.",
  ["UIX-004", "WLD-020"]),
 ("OQ-45", 6, "Final input bindings", GDD, "Closed",
  "Are the proposed quick access input and the proposed confirm and close inputs final?",
  "Yes. The wheel and the keys 1 to 5 select a slot. A click confirms and Esc closes the open screen. Esc pauses only when no screen is open.",
  "The proposed bindings are final: wheel and number keys, click to confirm, Esc to close.",
  "The GDD proposes these bindings and nothing else in the design conflicts with them.",
  ["CTL-005", "CTL-010"]),

 ("OQ-46", 7, "Engine version and renderer", REPO, "Closed",
  "Which exact Godot 4.x version and which renderer does the project use?",
  "Godot 4.7 with the Compatibility renderer. `project.godot` declares `config/features=PackedStringArray(\"4.7\", \"GL Compatibility\")` and `renderer/rendering_method=\"gl_compatibility\"`. The file gives no patch version.",
  "`project.godot` declares Godot 4.7 with the Compatibility renderer.",
  "The GDD asks to confirm the version against `project.godot`. This is a fact read from the repository on 2026-11-28 and not a design decision.",
  ["TEC-003"]),
 ("OQ-47", 7, "Holders of R1, R3, and R5", REPO, "Closed",
  "Who holds the roles R1, R3, and R5?",
  "`docs/roles_and_ownership.md` assigns R1 to `Cruz1122`, R3 to `juanDiegoR63`, and R5 to `altamayo02`. The file does not map each handle to a full name of the GDD cover.",
  "`docs/roles_and_ownership.md` assigns R1 to `Cruz1122`, R3 to `juanDiegoR63`, and R5 to `altamayo02`.",
  "This is a fact read from the repository on 2026-11-28 and not a design decision.",
  ["TEC-004"]),
 ("OQ-48", 7, "Scope under schedule risk", CAT, "Closed",
  "If the schedule is at risk, which level of finish does the team deliver?",
  "The goal stays the whole game, as REL-008 states, and this decision approves no reduced scope. It only orders the cuts if the date cannot be met. In that case the delivery must contain integration steps one and two of TEC-010 and the ending: the start, the contract loop, sleep and saving, both stage purchases, employees, the four tools, the 14-day interval, and the final sequence. The team cuts in this order, first item first: the neighborhood shop, extra phone and vaper levels, the WasteStation, dopamina resistance, unexpected events, change requests, policy errors, decoration variety, and commissions beyond 12.",
  "The goal stays the whole game. If the date cannot be met, the core loop, both stage purchases, employees, tools, and the ending stay, and optional systems are cut in a fixed order.",
  "The GDD asks to integrate the loops and the narrative ending before polishing variety. Each cut item is optional for finishing the game. This decision needs the agreement of the whole team more than any other.",
  ["REL-008", "TEC-010"]),
 ("OQ-49", 7, "The tale and its rights", WEB, "Partly closed",
  "What are the bibliographic data of the tale, and can the cinematic use its motif?",
  "The author is Jesús del Corral. The Colombian Ministry of Culture published the tale as number 46 of its collection Leer es mi cuento: https://mng.mincultura.gov.co/areas/artes/literatura/Documents/LeerEsMiCuento/2022_46_Que_pase_el_aserrador_v11.pdf. The year of first publication and the rights status are not verified and stay open.",
  "The author is Jesús del Corral. The year of first publication and the rights status stay open.",
  "The author comes from the edition of the Ministry of Culture, found on 2026-11-28. A rights question needs a check by a person and is not a design decision.",
  ["NAR-007", "REL-007"]),
]


def main() -> int:
    req_dir = Path(sys.argv[1])
    ids = [d[0] for d in D]
    for (oid, rid) in SHORT_FOR:
        assert rid in next(d[9] for d in D if d[0] == oid), (oid, rid)
    assert len(ids) == len(set(ids)) == 52, len(ids)

    out = [
        "# Resolved open questions",
        "",
        "The GDD v1.1.0 leaves these 52 points undefined or ambiguous. This file records how each one was closed on 2026-11-28.",
        "",
        "No answer came from the design owner. The tech lead (R1) asked for the questions to be closed by reasoning from what the GDD already decides. "
        "Every resolution with a GDD or catalog basis is provisional until the design owner (R5) signs it. A resolution with a repository or external basis records a fact.",
        "",
        "## How each question was closed",
        "",
        "| Basis | Meaning |",
        "|---|---|",
        f"| {GDD} | The GDD already proposes this value. The catalog adopts it unchanged. |",
        f"| {EXT} | The GDD proposes part of the answer. The catalog adopts that part and decides the rest. |",
        f"| {CAT} | The GDD gives no value. The catalog chose the option that contradicts no confirmed requirement and adds the fewest systems. |",
        f"| {REPO} | A fact read from the repository, not a design decision. |",
        f"| {WEB} | A fact found in a public source, not a design decision. |",
        "",
        "Each requirement that a question affects carries a one-sentence `Resolution` line. The text of this file governs when the line leaves out a detail.",
        "",
        "The numbers are starting values to tune in tests. [18_balance_baseline.md](18_balance_baseline.md) holds the tables and the checks that they pass.",
        "",
        "## Summary",
        "",
        "| ID | Question | Basis | State |",
        "|---|---|---|---|",
    ]
    for d in D:
        out.append(f"| [{d[0]}](#{slug(d[0], d[2])}) | {d[2]} | {d[3]} | {d[4]} |")
    for i, name in enumerate(SECTIONS):
        out += ["", f"## {name}"]
        for oid, sec, title, basis, state, question, decision, short, reason, affects in D:
            if sec != i:
                continue
            out += [
                "",
                f"### {oid} {title}",
                "",
                f"- State: {state}",
                f"- Basis: {basis}",
                f"- Source: {SOURCES[oid]}",
                f"- Question: {question}",
                f"- Resolution: {decision}",
                f"- Reason: {reason}",
                f"- Affects: {', '.join(affects)}",
            ]
    (req_dir / "16_resolved_questions.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    old = req_dir / "16_open_questions.md"
    if old.exists():
        old.unlink()

    by_req = {}
    for oid, _, title, basis, state, _, _, short, _, affects in D:
        tag = " Provisional." if state == "Closed" and basis in (GDD, EXT, CAT) else ""
        for rid in affects:
            by_req.setdefault(rid, []).append((f"[{oid}](16_resolved_questions.md#{slug(oid, title)})", state, SHORT_FOR.get((oid, rid), short) + tag))

    done = set()
    for path in sorted(req_dir.glob("[0-9][0-9]_*.md")):
        if path.name[:2] in ("16", "17", "18"):
            continue
        text = path.read_text(encoding="utf-8")
        text = re.sub(r"^- (?:Decision|Resolution) \[?OQ-\d+[^\n]*\n", "", text, flags=re.M)
        text = re.sub(r"^- Status: (?:Decided|Resolved)$", "- Status: Open", text, flags=re.M)

        def inject(m):
            rid = m.group(1)
            block = m.group(0)
            if rid not in by_req:
                return block
            done.add(rid)
            lines = "".join(
                f"- Resolution {oid}: {short}\n" for oid, state, short in by_req[rid]
            )
            block = block.rstrip("\n") + "\n" + lines
            if all(state == "Closed" for _, state, _ in by_req[rid]):
                block = block.replace("- Status: Open\n", "- Status: Resolved\n")
            return block + "\n"

        text = re.sub(r"^### ([A-Z]{3}-\d{3}) .*?(?=^### |^## |\Z)", inject, text, flags=re.M | re.S)
        text = re.sub(r"\n{3,}", "\n\n", text).rstrip("\n") + "\n"
        path.write_text(text, encoding="utf-8")

    missing = sorted(set(by_req) - done)
    assert not missing, f"requirements not found: {missing}"
    print(f"decisions: {len(D)}  requirements with a decision: {len(done)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
