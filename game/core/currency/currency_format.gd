class_name CurrencyFormat
extends RefCounted
## Centralized currency formatter for player-facing UI (`1 = luka`, `1000 = palo`).
##
## Internal economy values stay integer lukas (`-80`, `5000`, `100000`). Only
## presentation formats them into Colombian slang units (`luka`/`lukas` below
## 1000; `palo`/`palos` at or above 1000) without misleading rounding (for
## example `4999` renders as `4,999 palos`, never `5 palos`). Negative amounts
## always carry the real Unicode minus sign (`−`, U+2212).

const MINUS: String = "−"
const THOUSANDS_SEPARATOR: String = "."
const DECIMAL_SEPARATOR: String = ","
const LUKAS_PER_PALO: int = 1000
const UNKNOWN: String = "-- lukas"


## Formats an integer amount in base lukas as a player-facing string.
##
## Examples:
## - `0` -> `"0 lukas"`
## - `1` -> `"1 luka"`
## - `-80` -> `"−80 lukas"`
## - `999` -> `"999 lukas"`
## - `1000` -> `"1 palo"`
## - `1250` -> `"1,25 palos"`
## - `1300` -> `"1,3 palos"`
## - `4999` -> `"4,999 palos"`
## - `5000` -> `"5 palos"`
## - `100000` -> `"100 palos"`
## - `-1234567` -> `"−1.234,567 palos"`
static func format(amount: int) -> String:
	var sign_prefix: String = MINUS if amount < 0 else ""
	var magnitude: int = absi(amount)
	if magnitude < LUKAS_PER_PALO:
		var unit: String = "luka" if magnitude == 1 else "lukas"
		return "%s%d %s" % [sign_prefix, magnitude, unit]

	var whole_palos: int = magnitude / LUKAS_PER_PALO
	var remainder: int = magnitude % LUKAS_PER_PALO
	var whole_text: String = group_thousands(whole_palos)
	if remainder == 0:
		var unit: String = "palo" if whole_palos == 1 else "palos"
		return "%s%s %s" % [sign_prefix, whole_text, unit]

	var decimals: String = ("%03d" % remainder).rstrip("0")
	return "%s%s%s%s palos" % [sign_prefix, whole_text, DECIMAL_SEPARATOR, decimals]


## Groups a non-negative integer with the Spanish thousands separator (`.`).
static func group_thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = THOUSANDS_SEPARATOR + digits.right(3) + grouped
		digits = digits.left(-3)
	return digits + grouped
