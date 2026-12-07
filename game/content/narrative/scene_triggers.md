# Narrative scene triggers

This table specifies the behavior for [#154](https://github.com/Cruz1122/vibeliving/issues/154). Scene codes follow the [GDD 1.1.0 narrative requirements](../../../docs/design/requirements/11_narrative.md).

| Scene | Trigger | Completion |
| --- | --- | --- |
| S01 · Resignation | Start a new game. | Mark S01 as seen when the introduction ends and control returns in the house. |
| S02 · Profile and first commission | Open the phone for the first time after S01. | Record the LinkedOut profile submission as its own milestone. Complete S02 once the profile is submitted and the first Crews offer is received. |
| S03 · First dashboard | Accept the first commission. | Record the first delivery when the commission is delivered and its payment and client esteem changes are applied. |
| S04 · El Aserrador | Start the first meeting with a client, after sleeping the previous in-game day. | When the cinematic ends, mark S04 as seen and record El Aserrador as unlocked. |
| S05 · First negotiation | Start client negotiation after S04 ends, in the same meeting. | Complete the contextual tutorial step when the first negotiation resolves. A cancelled negotiation can resume at the next meeting. |
| S06 · Startup | Successfully pay 5,000 lucas at the Startup door. | The saved Startup promotion records the milestone. Enter the building and enable hiring and station placement. |
| S07 · The office that pretends | Enter a room with a distracted employee for the first time. | Record the first full reaction once per run. The first reaction has a spoken line. Normal returns to work continue during play. |
| S08 · Enterprise | Successfully pay 100,000 lucas at the Enterprise door. | The saved Enterprise promotion records the milestone and the game day the final countdown starts. |
| S09 · Normality | Complete the Enterprise promotion in S08. | Continue normal play for 14 in-game days. S09 is the interval of ordinary play and has no sequence to replay. |
| S10 · Admiria | Reach the game day 14 days after S08. | Complete the Admiria sequence and continue to S11. |
| S11 · D2 | Complete S10. | Mark the run as finished after the epilogue and credits. |

## S04 decision

S04 plays only at the start of the first client meeting. The player must have slept on the preceding in-game day. Sleep establishes that prerequisite. The meeting starts the cinematic before negotiation begins. This decision supersedes the original fixed day 3 proposal and is recorded in [NAR-007](../../../docs/design/requirements/11_narrative.md#nar-007-scene-s04-que-pase-el-aserrador) and [OQ-21](../../../docs/design/requirements/16_resolved_questions.md#oq-21-unlock-day-of-el-aserrador).

## Playback and save rules

- Block player control while a cinematic plays. Give control back when the sequence hands off to play.
- Persist completed scene IDs, tutorial progress, and the profile, first delivery, and El Aserrador unlock milestones with the run. Reuse saved progression for the Startup and Enterprise milestones.
- Restore the saved state before evaluating scene triggers. Completed scenes and completed tutorial steps stay completed on load. Trigger eligibility comes from the events in the table and saved milestones, independent of collectibles.
