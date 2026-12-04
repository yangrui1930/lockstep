extends RefCounted
## All levels of the game, in play order, loaded once from data/levels/.
## World files are listed here (not discovered by listing the folder) so the
## order is explicit and exported builds don't depend on directory listing.

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")

const WORLDS: Array[Dictionary] = [
	{"file": "res://data/levels/world1.txt", "name": "Lockstep"},
	{"file": "res://data/levels/world2.txt", "name": "Pressure"},
	{"file": "res://data/levels/world3.txt", "name": "Mirror"},
	{"file": "res://data/levels/world4.txt", "name": "Swap"},
	{"file": "res://data/levels/world5.txt", "name": "Fall"},
]

static var _levels: Array = []
static var _world_of: PackedInt32Array = PackedInt32Array()
static var _errors: PackedStringArray = []
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	for w in WORLDS.size():
		var path: String = WORLDS[w]["file"]
		if not FileAccess.file_exists(path):
			continue
		var res: LevelParser.ParseResult = LevelParser.parse(FileAccess.get_file_as_string(path), path)
		_errors.append_array(res.errors)
		for level in res.levels:
			_levels.append(level)
			_world_of.append(w)


static func all() -> Array:
	_ensure_loaded()
	return _levels


static func count() -> int:
	_ensure_loaded()
	return _levels.size()


static func get_level(index: int) -> Level:
	_ensure_loaded()
	return _levels[index]


static func world_of(index: int) -> int:
	_ensure_loaded()
	return _world_of[index]


static func index_of(id: String) -> int:
	_ensure_loaded()
	for i in _levels.size():
		if _levels[i].id == id:
			return i
	return -1


static func errors() -> PackedStringArray:
	_ensure_loaded()
	return _errors


## Levels of world `w` as global indexes.
static func indexes_in_world(w: int) -> PackedInt32Array:
	_ensure_loaded()
	var out := PackedInt32Array()
	for i in _levels.size():
		if _world_of[i] == w:
			out.append(i)
	return out
