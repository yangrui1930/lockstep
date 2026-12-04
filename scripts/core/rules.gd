extends RefCounted
## The game rules. The only implementation: the game scene, the solver, the
## replay test and the unit tests all call step(). See docs/design/GDD.md "规则"
## and docs/decisions/0002-movement-rules.md.
##
## A puzzle's full state is the two piece positions (a, b): door states and
## everything else follow from them.

const Level = preload("res://scripts/core/level.gd")


## What happened in one move, with enough detail for the game to animate it.
class StepResult:
	extends RefCounted
	var dir: int = 0
	var dir_b: int = 0
	var before_a: int = -1
	var before_b: int = -1
	## Positions after moving, before pits and swaps are applied.
	var mid_a: int = -1
	var mid_b: int = -1
	## Final positions. Equal to `before_*` when the move is invalid.
	var after_a: int = -1
	var after_b: int = -1
	## Blocked by a wall, a closed door or the edge of the board.
	var bumped_a: bool = false
	var bumped_b: bool = false
	## Blocked by the other piece.
	var blocked_a: bool = false
	var blocked_b: bool = false
	var fell_a: bool = false
	var fell_b: bool = false
	var swapped: bool = false
	## A piece fell but its start cell was taken: the whole move is cancelled.
	var invalid: bool = false
	var won: bool = false

	func changed() -> bool:
		return not invalid and (after_a != before_a or after_b != before_b)


static func mirrored(dir: int) -> int:
	if dir == Level.LEFT:
		return Level.RIGHT
	if dir == Level.RIGHT:
		return Level.LEFT
	return dir


## Bit g is set when plate group g is pressed by a piece at `a` or `b`.
static func pressed_groups(level: Level, a: int, b: int) -> int:
	var mask := 0
	for plate in level.plates:
		if plate == a or plate == b:
			mask |= 1 << level.groups[plate]
	return mask


## A door is open while a plate of its group is pressed, or while a piece stands in it.
static func is_door_open(level: Level, cell: int, a: int, b: int) -> bool:
	if cell == a or cell == b:
		return true
	return (pressed_groups(level, a, b) >> level.groups[cell]) & 1 == 1


## Can a piece move into `cell`, given the positions at the start of the move?
## Ignores the other piece (that is resolved in step()).
static func is_enterable(level: Level, cell: int, a: int, b: int) -> bool:
	if cell < 0:
		return false
	match level.tiles[cell]:
		Level.Tile.FLOOR, Level.Tile.PIT, Level.Tile.SWAP, Level.Tile.PLATE:
			return true
		Level.Tile.DOOR:
			return is_door_open(level, cell, a, b)
	return false


static func is_won(level: Level, a: int, b: int) -> bool:
	return a == level.goal_a and b == level.goal_b


static func step(level: Level, a: int, b: int, dir: int) -> StepResult:
	var r := StepResult.new()
	r.dir = dir
	r.dir_b = mirrored(dir) if level.mirror else dir
	r.before_a = a
	r.before_b = b
	var ta: int = level.neighbor(a, r.dir)
	var tb: int = level.neighbor(b, r.dir_b)
	var ok_a: bool = is_enterable(level, ta, a, b)
	var ok_b: bool = is_enterable(level, tb, a, b)
	r.bumped_a = not ok_a
	r.bumped_b = not ok_b
	if ok_a and ok_b and (ta == tb or (ta == b and tb == a)):
		# Both want the same cell, or they would pass through each other.
		ok_a = false
		ok_b = false
		r.blocked_a = true
		r.blocked_b = true
	else:
		# Moving into the other piece's cell works only if that piece moves away.
		if ok_a and ta == b and not ok_b:
			ok_a = false
			r.blocked_a = true
		if ok_b and tb == a and not ok_a:
			ok_b = false
			r.blocked_b = true
	r.mid_a = ta if ok_a else a
	r.mid_b = tb if ok_b else b

	var fa: int = r.mid_a
	var fb: int = r.mid_b
	r.fell_a = ok_a and level.tiles[fa] == Level.Tile.PIT
	r.fell_b = ok_b and level.tiles[fb] == Level.Tile.PIT
	if r.fell_a:
		fa = level.start_a
	if r.fell_b:
		fb = level.start_b
	if fa == fb:
		r.invalid = true
		r.after_a = a
		r.after_b = b
		return r

	var swap_a: bool = ok_a and not r.fell_a and level.tiles[fa] == Level.Tile.SWAP
	var swap_b: bool = ok_b and not r.fell_b and level.tiles[fb] == Level.Tile.SWAP
	if swap_a or swap_b:
		r.swapped = true
		var t: int = fa
		fa = fb
		fb = t

	r.after_a = fa
	r.after_b = fb
	r.won = is_won(level, fa, fb)
	return r
