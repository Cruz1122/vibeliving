# Domain and rules (R2)

Create feature folders such as `gameplay/<module>/` only when an approved task requires them.

Each module owns its state, rules, and unit tests. Expose only what composition and presentation need to consume results without knowing implementation details. Do not edit scenes in `world/` or `presentation/`.
