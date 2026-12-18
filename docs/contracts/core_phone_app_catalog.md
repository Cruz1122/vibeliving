# Module contract: core_phone_app_catalog

- Status: **proposed**
- Implementation owner: **R1 (`@Cruz1122`), `game/core/phone/`**
- Known consumers: **R4 (`@GuzGuz0208`) in `game/presentation/phone/scripts/phone.gd`, which
  re-exports the constants unchanged, and the content copy lint
  `game/content/tests/test_player_copy.gd` (T-300). R5 (`@altamayo02`) owns the names.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`); R5 signs the names.**
- Design reference: **`docs/design/glossary.md`; team decision of 2026-12-01 (#176);
  UX-D1 / X-D9 (Crews = team, Mensajes = clients) and UX-D2 (glossary of devices and
  computer tiers) in the 1.1 hardening decisions.**
- Issue: T-300 (hardening package P-32). Findings A29-006, A29-010, A30-017.

## Single responsibility

The catalog owns the **player-facing names of the phone apps** and the list of retired names.
It is data and lookup helpers only. It holds no state, no node, no signal and no formatting
rule.

**Why a core module:** the phone shows the names and authored content must be linted against
the same values, but a `content` resource may not reference `presentation` (module dependency
rule, `docs/architecture.md`, `tools/validate_structure.py`). The names are the shared
mechanism, so they live in `core` and both sides read them from here.

**Out of scope:**

- The app scenes, the home-screen order policy and the navigation (R4,
  [`presentation_phone.md`](presentation_phone.md)).
- The copy of the app contents: messages, offers, songs (R5).
- The currency format ([`core_clock.md`](core_clock.md) is unrelated; `CurrencyFormat` owns it).
- Localisation. The game ships one language, Spanish.

## Inputs

None. Every member is a constant, so reading the catalog needs no instance and no scene.

## Outputs

| Member | Type | Meaning |
|---|---|---|
| `APP_IDS` | `Array[StringName]` | The six app ids, in home-screen order. Ids never change: saves and the phone API use them. |
| `APP_NAMES` | `Dictionary[StringName, String]` | Display name per id. `&"chateo"` shows as `"Mensajes"`. |
| `RETIRED_APP_NAMES` | `Dictionary[String, String]` | Former player-facing name mapped to the reason it stays banned. "Chateo" is the only entry today. |
| `SPELLING_LINTED_APPS` | `Array[StringName]` | Apps whose spelling the copy lint checks exactly. "Mensajes" and "Linterna" are excluded because they are also ordinary Spanish nouns. |
| `display_name(app_id: StringName) -> String` | `static` | Display name of `app_id`, or `""` for an unknown id. |
| `display_names() -> PackedStringArray` | `static` | Every display name, in home-screen order. |

## Invariants

1. `APP_IDS` and `APP_NAMES` hold the same six ids; no name is empty.
2. `Phone.APP_IDS` and `Phone.APP_NAMES` are the same values, so no consumer sees a change.
3. A name removed from `APP_NAMES` is added to `RETIRED_APP_NAMES` with a reason in the same
   change, so the copy lint keeps rejecting it.
4. The catalog is not saved and needs no save section. Adding an app changes no save data.

## Allowed dependencies

None beyond the Godot `RefCounted` API. The module imports nothing.

## Lifecycle

Created by nobody: consumers `preload` the script and read the constants. There is no instance
to free and nothing to reset between sessions.

## Errors and failures

| Input | Behavior |
|---|---|
| `display_name()` with an unknown id | Returns `""`. No warning: callers that show a name already validate the id against `APP_IDS`. |
| A content string with a retired name | `game/content/tests/test_player_copy.gd` fails. |

## Acceptance tests

`game/content/tests/test_player_copy.gd` and the phone suite
(`game/presentation/phone/tests/`) cover every item.

- [x] The copy lint reads the app names from this catalog, never from a literal.
- [x] Authored content uses "Mensajes" for the client app and "Crews" only for the team.
- [x] `Phone.APP_NAMES` still returns the six display names (`test_phone`).
- [x] A retired name in content fails the lint.
- [x] The Ntronix computer names and the computer tier names match.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-13 | Initial contract: app names move from `phone.gd` to `core` so content can lint them. | P-32 T-300 | Pending R4 |
