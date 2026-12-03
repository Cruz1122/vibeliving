extends SceneTree
## Headless content test for the 9 tutorial steps and contextual help texts (#195).
##
## Run with:
##   godot --headless --path . -s res://game/content/tutorial/tests/test_tutorial_texts.gd

const CATALOG_PATH: String = "res://game/content/tutorial/tutorial_catalog.tres"

const EXPECTED_STEP_COUNT: int = 9
const MAX_TITLE_CHARS: int = 60
const MAX_BODY_CHARS: int = 120
const MAX_BODY_LINES: int = 2

const FORBIDDEN_SPOILERS: PackedStringArray = [
	"admiria",
	"14 días",
	"14 dias",
	"catorce días",
	"catorce dias",
	"epílogo",
	"epilogo",
	"final",
	"créditos",
	"creditos",
	"cuenta regresiva",
	"contador",
]

const FORBIDDEN_HEALTH_OR_CONSUMPTION: PackedStringArray = [
	"salud",
	"saludable",
	"médic",
	"medic",
	"clínic",
	"clinic",
	"terapia",
	"psicosis",
	"consejo",
	"recomiend",
	"te conviene",
	"debes comer",
	"debes tomar",
	"consume",
	"vapea",
	"fuma",
	"energizante",
	"bueno para ti",
	"malo para ti",
	"cuida tu cuerpo",
	"cuida tu mente",
]

const FORBIDDEN_ENGLISH_UI_WORDS: PackedStringArray = [
	"click",
	"laptop",
	"dashboard",
	"press",
	"open",
	"close",
	"timer",
	"tip",
	"buff",
	"slot",
	"sleep",
	"buy",
	"hire",
	"policy",
	"policies",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var loaded: Resource = load(CATALOG_PATH)
	_check(loaded != null, "catalog resource loads from %s" % CATALOG_PATH)
	_check(loaded is TutorialCatalogData, "catalog resource is TutorialCatalogData")

	if loaded is TutorialCatalogData:
		var catalog: TutorialCatalogData = loaded as TutorialCatalogData
		_test_steps(catalog)
		_test_contextual_tips(catalog)
		_test_unique_ids(catalog)
		_test_teaching_order(catalog)

	if _failures == 0:
		print("PASS test_tutorial_texts")
	else:
		printerr("FAIL test_tutorial_texts: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_steps(catalog: TutorialCatalogData) -> void:
	_check(
		catalog.steps.size() == EXPECTED_STEP_COUNT,
		"catalog has exactly %d tutorial steps (got %d)" % [EXPECTED_STEP_COUNT, catalog.steps.size()]
	)
	for i: int in range(catalog.steps.size()):
		var step: TutorialStepData = catalog.steps[i]
		var expected_index: int = i + 1
		_check(step != null, "step %d is non-null" % expected_index)
		if step == null:
			continue
		_check(
			step.step_index == expected_index,
			"step %d has ordered step_index %d (got %d)" % [expected_index, expected_index, step.step_index]
		)
		_check(not step.is_contextual_help, "step %d has is_contextual_help == false" % expected_index)
		_validate_entry(step, "step_%d" % expected_index)


func _test_contextual_tips(catalog: TutorialCatalogData) -> void:
	_check(catalog.contextual_tips.size() > 0, "catalog defines contextual help tips")
	for i: int in range(catalog.contextual_tips.size()):
		var tip: TutorialStepData = catalog.contextual_tips[i]
		var label: String = "tip_%d" % (i + 1)
		_check(tip != null, "%s is non-null" % label)
		if tip == null:
			continue
		_check(tip.step_index == 0, "%s has step_index == 0 (got %d)" % [label, tip.step_index])
		_check(tip.is_contextual_help, "%s has is_contextual_help == true" % label)
		_validate_entry(tip, label)


func _test_unique_ids(catalog: TutorialCatalogData) -> void:
	var seen: Dictionary = {}
	for entry: TutorialStepData in catalog.steps:
		if entry == null:
			continue
		_check(not seen.has(entry.id), "step id '%s' is unique" % entry.id)
		seen[entry.id] = true
	for entry: TutorialStepData in catalog.contextual_tips:
		if entry == null:
			continue
		_check(not seen.has(entry.id), "contextual tip id '%s' is unique" % entry.id)
		seen[entry.id] = true


func _test_teaching_order(catalog: TutorialCatalogData) -> void:
	for step: TutorialStepData in catalog.steps:
		if step == null:
			continue
		var combined: String = (step.title + " " + step.body).to_lower()
		if step.step_index < 8:
			_check(
				not combined.contains("contrata"),
				"TUT-011: step %d does not introduce hiring before Startup" % step.step_index
			)
		if step.step_index < 9:
			_check(
				not combined.contains("política") and not combined.contains("politica") and not combined.contains("delegación") and not combined.contains("delegacion"),
				"TUT-011: step %d does not introduce policies or delegation before Enterprise" % step.step_index
			)


func _validate_entry(entry: TutorialStepData, label: String) -> void:
	_check(entry.id != &"", "%s has non-empty id" % label)
	_check(entry.trigger_context != &"", "%s has non-empty trigger_context" % label)

	var title_trimmed: String = entry.title.strip_edges()
	var body_trimmed: String = entry.body.strip_edges()

	_check(not title_trimmed.is_empty(), "%s has non-empty title" % label)
	_check(
		title_trimmed.split("\n").size() == 1,
		"%s title is single-line" % label
	)
	_check(
		title_trimmed.length() <= MAX_TITLE_CHARS,
		"%s title length %d <= %d" % [label, title_trimmed.length(), MAX_TITLE_CHARS]
	)

	_check(not body_trimmed.is_empty(), "%s has non-empty body" % label)
	var line_count: int = body_trimmed.split("\n").size()
	_check(
		line_count <= MAX_BODY_LINES,
		"%s body has <= %d lines (got %d)" % [label, MAX_BODY_LINES, line_count]
	)
	_check(
		body_trimmed.length() <= MAX_BODY_CHARS,
		"%s body length %d <= %d" % [label, body_trimmed.length(), MAX_BODY_CHARS]
	)

	var combined: String = (title_trimmed + " " + body_trimmed).to_lower()
	for spoiler: String in FORBIDDEN_SPOILERS:
		_check(
			not combined.contains(spoiler),
			"%s (%s) contains no spoiler term '%s'" % [label, entry.id, spoiler]
		)

	for health_term: String in FORBIDDEN_HEALTH_OR_CONSUMPTION:
		_check(
			not combined.contains(health_term),
			"%s (%s) contains no WEL-019 health/consumption term '%s'" % [label, entry.id, health_term]
		)

	var words: PackedStringArray = _extract_words(combined)
	for english_word: String in FORBIDDEN_ENGLISH_UI_WORDS:
		_check(
			not words.has(english_word),
			"%s (%s) contains no English UI word '%s'" % [label, entry.id, english_word]
		)


func _extract_words(text: String) -> PackedStringArray:
	var regex: RegEx = RegEx.new()
	regex.compile("[a-záéíóúüñ0-9]+")
	var result: PackedStringArray = []
	for matched: RegExMatch in regex.search_all(text):
		result.append(matched.get_string())
	return result


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: %s" % message)
