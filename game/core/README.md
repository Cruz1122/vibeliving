# Shared infrastructure (R1)

Add a module here only when two or more real modules need a stable shared mechanism.

Do not create a `GameManager`, `EventBus`, service container, or generic classes preemptively. Document a real need in an ADR and define an interface before adding one.

## Modules

| Folder | Contract | Purpose |
|---|---|---|
| `clock/` | [`core_clock.md`](../../docs/contracts/core_clock.md) | `GameClock`, the single source of game time. R1 composes one instance in `game/app/`. It is not an autoload. |
| `save/` | [`core_save.md`](../../docs/contracts/core_save.md) | `SaveService`, the single save file. Every module with state registers as a provider. R1 composes one instance in `game/app/`. It is not an autoload. |
