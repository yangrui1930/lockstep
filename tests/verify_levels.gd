extends SceneTree
## Level gate, run by tools/check.sh. For every level in data/levels/:
##   - it parses without errors;
##   - the solver proves it solvable, and its stored `par` equals the optimal move count;
##   - it only uses mechanics of its own world or earlier ones;
## and for each mechanic, the level where it first appears can't be solved without it
## (docs/decisions/0003-worlds-and-mechanics.md).
## Exit code 0 when everything holds.

const Level = preload("res://scripts/core/level.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Solver = preload("res://scripts/core/solver.gd")

## Mechanic -> world (index) that introduces it.
const MECHANIC_WORLD := {"doors": 1, "mirror": 2, "swap": 3, "pits": 4}


func _initialize() -> void:
	var problems: PackedStringArray = []
	problems.append_array(LevelLibrary.errors())
	var seen_ids := {}
	var first_use := {}
	for i in LevelLibrary.count():
		var lv: Level = LevelLibrary.get_level(i)
		var world: int = LevelLibrary.world_of(i)
		if seen_ids.has(lv.id):
			problems.append("%s: duplicate level id" % lv.id)
		seen_ids[lv.id] = true
		var sol := Solver.solve(lv)
		if not sol.solvable:
			problems.append("%s: unsolvable" % lv.id)
			continue
		if lv.par != sol.moves:
			problems.append("%s: stored par %d but optimal is %d (run tools/levels.sh)" % [lv.id, lv.par, sol.moves])
		for mechanic in mechanics_of(lv):
			if MECHANIC_WORLD[mechanic] > world:
				problems.append("%s: uses '%s' before world %d introduces it" % [lv.id, mechanic, MECHANIC_WORLD[mechanic] + 1])
			if not first_use.has(mechanic):
				first_use[mechanic] = i
		print("  ok    %-5s par %3d  %s" % [lv.id, sol.moves, Level.moves_to_string(sol.path)])
	for mechanic in first_use:
		var i: int = first_use[mechanic]
		var lv: Level = LevelLibrary.get_level(i)
		var w: int = LevelLibrary.world_of(i)
		if w != MECHANIC_WORLD[mechanic] or LevelLibrary.indexes_in_world(w)[0] != i:
			problems.append("%s: first level with '%s' should be the first level of world %d" % [lv.id, mechanic, MECHANIC_WORLD[mechanic] + 1])
		for variant in without_mechanic(lv, mechanic):
			var s := Solver.solve(variant["level"])
			if s.solvable:
				problems.append("%s: introduces '%s' but is solvable %s (in %d moves)" % [lv.id, mechanic, variant["how"], s.moves])
			else:
				print("  ok    %-5s needs '%s': unsolvable %s" % [lv.id, mechanic, variant["how"]])
	print("")
	for p in problems:
		print("  FAIL  " + p)
	print("%d levels, %d problems" % [LevelLibrary.count(), problems.size()])
	quit(0 if problems.is_empty() and LevelLibrary.count() > 0 else 1)


static func mechanics_of(lv: Level) -> PackedStringArray:
	var out: PackedStringArray = []
	if lv.has_tile(Level.Tile.DOOR) or lv.has_tile(Level.Tile.PLATE):
		out.append("doors")
	if lv.mirror:
		out.append("mirror")
	if lv.has_tile(Level.Tile.SWAP):
		out.append("swap")
	if lv.has_tile(Level.Tile.PIT):
		out.append("pits")
	return out


## Variants of `lv` with the mechanic neutralised; each must be unsolvable.
static func without_mechanic(lv: Level, mechanic: String) -> Array:
	match mechanic:
		"doors":
			return [{"how": "with every door replaced by a wall", "level": lv.with_tiles_replaced(Level.Tile.DOOR, Level.Tile.WALL)}]
		"mirror":
			var plain: Level = lv.duplicate_level()
			plain.mirror = false
			return [{"how": "without mirroring", "level": plain}]
		"swap":
			return [{"how": "with swap tiles replaced by floor", "level": lv.with_tiles_replaced(Level.Tile.SWAP, Level.Tile.FLOOR)}]
		"pits":
			return [
				{"how": "with pits replaced by floor", "level": lv.with_tiles_replaced(Level.Tile.PIT, Level.Tile.FLOOR)},
				{"how": "with pits replaced by walls", "level": lv.with_tiles_replaced(Level.Tile.PIT, Level.Tile.WALL)},
			]
	return []
