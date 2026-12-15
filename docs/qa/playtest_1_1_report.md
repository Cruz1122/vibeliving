# Scripted usability sessions for version 1.1

## Scope and limits

This run used the Linux x86_64 export `d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63` on Linux x86_64 with a GeForce GTX 1650 Mobile Max-Q and Intel UHD 630. The script starts five isolated profiles with seeds `5201` through `5205` and captures the title, character creation, first mission objective, inventory showing the single starting phone, and phone home screen. The first contract was not reached, so there is no first-contract screenshot or completion score.

These were automation runs. No human participant, think-aloud response, comprehension answer, or questionnaire response was collected. Automated runs do not replace observed human players.

## Session sheet

Use one copy for each participant in the observed human study. Keep actions and direct quotes in the observation column. Put explanations and likely causes in the interpretation column.

| Field | Record |
|---|---|
| Participant code | `P1`–`P5` |
| Recruitment profile | Technology student / IT professional / management-game player / no programming knowledge |
| Date and duration | `YYYY-MM-DD`, `__:__`–`__:__` |
| Build, operating system, and hardware | |
| Consent and recording | Consent: yes/no. Screen or audio recording: yes/no/not applicable. |
| Seed and automation | Seed: `_____`. Script: `tools/qa/run_p52_sessions.sh`. |
| Objective visible within 10 minutes | Yes/no. Time to first objective: `__ min __ sec`. |
| Objective explained back without help | Yes/no/not measured. Verbatim response: |
| Help level | `0` none, `1` neutral prompt, `2` directed hint, `3` direct intervention |
| Observed actions and direct quotes | |
| Interpretation | |

Score the eight GDD tasks below. Criterion 1 includes the added objective-comprehension check in the first 10 minutes. A human can pass that check only by explaining the displayed objective without help.

| Criterion | Outcome | Time | Errors | Help | Observation | Interpretation |
|---|---|---:|---|---:|---|---|
| 1. First contract, progress versus quality, and objective comprehension in the first 10 minutes | | | | | | |
| 2. Ten timing attempts | | | | | | |
| 3. Phone, purchase, and sleep | | | | | | |
| 4. Explore the street and identify key places | | | | | | |
| 5. Negotiate, collect payment, and reinvest | | | | | | |
| 6. Notice employee behavior when supervised and unsupervised | | | | | | |
| 7. Complete the first meeting without technical knowledge | | | | | | |
| 8. Interpret the ending | | | | | | |

## Automated sessions

Each run uses the same scripted input sequence with a distinct Godot seed and isolated `XDG_DATA_HOME`. The session screenshots are evidence of visible UI states. They do not establish that a player understood the objective or liked the experience.

| Session | Seed | Objective visible by 10 minutes | Objective comprehension | Criteria 1–8 | Evidence |
|---|---:|---|---|---|---|
| A1 | 5201 | Yes, by game clock `1:10` | Not measurable by automation | 1 partial; 3 partial; 2, 4–8 not run | `/tmp/p52a/sessions-five/session-1/` |
| A2 | 5202 | Yes, by game clock `1:10` | Not measurable by automation | 1 partial; 3 partial; 2, 4–8 not run | `/tmp/p52a/sessions-five/session-2/` |
| A3 | 5203 | Yes, by game clock `1:10` | Not measurable by automation | 1 partial; 3 partial; 2, 4–8 not run | `/tmp/p52a/sessions-five/session-3/` |
| A4 | 5204 | Yes, by game clock `1:10` | Not measurable by automation | 1 partial; 3 partial; 2, 4–8 not run | `/tmp/p52a/sessions-five/session-4/` |
| A5 | 5205 | Yes, by game clock `1:10` | Not measurable by automation | 1 partial; 3 partial; 2, 4–8 not run | `/tmp/p52a/sessions-five/session-5/` |

Each verified session showed the mission objective at game clock `1:10`, the initial balance of `−80 lucas`, and the single starting phone in the inventory. The phone home screen opened in all five runs. The first contract was not reached in any run; there is no screenshot for that checkpoint.

### Report template

| Criterion | Target | Automated evidence | Human result |
|---|---|---|---|
| 1. First contract, progress versus quality, and objective comprehension in 10 minutes | At least 4 of 5 complete the contract and distinguish progress from quality; record whether they explain the first objective without help in 10 minutes. | | |
| 2. Ten timing attempts | Zero reproducible registration errors. | | |
| 3. Phone, purchase, and sleep | At least 4 of 5 complete with help level 0 or 1. | | |
| 4. Street and key places | At least 4 of 5 identify the key spaces. | | |
| 5. Negotiation and reinvestment | Median continuation-motivation score of at least 4. | | |
| 6. Employee behavior | At least 4 of 5 describe the behavior change without explanation. | | |
| 7. First meeting without technical knowledge | The participant without programming knowledge completes it. | | |
| 8. Ending | The participant identifies technological dependence and fragile effort. | | |

### Automated criterion scores

| Criterion | Automated result | Evidence and limit |
|---|---|---|
| 1. First contract, progress versus quality, and objective comprehension in the first 10 minutes | Partial in 5/5; no comprehension result | The first objective is visible by game clock `1:10`. No first contract was reached, and automation cannot explain the objective back. |
| 2. Ten timing attempts | Not run | No timing sequence was attempted. |
| 3. Phone, purchase, and sleep | Partial in 5/5 | Each run opened the starting phone; purchase and sleep were not attempted. |
| 4. Street and key places | Not run | The player did not explore the street. |
| 5. Negotiation and reinvestment | Not run | No negotiation, payment, or reinvestment was attempted. |
| 6. Employee behavior | Not run | No employee was reached. |
| 7. First meeting without technical knowledge | Not run | No meeting was reached; this requires a human participant. |
| 8. Ending | Not run | The ending was not reached; interpretation requires a human response. |

## Findings

- All five seeded fresh-profile runs show the first mission objective, initial `−80 lucas` balance, and a single starting phone in the inventory. Each run opened the phone home screen.
- The automated player cannot answer whether it understands the objective. Criterion 1 is partial, not a comprehension pass. Criterion 3 is partial because phone use ran but purchase and sleep did not.
- The scripted runs stop before the first contract is reached. The requested first-contract checkpoint has no screenshot; criteria 1 through 8 are not complete usability results.
- A separate exploratory probe created a LinkedOut profile and opened Crews (`/tmp/p52a/contract-probe-final/session-1/09-crews-contracts.png`), which showed zero stations and zero candidates. It did not reach the first contract; this is not scored as contract evidence.
- The export logs a repeated null-mesh renderer error during fresh-session startup. Issue [#486](https://github.com/Cruz1122/vibeliving/issues/486) tracks it.
- Recruit five people outside the team and observe them on the candidate Windows or Linux build before using this report as a human usability result.
