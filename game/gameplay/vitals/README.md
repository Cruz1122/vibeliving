# Vitals (R2)

Authoritative well-being state for a single worker. Implements the `gameplay_vitals`
contract ([#35](https://github.com/Cruz1122/vibeliving/issues/35)) and its module
([#36](https://github.com/Cruz1122/vibeliving/issues/36)).

One `VitalsState` instance represents exactly one worker. There is no autoload, singleton
or shared state. Balance values, rates and vice penalties are injected by the caller;
nothing in this module hardcodes them.

## Public API

| Method | Returns | Notes |
|---|---|---|
| `get_bar_value(bar_id: StringName) -> float` | `float` in `[0.0, 1.0]` | Unknown id: warns and returns `0.0`. |
| `get_bar_capacity(bar_id: StringName) -> float` | `float` in `[0.0, 1.0]` | Base capacity is `1.0` until an approved vice penalty reduces it. |
| `get_attribute_value(attribute_id: StringName) -> float` | `float` in `[0.0, 1.0]` | Unknown id: warns and returns `0.0`. |
| `set_bar_value(bar_id: StringName, value: float) -> bool` | `true` unless the id is unknown or the value is NaN | Clamped to `[0.0, capacity]`. |
| `adjust_bar_value(bar_id: StringName, delta: float) -> bool` | `true` unless the id is unknown or the delta is NaN | Clamped to `[0.0, capacity]`; avoids read-modify-write in consumers. |
| `set_attribute_value(attribute_id: StringName, value: float) -> bool` | `true` unless the id is unknown or the value is NaN | Clamped to `[0.0, 1.0]`. |

Canonical ids are exported as `BAR_IDS` and `ATTRIBUTE_IDS` and must stay identical to the
HUD contract (`presentation_hud.md`).

## Signals

| Signal | Payload | Consumer |
|---|---|---|
| `bar_changed(bar_id: StringName, new_value: float)` | New clamped bar value. | `AppRoot.bind_vitals_to_hud` (#78). |
| `attribute_changed(attribute_id: StringName, new_value: float)` | New clamped attribute value. | None yet. |

Signals are emitted only when the stored value actually changes. Bar changes do not emit
`attribute_changed`, and vice versa.

## Invariants

1. Every stored value stays within `[0.0, 1.0]`.
2. `0.0 <= bar_value <= bar_capacity <= 1.0`.
3. NaN input is rejected without modifying state.
4. Instances are independent: no static mutable state.
5. No references to `res://game/presentation/` or `res://game/world/`.

## Pending

- Vice catalog, severities, per-bar mapping and penalties: blocked on R5 data (#41, #42, #56).
- Initial values from a typed `VitalsConfig` in `game/core/schemas/` (R1) and `.tres` data in
  `game/content/` (R5). Until then, callers initialize the state through the setters.
- Capacity display in the HUD: pending R4 contract update.

## Tests

```bash
godot --headless --path . -s res://game/gameplay/vitals/tests/test_vitals_state.gd
```

Unit tests are not executed by CI; the command above must stay green locally before opening
a PR.
