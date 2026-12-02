# Module contract: presentation_shop

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/shop/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (#112). State sources, always through R1: R2 (`@joseDanielRestrepoOrozco`) balance (#115) and assets; R5 (`@altamayo02`) catalog data (#146). R3 (`@juanDiegoR63`) places the items on display in the world.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **GDD 1.1.0, table 30 (Compra / venta), pages 15-16, 24, 35, 41-42; WLD-017, WLD-018, ECO-006, ECO-009, CTL-010, CTL-011**
- Issue: [#137](https://github.com/Cruz1122/vibeliving/issues/137) (`R4-29`)

> **Team decision of 1/12: physical purchase.** In D2 and Ntronix the player walks to an item on display and buys it there, not from a catalog screen. R4 replaces the catalog screen with a small label next to the item and a yes/no confirmation; selling moves to a compact panel. **R5 records the change against table 30 of the GDD** (the table describes one "Compra / venta" screen with the catalog).

## Single responsibility

Two scenes for every shop (D2, Ntronix):

- `shop.tscn`: the **purchase label**. When the player gets close to an item, it shows a small floating label with name, price, level and the action "E · Comprar", or why the item cannot be bought. On E it shows a small yes/no confirmation and emits the purchase intent. It shows the answer as a short notice next to the label.
- `sell_panel.tscn`: the **sell panel**. Selling has no object in the world, so it is a compact panel with the player's sellable assets, opened by R1 from a counter or wherever it decides.

Both **display** what they receive and **emit intents**.

**Out of scope:**
- Prices, stages, resale fraction and catalog (R5 data). The resale price arrives already computed.
- Deciding whether a purchase can be paid or is valid, changing the balance or the inventory (R2). `affordable` and `locked` arrive computed.
- Detecting which item the player is close to, projecting its position to the screen, mouse mode, `FpsController.input_enabled`, opening the sell panel, pausing (R1). Placing the items in the world (R3). The scenes never touch the clock or `get_tree().paused`.
- Tienda de barrio (#168), carts with several units.

## Inputs

### Scenes

| Item | Purchase label | Sell panel |
|---|---|---|
| Public scene | `res://game/presentation/shop/shop.tscn` | `res://game/presentation/shop/sell_panel.tscn` |
| Root node type | `Control`, full-rect anchors, `mouse_filter = IGNORE`. Mount it in `PresentationMount` over the world; it never blocks the mouse except on the confirmation. | `Control`, full-rect anchors. It covers the screen with a blurred backdrop and blocks the mouse: mount the HUD above it so the bars stay readable. |
| Dependencies required to open | None. Opens standalone, empty. | None. Opens standalone with an empty list. |

Methods of both scenes may be called before the node is in the tree; the state is shown on `_ready`. No method emits a signal, except where the table says so.

### Purchase label (`shop.tscn`) — public methods

| Method signature | Caller | Description |
|---|---|---|
| `show_item_prompt(item_id: StringName, data: Dictionary, screen_position: Vector2) -> void` | R1, while `FpsController` has an item on display focused | Shows the label of that item next to `screen_position`, the point of the object on screen in the coordinates of the canvas the scene is drawn on (for example `Camera3D.unproject_position` of the top of the item). Call it every frame to follow the object: the same id and data only move it. Another id or other data repaint it. The label sits above the point with a small pointer, flips below near the top edge and is clamped inside the screen. |
| `hide_item_prompt() -> void` | R1, on `interactable_unfocused` | Hides the label. **An open confirmation stays open** (see Lifecycle). |
| `open_purchase_confirm() -> bool` | R1, on `interaction_triggered` for the focused item | Opens the yes/no confirmation ("¿Comprar {nombre} por {precio}?", Sí / No) in place of the label and gives Sí the focus. Returns `false` and changes nothing when there is no label, the scene is hidden, or the state is not `available` (the warning line of the label flashes). Returns `true` when it opened or one is already open: R1 may then call `set_input_enabled(false)` so the mouse can click. |
| `show_purchase_result(item_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Short notice next to the label (or where it was). It changes nothing else and goes away after `notice_seconds`. |
| `set_reduce_motion(enabled: bool) -> void` | R1 | Turns off the pop-in and button animations. |
| `get_prompt_item_id()`, `is_prompt_visible()`, `get_prompt_state()`, `get_action_text()`, `is_confirm_open()`, `get_confirm_item_id()`, `get_notice()`, `is_notice_error()` | Tests, diagnostics | What is shown. `get_prompt_state()` is `&"available"`, `&"locked"`, `&"insufficient_balance"` or empty. |

| Export | Default | Meaning |
|---|---|---|
| `interact_action` | `&"interact"` | Its first key is printed on the label ("E"). Follows a remap of the InputMap. |
| `prompt_gap`, `screen_margin` | `18`, `24` px | Layout. |
| `notice_seconds` | `3.0` | `# PROVISIONAL (R5: duración del aviso de compra)`. `0` keeps the notice. |

### Item data (`data` of `show_item_prompt`, names of `ShopItemData`, #146)

| Field | Type | Required | Meaning |
|---|---|---|---|
| `display_name` | `String` | No | Without it the id is shown. |
| `price` | `int` ≥ 0 | Yes | Lucas. Otherwise the label is hidden, with a warning. |
| `locked` | `bool` | Yes | Computed by R1/R2 from `min_stage` and the current stage. **Missing = locked**, with a warning. Shown with a padlock and "Disponible desde la etapa {etapa}"; no "E · Comprar". |
| `min_stage` | `StringName` | No | `&"freelancer"`, `&"startup"`, `&"enterprise"`. Only builds the lock text ("etapa si aplica" = only when locked). |
| `lock_reason` | `String` | No | Replaces the lock text. |
| `level` | `int` | No | Shown as "Nivel N". |
| `affordable` | `bool` | No | Computed by R2 (ECO-006). `false` shows a warning sign and "Saldo insuficiente" on the label, and E does not open the confirmation. **Missing = no warning**: the purchase goes on and R2 may still reject it. `locked` wins over it. |

Other fields are ignored. The label never compares price and balance.

### Sell panel (`sell_panel.tscn`) — public methods

| Method signature | Caller | Description |
|---|---|---|
| `configure_shop(shop_id: StringName, shop_name: String) -> void` | R1 | Says where the player sells (subtitle under "Vender"; empty hides it). Clears assets, notice and confirmation. |
| `set_assets(assets: Array[Dictionary]) -> void` | R1 (from R2) | Replaces the sellable assets, in the received order. |
| `set_balance(balance: int) -> void` | R1 (from R2 `balance_changed`) | Shows the balance; a negative one is shown with its sign. |
| `show_sale_result(asset_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Notice in the panel. Valid before or after `set_assets` removes the asset. |
| `set_reduce_motion(enabled: bool) -> void` | R1 | Turns off the animations of the panel. |
| `get_shop_id()`, `get_asset_ids()`, `get_asset_row(id)`, `get_notice()`, `is_notice_error()`, `is_confirm_open()` | Tests, diagnostics | What is shown. |

### Asset fields

| Field | Type | Required | Meaning |
|---|---|---|---|
| `asset_id` | `StringName` | Yes | One owned instance, unique in the list. |
| `display_name` | `String` | Yes | |
| `resale_price` | `int` ≥ 0 | Yes | What the player receives, already computed. |
| `effect`, `description`, `level` | | No | Effect text (or description) and "Nivel N". |

### Rejection reasons

| `reason` | Purchase notice | Sale notice |
|---|---|---|
| `&"insufficient_balance"` | "Saldo insuficiente para {nombre}." | — |
| `&"stage_locked"` | "{nombre} aún no está disponible en tu etapa." | — |
| anything else | "No se pudo comprar {nombre}." | "No se pudo vender {nombre}." |

Notices carry a check or a warning sign, never color alone.

## Outputs, events, and signals

| Scene | Signal | Emission condition |
|---|---|---|
| Label | `purchase_requested(item_id: StringName)` | The player answered **Sí** (click, Enter). Once per confirmation. Never for a locked or unaffordable item. |
| Label | `purchase_cancelled(item_id: StringName)` | The confirmation closed without buying: **No**, Esc, the scene was hidden, or the item's data changed while confirming (price, lock, `affordable`). Every confirmation that opened ends in exactly one of these two signals, so R1 can restore the player input on either. |
| Sell panel | `sale_requested(asset_id: StringName)` | The player pressed "Vender" and confirmed. Once per confirmation. |
| Sell panel | `close_requested()` | "Cerrar" or Esc (`ui_cancel`, `ui_back` or `pause`) with no confirmation open. R1 hides the scene. |

Ordering: the confirmation is closed before the signal is emitted, so R1 may answer synchronously inside the handler.

**Esc.** With the label alone, Esc is not touched: the game pauses as usual (CTL-010). With the purchase confirmation open, or while the sell panel is visible, the scene consumes the press in `_input` and marks it as handled, so no `_unhandled_input`, `_shortcut_input` or `_unhandled_key_input` pause handler receives it. In the confirmation, Esc only cancels it. A pause handler must not poll `Input.is_action_just_pressed(&"pause")`, which no screen can block.

**E.** The label never reads the interact key: R1 routes `FpsController.interaction_triggered` to `open_purchase_confirm()`, so one key press has one effect (CTL-011).

## Invariants

1. The views never change balance, catalog or assets; what is shown changes only through their methods.
2. No prices, products or shop names live in the scenes or their scripts.
3. A locked or unaffordable item cannot emit `purchase_requested`, by mouse or keyboard.
4. Locks, insufficient balance and notices carry text and an icon, never color alone.
5. The label layer never takes mouse clicks; only the confirmation does.
6. No autoloads, no `/root/...` paths.

## Allowed dependencies

`res://game/presentation/...` (theme, palette, menu button, font and blur shader) and Godot built-ins.

## Lifecycle

**Purchase label**
1. **Creation:** R1 instantiates `shop.tscn` once in `PresentationMount`, visible.
2. **Focus:** on `interactable_focused` of an item on display, R1 builds `data` (R5 catalog + R2 `locked` and `affordable`) and calls `show_item_prompt` every frame with the projected point; on `interactable_unfocused`, `hide_item_prompt()`.
3. **Buy:** on `interaction_triggered`, `open_purchase_confirm()`. If it returns `true`, R1 may disable the player input (this unfocuses the item and R1 hides the label: the confirmation stays). On `purchase_requested` R2 decides → R1 refreshes the data → `show_purchase_result`. On either signal R1 restores the input.
4. **Release:** hiding the scene cancels an open confirmation (`purchase_cancelled`).

**Sell panel**
1. **Creation:** R1 instantiates `sell_panel.tscn` once, hidden.
2. **Use:** `configure_shop` → `set_assets` → `set_balance` → `show()` (from a counter or wherever R1 decides). On each intent: R2 decides → R1 refreshes the state → `show_sale_result`.
3. **Release:** hide on `close_requested`. Hiding cancels an open confirmation; showing focuses the first asset.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| Item with empty id or a price that is not an `int` ≥ 0 | Warning (once per change, not every frame); the label is hidden. | Fix the data. |
| Item without `locked` | Warning; shown locked. | Add `locked`. |
| Asset without id, repeated id, or bad `resale_price` | Warning; that asset is skipped. | Fix the data. |
| Item data changes while confirming | The confirmation closes; `purchase_cancelled`. | None. |
| Asset leaves the list or changes while confirming | The confirmation closes. Nothing is emitted. | None. |
| Result for an unknown id | Notice without a name. | None. |
| Result never arrives | Nothing changes on screen; the player can retry. | R2 applies each request once. |
| `screen_position` off screen | The label is clamped inside the screen and the pointer is hidden. | R1 hides the label when the item is behind the camera. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Physical purchase replaces the catalog screen of table 30 | R5 | Team decision of 1/12; R5 records it. |
| How long the purchase notice stays | R5 | 3 s. `# PROVISIONAL (R5)` |
| Effect text of each product on the label | R5 | Not shown: the label stays small (name, price, level, action). |
| Selling also asks for confirmation (the GDD requires it only for purchases) | R5 | Yes. `# PROVISIONAL (R5)` |
| More rejection reasons (for example, full inventory) | R2 | Generic notice. |

## Acceptance tests

- [x] **Normal case:** the label shows the received data, E + Sí emits the purchase, selling emits the sale after its confirmation (`test_shop.gd`, `test_sell_panel.gd`).
- [x] **Edge case:** locked item, insufficient balance, data changing while confirming, invalid data, Esc without pausing, label at the screen corners, 1920x1080, 2520x1080 and 1920x1200 (`test_shop.gd`, `test_sell_panel.gd`).
- [x] **Module can be reused without the main scene:** `shop.tscn`, `sell_panel.tscn` and `shop_playground.tscn` open alone (`test_shop_playground.gd`).
- [ ] **Compatible with current consumers:** R1 wires it in #112 with the data of #146 and the economy of #115.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-01 | Initial proposal (#137): one catalog screen with buy and sell tabs. | #225 | Pending R1, R2, R5 |
| 2026-12-01 | Team decision of 1/12, physical purchase: the catalog screen becomes a label next to the item (`show_item_prompt`, `hide_item_prompt`, `open_purchase_confirm`, new `purchase_cancelled`); selling moves to the compact `sell_panel.tscn` (`sale_requested`, `close_requested` kept). Removed: `configure_shop` with `accepts_sales`, `set_products`, `select_tab`, the tabs and `close_requested` of `shop.tscn`. New item field `affordable`. R5 records the change against table 30. | #225 | Pending R1, R2, R5 |
