extends SceneTree
## Headless validation test for narrative cinematic scripts (#194).
##
## Run with:
##   godot --headless --path . -s res://game/content/narrative/tests/test_cinematic_scripts.gd

const INTRO_SCRIPT_PATH: String = "res://game/content/narrative/intro_script.tres"
const ASERRADOR_SCRIPT_PATH: String = "res://game/content/narrative/aserrador_story_script.tres"

const MAX_LINES_PER_SUBTITLE: int = 2
const MAX_CHARS_PER_SUBTITLE: int = 110
const MAX_CHARS_PER_LINE: int = 60
const MAX_DURATION_SECONDS: int = 90
const MAX_WORDS_FOR_READ_ALOUD: int = 220
## The tale (S04) paraphrases the motif of Jesús del Corral's tale in 15 original
## beats (~70 s), with no verbatim dialogue and no regional epithets (NAR-007, NAR-022,
## GDD-D7 / T-538).
const TALE_MAX_LINES_PER_SUBTITLE: int = 2
const TALE_MAX_CHARS_PER_SUBTITLE: int = 110
const TALE_MAX_DURATION_SECONDS: int = 90
const TALE_MAX_WORDS_FOR_READ_ALOUD: int = 260

const FORBIDDEN_REAL_ENTITIES: PackedStringArray = [
	"nvidia",
	"google",
	"microsoft",
	"meta",
	"facebook",
	"amazon",
	"apple",
	"openai",
	"anthropic",
	"chatgpt",
	"claude",
	"copilot",
	"cursor",
	"globant",
	"rappi",
	"bancolombia",
	"accenture",
	"oracle",
	"tesla",
	"ibm",
	"linkedin",
	"tiktok",
	"spotify",
	"slack",
	"teams",
	"whatsapp",
	"alkosto",
	"exito",
	"éxito",
	"d1",
	"ara",
]

const FORBIDDEN_REGIONAL_STEREOTYPES: PackedStringArray = [
	"paisa",
	"costeño",
	"rolo",
	"cachaco",
	"pastuso",
	"santandereano",
	"valluno",
	"boyacense",
	"llanero",
]

## Verbatim tale dialogue and regional epithets forbidden by NAR-007, NAR-022, and GDD-D7 (T-538 / A25-017).
const ASERRADOR_DENYLIST: PackedStringArray = [
	"indio de boyacá",
	"indio de boyaca",
	"boyacá",
	"boyaca",
	"pobre indio",
	"yo se las asierro",
	"aserrador graduado",
	"guerra del 85",
	"aquí no se necesitan peones",
	"yo apenas soy peón",
	"que pase el aserrador",
	"es usted de abajo o de arriba",
	"enséñeme a aserrar",
	"sin llegar a ser aserrador",
	"doce reales",
	"quince bueyes",
	"guabinas",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var intro: CinematicScriptData = _load_script(INTRO_SCRIPT_PATH, "intro_script")
	var aserrador: CinematicScriptData = _load_script(ASERRADOR_SCRIPT_PATH, "aserrador_story_script")

	if intro != null:
		_validate_common(intro, "intro_script", &"S01", MAX_LINES_PER_SUBTITLE, MAX_CHARS_PER_SUBTITLE, MAX_DURATION_SECONDS, MAX_WORDS_FOR_READ_ALOUD, true)
		_validate_intro_content(intro)

	if aserrador != null:
		_validate_common(aserrador, "aserrador_story_script", &"S04", TALE_MAX_LINES_PER_SUBTITLE, TALE_MAX_CHARS_PER_SUBTITLE, TALE_MAX_DURATION_SECONDS, TALE_MAX_WORDS_FOR_READ_ALOUD, true)
		_validate_aserrador_content(aserrador)

	if _failures == 0:
		print("PASS test_cinematic_scripts")
	else:
		printerr("FAIL test_cinematic_scripts: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _load_script(path: String, label: String) -> CinematicScriptData:
	var loaded: Resource = load(path)
	_check(loaded != null, "%s loads cleanly from %s" % [label, path])
	_check(loaded is CinematicScriptData, "%s is an instance of CinematicScriptData" % label)
	return loaded as CinematicScriptData


func _validate_common(script_data: CinematicScriptData, label: String, expected_scene: StringName,
		max_lines: int, max_chars: int, max_duration: int, max_words: int, check_regional_terms: bool) -> void:
	_check(not String(script_data.id).strip_edges().is_empty(), "%s has non-empty id" % label)
	_check(not script_data.title.strip_edges().is_empty(), "%s has non-empty title" % label)
	_check(script_data.scene_code == expected_scene, "%s scene_code matches %s" % [label, expected_scene])
	_check(not script_data.rights_note.strip_edges().is_empty(), "%s has non-empty rights_note" % label)
	_check(script_data.is_provisional, "%s is marked provisional pending R5 sign-off" % label)
	_check(
		script_data.estimated_duration_seconds > 0 and script_data.estimated_duration_seconds < max_duration,
		"%s estimated_duration_seconds (%d) is in (0, %d)" % [label, script_data.estimated_duration_seconds, max_duration]
	)
	_check(script_data.subtitles.size() > 0, "%s has non-empty subtitles" % label)

	var total_words: int = 0
	for index: int in range(script_data.subtitles.size()):
		var card: String = script_data.subtitles[index]
		var trimmed: String = card.strip_edges()
		_check(not trimmed.is_empty(), "%s subtitle[%d] is non-empty" % [label, index])
		_check(
			card.length() <= max_chars,
			"%s subtitle[%d] length (%d) <= %d" % [label, index, card.length(), max_chars]
		)
		var lines: PackedStringArray = card.split("\n")
		_check(
			lines.size() <= max_lines,
			"%s subtitle[%d] has at most %d lines (got %d)" % [label, index, max_lines, lines.size()]
		)
		for line_index: int in range(lines.size()):
			var line: String = lines[line_index]
			_check(not line.strip_edges().is_empty(), "%s subtitle[%d] line[%d] is non-empty" % [label, index, line_index])
			_check(
				line.length() <= MAX_CHARS_PER_LINE,
				"%s subtitle[%d] line[%d] length (%d) <= %d" % [label, index, line_index, line.length(), MAX_CHARS_PER_LINE]
			)
		total_words += _count_words(card)

	_check(
		total_words > 0 and total_words <= max_words,
		"%s total word count (%d) fits the read-aloud budget (<= %d)" % [label, total_words, max_words]
	)

	var full_text_lower: String = _join_subtitles_lower(script_data.subtitles)
	for entity: String in FORBIDDEN_REAL_ENTITIES:
		_check(
			not _contains_word(full_text_lower, entity),
			"%s subtitles do not mention real company/brand '%s'" % [label, entity]
		)
	for stereotype: String in (FORBIDDEN_REGIONAL_STEREOTYPES if check_regional_terms else PackedStringArray()):
		_check(
			not _contains_word(full_text_lower, stereotype),
			"%s subtitles do not contain regional stereotype term '%s'" % [label, stereotype]
		)


func _validate_intro_content(intro: CinematicScriptData) -> void:
	var text: String = _join_subtitles_lower(intro.subtitles)
	_check(
		text.contains("recién graduado de ingeniería de sistemas"),
		"intro mentions recent Systems Engineering graduate (NAR-015)"
	)
	_check(text.contains("veinteañero"), "intro mentions protagonist is in their twenties (NAR-015)")
	_check(text.contains("experiencia laboral"), "intro says he had no work experience (NAR-015, user 6/12)")
	_check(text.contains("explotación laboral"), "intro explains labor exploitation (NAR-004)")
	_check(text.contains("renuncio"), "intro shows protagonist resignation (NAR-004)")
	_check(text.contains("exjefe"), "intro includes the former boss archetype (NAR-016)")
	_check(
		_contains_word(text, "ia") and text.contains("tecnología"),
		"intro explains dependence on AI tools and technology (NAR-004)"
	)


func _validate_aserrador_content(aserrador: CinematicScriptData) -> void:
	var text: String = _join_subtitles_lower(aserrador.subtitles).replace("\n", " ")
	var rights_lower: String = aserrador.rights_note.to_lower()
	_check(
		aserrador.subtitles.size() == 15,
		"aserrador keeps 15 subtitle beats matching S04 (got %d)" % aserrador.subtitles.size()
	)
	for fragment: String in ASERRADOR_DENYLIST:
		_check(
			not text.contains(fragment),
			"aserrador paraphrase excludes denylisted fragment '%s' (NAR-007 / NAR-022 / GDD-D7)" % fragment
		)
	_check(
		not text.contains("\""),
		"aserrador paraphrase contains no verbatim quoted dialogue (NAR-007 / GDD-D7)"
	)
	var motif_markers: PackedStringArray = [
		"tablas",
		"compañero",
		"orilla",
		"aserrador",
		"aserrín",
		"aprender",
	]
	var last: int = -1
	for marker: String in motif_markers:
		var at: int = text.find(marker)
		_check(at > last, "aserrador paraphrase preserves motif beat '%s' in order" % marker)
		last = maxi(at, last)
	_check(
		rights_lower.contains("jesús del corral"),
		"aserrador rights_note attributes motif inspiration to Jesús del Corral (REL-007 / OQ-49)"
	)
	_check(
		rights_lower.contains("paráfrasis original") and rights_lower.contains("gdd-d7") and rights_lower.contains("oq-49"),
		"aserrador rights_note records original paraphrase status per GDD-D7 and OQ-49"
	)
	_check(
		not rights_lower.contains("literal") and not rights_lower.contains("uso interno"),
		"aserrador rights_note removes contradictory literal/internal-use claims (A25-017)"
	)


func _join_subtitles_lower(subtitles: PackedStringArray) -> String:
	return "\n".join(subtitles).to_lower()


func _extract_words(text: String) -> PackedStringArray:
	var regex := RegEx.new()
	regex.compile("[\\p{L}\\p{N}]+")
	var words := PackedStringArray()
	for match_result: RegExMatch in regex.search_all(text):
		words.append(match_result.get_string())
	return words


func _count_words(text: String) -> int:
	return _extract_words(text).size()


func _contains_word(haystack: String, needle: String) -> bool:
	return _extract_words(haystack).has(needle)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
