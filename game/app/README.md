# Composition (R1)

`main.tscn` is the assembly point only. Game rules do not belong here.

- `WorldMount`: mount point for R3's 3D environments and entities.
- `PresentationMount`: mount point for R4's interfaces.
- R2 modules must not refer directly to internal paths in these two branches.
- R1 connects signals and injects dependencies published in module contracts.
- Do not add autoloads by default. Any exception requires an ADR.
