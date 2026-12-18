# Player-facing copy glossary

One canonical Spanish name per player-facing concept. Author content against this table so
the same object does not get two names in the shop, the phone, the HUD and the contracts.

- Status: **provisional**, pending R5 sign-off (`@altamayo02`). Tests: `#152`, `#176`, T-300.
- Decisions applied: **UX-D1 / X-D9** (Crews = team, Mensajes = clients), **UX-D2**
  (currency, price format, device, computer tier names). See `specs/final/DECISIONS.md` in the
  hardening workspace.
- Machine-readable source of truth for app names: `game/core/phone/phone_app_catalog.gd`,
  re-exported unchanged as `Phone.APP_IDS` / `Phone.APP_NAMES`.
- Enforced by: `game/content/tests/test_player_copy.gd`
  (`godot --headless --path . -s res://game/content/tests/test_player_copy.gd`).

## Rules

1. Player-facing text is Spanish (Colombian). Identifiers, comments and docs are English.
2. One name per object. If a new name is needed, change it here first, then in the content.
3. Entity names keep their real capitalization ("Mensajes", "Ntronix", "D2", "BuroSoft").
4. Common-noun job titles use Spanish sentence case ("Junior entusiasta",
   "Coordinador obsesionado con reuniones"), never English Title Case. The HUD shows the
   `display_name` of `game/content/balance/employees/`, so that catalog is the canonical one.
5. Dialogue inside narrative subtitles uses Spanish guillemets (`« »`). Narrated prose uses no
   quotes; quoted third-party words inside a brief use single quotes (`'disruptivo'`).
6. Currency is written, never with a `$` badge: "ochenta lucas en rojo", "9.000 lucas".

## Phone apps

The home screen shows exactly these names, in this order. The id never changes, because saves
and the phone API use it.

| Id | Shown name | What the player finds there |
|---|---|---|
| `&"crews"` | Crews | The player's own team: messages, Equipo, Candidatos, Políticas, Reuniones. Satire: it interrupts and raises stress. |
| `&"chateo"` | **Mensajes** | Client conversations, contract offers, Redactar, Chats, Solicitudes de mensajes. Formerly "Chateo" (#176); only the id survives. |
| `&"linkedout"` | LinkedOut | Deliberately useless professional profile. Inbox always empty. |
| `&"scrolltok"` | ScrollTok | Distraction feed. |
| `&"stopify"` | Stopify | Music player. |
| `&"linterna"` | Linterna | Phone flashlight. |

Retired names: **"Chateo"** never appears in player-facing text again (reason kept in
`PhoneAppCatalog.RETIRED_APP_NAMES`). "Crews" is a valid app name: it is only wrong when a
*client* is described as writing there, because clients write to **Mensajes**.

## Device

| Concept | Canonical name | Never |
|---|---|---|
| The phone the player carries | **celular** ("Abre el celular", "Celular nivel 2") | "teléfono", "teléfono móvil", "móvil" |

The mission formerly titled "El teléfono del desempleo" is now "El celular del desempleo".

## Computers

The Ntronix shop and the installed computer tier must show the **same** `display_name` for the
same id; the lint compares them.

| Tier | Id | Canonical name | Price |
|---|---|---|---|
| 1 | `&"computer_basic_laptop"` | Portátil básico | 300 |
| 2 | `&"computer_desktop"` | Computador de escritorio | 900 |
| 3 | `&"computer_workstation"` | Estación de trabajo (not "Workstation") | 3.000 |
| 4 | `&"computer_high_end_tower"` | Torre de alto rendimiento (not "Portátil Behemoth") | 9.000 |

"Behemoth" survives only as the internal 3D asset codename of the tier-4 machine; it is not
player-facing text.

## Employees

| Archetype id | Canonical `display_name` |
|---|---|
| `&"junior_entusiasta"` | Junior entusiasta |
| `&"senior_agotado"` | Senior agotado |
| `&"experto_parecer_productivo"` | Experto en parecer productivo |
| `&"coordinador_reuniones"` | Coordinador obsesionado con reuniones |

The same string is used by `game/content/balance/employees/` (the catalog the HUD reads),
`game/content/characters/employees/` (the visual recipe) and the dialogue speakers.

## People and offices

| Concept | Canonical name |
|---|---|
| A person who buys dashboards | **cliente** (never "contratista" in player text) |
| The Ntronix shopkeeper | **Mateo Galindo** (shop **Ntronix**) |
| The D2 shopkeeper | **Rosaura Prieto** (shop **D2**) |
| Progression stages shown to the player | **Freelancer**, **Startup**, **Enterprise** |
| The house the player starts in | **la casa** (never "oficina" until the office is bought) |
| The rented workspace | **oficina** |

## Places and objects

| Concept | Canonical name |
|---|---|
| The payroll box next to the office door | **Caja de nómina** |
| The meeting furniture | **mesa de reuniones**; its seats are **sillas** |
| The sawing minigame client and event | **El Aserrador** |
| The contrived gaming PC sold by Ntronix | **WasteStation** |

## Currency and numbers

- Currency: **lucas** (`1 luca`, `1000` = `1 palo`). Confirmed by UX-D2; `CurrencyFormat`
  owns the format and every player-facing string uses `lucas` (T-323); `test_player_copy` rejects `lukas`.
- Prices are words or `CurrencyFormat` output; never a `$` next to the amount.
- Keyboard and mouse copy follows the binding: **E** interacts, **Esc** leaves a dialogue.
  Right click is not bound, so no text may mention it.

## Copy lint

`game/content/tests/test_player_copy.gd` reads the player-facing strings of the authored
`.tres` resources under `game/content/` and fails when:

1. a retired app name appears (see `PhoneAppCatalog.RETIRED_APP_NAMES`);
2. a distinctive app name is misspelled or mis-cased ("crews" instead of "Crews");
3. a forbidden synonym of a canonical term appears ("teléfono", "Workstation");
4. a Ntronix computer and its computer tier disagree on the name;
5. an employee recipe and its balance archetype disagree on the name;
6. a `WHITELIST` entry no longer matches anything (dead exceptions are removed, not kept).

The whitelist holds `<resource path>|<term>` keys with the reason that keeps the string. Use it
only for a string that is correct today, never to silence a real copy bug.
