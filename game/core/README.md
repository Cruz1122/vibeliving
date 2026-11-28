# Shared infrastructure (R1)

Add a mechanism here only when two or more real modules need it and it has a published contract.

- `save/`: the single save file. Every module with state is a provider. Contract: [`docs/contracts/core_save.md`](../../docs/contracts/core_save.md).

Do not create a `GameManager`, `EventBus`, service container, or generic classes preemptively. Document a real need in an ADR and define an interface before adding one.
