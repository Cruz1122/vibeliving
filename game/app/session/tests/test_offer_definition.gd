extends SceneTree
## The offer a contract resource becomes carries the data the contracts module
## needs, including the quality its client expects (CON-001).
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_offer_definition.gd

const SessionContent := preload("res://game/app/session/session_content.gd")
const FREELANCER_01 := preload("res://game/content/contracts/freelancer/freelancer_01.tres")
const ENTERPRISE_01 := preload("res://game/content/contracts/enterprise/enterprise_01.tres")

var _failures := 0


func _initialize() -> void:
	var content := SessionContent.new()
	for data: ContractData in [FREELANCER_01, ENTERPRISE_01]:
		var definition: Dictionary = content.offer_definition(data)
		_check(definition["quality_expected"] == data.expected_quality,
			"%s: the offer carries its expected quality" % data.id)
	_check(FREELANCER_01.expected_quality != ENTERPRISE_01.expected_quality,
		"the catalog does not give every contract the same expected quality")
	var out_of_range := ContractData.new()
	out_of_range.expected_quality = 150.0
	out_of_range.client_id = FREELANCER_01.client_id
	_check(content.offer_definition(out_of_range)["quality_expected"] == 100.0,
		"an expected quality above 100 is clamped")
	if _failures == 0:
		print("PASS test_offer_definition")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
