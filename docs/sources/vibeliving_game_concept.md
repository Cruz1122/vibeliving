# VibeLiving — game concept

This document summarizes the team's Game Concept Document (GCD) and slide deck. It describes the intended game, not implemented features. The original design sources are identified as GCD v1.1 (November 13, 2026) and a ten-slide presentation. Unspecified mechanics and balance values remain open decisions.

## Premise and progression

VibeLiving is a satirical, single-player management sim for PC, played in first person in a low-poly 3D open world. The player is a recent computer science graduate who discovers that the job is “vibecoding”: building software by prompting an AI. They begin as a freelancer, win contracts, earn money and reputation, hire other vibecoders, invest in tools and infrastructure, and automate the business. The long-term goal is to build a software empire.

The satire is that the delivered application stays essentially the same while tools become more expensive and their interfaces grow increasingly cluttered. The critical management resource is workers' well-being, represented by four bars for the player and each employee.

Progression has three intended stages:

1. **Freelancer:** a small space, basic laptop, little money, and the Optical Studio with Copassanger tool.
2. **Startup:** hiring and investing in equipment and infrastructure.
3. **Enterprise:** a larger operation with employees and automated processes.

Stage transitions depend on revenue and client-count goals; numerical thresholds are not specified. The first in-game action is to create a LinkedOut profile, which deliberately never receives messages. The first contract arrives through Crews and introduces the contract loop.

## Contracts and business

The intended contract loop is: find a client, agree on terms, build the application at a computer, deliver it, and collect payment and reputation. Meetings may use a sawing minigame. On-time delivery earns full payment and reputation; late or failed delivery loses both. Equipment and tools limit which contracts are available.

The player spends money on supplies at D2, specialist shops, laptops, clothes, furniture, and decoration. They can hire workers, improve tools, and rent buildings. Rent and payroll are recurring costs; failing to cover them can reverse business progress.

The planned vibecoding tools progress from Optical Studio with Copassanger to OpenVibe in the terminal, Vibex, and Pointer with Clawd. Tools improve vibecoding ability and change the app interface, but not the app's essential content. All processes may eventually be delegated, such as having an employee answer the phone.

## Worker well-being

Each worker has four state bars:

- **Dopamine:** work consumes it. Low dopamine makes a character curt and harms sawing and relationships. Quick gratification can restore it, with consequences from repeated use.
- **Sleep:** work consumes it. Sleeping restores it and ends the day. Repeated poor sleep is associated with psychosis.
- **Stress:** work and Crews notifications raise it; each Crews notification also reduces dopamine. At 100% stress, the display gains a red tint.
- **Rumination (elucubration):** work raises it. The concept identifies it as a central bar but does not define all effects or recovery rules.

Food, energy drinks, vaper use, social feeds, and a game console are planned as supplies or activities that affect these resources. Repeated quick-gratification use builds resistance, reducing the benefit and increasing time lost. Hyperfocus temporarily boosts vibecoding. The concept does not define exact equations, starting values, rates, durations, probabilities, or most thresholds.

Personal attributes include vibecoding ability, sawing skill (confident talk), tunnel focus, stamina, and vices. Practice, tools, behavior, and vices can affect attributes. Employees have individual attributes and may respond differently to the same workday.

## Interaction and world

Planned actions include walking in first person, interacting with objects and characters, vibecoding at a computer, using phone apps, shopping, and sleeping to end the day. The phone apps include Crews for clients and messages, LinkedOut as a deliberately useless professional profile, ScrollTok for distraction, and Stopify as a music player.

The design expects emergent choices such as silencing a phone before a deadline, planning short hyperfocus sessions, or choosing a small rested team over a large exhausted one. These are design possibilities, not fully specified systems.

### Sawing meetings

Client meetings and internal meetings use a pixel-art minigame. Participants literally saw wood; the player who cuts the most wins and has their ideas or terms prevail. The sawing attribute affects the starting advantage. Controls, duration, difficulty, ties, and opponent behavior remain unspecified.

### Office behavior

When the player enters the office, employees may appear slouched over their desks and using hidden phones, then pretend to work when noticed. Their monitors show the same cluttered app. This is a planned visual gag.

## Goals and game loops

- **Moment loop (seconds):** write prompts, monitor the app's progress and four bars, respond to or ignore Crews, meet needs, and continue working.
- **Contract loop (minutes):** obtain a contract, saw with the client, vibecode, deliver, collect payment, buy supplies, and sleep.
- **Company loop (hours):** accumulate capital and reputation, invest, hire vibecoders, rent buildings, automate, and advance to the next stage.

The design names construction, survival, and commerce as its main dynamics. Challenges include timing recovery around deadlines, ordering tasks through a workday, and winning sawing competitions. A definitive ending and exact failure rules remain undecided.

## Platform, audience, and presentation

The target is a single-player PC game for players interested in software, satire, and first-person management sims. The concept proposes a premium one-time purchase, with no advertising or real-money microtransactions. In-game currencies and tool subscriptions are fictional.

The visual direction combines a saturated low-poly 3D world, an always-readable four-bar HUD, diegetic computer and phone interfaces, and a distinct 2D pixel-art sawing minigame. Humor comes from visual exaggeration, increasingly cluttered interfaces, and employees pretending to work. Music generated with AI is proposed in the concept; its licensing and use remain to be reviewed.

## Fictional names

Crews (contracts and messages), LinkedOut (useless professional profile), ScrollTok (distraction), Stopify (music), WasteStation (game console), Speedmin and Human (energy drinks), and D2 (corner shop) are fictional in-game parodies.

## Open design questions

The concept leaves these decisions for later design and testing:

- Bar starting/max values, depletion and recovery rates, and rumination effects.
- Prompt productivity, delivery quality, late penalties, reputation, and resistance formulas.
- Whether prompting uses free text, choices, button/key actions, or a hybrid.
- Hyperfocus, psychosis, and vice behavior, including duration, reversibility, and severity.
- Revenue/client thresholds for progression, day length, clock speed, and daily economy.
- Sawing controls, ties, opponent AI, and detailed attribute effects.
- Consequences of a failed contract, psychosis, or unpaid payroll.
- Open-world scope, building count, employee limits, and employee autonomy.
- Save/load, accessibility, localization, hardware target, and remappable controls.
- Demo scope, iteration deliverables, production schedule, and licensing/legal review.

Possible later expansions include more cities and clients, additional phone apps and songs, more tools, and co-op. These are outside the initial core scope.

When using this concept as a reference, distinguish defined facts from new implementation proposals. Do not claim that planned rules, scenes, metrics, or gameplay already exist.
