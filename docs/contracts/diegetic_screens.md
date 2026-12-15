# Module contract: diegetic_screens

- Status: **superseded** (T-535, GDD-D5, 2026-12-14). The live `SubViewport` provider described below was never built. The employees' monitors show a static dashboard texture per tool level, painted once, with the project progress bar drawn by a shader parameter. No viewport renders per frame, which keeps the screens inside the performance target. The code is `game/app/session/office_laptop_display.gd` (display), `office_screen_textures.gd` (one texture per level) and `office_screen.gdshader` (progress bar), covered by `game/app/session/tests/test_office_laptop_display.gd`. The rest of this document is kept as design history and is no longer a contract: do not build a provider from it.
- Implementation owners: **R4 (`@GuzGuz0208`) — `game/presentation/diegetic/` (screen texture provider); R3 (`@juanDiegoR63`, temporarily `@Cruz1122`) — `game/world/` (monitor props that show a texture)**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (creates the providers, injects textures into props, forwards state)**
- Technical approval: **R1 (`@Cruz1122`) + R3 (`@juanDiegoR63`) + R4 (`@GuzGuz0208`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("diegetic computer and phone interfaces"; office gag: employees' "monitors show the same cluttered app"; tools "change the app interface, but not the app's essential content")**
- Issue: [#20](https://github.com/Cruz1122/vibeliving/issues/20) (`R4-16`). Related: [`presentation_computer.md`](presentation_computer.md) (#12 / #17), [`world_interaction.md`](world_interaction.md) (#32), #53 (R3 interactive props).

## What replaced this contract

| Item | Superseded design (this document) | Shipped design (T-535) |
|---|---|---|
| Source of the image | `diegetic_screen.tscn` renders the app in a `SubViewport` every 0.5 s | One `ImageTexture` per tool level, painted once from `tool_styles.gd` |
| Progress | `set_progress(value)` re-renders the app | `progress` shader parameter on the glass, changed only when the value changes |
| Where it shows | `set_screen_texture(texture)` on a monitor prop | A `ShaderMaterial` set as the surface override of "Vidrio frontal" of every computer product, only while an employee works |
| Tool level | `set_tool_level(level)` changes the chrome | The texture of that level; the contingency tier shows the level I look |
| Cost | A viewport redraw per provider | No viewport and no per-frame work |

## Single responsibility

R4 delivers **ready-to-show screen textures** (the computer app rendered in a `SubViewport`) and R3's 3D monitors **display a texture without knowing what is inside it**. R1 connects both. Nothing in this contract is interactive in 3D.

**Out of scope:**
- The interactive computer and phone UIs: when the player uses a device, R1 shows the full 2D overlay (`computer_screen.tscn`, `phone.tscn`), not the texture.
- Monitor meshes, materials, lighting and placement (R3).
- What the screen state means (R2): progress and tool level arrive through R1, exactly as for the overlay.

## Why R1 injects the texture

`tools/validate_structure.py` forbids `game/world/` from referencing `res://game/presentation/` and vice versa. So neither R3 nor R4 loads the other's scenes: R1 instantiates the R4 provider in the composition root and passes its `Texture2D` to the R3 prop through a plain method.

```text
R2 state ──> R1 (game/app) ──set_tool_level / set_progress──> R4 DiegeticScreen (SubViewport)
                     │                                              │
                     └──── prop.set_screen_texture(provider.get_screen_texture()) ◄──┘
                                          ▼
                                R3 monitor prop (material)
```

## Inputs

### R4 provider scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/diegetic/diegetic_screen.tscn` |
| Root node type | `Node` that owns a `SubViewport` (it is never a `Control` in the 3D world). |
| Content | `&"computer"`: the "Torre de control" app (same content as `computer_screen.tscn`, without the assistant panel input and with simulated clutter). `&"phone"` is reserved for later (employees' hidden phones). |
| Dependencies required to open | None. Opens standalone and renders a valid texture. |

### R4 provider public methods

| Method signature | Caller | Description |
|---|---|---|
| `get_screen_texture() -> Texture2D` | R1 | The `ViewportTexture` to give to R3. Valid as soon as the provider is in the tree; the same object for the provider's whole life. |
| `set_tool_level(level: int) -> void` | R1 (from R2) | Same meaning as in `presentation_computer.md` (0-3, clamped). Changes only the chrome. |
| `set_progress(value: float) -> void` | R1 (from R2) | Same meaning as in `presentation_computer.md` (0.0-1.0). |
| `set_clutter(amount: float) -> void` | R1 (optional) | 0.0-1.0, purely visual: extra windows and pop-ups for the "increasingly cluttered interfaces" gag. `# PROVISIONAL (R5: clutter)` |
| `set_refresh_interval(seconds: float) -> void` | R1 (optional) | How often the texture is re-rendered. `0` = every frame. |

### Texture interface (what R3 receives)

| Property | Value | Status |
|---|---|---|
| Type | `Texture2D` (`ViewportTexture`), sRGB, no mipmaps | Fixed |
| Logical content size | 1600 × 1000 (the computer screen) | Same as `presentation_computer.md` |
| Rendered size | **800 × 500 px** (content scaled down with `size_2d_override`) | `# PROVISIONAL (R5/R3: texture resolution)` |
| Aspect ratio | **16:10**; R3 maps UV `(0,0)-(1,1)` to the visible screen area | Fixed |
| Refresh | every **0.5 s** for ambient monitors; every frame only if R1 asks | `# PROVISIONAL (R3: performance)` |
| Transparency | None (opaque) | Fixed |

### R3 monitor prop method

| Method signature | Caller | Description |
|---|---|---|
| `set_screen_texture(texture: Texture2D) -> void` | R1 | Shows `texture` on the prop's screen surface (albedo and emission). `null` returns to the "screen off" look. R3 chooses the material, emission energy and surface. |

R3 props also keep their `WorldInteractable` (`world_interaction.md`) when they are interactive (the player's computer). The texture never receives input.

## Interactive vs ambient (explicit agreement)

| Screen | Interactive? | What is shown in 3D | What happens on interaction |
|---|---|---|---|
| Player's computer (apartment, office desk) | **Yes, via 2D overlay only** | Diegetic texture of the same app | R1 shows `computer_screen.tscn` as a 2D overlay and routes input there. The texture may keep updating behind it. |
| Employees' monitors (office) | **No** (ambient) | One shared texture, same cluttered app (GCD gag) | Nothing. Their `WorldInteractable`, if any, belongs to other interactions (for example, catching an employee). |
| Phone | **Yes, via 2D overlay only** | No texture yet (`&"phone"` reserved) | R1 shows `phone.tscn` as a 2D overlay. |
| Projection in team meetings (sawing minigame) | **No** (ambient) | The same computer texture | Covered by `presentation_sawing.md` (#23). |

Rules:
1. **No input is forwarded into a diegetic `SubViewport`.** Interaction always goes through the 2D overlay.
2. One provider may feed **many** monitors (same `Texture2D`). The office uses a single shared provider by default.
3. The texture content is the same at every tool level; only the chrome and clutter change (GCD).

## Placeable TVs and monitors

Ntronix TVs and monitors use a separate `waste_display` world target. A tap of the interact binding (E by default) cycles the aimed screen through Dashboard IA, Token Quota Protected, D2, and off. Each placed screen starts off and keeps its own selection until removed or reloaded. Holding interact still stores the furniture. The `assign_waste_display` binding (T by default) links the screen to the WasteStation, which temporarily replaces the wallpaper and restores it on exit. Computer workstations keep their existing interaction.

## Outputs, events, and signals

**None.** Diegetic screens emit no intents. All intents come from the 2D overlays (`presentation_computer.md`, `presentation_phone.md`).

## Invariants

1. R3 never references `res://game/presentation/`, and R4 never references `res://game/world/`. Only R1 holds both.
2. `get_screen_texture()` returns the same object for the provider's whole life, so R3 can keep it in its material.
3. A provider renders a valid texture with no state (tool level `0`, progress `0.0`).
4. No autoloads, no `/root/...` paths.

## Allowed dependencies

- R4 provider: `res://game/presentation/...` and Godot built-ins.
- R3 prop: `res://game/world/...`, `res://game/core/...` and Godot built-ins.
- R1: both, in `game/app/` only.

## Lifecycle

1. **Creation:** R1 instantiates one `diegetic_screen.tscn` per distinct content (for example: player computer, shared office monitors) and adds it to the tree (anywhere under the composition root; the `SubViewport` must be in the tree to render).
2. **Injection:** R1 calls `prop.set_screen_texture(provider.get_screen_texture())` for each monitor.
3. **Use:** R1 forwards the same state it sends to the overlay (`set_tool_level`, `set_progress`).
4. **Release:** before freeing a provider, R1 calls `prop.set_screen_texture(null)` on its monitors, then frees the provider.
5. **Reset:** a new game recreates the providers.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| `set_screen_texture(null)` | Prop shows the screen-off look. | None. |
| Provider freed while a prop still uses its texture | Undefined image (black). | R1 must follow lifecycle step 4. |
| Provider not in the tree | Texture exists but does not update. | R1 adds it to the tree. |
| Invalid `level` / NaN `value` | Same as `presentation_computer.md` (clamp / ignore with warning). | Fix the source. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Texture resolution | R3 / R5 | 800 × 500 px. `# PROVISIONAL` |
| Ambient refresh interval | R3 | 0.5 s. `# PROVISIONAL` |
| Clutter amount per stage/tool | R5 | Off (0.0) until defined. `# PROVISIONAL (R5: clutter)` |
| Emission energy and screen-off look | R3 | R3's choice. |
| Phone texture for employees' hidden phones | R3 / R5 | Not in this version (`&"phone"` reserved). |

## Acceptance tests

- [ ] **Normal case:** R1 creates a provider, injects its texture into a test monitor (R3) and sees the "Torre de control" app on the mesh; `set_tool_level(3)` changes the chrome on the mesh.
- [ ] **Edge case:** `set_screen_texture(null)` shows the screen-off look; one provider shared by three monitors updates all three.
- [ ] **Module can be reused without the main scene:** `diegetic_screen.tscn` opens with `--headless --quit-after 60`; R3's monitor prop opens with a placeholder texture.
- [ ] **Compatible with current consumers:** no `res://game/presentation/` reference in `game/world/` and vice versa (`validate_structure.py` green).

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Composition: creates providers and injects textures | Pending PR review |
| R3 (World) | `@juanDiegoR63` (temporarily `@Cruz1122`) | Implements `set_screen_texture` on monitor props | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Validates interactive vs ambient and provisional values | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author; implements `diegetic_screen.tscn` | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-17 | Initial proposal (#20). | _this PR_ | Pending R1, R3, R5 |
| 2026-12-14 | Superseded by static per-level dashboard textures with a shader progress bar (T-535, GDD-D5). | _fast-lane G5_ | Pending coordinator review |
