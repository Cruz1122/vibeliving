extends SceneTree
## Headless tests for CurrencyFormat (`1 = luka`, `1000 = palo`).
## Run: godot --headless --path . -s res://game/core/currency/tests/test_currency_format.gd

var _failures: int = 0


func _initialize() -> void:
	_test_lukas_scale()
	_test_palos_exact()
	_test_palos_fractional_lossless()
	_test_negative_sign_accessibility()
	if _failures == 0:
		print("PASS test_currency_format: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_lukas_scale() -> void:
	_expect(0, "0 lukas", "zero uses plural lukas without sign")
	_expect(1, "1 luka", "one uses singular luka")
	_expect(-1, "−1 luka", "minus one uses real minus and singular luka")
	_expect(-80, "−80 lukas", "starting debt uses real minus and plural lukas")
	_expect(200, "200 lukas", "hundreds stay in lukas")
	_expect(999, "999 lukas", "999 stays in lukas just below 1 palo")
	_expect(-999, "−999 lukas", "negative 999 stays in lukas")


func _test_palos_exact() -> void:
	_expect(1000, "1 palo", "1000 is singular 1 palo")
	_expect(-1000, "−1 palo", "negative 1000 is singular minus 1 palo")
	_expect(2000, "2 palos", "2000 is plural 2 palos")
	_expect(5000, "5 palos", "Startup threshold formats as 5 palos")
	_expect(100000, "100 palos", "Enterprise threshold formats as 100 palos")
	_expect(1000000, "1.000 palos", "thousands of palos group with dot")


func _test_palos_fractional_lossless() -> void:
	_expect(1001, "1,001 palos", "leading decimal zeros are kept")
	_expect(1180, "1,18 palos", "single trailing zero is trimmed")
	_expect(1200, "1,2 palos", "two trailing zeros are trimmed")
	_expect(1250, "1,25 palos", "quarter palo trims trailing zero")
	_expect(1300, "1,3 palos", "three tenths palo trims trailing zeros")
	_expect(4999, "4,999 palos", "4999 never rounds up to 5 palos")
	_check(CurrencyFormat.format(4999) != CurrencyFormat.format(5000),
		"4999 and 5000 are visually distinct at the Startup gate")
	_expect(12500, "12,5 palos", "multi-digit palos with half remainder")
	_expect(-1500, "−1,5 palos", "negative fractional palos keep real minus")
	_expect(-1234567, "−1.234,567 palos", "large negative amount keeps thousands dot, decimal comma and exact lukas")


func _test_negative_sign_accessibility() -> void:
	for value: int in [-1, -5, -80, -1000, -1500, -1234567]:
		var formatted: String = CurrencyFormat.format(value)
		_check(formatted.begins_with(CurrencyFormat.MINUS),
			"%d starts with Unicode minus U+2212 (got '%s')" % [value, formatted])
		_check(not formatted.contains("-"),
			"%d does not use ASCII hyphen (got '%s')" % [value, formatted])
	_check(CurrencyFormat.UNKNOWN == "-- lukas", "unknown balance placeholder uses lukas")


func _expect(amount: int, expected: String, label: String) -> void:
	var actual: String = CurrencyFormat.format(amount)
	_check(actual == expected, "%s: expected '%s', got '%s'" % [label, expected, actual])


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_currency_format: %s" % message)
