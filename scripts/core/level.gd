extends RefCounted
## One puzzle: the static board plus where the pieces start and end.
## Cells are indexed i = y * width + x. Pure data; the rules live in rules.gd.
## No class_name: scripts preload this file (works before the class cache exists).

enum Tile { VOID, FLOOR, WALL, PIT, SWAP, PLATE, DOOR }

## Direction indices, clockwise from up. Used everywhere a move is stored.
const UP := 0
const RIGHT := 1
const DOWN := 2
const LEFT := 3
const DIR_VECTORS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIR_LETTERS := "URDL"

var id: String = ""
var title: String = ""
var width: int = 0
var height: int = 0
var tiles: PackedByteArray = PackedByteArray()
## Plate/door group per cell: 1 or 2 for plates and doors, 0 elsewhere.
var groups: PackedByteArray = PackedByteArray()
var start_a: int = -1
var start_b: int = -1
var goal_a: int = -1
var goal_b: int = -1
## Piece B moves left when you press right, and right when you press left.
var mirror: bool = false
## Optimal number of moves as written in the level file; -1 if missing.
var par: int = -1
var plates: PackedInt32Array = PackedInt32Array()
var doors: PackedInt32Array = PackedInt32Array()


func cell_count() -> int:
	return width * height


func index_of(pos: Vector2i) -> int:
	return pos.y * width + pos.x


func pos_of(index: int) -> Vector2i:
	return Vector2i(index % width, index / width)


func tile_at(index: int) -> int:
	return tiles[index]


## The cell next to `index` in direction `dir`, or -1 when that is off the board.
func neighbor(index: int, dir: int) -> int:
	var p: Vector2i = pos_of(index) + DIR_VECTORS[dir]
	if p.x < 0 or p.y < 0 or p.x >= width or p.y >= height:
		return -1
	return index_of(p)


func has_tile(tile: int) -> bool:
	return tiles.has(tile)


## Returns a copy whose tiles of type `from` are replaced by `to` (used by the
## "is this mechanic necessary?" checks). Plates/doors lose their group if replaced.
func with_tiles_replaced(from: int, to: int) -> RefCounted:
	var copy: RefCounted = duplicate_level()
	for i in copy.tiles.size():
		if copy.tiles[i] == from:
			copy.tiles[i] = to
			copy.groups[i] = 0
	copy.rebuild_indexes()
	return copy


func duplicate_level() -> RefCounted:
	var copy: RefCounted = get_script().new()
	copy.id = id
	copy.title = title
	copy.width = width
	copy.height = height
	copy.tiles = tiles.duplicate()
	copy.groups = groups.duplicate()
	copy.start_a = start_a
	copy.start_b = start_b
	copy.goal_a = goal_a
	copy.goal_b = goal_b
	copy.mirror = mirror
	copy.par = par
	copy.rebuild_indexes()
	return copy


## Recomputes the plate and door lists from `tiles`.
func rebuild_indexes() -> void:
	plates = PackedInt32Array()
	doors = PackedInt32Array()
	for i in tiles.size():
		if tiles[i] == Tile.PLATE:
			plates.append(i)
		elif tiles[i] == Tile.DOOR:
			doors.append(i)


## Converts a move list (direction indices) to a string like "RRDL".
static func moves_to_string(moves: PackedByteArray) -> String:
	var s := ""
	for m in moves:
		s += DIR_LETTERS[m]
	return s


static func string_to_moves(text: String) -> PackedByteArray:
	var out := PackedByteArray()
	for ch in text:
		var d: int = DIR_LETTERS.find(ch)
		if d >= 0:
			out.append(d)
	return out
