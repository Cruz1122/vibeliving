extends SceneTree
## Headless content validation test for the ending script resource (#148).
##
## Run with:
##   godot --headless --path . -s res://game/content/narrative/tests/test_ending_script.gd

const EndingScriptDataScript: GDScript = preload("res://game/core/schemas/narrative/ending_script_data.gd")
const ENDING_RESOURCE_PATH: String = "res://game/content/narrative/ending_admiria_d2.tres"
const EXPECTED_HEADLINE: String = "Admiria destituye a su CEO tras una infidelidad; la burbuja de la inteligencia artificial se desploma"
const EXPECTED_ID: StringName = &"ending_admiria_d2"
const EXPECTED_LOCATION: String = "D2"

const EXPECTED_NEWS_LINE_COUNT: int = 3
const MIN_MONTAGE_LINES: int = 4
const MAX_MONTAGE_LINES: int = 6
const MAX_SUBTITLE_LENGTH: int = 110
const MAX_SUBTITLE_LINE_BREAKS: int = 1
const MAX_DURATION_SECONDS: int = 90
const MAX_SPOKEN_WORDS: int = 210

const REQUIRED_HANDLES: PackedStringArray = [
	"@Cruz1122",
	"@joseDanielRestrepoOrozco",
	"@juanDiegoR63",
	"@GuzGuz0208",
	"@altamayo02",
]
const REQUIRED_ROLES: PackedStringArray = ["R1", "R2", "R3", "R4", "R5"]
const FORBIDDEN_REAL_ENTITIES: PackedStringArray = [
	"nvidia",
	"openai",
	"anthropic",
	"google",
	"microsoft",
	"meta",
	"apple",
	"amazon",
	"tesla",
	"xai",
	"deepseek",
	"chatgpt",
	"claude",
	"gemini",
	"copilot",
	"jensen",
	"altman",
	"musk",
	"zuckerberg",
	"d1",
	"oxxo",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var loaded: Resource = load(ENDING_RESOURCE_PATH)
	_check(loaded != null, "ending resource loads from %s" % ENDING_RESOURCE_PATH)
	_check(loaded is EndingScriptData, "ending resource is an EndingScriptData instance")
	if loaded is EndingScriptData:
		var script_data: EndingScriptData = loaded as EndingScriptData
		_test_metadata_and_headline(script_data)
		_test_news_lines(script_data)
		_test_montage_and_epilogue(script_data)
		_test_credits(script_data)
		_test_disclaimer_and_duration(script_data)
		_test_no_real_entities(script_data)

	if _failures == 0:
		print("PASS test_ending_script")
	else:
		printerr("FAIL test_ending_script: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_metadata_and_headline(data: EndingScriptData) -> void:
	_check(data.id == EXPECTED_ID, "id matches %s" % EXPECTED_ID)
	_check(data.news_headline == EXPECTED_HEADLINE, "news_headline matches exact GDD headline")
	_check(data.is_provisional == true, "is_provisional starts true per ADR-0002")
	_check(data.get_script() == EndingScriptDataScript, "resource uses EndingScriptData schema script")


func _test_news_lines(data: EndingScriptData) -> void:
	_check(data.news_lines.size() == EXPECTED_NEWS_LINE_COUNT, "news_lines has exactly 3 lines")
	for i: int in data.news_lines.size():
		_check_subtitle_line(data.news_lines[i], "news_lines[%d]" % i)
	var joined_news: String = " ".join(data.news_lines).to_lower()
	_check(joined_news.contains("admiria"), "news_lines mentions fictional Admiria")
	_check(joined_news.contains("infidelidad"), "news_lines states the fictional scandal cause")


func _test_montage_and_epilogue(data: EndingScriptData) -> void:
	_check(
		data.montage_lines.size() >= MIN_MONTAGE_LINES and data.montage_lines.size() <= MAX_MONTAGE_LINES,
		"montage_lines has between 4 and 6 lines (got %d)" % data.montage_lines.size()
	)
	for i: int in data.montage_lines.size():
		_check_subtitle_line(data.montage_lines[i], "montage_lines[%d]" % i)

	_check(data.epilogue_location == EXPECTED_LOCATION, "epilogue_location is D2")
	var joined_montage: String = " ".join(data.montage_lines)
	var lowered_montage: String = joined_montage.to_lower()
	_check(joined_montage.contains("D2"), "montage explicitly references D2 epilogue")
	_check(lowered_montage.contains("barrio"), "montage places D2 in the neighborhood")
	_check(
		lowered_montage.contains("programar") and lowered_montage.contains("herramientas"),
		"montage states inability to program without the AI tools"
	)
	_check(
		lowered_montage.contains("equipo") and (lowered_montage.contains("ni tú") or lowered_montage.contains("protagonista")),
		"montage states neither protagonist nor team can program without the tools"
	)


func _test_credits(data: EndingScriptData) -> void:
	_check(data.credits_entries.size() == REQUIRED_HANDLES.size(), "credits_entries lists all 5 contributors")
	var seen_handles: Dictionary = {}
	var seen_roles: Dictionary = {}
	for i: int in data.credits_entries.size():
		var entry: Dictionary = data.credits_entries[i]
		var role: String = str(entry.get("role", "")).strip_edges()
		var handle: String = str(entry.get("handle", "")).strip_edges()
		var area: String = str(entry.get("area", "")).strip_edges()
		_check(not role.is_empty(), "credits_entries[%d] has non-empty role" % i)
		_check(not handle.is_empty(), "credits_entries[%d] has non-empty handle" % i)
		_check(not area.is_empty(), "credits_entries[%d] has non-empty area" % i)
		seen_handles[handle] = true
		for role_code: String in REQUIRED_ROLES:
			if role.begins_with(role_code):
				seen_roles[role_code] = true

	for required_handle: String in REQUIRED_HANDLES:
		_check(seen_handles.has(required_handle), "credits includes %s" % required_handle)
	for required_role: String in REQUIRED_ROLES:
		_check(seen_roles.has(required_role), "credits includes role %s" % required_role)


func _test_disclaimer_and_duration(data: EndingScriptData) -> void:
	var lowered_disclaimer: String = data.disclaimer.to_lower()
	_check(not data.disclaimer.strip_edges().is_empty(), "disclaimer is non-empty")
	_check(
		lowered_disclaimer.contains("admiria") and lowered_disclaimer.contains("ceo") and lowered_disclaimer.contains("fictici"),
		"disclaimer clarifies Admiria and its CEO are fictional"
	)
	_check(
		data.estimated_duration_seconds > 0 and data.estimated_duration_seconds < MAX_DURATION_SECONDS,
		"estimated_duration_seconds is in 1..89 (got %d)" % data.estimated_duration_seconds
	)
	var spoken_parts: PackedStringArray = PackedStringArray([data.news_headline])
	spoken_parts.append_array(data.news_lines)
	spoken_parts.append_array(data.montage_lines)
	var word_count: int = " ".join(spoken_parts).split(" ", false).size()
	_check(
		word_count > 0 and word_count <= MAX_SPOKEN_WORDS,
		"spoken word count (%d) fits read-aloud budget under 90s" % word_count
	)


func _test_no_real_entities(data: EndingScriptData) -> void:
	var all_text_parts: PackedStringArray = PackedStringArray([
		data.news_headline,
		data.epilogue_location,
		data.disclaimer,
	])
	all_text_parts.append_array(data.news_lines)
	all_text_parts.append_array(data.montage_lines)
	var corpus: String = " ".join(all_text_parts).to_lower()

	for entity: String in FORBIDDEN_REAL_ENTITIES:
		var regex: RegEx = RegEx.new()
		var compile_err: int = regex.compile("\\b%s\\b" % entity)
		_check(compile_err == OK, "regex compiles for forbidden token '%s'" % entity)
		if compile_err == OK:
			_check(
				regex.search(corpus) == null,
				"script text contains no real company or person reference ('%s')" % entity
			)


func _check_subtitle_line(line: String, label: String) -> void:
	var trimmed: String = line.strip_edges()
	_check(not trimmed.is_empty(), "%s is non-empty" % label)
	_check(
		trimmed.count("\n") <= MAX_SUBTITLE_LINE_BREAKS,
		"%s has at most 2 explicit lines" % label
	)
	_check(
		trimmed.length() <= MAX_SUBTITLE_LENGTH,
		"%s length (%d) fits comfortably within 2 subtitle lines (<= %d)" % [label, trimmed.length(), MAX_SUBTITLE_LENGTH]
	)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: %s" % message)
