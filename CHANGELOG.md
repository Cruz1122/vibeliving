# Changelog
Notable changes to VibeLiving since the 1.0.0 baseline. Format follows Keep a Changelog.
Baseline: [v1.0.0](https://github.com/Cruz1122/vibeliving/releases/tag/v1.0.0).

<!-- changelog-synced-through: b0a13c9641482832c39a0f8d06c7a10758d38ab9 -->

## [1.1.0] - Unreleased

### Added
- Pulso Verde casters in the arcade now fire orb projectiles from the shot pool. ([#329](https://github.com/Cruz1122/vibeliving/pull/329))
- Windows export now ships an icon and 1.1.0 metadata, and no longer includes the console executable in releases. ([#326](https://github.com/Cruz1122/vibeliving/pull/326))
- Aserrador negotiation hardening: first negotiation, length tiers, Escape block and failure responses. ([#335](https://github.com/Cruz1122/vibeliving/pull/335))
- A stand-up sound cue plays when you leave a seat. ([#339](https://github.com/Cruz1122/vibeliving/pull/339))
- The computer shows a hand pressing ENTER on every attempt. ([#361](https://github.com/Cruz1122/vibeliving/pull/361))
- Vibecoding zone widens with each higher tool tier. ([#359](https://github.com/Cruz1122/vibeliving/pull/359))
- Supply cadence is now offered for Freelancer and later stages. ([#364](https://github.com/Cruz1122/vibeliving/pull/364))
- Contract catalog models expected quality per contract; deadlines are stored with hour precision, and v1.0.0 day-only saves still load. ([#394](https://github.com/Cruz1122/vibeliving/pull/394), [#397](https://github.com/Cruz1122/vibeliving/pull/397))
- You can cancel a scheduled negotiation together with its appointment. ([#395](https://github.com/Cruz1122/vibeliving/pull/395))
- Recovery meeting for late projects, with its outcome paid out. ([#391](https://github.com/Cruz1122/vibeliving/pull/391))
- GPU-aware graphics quality presets. ([#386](https://github.com/Cruz1122/vibeliving/pull/386))
- Furniture holds, placement refusals and the F tap are now explained in game. ([#389](https://github.com/Cruz1122/vibeliving/pull/389))
- Automation policies `min_profit` and `viable_deadline` compare real profit and deadline viability. ([#388](https://github.com/Cruz1122/vibeliving/pull/388))
- Station computer equipment factor applies to quality; employee experience and wellbeing feed the shared productivity rate. ([#406](https://github.com/Cruz1122/vibeliving/pull/406), [#408](https://github.com/Cruz1122/vibeliving/pull/408))
- Shop signs and facade windows are lit at night. ([#415](https://github.com/Cruz1122/vibeliving/pull/415))
- Employees resign from extreme stress at day change; Enterprise candidates are filled with developers and the Startup pool varies by run seed. ([#420](https://github.com/Cruz1122/vibeliving/pull/420), [#421](https://github.com/Cruz1122/vibeliving/pull/421))
- Perf tooling: interleaved A/B runs and an acceptance matrix. ([#332](https://github.com/Cruz1122/vibeliving/pull/332))
- Graphics options: FPS limit, render scale, shadow quality and distance, and window size. ([#399](https://github.com/Cruz1122/vibeliving/pull/399))
- Redactar lists the clients you met (OQ-08 contacts) and they answer your outreach with an offer when a slot is open. ([#407](https://github.com/Cruz1122/vibeliving/pull/407))
- Enterprise automation decisions and errors show in Crews, in a short policy log; only wrong decisions raise an alert, once per hour. ([#412](https://github.com/Cruz1122/vibeliving/pull/412))
- HUD: bars carry their name and value (option "Mostrar valores de barras", always shown while the item wheel is open) and a non-colour danger glyph; a clock pill, a one-time 03:00 warning before the 04:00 lock and a «deuda» marker on a negative balance. ([#427](https://github.com/Cruz1122/vibeliving/pull/427), [#428](https://github.com/Cruz1122/vibeliving/pull/428))
- The WasteStation runs on session rules: the clock runs ×4, dopamine pulses with diminishing returns, and the session stops at 04:00, at sleep and when you leave the view. ([#438](https://github.com/Cruz1122/vibeliving/pull/438))
- Missions: m01–m13 are rewritten as actionable objectives that name the cost, the place and the key; the tracker reads balance, milestone, team and payroll facts, an in-world objective marker can be toggled in Options, every tutorial mechanic (inventory included) is briefed, and an Enterprise goal stays after the chain ends. ([#444](https://github.com/Cruz1122/vibeliving/pull/444), [#445](https://github.com/Cruz1122/vibeliving/pull/445), [#452](https://github.com/Cruz1122/vibeliving/pull/452), [#455](https://github.com/Cruz1122/vibeliving/pull/455), [#457](https://github.com/Cruz1122/vibeliving/pull/457), [#458](https://github.com/Cruz1122/vibeliving/pull/458))
- A street client appears each day and offers a contract. ([#446](https://github.com/Cruz1122/vibeliving/pull/446))
- You can choose which project to vibecode at a station. ([#443](https://github.com/Cruz1122/vibeliving/pull/443))
- Crews shows a hypothetical project ETA in days, experience in hours and unique hire labels; the office shows tool details, actionable payroll and admin duties in Spanish. ([#432](https://github.com/Cruz1122/vibeliving/pull/432), [#431](https://github.com/Cruz1122/vibeliving/pull/431))

### Changed
- Declining an offer is free; the tutorial contract is locked against reject and cancel. ([#345](https://github.com/Cruz1122/vibeliving/pull/345), [#343](https://github.com/Cruz1122/vibeliving/pull/343))
- Player-facing glossary is unified and authored content is linted; the currency is spelled "lucas" everywhere, the dollar badge is gone from shop prices, and right-click interact copy was dropped. ([#347](https://github.com/Cruz1122/vibeliving/pull/347), [#411](https://github.com/Cruz1122/vibeliving/pull/411), [#373](https://github.com/Cruz1122/vibeliving/pull/373))
- Destructive pause menu actions now ask for confirmation. ([#398](https://github.com/Cruz1122/vibeliving/pull/398))
- Contract lifecycle messages state the truth and the next step; refused office and meeting actions, failed saves, missed visits and blocked doors are now explained. ([#401](https://github.com/Cruz1122/vibeliving/pull/401), [#350](https://github.com/Cruz1122/vibeliving/pull/350), [#372](https://github.com/Cruz1122/vibeliving/pull/372), [#362](https://github.com/Cruz1122/vibeliving/pull/362))
- Dialogue shows how to leave and consumes only valid number keys; the tutorial shop lock explains a refused purchase. ([#363](https://github.com/Cruz1122/vibeliving/pull/363), [#414](https://github.com/Cruz1122/vibeliving/pull/414))
- Meetings: the daily starts from Crews and covers every project; a failed gathering records nothing. ([#367](https://github.com/Cruz1122/vibeliving/pull/367))
- Daily quality is settled per project, keeping room-entry distraction; events change staff work and quality on absence, requirements change and AI outage. ([#381](https://github.com/Cruz1122/vibeliving/pull/381), [#387](https://github.com/Cruz1122/vibeliving/pull/387))
- Hour events end at the day change and their roll is seeded from the run seed and day. ([#385](https://github.com/Cruz1122/vibeliving/pull/385))
- Automation operations require an enabled policy, defer unknown difficulty and decline rejected offers. ([#384](https://github.com/Cruz1122/vibeliving/pull/384))
- Phone apps have one owner each: Crews hosts the team, candidates, policies, meetings and staff notices such as a missed pay box; Mensajes hosts client change requests. ([#400](https://github.com/Cruz1122/vibeliving/pull/400))
- A new run starts with only the phone; inventory slots show the 3D model of what you own and stay empty otherwise. Purchased carried items go to a free quick slot, and an empty slot explains why. ([#456](https://github.com/Cruz1122/vibeliving/pull/456), [#430](https://github.com/Cruz1122/vibeliving/pull/430))
- El Aserrador and scope changes unlock only after S04. ([#447](https://github.com/Cruz1122/vibeliving/pull/447))

### Fixed
- FpsController startup setup restored; interaction ray is recast, tracks exceptions and uses per-target reach; characters and non-player bodies no longer trigger rooms, doors, kill plane or block furniture placement. ([#313](https://github.com/Cruz1122/vibeliving/pull/313), [#334](https://github.com/Cruz1122/vibeliving/pull/334), [#380](https://github.com/Cruz1122/vibeliving/pull/380), [#377](https://github.com/Cruz1122/vibeliving/pull/377))
- Cinematics expose absent mannequin ids. ([#314](https://github.com/Cruz1122/vibeliving/pull/314))
- Sawing minigame restores the fixed phrase timer, swallows all keys and has stable hashes. ([#318](https://github.com/Cruz1122/vibeliving/pull/318))
- Saves: playable backups are recovered, incompatible primaries preserved, the backup closes when the run finishes, saves with a different section set load, loading from pause uses the Continue path, and the LinkedOut profile text and D2 sold-out shelves persist; sleep save finishes before closing. ([#316](https://github.com/Cruz1122/vibeliving/pull/316), [#331](https://github.com/Cruz1122/vibeliving/pull/331), [#358](https://github.com/Cruz1122/vibeliving/pull/358), [#360](https://github.com/Cruz1122/vibeliving/pull/360), [#374](https://github.com/Cruz1122/vibeliving/pull/374), [#372](https://github.com/Cruz1122/vibeliving/pull/372))
- Debug console is gated out of release builds. ([#321](https://github.com/Cruz1122/vibeliving/pull/321))
- Arcade: fixed-step, camera restore, coin pool size, deduplicated Enter, dead relic choice UI removed, Doom HUD getters, Orbit env cleared, shot direction guarded, fresh Taco Express RNG per run, single Fog habit roll, catalog keyboard focus and honest R retry hints. ([#315](https://github.com/Cruz1122/vibeliving/pull/315), [#320](https://github.com/Cruz1122/vibeliving/pull/320), [#324](https://github.com/Cruz1122/vibeliving/pull/324), [#346](https://github.com/Cruz1122/vibeliving/pull/346))
- Computer ignores the leave key in the show frame and resets values on contract change. ([#319](https://github.com/Cruz1122/vibeliving/pull/319))
- Aserrador tale subtitles are paraphrased, with a denylist test. ([#330](https://github.com/Cruz1122/vibeliving/pull/330))
- Swivel chair syncs on look turns and finds a clear stand-up spot; chairs are decided by one shared meeting predicate and a chair preview turns to face the nearest table. ([#338](https://github.com/Cruz1122/vibeliving/pull/338), [#340](https://github.com/Cruz1122/vibeliving/pull/340), [#383](https://github.com/Cruz1122/vibeliving/pull/383))
- Late contracts stay workable, deliverable and cancellable; scope requests close when a project ends, abandoned negotiations reset, and the uncapped price bonus per delivered contract is removed. ([#341](https://github.com/Cruz1122/vibeliving/pull/341), [#378](https://github.com/Cruz1122/vibeliving/pull/378), [#371](https://github.com/Cruz1122/vibeliving/pull/371))
- Phone: ScrollTok stops on hide, deadline warnings queue, lifecycle and message state are wired, focus survives rebuilds, ScrollTok refusal is explained and message days show. ([#337](https://github.com/Cruz1122/vibeliving/pull/337), [#348](https://github.com/Cruz1122/vibeliving/pull/348), [#351](https://github.com/Cruz1122/vibeliving/pull/351))
- Company: paid tool required and one eligible-developer list shared, missed pay keeps counting; vibecoding resolves one hit per crossing under the elucubration buff and ramp floors are raised with wellbeing applied after them. ([#355](https://github.com/Cruz1122/vibeliving/pull/355), [#354](https://github.com/Cruz1122/vibeliving/pull/354), [#357](https://github.com/Cruz1122/vibeliving/pull/357))
- Visitors walk out at closing time and missed appointments are announced. ([#370](https://github.com/Cruz1122/vibeliving/pull/370))
- Office workers cap route retries and unarrived workers stay hidden. ([#382](https://github.com/Cruz1122/vibeliving/pull/382))
- Menus honor loading fade and completion timing; view actions persist across transitions. ([#396](https://github.com/Cruz1122/vibeliving/pull/396), [#409](https://github.com/Cruz1122/vibeliving/pull/409))
- Shop sell panel mounts from the shop counters; invalid shop items warn once, catalog configure is guarded, NPC option overflow is flagged and finished fades are released. ([#410](https://github.com/Cruz1122/vibeliving/pull/410), [#417](https://github.com/Cruz1122/vibeliving/pull/417))
- Perf benchmark uses deterministic gameplay views. ([#322](https://github.com/Cruz1122/vibeliving/pull/322))
- Event notices queue and show one after another instead of replacing each other; a reloaded event shows only its chip. ([#428](https://github.com/Cruz1122/vibeliving/pull/428))
- HUD notices are placed at most once per frame; the reticle has an outline, and full-screen flashes are capped at two per second (stress edge pulse, dopamine flash). ([#426](https://github.com/Cruz1122/vibeliving/pull/426), [#429](https://github.com/Cruz1122/vibeliving/pull/429))
- ScrollTok reports player swipes with reduce motion on and in the 3D feed. ([#460](https://github.com/Cruz1122/vibeliving/pull/460))

### Balance
- Consumable prices scale with the company stage. ([#369](https://github.com/Cruz1122/vibeliving/pull/369))
- Contracts start at quality 100 and the payout is graded inside the tolerance. ([#365](https://github.com/Cruz1122/vibeliving/pull/365), [#422](https://github.com/Cruz1122/vibeliving/pull/422))
- Office licences are billed every 5 days, without debt or rent. ([#353](https://github.com/Cruz1122/vibeliving/pull/353))
- Employee output uses a single level scale; the hidden high-dependency factor, the undocumented per-hour AI tier quality bonus and the per-hit tier bonus were removed. ([#404](https://github.com/Cruz1122/vibeliving/pull/404), [#405](https://github.com/Cruz1122/vibeliving/pull/405), [#406](https://github.com/Cruz1122/vibeliving/pull/406))
- Employee workday starts at 09:00 in both office modes; unpaid pay boxes warn at 09:00 and the newest one resigns per day; departures follow the OQ-34 discipline thresholds. ([#418](https://github.com/Cruz1122/vibeliving/pull/418), [#416](https://github.com/Cruz1122/vibeliving/pull/416), [#419](https://github.com/Cruz1122/vibeliving/pull/419))
- The office daily boost is granted only after a won meeting. ([#375](https://github.com/Cruz1122/vibeliving/pull/375))
- A lost scope negotiation costs 1 esteem. ([#379](https://github.com/Cruz1122/vibeliving/pull/379))
- Crews notification stress is charged once per batch, also while Crews is open. ([#402](https://github.com/Cruz1122/vibeliving/pull/402))

### Performance
- Arcade: no idle HUD refits, 2D enemy allocations or Doom menu redraws; the TV catalog blur renders once and stops idle reduce-motion redraws. ([#333](https://github.com/Cruz1122/vibeliving/pull/333), [#368](https://github.com/Cruz1122/vibeliving/pull/368))
- Phone ended projects and chat history are bounded over a long run; the economy keeps only today's and yesterday's movement ids. ([#349](https://github.com/Cruz1122/vibeliving/pull/349), [#366](https://github.com/Cruz1122/vibeliving/pull/366))
- Interiors are culled per building with distance hysteresis, so far shops and offices stop rendering. ([#390](https://github.com/Cruz1122/vibeliving/pull/390))
- Interior and street lights are budgeted to the nearest stable set. ([#392](https://github.com/Cruz1122/vibeliving/pull/392))
- Static meshes with equivalent materials, and placed furniture, are batched into fewer draw calls; looked-up meshes (computer screens, keyboards) stay separate. ([#393](https://github.com/Cruz1122/vibeliving/pull/393))
- Walls and characters share collision layers, and visiting clients walk through the office door passage. ([#403](https://github.com/Cruz1122/vibeliving/pull/403))
- Client visits cache their route and entrance door and no longer restart the walk animation every tick; computer setters are idempotent and the screen pointer caches its mesh arrays. ([#434](https://github.com/Cruz1122/vibeliving/pull/434), [#436](https://github.com/Cruz1122/vibeliving/pull/436))
- Hidden title, menus, inventory and idle sawing stop processing; far pedestrians sleep and skip idle head look and laptop glow; item previews render on change and only the selected one spins. ([#435](https://github.com/Cruz1122/vibeliving/pull/435), [#442](https://github.com/Cruz1122/vibeliving/pull/442), [#437](https://github.com/Cruz1122/vibeliving/pull/437))
- Seated office workers cache bones and typing geometry and pause posing out of view; each floor reuses one walk graph and workers steer 5 times per second. ([#439](https://github.com/Cruz1122/vibeliving/pull/439), [#441](https://github.com/Cruz1122/vibeliving/pull/441))

### Development
- Test, tooling and docs follow-ups: full v1.0.0 checkpoint load through SessionFlow, hotbar, sound board, creator drag, pedestrian network, missions glossary, balance abuse probe and vibecoding attempt tests, round-trip employee project, plus a restored T-142 catalog note ([#356](https://github.com/Cruz1122/vibeliving/pull/356), [#325](https://github.com/Cruz1122/vibeliving/pull/325), [#317](https://github.com/Cruz1122/vibeliving/pull/317), [#323](https://github.com/Cruz1122/vibeliving/pull/323), [#328](https://github.com/Cruz1122/vibeliving/pull/328), [#336](https://github.com/Cruz1122/vibeliving/pull/336), [#352](https://github.com/Cruz1122/vibeliving/pull/352), [#342](https://github.com/Cruz1122/vibeliving/pull/342), [#376](https://github.com/Cruz1122/vibeliving/pull/376), [#423](https://github.com/Cruz1122/vibeliving/pull/423)); the four baseline integration failures are fixed and slow tests get scoped timeouts ([#424](https://github.com/Cruz1122/vibeliving/pull/424))
- Docs: GDD rules audit from static evidence, phone and vibecoding requirements aligned with the shipped design, stale F1 help row and help_dismiss removed, cinematics and shop contracts synced, and an itch.io page draft with an ending-spoiler check in validate_structure. ([#449](https://github.com/Cruz1122/vibeliving/pull/449), [#450](https://github.com/Cruz1122/vibeliving/pull/450), [#451](https://github.com/Cruz1122/vibeliving/pull/451), [#453](https://github.com/Cruz1122/vibeliving/pull/453), [#454](https://github.com/Cruz1122/vibeliving/pull/454))
