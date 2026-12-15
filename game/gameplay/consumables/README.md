# Consumables (R2)

Inventory and timed modifiers for the D2 consumables published in OQ-30
(Papas and Speedmin). Implements issue
[#158](https://github.com/Cruz1122/vibeliving/issues/158).

The module owns the unit counts and the single active modifier. It does not
draw the HUD, read input, charge money or advance the world clock. Composition
calls [method ConsumablesInventory.add] after a successful shop purchase and
drives time through [method ConsumablesInventory.advance_game_hours], so every
duration is deterministic and no rule reads OS time.

## Data sources

The catalog is injected as `Array[ShopItemData]`; only entries whose `category`
is `&"consumable"` are kept. Prices and ids therefore come from
`game/content/balance/shop/` (`d2_papas.tres`, `d2_speedmin.tres`), never from
literals in this module. `game/app/` already loads that directory for the shop
catalog.

Work, duration, the Speedmin end penalty and the instant bar deltas of each use
(`dopamine_delta`, `stress_delta`, `sleep_delta`, `rumination_delta`) come from
`ConsumableEffectData` in `game/content/balance/leisure/consumables/`. The
approved resources have no
zone multiplier, so an active effect leaves the zone at `1.0`. A constructor
override still replaces a whole entry by shop item id:

```gdscript
var inventory := ConsumablesInventory.new(shop_catalog, {
	&"papas": {
		"work_factor": 1.10,
		"zone_factor": 1.0,
		"duration_game_hours": 2.0,
		"stress_penalty_on_end": 0.0,
		"bar_deltas": {&"dopamine": 0.05, &"stress": -0.05},  # optional
	},
})
```

An override replaces the whole entry for that id. Invalid entries are dropped
with a warning, so the rest of the catalog keeps working.

## Public API

| Member | Returns | Notes |
|---|---|---|
| `_init(catalog: Array[ShopItemData], effect_overrides: Dictionary = {})` | new inventory | Keeps only `&"consumable"` entries. |
| `MAX_UNITS_PER_TYPE` | `9` | Stack limit for each consumable type. |
| `add(item_id: StringName, units: int = 1) -> int` | units actually stored | Caps the stack; `0` for an unknown item, a non-positive count or a full stack. |
| `get_count(item_id: StringName) -> int` | stored units | `0` when none. |
| `get_price(item_id: StringName) -> int` | price in lucas | Read from the injected `ShopItemData`; `0` for an unknown id. |
| `use(item_id: StringName) -> bool` | `true` when consumed | Requires at least one unit. Activates the effect and replaces any active one. |
| `get_portions(item_id: StringName) -> int` | bites or sips per unit | `ShopItemData.uses_per_unit` (papas 5, Speedmin 5 ticks of `hold_tick_seconds` 0.5); `1` for an unknown id. |
| `open_unit(item_id: StringName) -> bool` | `true` when a unit was taken | Takes one unit to drink or eat gradually and emits `item_used`; applies no effect. |
| `use_portion(item_id: StringName) -> bool` | `true` when applied; `false` when refused | One bite or sip: 1/N of the bar deltas, duration and end penalty. The first portion starts the effect, later ones extend it up to the full item, so N portions equal one `use`. While the same item's effect already has its full duration left the portion is refused: `false`, `portion_refused` is emitted and nothing is applied. The world (`SessionFlow`) calls this on every bite or sip, asking `is_effect_full` first so the portion stays in the packet. |
| `is_effect_full(item_id: StringName) -> bool` | the next portion would be refused | `true` only for the active item with its full duration left. |
| `advance_game_hours(hours: float) -> void` | | Advances game time. Rejects negative or non-finite values. |
| `is_effect_active() -> bool` | modifier running | |
| `get_active_item_id() -> StringName` | active id or `&""` | |
| `get_remaining_game_hours() -> float` | hours left | `0.0` with no active effect. |
| `get_work_factor() -> float` | hit-work multiplier | `1.0` with no effect; the active `ConsumableEffectData.work_multiplier` otherwise. |
| `get_work_multiplier() -> float` | alias of `get_work_factor()` | Matches the optional `attributes` collaborator of `VibecodingSession` (#117). |
| `get_zone_factor() -> float` | zone-width multiplier | `1.0`. The approved effects do not change it. |
| `BASE_WORK_FACTOR` / `BASE_ZONE_FACTOR` | `1.0` | Factors after an effect ends. |

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `item_used(item_id, remaining_units)` | Consumed id and units left. | Emitted once per successful `use`. |
| `effect_started(item_id, duration_game_hours)` | New id and full duration. | Emitted after the unit is consumed and the effect is active. |
| `effect_ended(item_id)` | The id that stopped. | Emitted on natural expiry and on replacement. |
| `bar_deltas_requested(deltas)` | `{bar_id: normalized delta}`, non-zero bars only. | Emitted once per successful `use`, after `effect_started`. R1 forwards each entry to `VitalsState.adjust_bar_value`. A load never emits it. |
| `portion_refused(item_id, reason)` | The item and `REFUSAL_EFFECT_FULL` (`&"effect_full"`). | Emitted when `use_portion` refuses a portion because the effect is already full. |
| `stress_penalty_requested(amount)` | Normalized stress delta. | Emitted when a naturally expired effect carries an end penalty; `0.10` means 10 points on the GDD 0-100 scale. R1 forwards it to `VitalsState.adjust_bar_value(&"stress", amount)`. |

## Rules

1. **Inventory.** Each type holds from 0 to `MAX_UNITS_PER_TYPE` (9) units.
   Types are independent; filling one never changes another.
2. **Use.** `use()` subtracts exactly one unit and activates the modifier. An
   empty stack or an unknown item returns `false` and changes nothing, including
   the active effect and its remaining time.
3. **One active effect.** A new consumable replaces the previous one. The card
   allows only one modifier at a time, so work and zone factors never stack.
4. **Papas.** `work_multiplier` and `duration_game_minutes` from
   `consumable_papas.tres` (1.25 for 120 game minutes). Each use: dopamine +30,
   stress -30 ([19_state_modifiers.md](../../../docs/design/requirements/19_state_modifiers.md)).
5. **Speedmin.** `work_multiplier` 1.50 for 120 game minutes, from
   `consumable_speedmin.tres`. Each can: dopamine +30, stress -8, sleep -35. When the effect reaches its duration it emits
   `stress_penalty_requested` with `end_stress_delta / 100` (0.10). Replacing
   it before the duration cancels the effect without that penalty.
6. **Expiry.** At the duration the effect ends, `effect_ended` fires and the
   base factors apply again. Advancing past the duration never charges twice.
7. **No food pressure.** The module has no purchase, hunger, daily charge or
   punishment rule. Advancing any number of days without buying or using food
   changes no unit, no factor and emits no stress.

## Integration with vibecoding (#117)

`VibecodingSession` multiplies each hit by the injected `attributes`
collaborator's `get_work_multiplier()`. This inventory exposes the same method,
so it can stand in for that collaborator (as the module test does). When
`ProtagonistAttributes` is also present, R1 multiplies both factors and passes
a combined collaborator.

For the zone, R1/R4 multiply `VibecodingSession.get_effective_zone_ratio()` by
`get_zone_factor()` and refresh it on `effect_started` / `effect_ended`. The
session itself is not modified by this card.

## Save section (#207)

`ConsumablesInventory` is a `SaveService` provider
(`docs/contracts/core_save.md`). `to_save()` returns
`{"units": Dictionary[StringName, int], "active_item": StringName,
"remaining_game_hours": float}`. The factors and the end penalty of the active
effect come back from the content data. `from_save()` neither starts nor ends an
effect, so a load never applies the Speedmin crash. It rejects, changing
nothing, other keys or types, an unknown item, a count outside 0..9, and a time
left outside the duration of the active item or with no active item.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/consumables/tests/test_consumables.gd
godot --headless --path . -s res://game/gameplay/consumables/tests/test_consumables_save.gd
```

Covers all acceptance bullets: prices read from the content resources, the
9-unit cap, use subtracting one unit and applying the modifier, a real
vibecoding hit after expiry using the base factor, replacement of the active
consumable, the Speedmin end stress and the instant bar deltas read from
`ConsumableEffectData`, ten days
without buying food causing no charge or punishment, invalid inputs, and
instance independence.

## Pending

- This module keeps its own stack of up to 9 units. `ShopInventory` separately
  counts owned instances and remaining uses (Papas has 5 uses per instance).
  Composition has to spend one of those stocks. Calling both `add()` and
  `ShopInventory.use_consumable()` for the same use would count it twice.
- Shop purchase wiring: composition calls `add()` after a successful purchase;
  the shop module does not know about this inventory yet.
