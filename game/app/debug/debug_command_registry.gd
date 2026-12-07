class_name DebugCommandRegistry
extends RefCounted
## Extensible command registry and parser for the in-game debug console.
##
## Standard for adding ("ponchando") a new command:
## ```gdscript
## registry.register(
##     "mi_comando",
##     "mi_comando <arg>",
##     "Descripcion corta de lo que hace.",
##     func(args: PackedStringArray) -> Dictionary:
##         return DebugCommandRegistry.ok("Hecho"),
##     PackedStringArray(["alias1"]),
##     "categoria",
## )
## ```
## Handlers receive `args: PackedStringArray` (without the command name) and
## return a result dictionary built with `DebugCommandRegistry.ok(msg)` or
## `DebugCommandRegistry.err(msg)`.

const DEFAULT_CATEGORY := "general"

var _commands: Dictionary[String, Dictionary] = {}
var _aliases: Dictionary[String, String] = {}


static func ok(output: String = "") -> Dictionary:
	return {"ok": true, "output": output}


static func err(output: String) -> Dictionary:
	return {"ok": false, "output": output}


## Registers a debug command. Re-registering the same name replaces it.
func register(
	cmd_name: String,
	usage: String,
	summary: String,
	handler: Callable,
	aliases: PackedStringArray = PackedStringArray(),
	category: String = DEFAULT_CATEGORY,
	completer: Callable = Callable()
) -> bool:
	var canonical := cmd_name.strip_edges().to_lower()
	if canonical.is_empty() or not handler.is_valid():
		push_warning("DebugCommandRegistry: invalid registration for '%s'" % cmd_name)
		return false
	var clean_aliases := PackedStringArray()
	for raw_alias: String in aliases:
		var alias := raw_alias.strip_edges().to_lower()
		if alias.is_empty() or alias == canonical:
			continue
		clean_aliases.append(alias)
		_aliases[alias] = canonical
	_commands[canonical] = {
		"name": canonical,
		"usage": usage.strip_edges(),
		"summary": summary.strip_edges(),
		"handler": handler,
		"aliases": clean_aliases,
		"category": category.strip_edges().to_lower() if not category.strip_edges().is_empty() else DEFAULT_CATEGORY,
		"completer": completer,
	}
	return true


## Registers a command from a specification Dictionary (`name`, `usage`, `summary`,
## `handler`, optional `aliases`, `category`, `completer`).
func register_spec(spec: Dictionary) -> bool:
	var raw_aliases: Variant = spec.get("aliases", PackedStringArray())
	var aliases := PackedStringArray()
	if raw_aliases is PackedStringArray:
		aliases = raw_aliases
	elif raw_aliases is Array:
		for item: Variant in raw_aliases:
			aliases.append(String(item))
	return register(
		String(spec.get("name", "")),
		String(spec.get("usage", spec.get("name", ""))),
		String(spec.get("summary", "")),
		spec.get("handler", Callable()) as Callable,
		aliases,
		String(spec.get("category", DEFAULT_CATEGORY)),
		spec.get("completer", Callable()) as Callable,
	)


func has_command(cmd_name: String) -> bool:
	return not _resolve_name(cmd_name).is_empty()


func get_command_names() -> PackedStringArray:
	var names := PackedStringArray()
	for key: String in _commands.keys():
		names.append(key)
	names.sort()
	return names


## Parses and executes a command line string.
func execute(line: String) -> Dictionary:
	var tokens := tokenize(line)
	if tokens.is_empty():
		return ok("")
	var raw_cmd := tokens[0].to_lower()
	var canonical := _resolve_name(raw_cmd)
	if canonical.is_empty():
		return err("Comando desconocido: '%s'. Escribe 'help' para ver la lista." % raw_cmd)
	var args := PackedStringArray()
	for i: int in range(1, tokens.size()):
		args.append(tokens[i])
	var entry: Dictionary = _commands[canonical]
	var handler: Callable = entry["handler"]
	var result: Variant = handler.call(args)
	if result is Dictionary and result.has("ok") and result.has("output"):
		return result
	return ok(str(result))


## Returns autocomplete candidates for the current input line.
func complete(line: String) -> PackedStringArray:
	var ends_with_space := not line.is_empty() and (line.ends_with(" ") or line.ends_with("\t"))
	var tokens := tokenize(line)
	var results := PackedStringArray()
	if tokens.is_empty():
		return get_command_names()
	if tokens.size() == 1 and not ends_with_space:
		var prefix := tokens[0].to_lower()
		var candidates: Array[String] = []
		for key: String in _commands.keys():
			if key.begins_with(prefix):
				candidates.append(key)
		for alias: String in _aliases.keys():
			if alias.begins_with(prefix) and not candidates.has(alias):
				candidates.append(alias)
		candidates.sort()
		for item: String in candidates:
			results.append(item)
		return results

	var canonical := _resolve_name(tokens[0].to_lower())
	if canonical.is_empty():
		return results
	var completer: Callable = _commands[canonical]["completer"]
	if not completer.is_valid():
		return results
	var args := PackedStringArray()
	for i: int in range(1, tokens.size()):
		args.append(tokens[i])
	if ends_with_space:
		args.append("")
	var raw_options: Variant = completer.call(args)
	var options: Array[String] = []
	if raw_options is PackedStringArray:
		for item: String in raw_options:
			options.append(item)
	elif raw_options is Array:
		for item: Variant in raw_options:
			options.append(String(item))
	var current := args[args.size() - 1].to_lower() if not args.is_empty() else ""
	var prefix_tokens := PackedStringArray()
	prefix_tokens.append(tokens[0])
	for i: int in range(1, tokens.size() - (0 if ends_with_space else 1)):
		prefix_tokens.append(tokens[i])
	var head := " ".join(prefix_tokens)
	options.sort()
	for opt: String in options:
		if current.is_empty() or opt.to_lower().begins_with(current):
			results.append("%s %s" % [head, opt])
	return results


## Returns live prediction entries (`{insert, label, hint}`) for the current input line.
func predict(line: String, limit: int = 8) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if line.strip_edges().is_empty() or limit <= 0:
		return entries
	var ends_with_space := line.ends_with(" ") or line.ends_with("\t")
	var tokens := tokenize(line)
	if tokens.is_empty():
		return entries

	if tokens.size() == 1 and not ends_with_space:
		var query := tokens[0].to_lower()
		var prefix_cmds: Array[String] = []
		var sub_cmds: Array[String] = []
		for key: String in _commands.keys():
			if key.begins_with(query):
				prefix_cmds.append(key)
			elif key.contains(query):
				sub_cmds.append(key)
		prefix_cmds.sort()
		sub_cmds.sort()

		var seen: Dictionary[String, bool] = {}
		for key: String in prefix_cmds:
			var cmd: Dictionary = _commands[key]
			entries.append({"insert": key, "label": String(cmd["usage"]), "hint": String(cmd["summary"])})
			seen[key] = true
			if entries.size() >= limit:
				return entries

		var alias_keys: Array[String] = []
		for alias: String in _aliases.keys():
			if alias.begins_with(query):
				alias_keys.append(alias)
		alias_keys.sort()
		for alias: String in alias_keys:
			var target: String = _aliases[alias]
			if seen.has(target):
				continue
			var cmd: Dictionary = _commands[target]
			entries.append({"insert": alias, "label": "%s -> %s" % [alias, String(cmd["usage"])], "hint": String(cmd["summary"])})
			seen[target] = true
			if entries.size() >= limit:
				return entries

		for key: String in sub_cmds:
			if seen.has(key):
				continue
			var cmd: Dictionary = _commands[key]
			entries.append({"insert": key, "label": String(cmd["usage"]), "hint": String(cmd["summary"])})
			seen[key] = true
			if entries.size() >= limit:
				return entries
		return entries

	var canonical := _resolve_name(tokens[0].to_lower())
	if canonical.is_empty():
		return entries
	var cmd: Dictionary = _commands[canonical]
	var completer: Callable = cmd["completer"]
	var args := PackedStringArray()
	for i: int in range(1, tokens.size()):
		args.append(tokens[i])
	if ends_with_space:
		args.append("")
	var current := args[args.size() - 1].to_lower() if not args.is_empty() else ""
	var prefix_tokens := PackedStringArray()
	prefix_tokens.append(tokens[0])
	for i: int in range(1, tokens.size() - (0 if ends_with_space else 1)):
		prefix_tokens.append(tokens[i])
	var head := " ".join(prefix_tokens)

	if completer.is_valid():
		var raw_options: Variant = completer.call(args)
		var prefix_opts: Array[String] = []
		var sub_opts: Array[String] = []
		var all_opts: Array[String] = []
		if raw_options is PackedStringArray:
			for item: String in raw_options:
				all_opts.append(item)
		elif raw_options is Array:
			for item: Variant in raw_options:
				all_opts.append(String(item))
		all_opts.sort()
		for opt: String in all_opts:
			var low := opt.to_lower()
			if current.is_empty() or low.begins_with(current):
				prefix_opts.append(opt)
			elif low.contains(current):
				sub_opts.append(opt)
		for opt: String in prefix_opts + sub_opts:
			entries.append({
				"insert": "%s %s" % [head, opt],
				"label": opt,
				"hint": String(cmd["usage"]),
			})
			if entries.size() >= limit:
				return entries

	if entries.is_empty():
		entries.append({
			"insert": "",
			"label": String(cmd["usage"]),
			"hint": String(cmd["summary"]),
		})
	return entries


## Formats help for all commands grouped by category, or details for one command.
func format_help(topic: String = "") -> String:
	var clean_topic := topic.strip_edges().to_lower()
	if not clean_topic.is_empty():
		var canonical := _resolve_name(clean_topic)
		if canonical.is_empty():
			return "No existe el comando '%s'." % topic
		var entry: Dictionary = _commands[canonical]
		var lines := PackedStringArray([
			"%s [%s]" % [entry["usage"], entry["category"]],
			"  %s" % entry["summary"],
		])
		var aliases: PackedStringArray = entry["aliases"]
		if not aliases.is_empty():
			lines.append("  Aliases: %s" % ", ".join(aliases))
		return "\n".join(lines)

	var by_category: Dictionary[String, Array] = {}
	for key: String in _commands.keys():
		var entry: Dictionary = _commands[key]
		var cat: String = entry["category"]
		if not by_category.has(cat):
			by_category[cat] = []
		by_category[cat].append(entry)
	var categories: Array[String] = []
	for cat: String in by_category.keys():
		categories.append(cat)
	categories.sort()
	var lines := PackedStringArray(["Comandos disponibles (help <comando> para detalles):"])
	for cat: String in categories:
		lines.append("[%s]" % cat)
		var items: Array = by_category[cat]
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
		for entry: Dictionary in items:
			var aliases: PackedStringArray = entry["aliases"]
			var alias_text := " (%s)" % ", ".join(aliases) if not aliases.is_empty() else ""
			lines.append("  %-28s %s%s" % [entry["usage"], entry["summary"], alias_text])
	return "\n".join(lines)


## Splits a command line into arguments, supporting single and double quotes.
static func tokenize(line: String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var current := ""
	var in_quote := ""
	var has_token := false
	var i := 0
	var length := line.length()
	while i < length:
		var ch := line.substr(i, 1)
		if in_quote.is_empty():
			if ch == " " or ch == "\t":
				if has_token:
					tokens.append(current)
					current = ""
					has_token = false
			elif ch == "\"" or ch == "'":
				in_quote = ch
				has_token = true
			else:
				current += ch
				has_token = true
		else:
			if ch == "\\" and i + 1 < length:
				i += 1
				current += line.substr(i, 1)
			elif ch == in_quote:
				in_quote = ""
			else:
				current += ch
		i += 1
	if has_token:
		tokens.append(current)
	return tokens


## Parses a currency amount in lukas or palos into base integer lukas.
## Examples: "5000" -> 5000, "-80" -> -80, "5p" -> 5000, "1,5p" -> 1500, "200lukas" -> 200.
static func parse_lukas(token: String) -> Dictionary:
	var raw := token.strip_edges().to_lower().replace("_", "")
	if raw.is_empty():
		return {"ok": false, "value": 0, "error": "Monto vacío."}
	var multiplier := 1.0
	for suffix: String in ["palos", "palo", "p"]:
		if raw.ends_with(suffix):
			multiplier = float(CurrencyFormat.LUKAS_PER_PALO)
			raw = raw.substr(0, raw.length() - suffix.length())
			break
	if multiplier == 1.0:
		for suffix: String in ["lukas", "luka", "lucas", "luca", "l"]:
			if raw.ends_with(suffix):
				raw = raw.substr(0, raw.length() - suffix.length())
				break
	if raw.is_empty():
		return {"ok": false, "value": 0, "error": "Monto inválido: '%s'." % token}
	var normalized := raw.replace(",", ".")
	if normalized.begins_with("+"):
		normalized = normalized.substr(1)
	if multiplier == 1.0:
		if not normalized.is_valid_int():
			return {"ok": false, "value": 0, "error": "Monto inválido en lukas: '%s'." % token}
		return {"ok": true, "value": normalized.to_int(), "error": ""}
	if not normalized.is_valid_float():
		return {"ok": false, "value": 0, "error": "Monto inválido en palos: '%s'." % token}
	return {"ok": true, "value": roundi(normalized.to_float() * multiplier), "error": ""}


static func parse_int(token: String) -> Dictionary:
	var raw := token.strip_edges()
	if raw.begins_with("+"):
		raw = raw.substr(1)
	if not raw.is_valid_int():
		return {"ok": false, "value": 0, "error": "Se esperaba un entero, recibido '%s'." % token}
	return {"ok": true, "value": raw.to_int(), "error": ""}


static func parse_float(token: String) -> Dictionary:
	var raw := token.strip_edges().replace(",", ".")
	if raw.begins_with("+"):
		raw = raw.substr(1)
	if not raw.is_valid_float():
		return {"ok": false, "value": 0.0, "error": "Se esperaba un número, recibido '%s'." % token}
	return {"ok": true, "value": raw.to_float(), "error": ""}


func _resolve_name(name: String) -> String:
	var clean := name.strip_edges().to_lower()
	if _commands.has(clean):
		return clean
	return _aliases.get(clean, "")
