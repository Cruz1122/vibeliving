# T01–T11 export acceptance report

**Run date:** 2026-12-15

**Base commit:** `1c279dae4a85265be1ef8e0a79413ee9e3f129c6`

**Machine:** Linux x86_64, GeForce GTX 1650 Mobile Max-Q and Intel UHD 630

**Godot:** 4.7.2.stable.official.ed1daf0bf

Windows runtime was not tested: no Windows machine was available. The Windows artifact was built on the Linux machine and inspected as a PE32+ x86_64 executable.

## Result rules

`PASS` means the full acceptance criterion ran on that export. `FAIL` means a repeatable behavior violated the criterion. `NOT VERIFIABLE` means this run did not cover the complete criterion on that export. Source tests are listed as supporting evidence and do not count as exported-runtime passes.

## Export artifacts

| Platform | Export command | Result | Executable SHA-256 | PCK SHA-256 | Evidence |
|---|---|---|---|---|---|
| Linux x86_64 | `~/.local/state/vibeliving-hardening/tools/godot_slot.sh /home/cruz1122/.local/bin/godot --headless --path . --export-release Linux` | Export succeeded after creating the configured output directory. The Linux executable also passed `--headless --quit-after 5` startup. Five fresh seeded GUI runs reached the first mission objective, inventory with the single starting phone, and phone home screen. No run reached the first contract or completed save-and-continue acceptance. | `d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63` | `b7b4458dc17339162096e723d624c1802fae94b6b41c6e39434e5013d554d167` | `/tmp/p52a/logs/export-linux.log`; `/tmp/p52a/sessions-five/session-1/` through `session-5/` |
| Windows Desktop x86_64 | `~/.local/state/vibeliving-hardening/tools/godot_slot.sh /home/cruz1122/.local/bin/godot --headless --path . --export-release "Windows Desktop"` | Export succeeded. `file build/windows/VibeLiving.exe` identified PE32+ x86-64. Runtime startup, interaction, save, and exit require Windows and were not claimed. | `4fe00616abfa43f6940fb51b787b912ebb511fddf1f865d2b87f943408f71b1e` | `b7b4458dc17339162096e723d624c1802fae94b6b41c6e39434e5013d554d167` | `/tmp/p52a/logs/export-windows.log`; `file build/windows/VibeLiving.exe` |

The first Linux export attempt failed because `build/linux/` did not exist. Creating the output directory fixed that export precondition. No game change was needed for the retry.

## Acceptance matrix

The GDD's technical tests are summarized in `docs/design/requirements/15_technical_qa_release.md` and the individual acceptance statements in `docs/design/requirements/01_progression.md` through `12_interface_controls_tutorial.md`.

| Test | Acceptance criterion | Linux export | Windows export runtime | Supporting source automation |
|---|---|---|---|---|
| T01 | Start a new game at −80 lucas, accept and deliver the first contract without a purchase, and receive at least 80 lucas. | NOT VERIFIABLE. Five scripted runs reached the first tutorial objective but did not reach/deliver the contract. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_export_smoke_offline.gd`; `tests/integration/test_freelancer_run.gd` |
| T02 | Timing input registers once per crossing. A hit advances work without changing quality; a miss changes quality and stress without advancing work. Ten attempts have no reproducible registration error. | NOT VERIFIABLE. No ten-attempt timing sequence was driven on the exported build. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `game/gameplay/vibecoding/tests/test_vibecoding_session.gd`; `docs/design/requirements/04_vibecoding.md` |
| T03 | Five, three, and one successful phrases produce the meeting outcomes. The target contract receives the summed effect exactly once. | NOT VERIFIABLE. No meeting was driven on the exported build. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `game/gameplay/meetings/tests/test_aserrador_meeting.gd`; `tests/integration/test_recovery_meeting_flow.gd` |
| T04 | Subscription charges occur on the required renewal days. Low balance causes the defined station downgrade, with no interest or game-ending event after 20 days in debt. | NOT VERIFIABLE. The exported run did not execute the 20-day economy scenario. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_freelancer_run.gd`; `tests/integration/test_balance_abuses.gd`; `game/gameplay/economy/tests/test_economy_state.gd` |
| T05 | A save with the required balance can purchase Startup and Enterprise. Each purchase charges once and opens the correct interior. | NOT VERIFIABLE. The exported run did not reach either purchase. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_freelancer_run.gd`; `tests/integration/test_stage_shop_labels.gd` |
| T06 | The 04:00 clock stop and work exception behave as specified. At 19:01 employees do not work or advance a project. | NOT VERIFIABLE. No full workday was driven on the exported build. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_day_lock_flow.gd`; `game/core/clock/tests/test_game_clock.gd` |
| T07 | Sleep saves balance, day, contracts, and employees. Interrupted saves keep the previous save loadable, and repeated loads do not replay charges. | NOT VERIFIABLE. No save and reload were completed on the exported build. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_game_save_round_trip.gd`; `tests/integration/test_autosave_reliability.gd` |
| T08 | Supervision changes employee behavior. In the formative test, four of five players explain the observed change without an explanation from the facilitator. | NOT VERIFIABLE. The scripted run did not reach an employee. Automation cannot score a player's explanation. | NOT VERIFIABLE. Requires Windows and observed players. | PASS in source only: `tests/integration/test_freelancer_run.gd`; `game/gameplay/company/tests/test_employee_state.gd` |
| T09 | Filling a wellbeing bar naturally or by shower activates the buff. The effect ends close to 30 seconds later. | NOT VERIFIABLE. No wellbeing sequence was driven on the exported build. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_sleep_flow.gd`; `game/gameplay/vitals/tests/test_vitals_state.gd` |
| T10 | Day 14 triggers the ending once. Required test saves with different balances and no employees reach the same ending. Reload does not replay it. | NOT VERIFIABLE. The scripted run did not reach the ending or test saves. | NOT VERIFIABLE. Requires Windows. | PASS in source only: `tests/integration/test_narrative_scene_triggers.gd`; `game/presentation/cinematics/tests/test_ending_sequence.gd`; `tests/integration/test_freelancer_run.gd` |
| T11 | Both exports start, accept interaction, save, and exit. | NOT VERIFIABLE as a complete criterion. The Linux export started headless and in GUI, accepted keyboard/mouse input, and exited. Save/continue was not tested on the exported executable. | NOT VERIFIABLE. Export succeeded; runtime interaction, save, and exit need a Windows machine. | PASS in source only: `tests/integration/test_export_smoke_offline.gd` tests the equivalent source flow, not either exported executable. |

**Whole-criterion counts:** Linux: 0 PASS, 0 FAIL, 11 NOT VERIFIABLE. Windows runtime: 0 PASS, 0 FAIL, 11 NOT VERIFIABLE. Both export artifacts built successfully; that verifies packaging, not the Windows runtime.

## Runtime finding

All five scripted Linux GUI runs logged repeated GLES3 errors, `Parameter "mesh" is null`, from `mesh_get_aabb` and `mesh_get_surface_count`. Each run rendered the scene and reached the tutorial. Issue [#486](https://github.com/Cruz1122/vibeliving/issues/486) tracks this runtime log failure. Logs and screenshots are in `/tmp/p52a/sessions-five/`.

## Automated source test results

`python3 tools/validate_godot.py` ran the selected integration and relevant subsystem tests sequentially (`--jobs 1`), with each Godot invocation routed through `/tmp/p52a/godot-slot-wrapper.sh`, which invokes the required `godot_slot.sh`. Result: **97 passed, 0 failed**, including every source test listed in T01–T11 above. The validator identified some headless dummy-audio resource-leak messages and explicitly ignored those known shutdown warnings; they did not fail test assertions or the run. Full output: `/tmp/p52a/logs/t01-t11-source-tests.log`. These source results support the relevant mechanics but do not turn any exported-runtime row into `PASS`.
