class_name VendorDialogueData
extends Resource
## Pure-data schema for shop vendor dialogue banks in D2 and Ntronix (ADR-0002, AST-037, NAR-018, WEL-019).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const VALID_SHOPS: Array[StringName] = [&"d2", &"ntronix"]

## Canonical stable identifier for this vendor character.
@export var vendor_id: StringName = &""
## Shop identifier attended by this vendor (&"d2" or &"ntronix").
@export var shop_id: StringName = &"d2"
## Satirical greeting lines shown when the player opens the shop.
@export var greetings: PackedStringArray = PackedStringArray()
## Lines shown after a successful purchase.
@export var purchase_lines: PackedStringArray = PackedStringArray()
## Lines shown when the player attempts a purchase without enough lucas.
@export var no_funds_lines: PackedStringArray = PackedStringArray()
## Ambient satirical remarks shown while browsing the shop.
@export var idle_chatter: PackedStringArray = PackedStringArray()
## Marks whether dialogue values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
