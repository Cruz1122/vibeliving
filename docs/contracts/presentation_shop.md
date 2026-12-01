# Module contract: presentation_shop

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/shop/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (#112). State sources, always through R1: R2 (`@joseDanielRestrepoOrozco`) balance (#115) and assets; R5 (`@altamayo02`) catalog data (#146).**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **GDD 1.1.0, table 30 (Compra / venta), pages 15-16, 24, 35, 41-42; WLD-017, WLD-018, ECO-006, ECO-009, CTL-010**
- Issue: [#137](https://github.com/Cruz1122/vibeliving/issues/137) (`R4-29`)

## Single responsibility

One screen for every shop (D2, Ntronix). It **displays** the catalog, the sellable assets and the balance it receives, asks the player to confirm, and **emits intents**.

**Out of scope:**
- Prices, stages, resale fraction and catalog (R5 data). The resale price arrives already computed.
- Deciding whether a purchase or sale is valid, changing the balance or the inventory (R2).
- Opening from the seller, hiding the screen, mouse mode, `FpsController.input_enabled`, pausing (R1). The screen never touches the clock or `get_tree().paused`: game time keeps running while it is open.
- Tienda de barrio (#168), carts with several units.

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/shop/shop.tscn` |
| Root node type | `Control` (full-rect anchors), mounted by R1 in `PresentationMount`. It covers the screen with a blurred backdrop and blocks the mouse: mount the HUD above it so the bars stay readable. |
| Dependencies required to open | None. Opens standalone with an empty list. |

### Public methods (root node)

Methods may be called before the node is in the tree; the state is shown on `_ready`. None of them emits a signal.

| Method signature | Caller | Description |
|---|---|---|
| `configure_shop(shop_id: StringName, shop_name: String, accepts_sales: bool) -> void` | R1 | Turns the screen into that shop. Clears products, assets, notice and confirmation, and goes to the buy tab. `accepts_sales` shows the buy/sell tabs. Call it before `set_products` / `set_assets`. |
| `set_products(products: Array[Dictionary]) -> void` | R1 (from R5 + R2 stage) | Replaces the catalog, in the received order. |
| `set_assets(assets: Array[Dictionary]) -> void` | R1 (from R2) | Replaces the player's sellable assets. |
| `set_balance(balance: int) -> void` | R1 (from R2 `balance_changed`) | Shows the balance; a negative one is shown with its sign. |
| `show_purchase_result(item_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Short notice with the answer. It changes nothing else. |
| `show_sale_result(asset_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Same for a sale. Valid before or after `set_assets` removes the asset. |
| `select_tab(tab: StringName) -> void` | R1 (optional) | `&"buy"` or `&"sell"`. |
| `set_reduce_motion(enabled: bool) -> void` | R1 | Turns off the animations of the screen. |
| `get_shop_id()`, `get_selected_tab()`, `get_item_ids()`, `get_asset_ids()`, `get_item_row(id)`, `get_asset_row(id)`, `get_notice()`, `is_notice_error()`, `is_confirm_open()` | Tests, diagnostics | What is shown. |

### Product fields (names of `ShopItemData`, #146)

| Field | Type | Required | Meaning |
|---|---|---|---|
| `id` | `StringName` | Yes | Unique in the list. |
| `display_name` | `String` | Yes | |
| `price` | `int` ≥ 0 | Yes | Lucas. |
| `locked` | `bool` | Yes | Computed by R1/R2 from `min_stage` and the current stage. **Missing = locked**, with a warning. |
| `min_stage` | `StringName` | No | `&"freelancer"`, `&"startup"`, `&"enterprise"`. Only builds the lock text. |
| `lock_reason` | `String` | No | Replaces the lock text. |
| `effect` | `String` | No | Effect text. Without it, `description` is shown. |
| `description` | `String` | No | |
| `level` | `int` | No | Shown as "Nivel N". |

`ShopItemData` has no `locked`, `effect` or `level`: R1 adds `locked` when it converts the resource. Other fields are ignored.

### Asset fields

| Field | Type | Required | Meaning |
|---|---|---|---|
| `asset_id` | `StringName` | Yes | One owned instance, unique in the list. |
| `display_name` | `String` | Yes | |
| `resale_price` | `int` ≥ 0 | Yes | What the player receives, already computed. |
| `effect`, `description`, `level` | | No | As in products. |

### Rejection reasons

| `reason` | Notice |
|---|---|
| `&"insufficient_balance"` | "Saldo insuficiente para {nombre}." |
| `&"stage_locked"` | "{nombre} aún no está disponible en tu etapa." |
| anything else | "No se pudo comprar {nombre}." / "No se pudo vender {nombre}." |

## Outputs, events, and signals

| Signal | Emission condition |
|---|---|
| `purchase_requested(item_id: StringName)` | The player pressed "Comprar" **and confirmed**. Once per confirmation. Never for a locked product. It is emitted even when the balance looks too low: R2 rejects it. |
| `sale_requested(asset_id: StringName)` | The player pressed "Vender" and confirmed. Once per confirmation. |
| `close_requested()` | "Cerrar" or Esc (`ui_cancel`, `ui_back` or `pause`) with no confirmation open. R1 hides the scene. |

Ordering: the confirmation is closed before the signal is emitted, so R1 may answer synchronously inside the handler.

**Esc.** While visible, the screen consumes the press in `_input` and marks it as handled, so no `_unhandled_input`, `_shortcut_input` or `_unhandled_key_input` pause handler receives it. With a confirmation open, Esc only cancels the confirmation. A pause handler must not poll `Input.is_action_just_pressed(&"pause")`, which no screen can block.

## Invariants

1. The view never changes balance, catalog or assets; what is shown changes only through its methods.
2. No prices, products or shop names live in the scene or its scripts.
3. A locked product cannot emit, by mouse or keyboard, but it can be focused to be read.
4. Locks and notices carry text and an icon, never color alone.
5. No autoloads, no `/root/...` paths.

## Allowed dependencies

`res://game/presentation/...` (theme, menu button, font and blur shader) and Godot built-ins.

## Lifecycle

1. **Creation:** R1 instantiates `shop.tscn` once, hidden.
2. **Use:** `configure_shop` → `set_products` → `set_assets` → `set_balance` → `show()`. On each intent: R2 decides → R1 refreshes the state → `show_*_result`.
3. **Release:** hide on `close_requested`. Hiding cancels an open confirmation; showing focuses the first entry.
4. **Reset:** `configure_shop` again.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| Entry without id, repeated id, or price that is not an `int` ≥ 0 | Warning; that entry is skipped. | Fix the data. |
| Product without `locked` | Warning; shown locked. | Add `locked`. |
| Entry leaves the list or changes (price, lock) while being confirmed | The confirmation closes. Nothing is emitted. | None. |
| Result for an unknown id | Notice without a name. | None. |
| Result never arrives | Nothing changes on screen; the player can retry or close. | R2 applies each request once. |
| Unknown tab, or `&"sell"` in a shop without sales | Ignored (warning if unknown). | None. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Effect text of each product (#146 has only `description`) | R5 | Shows `description`. `# PROVISIONAL (R5)` |
| Selling also asks for confirmation (the GDD requires it only for purchases) | R5 | Yes. `# PROVISIONAL (R5)` |
| More rejection reasons (for example, full inventory) | R2 | Generic notice. |

## Acceptance tests

- [x] **Normal case:** buying and selling emit the intents after the confirmation (`test_shop.gd`).
- [x] **Edge case:** locked product, insufficient balance, negative balance, invalid data, Esc without pausing (`test_shop.gd`).
- [x] **Module can be reused without the main scene:** `shop.tscn` and `shop_playground.tscn` open alone.
- [ ] **Compatible with current consumers:** R1 wires it in #112 with the data of #146 and the economy of #115.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-01 | Initial proposal (#137). | _this PR_ | Pending R1, R2, R5 |
