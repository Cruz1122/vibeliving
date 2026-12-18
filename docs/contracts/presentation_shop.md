# Module contract: presentation_shop

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/shop/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (#112). State sources, always through R1: R2 (`@joseDanielRestrepoOrozco`) balance (#115) and assets; R5 (`@altamayo02`) catalog data (#146). R3 (`@juanDiegoR63`) places the items on display in the world.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **GDD 1.1.0, table 30 (Compra / venta), pages 15-16, 24, 35, 41-42; WLD-017, WLD-018, ECO-006, ECO-009, CTL-010, CTL-011**
- Issue: [#137](https://github.com/Cruz1122/vibeliving/issues/137) (`R4-29`)

> **Team decision of 1/12: physical purchase.** In D2 and Ntronix the player walks to an item on display and buys it there, not from a catalog screen. R4 replaces the catalog screen with a small label next to the item, bought by holding the interact key; selling moves to a compact panel. **R5 records the change against table 30 of the GDD** (the table describes one "Compra / venta" screen with the catalog).

## Single responsibility

Two scenes for every shop (D2, Ntronix):

- `shop.tscn`: the **purchase label**. When the player gets close to an item, it shows text floating next to it, with no panel behind (a soft shadow keeps it readable): the name, the price in words from `CurrencyFormat` ("200 lucas", "9 palos"; no "$" badge, UX-D2) and a "Mantén E para comprar" button. Holding the key fills the button with a faint action green; when it is full the purchase intent is emitted, and letting go earlier cancels without emitting. No separate confirmation. When the balance is not enough, one more line of muted text says "Saldo insuficiente". A locked item writes no line (team review of 2/12); in both cases the button is dimmed and does not fill. The answer shows as a short line of text next to the label.
- `sell_panel.tscn`: the **sell panel**. Selling has no object in the world, so it is a compact panel with the player's sellable assets, opened by R1 from a counter or wherever it decides. Each row sells with the same hold pattern ("Mantén E para vender").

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
| Root node type | `Control`, full-rect anchors, `mouse_filter = IGNORE`. Mount it in `PresentationMount` over the world; it never blocks the mouse. | `Control`, full-rect anchors. It covers the screen with a blurred backdrop and blocks the mouse: mount the HUD above it so the bars stay readable. |
| Dependencies required to open | None. Opens standalone, empty. | None. Opens standalone with an empty list. |

Methods of both scenes may be called before the node is in the tree; the state is shown on `_ready`. No method emits a signal, except where the table says so.

### Purchase label (`shop.tscn`) — public methods

| Method signature | Caller | Description |
|---|---|---|
| `show_item_prompt(item_id: StringName, data: Dictionary, screen_position: Vector2) -> void` | R1, while `FpsController` has an item on display focused | Shows the label of that item next to `screen_position`, the point of the object on screen in the coordinates of the canvas the scene is drawn on (for example `Camera3D.unproject_position` of the top of the item). Call it every frame to follow the object: the same id and data only move it. Another id or other data repaint it. The label sits above the point with a small pointer, flips below near the top edge and is clamped inside the screen. |
| `hide_item_prompt() -> void` | R1, on `interactable_unfocused` | Hides the label. A hold in progress is cancelled without emitting. |
| `start_purchase_hold() -> bool` | R1, on `interaction_triggered` for the focused item | The button starts filling and keeps filling while `interact_action` is held (the scene reads `Input.is_action_pressed`, because `FpsController` has no release signal). When it is full, `purchase_requested` is emitted once; letting go earlier empties it and emits nothing. Returns `false` and changes nothing when there is no label, the scene is hidden, or the state is not `available`. `true` also when it was already filling. R1 does **not** need to disable the player input. |
| `stop_purchase_hold() -> void` | R1 (optional) | Lets go of the button: an unfinished hold empties, nothing is emitted. For a release R1 detects itself. |
| `show_purchase_result(item_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Short line of text next to the label (or where it was). It changes nothing else and goes away after `notice_seconds`. |
| `set_reduce_motion(enabled: bool) -> void` | R1 | Turns off the fades. The fill always shows: it is the progress. |
| `get_prompt_item_id()`, `is_prompt_visible()`, `get_prompt_state()`, `get_action_text()`, `is_holding()`, `get_hold_progress()`, `get_notice()`, `is_notice_error()` | Tests, diagnostics | What is shown. `get_prompt_state()` is `&"available"`, `&"locked"`, `&"insufficient_balance"`, `&"owned"` or empty; `get_hold_progress()` goes from 0 to 1. |

| Export | Default | Meaning |
|---|---|---|
| `interact_action` | `&"interact"` | Its first keyboard/mouse event is printed on the button (`E` by default); releasing it cancels a hold. Follows a remap of the InputMap. |
| `hold_seconds` | `0.8` | `# PROVISIONAL (R5: tiempo de mantener para comprar)`. |
| `prompt_gap`, `screen_margin` | `18`, `24` px | Layout. |
| `notice_seconds` | `3.0` | `# PROVISIONAL (R5: duración del aviso de compra)`. `0` keeps the notice. |

### Item data (`data` of `show_item_prompt`, names of `ShopItemData`, #146)

| Field | Type | Required | Meaning |
|---|---|---|---|
| `display_name` | `String` | No | Without it the id is shown. |
| `price` | `int` ≥ 0 | Yes | Lucas, already resolved for the current stage (consumables list a price per stage in the data, BAL-D4), shown with `CurrencyFormat` ("200 lucas", "9 palos"; no "$" badge). Otherwise the label is hidden, with a warning. |
| `locked` | `bool` | Yes | Computed by R1/R2 from `min_stage` and the current stage. **Missing = locked**, with a warning. No line is written (team review of 2/12); the button is dimmed and does not fill. |
| `min_stage`, `lock_reason` | | No | Accepted but not shown: the label writes no lock text. |
| `affordable` | `bool` | No | Computed by R2 (ECO-006). `false` shows the line "Saldo insuficiente" on the label and the button does not fill. **Missing = no line**: the purchase goes on and R2 may still reject it. `locked` wins over it. |
| `owned` | `bool` | No | Computed by R1/R2 (the player already owns this instance). `true` shows the line "Ya lo tienes" on the label, dims the button and returns state `&"owned"`. **Missing = not owned**. |

Other fields (`level`, `description`, ...) are ignored: the label shows only name, price and the button (plus "Saldo insuficiente" when it applies). The label never compares price and balance.

### Sell panel (`sell_panel.tscn`) — public methods

| Method signature | Caller | Description |
|---|---|---|
| `configure_shop(shop_id: StringName, shop_name: String) -> void` | R1 | Says where the player sells (subtitle under "Vender"; empty hides it). Clears assets and notice. |
| `set_assets(assets: Array[Dictionary]) -> void` | R1 (from R2) | Replaces the sellable assets, in the received order. A row whose data changes (or that leaves) while being held is cancelled without emitting. |
| `set_balance(balance: int) -> void` | R1 (from R2 `balance_changed`) | Shows the balance; a negative one is shown with its sign. |
| `show_sale_result(asset_id: StringName, accepted: bool, reason: StringName = &"") -> void` | R1 (from R2) | Notice in the panel. Valid before or after `set_assets` removes the asset. |
| `set_reduce_motion(enabled: bool) -> void` | R1 | Turns off the entrance animation of the panel. |
| `get_shop_id()`, `get_asset_ids()`, `get_asset_row(id)`, `get_notice()`, `is_notice_error()`, `is_holding()` | Tests, diagnostics | What is shown. |

| Export | Default | Meaning |
|---|---|---|
| `hold_seconds` | `0.8` | `# PROVISIONAL (R5: tiempo de mantener para vender)`. A row is held with the left mouse button, Enter (`ui_accept`) or the `interact` action (E by default). |
| `list_max_height`, `list_min_height` | `360`, `140` px | `# PROVISIONAL (R5)`. |

### Catalog (`shop_catalog.tscn`) — retired, no longer mounted

**v1.1 (T-507):** `session_flow.gd` no longer mounts the catalog. The counters of D2 and Ntronix open `sell_panel.tscn` (see "Sell panel" below); purchases stay physical. The scene and its test stay only until the catalog is deleted.

**Retired by the user's decision of 5/12: the shops (D2, Ntronix) have no purchase menu; every purchase is physical.** Created by R1 in #249; the scene and its API stay unchanged so `game/app/session/session_flow.gd` and `main.tscn` keep working: `configure(id, display_name, products)`, `set_products(products)`, `set_assets(assets, balance)`, `show_purchase_result(id, result)`, `show_sale_result(id, result)` and the signals `purchase_requested`, `sale_requested`, `close_requested`.

- No list, no description, no buttons. `configure()` shows one short notice in the style of the interaction prompt, "Entra a {display_name} y acércate a un producto para comprarlo", for 2.5 s and then emits `close_requested`, so the player goes back to the world.
- It takes no input (mouse ignored, no focus). The other methods only keep the data they receive.
- `configure()` before the node is ready is safe: the notice is stored and shown on `_ready` (T-142).
- **Pending, physical purchase:** R1 replaces `_open_shop` with one interactable per product that uses the label of `shop.tscn` ("Mantén E para comprar"); R3 furnishes the inside of D2 and Ntronix with the models of `game/world/furnishings/stores` and `game/world/products`.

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
| `&"already_owned"` | "Ya tienes {nombre}." | — |
| anything else | "No se pudo comprar {nombre}." | "No se pudo vender {nombre}." |

Notices are a line of text (no box, no alert colors): the words say whether it worked.

## Outputs, events, and signals

| Scene | Signal | Emission condition |
|---|---|---|
| Label | `purchase_requested(item_id: StringName)` | The button was held until full. Once per hold: keeping the key down does not buy again. Never for a locked or unaffordable item. Letting go earlier, hiding the label or the scene, or a change of the item's data (price, lock, `affordable`) while holding emits **nothing**. |
| Sell panel | `sale_requested(asset_id: StringName)` | The row button "Mantén E para vender" was held until full. Once per hold. |
| Sell panel | `close_requested()` | "Cerrar" or Esc (`ui_cancel`, `ui_back` or `pause`). R1 hides the scene. |

Ordering: the button is already empty when the signal is emitted, so R1 may answer synchronously inside the handler.

**Esc.** The label never touches Esc, also while holding: the game pauses as usual (CTL-010). While the sell panel is visible, it consumes the press in `_input` and marks it as handled, so no `_unhandled_input`, `_shortcut_input` or `_unhandled_key_input` pause handler receives it. A pause handler must not poll `Input.is_action_just_pressed(&"pause")`, which no screen can block.

**Interact key.** The press reaches the label only through R1: R1 routes `FpsController.interaction_triggered` to `start_purchase_hold()`, so one press has one effect (CTL-011). The label then only polls whether `interact_action` is still held.

## Invariants

1. The views never change balance, catalog or assets; what is shown changes only through their methods.
2. No prices, products or shop names live in the scenes or their scripts.
3. A locked, unaffordable or owned item cannot emit `purchase_requested`, by mouse or keyboard.
4. Insufficient balance and notices are said with words, never with color alone. A locked item is told by its dimmed button that does not fill (team review of 2/12: no stage line); `show_purchase_result` with `&"stage_locked"` still says it in words.
5. The label layer never takes mouse clicks.
6. No autoloads, no `/root/...` paths.

## Allowed dependencies

`res://game/presentation/...` (theme, palette, font and blur shader) and Godot built-ins.

## Lifecycle

**Purchase label**
1. **Creation:** R1 instantiates `shop.tscn` once in `PresentationMount`, visible.
2. **Focus:** on `interactable_focused` of an item on display, R1 builds `data` (R5 catalog + R2 `locked` and `affordable`) and calls `show_item_prompt` every frame with the projected point; on `interactable_unfocused`, `hide_item_prompt()` (which cancels a hold).
3. **Buy:** on `interaction_triggered`, `start_purchase_hold()`. The player input stays enabled. On `purchase_requested` R2 decides → R1 refreshes the data → `show_purchase_result`.
4. **Release:** hiding the scene cancels a hold without emitting.

**Sell panel**
1. **Creation:** R1 instantiates `sell_panel.tscn` once, hidden. It is live again since T-507: the D2 and Ntronix counters (`shop_d2`, `shop_ntronix`) open it, `sale_requested` goes to `_sell_item`, and Esc is consumed by the panel (`_input`) and closes only the panel, never the pause menu.
2. **Use:** `configure_shop` → `set_assets` → `set_balance` → `show()` (from a counter or wherever R1 decides). On each intent: R2 decides → R1 refreshes the state → `show_sale_result`.
3. **Release:** hide on `close_requested`. Hiding cancels a hold; showing focuses the first asset.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| Item with empty id or a price that is not an `int` ≥ 0 | Warning (once per change: the same rejected id and data warn once, not every frame); the label is hidden. | Fix the data. |
| Item without `locked` | Warning; shown locked. | Add `locked`. |
| Asset without id, repeated id, or bad `resale_price` | Warning; that asset is skipped. | Fix the data. |
| Item data changes while holding | The hold is cancelled. Nothing is emitted. | None. |
| Asset leaves the list or changes while holding | The hold is cancelled. Nothing is emitted. | None. |
| Result for an unknown id | Notice without a name. | None. |
| Result never arrives | Nothing changes on screen; the player can retry. | R2 applies each request once. |
| `screen_position` off screen | The label is clamped inside the screen and the pointer is hidden. | R1 hides the label when the item is behind the camera. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Physical purchase replaces the catalog screen of table 30 | R5 | Team decision of 1/12; R5 records it. |
| How long the purchase notice stays | R5 | 3 s. `# PROVISIONAL (R5)` |
| How long the button must be held (buy and sell) | R5 | 0.8 s. `# PROVISIONAL (R5)` |
| Holding the key counts as the purchase confirmation the GDD asks for | R5 | Yes (team comment of 2/12: one step, no yes/no). |
| Effect text and level of each product on the label | R5 | Not shown: the label shows only name, price and the button. |
| More rejection reasons (for example, full inventory) | R2 | Generic notice. |

## Acceptance tests

- [x] **Normal case:** the label shows the received data, holding the interact button until the button is full emits the purchase, holding a row emits the sale (`test_shop.gd`, `test_sell_panel.gd`).
- [x] **Edge case:** letting go early, locked item, insufficient balance (holding buys nothing), data changing while holding, invalid data, Esc, label at the screen corners, 1920x1080, 2520x1080 and 1920x1200 (`test_shop.gd`, `test_sell_panel.gd`).
- [x] **Retired catalog:** no list or buttons, the notice names the shop and `close_requested` is emitted by itself after 2.5 s; R1's API is kept (`test_shop_catalog.gd`).
- [x] **Module can be reused without the main scene:** `shop.tscn`, `sell_panel.tscn` and `shop_playground.tscn` open alone (`test_shop_playground.gd`).
- [ ] **Compatible with current consumers:** R1 wires it in #112 with the data of #146 and the economy of #115.

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-01 | Initial proposal (#137): one catalog screen with buy and sell tabs. | #225 | Pending R1, R2, R5 |
| 2026-12-01 | Team decision of 1/12, physical purchase: the catalog screen becomes a label next to the item (`show_item_prompt`, `hide_item_prompt`, `open_purchase_confirm`, new `purchase_cancelled`); selling moves to the compact `sell_panel.tscn` (`sale_requested`, `close_requested` kept). Removed: `configure_shop` with `accepts_sales`, `set_products`, `select_tab`, the tabs and `close_requested` of `shop.tscn`. New item field `affordable`. R5 records the change against table 30. | #225 | Pending R1, R2, R5 |
| 2026-12-02 | Team comment of 2/12, fewer steps: the label is plain text (name, price, "Mantén Clic derecho para comprar") and buys by holding the key. Removed: `open_purchase_confirm`, `purchase_cancelled`, `is_confirm_open`, `get_confirm_item_id`, the level on the label. New: `start_purchase_hold`, `stop_purchase_hold`, `is_holding`, `get_hold_progress`, export `hold_seconds`. Sell panel: hold to sell, no confirmation; `is_confirm_open` replaced by `is_holding`; new export `hold_seconds`. | #225 | Pending R1, R2, R5 |
| 2026-12-02 | Team review of 2/12 on the label: the price shows a "$" badge before the number instead of the word "lucas"; the line "Disponible desde la etapa {etapa}" (and `lock_reason`) is no longer written, a locked item only dims its button. "Saldo insuficiente" stays. No API change. The sell panel keeps "lucas". | #225 | Pending R1, R2, R5 |
| 2026-12-03 | `shop_catalog.tscn` (created by R1 in #249) documented here; R4 fixes its layout: the label moves from the center of the description to a reserved slot under it, the card moves right of the HUD bars and the full-screen backdrop goes away. No API change. | — | Pending R1 |
| 2026-12-05 | User decision of 5/12: no purchase menu in the shops. `shop_catalog.tscn` is retired: same API, `configure()` shows a notice and emits `close_requested` after 2.5 s; the list, description, "Vender" and "Volver" go away. Physical purchase pending in R1 (`_open_shop`) and R3 (store interiors). | — | Pending R1, R3 |
| 2026-12-14 | T-507: the sell panel is mounted again from the shop counters (the retired catalog is no longer mounted); the counter prompt reads "Vender en {tienda}". No API change. | — | Pending R1 |
| 2026-12-14 | T-323 (UX-D2): the currency is spelled "lucas"/"luca" everywhere; the "$" badge is gone from `shop.tscn` (`%PromptCurrency` removed); the sell rows derive the key cap from the `interact` binding (new export `interact_action` on `sell_panel.tscn`); prose says "Mantén E", never "Clic derecho". | — | Pending R1, R5 |
