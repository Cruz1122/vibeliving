extends SceneTree
## T-540: SessionContent hands the contract rules and the wellbeing rates from the .tres
## resources to the gameplay modules, and the shipped values equal the module defaults.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_balance_rules_config.gd

const SessionContentScript := preload("res://game/app/session/session_content.gd")

var _failures: int = 0


func _initialize() -> void:
	var content: RefCounted = SessionContentScript.new()
	_test_contract_rules_equal_the_state_defaults(content)
	_test_changed_contract_rule_reaches_the_state(content)
	_test_wellbeing_rates_equal_the_schema_defaults(content)
	if _failures == 0:
		print("PASS test_balance_rules_config")
	quit(0 if _failures == 0 else 1)


func _test_contract_rules_equal_the_state_defaults(content: RefCounted) -> void:
	var config: Dictionary = content.contract_rules_config()
	for key: String in config:
		_check(ContractsState.DEFAULT_CONFIG.has(key), "ContractsState knows the rule %s" % key)
		_check(is_equal_approx(float(config[key]), float(ContractsState.DEFAULT_CONFIG[key])),
			"the shipped %s equals the ContractsState default" % key)


## A designer's decline penalty changes a client's esteem with no code edit.
func _test_changed_contract_rule_reaches_the_state(content: RefCounted) -> void:
	var rules := load(SessionContentScript.CONTRACT_RULES_PATH) as ContractRulesData
	var shipped: float = rules.esteem_decline_delta
	rules.esteem_decline_delta = -4.0
	var state := ContractsState.new(content.contract_rules_config())
	rules.esteem_decline_delta = shipped
	_check(state.is_configured(), "the data-driven config validates")
	var offer := {
		"id": &"rules_probe", "client_id": &"rules_client", "work_required": 10.0,
		"agreed_price": 100, "deadline_days": 2, "quality_expected": 80.0,
	}
	_check(state.add_offer(offer), "the probe offer is added")
	var before: float = state.get_client_esteem(&"rules_probe")
	_check(state.decline_offer(&"rules_probe"), "the offer is declined")
	_check(is_equal_approx(state.get_client_esteem(&"rules_probe"), before - 4.0),
		"the changed decline penalty reaches the client esteem")


func _test_wellbeing_rates_equal_the_schema_defaults(content: RefCounted) -> void:
	var shipped: WellbeingRatesData = content.wellbeing_rates()
	var defaults := WellbeingRatesData.new()
	for property: Dictionary in defaults.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or property["type"] != TYPE_FLOAT:
			continue
		var key: String = property["name"]
		_check(is_equal_approx(float(shipped.get(key)), float(defaults.get(key))),
			"the shipped wellbeing rate %s equals the schema default" % key)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
