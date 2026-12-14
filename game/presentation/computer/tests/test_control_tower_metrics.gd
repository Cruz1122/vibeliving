extends SceneTree
## The Torre de control dashboard writes amounts in lucas, never with a "$" (UX-D2).
## Run: godot --headless --path . -s res://game/presentation/computer/tests/test_control_tower_metrics.gd

const TowerApp = preload("res://game/presentation/computer/scripts/control_tower_app.gd")


func _initialize() -> void:
	var failures := 0
	var cards: Array = TowerApp.metrics()
	var texts: Array[String] = []
	for card: Array in cards:
		for text: String in card:
			texts.append(text)
	for text in texts:
		if text.contains("$"):
			failures += 1
			printerr("FAIL: '%s' still carries a $" % text)
	if cards[0][1] != "0 lucas" or cards[0][2] != "Deuda viva 0 lucas" or cards[2][1] != "0 lucas":
		failures += 1
		printerr("FAIL: the money cards read %s" % [cards])
	if failures == 0:
		print("PASS test_control_tower_metrics")
	quit(1 if failures > 0 else 0)
