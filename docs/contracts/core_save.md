# Module contract: core_save

- Status: **proposed**
- Implementation owner: **R1 (`@Cruz1122`) — `game/core/save/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/session/` and the clock in `game/core/clock/` as the first provider; R2 (`@joseDanielRestrepoOrozco`) gameplay modules as providers (#207); R4 (`@GuzGuz0208`) title menu (#208), always through R1**
- Technical approval: **R1 (`@Cruz1122`) + R2 (`@joseDanielRestrepoOrozco`) + R4 (`@GuzGuz0208`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/design/requirements/07_time_and_save.md` (SAV-001 to SAV-012), `12_interface_controls_tutorial.md` (UIX-002), `16_resolved_questions.md` (OQ-35)**
- Issue: [#111](https://github.com/Cruz1122/vibeliving/issues/111) (`R1-16`)

## Single responsibility

`SaveService` owns the single save file of the game: where it lives, its version, its integrity, and the order in which modules are saved and restored. It asks each registered module for its state and hands that state back on load.

Out of scope:

- What a module saves. Each module owns the content and the shape of its section.
- When to save. `game/app/` connects the trigger (see [Lifecycle](#lifecycle)).
- The state of the gameplay modules (#207) and the Continue entry of the title menu (#208).
- Several save slots.
- Preferences such as volume and sensitivity. They go in another file (#153, SAV-011).
- Migrating a file from one version to the next. Version 1 rejects every other version.
  Within version 1, sections may be added or retired (see [Section-set compatibility](#section-set-compatibility)).

## Inputs

| Input | Type | Owner | Required |
|---|---|---|---|
| `save_path` | `String`, exported. Default `user://save_game.save`. | R1 | No. Only tests change it. |
| Providers | `register_provider(section_id: StringName, provider: Object) -> bool` | Module owners, registered by R1 | At least one before saving. |
| `finished_source` | `Callable`, `func() -> bool` | The module that owns the ending, injected by R1 | No. Without it no save is marked finished. |

### Provider protocol

A provider is any object with these two methods. R1 registers it under a section id that is unique in the game.

```gdscript
func to_save() -> Dictionary
func from_save(data: Dictionary) -> bool
```

- `from_save()` receives a value equal to what `to_save()` returned, with the same types. An `int` stays an `int`, a `float` keeps every digit, and `StringName`, `Vector3` and typed arrays and dictionaries keep their type.
- The state may hold any Variant except objects, callables, signals and RIDs, as values or as keys. A typed container of objects, such as `Array[Node]`, is refused even when empty. Save an id, never a node or a resource. Nesting stops at 32 levels.
- `from_save()` replaces the state of the module. It must not replay events, charge, pay, or emit a signal that ends the day. A state restored this way is what keeps a load from repeating a charge (SAV-010): the list of obligations already processed is part of the saved state (SAV-002).
- `from_save()` validates its own section and returns `true` once the state is applied. The service does not know the shape of a section. Any other answer rejects the section: `false`, no return value, a script error, or a coroutine. `from_save()` must not use `await`.
- `from_save()` must accept any state that its own `to_save()` returned. The service relies on it to undo a rejected load.
- `to_save()` has no side effects. The service also calls it at the start of a load.
- Providers are restored in registration order.

`register_provider()` returns `false` and warns for an empty id, an id already registered, or an object without both methods.

## Outputs, events, and signals

| Member | Returns | Meaning |
|---|---|---|
| `get_status() -> SaveService.Status` | See the table below. | Verdict on the file on disk for the providers registered now. |
| `get_checkpoint_source() -> StringName` | `&"primary"` or `&"backup"` | Rechecks the current files using the same selection as `get_status()` and `load_game()`. The title can warn about recovery before Continue or report the restored day after a successful load. |
| `can_continue() -> bool` | `get_status() == Status.READY` | The menu shows Continue exactly when this is `true`. |
| `get_cached_status() -> SaveService.Status` | Same values as `get_status()` | The verdict of the last read. A successful `save_now()` sets it without reading the file; `load_game()`, `register_provider()` and a new `save_path` make the next call read the file again. Use it where the status is polled, such as the pause menu; it does not see changes made to the file outside the service. |
| `save_now() -> Error` | `OK`, or an error from the [errors table](#errors-and-failures). | Saves every section as one transaction. |
| `load_game() -> Error` | `OK`, or an error from the errors table. | Restores every section the file holds. It refuses every status but `READY`. |
| `signal saved()` | | Emitted after `save_now()` returned `OK` and the file is on disk. |
| `signal save_failed(error: Error)` | | Emitted whenever `save_now()` returns anything else. The previous save is still on disk. |

Both signals are emitted synchronously, before `save_now()` returns. They exist because `save_now()` usually runs from a signal connection, where nobody reads its return value.

### Status and what the title menu does with it

| `Status` | Condition | Continue entry | Menu response |
|---|---|---|---|
| `NO_SAVE` | No file. | Hidden | None. |
| `READY` | Valid file of this version that shares at least one section with the providers. | Shown | Continue calls `load_game()`. |
| `FINISHED` | Valid file whose run already ended (OQ-35). | Hidden | New game asks for confirmation, then replaces it. |
| `CORRUPT` | The file exists and is damaged. | Hidden | Warn and offer a new game. |
| `INCOMPATIBLE` | Another version, or no section in common with the registered providers. | Hidden | Warn that the save belongs to another version and offer a new game. |

`get_status()` warns in the log with the cause for `CORRUPT` and `INCOMPATIBLE`. The text the player reads belongs to R4 and R5.

The service prefers a compatible `READY` or `FINISHED` primary. A finished run stays closed even if the backup is playable. If the primary is missing, the backup determines the status. If the primary is `CORRUPT` or `INCOMPATIBLE`, only a `READY` backup overrides that verdict. If neither file exists, the status is `NO_SAVE` and the source defaults to `&"primary"`.

### Section-set compatibility

Decision BUG-D2 (1.1 hardening): within one `SAVE_VERSION` the set of sections
may change between releases, so a release that adds a provider still loads
every earlier save of the same version.

- A provider whose section is missing from the file is not called. It keeps the
  state it was constructed with. On Continue that is the new-game default.
- A section with no registered provider is ignored on load and dropped at the
  next save.
- A file that shares no section with the providers, or a service with no
  provider, gives `INCOMPATIBLE`.
- Another `SAVE_VERSION` still gives `INCOMPATIBLE`.

A provider added in a later release must therefore start from a state that is
valid for a run already in progress. A provider must never accept `{}` as its
section to stand in for a missing one: an empty section is still invalid.

Loading a backup leaves both files untouched. A save with `finished = true` also overwrites the backup with the finished checkpoint, so a damaged primary after the credits cannot reopen the pre-ending run (OQ-35). If that write fails, the service warns and keeps the save. A new game replaces the file at its first save.

## Invariants

1. There is one save file. The service is the only code that reads or writes it.
2. At every instant either `save_path` or `save_path + ".bak"` holds a complete, valid save, once the first save succeeded. A save that fails or is interrupted leaves the previous one loadable (SAV-001).
3. A save writes all sections or none. If one provider returns invalid state, nothing is written. Nothing replaces the previous save unless the service reads the new one back equal.
4. A load restores all sections or none. The whole file is validated before the first `from_save()`. If a provider then rejects its section, every provider gets back the state it had before the load.
5. Loading never writes. Any number of loads leaves the same state and the same bytes on disk (SAV-010).
6. A `FINISHED` save cannot be loaded (OQ-35).
7. The payload of a file of another version is never decoded (SAV-009).
8. A save has no platform-dependent content (SAV-012). The same provider output, with its keys in the same order, produces the same bytes.

A save replaces the previous one in this order, so that no step leaves the disk without a valid save and no rename has to replace an existing file:

1. Write `save_path + ".tmp"` and read it back.
2. Check the primary's format, integrity, version, and sections just as for a load. For `READY` or `FINISHED`, delete the old backup and rename the primary to `.bak`. For `CORRUPT` or `INCOMPATIBLE`, or for the primary whose sections a provider rejected in the last `load_game()` of this service instance, keep the backup and move the primary to the first free name of `.corrupt`, `.corrupt.1` and `.corrupt.2`. When all three exist, the oldest (`.corrupt`) is deleted and the others shift down one name, so at most three archives remain, oldest first. If the move fails, abort the save. A missing primary leaves the backup untouched.
3. Rename `.tmp` to `save_path`.

The reader never selects `.tmp` or a `.corrupt` archive.

### File format, version 1

Two lines of UTF-8 text, each ending in `\n`:

```text
{"checksum":"<sha256>","finished":false,"format":"vibeliving.save","version":1}
<Base64 of var_to_bytes(sections)>
```

- `sections` is a `Dictionary` from section id (`StringName`) to the `Dictionary` that the provider returned.
- `checksum` is the SHA-256 of `"<version>:<finished as 0 or 1>:<payload line>"`. It covers the finished flag, so a damaged header cannot make a finished run loadable.
- The payload uses Godot's binary Variant encoding because it restores exact types and values. JSON turns every `int` into a `float`, and `JSON.from_native()` rounds floats to 14 decimals in Godot 4.7.2. Objects are never decoded.
- The reader accepts CRLF line endings and a byte order mark.

Bump `SaveService.SAVE_VERSION` if a layout or provider change breaks
compatibility in either direction. Keep the version when adding an optional
field only if old readers ignore it and new readers provide a default.

## Allowed dependencies

None. `SaveService` knows no module, no clock and no menu. It refers to no SceneTree path and needs no autoload (ADR-0001).

## Lifecycle

`GameSession` (`game/app/session/game_session.gd`) is the composition of one game session. It creates the clock and the service, registers the clock under the section `clock`, and connects the autosave.

1. **Creation.** `game/app/` creates one `GameSession` per game session. A new game or a Continue uses a new instance. The service also works outside the tree.
2. **Injection.** `game/app/` registers every other provider through `session.save_service.register_provider()` and sets `finished_source`, before the title menu asks for the status.
3. **Title menu.** `game/app/` reads `get_status()` and tells the menu what to show.
4. **Continue.** `game/app/` calls `load_game()` and starts the game on `OK`.
5. **Autosave.** `GameSession` saves on every day change of the clock, which is every `sleep()`:

   ```gdscript
   clock.day_changed.connect(save_service.save_now.unbind(1), CONNECT_DEFERRED)
   ```

   The connection is deferred, so the save runs at the end of the frame, after every listener has processed the day change (SAV-001), in whatever order the listeners were connected. A listener must therefore process its day change synchronously inside its `day_changed` handler. A session that is freed in the same frame as the `sleep()` does not save that day.

   `GameSession.flush_autosave()` writes that queued save at once and returns `OK` when none is pending. Every exit that frees the session (back to title, quit, window close) calls it first, so a sleep followed by an immediate exit keeps the new day. The deferred connection then finds nothing pending and does not save twice.
6. **Ending.** After the module that owns the ending reports the run as finished, `game/app/` calls `save_now()` once more. From then on the status is `FINISHED`.
7. **Release.** Free the session. The service holds no file handle between calls.

`save_now()` and `load_game()` return `ERR_BUSY` while another save or load is running. A provider that ends the day from inside `from_save()` therefore cannot save a half-restored game.

One running game owns the file. Two instances of the game saving to the same path at once are not supported.

## Errors and failures

The service warns with `push_warning()` and reports the failure in its return value. A file damaged by accident never reaches the decoder, because its checksum no longer matches, so it raises no engine error.

| Call | Returns | Cause | State afterwards |
|---|---|---|---|
| `save_now()` | `ERR_UNCONFIGURED` | No provider is registered. | No file is written. |
| `save_now()` | `ERR_INVALID_DATA` | A provider was freed, returned no `Dictionary`, or returned state that cannot be saved (see the provider protocol). | Previous save untouched. |
| `save_now()` | `ERR_FILE_CANT_WRITE` | The directory or the file cannot be written, or the written file does not read back equal. | Previous save untouched or kept as backup. |
| `save_now()`, `load_game()` | `ERR_BUSY` | Called from inside another save or load. | Nothing changes. |
| `load_game()` | `ERR_FILE_NOT_FOUND` | Status `NO_SAVE`. | No provider is touched. |
| `load_game()` | `ERR_FILE_CORRUPT` | Status `CORRUPT`. | No provider is touched. |
| `load_game()` | `ERR_FILE_UNRECOGNIZED` | Status `INCOMPATIBLE`. | No provider is touched. |
| `load_game()` | `ERR_UNAVAILABLE` | Status `FINISHED`. | No provider is touched. |
| `load_game()` | `ERR_INVALID_DATA` | A provider was freed, or rejected its section. | Every provider is put back to its state before the load. |

Consumers respond to a failed load as they do to `CORRUPT`: stay in the menu, warn, and offer a new game. They respond to `save_failed` by telling the player that the game was not saved.

`get_status()` judges the file. It cannot foresee a provider that rejects its section or that was freed, so `load_game()` can still fail on a `READY` save.

Known limits:

- The service does not force the operating system to flush the file to the disk. A power cut right after a save can lose that save.
- Undoing a rejected load depends on each provider accepting its own earlier state. A provider that was freed during the load cannot be put back.
- The mark on a primary that a provider rejected lives only in the service instance. After a relaunch, a new game that never tried Continue still rotates that primary over the backup. A dry-run validation in `get_status()` (finding A05-004) would close this.
- Archives named `.corrupt.3` and above by builds before 1.1 are left on disk and never read.

## Acceptance tests

Covered by `game/core/save/tests/test_save_service.gd` with stub providers:

- [x] Normal case: save, free the service and its providers, load with new instances, and every section is equal.
- [x] Three loads of one save give the same balance and the same processed obligations, and replaying the saved day charges nothing.
- [x] Damaged, truncated, binary and foreign files give `CORRUPT`, restore nothing, and print no engine error.
- [x] Another version, and a set of sections with nothing in common, give `INCOMPATIBLE`.
- [x] A save with fewer, more or renamed sections loads; missing providers keep their defaults, unknown sections are ignored. A finished save with fewer sections stays `FINISHED`.
- [x] The VibeLiving 1.0.0 file loads in a build with an added provider, rotates into the backup at the next save (never into `.corrupt`), and the newest day reloads (`test_save_service.gd`, `tests/integration/test_v1_0_save_compat.gd`).
- [x] A primary that a provider rejected is archived at the next save and the backup is kept. At most three `.corrupt` archives remain.
- [x] A failed or interrupted save leaves the previous save loadable. A damaged or incompatible primary neither hides nor replaces a playable backup. The service reports the source and keeps finished runs closed, even when the first finished save is damaged.
- [x] A rejected section undoes the load and reports it.
- [x] A finished run gives `FINISHED` and cannot be loaded.
- [x] A clock stub that emits `day_changed(day)` saves the day after it was processed.
- [x] With the real `GameClock` and `GameSession`: sleeping writes the save, a new session restores the day, the hour, the minute and the 04:00 lock, and loading repeats no day change and no charge (`tests/integration/test_game_session_autosave.gd`).
- [x] Module can be reused without the main scene.
- [x] The committed version 1 file loads, and this build writes it byte for byte. Run on Linux, and with the Windows build of Godot 4.7.2 under Wine.
- [ ] The same file loads on a real Windows machine. That check belongs to #114.
- [x] The main scene saves after sleeping, restores the HUD and contracts through Continue, and lets a new game replace a corrupt save (`tests/integration/test_freelancer_run.gd`).

## Main scene providers

`SessionFlow` registers the economy, vitals, contracts, client relations,
protagonist attributes, progression, company, inventory, run milestones,
unexpected events (`events`) and what their effects took (`event_effects`), El Aserrador unlock rules (`aserrador`), daily
meetings (`meetings`), scope change requests (`scope_changes`), consumable
inventory/effects (`consumables`), and Enterprise policies (`policies`).
`GameSession` registers the clock (`clock`). A playable save holds at least one
of these sections; see [Section-set compatibility](#section-set-compatibility)
for a save from a release with another set. Continue refreshes the phone, HUD (including
active unexpected events), doors, and placed stations after all providers
restore successfully.

The `milestones` provider stores `profile_submitted`, the optional
`mission_state` snapshot, the legacy `completed_help` key, and
`completed_scenes`. The scene array contains unique `StringName` IDs for S01,
S02, S04, S05, and S07. S04 completion also records the El Aserrador unlock.
Version 1 saves made before the scene array was added restore S01 by default.
Continue infers S02 completion from the saved profile and offers. See the
[narrative trigger table](../../game/content/narrative/scene_triggers.md).

If the player quits during the ending, Continue resumes the sequence. When the
credits end, the session saves with the finished flag and returns to the title.
The title hides Continue for finished saves.

### Section `milestones` (#154)

`RunMilestones` (`game/app/session/run_milestones.gd`) holds the narrative
records no other provider owns:

| Key | Type | Meaning |
|---|---|---|
| `profile_submitted` | `bool` | The LinkedOut profile was sent. |
| `mission_state` | `Dictionary` | Optional `MissionState.to_save()` snapshot: active mission, completed missions, task progress and event counters. |
| `completed_help` | `Array[StringName]` | Legacy tutorial registry, kept for old save readers; new runs write it empty. |
| `completed_scenes` | `Array[StringName]` | Scenes seen in this run, unique, from `S01`, `S02`, `S04`, `S05` and `S07`. |
| `profile_name`, `profile_headline` | `String` | Optional (1.1, A16-018). The LinkedOut text the player typed; empty in older saves. |
| `d2_stock` | `Dictionary` | Optional (1.1, A20-014). Empty, or `{"sold_units": Array[int], "next_restock": int}`: D2 shelf units sold out until the restock day, as the world reports them. Older saves start with full shelves. |

The other scenes come from their providers: the first delivery (S03) from
`attributes`, Startup and Enterprise (S06, S08), the quiet interval (S09) and the
ending (S10, S11) from `progression` and the finished flag. The sleep before S04
comes from the clock, because `sleep()` is the only way the day advances.

`completed_scenes`, `mission_state` and `completed_help` are optional on load.
`completed_help` also accepts `String` ids, which load as `StringName`.
A section saved before #154 holds only `profile_submitted` and `completed_help`
and still loads, with no scene recorded; Continue then records S01, since every
save is written after the introduction. These additive keys are the exception
to the rule that a new section shape bumps `SAVE_VERSION`: the provider accepts
both shapes, so version 1 files keep loading. A present key with a wrong type,
a duplicate or an unknown scene still rejects the section. `mission_state` is
validated by `MissionState.restore()`; an invalid snapshot is discarded and the
manager bootstraps from the run state instead of rejecting the whole save.

The autosave runs on sleep, so scenes and mission progress finished during a day
reach the file with that night's save. A Continue restores every section before
any trigger is evaluated; a recorded scene never plays again.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-28 | Initial contract with the implementation of `SaveService` (#111). | #206 | Pending R2, R4, R5 |
| 2026-11-28 | The real clock is the first provider, and `GameSession` connects the autosave with a deferred connection. | #206 | Pending R2, R4, R5 |
| 2026-12-08 | Optional `mission_state` in `milestones`; `completed_help` stays as a legacy key for old readers. | pending | Pending R2, R4, R5 |
| 2026-12-06 | The `milestones` section gains the optional `completed_scenes` key (#154). Sections without it still load; `SAVE_VERSION` stays 1. | Pending | Pending R2, R4, R5 |
| 2026-12-13 | BUG-D2: a save may lack or add sections within version 1; only a save with no common section is `INCOMPATIBLE`. A primary rejected by a provider no longer rotates over the backup. At most three `.corrupt` archives. `completed_help` is optional and accepts `String` ids. | T-105 | Coordinator (1.1 hardening) |
| 2026-12-13 | The `milestones` section gains the optional `profile_name`, `profile_headline` and `d2_stock` keys (T-145). Sections without them still load; `SAVE_VERSION` stays 1. | T-145 | Coordinator (1.1 hardening) |
| 2026-12-14 | The `events` section gains the optional `run_seed` key (T-136), the seed of the daily event roll. A v1.0.0 section without it loads with a fixed legacy seed; `SAVE_VERSION` stays 1. | T-136 | Coordinator (1.1 hardening) |
| 2026-11-28 | The integration of the save (mounting the session, the providers of #207, the menu of #208) belongs to #209. | #206 | Pending R2, R4, R5 |
| 2026-12-07 | Integrated the remaining R2 gameplay providers (`events`, `aserrador`, `meetings`, `scope_changes`, `consumables`, `policies`) into `SessionFlow`. | Pending | Pending R2, R4, R5 |
| 2026-12-14 | New optional section `event_effects` (T-125): `{"applied": {project_id: float}}`, the quality each active requirements change really took, so it is given back exactly. A save without it loads and falls back to the configured delta; `SAVE_VERSION` stays 1. | T-125 | Coordinator (1.1 hardening) |
