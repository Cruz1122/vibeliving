# Module contract: presentation_phone

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/phone/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (mounts the phone, forwards state, connects intents). State sources: R2 (`@joseDanielRestrepoOrozco`) contracts, messages and notifications; R5 (`@altamayo02`) content (song titles, message texts) — always through R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("Interaction and world": Crews, LinkedOut, ScrollTok, Stopify; "silencing a phone before a deadline"; "each Crews notification raises stress and reduces dopamine"). Team decision of 2026-11-23 (R5 + R3): client conversations and contract offers move to a generic messaging app (**Chateo**, provisional name); Crews keeps only messages from the player's own team, as a satirical mechanic that interrupts and annoys the player — it does not carry tasks.**
- Issue: [#12](https://github.com/Cruz1122/vibeliving/issues/12) (`R4-08`). Implementation: [#13](https://github.com/Cruz1122/vibeliving/issues/13) (`R4-09`, shell and home), #14 / #15 / #18 (apps), #135 (contracts view), #138 (team view), #203 (policies and daily meetings), #176 (Mensajes).
- Sibling contract: [`presentation_computer.md`](presentation_computer.md).

## Single responsibility

The phone is the in-world menu. It **displays** the state it receives (team messages in Crews, client conversations and contract offers in Mensajes, muted state, LinkedOut profile, ScrollTok session, Stopify playback) and **emits intents** when the player wants something. It owns only its navigation (home screen, open app, back).

**Out of scope:**
- Whether a message raises stress or lowers dopamine, whether a contract can be accepted, ScrollTok effects, contract terms (R2 domain, R5 balance).
- Opening the phone from the world (the `open_phone` input action and the 3D phone prop belong to R1/R3; R1 shows or hides the scene).
- Audio playback of Stopify songs and notification sounds (#16 / #25, blocked on the R5 audio licence decision). The phone only shows playback state.
- Message and song **content** (R5). The phone shows whatever text it receives.

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/phone/phone.tscn` |
| Root node type | `Control`, portrait, fixed logical size **480 × 960 px** at the 1920 × 1080 base resolution `# PROVISIONAL (R5: phone size)` |
| Placement | R1 mounts it in `PresentationMount` (2D overlay). R1 decides the screen position; the scene does not anchor itself to the viewport. |
| Dependencies required to open | None. Opens standalone on the home screen with no messages, no offers, unmuted, nothing playing. |

### App identifiers (canonical)

The names come from `game/core/phone/phone_app_catalog.gd`
([`core_phone_app_catalog.md`](core_phone_app_catalog.md)); this module re-exports them as
`APP_IDS` and `APP_NAMES`, so no consumer reads a literal. The authored copy follows
`docs/design/glossary.md` and is linted by `game/content/tests/test_player_copy.gd`.

| `app_id` | App (GCD) | Purpose |
|---|---|---|
| `&"crews"` | Crews | Messages from the player's **own team** only (satire: interruptions, pointless meetings, reminders). No offers, no tasks. Each notification is what the GCD ties to stress and dopamine (R2). |
| `&"chateo"` | **Mensajes** (team decision of 2026-12-01, #176; formerly Mensajes — the id did not change) | Generic messaging app for **client conversations**. Contract offers appear **inside** the client's conversation, as a card among the messages. Sections Redactar, Chats and Solicitudes de mensajes (see below). |
| `&"linkedout"` | LinkedOut | Deliberately useless professional profile. The inbox is **always empty** by design (GCD); this is not state the phone receives. |
| `&"scrolltok"` | ScrollTok | Distraction feed. |
| `&"stopify"` | Stopify | Music player with 5 songs. |
| `&"linterna"` | Linterna | Phone flashlight toggle. Replaces the old `L` shortcut; it only emits the intent and R1 turns the camera light on or off. |

### Public methods (root node)

All methods only change what is shown. They may be called before the node is in the tree; the state is shown on `_ready`.

| Method signature | Caller | Description |
|---|---|---|
| `add_crews_message(message_id: StringName, sender: String, body: String, unread: bool = true, from_player: bool = false) -> void` | R1 (from R2) | Adds a team message to Crews (newest first). An unread message adds to the Crews badge. Re-using an existing `message_id` replaces that message. With `from_player = true` it is the player's own reply: `sender` names the conversation (who the player answers), it is shown as sent by the player, it is never unread and never notifies. |
| `has_crews_message(message_id: StringName) -> bool` | R1 | Whether Crews still holds the message. Staff Crews messages share a history of `STAFF_CREWS_HISTORY_LIMIT` (100); R1 re-posts a notice that must stay answerable (the missed-pay notice) once it was pushed out. |
| `set_crews_message_read(message_id: StringName, read: bool) -> void` | R1 (from R2) | Marks a message read/unread. The badge counts unread messages. |
| `remove_crews_message(message_id: StringName) -> void` | R1 | Removes a message (for example, a new day). |
| `add_chat_message(message_id: StringName, client_name: String, body: String, unread: bool = true, from_player: bool = false) -> void` | R1 (from R2) | Adds a client message to Mensajes, in the conversation named `client_name` (created if needed). Unread messages add to the Mensajes badge. Re-using a `message_id` replaces it. `from_player = true`: the player's own reply in that conversation (same rules as Crews). Mensajes keeps at most `CHAT_HISTORY_LIMIT` (30) messages; adding past it drops the oldest, with their reply options. Each Mensajes and Crews message is stamped with the game day from `set_day` when it is first added (`day` in `get_chat_messages` / `get_crews_messages`; a replace keeps it; no `day` while the day is unknown). Mensajes rows, bubbles and thread separators show "Día N" from it; with no `day` they show no time label. |
| `set_chat_message_read(message_id: StringName, read: bool) -> void` | R1 (from R2) | Marks a Mensajes message read/unread. |
| `remove_chat_message(message_id: StringName) -> void` | R1 | Removes a Mensajes message. |
| `show_contract_offer(offer_id: StringName, client_name: String, summary: String, payment: int, deadline_label: String, work_required: int = -1, expected_quality: int = -1, difficulty: int = -1) -> void` | R1 (from R2) | Shows a contract offer card with accept / reject buttons **inside the Mensajes conversation with `client_name`**, in arrival order among its messages (the conversation is created if needed), and in the contracts view. `work_required`, `expected_quality` and `difficulty` complete the data the player reads before accepting (CON-008); a negative value means unknown and shows as "—". `payment` is in fictional in-game currency units; `deadline_label` is already formatted by the domain because day length and clock speed are still open in the GCD. Re-using an `offer_id` replaces it. |
| `remove_contract_offer(offer_id: StringName) -> void` | R1 (from R2) | Removes an offer after the domain accepted, rejected or expired it. |
| `show_contract(contract_id: StringName, client_name: String, summary: String, payment: int, deadline_label: String, work_required: int, work_done: int, expected_quality: int, difficulty: int, state: StringName) -> void` | R1 (from R2) | Shows (or replaces) an accepted project in the contracts view (#135). `state` is one of `&"negotiation"`, `&"active"`, `&"ready"`, `&"late"`, `&"delivered"`, `&"cancelled"`, `&"lost"` (CON-016; offers use `show_contract_offer`). In `negotiation`, `deadline_label` is the acquisition meeting time: the card and the project row in Mensajes show it as "Reunión: …" and the card adds one next-step line; every other state shows "Entrega: …" (T-308). A pending request stays pending while the state does not change. Negative `work_required` / `work_done` / `expected_quality` / `difficulty` mean unknown. |
| `set_contract_state(contract_id: StringName, state: StringName) -> void` | R1 (from R2) | Changes the state. It is also **the answer to a delivery or cancel request**: it ends the pending state, even with the same state (request refused). |
| `set_contract_locked(contract_id: StringName, locked: bool) -> void` | R1 | Locks an offer or project by id (the tutorial contract): its card hides "Rechazar" and "Cancelar", and the phone never emits `contract_reject_requested` or `contract_cancel_requested` for it. The lock also applies to entries shown later with that id. Accept and deliver are unchanged. `get_contract_offers` / `get_contracts` entries carry `locked`. |
| `set_contract_hours_left(contract_id: StringName, hours_left: float) -> void` | R1 (from R2's clock) | In-game hours until the deadline. When an `active` or `ready` project reaches `deadline_warning_hours` the phone shows one notification banner and marks the card "Vence pronto". It does not repeat on refresh; only going back above the threshold (extended deadline) allows another warning. Never changes the state. |
| `remove_contract(contract_id: StringName) -> void` | R1 (from R2) | Takes a project off the view. Finished projects stay visible until this call or until `set_day` ages them out. |
| `set_day(day: int) -> void` | R1 | The current game day. R1 calls it on every day change (before the day's contract updates), when a run starts and after a load. Delivered, cancelled and lost projects leave the contracts view `ENDED_CONTRACT_RETENTION_DAYS` (3) days after the phone first saw them ended (PERF-D8); a project shown ended after a load counts from the day R1 sent. A smaller day than the last never prunes. The phone is not saved, so there is nothing to prune on load. |
| `open_contracts() -> void` | R1, tests | Opens the contracts view in the app that hosts it (`contracts_app`). |
| `get_contracts() -> Array[Dictionary]` | Tests | Projects shown, in arrival order (read-only copy). |
| `set_muted(muted: bool) -> void` | R1 (from R2) | Shows the muted state (status bar icon, no notification banners while muted). |
| `set_linkedout_profile_sent(sent: bool) -> void` | R1 (from R2) | `false`: the "create profile" form is shown. `true`: the finished profile and the empty inbox are shown. |
| `set_linkedout_profile_text(display_name: String, headline: String) -> void` | R1 (from the save) | The name and headline the finished profile shows. R1 calls it on Continue, before `set_linkedout_profile_sent`. Display only. |
| `get_linkedout_profile_text() -> PackedStringArray` | R1, tests | `[name, headline]` of the profile; empty strings before it is sent. |
| `set_scrolltok_active(active: bool) -> void` | R1 (from R2) | Shows the feed as running or stopped. |
| `set_stopify_tracks(titles: PackedStringArray) -> void` | R1 (from R5 content) | Song titles. The GCD defines 5 songs; the phone shows whatever count it receives. |
| `set_stopify_state(track_index: int, playing: bool) -> void` | R1 | Current track (`-1` = none) and play/pause state. |
| `set_flashlight_state(on: bool) -> void` | R1 | Mirrors the viewmodel flashlight in the Linterna app while it is open. |
| `is_flashlight_on() -> bool` | Tests | Last flashlight state received. |
| `set_status_time(text: String) -> void` | R1 (optional) | In-game clock shown in the status bar, already formatted. Empty by default. |
| `open_app(app_id: StringName) -> void` | R1, tests | Opens an app (for example, R1 opens Crews when the player taps a notification banner). |
| `go_home() -> void` | R1, tests | Returns to the home screen. |
| `get_current_app() -> StringName` | Tests | `&""` on the home screen, otherwise the open `app_id`. |
| `get_unread_count() -> int` | Tests | Unread Crews messages shown in the badge. |
| `get_chat_unread_count() -> int` | Tests | Unread Mensajes messages shown in its badge. |
| `set_reply_options(message_id: StringName, options: PackedStringArray) -> void` | R1 (texts from R5, availability from R2) | Offers the player **up to 3 reply options** to a Crews or Mensajes message. The player cannot type freely. They show at the bottom of that conversation while it is open. More than 3 are cut to 3 with a warning; an empty array removes them. |

#### Team view (#138, UIX-006)

A view inside the app of `team_app` (Crews, OQ-14), opened from a pinned "Equipo" row on top of its chats. No new home-screen icon.

| Method signature | Caller | Description |
|---|---|---|
| `set_company_stage(stage: StringName) -> void` | R1 (from R2) | `&"freelancer"`, `&"startup"` or `&"enterprise"`. Only decides which tool levels show locked (`tool_unlock_stage`). Unknown stage: warning, kept as received, unlocks nothing beyond Freelancer. |
| `show_candidate(candidate_id: StringName, display_name: String, role: StringName, level: StringName, salary: int, attributes: Dictionary) -> void` | R1 (from R2, #118) | Shows or replaces a candidate of the day (OQ-36: 3 per day). `role`: `&"development"`, `&"coordination"`, `&"acquisition"`; `level`: `&"junior"`, `&"intermediate"`, `&"senior"`; `attributes`: `productivity`, `social`, `discipline`, `scrolltok` (GDD tabla 20, shown on a 0-100 bar). Missing or negative values show "—". A new call for a candidate waiting on a hire is the answer "refused". |
| `remove_candidate(candidate_id: StringName) -> void` | R1 | Takes the candidate off (hired or new day). It is the answer "hired". |
| `show_employee(employee_id: StringName, display_name: String, role: StringName, level: StringName, salary: int, station_id: StringName, project_id: StringName, status: StringName, attributes: Dictionary, extras: Dictionary = {}) -> void` | R1 (from R2, #118) | Shows or replaces a hired employee. `station_id` refers to `show_station`, `project_id` to `show_contract` (`&""` = none; an unknown id shows "—"). `status`: `&"working"`, `&"distracted"`, `&"idle"`, `&"off_shift"`, `&"in_meeting"`; others are shown as received. **It ends a pending assign or fire request** (the domain's answer). Optional `extras`: `experience_hours` (worked hours, float; missing or negative shows "—") and `project_etas` (`{project_id: String}`, the domain's ETA text per assignable project, shown on the project line and in the assign list). The card shows "Experiencia: N h". |
| `set_employee_status(employee_id: StringName, status: StringName) -> void` | R1 (from R2) | Changes only the state shown. A pending request stays pending. |
| `remove_employee(employee_id: StringName) -> void` | R1 | Takes the employee off (fired, resigned). |
| `show_station(station_id: StringName, label: String, tool_level: int, free: bool) -> void` | R1 (from R2, #119) | Shows or replaces a station. `tool_level` 0-3 as in `presentation_computer.md` (I Optical Studio con Copassanger, II OpenVibe, III Vibex, IV Pointer con Clawd; -1 = no paid tool). `free`: the domain says whether a new hire can take it (the player's own station is never free). **It ends a pending tool change.** |
| `remove_station(station_id: StringName) -> void` | R1 | Takes a station off (sold). |
| `open_team() -> void` | R1, tests | Opens the team view in `team_app`. |
| `is_team_open() -> bool` | R1 (missions), tests | True while `team_app` is open on its team view (Equipo); the app's chats alone return false. |
| `get_team() -> Dictionary` | Tests | Read-only copy of what the view shows: `{stage, candidates, employees, stations, projects, tools, free_stations, hire_slots, policies, policies_locked}`. `projects` are the projects in state `&"active"` (GDD tabla 13: "asignar empleado"); `tools` carry name, price and `locked`; `hire_slots` = free stations minus the hires already requested. `policies`: `{id, value, known, enabled, pending, min, max, step}`; `policies_locked` = stage is not Enterprise. |

#### Enterprise policies and daily meetings (#203, AUT-002, AUT-004, ASE-023, ASE-024)

The four policies are a section at the end of the team view, **locked before Enterprise** (text "Bloqueadas hasta Enterprise." and a lock); while locked each card says "Bloqueada" with a padlock instead of "Activa" / "Inactiva", and its stepper and buttons are disabled and faded. The daily meetings are a view of the same app, opened from a pinned "Reuniones de hoy" row that shows only while there are meetings.

| Method signature | Caller | Description |
|---|---|---|
| `set_policy(policy_id: StringName, value: int, enabled: bool) -> void` | R1 (from R2, #124) | Whole policy as the domain has it: `&"min_profit"` (lucas), `&"viable_deadline"` (days), `&"max_difficulty"`, `&"station_reserve"` (stations). It is the answer to a value or toggle request. Unknown id: warning, ignored. Until it arrives the value shows "—". |
| `add_policy_log(text: String, notify: bool = false) -> void` | R1 (from R2) | One line of the Enterprise decision log (AUT-003), shown under the policies in the team view, newest first; the phone keeps the latest `POLICY_LOG_LIMIT` (10) in its own store, apart from the Crews history. `get_team()["policy_log"]` returns them. R1 writes the text (decision, policy, responsible employee, error cause) and sets `notify` for a wrong decision, at most once per in-game hour: then a banner shows in `team_app`. |
| `set_offer_policy_match(offer_id: StringName, matches: bool) -> void` | R1 (from R2) | The active policies would take this offer: its card (Mensajes and contracts view) says "Tus políticas la aceptarían". "Rechazar" stays available (AUT-004). The mark survives a `show_contract_offer` for the same id. |
| `show_daily_meeting(meeting_id: StringName, project_id: StringName, due_label: String = "", state: StringName = &"pending") -> void` | R1 (from R2, #162) | Shows or replaces a daily meeting of a project (`show_contract` id; unknown shows "—"). Empty `due_label` uses `meeting_due_label`. `state`: `&"pending"`, `&"attended"`, `&"skipped"`, `&"delegated"`, `&"expired"` (others: shown, no actions). A new pending meeting shows one banner in `team_app` (not while muted, hidden or with that app open); tapping it opens the meetings. Ends a pending request. |
| `set_daily_meeting_state(meeting_id: StringName, state: StringName) -> void` | R1 (from R2) | Changes the state; it is the answer to Atender / Saltar / Delegar, even with the same state (refused). |
| `remove_daily_meeting(meeting_id: StringName) -> void` | R1 | Takes a meeting off (new day). |
| `open_meetings() -> void` | R1, tests | Opens the daily meetings in `team_app`. |
| `get_daily_meetings() -> Array[Dictionary]` | Tests | `{id, project_id, project_label, opens, due, state, pending}` in arrival order. |
| `can_delegate_meetings() -> bool` | Tests | Enterprise and at least one employee with role `&"coordination"` (OQ-25, OQ-37). Only then is "Delegar" shown. |

#### Mensajes: outreach, message requests and client groups (#176)

Team decision of 2026-12-01: the client app is called **Mensajes** on screen (icon, title, banner letter "M"). Internal identifiers stay (`&"chateo"`, `add_chat_message`, `chat_message_opened`, `chat_reply_chosen`, `apps/chateo/`) so no consumer breaks. Three tabs, by the stage of `set_company_stage`: **Redactar** (`compose_stages`, default Freelancer and Startup), **Chats** (always) and **Solicitudes de mensajes** (`request_stages`, default Startup and Enterprise). When one is hidden, Chats says why in one line. Chats groups the threads by client and nests that client's projects (`show_contract`, matched by `client_name`) under it with brief, deadline and state; pressing one opens the contracts view on its card. Clients with projects and no messages also get a group.

Comments of 2026-12-02 (R5, the organization above stays):
- **Answers at any moment.** A client's answer, offer or request can arrive at any time after the outreach (minutes of game time later, several in a row or interleaved). The view never assumes an immediate reply; nothing waits on screen.
- **No visible waiting state.** No "Enviando…", "Esperando…" or "esperando respuesta" in Mensajes: a chosen reply option leaves at once, the outreach only shows the player's message in the thread ("Ofrecer servicios" stays disabled while the client has not answered), and an accepted or rejected offer card in the chat keeps "Aceptar" / "Rechazar" disabled until `remove_contract_offer`.
- **Redactar** lists every client from `show_client` (GDD-D8 / OQ-08, T-511: R1 lists only contacts, who always worked with you, so the 2026-12-02 rule that hid clients with a conversation is superseded). The same client is also reached with "Ofrecer servicios" in its chat. With no client listed, Redactar and the "Prueba en Redactar" hint are hidden, and Chats says instead that Redactar appears once a client has worked with you and trusts you.
- **Solicitudes** lists only clients who wrote first with no earlier conversation; a request from a client you already talk to joins its chat in Chats.
- **No "Contratos" item** in the Chats list; nested projects still open their card in the contracts view.
- **Unread chats** show only the unread counter: no preview text, no "Oferta" tag, nothing of what arrived, so the player has to open each conversation. Once read, the preview and the tag come back.
- **Look:** shared palette (brand purple background and panels, one action green for buttons and counters, light text, 1-2 px borders, thin light focus, one muted avatar plate). Phone banners use the panel border, not yellow. App icons stay. Every app selects with the theme ring (`theme/scripts/focus_ring.gd`, #178): 2 px, light on dark surfaces and ink on the white Crews cards and the yellow contracts row; no yellow or white 4 px focus. Text uses the theme font (Fredoka).

| Method signature | Caller | Description |
|---|---|---|
| `show_client(client_id: StringName, display_name: String, relationship: int = -1, worked_before: bool = false) -> void` | R1 (from R2) | Shows or replaces a client the player can write to in Redactar. `relationship` = client_estimate 0-100 (GDD tabla 9), shown in text ("Relación: Buena (72/100)", words in `relationship_bands` / `relationship_names`); -1 = unknown ("sin historial" for a new client). A waiting outreach stays waiting. |
| `remove_client(client_id: StringName) -> void` | R1 | Takes the client off Redactar; its chats and projects stay. |
| `add_client_reply(message_id: StringName, client_id: StringName, body: String, unread: bool = true) -> void` | R1 (from R2) | The client's answer, in its thread. **Ends the wait** of an outreach. Any later `show_contract_offer` for that client shows the usual offer card in the thread (the "popup"). Any client message (`add_chat_message`, not `from_player`) or offer for that client also ends the wait. |
| `add_message_request(message_id: StringName, client_id: StringName, body: String, unread: bool = true) -> void` | R1 (from R2) | A client writes first asking for a project. The thread lives in Solicitudes until the player writes to that client or has a project with them; where Solicitudes is hidden it shows in Chats. Counts as unread and notifies ("Solicitud · …"). |
| `get_clients() -> Array[Dictionary]` | Tests | `{id, name, relationship, worked_before, pending, status_text, relationship_text}` in arrival order. |
| `get_message_sections() -> Array[StringName]` | Tests | Visible sections in tab order: `&"compose"`, `&"chats"`, `&"requests"`. `&"compose"` needs its stage and at least one client from `show_client`. An unknown stage counts as Freelancer. |
| `open_messages(section: StringName = &"chats") -> void` | R1, tests | Opens Mensajes on a section (a hidden one opens Chats). |
| `relationship_text(relationship: int) -> String` | Tests | The text shown for a relationship value. |

Unknown `client_id` in `remove_client`, `add_client_reply` or `add_message_request`: `push_warning`, ignored. Exports: `compose_stages`, `request_stages`, `outreach_texts` `# PROVISIONAL (R5: texts)`, `relationship_bands`, `relationship_names` `# PROVISIONAL (R5)`. The player's outreach message uses the id `&"outreach_<n>"`; the domain should not reuse that prefix.

#### Change requests, reputation and delivery answers (#189, CON-015, OQ-12, NPC-005)

| Method signature | Caller | Description |
|---|---|---|
| `show_change_request(request_id: StringName, contract_id: StringName, body: String, work_percent: int = -1, price_percent: int = -1, esteem_cost: int = -1, state: StringName = &"pending") -> void` | R1 (from R2) | Shows or replaces a change of scope for an active project (one per project, OQ-12). It arrives through Mensajes (`change_request_app`, UX-D1 B: Crews = team, Mensajes = clients), in the conversation with the project's client, as a card with "Aceptar", "Negociar" and "Rechazar"; in the Mensajes list that client's row shows a "Cambio" tag and the preview "Cambio de alcance: …", and the card is seen when that conversation is opened. The terms are the domain's and are only shown: `work_percent` (work added if accepted), `price_percent` (price added if a negotiation is won), `esteem_cost` (esteem lost if rejected); a negative value hides its line. States: `pending`, `negotiating`, `accepted`, `rejected`. A new pending request notifies ("Cambio de alcance · <cliente>"). An unknown project warns and is ignored. |
| `set_change_request_state(request_id: StringName, state: StringName) -> void` | R1 | The answer to an intent: ends the wait (the three answers stay disabled, with no "Enviando…", comment of 2026-12-02), even with the same state (answer refused). |
| `remove_change_request(request_id: StringName) -> void` | R1 | Takes the card off Crews. |
| `get_change_requests() -> Array[Dictionary]` | Tests | `{id, contract_id, client, project, body, work_percent, price_percent, esteem_cost, state, pending, seq}` in arrival order. |
| `set_reputation(reputation: int) -> void`, `get_reputation() -> int` | R1 (from R2) | Aggregated reputation, shown in Crews as data only ("Reputación general · 64/100 · Solo informativa", GDD p. 13). Negative shows `—`; nothing is shown before the first call. `get_reputation` returns `-1` before it. |
| `add_delivery_reply(message_id: StringName, contract_id: StringName, body: String, late_label: String = "", quality: int = -1, low_quality: bool = false, unread: bool = true) -> void` | R1 (from R2) | The client's answer after a delivery, in its Mensajes thread. Under the text the bubble names the delivery: "Llegó tarde: <late_label>" or "Llegó a tiempo", and "Calidad: <quality>/100" (plus " · esperaba <n>" when the project was shown with an expected quality, and " · baja" when `low_quality`). The domain decides lateness, quality and the relationship effect; an empty `body` uses `delivery_reply_texts`. An unknown project warns and is ignored. |

Exports: `change_request_app` (`&"chateo"`), `reputation_scale` (`100`, `# PROVISIONAL (R2/R5: reputation scale)`), `delivery_reply_texts` (keys `late`, `low_quality`, `late_low_quality`, `good`, `# PROVISIONAL (R5: texts)`).

## Outputs, events, and signals (intents)

Every signal is emitted by the root node. Signals describe **what the player asked for**; the phone never assumes the request succeeded.

| Signal | Emitted when | Notes |
|---|---|---|
| `phone_close_requested()` | The player presses the close button or the `ui_back` / `ui_cancel` action on the home screen. | R1 hides or frees the scene. |
| `crews_message_opened(message_id: StringName)` | The player opens a message in Crews. | R2 decides whether this marks it read; the phone waits for `set_crews_message_read`. |
| `chat_message_opened(message_id: StringName)` | The player opens a Mensajes conversation that holds this unread message. | Same rule: the phone waits for `set_chat_message_read`. |
| `notification_posted(app_id: StringName)` | A new unread message (or request) notifies in `app_id` while the phone is not muted. | Emitted once per notification, also while that app is open or the phone is put away; only the banner is skipped then (BAL-D7, T-409). R1 charges the Crews stress from it, so it is the single stress source for a Crews notification. |
| `crews_reply_chosen(message_id: StringName, option_index: int)` | The player picks one of the reply options of a Crews message. | The options stay disabled ("Enviando…") until the domain answers: usually `add_crews_message(..., from_player = true)` with the reply and `set_reply_options(message_id, [])`. R2 decides any effect. |
| `chat_reply_chosen(message_id: StringName, option_index: int)` | The player picks one of the reply options of a Mensajes message. | The options leave at once, with no "Enviando…" (comment of 2026-12-02); the domain answers with `add_chat_message(..., from_player = true)` and `set_reply_options(message_id, [])` whenever it wants. |
| `contract_accept_requested(offer_id: StringName)` | The player presses "Aceptar" on an offer. | The card shows a pending state until `remove_contract_offer`: in the Mensajes chat both buttons only stay disabled, with their own text (no "Enviando…", comment of 2026-12-02); the contracts view (#135) shows "Enviando…". |
| `contract_reject_requested(offer_id: StringName)` | The player presses "Rechazar". | Same as above. |
| `delivery_requested(contract_id: StringName)` | The player presses "Entregar" on a project whose state is `ready`, or `late` with `work_done >= work_required`. | Same name and meaning as in `presentation_computer.md`. Emitted once; the project waits pending until `set_contract_state`, a `show_contract` with another state, or `remove_contract`. |
| `contract_cancel_requested(contract_id: StringName)` | The player presses "Cancelar" on a `negotiation`, `active`, `ready` or `late` project **and confirms it**. | Same pending rule. |
| `recovery_requested(contract_id: StringName)` | The player presses "Pedir recuperación" on a `late` project with `work_done >= work_required` (hidden on a locked entry). | Same pending rule: the domain schedules the recovery meeting and answers with `set_contract_state`, which lets the player ask again if it refused. Added for T-501 (CON-021). |
| `mute_requested(muted: bool)` | The player toggles "silenciar". | The icon changes only when `set_muted` arrives. |
| `flashlight_change_requested(on: bool)` | The player toggles the Linterna app. | R1 turns the viewmodel flashlight on or off and mirrors the effective state with `set_flashlight_state`. |
| `linkedout_profile_submitted(display_name: String, headline: String)` | The player sends the LinkedOut profile form. | The profile is a gag and has no gameplay value. R1 saves the name and headline only to show them again after a load (A16-018). Handlers should default both arguments, so older zero-argument emitters still work. |
| `scrolltok_start_requested()` | The player starts scrolling in ScrollTok, or presses "Reintentar". With video clips the phone also emits it when ScrollTok opens. If R1 answers `set_scrolltok_active(false)` (outage, feed stopped), the video screen shows "ScrollTok no carga ahora. Prueba de nuevo." and the retry button instead of a black screen. | R2 applies any effect (GCD: quick gratification). |
| `scrolltok_stop_requested()` | The player stops scrolling, leaves the app, or the phone is closed while the feed is active. | Emitted at most once per active session, before `phone_close_requested` when both apply. |
| `stopify_play_requested(track_index: int)` | The player presses play on a song. | |
| `stopify_pause_requested()` | The player presses pause. | |
| `hire_requested(candidate_id: StringName)` | The player presses "Contratar". Disabled, with the text "Sin estación libre" and a lock, while no free station is left (also counting hires already requested). | The candidate waits "Enviando…" until `remove_candidate` (hired) or a new `show_candidate` (refused). |
| `assign_requested(employee_id: StringName, project_id: StringName)` | The player chooses one of the active projects for an employee, or "Sin proyecto" (`project_id = &""`). | The employee waits pending until `show_employee` or `remove_employee`. One request at a time per employee. |
| `fire_requested(employee_id: StringName)` | The player presses "Despedir" **and confirms it**. | Same pending rule. |
| `policy_value_requested(policy_id: StringName, value: int)` | The player prepares a value with − / + (inside `policy_ranges`) and presses "Fijar". Enterprise only. | The policy waits "Enviando…" until `set_policy`. The stepper is presentation only. |
| `policy_toggle_requested(policy_id: StringName, enabled: bool)` | The player presses "Activar" / "Desactivar". Enterprise only. | Same pending rule. |
| `meeting_attend_requested(meeting_id: StringName)` | "Atender" on a pending meeting. | The meeting waits until `set_daily_meeting_state`, `show_daily_meeting` or `remove_daily_meeting`. One request per meeting. |
| `meeting_skip_requested(meeting_id: StringName)` | "Saltar" on a pending meeting. | Same. The phone shows no cost; R2 applies it (OQ-25). |
| `meeting_delegate_requested(meeting_id: StringName)` | "Delegar" on a pending meeting; shown only when `can_delegate_meetings()`. Without a coordinator in Enterprise the view says "Para delegar necesitas a alguien de coordinación en la nómina." | Same. The domain picks who resolves it. |
| `outreach_requested(client_id: StringName)` | The player presses "Enviar" on a client in Redactar, or "Ofrecer servicios" in the chat of a client listed with `show_client` (any stage; retrying with old clients). | The phone first adds the player's message to that thread (a random `outreach_texts` line, presentation only) and then emits. The client cannot be asked again until `add_client_reply`, a client message or an offer for it, with no visible waiting text (comment of 2026-12-02); the answer may come at any later moment. Whether the client answers, takes the offer (relationship) and what offer follows are R2's rules. |
| `change_request_accept_requested(request_id: StringName)` | "Aceptar" on a pending change request. | The answers stay disabled, with no "Enviando…" (comment of 2026-12-02), until `set_change_request_state`, `show_change_request` or `remove_change_request`. One request per card. R2 applies the effect (+20 % work, OQ-12). |
| `change_request_negotiate_requested(request_id: StringName)` | "Negociar". | Same rule. R2 decides whether the negotiation is won (+25 % price, OQ-12). |
| `change_request_reject_requested(request_id: StringName)` | "Rechazar". | Same rule. R2 applies the esteem cost (−3, OQ-12). |
| `tool_change_requested(station_id: StringName, tool_level: int)` | Not emitted by the phone view. Tool install is the computer office dialog. The signal stays so existing connections keep compiling. | The station still shows its current tool through `show_station`. |

Navigation inside the phone (home, open app, back) emits **no** signals: it is presentation-only state.

## Invariants

1. Domain state (messages, read flags, offers, muted, profile sent, ScrollTok active, playback) is **never changed by the phone itself**. It only changes when the matching setter is called. No optimistic updates.
2. The badge always equals the number of messages marked unread by the last setters.
3. The phone opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`.
4. Apps are child scenes of the phone, swapped by the phone itself. No app references a scene outside `game/presentation/phone/`.
5. The contracts view enables only what the received `state` allows (GDD table 13): offer → accept, reject; `active` → cancel; `ready` → deliver, cancel; `late` → cancel, plus deliver once the received `work_done` reaches `work_required` (the domain pays the late penalty); any other or unknown state → nothing. A locked entry (`set_contract_locked`) never offers reject or cancel. It never infers a state from work, hours or payment. The recovery meeting, negotiation and assignment are not part of this view yet.
6. A contract card always shows the eight data of UIX-005: client, brief (`summary`), price (`payment`), deadline, work, expected quality, difficulty and state. Work and quality are separate values.
7. The team view never adds, moves or removes an employee, a candidate or a tool: each change waits for its setter. Hiring is disabled only from the received `free` flags; tool locks only from the received stage and `tool_unlock_stage`. Every locked or disabled thing says so in text and with an icon, not only with a color (GDD p. 40-42).
8. Policies, offers and meetings change only through their setters: "Fijar", "Activar", "Atender", "Saltar" and "Delegar" only emit. The phone never accepts an offer for the policies; it only shows the domain's `set_offer_policy_match`.
9. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, scripts, theme) and Godot built-ins.
- `res://game/core/...` only if an approved schema is introduced later (see "Pending decisions").
- Stubs in `game/presentation/_stubs/` for playgrounds and tests only, **never** in `phone.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `phone.tscn` (or keeps one instance hidden) and adds it to `PresentationMount`.
2. **Configuration / injection:** R1 calls `set_stopify_tracks`, `set_muted`, `set_linkedout_profile_sent` and replays current messages and offers, then connects the intents.
3. **Use:** state setters update the view at any time, also while the phone is hidden. Intents are emitted only while visible.
4. **Release:** hiding the phone keeps its state and emits `scrolltok_stop_requested` once if ScrollTok was active, including when it is hidden without `phone_close_requested`. Freeing it drops all state; R1 replays it on the next creation.
5. **Reset:** a new game frees and recreates the scene.

## Errors and failures

| Failure condition | Phone behavior | Consumer response |
|---|---|---|
| Unknown `message_id` / `offer_id` in `set_crews_message_read`, `set_chat_message_read`, `remove_*` | Ignored with `push_warning`. | Check that R2 uses the ids it sent. |
| Unknown `app_id` in `open_app` | Ignored with `push_warning`; stays on the current screen. | Use the canonical ids. |
| `track_index` outside the track list (other than `-1`) | Treated as `-1` (nothing selected) with `push_warning`. | Send the track list first. |
| `payment < 0` | Shown as received (the phone does not validate economy). | Fix the source in R2. |
| Unknown `contract_id` in `set_contract_state`, `set_contract_hours_left`, `remove_contract` | Ignored with `push_warning`. | Send `show_contract` first. |
| Unknown id in `remove_candidate`, `set_employee_status`, `remove_employee`, `remove_station` | Ignored with `push_warning`. | Send the `show_*` call first. |
| Unknown id in `set_policy`, `set_offer_policy_match`, `set_daily_meeting_state`, `remove_daily_meeting` | Ignored with `push_warning`. | Use the four policy ids; send the offer or meeting first. |
| Unknown meeting `state` | `push_warning`; shown as received with no actions. | Use the five states. |
| Unknown `stage` | `push_warning`; kept as received; tools locked as in Freelancer. | Use the three stage ids. |
| Employee on an unknown station or project | Shown with "—". | Send the station or project first. |
| Unknown `state` | `push_warning`; shown as received with no actions. | Use the states above. |
| Near-deadline warning while muted, hidden, or ScrollTok focus is at least `0.65` | It stays queued and shows once when the phone is visible, unmuted, and ScrollTok focus drops below `0.65` (exception to "replayed state never pops up"). | None. |
| Empty `sender`, `client_name` or `body` | Shown with a placeholder (`"—"`). | None. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Phone size and placement on screen | R5 | 480 × 960 px, R1 decides position. `# PROVISIONAL (R5: phone size)` |
| Notification banner duration while unmuted | R5 | 3 s, display only. `# PROVISIONAL (R5: banner duration)` |
| App that hosts the contracts view and its warnings (GDD and OQ-14: Crews) | R5 (#144) | `contracts_app = &"chateo"`, where offers are today. Setting it to `&"crews"` moves the view. `# PROVISIONAL (R5: #144)` |
| Hours left that count as "close to its deadline" | R5 | `deadline_warning_hours = 6.0`, display only. `# PROVISIONAL (R5: deadline warning threshold)`. If R2 needs the same moment for the stress of APP-005, the threshold should move to R2. |
| Late project: try the recovery (GDD table 13) | R2 / R5 | The view shows "Atrasado", offers to cancel, and offers "Entregar" with the late penalty once the work is complete. |
| Whether reading a message is what triggers stress/dopamine, or its arrival | R2 / R5 | The phone only reports `crews_message_opened`; R2 decides. |
| Final name and icon of the generic messaging app | R5 | "Mensajes" (team decision 2026-12-01), speech-bubble icon. R5 records the change against the four apps of the GDD and #144. |
| Reply chance, acceptance by relationship, when a message request arrives, the offer that follows | R2 / R5 | Not in the phone. The playground stub (`phone_messages_stub.gd`) fakes them with `# PROVISIONAL (R2/R5)` exports. |
| Outreach texts and relationship words | R5 | `outreach_texts`, `relationship_bands` = 0/30/60/85, `relationship_names` = Mala/Tibia/Buena/Excelente `# PROVISIONAL`. |
| Reply option texts and which messages get options | R5 (texts) / R2 (when and what each option does) | The phone shows whatever it receives, up to 3. |
| Whether Mensajes notifications also affect stress / dopamine (the GCD only mentions Crews) | R2 / R5 | The phone shows banners for both apps; effects are R2's. |
| App that hosts the team view | R5 (OQ-14) | `team_app = &"crews"` `# PROVISIONAL`. |
| Stage that unlocks each tool level | R5 (OQ-20) | `tool_unlock_stage = [freelancer, freelancer, startup, enterprise]` `# PROVISIONAL`. The prices 80 / 150 / 300 / 1.000 lucas every 5 days are fixed by the GDD. |
| Payroll period written after a salary and attribute scale | R5 (OQ-04) / R2 | "/día" and bars on 0-100, display only `# PROVISIONAL`. Every amount on the phone is written "400 lucas" (GDD p. 15), with the Spanish thousands separator and the sign as received: team view, contract cards and offers (`currency_suffix = " lucas"` in the team view, the contracts view and Mensajes). |
| Range and step of each policy (units: lucas, days, difficulty, stations) | R5 / R2 (#124) | `policy_ranges`: 0-20.000 step 500, 1-10, 1-5, 0-10 `# PROVISIONAL`. |
| Daily meeting hours | R5 (OQ-25) | `meeting_open_label = "09:00"`, `meeting_due_label = "13:00"` `# PROVISIONAL`; a `due_label` from the domain wins. |
| Typed data (`Resource` schemas in `game/core/schemas/`, ADR-0002) instead of method parameters for messages and offers | R1 / R2 | Plain typed parameters while the fields are few. Revisit when R2 defines the contract data schema. |

## Acceptance tests

- [ ] **Normal case:** `add_crews_message(&"m1", "Cliente", "Hola")` → the Crews badge shows `1`; opening it emits `crews_message_opened(&"m1")`; `set_crews_message_read(&"m1", true)` → badge `0`.
- [ ] **Normal case:** `add_chat_message(&"c1", "Cliente S.A.", "Hola")` and `show_contract_offer(&"o1", "Cliente S.A.", ...)` → Mensajes shows one conversation with the message and, below it, the offer card; pressing "Aceptar" emits `contract_accept_requested(&"o1")` and the card stays until `remove_contract_offer(&"o1")`. Crews never shows offers.
- [ ] **Normal case:** `set_reply_options(&"m1", ["A", "B", "C"])` → opening that conversation shows three reply buttons; pressing the second emits `crews_reply_chosen(&"m1", 1)` and the buttons wait disabled until `add_crews_message(&"r1", "Tu jefe", "B", false, true)` and `set_reply_options(&"m1", [])`.
- [ ] **Normal case:** `show_contract(&"c1", ..., &"active")` → "Entregar" disabled; `set_contract_state(&"c1", &"ready")` → pressing it emits `delivery_requested(&"c1")` once and waits; `set_contract_state(&"c1", &"delivered")` shows "Entregado". "Cancelar" emits `contract_cancel_requested` only after confirming. `set_contract_hours_left(&"c1", 1.0)` shows one banner.
- [ ] **Normal case (#138):** with one station `free`, "Contratar" emits `hire_requested(&"k1")` once and the other candidates show "Sin estación libre" with a lock; choosing a project emits `assign_requested(&"e1", &"c1")`; "Despedir" asks first and then emits `fire_requested(&"e1")`. The station names its current tool and offers no install picker. Nothing changes until the matching setter.
- [ ] **Normal case (#203):** in Enterprise `set_policy(&"min_profit", 2000, true)` shows "Fijado: 2.000 lucas"; "+" then "Fijar" emits `policy_value_requested(&"min_profit", 2500)` once; before Enterprise the section is locked and emits nothing. `show_daily_meeting(&"m1", &"c1")` shows the project and "Abre 09:00 · Vence 13:00"; "Atender" emits `meeting_attend_requested(&"m1")`; "Delegar" exists only in Enterprise with a coordination employee. An offer marked with `set_offer_policy_match` can still be rejected.
- [ ] **Normal case (#189):** `show_change_request(&"r1", &"c1", "…", 20, 25, 3)` shows the card in the client's Mensajes conversation with the three answers; "Negociar" emits `change_request_negotiate_requested(&"r1")` once and waits until `set_change_request_state`. `set_reputation(64)` shows "64/100" in Crews. `add_delivery_reply(&"d1", &"c1", "", "1 día", 48, true)` says "Llegó tarde: 1 día" and "Calidad: 48/100 … · baja" in Mensajes. Covered by `test_scope_delivery.gd`.
- [ ] **Edge case:** pressing "silenciar" emits `mute_requested(true)` but the icon only changes after `set_muted(true)`. Closing the phone while ScrollTok is active emits `scrolltok_stop_requested` before `phone_close_requested`. Unknown ids only warn.
- [ ] **Module can be reused without the main scene:** `phone.tscn` and `phone_playground.tscn` open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** R1 can drive the phone only with the methods and signals above.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Owner of messages, offers, muted and ScrollTok state | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Validates intents against the design and the provisional values | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#13, #14, #15, #18) | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-14 | Enterprise decision log (AUT-003, T-514): `add_policy_log(text, notify = false)`, `POLICY_LOG_LIMIT`, `get_team()` adds `policy_log`; the team view shows "Últimas decisiones" under the policies. Decisions do not enter the Crews history; only a wrong one may raise a banner (one per in-game hour). No existing method or signal changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-14 | Redactar for OQ-08 contacts (GDD-D8, T-511): Redactar is hidden while no client is listed, and lists every listed client, conversation or not. R1 lists contacts (50 esteem + one delivered contract) and answers `outreach_requested` with an offer or a decline in the thread (one answer per client and day, kept in the `offer_ledger` save section). With no contact, the Chats hint says what Redactar needs. No method or signal changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-14 | Crews stress charged once (BAL-D7, T-409): `notification_posted` is now emitted while the notified app is open too (the banner stays suppressed); a muted phone still posts nothing. Office routine updates (`start`, `progress`, `idle`) arrive with `notify = false`. R1 announces at most one notification per batch of staff messages (an event with its replies, or up to 50 follow-ups from `OfficeCrews.advance()`), so a batch charges stress once. | _this PR_ | Pending R1, R2 |
| 2026-12-14 | Phone app ownership (UX-D1 B, T-301): Crews hosts the team (Equipo, Candidatos, Políticas, Reuniones and staff notices such as a missed pay box, answered through `crews_reply_chosen`); Mensajes hosts the clients. `change_request_app` default goes from `&"crews"` to `&"chateo"`, so a change request sits in the client's Mensajes conversation next to its offers and projects. SessionFlow names apps in prompts from `APP_NAMES`. Adds `has_crews_message`; no existing method or signal changed. | _this PR_ | Pending R1, R5 |
| 2026-12-14 | Contract lifecycle copy (T-308): a project in `negotiation` labels its date "Reunión: …" with one next-step line (`ContractCard.date_text`, node `NextStep`). No method or signal changed. | _this PR_ | Pending R1, R5 |
| 2026-12-03 | Style review (#178): one font family (Fredoka, from the theme) and one focus look in every app; the yellow / white 4 px focus of Crews, Stopify, ScrollTok and the team cards becomes the 2 px theme ring. Look only: no signal, method or export changed. | _this PR_ | Pending R5 |
| 2026-11-17 | Initial proposal (#12). | #85 | R1 |
| 2026-11-24 | Team decision: new app `chateo` for client conversations with offers inside them; Crews only for team messages. Adds `add_chat_message`, `set_chat_message_read`, `remove_chat_message`, `get_chat_unread_count`, `chat_message_opened`; `show_contract_offer` now places the card in the client's Chateo conversation. | _this PR_ | Pending R1, R2, R5 |
| 2026-11-24 | Reply options: `set_reply_options` (up to 3, no free typing), `crews_reply_chosen` / `chat_reply_chosen`, and `from_player` in `add_crews_message` / `add_chat_message` for the player's confirmed replies. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Comments of 2026-12-02 on #189: the change request card shows no "Enviando…" and follows the shared palette (panel border, muted chips); the delivery note and the Cambio tag lose their orange. No method or signal changed. | #245 | Pending R1, R2, R5 |
| 2026-12-02 | Comments of 2026-12-02 on Mensajes (#176): answers at any moment (the playground stub answers after seeded random delays), no visible waiting state, Redactar and Solicitudes leave out clients you already talk to, no Contratos item in Chats, unread chats show only the counter, shared palette and banners without yellow. No method or signal changed. | #233 | Pending R1, R2, R5 |
| 2026-12-01 | Team decision of 2026-12-01: app **Mensajes** (#176); R5 records the change against the four apps of the GDD and #144. Visible name Mensajes (id `&"chateo"` kept); sections Redactar / Chats / Solicitudes by stage; `show_client`, `remove_client`, `add_client_reply`, `add_message_request`, `get_clients`, `get_message_sections`, `open_messages`, `relationship_text`; signal `outreach_requested`; exports `compose_stages`, `request_stages`, `outreach_texts`, `relationship_bands`, `relationship_names`. Projects nested by client in Chats. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Display fixes (#135, #203, #176): amounts in "lucas" (the `currency_prefix = "$ "` export of the contracts view and Mensajes becomes `currency_suffix = " lucas"`, and `ContractCard.show_entry` takes the suffix); locked policies say "Bloqueada" with a padlock; readable tab counters in Mensajes; nested project names wrap to two lines with the state below. No signal or phone method changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Policies and daily meetings (#203): `set_policy`, `set_offer_policy_match`, `show_daily_meeting`, `set_daily_meeting_state`, `remove_daily_meeting`, `open_meetings`, `get_daily_meetings`, `can_delegate_meetings`; signals `policy_value_requested`, `policy_toggle_requested`, `meeting_attend_requested`, `meeting_skip_requested`, `meeting_delegate_requested`; `get_team()` adds `policies` and `policies_locked`; exports `policy_ranges`, `meeting_open_label`, `meeting_due_label`. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Team view (#138): `set_company_stage`, `show_candidate`, `remove_candidate`, `show_employee`, `set_employee_status`, `remove_employee`, `show_station`, `remove_station`, `open_team`, `get_team`; signals `hire_requested`, `assign_requested`, `fire_requested`, `tool_change_requested`; exports `team_app` and `tool_unlock_stage`. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-01 | Contracts view (#135): `show_contract`, `set_contract_state`, `set_contract_hours_left`, `remove_contract`, `open_contracts`, `get_contracts`, `delivery_requested`, `contract_cancel_requested`; three optional parameters in `show_contract_offer` (existing calls keep working); exports `contracts_app` and `deadline_warning_hours`. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Change requests, reputation and delivery answers (#189): `show_change_request`, `set_change_request_state`, `remove_change_request`, `get_change_requests`, `set_reputation`, `get_reputation`, `add_delivery_reply`; signals `change_request_accept_requested`, `change_request_negotiate_requested`, `change_request_reject_requested`; exports `change_request_app`, `reputation_scale`, `delivery_reply_texts`. No existing method changed. | #189 | Pending R1, R2, R5 |
| 2026-12-02 | ScrollTok clips (#188): the six local clips are animated low-poly 3D scenes rendered pixelated (`scrolltok_clip_view.gd`), shown in a shuffled order that never repeats a clip right away. App-level additions `get_clip_id()`, `get_clip_count()` and the export `shuffle_seed`; no phone method or signal changed. | #188 | Pending R1, R5 |
| 2026-12-08 | Linterna app (`&"linterna"`): the phone is the only flashlight switch now. Adds `set_flashlight_state`, `is_flashlight_on` and the `flashlight_change_requested(on)` signal; the app scene lives in `apps/flashlight/`. | controls-remap | Pending R1, R5 |
| 2026-12-13 | Late projects (T-101): the card offers "Entregar" on a `late` project whose `work_done` reaches `work_required`; `delivery_requested` can now come from that state. No method or signal changed. | T-101 | Pending R1, R2 |
| 2026-12-14 | Recovery meeting (T-501): new signal `recovery_requested(contract_id)` and a "Pedir recuperación" button on a late project with its work done. | T-501 | Pending R1, R2 |
| 2026-12-14 | Cancel a scheduled negotiation (T-522): the card of a `negotiation` project offers "Cancelar"; `contract_cancel_requested` can now come from that state. No method or signal changed. | T-522 | Pending R1, R2 |
| 2026-12-13 | Tutorial contract lock (T-102): `set_contract_locked(contract_id, locked)`; locked offers and projects hide "Rechazar" / "Cancelar" and never emit reject or cancel; entries carry `locked`. No existing method or signal changed. | T-102 | Pending R1, R2 |
| 2026-12-13 | LinkedOut text survives a load (T-145, A16-018): `linkedout_profile_submitted` carries `display_name` and `headline`; new `set_linkedout_profile_text` and `get_linkedout_profile_text`. | T-145 | Pending R1, R4 |
| 2026-12-13 | App names move to `core_phone_app_catalog.gd` and are re-exported unchanged (T-300). `APP_IDS` and `APP_NAMES` keep the same values; the contract text uses "Mensajes" for the client app. | P-32 T-300 | Pending R1, R4 |
| 2026-12-14 | T-316: `show_employee` takes an optional trailing `extras` dictionary (`experience_hours`, `project_etas`) so the Crews team card shows worked hours and an ETA per assignable project. Additive; existing calls are unchanged. | T-316 | Pending R1, R2 |
