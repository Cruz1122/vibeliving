# State modifiers

This file is the single table of what each item, event and wellbeing state does
to the bars, to vibecoding and to El Aserrador. It records the product decision
of 2026-12-08. Where it differs from an earlier resolution, this file wins and
the earlier entry links here: OQ-18 (stress zone, extended), OQ-26 (buff values),
OQ-27 (dopamine, kept and extended), OQ-28 (psychosis trigger) and OQ-30
(consumable deltas, added).

Bars use the GDD 0-100 scale here. Code stores them normalized to `[0.0, 1.0]`,
so `+10` is `0.10`. Every value is provisional balance data.

## 1. Instant and timed effects of actions

| Action | Dopamine | Stress | Sleep | Rumination | Timed effect |
|---|---|---|---|---|---|
| Vaper level 1 / 2 / 3 | +15 / +25 / +40 | -3 / -5 / -8 | | | |
| Papas (one use, 5 bites) | +30 | -30 | | | Work x1.25 for 2 game hours |
| Speedmin (one can, 5 sips of 0.5 s) | +30 | -8 | -35 | | Work x1.50 for 2 game hours, then stress +10 |
| ScrollTok, per 30 real seconds | +15 x phone factor | -4 per game hour (leisure) | | | Clock x1 to x2.5 |
| WasteStation, per 30 real seconds | +20 | -4 per game hour (leisure) | | | Clock x4 |
| Shower | | -5 | | to 100 (a full bar is the buff) | |
| Sleep | | -30 | -10 per hour slept | | Resets resistance, ends the buff |
| Crews notification banner | | +10 | | | Not applied while the phone is muted |
| Contract deadline warning | | +20 | | | Once per contract per warning |
| Vibecoding streak of 5 hits | +6 | | | | |
| Vibecoding miss | | +2 | | | Quality -0.5 |
| Meeting result perfect / failed | +5 / | / +5 | | | |
| Event start: AI outage / requirements change / connectivity | | +5 / +5 / +3 | | | |

Dopamine resistance (OQ-29) applies to vapers, ScrollTok and the WasteStation.
Only one consumable is active at a time; a new one replaces the active one, and
a replaced Speedmin skips its end stress. Opening the phone, or any app other
than ScrollTok, changes no bar.

## 2. Effects of states

The thresholds are inclusive (`>=`). Several rows apply at once and multiply.

| State | Vibecoding | El Aserrador seconds per phrase (base 8) |
|---|---|---|
| Dopamine >= 75 | Work per hit x1.20 | +0.5 |
| Dopamine < 25 | | -1 |
| Stress >= 70 | Zone x0.85 | |
| Stress >= 90 | Zone x0.70 (replaces x0.85) | -1 |
| Sleep >= 70 | Zone x0.90 | |
| Sleep >= 90 | Zone x0.85 (replaces x0.90) | -1 |
| Psychosis: sleep >= 90 **and** stress >= 90 | Zone as above, plus a decoy zone that flickers on the bar and counts as a miss | -2 (replaces the sleep -1) |
| Rumination buff (bar full; 30 real seconds, then the bar empties) | Work per hit x2.0, the zone fills the whole bar from the middle (every press hits, no decoy), sweep 30 % slower | +3 |

A phrase never lasts less than 3 seconds. The normal zone floor stays at 8 % of
the bar.

## 3. Composition

```
work per hit  = hit_work_units x tool x equipment x work_capacity x consumable x buff x dopamine
zone          = max(max(ramp_zone, min_zone_ratio) x tool_zone x stress x sleep, 0.05)
zone in buff  = 1.0 (whole bar, centered)
sweep seconds = ramp_sweep (x1.3 during the buff)
phrase        = 8 + communication + dopamine + buff - stress - sleep_or_psychosis, at least 3
```

`ramp_zone` and `ramp_sweep` are the per-hit ramps of VibecodingSession.

Product decision BAL-D2 (2026-12-13) sets the shipped floors: the sweep ramp stops at 0.9 s and the zone ramp at 12 % of the bar (`min_crossing_seconds` and `min_zone_ratio` in `SessionContent.vibecoding_config()`). The stress and sleep factors multiply the ramped zone after its floor, so a player who has spent the ramp still feels stress (stress 0.95 at the floor gives 0.70 × the calm zone). The final zone never drops below 5 % of the bar. The introduction contract does not ramp: its sweep and zone stay at the base 2 s and 20 % for the whole contract (`flat_contract_ids`). Before this decision the product was floored at 0.08 and the ramp floors were 0.6 s and 8 %, which hid the wellbeing penalty at the floor.

## 4. Zone position

After every hit the zone moves to a new random center, so the player cannot keep
the same timing. The zone always fits fully inside the bar, and its new center is
at least 0.25 of the bar away from the previous one when the bar allows it. A miss
does not move the zone. The first zone of a session starts in the middle. During the buff the zone stays in the middle, and it shrinks back around the middle when the buff ends.

## 5. Visual states

| State | Screen |
|---|---|
| Sleep >= 70 / >= 90 | Drooping eyelids, darker blue vignette (existing, `presentation_hud.md`) |
| Psychosis | The eyelid effect stops. Hallucinations appear at the edge of the view: the woman, the child and the shadows of the WasteStation game Paso de Niebla. A figure fades when the player looks straight at it. Honors reduce motion. |
| Rumination buff | Short rise of saturation and brightness (existing). The timing bar and the progress bar take the look of the HUD rumination bar (same shader: violet liquid, waves and shine), and every hit flashes the timing bar white. Reduce motion stills the liquid and drops the flash. |

## 6. Out of scope

- The consumable cooldown fields (`cooldown_game_minutes`) stay unused.
- The four continuous attributes of `VitalsState` (`vibecoding`, `sawing`,
  `tunnel_focus`, `stamina`) keep no effect.
