# Module contract: <name>

- Status: **proposed | approved | deprecated**
- Implementation owner: **R?**
- Known consumers: **[who]**
- Technical approval: **R1 + owner + consumers**
- Design reference: **`docs/design/...` / game concept**

## Single responsibility

What behavior does this module own, and what is out of scope?

## Inputs

Type, name, owner, and whether each input is optional.

## Outputs, events, and signals

Name, types, emission conditions, ordering guarantees, and possible errors.

## Invariants

What must always be true? Who owns the state?

## Allowed dependencies

List them explicitly. Internal SceneTree paths from other modules are prohibited.

## Lifecycle

Creation, configuration/injection, use, release, and reset.

## Errors and failures

What happens with invalid input? How should consumers respond?

## Acceptance tests

- [ ] Normal case.
- [ ] Edge case.
- [ ] Module can be reused without the main scene.
- [ ] Compatible with current consumers.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
