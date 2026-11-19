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
| `get_bar_capacity(bar_id: StringName) -> float` | `float` in `[0.0, 1.0]` | Unknown id warns and returns the neutral capacity `1.0`. |
| `get_attribute_value(attribute_id: StringName) -> float` | `float` in `[0.0, 1.0]` | Unknown id: warns and returns `0.0`. |
| `set_bar_value(bar_id: StringName, value: float) -> bool` | `true` unless the id/value is invalid or the call is reentrant | Finite values clamp to `[0.0, capacity]`; out-of-range values warn. |
| `adjust_bar_value(bar_id: StringName, delta: float) -> bool` | `true` unless the id/delta is invalid or the call is reentrant | Clamps the resulting value; avoids read-modify-write in consumers. |
| `set_attribute_value(attribute_id: StringName, value: float) -> bool` | `true` unless the id/value is invalid or the call is reentrant | Finite values clamp to `[0.0, 1.0]`; out-of-range values warn. |

Canonical ids are exported as `BAR_IDS` and `ATTRIBUTE_IDS` and must stay identical to the
HUD contract (`presentation_hud.md`).

## Signals

| Signal | Payload | Meaning |
|---|---|---|
| `value_changed(category, id, new_value, affected_bar_id, affected_bar_value, affected_bar_capacity)` | Six typed fields as defined in `docs/contracts/gameplay_vitals.md`. | `bar` and `attribute` changes are implemented. The `vice` category waits for approved vice data. |

Signals are emitted synchronously only after state changes, and only when the stored
value actually changes. Attribute events use `&""`, `-1.0`, `-1.0` as the sentinels for
the affected-bar fields. Synchronous mutations attempted from a signal handler are
rejected with a warning; defer dependent mutations instead.

## Invariants

1. Every stored value stays within `[0.0, 1.0]`.
2. `0.0 <= bar_value <= bar_capacity <= 1.0`.
3. Non-finite input (`NaN`, positive infinity, negative infinity) is rejected without
   modifying state.
4. Finite out-of-range values are clamped with a warning.
5. Synchronous reentrant mutations from a `value_changed` callback are rejected.
6. Instances are independent: no static mutable state.
7. No references to `res://game/presentation/` or `res://game/world/`.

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
