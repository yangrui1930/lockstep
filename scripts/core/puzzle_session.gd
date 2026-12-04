extends RefCounted
## One play-through of a level: current positions, move count, unlimited undo,
## and restart (which can itself be undone).

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")

var level: Level
var a: int = -1
var b: int = -1
## Moves since the last restart. This is what the HUD compares with par.
var moves: int = 0
## Snapshots [a, b, moves] to go back to, newest last.
var _history: Array[PackedInt32Array] = []


func _init(p_level: Level) -> void:
	level = p_level
	a = level.start_a
	b = level.start_b


## Applies a move. Invalid moves and moves where nothing changes are not recorded.
func move(dir: int) -> Rules.StepResult:
	var r: Rules.StepResult = Rules.step(level, a, b, dir)
	if r.changed():
		_history.append(PackedInt32Array([a, b, moves]))
		a = r.after_a
		b = r.after_b
		moves += 1
	return r


func can_undo() -> bool:
	return not _history.is_empty()


func undo() -> bool:
	if _history.is_empty():
		return false
	var snap: PackedInt32Array = _history.pop_back()
	a = snap[0]
	b = snap[1]
	moves = snap[2]
	return true


## Back to the start. Returns false (and records nothing) if already there.
func restart() -> bool:
	if a == level.start_a and b == level.start_b and moves == 0:
		return false
	_history.append(PackedInt32Array([a, b, moves]))
	a = level.start_a
	b = level.start_b
	moves = 0
	return true


func is_won() -> bool:
	return Rules.is_won(level, a, b)


func is_door_open(cell: int) -> bool:
	return Rules.is_door_open(level, cell, a, b)
