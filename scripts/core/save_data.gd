extends RefCounted
## Player progress and settings, plus the unlock rule. Pure data: the Progress
## autoload reads/writes it to user://save.json.
##
## Unlock rule (docs/design/GDD.md "解锁"): level n is open when n == 0, or level
## n-1 or n-2 is solved, so a stuck player can skip one level.

const VERSION := 2

## Level id -> fewest moves the player solved it in.
var best: Dictionary = {}
## Level id -> fewest moves without using a hint. Only these count as "perfect".
var clean_best: Dictionary = {}
var master_volume: float = 0.8
var music_volume: float = 0.6
var sfx_volume: float = 0.8
var fullscreen: bool = false
## Write a local play log (user://playlog.jsonl) used to tune level order.
var record_play: bool = true
## "auto" (follow the system), "en" or "zh".
var language: String = "auto"


func is_solved(id: String) -> bool:
	return best.has(id)


## Records a solve. Returns true if it is a new best for that level.
## A solve that used a hint updates `best` but not `clean_best`.
func record(id: String, moves: int, hinted: bool = false) -> bool:
	if moves <= 0:
		return false
	if not hinted and (not clean_best.has(id) or clean_best[id] > moves):
		clean_best[id] = moves
	if best.has(id) and best[id] <= moves:
		return false
	best[id] = moves
	return true


## Solved in par moves without a hint.
func is_perfect(id: String, par: int) -> bool:
	return clean_best.has(id) and clean_best[id] <= par


## `ids` are all level ids in play order.
func is_unlocked(index: int, ids: PackedStringArray) -> bool:
	if index <= 0:
		return true
	if index >= ids.size():
		return false
	if is_solved(ids[index - 1]):
		return true
	return index >= 2 and is_solved(ids[index - 2])


## First unsolved, unlocked level (where "Continue" goes); the last level if all solved.
func next_level(ids: PackedStringArray) -> int:
	for i in ids.size():
		if not is_solved(ids[i]) and is_unlocked(i, ids):
			return i
	return maxi(0, ids.size() - 1)


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"best": best.duplicate(),
		"clean_best": clean_best.duplicate(),
		"settings": {
			"master_volume": master_volume,
			"music_volume": music_volume,
			"sfx_volume": sfx_volume,
			"fullscreen": fullscreen,
			"record_play": record_play,
			"language": language,
		},
	}


func to_json() -> String:
	return JSON.stringify(to_dict(), "  ")


## Builds save data from parsed JSON. Anything missing or of the wrong type keeps
## its default, so a damaged file never crashes the game or loses the rest.
static func from_dict(d: Variant) -> RefCounted:
	var s: RefCounted = (load("res://scripts/core/save_data.gd") as GDScript).new()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	_read_moves(d.get("best", {}), s.best)
	if d.has("clean_best"):
		_read_moves(d["clean_best"], s.clean_best)
	else:
		s.clean_best = s.best.duplicate()  # version 1 saves had no hints
	var st: Variant = d.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		s.master_volume = _volume(st.get("master_volume"), s.master_volume)
		s.music_volume = _volume(st.get("music_volume"), s.music_volume)
		s.sfx_volume = _volume(st.get("sfx_volume"), s.sfx_volume)
		if typeof(st.get("fullscreen")) == TYPE_BOOL:
			s.fullscreen = st["fullscreen"]
		if typeof(st.get("language")) == TYPE_STRING:
			s.language = st["language"]
		if typeof(st.get("record_play")) == TYPE_BOOL:
			s.record_play = st["record_play"]
	return s


static func from_json(text: String) -> RefCounted:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK:
		return from_dict(null)
	return from_dict(json.data)


## Reads a save file; a missing or unreadable file gives default data.
static func load_file(path: String) -> RefCounted:
	if not FileAccess.file_exists(path):
		return from_dict(null)
	return from_json(FileAccess.get_file_as_string(path))


## Writes to a temporary file first, then renames it over the old one, so a crash
## mid-write can't leave a half-written save.
func save_file(path: String) -> Error:
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(to_json())
	f.close()
	return DirAccess.rename_absolute(tmp_path, path)


static func _read_moves(src: Variant, dst: Dictionary) -> void:
	if typeof(src) != TYPE_DICTIONARY:
		return
	for id in src:
		var v: Variant = src[id]
		if typeof(id) == TYPE_STRING and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v > 0:
			dst[id] = int(v)


static func _volume(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return clampf(float(v), 0.0, 1.0)
	return fallback
