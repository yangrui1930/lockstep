extends RefCounted
## Reads the level text format (docs/design/level-format.md) into Level objects.
##
##   ; comment
##   level 1-2 Offset
##   par 5
##   mirror            (optional)
##   ########
##   #A..a#.#
##   #B....b#
##   ########
##
## A level's map ends at a blank line, a comment, or the next `level` line.

const Level = preload("res://scripts/core/level.gd")

## Map characters -> [tile, group]. Starts and goals sit on floor.
const LEGEND := {
	"#": [Level.Tile.WALL, 0],
	".": [Level.Tile.FLOOR, 0],
	" ": [Level.Tile.VOID, 0],
	"A": [Level.Tile.FLOOR, 0],
	"B": [Level.Tile.FLOOR, 0],
	"a": [Level.Tile.FLOOR, 0],
	"b": [Level.Tile.FLOOR, 0],
	"x": [Level.Tile.PIT, 0],
	"s": [Level.Tile.SWAP, 0],
	"p": [Level.Tile.PLATE, 1],
	"q": [Level.Tile.PLATE, 2],
	"P": [Level.Tile.DOOR, 1],
	"Q": [Level.Tile.DOOR, 2],
}


class ParseResult:
	extends RefCounted
	var levels: Array = []
	var errors: PackedStringArray = []


static func is_map_row(line: String) -> bool:
	if line.strip_edges().is_empty():
		return false
	for ch in line:
		if not LEGEND.has(ch):
			return false
	return true


static func parse(text: String, source: String = "<text>") -> ParseResult:
	var result := ParseResult.new()
	var lines: PackedStringArray = text.replace("\r", "").split("\n")
	var header: Dictionary = {}
	var rows: PackedStringArray = []
	var header_line: int = 0
	for n in lines.size():
		var line: String = lines[n]
		var stripped: String = line.strip_edges()
		var starts_level: bool = stripped.begins_with("level ") or stripped == "level"
		var ends_map: bool = stripped.is_empty() or stripped.begins_with(";") or starts_level
		if not rows.is_empty() and ends_map:
			_finish(result, header, rows, source, header_line)
			header = {}
			rows = []
		if stripped.is_empty() or stripped.begins_with(";"):
			continue
		if starts_level:
			var parts: PackedStringArray = stripped.split(" ", false, 2)
			header = {"id": parts[1] if parts.size() > 1 else "", "title": parts[2] if parts.size() > 2 else ""}
			header_line = n + 1
			continue
		if header.is_empty():
			result.errors.append("%s:%d: text outside a level: '%s'" % [source, n + 1, line])
			continue
		if rows.is_empty() and stripped.begins_with("par "):
			header["par"] = stripped.substr(4).strip_edges()
		elif rows.is_empty() and stripped == "mirror":
			header["mirror"] = true
		elif is_map_row(line.rstrip(" \t")):
			rows.append(line.rstrip(" \t"))
		else:
			result.errors.append("%s:%d: unknown line in level '%s': '%s'" % [source, n + 1, header.get("id", "?"), line])
	if not rows.is_empty():
		_finish(result, header, rows, source, header_line)
	return result


static func _finish(result: ParseResult, header: Dictionary, rows: PackedStringArray, source: String, line_no: int) -> void:
	var where := "%s:%d (level '%s')" % [source, line_no, header.get("id", "?")]
	var level := Level.new()
	level.id = header.get("id", "")
	level.title = header.get("title", "")
	level.mirror = header.get("mirror", false)
	if level.id.is_empty():
		result.errors.append("%s: level has no id" % where)
		return
	if header.has("par"):
		var par_text: String = header["par"]
		if not par_text.is_valid_int():
			result.errors.append("%s: par is not an integer: '%s'" % [where, par_text])
			return
		level.par = par_text.to_int()
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	level.width = width
	level.height = rows.size()
	level.tiles.resize(width * rows.size())
	level.groups.resize(width * rows.size())
	var counts := {"A": 0, "B": 0, "a": 0, "b": 0}
	for y in rows.size():
		var row: String = rows[y]
		for x in width:
			var ch: String = row[x] if x < row.length() else " "
			var i: int = y * width + x
			var entry: Array = LEGEND[ch]
			level.tiles[i] = entry[0]
			level.groups[i] = entry[1]
			match ch:
				"A":
					level.start_a = i
				"B":
					level.start_b = i
				"a":
					level.goal_a = i
				"b":
					level.goal_b = i
			if counts.has(ch):
				counts[ch] += 1
	for key in counts:
		if counts[key] != 1:
			result.errors.append("%s: needs exactly one '%s', found %d" % [where, key, counts[key]])
			return
	level.rebuild_indexes()
	for door in level.doors:
		var has_plate := false
		for plate in level.plates:
			if level.groups[plate] == level.groups[door]:
				has_plate = true
		if not has_plate:
			result.errors.append("%s: door at %s has no plate of its group" % [where, level.pos_of(door)])
			return
	result.levels.append(level)


## Rewrites the `par` line of each level whose id is in `pars` ({id: int}),
## inserting one after the `level` line if missing. Everything else is kept.
static func with_pars(text: String, pars: Dictionary) -> String:
	var lines: PackedStringArray = text.replace("\r", "").split("\n")
	var out: PackedStringArray = []
	var current := ""
	var i := 0
	while i < lines.size():
		var line: String = lines[i]
		var stripped: String = line.strip_edges()
		if stripped.begins_with("level "):
			var parts: PackedStringArray = stripped.split(" ", false, 2)
			current = parts[1] if parts.size() > 1 else ""
			out.append(line)
			if pars.has(current):
				out.append("par %d" % pars[current])
				# Drop an existing par line right after the header (possibly after `mirror`).
				var j := i + 1
				while j < lines.size() and (lines[j].strip_edges().begins_with("par ") or lines[j].strip_edges() == "mirror"):
					if lines[j].strip_edges() == "mirror":
						out.append(lines[j])
					j += 1
				i = j
				continue
		out.append(line)
		i += 1
	return "\n".join(out)
