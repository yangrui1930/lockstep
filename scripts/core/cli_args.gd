extends RefCounted
## Parses user command-line args (the part after `--`) into a Dictionary:
##   ["--scene=res://a.tscn", "--verbose"] -> {"scene": "res://a.tscn", "verbose": "true"}
## Arguments that don't start with `--` are ignored. Values are always Strings.
## No class_name on purpose: the test runner preloads it, so it works before the
## global class cache exists (fresh clone).


static func parse(args: PackedStringArray) -> Dictionary:
	var result: Dictionary = {}
	for arg in args:
		if not arg.begins_with("--"):
			continue
		var body: String = arg.substr(2)
		var eq: int = body.find("=")
		var key: String = body if eq == -1 else body.substr(0, eq)
		if key.is_empty():
			continue
		result[key] = "true" if eq == -1 else body.substr(eq + 1)
	return result
